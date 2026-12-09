"""History-only feature experiments; independent synthetic holdout and noise audit.

Replay verifies the existing sandbox CSV exactly. Hidden buyer propensities and
future opportunities are used ONLY for a diagnostic oracle, never as features.
No database is modified and no model is published.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import random
import sys
from collections import Counter
from datetime import datetime, timedelta, timezone
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
import psycopg
from dotenv import dotenv_values
from psycopg.rows import dict_row
from sklearn.ensemble import HistGradientBoostingClassifier, RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_training_sandbox import identity, measure
from ml.features import FEATURE_COLUMNS, features_at, snapshot_cutoff

EXTRA_COLUMNS = ['total_orders', 'observed_outcomes', 'adverse_outcomes',
                 'pending_orders', 'non_receive_count', 'cancel_count', 'return_count', 'failure_count',
                 'received_count', 'smoothed_non_receive_rate', 'orders_last_90_days',
                 'non_receipts_last_30_days', 'non_receipts_last_90_days', 'pending_last_7_days',
                 'days_since_last_order', 'days_since_last_non_receipt', 'history_span_days']
ALL_COLUMNS = FEATURE_COLUMNS + EXTRA_COLUMNS


def history_features(history, cutoff):
    base = features_at(history, cutoff)
    visible = [order for order in history if order['created_at'] < cutoff]
    states = []
    non_receipts = []
    for order in visible:
        events = [(at, state) for at, state in order['events'] if at < cutoff]
        state = events[-1][1] if events else 'PENDING'
        states.append((order, state))
        non_receipts.extend(at for at, state in events if state == 'NON_RECEIVED')
    counts = Counter(state for _, state in states)
    last_non_receipt = max(non_receipts) if non_receipts else None
    extra = {
        'total_orders': base['total_orders'], 'observed_outcomes': base['observed_outcomes'],
        'adverse_outcomes': base['adverse_outcomes'],
        'pending_orders': counts['PENDING'], 'non_receive_count': counts['NON_RECEIVED'],
        'cancel_count': counts['CANCELLED'], 'return_count': counts['RETURNED'],
        'failure_count': counts['FAILED'], 'received_count': counts['COMPLETED'] + counts['DELIVERED'],
        'smoothed_non_receive_rate': (counts['NON_RECEIVED'] + 1) / (base['observed_outcomes'] + 10),
        'orders_last_90_days': sum(o['created_at'] >= cutoff - timedelta(days=90) for o in visible),
        'non_receipts_last_30_days': sum(at >= cutoff - timedelta(days=30) for at in non_receipts),
        'non_receipts_last_90_days': sum(at >= cutoff - timedelta(days=90) for at in non_receipts),
        'pending_last_7_days': sum(state == 'PENDING' and o['created_at'] >= cutoff - timedelta(days=7) for o, state in states),
        'days_since_last_order': (cutoff - visible[-1]['created_at']).total_seconds() / 86400 if visible else 365,
        'days_since_last_non_receipt': (cutoff - last_non_receipt).total_seconds() / 86400 if last_non_receipt else 365,
        'history_span_days': (cutoff - visible[0]['created_at']).total_seconds() / 86400 if visible else 0,
    }
    return {**base, **extra}


def simulate(seed, rows, catalog):
    """Exact random-draw order of generate_training_sandbox.py; no writes."""
    rng = random.Random(seed)
    start = datetime(2026, 12, 9, tzinfo=timezone.utc) - timedelta(days=300)
    for i, row in enumerate(rows):
        count = max(18, min(65, int(row['past_purchase_count'] * 2 + rng.randrange(6, 19))))
        non_receipt = rng.betavariate(0.8, 8)
        cancel = min(0.3, 0.02 + non_receipt * 0.5 + rng.random() * 0.04)
        returned = min(0.25, float(row['past_return_rate']) * 0.4)
        failure = rng.uniform(0.005, 0.04)
        dates = sorted(start + timedelta(days=rng.uniform(0, 292)) for _ in range(count))
        history = []
        for created in dates:
            product = rng.choice(catalog)
            draw = rng.random()
            state = ('NON_RECEIVED' if draw < non_receipt else
                     'CANCELLED' if draw < non_receipt + cancel else
                     'RETURNED' if draw < non_receipt + cancel + returned else
                     'FAILED' if draw < non_receipt + cancel + returned + failure else
                     rng.choice(['COMPLETED', 'DELIVERED']))
            event_at = created + timedelta(days=rng.uniform(1, 6))
            history.append({'created_at': created, 'total_amount': float(product['price']),
                            'paid_at': event_at if state in {'COMPLETED', 'DELIVERED'} else None,
                            'events': [(created, 'PENDING'), (event_at, state)]})
        yield identity(seed, 'buyer', i), history, non_receipt


def target_and_oracle(history, cutoff, latent):
    future = [state for o in history for at, state in o['events']
              if state != 'PENDING' and cutoff <= at < cutoff + timedelta(days=14)]
    target = int('NON_RECEIVED' in future)
    # Diagnostic with inaccessible hidden propensity AND future event count.
    # It is NOT an admissible model and never participates in model selection.
    oracle_probability = 1 - (1 - latent) ** len(future)
    return target, oracle_probability


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-csv', required=True, type=Path)
    parser.add_argument('--existing', default=ROOT / '.local/non-receive-accuracy20k-20261209', type=Path)
    parser.add_argument('--output', default=ROOT / '.local/non-receive-feature-study-20261209', type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    policy = {'objective': 'accuracy >= 0.90 on one independent synthetic buyer cohort',
              'selection': 'validation accuracy only; threshold validation only',
              'fresh_test_seed': 20261212, 'fresh_test_buyers': 6000,
              'unchanged_target': 'any NON_RECEIVED event in next 14 days',
              'features': ALL_COLUMNS, 'future_or_latent_features_for_training': False,
              'model_families': ['LogisticRegression', 'HistGradientBoosting', 'RandomForest', 'CatBoost'],
              'published': False}
    (args.output / 'policy.json').write_text(json.dumps(policy, indent=2), encoding='utf-8')
    source = pd.read_csv(args.source_csv)
    valid = source.past_purchase_count.between(1, 100) & source.past_return_rate.between(0, 1)
    clean = source.loc[valid, ['order_id', 'past_purchase_count', 'past_return_rate']].dropna()
    with psycopg.connect(dotenv_values(ROOT / 'backend/.env')['DATABASE_URL'], row_factory=dict_row) as conn:
        conn.execute('SET TRANSACTION READ ONLY')
        catalog = conn.execute("SELECT name,price FROM products WHERE status='ACTIVE' AND price>0 ORDER BY id").fetchall()
    original = pd.read_csv(args.existing / 'non_receive_training.csv')
    # Existing test is explicitly NOT used for new feature/algorithm selection.
    development = original.loc[original.split.isin(['train', 'validation'])]
    lookup = {buyer: part.to_dict('records') for buyer, part in development.groupby('buyer_id', sort=False)}
    extended = []
    seeds = clean.sample(20000, random_state=20261211).to_dict('records')
    for i, (buyer, history, latent) in enumerate(simulate(20261211, seeds, catalog)):
        for record in lookup.get(buyer, []):
            cutoff = datetime.fromisoformat(record['cutoff'])
            f = history_features(history, cutoff)
            assert all(abs(f[c] - record[c]) < 1e-5 for c in FEATURE_COLUMNS), 'Simulation replay mismatch'
            target, _ = target_and_oracle(history, cutoff, latent)
            assert target == record['target_non_received_14d'], 'Label replay mismatch'
            extended.append({'buyer_id': buyer, 'cutoff': record['cutoff'], 'split': record['split'],
                             'target': target, **{c: f[c] for c in ALL_COLUMNS}})
        if (i + 1) % 5000 == 0:
            print(f'Replayed {i + 1} original buyers', flush=True)
    frame = pd.DataFrame(extended)
    training = frame.loc[frame.split == 'train']
    validation = frame.loc[frame.split == 'validation']
    assert len(training) == len(development.loc[development.split == 'train'])
    assert not set(training.buyer_id) & set(validation.buyer_id)
    candidates = {}
    for columns_name, columns in [('base', FEATURE_COLUMNS), ('history', ALL_COLUMNS)]:
        for c in [0.1, 1.0]:
            candidates[f'LR_{columns_name}_C{c}'] = (columns, make_pipeline(StandardScaler(), LogisticRegression(C=c, max_iter=1500, random_state=42)))
    for leaves in [7, 15]:
        candidates[f'HistGB_{leaves}'] = (ALL_COLUMNS, HistGradientBoostingClassifier(max_iter=200, max_leaf_nodes=leaves, min_samples_leaf=100, learning_rate=0.05, l2_regularization=10, random_state=42))
    candidates['RandomForest'] = (ALL_COLUMNS, RandomForestClassifier(n_estimators=200, max_depth=10, min_samples_leaf=50, n_jobs=2, random_state=42))
    try:
        from catboost import CatBoostClassifier
        for depth in [4, 6]:
            candidates[f'CatBoost_{depth}'] = (ALL_COLUMNS, CatBoostClassifier(iterations=350, depth=depth, learning_rate=0.04, l2_leaf_reg=10, random_seed=42, thread_count=2, verbose=False, allow_writing_files=False))
    except ImportError:
        pass
    results = {}
    for name, (columns, model) in candidates.items():
        model.fit(training[columns].to_numpy(), training.target.to_numpy())
        probabilities = model.predict_proba(validation[columns].to_numpy())[:, 1]
        threshold = float(max(np.linspace(0.01, 0.99, 199), key=lambda t: accuracy_score(validation.target, probabilities >= t)))
        results[name] = {'threshold': threshold, 'features': columns,
                         'validation': measure(validation.target.to_numpy(), probabilities, threshold)}
        print(f"{name}: validation accuracy {results[name]['validation']['accuracy']:.4f}", flush=True)
    selected = max(results, key=lambda name: (results[name]['validation']['accuracy'], results[name]['validation']['average_precision']))
    # Freeze before generating or examining independent test outcomes.
    (args.output / 'frozen_selection.json').write_text(json.dumps({'selected': selected, 'results': results}, indent=2), encoding='utf-8')
    holdout = []
    start = datetime(2026, 12, 9, tzinfo=timezone.utc) - timedelta(days=300)
    fresh = clean.sample(6000, random_state=20261212).to_dict('records')
    development_ids = set(frame.buyer_id)
    for i, (buyer, history, latent) in enumerate(simulate(20261212, fresh, catalog)):
        assert buyer not in development_ids
        feature_date = (start + timedelta(days=270 + i % 13) + timedelta(hours=7) - timedelta(days=1)).date()
        cutoff = snapshot_cutoff(feature_date)
        f = history_features(history, cutoff)
        if f['observed_outcomes'] < 5:
            continue
        target, oracle = target_and_oracle(history, cutoff, latent)
        holdout.append({'buyer_id': buyer, 'cutoff': cutoff.isoformat(), 'target': target,
                        'oracle_probability_DIAGNOSTIC_ONLY': oracle, **{c: f[c] for c in ALL_COLUMNS}})
    test = pd.DataFrame(holdout)
    columns, model = candidates[selected]
    probabilities = model.predict_proba(test[columns].to_numpy())[:, 1]
    measured = measure(test.target.to_numpy(), probabilities, results[selected]['threshold'])
    baseline_accuracy = float(1 - test.target.mean())
    oracle_probabilities = test.oracle_probability_DIAGNOSTIC_ONLY.to_numpy()
    expected_oracle_accuracy = float(np.mean(np.maximum(oracle_probabilities, 1 - oracle_probabilities)))
    oracle_actual = float(accuracy_score(test.target, oracle_probabilities >= 0.5))
    report = {'data_origin': 'synthetic', 'published': False, 'source_csv_sha256': hashlib.sha256(args.source_csv.read_bytes()).hexdigest(),
              'selected': selected, 'threshold': results[selected]['threshold'], 'test': measured,
              'accuracy_90_target_met': measured['accuracy'] >= 0.90,
              'always_negative_accuracy': baseline_accuracy,
              'oracle_audit': {'diagnostic_only_never_used_as_features': True,
                               'expected_accuracy_with_hidden_propensity_and_future_opportunities': expected_oracle_accuracy,
                               'realized_accuracy': oracle_actual,
                               'interpretation': 'Simulation noise audit, not a universal mathematical bound or an admissible deployed model.'},
              'rows': {'train': len(training), 'validation': len(validation), 'independent_test': len(test)},
              'validation_results': results,
              'limitations': ['No real-world performance claim.', 'Accuracy may conceal low recall.',
                              'Do not use oracle diagnostic column to train.', 'Expanded features are not integrated into serving.']}
    (args.output / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    frame.to_csv(args.output / 'development_features.csv', index=False)
    test.drop(columns='oracle_probability_DIAGNOSTIC_ONLY').to_csv(args.output / 'independent_test_features.csv', index=False)
    joblib.dump({'model': model, 'features': columns, 'threshold': results[selected]['threshold'],
                 'synthetic_only': True, 'published': False, 'target': 'non_received_next_14_days'}, args.output / 'experiment.joblib')
    print(json.dumps({k: v for k, v in report.items() if k != 'validation_results'}), flush=True)


if __name__ == '__main__':
    main()

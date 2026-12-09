"""Create an isolated PostgreSQL simulation and benchmark non-receipt prediction.

Never modifies the application's database or publishes an ML model. Source CSV
provides purchase-count/return-rate distributions, NOT non-receipt labels.
Synthetic outcomes and identity/time assignments are explicitly recorded.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import random
import sys
import uuid
from collections import Counter
from datetime import datetime, timedelta, timezone
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
import psycopg
from dotenv import dotenv_values
from psycopg import sql
from psycopg.conninfo import conninfo_to_dict, make_conninfo
from psycopg.rows import dict_row
from sklearn.dummy import DummyClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (accuracy_score, average_precision_score, brier_score_loss,
                             confusion_matrix, f1_score, precision_score, recall_score, roc_auc_score)
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from ml.features import FEATURE_COLUMNS, FEATURE_CONTRACT, features_at, snapshot_cutoff
sys.path.insert(0, str(ROOT / 'ml-service'))
from evaluation import split_three_ways

NAMESPACE = uuid.UUID('75495c17-f282-45af-a90d-7553d2f29279')


def identity(seed, kind, number):
    return str(uuid.uuid5(NAMESPACE, f'{seed}:{kind}:{number}'))


def copy_rows(conn, table, columns, rows):
    if not rows:
        return
    query = sql.SQL('COPY {} ({}) FROM STDIN').format(
        sql.Identifier(table), sql.SQL(',').join(map(sql.Identifier, columns)))
    with conn.cursor().copy(query) as writer:
        for row in rows:
            writer.write_row(row)


def measure(y, probabilities, threshold):
    predicted = probabilities >= threshold
    return {
        'samples': len(y), 'positive': int(sum(y)), 'prevalence': float(np.mean(y)),
        'accuracy': accuracy_score(y, predicted),
        'precision': precision_score(y, predicted, zero_division=0),
        'recall': recall_score(y, predicted, zero_division=0),
        'f1': f1_score(y, predicted, zero_division=0),
        'roc_auc': roc_auc_score(y, probabilities) if len(set(y)) == 2 else None,
        'average_precision': average_precision_score(y, probabilities) if sum(y) else None,
        'brier': brier_score_loss(y, probabilities),
        'alert_rate': float(np.mean(predicted)),
        'confusion_matrix': confusion_matrix(y, predicted, labels=[0, 1]).tolist(),
    }


def operating_threshold(y, probabilities):
    """Fixed validation-only policy, shared by every learning-curve candidate."""
    choices = []
    for threshold in np.linspace(0.01, 0.99, 199):
        predicted = probabilities >= threshold
        precision = precision_score(y, predicted, zero_division=0)
        recall = recall_score(y, predicted, zero_division=0)
        if precision >= 0.30 and 0 < np.mean(predicted) <= 0.35:
            f2 = 5 * precision * recall / max(4 * precision + recall, 1e-12)
            choices.append((f2, -float(np.mean(predicted)), float(threshold)))
    return max(choices)[2] if choices else 0.5


def pilot_gate(metrics, baseline_brier):
    """A simulation pilot gate, never evidence of production performance."""
    failures = []
    for failed, reason in [
        (metrics['positive'] < 20, 'fewer_than_20_positive_samples'),
        (metrics['roc_auc'] is None or metrics['roc_auc'] < 0.65, 'roc_auc_below_0.65'),
        (metrics['average_precision'] is None or metrics['average_precision'] < metrics['prevalence'] + 0.05,
         'average_precision_below_prevalence_plus_0.05'),
        (metrics['precision'] < 0.30, 'precision_below_0.30'),
        (metrics['recall'] < 0.30, 'recall_below_0.30'),
        (metrics['alert_rate'] > 0.35, 'alert_rate_above_0.35'),
        (metrics['brier'] > baseline_brier, 'brier_worse_than_prior_baseline'),
    ]:
        if failed:
            failures.append(reason)
    return failures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-csv', type=Path, required=True)
    parser.add_argument('--database', default='risk_training_sim_20261209')
    parser.add_argument('--buyers', type=int, default=2000)
    parser.add_argument('--seed', type=int, default=20261209)
    parser.add_argument('--as-of', default='2026-12-09')
    parser.add_argument('--learning-curve', action='store_true',
                        help='Compare increasing training-buyer counts on validation; test only the frozen winner.')
    parser.add_argument('--objective', choices=['pilot', 'accuracy'], default='pilot',
                        help='Accuracy uses validation accuracy for threshold/model selection; still reports recall and baseline.')
    parser.add_argument('--output', type=Path, default=ROOT / '.local/non-receive-training-20261209')
    args = parser.parse_args()
    if not args.database.startswith('risk_training_sim_') or not args.database.replace('_', '').isalnum():
        parser.error('Target name must start with risk_training_sim_')
    if not 100 <= args.buyers <= 20000:
        parser.error('Use 100..20000 buyers')
    end = datetime.fromisoformat(args.as_of).replace(tzinfo=timezone.utc)
    if end > datetime.now(timezone.utc):
        parser.error('as-of cannot be in the future')
    start = end - timedelta(days=300)
    rng = random.Random(args.seed)
    source_bytes = args.source_csv.read_bytes()
    frame = pd.read_csv(args.source_csv)
    required = ['order_id', 'past_purchase_count', 'past_return_rate']
    if not set(required).issubset(frame.columns):
        parser.error(f'CSV must contain {required}')
    valid = (frame.past_purchase_count.ge(1) & frame.past_purchase_count.le(100)
             & frame.past_return_rate.between(0, 1))
    clean = frame.loc[valid, required].dropna()
    if len(clean) < args.buyers:
        parser.error('Not enough eligible source rows for distinct buyer seeds')
    seeds = clean.sample(args.buyers, random_state=args.seed).to_dict('records')

    source_url = dotenv_values(ROOT / 'backend/.env')['DATABASE_URL']
    source_info = conninfo_to_dict(source_url)
    if source_info.get('dbname') == args.database:
        raise RuntimeError('Source and target must differ')
    # Only public catalog fields are copied; no real accounts or orders.
    with psycopg.connect(source_url, row_factory=dict_row) as conn:
        conn.execute('SET TRANSACTION READ ONLY')
        catalog = conn.execute("SELECT name,price FROM products WHERE status='ACTIVE' AND price>0 ORDER BY id").fetchall()
    if not catalog:
        raise RuntimeError('Need an existing active catalog')
    with psycopg.connect(make_conninfo(**{**source_info, 'dbname': 'postgres'}), autocommit=True) as conn:
        if conn.execute('SELECT 1 FROM pg_database WHERE datname=%s', (args.database,)).fetchone():
            raise RuntimeError('Target already exists; choose a new database name. Nothing was overwritten.')
        conn.execute(sql.SQL('CREATE DATABASE {}').format(sql.Identifier(args.database)))
    target_url = make_conninfo(**{**source_info, 'dbname': args.database})
    args.output.mkdir(parents=True, exist_ok=True)
    if args.learning_curve:
        (args.output / 'evaluation_policy.json').write_text(json.dumps({
            'created_before_training': True, 'simulation_only': True,
            'seed': args.seed, 'buyer_sizes': [500, 1000, 2000, 4000, 8000, 'all_training_buyers'],
            'algorithms': ['LogisticRegression', 'LogisticRegressionBalanced'],
            'selection': ('highest validation accuracy; test opened once' if args.objective == 'accuracy' else
                          'validation-gate pass first, then highest validation average precision; test opened once'),
            'threshold_selection': ('highest validation accuracy' if args.objective == 'accuracy' else
                                    'validation F2 subject to precision >= 0.30 and alert rate <= 0.35'),
            'objective': args.objective, 'accuracy_target': 0.90,
            'gates': {'positive_samples': 20, 'roc_auc': 0.65, 'average_precision_margin': 0.05,
                      'precision': 0.30, 'recall': 0.30, 'max_alert_rate': 0.35,
                      'brier': 'no worse than unweighted training-prior baseline'},
        }, indent=2), encoding='utf-8')

    # Outcomes are stochastic draws, not labels computed from a scoring formula.
    # Stable hidden propensities deliberately simulate correlated buyer history.
    users, roles, shops, products = [], [], [], []
    orders, items, events, payments, snapshots, profiles, records, provenance = [], [], [], [], [], [], [], []
    for i in range(4):
        seller = identity(args.seed, 'seller', i)
        users.append((seller, f'simulation.seller.{i}@example.test', '!NO_LOGIN_SIMULATION', f'Simulation seller {i}', start))
        roles.append((seller, 'SELLER'))
        shops.append((i + 1, seller, f'Simulation shop {i + 1}', 'Synthetic training sandbox'))
    for i, product in enumerate(catalog):
        products.append((i + 1, i % 4 + 1, product['name'], product['price'], 0, 'HIDDEN'))
    statuses = Counter()
    for buyer_index, seed_row in enumerate(seeds):
        buyer = identity(args.seed, 'buyer', buyer_index)
        users.append((buyer, f'simulation.buyer.{buyer_index}@example.test', '!NO_LOGIN_SIMULATION', f'Simulation buyer {buyer_index}', start))
        roles.append((buyer, 'BUYER'))
        provenance.append((buyer, seed_row['order_id']))
        count = max(18, min(65, int(seed_row['past_purchase_count'] * 2 + rng.randrange(6, 19))))
        latent_non_receipt = rng.betavariate(0.8, 8)
        latent_cancel = min(0.3, 0.02 + latent_non_receipt * 0.5 + rng.random() * 0.04)
        latent_return = min(0.25, float(seed_row['past_return_rate']) * 0.4)
        latent_failure = rng.uniform(0.005, 0.04)
        history = []
        dates = sorted(start + timedelta(days=rng.uniform(0, 292)) for _ in range(count))
        for placed_at in dates:
            oid = len(orders) + 1
            product = rng.choice(products)
            amount = float(product[3])
            draw = rng.random()
            status = ('NON_RECEIVED' if draw < latent_non_receipt else
                      'CANCELLED' if draw < latent_non_receipt + latent_cancel else
                      'RETURNED' if draw < latent_non_receipt + latent_cancel + latent_return else
                      'FAILED' if draw < latent_non_receipt + latent_cancel + latent_return + latent_failure else
                      rng.choice(['COMPLETED', 'DELIVERED']))
            status_at = placed_at + timedelta(days=rng.uniform(1, 6))
            successful = status in {'COMPLETED', 'DELIVERED'}
            paid_at = status_at if successful else None
            # Final states/payment outcomes are never visible before their events.
            timeline = [(placed_at, 'PENDING'), (status_at, status)]
            history.append({'created_at': placed_at, 'total_amount': amount, 'paid_at': paid_at, 'events': timeline})
            orders.append((oid, f'SIM{args.seed}-{oid:07}', buyer, product[1], f'Simulation buyer {buyer_index}',
                           '0000000000', 'Simulation', '', '', 'Synthetic address',
                           'SYNTHETIC_TRAINING_ONLY', amount, amount, status,
                           'PAID' if successful else 'UNPAID', placed_at, status_at))
            items.append((oid, product[0], product[2], 1, amount, amount))
            for at, value in timeline:
                events.append((oid, value, at))
            payments.append((oid, 'COD', amount, 'PAID' if successful else 'UNPAID', paid_at))
            statuses[status] += 1
        for day in range(60 + buyer_index % 14, 286, 14):
            cutoff = start + timedelta(days=day)
            feature = features_at(history, cutoff)
            if feature['observed_outcomes'] < 5:
                continue
            # No incomplete future windows; observation continues through end.
            assert cutoff + timedelta(days=14) <= end
            target = int(any(cutoff <= at < cutoff + timedelta(days=14) and status == 'NON_RECEIVED'
                             for order in history for at, status in order['events']))
            records.append({'buyer_id': buyer, 'cutoff': cutoff,
                            'features': [float(feature[c]) for c in FEATURE_COLUMNS], 'target': target})
            # DB feature_date is the VN date whose exclusive end is cutoff.
            feature_date = (cutoff + timedelta(hours=7) - timedelta(days=1)).date()
            # Use the exact serving cutoff (17:00 UTC) for DB/export parity.
            db_cutoff = snapshot_cutoff(feature_date)
            feature = features_at(history, db_cutoff)
            records[-1]['cutoff'] = db_cutoff
            records[-1]['features'] = [float(feature[c]) for c in FEATURE_COLUMNS]
            records[-1]['target'] = int(any(db_cutoff <= at < db_cutoff + timedelta(days=14) and status == 'NON_RECEIVED'
                                          for order in history for at, status in order['events']))
            if feature['observed_outcomes'] < 5:
                records.pop()
                continue
            snapshots.append((buyer, feature_date, *[feature[c] for c in FEATURE_COLUMNS]))
        counter = Counter(o['events'][-1][1] for o in history)
        spent = sum(o['total_amount'] for o in history if o['paid_at'])
        profiles.append((buyer, count, counter['COMPLETED'], counter['CANCELLED'], counter['RETURNED'],
                         counter['FAILED'], counter['NON_RECEIVED'], spent,
                         round(sum(o['total_amount'] for o in history) / count, 2), dates[0], dates[-1], end))
        if (buyer_index + 1) % 500 == 0:
            print(f'Generated {buyer_index + 1} buyers, {len(orders)} orders', flush=True)

    with psycopg.connect(target_url, autocommit=True) as conn:
        conn.execute((ROOT / 'create-all-postgresql.sql').read_text(encoding='utf-8-sig'))
        with conn.transaction():
            copy_rows(conn, 'users', ['id','email','password_hash','full_name','created_at'], users)
            role_ids = dict(conn.execute('SELECT name,id FROM roles').fetchall())
            copy_rows(conn, 'user_roles', ['user_id','role_id'], [(u, role_ids[r]) for u, r in roles])
            copy_rows(conn, 'shops', ['id','owner_id','name','description'], shops)
            copy_rows(conn, 'products', ['id','shop_id','name','price','stock_quantity','status'], products)
            copy_rows(conn, 'orders', ['id','order_code','buyer_id','shop_id','shipping_receiver_name','shipping_phone',
                      'shipping_province','shipping_district','shipping_ward','shipping_address_detail','note',
                      'subtotal','total_amount','status','payment_status','created_at','updated_at'], orders)
            copy_rows(conn, 'order_items', ['order_id','product_id','product_name','quantity','unit_price','subtotal'], items)
            copy_rows(conn, 'order_status_history', ['order_id','new_status','created_at'], events)
            copy_rows(conn, 'payments', ['order_id','method','amount','status','paid_at'], payments)
            copy_rows(conn, 'buyer_features', ['buyer_id','feature_date',*FEATURE_COLUMNS], snapshots)
            copy_rows(conn, 'buyer_profiles', ['buyer_id','total_orders','completed_orders','cancelled_orders',
                      'returned_orders','failed_orders','non_received_orders','total_spent','average_order_value',
                      'first_order_at','last_order_at','updated_at'], profiles)
            for table in ['shops', 'products', 'orders']:
                conn.execute(sql.SQL("SELECT setval(pg_get_serial_sequence(%s,'id'), (SELECT MAX(id) FROM {}))").format(sql.Identifier(table)), (table,))
            assert conn.execute('SELECT COUNT(*) FROM orders').fetchone()[0] == len(orders)
            assert conn.execute('SELECT COUNT(*) FROM orders o WHERE NOT EXISTS(SELECT 1 FROM order_status_history h WHERE h.order_id=o.id)').fetchone()[0] == 0
    print('Database loaded; validating splits and fitting Logistic Regression', flush=True)
    train, validation, test = split_three_ways(records)
    groups = [{r['buyer_id'] for r in part} for part in (train, validation, test)]
    assert not (groups[0] & groups[1] or groups[0] & groups[2] or groups[1] & groups[2])
    assert max(r['cutoff'] + timedelta(days=14) for r in train) <= min(r['cutoff'] for r in validation)
    assert max(r['cutoff'] + timedelta(days=14) for r in validation) <= min(r['cutoff'] for r in test)
    def xy(part):
        return np.asarray([r['features'] for r in part]), np.asarray([r['target'] for r in part])
    xtr, ytr = xy(train)
    xv, yv = xy(validation)
    xt, yt = xy(test)
    candidates = {'DummyPrior': DummyClassifier(strategy='prior'),
                  'LogisticRegression': make_pipeline(StandardScaler(), LogisticRegression(max_iter=2000, random_state=args.seed)),
                  'LogisticRegressionBalanced': make_pipeline(StandardScaler(), LogisticRegression(class_weight='balanced', max_iter=2000, random_state=args.seed))}
    models, results = {}, {}
    from sklearn.base import clone
    training_buyers = sorted(groups[0], key=lambda buyer: hashlib.sha256(buyer.encode()).hexdigest())
    sizes = sorted(set(min(size, len(training_buyers)) for size in [500, 1000, 2000, 4000, 8000, len(training_buyers)])) if args.learning_curve else [len(training_buyers)]
    for size in sizes:
        subset_buyers = set(training_buyers[:size])
        subset = [row for row in train if row['buyer_id'] in subset_buyers]
        xs, ys = xy(subset)
        for algorithm, template in candidates.items():
            if algorithm == 'DummyPrior' and size != sizes[-1]:
                continue
            name = f'{algorithm}_{size}_buyers' if args.learning_curve and algorithm != 'DummyPrior' else algorithm
            estimator = clone(template).fit(xs, ys)
            probabilities = estimator.predict_proba(xv)[:, 1]
            threshold = (0.5 if algorithm == 'DummyPrior' else
                         max(np.linspace(0.01, 0.99, 199), key=lambda t: accuracy_score(yv, probabilities >= t)) if args.objective == 'accuracy' else
                         operating_threshold(yv, probabilities) if args.learning_curve else
                         max(np.linspace(0.05, 0.95, 91), key=lambda t: f1_score(yv, probabilities >= t, zero_division=0)))
            models[name] = estimator
            results[name] = {'algorithm': algorithm, 'training_buyers': size, 'training_samples': len(subset),
                             'threshold': float(threshold), 'validation': measure(yv, probabilities, threshold)}
        print(f'Validation complete for {size} training buyers', flush=True)
    baseline = results['DummyPrior']['validation']['brier']
    for name, result in results.items():
        if name != 'DummyPrior':
            result['validation_gate_failures'] = pilot_gate(result['validation'], baseline)
    selected = max((n for n in models if n != 'DummyPrior'), key=lambda n: (
        (results[n]['validation']['accuracy'], results[n]['validation']['average_precision'])
        if args.objective == 'accuracy' else
        (not results[n]['validation_gate_failures'] if args.learning_curve else True,
         results[n]['validation']['average_precision'])))
    # Freeze selection/thresholds before opening the test outcomes.
    for name, estimator in models.items():
        if not args.learning_curve or name in [selected, 'DummyPrior']:
            results[name]['test'] = measure(yt, estimator.predict_proba(xt)[:, 1], results[name]['threshold'])
    results[selected]['test_gate_failures'] = pilot_gate(results[selected]['test'], results['DummyPrior']['test']['brier'])
    dataset = []
    for part_name, part in zip(['train', 'validation', 'test'], [train, validation, test]):
        for row in part:
            dataset.append({'buyer_id': row['buyer_id'], 'cutoff': row['cutoff'].isoformat(),
                            **dict(zip(FEATURE_COLUMNS, row['features'])), 'target_non_received_14d': row['target'],
                            'split': part_name, 'data_origin': 'synthetic'})
    exported = pd.DataFrame(dataset)
    exported.to_csv(args.output / 'non_receive_training.csv', index=False)
    for part_name in ['train', 'validation', 'test']:
        exported.loc[exported['split'] == part_name].to_csv(args.output / f'{part_name}.csv', index=False)
    pd.DataFrame(provenance, columns=['buyer_id','source_order_id']).to_csv(args.output / 'source_mapping.csv', index=False)
    joblib.dump({'model': models[selected], 'threshold': results[selected]['threshold'], 'features': FEATURE_COLUMNS,
                 'feature_contract': FEATURE_CONTRACT, 'target': 'non_received_in_next_14_days',
                 'synthetic_only': True, 'published': False}, args.output / 'logistic_experiment.joblib')
    manifest = {'database': args.database, 'data_origin': 'synthetic', 'published': False,
                'seed': args.seed, 'source_sha256': hashlib.sha256(source_bytes).hexdigest(),
                'source_rows': len(frame), 'eligible_source_rows': len(clean), 'buyer_count': args.buyers,
                'orders': len(orders), 'snapshots': len(snapshots), 'statuses': dict(statuses),
                'split_counts': {name: {'rows': len(part), 'positive': sum(r['target'] for r in part),
                                       'buyers': len({r['buyer_id'] for r in part})}
                                 for name, part in zip(['train', 'validation', 'test'], [train, validation, test])},
                'catalog_sha256': hashlib.sha256(json.dumps(catalog, default=str, sort_keys=True).encode()).hexdigest(),
                'time_start': start.isoformat(), 'time_end': end.isoformat(),
                'target': 'buyer_has_NON_RECEIVED_event_in_next_14_days',
                'features': FEATURE_COLUMNS, 'selected_by_validation_only': selected,
                'simulation_pilot_gate_passed': not results[selected]['validation_gate_failures'] and not results[selected]['test_gate_failures'],
                'selection_objective': args.objective,
                'accuracy_90_target_met': results[selected]['test']['accuracy'] >= 0.90,
                'source_usage': 'Only valid past_purchase_count and past_return_rate distributions. Source returned label is NOT a non-receipt label.',
                'limitations': ['All identities, timestamps, and non-receipt events are simulated.',
                               'Latent propensities intentionally introduce history/outcome associations.',
                               'No evidence of real-world predictive performance; no model publication.',
                               'Balanced-class scores are not calibrated operational probabilities.'],
                'results': results}
    (args.output / 'manifest.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')
    print(json.dumps({'database': args.database, 'buyers': args.buyers, 'orders': len(orders),
                      'snapshots': len(snapshots), 'selected': selected, 'results': results}), flush=True)


if __name__ == '__main__':
    main()

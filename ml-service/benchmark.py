"""Reproducible model selection with a frozen temporal/buyer holdout.

Default is read-only. --publish activates ONLY the validation-selected winner,
and only after it passes predeclared pilot gates on the untouched holdout.
Results on local/demo data are not evidence of production effectiveness.
"""
import argparse
import csv
import hashlib
import json
import os
import warnings
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from time import perf_counter
from uuid import uuid4

import joblib
import numpy as np
import sklearn
from sklearn.dummy import DummyClassifier
from sklearn.ensemble import ExtraTreesClassifier, GradientBoostingClassifier, HistGradientBoostingClassifier, RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.neural_network import MLPClassifier
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import accuracy_score, average_precision_score, brier_score_loss, confusion_matrix, f1_score, precision_score, recall_score, roc_auc_score
from sklearn.exceptions import ConvergenceWarning

import db
from config import FEATURE_COLUMNS, FEATURE_CONTRACT, MODEL_DIR, ROOT
from evaluation import split_three_ways


def candidates(include_catboost=False):
    models = {
        'DummyPrior': DummyClassifier(strategy='prior'),
        'LogisticRegression': make_pipeline(StandardScaler(), LogisticRegression(max_iter=1000, random_state=42)),
        'LogisticRegressionBalanced': make_pipeline(StandardScaler(), LogisticRegression(class_weight='balanced', max_iter=1000, random_state=42)),
        'RandomForest': RandomForestClassifier(n_estimators=300, max_depth=6, min_samples_leaf=5, class_weight='balanced_subsample', random_state=42, n_jobs=2),
        'ExtraTrees': ExtraTreesClassifier(n_estimators=300, max_depth=6, min_samples_leaf=5, class_weight='balanced', random_state=42, n_jobs=2),
        'GradientBoosting': GradientBoostingClassifier(n_estimators=100, max_depth=2, min_samples_leaf=5, learning_rate=0.05, random_state=42),
        'HistGradientBoosting': HistGradientBoostingClassifier(max_iter=100, max_leaf_nodes=7, l2_regularization=1, class_weight='balanced', random_state=42),
        'MLP': make_pipeline(StandardScaler(), MLPClassifier(hidden_layer_sizes=(32, 16), alpha=0.1, max_iter=500, random_state=42)),
    }
    if include_catboost:
        try:
            from catboost import CatBoostClassifier
        except ImportError as exc:
            raise RuntimeError('Install requirements-catboost.txt before using --catboost') from exc
        settings = dict(iterations=300, depth=4, learning_rate=0.05,
                        l2_leaf_reg=5, loss_function='Logloss', random_seed=42,
                        thread_count=2, task_type='CPU', verbose=False,
                        allow_writing_files=False)
        models['CatBoost'] = CatBoostClassifier(**settings)
        models['CatBoostBalanced'] = CatBoostClassifier(**settings, auto_class_weights='Balanced')
    return models


def metrics(y, p, threshold):
    prediction = p >= threshold
    return {
        'accuracy': float(accuracy_score(y, prediction)),
        'precision': float(precision_score(y, prediction, zero_division=0)),
        'recall': float(recall_score(y, prediction, zero_division=0)),
        'f1': float(f1_score(y, prediction, zero_division=0)),
        'roc_auc': float(roc_auc_score(y, p)) if len(set(y)) == 2 else None,
        'average_precision': float(average_precision_score(y, p)) if np.sum(y) else 0.0,
        'brier': float(brier_score_loss(y, p)),
        'alert_rate': float(np.mean(prediction)),
        'prevalence': float(np.mean(y)),
        'confusion_matrix': confusion_matrix(y, prediction, labels=[0, 1]).tolist(),
    }


def choose_threshold(y, p):
    # Operational pilot budget: at most 35% of transactions require review.
    # All constants are explicit policy settings, not universal risk thresholds.
    if len(set(y)) < 2:
        return 0.5
    possible = []
    for threshold in sorted(set(float(v) for v in p)):
        m = metrics(y, p, threshold)
        if m['precision'] >= 0.30 and 0 < m['alert_rate'] <= 0.35:
            f2 = 5*m['precision']*m['recall'] / max(4*m['precision']+m['recall'], 1e-12)
            possible.append((f2, -m['alert_rate'], threshold))
    return max(possible)[2] if possible else 0.5


def gate(m, part, dummy_brier):
    reasons = []
    if sum(r['target'] for r in part) < 5: reasons.append('fewer_than_5_positive_samples')
    if len({r['buyer_id'] for r in part}) < 5: reasons.append('fewer_than_5_buyers')
    if m['roc_auc'] is None or m['roc_auc'] < 0.65: reasons.append('roc_auc_undefined_or_below_0.65')
    if m['average_precision'] < m['prevalence'] + 0.05: reasons.append('average_precision_not_above_prevalence_plus_0.05')
    if m['precision'] < max(0.30, 2*m['prevalence']): reasons.append('insufficient_precision_lift')
    if m['recall'] < 0.30: reasons.append('recall_below_0.30')
    if not 0 < m['alert_rate'] <= 0.35: reasons.append('outside_review_budget')
    if m['brier'] > dummy_brier: reasons.append('brier_worse_than_prior_baseline')
    return reasons


def describe(part):
    return {'samples': len(part), 'buyers': len({r['buyer_id'] for r in part}),
            'labels': dict(Counter(r['target'] for r in part)),
            'from': min(r['cutoff'] for r in part).isoformat(), 'to': max(r['cutoff'] for r in part).isoformat()}


def main(output, publish=False, include_catboost=False):
    output = Path(output).resolve()
    output.mkdir(parents=True, exist_ok=True)
    records = db.load_training_records()
    train, validation, test = split_three_ways(records)
    arrays = lambda part: (np.array([r['features'] for r in part]), np.array([r['target'] for r in part]))
    xt, yt = arrays(train); xv, yv = arrays(validation); xe, ye = arrays(test)
    report = {'created_at': datetime.now(timezone.utc).isoformat(), 'contract': FEATURE_CONTRACT,
              'feature_columns': FEATURE_COLUMNS, 'sklearn_version': sklearn.__version__,
              'dataset_sha256': hashlib.sha256(json.dumps(records, default=str, sort_keys=True).encode()).hexdigest(),
              'target': 'At least one adverse order status event in the following 14 days; not a fraud label',
              'protocol': 'Fixed SHA256 buyer groups 60/20/20; date boundaries 55%/80%; 14-day label embargo; no resampling',
              'scope': 'Local project dataset; live operational effectiveness not established',
              'pilot_policy': {'min_training_positives':10,'min_validation_and_test_positives':5,'min_partition_buyers':5,'min_roc_auc':0.65,'min_ap_lift':0.05,'min_precision':0.30,'min_precision_prevalence_multiple':2,'min_recall':0.30,'max_alert_rate':0.35,'brier_no_worse_than_prior':True},
              'splits': {name: describe(part) for name, part in [('train', train), ('validation', validation), ('test', test)]},
              'models': [], 'published': False}
    fitted = {}
    if include_catboost:
        import catboost
        report['catboost_version'] = catboost.__version__
        report['catboost_feature_scope'] = 'Same nine numeric behavior features; no categorical features added'
    for name, model in candidates(include_catboost).items():
        started = perf_counter()
        with warnings.catch_warnings(record=True) as captured:
            warnings.simplefilter('always', ConvergenceWarning)
            model.fit(xt, yt)
        pv = model.predict_proba(xv)[:, 1]
        threshold = choose_threshold(yv, pv) if name != 'DummyPrior' else 0.5
        fitted[name] = model
        row = {'name': name, 'threshold': threshold, 'validation': metrics(yv, pv, threshold), 'fit_seconds': round(perf_counter()-started, 4),
               'model_specification': model.get_params() if name.startswith('CatBoost') else repr(model),
               'convergence_warnings': [str(w.message) for w in captured if issubclass(w.category, ConvergenceWarning)]}
        report['models'].append(row)
        print(f'Fitted {name}: validation AP={row["validation"]["average_precision"]:.3f}', flush=True)
    # Freeze selection before the test set is evaluated. Never switch to a
    # different algorithm because its reported test score happens to be higher.
    winner = max((r for r in report['models'] if r['name'] != 'DummyPrior'),
                 key=lambda r: (r['validation']['average_precision'], r['validation']['roc_auc'], -r['validation']['brier'])) if len(set(yv)) == 2 else None
    report['selected_on_validation'] = winner['name'] if winner else None
    for row in report['models']:
        row['test'] = metrics(ye, fitted[row['name']].predict_proba(xe)[:, 1], row['threshold'])
    baseline = report['models'][0]
    reasons = ['validation:'+r for r in gate(winner['validation'], validation, baseline['validation']['brier'])] if winner else ['validation_has_only_one_class_no_valid_model_selection']
    if winner:
        reasons += ['test:'+r for r in gate(winner['test'], test, baseline['test']['brier'])]
    if sum(yt) < 10: reasons.append('fewer_than_10_training_positives')
    if winner and winner['convergence_warnings']: reasons.append('selected_model_not_converged')
    report['publication_gate'] = {'eligible_for_local_pilot': not reasons, 'reasons': reasons,
                                  'production_ready': False, 'note': 'Pilot gates are project policy, not a production certification'}
    if publish and not reasons:
        version = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S')+'-'+uuid4().hex[:12]
        MODEL_DIR.mkdir(parents=True, exist_ok=True)
        target, temporary = MODEL_DIR / f'{version}.joblib', MODEL_DIR / f'{version}.tmp'
        def save(model_id):
            bundle = {'model': fitted[winner['name']], 'model_id': model_id, 'version': version,
                      'feature_columns': FEATURE_COLUMNS, 'feature_contract': FEATURE_CONTRACT,
                      'algorithm': winner['name'], 'decision_threshold': winner['threshold'],
                      'evaluation': report, 'scope': 'local_pilot'}
            joblib.dump(bundle, temporary)
            loaded = joblib.load(temporary)
            if not np.allclose(loaded['model'].predict_proba(xe[:1]), fitted[winner['name']].predict_proba(xe[:1])):
                raise ValueError('Artifact roundtrip mismatch')
            os.replace(temporary, target)
            return str(target)
        try:
            model_id = db.record_training_run(version, winner['test'], train, test, save, winner['name'])
            report.update(published=True, model_id=model_id, version=version)
        except Exception:
            temporary.unlink(missing_ok=True); target.unlink(missing_ok=True)
            raise
    (output/'comparison.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf-8')
    with (output/'comparison.csv').open('w', newline='', encoding='utf-8-sig') as file:
        fields = ['model', 'partition', 'threshold', 'accuracy', 'precision', 'recall', 'f1', 'roc_auc', 'average_precision', 'brier', 'alert_rate', 'prevalence']
        writer = csv.DictWriter(file, fieldnames=fields); writer.writeheader()
        for row in report['models']:
            for part in ['validation', 'test']:
                writer.writerow({'model': row['name'], 'partition': part, 'threshold': row['threshold'], **{k:v for k,v in row[part].items() if k != 'confusion_matrix'}})
    print(json.dumps({'selected':winner['name'] if winner else None, 'test':winner['test'] if winner else None, **report['publication_gate'], 'published':report['published'], 'output':str(output)}, indent=2))
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', default=str(ROOT/'.local'/'risk-benchmark'))
    parser.add_argument('--publish', action='store_true')
    parser.add_argument('--catboost', action='store_true', help='Include CatBoost and class-balanced CatBoost; requires optional dependencies')
    args = parser.parse_args()
    main(args.output, args.publish, args.catboost)

"""Event-based training/serving and transactional model publication."""
from datetime import datetime, timedelta, timezone
from config import FEATURE_COLUMNS, FEATURE_CONTRACT
from postgres_dbapi import connect as _connect
from ml.features import ORDERS_SQL, HISTORY_SQL, HORIZON_DAYS, MIN_OBSERVED_OUTCOMES, features_at, future_label, snapshot_cutoff, timelines



def load_training_records():
    with _connect() as conn, conn.cursor() as cur:
        cur.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ')
        cur.execute(ORDERS_SQL)
        orders = cur.fetchall()
        cur.execute(HISTORY_SQL)
        events = cur.fetchall()
        cur.execute('SELECT buyer_id, feature_date FROM buyer_features ORDER BY feature_date, buyer_id')
        snapshots = cur.fetchall()
    buyers = timelines(orders, events)
    observed = [event['created_at'] for event in events] + [order['created_at'] for order in orders]
    if not observed:
        raise ValueError('No observed order events for supervised training')
    observed_until = min(max(observed), datetime.now(timezone.utc))
    records = []
    for snapshot in snapshots:
        cutoff = snapshot_cutoff(snapshot['feature_date'])
        if cutoff + timedelta(days=HORIZON_DAYS) > observed_until:
            continue  # outcomes have not matured; never label censored windows as clean
        buyer_id = str(snapshot['buyer_id'])
        history = buyers.get(buyer_id, [])
        feature = features_at(history, cutoff)
        if feature['observed_outcomes'] < MIN_OBSERVED_OUTCOMES:
            continue
        records.append({'buyer_id': buyer_id, 'cutoff': cutoff,
                        'features': [float(feature[column]) for column in FEATURE_COLUMNS],
                        'target': future_label(history, cutoff)})
    return records


def load_buyer_features(buyer_id, exclude_order_id=None, cutoff=None):
    with _connect() as conn, conn.cursor() as cur:
        cur.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ')
        query = ORDERS_SQL.replace('ORDER BY o.created_at, o.id', 'WHERE o.buyer_id = %s ORDER BY o.created_at, o.id')
        cur.execute(query, (buyer_id,))
        orders = cur.fetchall()
        cur.execute('SELECT h.id, h.order_id, h.new_status, h.created_at FROM order_status_history h JOIN orders o ON o.id = h.order_id WHERE o.buyer_id = %s ORDER BY h.created_at, h.id', (buyer_id,))
        events = cur.fetchall()
    orders = [order for order in orders if order['id'] != exclude_order_id]
    history = timelines(orders, events).get(str(buyer_id), [])
    features = features_at(history, cutoff or datetime.now(timezone.utc))
    return features if features['observed_outcomes'] >= MIN_OBSERVED_OUTCOMES else None


def get_active_model():
    with _connect() as conn, conn.cursor() as cur:
        cur.execute("SELECT id, version, model_path FROM ml_models WHERE model_name = 'risk_classifier' AND is_active = true ORDER BY created_at DESC LIMIT 1")
        return cur.fetchone()


def write_prediction(result):
    with _connect() as conn, conn.cursor() as cur:
        if result.get('order_id') is not None:
            cur.execute('SELECT id FROM orders WHERE id = %s AND buyer_id = %s', (result['order_id'], result['buyer_id']))
            if cur.fetchone() is None:
                raise ValueError('Order does not belong to buyer')
        cur.execute('INSERT INTO risk_predictions (buyer_id, order_id, model_id, risk_probability, risk_score, risk_level) VALUES (%s,%s,%s,%s,%s,%s) RETURNING id,predicted_at',
                    (result['buyer_id'], result.get('order_id'), result['model_id'], result['risk_probability'], result['risk_score'], result['risk_level']))
        saved = cur.fetchone()
        prediction_id = saved['id']
        for exp in result['explanations']:
            cur.execute('INSERT INTO risk_explanations (prediction_id, feature_name, feature_value, impact_value, impact_direction, description) VALUES (%s,%s,%s,%s,%s,%s)',
                        (prediction_id, exp['feature_name'], exp['feature_value'], None, 'NEUTRAL', exp['description']))
        recommendation = None
        if result['risk_level'] in ('HIGH', 'CRITICAL'):
            action = 'FLAG_FOR_REVIEW'
            title = 'Kiểm tra buyer trước khi xử lý đơn hàng'
            cur.execute('INSERT INTO recommendations (prediction_id, action_type, title, description) VALUES (%s,%s,%s,%s) RETURNING id',
                        (prediction_id, action, title, f"Model risk_classifier {result['model_version']}: {result['risk_score']}/100"))
            recommendation = {'id': cur.fetchone()['id'], 'action_type': action, 'title': title}
    prediction = {'id': prediction_id, 'buyer_id': result['buyer_id'], 'order_id': result.get('order_id'), 'model_id': result['model_id'],
                  'risk_probability': result['risk_probability'], 'risk_score': result['risk_score'], 'risk_level': result['risk_level'], 'risk_explanations': result['explanations'], 'predicted_at': saved['predicted_at'].isoformat(),
                  'ml_models': {'model_name': 'risk_classifier', 'version': result['model_version'], 'algorithm': result.get('algorithm')}}
    return {'prediction': prediction, 'recommendation': recommendation,
            'source': result.get('source'), 'feature_contract': result.get('feature_contract'),
            'assessed_at': result.get('assessed_at'), 'scope': result.get('scope'),
            'decision_threshold': result.get('decision_threshold')}


def record_training_run(version, metrics, train, test, publish, algorithm='GradientBoostingClassifier'):
    # The previous active artifact remains available until this transaction commits.
    with _connect() as conn, conn.cursor() as cur:
        cur.execute("SELECT pg_advisory_xact_lock(hashtext('risk_classifier'))")
        cur.execute("INSERT INTO ml_models (model_name, algorithm, version, accuracy, precision_score, recall_score, f1_score, roc_auc, is_active) VALUES ('risk_classifier',%s,%s,%s,%s,%s,%s,%s,false) RETURNING id",
                    (algorithm, version, metrics['accuracy'], metrics['precision'], metrics['recall'], metrics['f1'], metrics['roc_auc']))
        model_id = cur.fetchone()['id']
        model_path = publish(model_id)
        cur.execute("INSERT INTO ml_training_runs (model_id,dataset_version,feature_date_from,feature_date_to,training_samples,testing_samples,started_at,completed_at,status) VALUES (%s,%s,%s,%s,%s,%s,CURRENT_TIMESTAMP,CURRENT_TIMESTAMP,'SUCCESS')",
                    (model_id, FEATURE_CONTRACT, min(row['cutoff'] for row in train).date(), max(row['cutoff'] for row in test).date(), len(train), len(test)))
        cur.execute("UPDATE ml_models SET is_active = false WHERE model_name = 'risk_classifier' AND is_active = true")
        cur.execute('UPDATE ml_models SET is_active = true, model_path = %s WHERE id = %s', (model_path, model_id))
    return model_id

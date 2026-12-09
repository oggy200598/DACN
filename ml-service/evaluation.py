"""Disjoint buyers, forward holdout and a label-horizon embargo."""
import hashlib
from datetime import timedelta
from ml.features import HORIZON_DAYS


def split_records(records):
    buyers = sorted({row['buyer_id'] for row in records}, key=lambda value: hashlib.sha256(value.encode()).hexdigest())
    dates = sorted({row['cutoff'] for row in records})
    if len(buyers) < 5 or len(dates) < 3:
        raise ValueError('Need at least 5 buyers and 3 snapshot dates for holdout evaluation')
    heldout = set(buyers[-max(1, len(buyers) // 5):])
    split_at = dates[min(len(dates) - 1, max(1, int(len(dates) * 0.8)))]
    train = [row for row in records if row['buyer_id'] not in heldout and row['cutoff'] + timedelta(days=HORIZON_DAYS) <= split_at]
    test = [row for row in records if row['buyer_id'] in heldout and row['cutoff'] >= split_at]
    if len(train) < 20 or len(test) < 10 or len({row['target'] for row in train}) < 2 or len({row['target'] for row in test}) < 2:
        raise ValueError('Insufficient mature samples or outcome classes in temporal/buyer holdout; no model published')
    return train, test


def split_three_ways(records):
    """Frozen protocol: separate buyers AND forward time with label embargoes.

    Boundaries use only dates/IDs, never labels. Test is not used for choosing
    algorithms, hyperparameters or thresholds.
    """
    buyers = sorted({r['buyer_id'] for r in records}, key=lambda b: hashlib.sha256(b.encode()).hexdigest())
    dates = sorted({r['cutoff'] for r in records})
    if len(buyers) < 15 or len(dates) < 30:
        raise ValueError('Need >=15 buyers and >=30 snapshot dates for three-way evaluation')
    group_size = max(1, len(buyers) // 5)
    test_buyers, validation_buyers = set(buyers[-group_size:]), set(buyers[-2*group_size:-group_size])
    validation_at, test_at = dates[int(len(dates)*0.55)], dates[int(len(dates)*0.80)]
    train = [r for r in records if r['buyer_id'] not in test_buyers | validation_buyers and r['cutoff'] + timedelta(days=HORIZON_DAYS) <= validation_at]
    validation = [r for r in records if r['buyer_id'] in validation_buyers and validation_at <= r['cutoff'] and r['cutoff'] + timedelta(days=HORIZON_DAYS) <= test_at]
    test = [r for r in records if r['buyer_id'] in test_buyers and r['cutoff'] >= test_at]
    if len(train) < 20 or len({r['target'] for r in train}) < 2:
        raise ValueError('Insufficient training data; do not relax split to improve results')
    if not validation or not test:
        raise ValueError('Empty validation/test partition; cannot evaluate this dataset')
    return train, validation, test

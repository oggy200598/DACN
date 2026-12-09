"""Shared ML/data-generation configuration."""
from __future__ import annotations

import os
from pathlib import Path

from dotenv import load_dotenv

PROJECT_ROOT = Path(__file__).resolve().parents[1]
BACKEND_ENV = PROJECT_ROOT / "backend" / ".env"

load_dotenv(BACKEND_ENV)

DATA_DIR = PROJECT_ROOT / "ml" / "data" / "processed"
BUYER_RISK_PARQUET = DATA_DIR / "buyer_risk_dataset_v3.parquet"
BUYER_RISK_CSV = DATA_DIR / "buyer_risk_dataset_v3.csv"


def get_database_url() -> str:
    """Return the PostgreSQL SQLAlchemy URL using backend configuration."""
    url = os.environ.get('DATABASE_URL', '')
    if not url.startswith(('postgresql://', 'postgres://')):
        raise RuntimeError('DATABASE_URL must point to PostgreSQL')
    return 'postgresql+psycopg2://' + url.split('://', 1)[1]

"""Transactional PostgreSQL connection with dictionary rows."""
from contextlib import contextmanager
import os
import psycopg2
from psycopg2.extras import RealDictCursor, register_uuid


@contextmanager
def connect():
    url = os.environ.get('DATABASE_URL', '')
    if not url.startswith(('postgresql://', 'postgres://')):
        raise RuntimeError('DATABASE_URL must point to PostgreSQL')
    raw = psycopg2.connect(url, cursor_factory=RealDictCursor, connect_timeout=10)
    register_uuid(conn_or_curs=raw)
    try:
        with raw:
            yield raw
    finally:
        raw.close()

import os
import psycopg2
from psycopg2.extras import RealDictCursor
from dotenv import load_dotenv

load_dotenv()


def get_connection():
    """Создает прямое подключение к PostgreSQL (без ORM)."""
    return psycopg2.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=os.getenv("DB_PORT", "5432"),
        dbname=os.getenv("DB_NAME", "gamedb"),
        user=os.getenv("DB_USER", "db_user"),
        password=os.getenv("DB_PASSWORD", ""),
        cursor_factory=RealDictCursor,
    )


def query_all(sql, params=None):
    """Выполняет SELECT-запрос и возвращает список словарей."""
    with get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params or ())
            return cur.fetchall()


def query_one(sql, params=None):
    """Выполняет SELECT-запрос и возвращает одну строку (или None)."""
    with get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params or ())
            return cur.fetchone()


def execute(sql, params=None):
    """Выполняет INSERT / UPDATE / DELETE / CALL с коммитом."""
    with get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, params or ())
        conn.commit()


def log_action(usr_id, action, ip_address, description):
    """Записывает событие в журнал аудита ActionLog."""
    if not usr_id:
        return
    execute(
        """
        INSERT INTO ActionLog (log_usr_id, log_action, log_ip_address, log_description)
        VALUES (%s, %s, %s, %s)
        """,
        (usr_id, action, ip_address or "127.0.0.1", description),
    )

from __future__ import annotations

import sqlite3
from contextlib import contextmanager
from pathlib import Path

from app.config import settings

SCHEMA = """
CREATE TABLE IF NOT EXISTS passages (
  id TEXT PRIMARY KEY,
  scene TEXT NOT NULL,
  body TEXT NOT NULL,
  body_with_readings TEXT NOT NULL,
  tokens_json TEXT NOT NULL,
  difficulty INTEGER NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS attempts (
  id TEXT PRIMARY KEY,
  client_attempt_id TEXT UNIQUE,
  passage_id TEXT NOT NULL,
  translation TEXT NOT NULL,
  marked_words_json TEXT NOT NULL,
  grade_json TEXT,
  score INTEGER,
  status TEXT NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY(passage_id) REFERENCES passages(id)
);

CREATE TABLE IF NOT EXISTS notes (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  jp TEXT NOT NULL,
  reading TEXT NOT NULL,
  meaning TEXT NOT NULL,
  example TEXT,
  source TEXT,
  added_at TEXT NOT NULL,
  ease REAL NOT NULL DEFAULT 2.5,
  interval_days INTEGER NOT NULL DEFAULT 0,
  due TEXT NOT NULL,
  lapses INTEGER NOT NULL DEFAULT 0,
  reviewed_ok INTEGER NOT NULL DEFAULT 0,
  audio_mime TEXT,
  UNIQUE(kind, jp)
);

CREATE TABLE IF NOT EXISTS quizzes (
  id TEXT PRIMARY KEY,
  created_at TEXT NOT NULL,
  status TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS quiz_items (
  id TEXT PRIMARY KEY,
  quiz_id TEXT NOT NULL,
  note_id TEXT,
  item_type TEXT NOT NULL,
  prompt TEXT NOT NULL,
  prompt_with_reading TEXT NOT NULL,
  answer TEXT NOT NULL,
  choices_json TEXT,
  FOREIGN KEY(quiz_id) REFERENCES quizzes(id)
);

CREATE TABLE IF NOT EXISTS quiz_attempts (
  id TEXT PRIMARY KEY,
  quiz_id TEXT NOT NULL,
  answers_json TEXT NOT NULL,
  score INTEGER NOT NULL,
  total INTEGER NOT NULL,
  detail_json TEXT NOT NULL,
  created_at TEXT NOT NULL
);
"""


def connect() -> sqlite3.Connection:
    path = Path(settings.database_path)
    path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(path, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


@contextmanager
def get_db():
    conn = connect()
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def init_db() -> None:
    with get_db() as conn:
        conn.executescript(SCHEMA)
        columns = {row["name"] for row in conn.execute("PRAGMA table_info(notes)").fetchall()}
        if "audio_mime" not in columns:
            conn.execute("ALTER TABLE notes ADD COLUMN audio_mime TEXT")

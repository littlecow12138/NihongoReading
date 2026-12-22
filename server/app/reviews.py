from __future__ import annotations

import sqlite3
from datetime import date, timedelta

from app.notes import row_to_note, today


def due_words(conn: sqlite3.Connection) -> list[dict]:
    rows = conn.execute(
        """
        SELECT * FROM notes
        WHERE kind = 'word' AND due <= ?
        ORDER BY CASE WHEN interval_days = 0 THEN 0 ELSE 1 END, lapses DESC, added_at DESC
        LIMIT 20
        """,
        (today(),),
    ).fetchall()
    if rows:
        return [row_to_note(row) for row in rows]
    fallback = conn.execute(
        """
        SELECT * FROM notes
        WHERE kind = 'word' AND reviewed_ok = 0
        ORDER BY added_at DESC
        LIMIT 5
        """
    ).fetchall()
    return [row_to_note(row) for row in fallback]


def apply_rating(conn: sqlite3.Connection, note_id: str, rating: str) -> dict:
    row = conn.execute("SELECT * FROM notes WHERE id = ?", (note_id,)).fetchone()
    if not row:
        raise KeyError(note_id)
    ease = float(row["ease"])
    interval = int(row["interval_days"])
    lapses = int(row["lapses"])
    reviewed_ok = int(row["reviewed_ok"])
    if rating == "forgot":
        lapses += 1
        interval = 0
        due = (date.today() + timedelta(days=1)).isoformat()
        reviewed_ok = 0
    elif rating == "fuzzy":
        interval = 1
        due = (date.today() + timedelta(days=1)).isoformat()
    else:
        if interval <= 0:
            interval = 3
        else:
            interval = max(1, round(interval * ease))
        ease = min(2.8, max(1.3, ease + 0.05))
        due = (date.today() + timedelta(days=interval)).isoformat()
        reviewed_ok = 1
    conn.execute(
        """
        UPDATE notes
        SET ease = ?, interval_days = ?, due = ?, lapses = ?, reviewed_ok = ?
        WHERE id = ?
        """,
        (ease, interval, due, lapses, reviewed_ok, note_id),
    )
    updated = conn.execute("SELECT * FROM notes WHERE id = ?", (note_id,)).fetchone()
    return row_to_note(updated)

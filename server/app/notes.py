from __future__ import annotations

import sqlite3
import uuid
from datetime import date

from app.audio import audio_file, ensure_note_audio
from app.schemas import NoteDraft


def today() -> str:
    return date.today().isoformat()


def row_to_note(row: sqlite3.Row) -> dict:
    return {
        "id": row["id"],
        "kind": row["kind"],
        "jp": row["jp"],
        "reading": row["reading"],
        "meaning": row["meaning"],
        "example": row["example"],
        "source": row["source"],
        "added_at": row["added_at"],
        "ease": row["ease"],
        "interval_days": row["interval_days"],
        "due": row["due"],
        "lapses": row["lapses"],
        "has_audio": bool(row["audio_mime"] if "audio_mime" in row.keys() else None) or audio_file(row["id"]) is not None,
        "audio_mime": row["audio_mime"] if "audio_mime" in row.keys() else None,
    }


def upsert_notes(
    conn: sqlite3.Connection,
    drafts: list[NoteDraft],
    source: str,
    mark_miss: bool = True,
) -> list[dict]:
    saved: list[dict] = []
    for draft in drafts:
        jp = draft.jp.strip()
        if not jp:
            continue
        existing = conn.execute(
            "SELECT * FROM notes WHERE kind = ? AND jp = ?",
            (draft.kind, jp),
        ).fetchone()
        if existing:
            reading = draft.reading.strip() or existing["reading"]
            if reading == jp and existing["reading"] and existing["reading"] != jp:
                reading = existing["reading"]
            if mark_miss:
                conn.execute(
                    "UPDATE notes SET lapses = lapses + 1, due = ?, meaning = ?, reading = ?, example = COALESCE(?, example), source = COALESCE(?, source) WHERE id = ?",
                    (today(), draft.meaning, reading, draft.example, source, existing["id"]),
                )
            else:
                conn.execute(
                    "UPDATE notes SET meaning = ?, reading = ?, example = COALESCE(?, example), source = COALESCE(source, ?) WHERE id = ?",
                    (draft.meaning, reading, draft.example, source, existing["id"]),
                )
            ensure_note_audio(
                conn,
                existing["id"],
                reading,
                jp,
                draft.audio_base64,
                draft.audio_mime,
                synthesize=False,
            )
            row = conn.execute("SELECT * FROM notes WHERE id = ?", (existing["id"],)).fetchone()
        else:
            note_id = f"{draft.kind[0]}-{uuid.uuid4().hex[:8]}"
            conn.execute(
                """
                INSERT INTO notes (id, kind, jp, reading, meaning, example, source, added_at, ease, interval_days, due, lapses, reviewed_ok)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, 2.5, 0, ?, ?, 0)
                """,
                (
                    note_id,
                    draft.kind,
                    jp,
                    draft.reading.strip() or jp,
                    draft.meaning.strip(),
                    draft.example,
                    source,
                    today(),
                    today(),
                    0,
                ),
            )
            ensure_note_audio(
                conn,
                note_id,
                draft.reading.strip() or jp,
                jp,
                draft.audio_base64,
                draft.audio_mime,
                synthesize=False,
            )
            row = conn.execute("SELECT * FROM notes WHERE id = ?", (note_id,)).fetchone()
        saved.append(row_to_note(row))
    return saved


def list_notes(conn: sqlite3.Connection, kind: str | None, query: str | None) -> list[dict]:
    sql = "SELECT * FROM notes WHERE 1=1"
    params: list[str] = []
    if kind:
        sql += " AND kind = ?"
        params.append(kind)
    if query:
        sql += " AND (jp LIKE ? OR reading LIKE ? OR meaning LIKE ?)"
        like = f"%{query}%"
        params.extend([like, like, like])
    sql += " ORDER BY added_at DESC, jp"
    return [row_to_note(row) for row in conn.execute(sql, params).fetchall()]


def get_note(conn: sqlite3.Connection, note_id: str) -> dict | None:
    row = conn.execute("SELECT * FROM notes WHERE id = ?", (note_id,)).fetchone()
    return row_to_note(row) if row else None


def bump_lapse(conn: sqlite3.Connection, note_id: str) -> None:
    conn.execute(
        "UPDATE notes SET lapses = lapses + 1, due = ?, interval_days = 0 WHERE id = ?",
        (today(), note_id),
    )

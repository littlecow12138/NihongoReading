from __future__ import annotations

import json
import random
import sqlite3
import uuid
from datetime import datetime, timezone

from app.notes import bump_lapse, row_to_note


def _choices(correct: str, pool: list[str]) -> list[str]:
    others = [item for item in pool if item != correct]
    random.shuffle(others)
    options = [correct] + others[:2]
    random.shuffle(options)
    return options


def create_quiz(conn: sqlite3.Connection) -> dict:
    notes = [row_to_note(row) for row in conn.execute("SELECT * FROM notes").fetchall()]
    if len(notes) < 1:
        raise ValueError("还没有笔记，先在 Cursor 里完成一组练习")
    ranked = sorted(notes, key=lambda item: (-item["lapses"], item["due"]))
    picked = ranked[:8]
    meanings = [item["meaning"] for item in notes]
    quiz_id = uuid.uuid4().hex
    conn.execute(
        "INSERT INTO quizzes (id, created_at, status) VALUES (?, ?, ?)",
        (quiz_id, datetime.now(timezone.utc).isoformat(), "open"),
    )
    items = []
    for index, note in enumerate(picked):
        item_id = uuid.uuid4().hex
        reading_label = f"{note['jp']}（{note['reading']}）" if note.get("reading") else note["jp"]
        if note["kind"] == "phrase":
            item_type = "phrase"
            cut = max(1, len(note["jp"]) // 2)
            head = note["jp"][:cut]
            answer = note["jp"][cut:] or note["jp"]
            prompt = f"补全固定搭配：{head}……"
            prompt_r = f"{prompt} 读音：{note['reading']}"
            choices = None
        elif index % 2 == 1:
            item_type = "reading"
            prompt = f"写出假名或汉字：{note['meaning']}"
            prompt_r = prompt
            answer = note["reading"]
            choices = None
        else:
            item_type = "meaning"
            prompt = note["jp"]
            prompt_r = reading_label
            answer = note["meaning"]
            choices = _choices(note["meaning"], meanings) if len(meanings) >= 3 else None
        conn.execute(
            """
            INSERT INTO quiz_items (id, quiz_id, note_id, item_type, prompt, prompt_with_reading, answer, choices_json)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                item_id,
                quiz_id,
                note["id"],
                item_type,
                prompt,
                prompt_r,
                answer,
                json.dumps(choices, ensure_ascii=False) if choices else None,
            ),
        )
        items.append(
            {
                "id": item_id,
                "item_type": item_type,
                "prompt": prompt,
                "prompt_with_reading": prompt_r,
                "choices": choices,
                "note_id": note["id"],
                "jp": note["jp"],
                "reading": note["reading"],
            }
        )
    return {"id": quiz_id, "items": items}


def get_quiz(conn: sqlite3.Connection, quiz_id: str) -> dict | None:
    quiz = conn.execute("SELECT * FROM quizzes WHERE id = ?", (quiz_id,)).fetchone()
    if not quiz:
        return None
    items = []
    for row in conn.execute("SELECT * FROM quiz_items WHERE quiz_id = ?", (quiz_id,)).fetchall():
        note = None
        if row["note_id"]:
            note_row = conn.execute("SELECT jp, reading FROM notes WHERE id = ?", (row["note_id"],)).fetchone()
            if note_row:
                note = note_row
        items.append(
            {
                "id": row["id"],
                "item_type": row["item_type"],
                "prompt": row["prompt"],
                "prompt_with_reading": row["prompt_with_reading"],
                "choices": json.loads(row["choices_json"]) if row["choices_json"] else None,
                "note_id": row["note_id"],
                "jp": note["jp"] if note else None,
                "reading": note["reading"] if note else None,
            }
        )
    return {"id": quiz_id, "items": items}


def submit_quiz(conn: sqlite3.Connection, quiz_id: str, answers: dict[str, str]) -> dict:
    items = conn.execute("SELECT * FROM quiz_items WHERE quiz_id = ?", (quiz_id,)).fetchall()
    if not items:
        raise KeyError(quiz_id)
    detail = []
    score = 0
    for item in items:
        given = (answers.get(item["id"]) or "").strip()
        correct = given == item["answer"]
        if correct:
            score += 1
        elif item["note_id"]:
            bump_lapse(conn, item["note_id"])
        detail.append(
            {
                "id": item["id"],
                "correct": correct,
                "expected": item["answer"],
                "given": given,
                "prompt_with_reading": item["prompt_with_reading"],
            }
        )
    attempt_id = uuid.uuid4().hex
    conn.execute(
        """
        INSERT INTO quiz_attempts (id, quiz_id, answers_json, score, total, detail_json, created_at)
        VALUES (?, ?, ?, ?, ?, ?, ?)
        """,
        (
            attempt_id,
            quiz_id,
            json.dumps(answers, ensure_ascii=False),
            score,
            len(items),
            json.dumps(detail, ensure_ascii=False),
            datetime.now(timezone.utc).isoformat(),
        ),
    )
    conn.execute("UPDATE quizzes SET status = 'submitted' WHERE id = ?", (quiz_id,))
    return {"id": attempt_id, "quiz_id": quiz_id, "score": score, "total": len(items), "detail": detail}

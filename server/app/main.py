from __future__ import annotations

import json
import uuid
from datetime import datetime, timezone

from fastapi import Depends, FastAPI, HTTPException, Query

from app.auth import require_token
from app.db import get_db, init_db
from app.llm import LlmError, generate_passage, grade_attempt
from app.notes import get_note, list_notes, upsert_notes
from app.quizzes import create_quiz, get_quiz, submit_quiz
from app.reviews import apply_rating, due_words
from app.schemas import AttemptIn, HomeOut, PassageOut, QuizSubmitIn, ReviewIn

app = FastAPI(title="NihongoReading")


@app.on_event("startup")
def startup() -> None:
    init_db()


def _passage_out(row, set_number: int) -> PassageOut:
    return PassageOut(
        id=row["id"],
        scene=row["scene"],
        body=row["body"],
        body_with_readings=row["body_with_readings"],
        tokens=json.loads(row["tokens_json"]),
        difficulty=row["difficulty"],
        set_number=set_number,
    )


def _set_number(conn) -> int:
    count = conn.execute("SELECT COUNT(*) AS n FROM passages").fetchone()["n"]
    return int(count) + 1


@app.get("/v1/health")
def health() -> dict:
    return {"ok": True}


@app.get("/v1/home", dependencies=[Depends(require_token)])
def home() -> HomeOut:
    with get_db() as conn:
        due_count = len(due_words(conn))
        notes_count = conn.execute("SELECT COUNT(*) AS n FROM notes").fetchone()["n"]
        set_number = conn.execute("SELECT COUNT(*) AS n FROM passages").fetchone()["n"]
        current = conn.execute(
            """
            SELECT p.* FROM passages p
            LEFT JOIN attempts a ON a.passage_id = p.id AND a.status = 'graded'
            WHERE a.id IS NULL
            ORDER BY p.created_at DESC
            LIMIT 1
            """
        ).fetchone()
        passage = _passage_out(current, max(set_number, 1)) if current else None
        return HomeOut(
            due_count=due_count,
            notes_count=notes_count,
            set_number=max(set_number, 1),
            current_passage=passage,
        )


@app.post("/v1/passages/next", dependencies=[Depends(require_token)])
def next_passage() -> PassageOut:
    with get_db() as conn:
        current = conn.execute(
            """
            SELECT p.* FROM passages p
            LEFT JOIN attempts a ON a.passage_id = p.id AND a.status = 'graded'
            WHERE a.id IS NULL
            ORDER BY p.created_at DESC
            LIMIT 1
            """
        ).fetchone()
        set_number = conn.execute("SELECT COUNT(*) AS n FROM passages").fetchone()["n"]
        if current:
            return _passage_out(current, max(set_number, 1))
        known = [
            row["jp"]
            for row in conn.execute(
                "SELECT jp FROM notes WHERE reviewed_ok = 1 ORDER BY added_at DESC LIMIT 20"
            ).fetchall()
        ]
        mistakes = [
            row["jp"]
            for row in conn.execute(
                "SELECT jp FROM notes WHERE lapses > 0 ORDER BY lapses DESC LIMIT 12"
            ).fetchall()
        ]
        next_set = set_number + 1
    try:
        generated = generate_passage(next_set, known, mistakes)
    except LlmError as exc:
        raise HTTPException(status_code=502, detail=str(exc)) from exc
    passage_id = uuid.uuid4().hex
    with get_db() as conn:
        conn.execute(
            """
            INSERT INTO passages (id, scene, body, body_with_readings, tokens_json, difficulty, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            (
                passage_id,
                generated["scene"],
                generated["body"],
                generated["body_with_readings"],
                json.dumps(generated["tokens"], ensure_ascii=False),
                next_set,
                datetime.now(timezone.utc).isoformat(),
            ),
        )
        row = conn.execute("SELECT * FROM passages WHERE id = ?", (passage_id,)).fetchone()
        return _passage_out(row, next_set)


@app.post("/v1/attempts", dependencies=[Depends(require_token)])
def submit_attempt(payload: AttemptIn) -> dict:
    with get_db() as conn:
        existing = None
        if payload.client_attempt_id:
            existing = conn.execute(
                "SELECT * FROM attempts WHERE client_attempt_id = ?",
                (payload.client_attempt_id,),
            ).fetchone()
            if existing and existing["status"] == "graded":
                return _attempt_response(conn, existing)
        passage = conn.execute("SELECT * FROM passages WHERE id = ?", (payload.passage_id,)).fetchone()
        if not passage:
            raise HTTPException(status_code=404, detail="找不到这篇短文")
        if existing:
            attempt_id = existing["id"]
            conn.execute(
                "UPDATE attempts SET translation = ?, marked_words_json = ?, status = 'pending' WHERE id = ?",
                (payload.translation, json.dumps(payload.marked_words, ensure_ascii=False), attempt_id),
            )
        else:
            attempt_id = uuid.uuid4().hex
            conn.execute(
                """
                INSERT INTO attempts (id, client_attempt_id, passage_id, translation, marked_words_json, status, created_at)
                VALUES (?, ?, ?, ?, ?, 'pending', ?)
                """,
                (
                    attempt_id,
                    payload.client_attempt_id,
                    payload.passage_id,
                    payload.translation,
                    json.dumps(payload.marked_words, ensure_ascii=False),
                    datetime.now(timezone.utc).isoformat(),
                ),
            )
        passage_data = {
            "body": passage["body"],
            "body_with_readings": passage["body_with_readings"],
            "scene": passage["scene"],
        }
        set_number = passage["difficulty"]
        scene = passage["scene"]
    try:
        grade = grade_attempt(passage_data, payload.translation, payload.marked_words)
    except LlmError as exc:
        with get_db() as conn:
            conn.execute("UPDATE attempts SET status = 'failed' WHERE id = ?", (attempt_id,))
        raise HTTPException(status_code=502, detail=str(exc)) from exc
    with get_db() as conn:
        source = f"第{set_number}组 · {scene}"
        new_notes = upsert_notes(conn, grade.notes, source)
        conn.execute(
            "UPDATE attempts SET status = 'graded', score = ?, grade_json = ? WHERE id = ?",
            (grade.score, grade.model_dump_json(), attempt_id),
        )
        row = conn.execute("SELECT * FROM attempts WHERE id = ?", (attempt_id,)).fetchone()
        result = _attempt_response(conn, row)
        result["new_notes"] = new_notes
        return result


def _attempt_response(conn, row) -> dict:
    grade = json.loads(row["grade_json"]) if row["grade_json"] else None
    return {
        "id": row["id"],
        "passage_id": row["passage_id"],
        "status": row["status"],
        "score": row["score"],
        "grade": grade,
        "new_notes": [],
    }


@app.get("/v1/attempts/{attempt_id}", dependencies=[Depends(require_token)])
def get_attempt(attempt_id: str) -> dict:
    with get_db() as conn:
        row = conn.execute("SELECT * FROM attempts WHERE id = ?", (attempt_id,)).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail="找不到这次作答")
        return _attempt_response(conn, row)


@app.get("/v1/notes", dependencies=[Depends(require_token)])
def notes(kind: str | None = Query(default=None), q: str | None = Query(default=None)) -> list[dict]:
    with get_db() as conn:
        return list_notes(conn, kind, q)


@app.get("/v1/notes/{note_id}", dependencies=[Depends(require_token)])
def note_detail(note_id: str) -> dict:
    with get_db() as conn:
        note = get_note(conn, note_id)
        if not note:
            raise HTTPException(status_code=404, detail="找不到这条笔记")
        return note


@app.get("/v1/reviews/today", dependencies=[Depends(require_token)])
def reviews_today() -> list[dict]:
    with get_db() as conn:
        return due_words(conn)


@app.post("/v1/reviews/{note_id}", dependencies=[Depends(require_token)])
def review_note(note_id: str, payload: ReviewIn) -> dict:
    with get_db() as conn:
        try:
            return apply_rating(conn, note_id, payload.rating)
        except KeyError as exc:
            raise HTTPException(status_code=404, detail="找不到这条生词") from exc


@app.post("/v1/quizzes", dependencies=[Depends(require_token)])
def quizzes_create() -> dict:
    with get_db() as conn:
        try:
            return create_quiz(conn)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc


@app.get("/v1/quizzes/{quiz_id}", dependencies=[Depends(require_token)])
def quizzes_get(quiz_id: str) -> dict:
    with get_db() as conn:
        quiz = get_quiz(conn, quiz_id)
        if not quiz:
            raise HTTPException(status_code=404, detail="找不到这份测验")
        return quiz


@app.post("/v1/quizzes/{quiz_id}/submit", dependencies=[Depends(require_token)])
def quizzes_submit(quiz_id: str, payload: QuizSubmitIn) -> dict:
    with get_db() as conn:
        try:
            return submit_quiz(conn, quiz_id, payload.answers)
        except KeyError as exc:
            raise HTTPException(status_code=404, detail="找不到这份测验") from exc

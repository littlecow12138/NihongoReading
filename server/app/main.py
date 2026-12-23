from __future__ import annotations

from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.responses import FileResponse

from app.audio import audio_file, ensure_note_audio, mime_for
from app.auth import require_token
from app.db import get_db, init_db
from app.notes import get_note, list_notes, upsert_notes
from app.quizzes import create_quiz, get_quiz, submit_quiz
from app.reviews import apply_rating, due_words
from app.schemas import HomeOut, NoteSyncIn, QuizSubmitIn, ReviewIn

app = FastAPI(title="NihongoReading")


@app.on_event("startup")
def startup() -> None:
    init_db()


@app.get("/v1/health")
def health() -> dict:
    return {"ok": True}


@app.get("/v1/home", dependencies=[Depends(require_token)])
def home() -> HomeOut:
    with get_db() as conn:
        due_count = len(due_words(conn))
        notes_count = conn.execute("SELECT COUNT(*) AS n FROM notes").fetchone()["n"]
        return HomeOut(due_count=due_count, notes_count=notes_count)


@app.post("/v1/notes/sync", dependencies=[Depends(require_token)])
def notes_sync(payload: NoteSyncIn) -> dict:
    if not payload.notes:
        raise HTTPException(status_code=400, detail="没有可写入的笔记")
    with get_db() as conn:
        try:
            saved = upsert_notes(conn, payload.notes, payload.source, mark_miss=payload.mark_miss)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc
        return {"saved": saved, "count": len(saved)}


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


@app.get("/v1/notes/{note_id}/audio", dependencies=[Depends(require_token)])
def note_audio(note_id: str):
    with get_db() as conn:
        note = get_note(conn, note_id)
        if not note:
            raise HTTPException(status_code=404, detail="找不到这条笔记")
        mime = ensure_note_audio(conn, note_id, note["reading"], note["jp"], None, note.get("audio_mime"))
        path = audio_file(note_id, mime)
        if not path:
            raise HTTPException(status_code=404, detail="这条笔记还没有读音音频")
        return FileResponse(path, media_type=mime_for(path, mime), filename=path.name)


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

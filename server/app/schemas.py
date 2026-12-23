from typing import Literal

from pydantic import BaseModel, Field


class TokenSpan(BaseModel):
    text: str
    reading: str | None = None


class PassageOut(BaseModel):
    id: str
    scene: str
    body: str
    body_with_readings: str
    tokens: list[TokenSpan]
    difficulty: int
    set_number: int


class AttemptIn(BaseModel):
    passage_id: str
    translation: str = Field(min_length=1)
    marked_words: list[str] = []
    client_attempt_id: str | None = None


class GradeSentence(BaseModel):
    source: str
    comment: str
    ok: bool


class NoteDraft(BaseModel):
    kind: Literal["word", "grammar", "phrase"]
    jp: str
    reading: str
    meaning: str
    example: str | None = None
    audio_base64: str | None = None
    audio_mime: str | None = None


class NoteSyncIn(BaseModel):
    source: str = "Cursor 练习"
    mark_miss: bool = True
    notes: list[NoteDraft]


class GradeResult(BaseModel):
    score: int = Field(ge=0, le=100)
    summary: str
    sentences: list[GradeSentence]
    notes: list[NoteDraft]


class AttemptOut(BaseModel):
    id: str
    passage_id: str
    status: str
    score: int | None = None
    grade: GradeResult | None = None
    new_notes: list[dict] = []


class NoteOut(BaseModel):
    id: str
    kind: str
    jp: str
    reading: str
    meaning: str
    example: str | None
    source: str | None
    added_at: str
    ease: float
    interval_days: int
    due: str
    lapses: int


class ReviewIn(BaseModel):
    rating: Literal["forgot", "fuzzy", "known"]


class QuizItemOut(BaseModel):
    id: str
    item_type: str
    prompt: str
    prompt_with_reading: str
    choices: list[str] | None = None
    note_id: str | None = None
    jp: str | None = None
    reading: str | None = None


class QuizOut(BaseModel):
    id: str
    items: list[QuizItemOut]


class QuizSubmitIn(BaseModel):
    answers: dict[str, str]


class HomeOut(BaseModel):
    due_count: int
    notes_count: int

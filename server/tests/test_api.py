import os
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

os.environ["MOCK_LLM"] = "true"
os.environ["APP_TOKEN"] = "test-token"
os.environ["DATABASE_PATH"] = str(Path("/tmp/nihongo-test.db"))

from app.config import settings
from app.db import init_db
from app.main import app

AUTH = {"Authorization": "Bearer test-token"}


@pytest.fixture(autouse=True)
def fresh_db(tmp_path, monkeypatch):
    db_path = tmp_path / "test.db"
    monkeypatch.setattr(settings, "database_path", str(db_path))
    monkeypatch.setattr(settings, "app_token", "test-token")
    monkeypatch.setattr(settings, "mock_llm", True)
    init_db()
    yield


@pytest.fixture
def client():
    return TestClient(app)


def test_health(client):
    response = client.get("/v1/health")
    assert response.status_code == 200
    assert response.json()["ok"] is True


def test_token_required(client):
    response = client.get("/v1/home")
    assert response.status_code == 401


def test_practice_notes_review_quiz_flow(client):
    home = client.get("/v1/home", headers=AUTH)
    assert home.status_code == 200

    passage = client.post("/v1/passages/next", headers=AUTH)
    assert passage.status_code == 200
    data = passage.json()
    assert "（" in data["body_with_readings"]
    assert data["tokens"]

    attempt = client.post(
        "/v1/attempts",
        headers=AUTH,
        json={
            "passage_id": data["id"],
            "translation": "不好意思。这茶多少钱？凉的那个是120日元。请给我两杯茶。",
            "marked_words": ["冷たい"],
            "client_attempt_id": "attempt-1",
        },
    )
    assert attempt.status_code == 200
    graded = attempt.json()
    assert graded["status"] == "graded"
    assert graded["score"] >= 0
    assert graded["new_notes"]

    again = client.post(
        "/v1/attempts",
        headers=AUTH,
        json={
            "passage_id": data["id"],
            "translation": "不好意思。这茶多少钱？凉的那个是120日元。请给我两杯茶。",
            "marked_words": ["冷たい"],
            "client_attempt_id": "attempt-1",
        },
    )
    assert again.status_code == 200
    assert again.json()["id"] == graded["id"]

    notes = client.get("/v1/notes", headers=AUTH)
    assert notes.status_code == 200
    items = notes.json()
    assert items
    words = [item for item in items if item["kind"] == "word"]
    assert words
    cold = next(item for item in words if item["jp"] == "冷たい")
    assert cold["reading"] == "つめたい"

    notes_again = client.post(
        "/v1/attempts",
        headers=AUTH,
        json={
            "passage_id": data["id"],
            "translation": "不好意思。这茶多少钱？凉的那个是120日元。请给我两杯茶。",
            "marked_words": ["冷たい"],
            "client_attempt_id": "attempt-2",
        },
    )
    assert notes_again.status_code == 200
    listed = client.get("/v1/notes", headers=AUTH).json()
    keys = {(item["kind"], item["jp"]) for item in listed}
    assert len(keys) == len(listed)

    reviews = client.get("/v1/reviews/today", headers=AUTH)
    assert reviews.status_code == 200
    assert reviews.json()
    note_id = reviews.json()[0]["id"]
    rated = client.post(f"/v1/reviews/{note_id}", headers=AUTH, json={"rating": "known"})
    assert rated.status_code == 200
    assert rated.json()["interval_days"] == 3

    quiz = client.post("/v1/quizzes", headers=AUTH)
    assert quiz.status_code == 200
    quiz_data = quiz.json()
    answers = {}
    stored = client.get(f"/v1/quizzes/{quiz_data['id']}", headers=AUTH).json()
    types = {item["item_type"] for item in stored["items"]}
    assert types <= {"meaning", "reading", "phrase"}
    for item in stored["items"]:
        if item["item_type"] == "meaning":
            assert "（" in item["prompt_with_reading"]
        if item["item_type"] == "phrase":
            assert "……" in item["prompt"]
    # submit with empty answers should still score
    submitted = client.post(
        f"/v1/quizzes/{quiz_data['id']}/submit",
        headers=AUTH,
        json={"answers": answers},
    )
    assert submitted.status_code == 200
    assert submitted.json()["total"] == len(stored["items"])

import os
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

os.environ["APP_TOKEN"] = "test-token"
os.environ["DATABASE_PATH"] = str(Path("/tmp/nihongo-test.db"))

from app.config import settings
from app.db import init_db
from app.main import app

AUTH = {"Authorization": "Bearer test-token"}

SAMPLE_NOTES = [
    {
        "kind": "word",
        "jp": "冷たい",
        "reading": "つめたい",
        "meaning": "凉的",
        "example": "冷たいのは百二十円です。",
    },
    {
        "kind": "phrase",
        "jp": "お茶を二つください",
        "reading": "おちゃをふたつください",
        "meaning": "请给我两杯茶",
        "example": "お茶を二つください。",
    },
    {
        "kind": "grammar",
        "jp": "冷たいの",
        "reading": "つめたいの",
        "meaning": "凉的那个",
        "example": "冷たいのは百二十円です。",
    },
]


@pytest.fixture(autouse=True)
def fresh_db(tmp_path, monkeypatch):
    db_path = tmp_path / "test.db"
    monkeypatch.setattr(settings, "database_path", str(db_path))
    monkeypatch.setattr(settings, "app_token", "test-token")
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


def test_sync_notes_review_quiz_flow(client):
    home = client.get("/v1/home", headers=AUTH)
    assert home.status_code == 200
    assert home.json()["notes_count"] == 0

    synced = client.post(
        "/v1/notes/sync",
        headers=AUTH,
        json={"source": "第1组 · 便利店", "mark_miss": True, "notes": SAMPLE_NOTES},
    )
    assert synced.status_code == 200
    assert synced.json()["count"] == 3

    again = client.post(
        "/v1/notes/sync",
        headers=AUTH,
        json={"source": "第1组 · 便利店", "mark_miss": True, "notes": SAMPLE_NOTES[:1]},
    )
    assert again.status_code == 200
    cold = again.json()["saved"][0]
    assert cold["jp"] == "冷たい"
    assert cold["lapses"] == 1

    notes = client.get("/v1/notes", headers=AUTH)
    assert notes.status_code == 200
    items = notes.json()
    assert len(items) == 3
    words = [item for item in items if item["kind"] == "word"]
    assert words[0]["reading"] == "つめたい"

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
    stored = client.get(f"/v1/quizzes/{quiz_data['id']}", headers=AUTH).json()
    types = {item["item_type"] for item in stored["items"]}
    assert types <= {"meaning", "reading", "phrase"}
    submitted = client.post(
        f"/v1/quizzes/{quiz_data['id']}/submit",
        headers=AUTH,
        json={"answers": {}},
    )
    assert submitted.status_code == 200
    assert submitted.json()["total"] == len(stored["items"])

import os
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

os.environ["APP_TOKEN"] = "test-token"
os.environ["DATABASE_PATH"] = str(Path("/tmp/nihongo-test.db"))
os.environ["MOCK_TTS"] = "1"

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
    assert all(item.get("note_id") for item in stored["items"])
    meaning_items = [item for item in stored["items"] if item["item_type"] == "meaning"]
    if meaning_items:
        assert meaning_items[0]["jp"]
        audio = client.get(f"/v1/notes/{meaning_items[0]['note_id']}/audio", headers=AUTH)
        assert audio.status_code == 200
    submitted = client.post(
        f"/v1/quizzes/{quiz_data['id']}/submit",
        headers=AUTH,
        json={"answers": {}},
    )
    assert submitted.status_code == 200
    assert submitted.json()["total"] == len(stored["items"])


def test_note_audio_sync_and_playback(client):
    import base64

    payload = {
        "kind": "word",
        "jp": "切符",
        "reading": "きっぷ",
        "meaning": "车票",
        "example": "切符を一枚ください。",
        "audio_base64": base64.b64encode(b"ID3CUSTOMAUDIO").decode(),
        "audio_mime": "audio/mpeg",
    }
    synced = client.post(
        "/v1/notes/sync",
        headers=AUTH,
        json={"source": "第2组 · 车站", "mark_miss": True, "notes": [payload]},
    )
    assert synced.status_code == 200
    saved = synced.json()["saved"][0]
    assert saved["has_audio"] is True
    assert saved["audio_mime"] == "audio/mpeg"

    audio = client.get(f"/v1/notes/{saved['id']}/audio", headers=AUTH)
    assert audio.status_code == 200
    assert audio.content == b"ID3CUSTOMAUDIO"
    assert audio.headers["content-type"].startswith("audio/")

    generated = client.post(
        "/v1/notes/sync",
        headers=AUTH,
        json={
            "source": "第2组 · 车站",
            "mark_miss": False,
            "notes": [{"kind": "grammar", "jp": "をください", "reading": "をください", "meaning": "请给我"}],
        },
    )
    grammar = generated.json()["saved"][0]
    spoken = client.get(f"/v1/notes/{grammar['id']}/audio", headers=AUTH)
    assert spoken.status_code == 200
    assert spoken.content.startswith(b"ID3MOCKTTS")

    bad = client.post(
        "/v1/notes/sync",
        headers=AUTH,
        json={
            "source": "第2组 · 车站",
            "mark_miss": False,
            "notes": [
                {
                    "kind": "phrase",
                    "jp": "切符をください",
                    "reading": "きっぷをください",
                    "meaning": "请给我车票",
                    "audio_base64": "not-valid-base64",
                }
            ],
        },
    )
    assert bad.status_code == 400

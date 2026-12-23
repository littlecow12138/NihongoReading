from __future__ import annotations

import asyncio
import base64
import concurrent.futures
import json
import os
import sqlite3
import urllib.error
import urllib.request
from pathlib import Path

from app.config import settings

MAX_AUDIO_BYTES = 1_500_000
TTS_TIMEOUT_SECONDS = 8
MIME_EXT = {
    "audio/mpeg": ".mp3",
    "audio/mp3": ".mp3",
    "audio/mp4": ".m4a",
    "audio/aac": ".aac",
    "audio/wav": ".wav",
    "audio/x-wav": ".wav",
    "audio/ogg": ".ogg",
}
EXT_MIME = {
    ".mp3": "audio/mpeg",
    ".m4a": "audio/mp4",
    ".aac": "audio/aac",
    ".wav": "audio/wav",
    ".ogg": "audio/ogg",
}


def audio_dir() -> Path:
    path = Path(settings.database_path).resolve().parent / "audio"
    path.mkdir(parents=True, exist_ok=True)
    return path


def audio_file(note_id: str, mime: str | None = None) -> Path | None:
    folder = audio_dir()
    if mime:
        ext = MIME_EXT.get(mime, ".mp3")
        candidate = folder / f"{note_id}{ext}"
        if candidate.exists():
            return candidate
    matches = sorted(folder.glob(f"{note_id}.*"))
    return matches[0] if matches else None


def mime_for(path: Path, fallback: str | None = None) -> str:
    return EXT_MIME.get(path.suffix.lower(), fallback or "audio/mpeg")


def decode_audio(audio_base64: str) -> bytes:
    try:
        raw = base64.b64decode(audio_base64, validate=True)
    except Exception as exc:
        raise ValueError("audio_base64 不是有效的 Base64") from exc
    if not raw:
        raise ValueError("音频文件是空的")
    if len(raw) > MAX_AUDIO_BYTES:
        raise ValueError("音频文件太大")
    return raw


def save_audio(note_id: str, data: bytes, mime: str) -> str:
    ext = MIME_EXT.get(mime, ".mp3")
    folder = audio_dir()
    for old in folder.glob(f"{note_id}.*"):
        old.unlink()
    path = folder / f"{note_id}{ext}"
    path.write_bytes(data)
    return mime if mime in MIME_EXT else "audio/mpeg"


def _run_with_timeout(fn, timeout: float = TTS_TIMEOUT_SECONDS):
    with concurrent.futures.ThreadPoolExecutor(max_workers=1) as pool:
        future = pool.submit(fn)
        try:
            return future.result(timeout=timeout)
        except concurrent.futures.TimeoutError as exc:
            raise TimeoutError("语音合成超时") from exc


def synthesize_japanese(text: str) -> bytes:
    spoken = (text or "").strip()
    if not spoken:
        raise ValueError("没有可朗读的文本")
    if os.environ.get("MOCK_TTS") == "1":
        return b"ID3MOCKTTS" + spoken.encode("utf-8")

    errors: list[str] = []
    for name, fn in (
        ("dashscope", lambda: _synthesize_dashscope(spoken)),
        ("edge-tts", lambda: _synthesize_edge(spoken)),
        ("gTTS", lambda: _synthesize_gtts(spoken)),
    ):
        try:
            audio = _run_with_timeout(fn)
            if audio:
                return audio
            errors.append(f"{name}: 没有返回音频")
        except Exception as exc:
            errors.append(f"{name}: {exc}")
    raise RuntimeError("；".join(errors) or "语音合成失败")


def _synthesize_dashscope(text: str) -> bytes:
    key = (settings.dashscope_api_key or "").strip()
    if not key:
        raise RuntimeError("未配置语音合成密钥")
    payload = {
        "model": "qwen3-tts-flash",
        "input": {"text": text, "voice": "Cherry", "language_type": "Japanese"},
    }
    request = urllib.request.Request(
        "https://dashscope.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generation",
        data=json.dumps(payload).encode(),
        headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=TTS_TIMEOUT_SECONDS) as response:
            body = json.loads(response.read().decode())
    except urllib.error.HTTPError as exc:
        raise RuntimeError(f"DashScope HTTP {exc.code}") from exc
    audio = ((body.get("output") or {}).get("audio") or {})
    encoded = audio.get("data") or ""
    if encoded:
        raw = base64.b64decode(encoded)
        if raw:
            return raw
    url = audio.get("url") or ""
    if not url:
        raise RuntimeError("DashScope 没有返回音频")
    with urllib.request.urlopen(url, timeout=TTS_TIMEOUT_SECONDS) as response:
        raw = response.read()
    if not raw:
        raise RuntimeError("DashScope 音频下载为空")
    return raw


def _synthesize_gtts(text: str) -> bytes:
    from io import BytesIO

    from gtts import gTTS

    buf = BytesIO()
    gTTS(text, lang="ja", timeout=TTS_TIMEOUT_SECONDS).write_to_fp(buf)
    audio = buf.getvalue()
    if not audio:
        raise RuntimeError("gTTS 没有返回音频")
    return audio


def _synthesize_edge(text: str) -> bytes:
    async def _run() -> bytes:
        import edge_tts

        communicate = edge_tts.Communicate(text, "ja-JP-NanamiNeural")
        chunks: list[bytes] = []
        async for message in communicate.stream():
            if message["type"] == "audio":
                chunks.append(message["data"])
        audio = b"".join(chunks)
        if not audio:
            raise RuntimeError("语音合成没有返回音频")
        return audio

    try:
        asyncio.get_running_loop()
    except RuntimeError:
        return asyncio.run(asyncio.wait_for(_run(), timeout=TTS_TIMEOUT_SECONDS))

    with concurrent.futures.ThreadPoolExecutor(max_workers=1) as pool:
        return pool.submit(lambda: asyncio.run(asyncio.wait_for(_run(), timeout=TTS_TIMEOUT_SECONDS))).result(
            timeout=TTS_TIMEOUT_SECONDS + 1
        )


def ensure_note_audio(
    conn: sqlite3.Connection,
    note_id: str,
    reading: str,
    jp: str,
    audio_base64: str | None,
    audio_mime: str | None,
    synthesize: bool = True,
) -> str | None:
    mime = (audio_mime or "audio/mpeg").strip() or "audio/mpeg"
    if audio_base64:
        stored = save_audio(note_id, decode_audio(audio_base64), mime)
        conn.execute("UPDATE notes SET audio_mime = ? WHERE id = ?", (stored, note_id))
        return stored

    existing = audio_file(note_id)
    row = conn.execute("SELECT audio_mime FROM notes WHERE id = ?", (note_id,)).fetchone()
    if existing:
        stored = (row["audio_mime"] if row and row["audio_mime"] else None) or mime_for(existing)
        if row and not row["audio_mime"]:
            conn.execute("UPDATE notes SET audio_mime = ? WHERE id = ?", (stored, note_id))
        return stored

    if not synthesize:
        return row["audio_mime"] if row else None

    try:
        data = synthesize_japanese(reading or jp)
    except Exception:
        return row["audio_mime"] if row else None
    stored = save_audio(note_id, data, "audio/mpeg")
    conn.execute("UPDATE notes SET audio_mime = ? WHERE id = ?", (stored, note_id))
    return stored

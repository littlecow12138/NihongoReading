#!/usr/bin/env python3
"""Push Cursor practice notes to the NihongoReading server."""
from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.request
from io import BytesIO
from pathlib import Path


def attach_audio(note: dict) -> dict:
    if note.get("audio_base64"):
        note.setdefault("audio_mime", "audio/mpeg")
        return note
    spoken = (note.get("reading") or note.get("jp") or "").strip()
    if not spoken:
        return note
    try:
        from gtts import gTTS
    except ImportError:
        return note
    try:
        buf = BytesIO()
        gTTS(spoken, lang="ja", timeout=8).write_to_fp(buf)
        audio = buf.getvalue()
    except Exception:
        return note
    if not audio:
        return note
    note["audio_base64"] = base64.b64encode(audio).decode()
    note["audio_mime"] = "audio/mpeg"
    return note


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("notes_json", help="JSON file with source/mark_miss/notes")
    parser.add_argument("--base-url", default=os.environ.get("NIHONGO_BASE_URL", "https://sunjingshuang.tech"))
    parser.add_argument("--token", default=os.environ.get("NIHONGO_APP_TOKEN", ""))
    parser.add_argument("--skip-audio", action="store_true", help="Do not generate missing pronunciation audio")
    args = parser.parse_args()
    if not args.token:
        raise SystemExit("Set NIHONGO_APP_TOKEN or pass --token")
    payload = json.loads(Path(args.notes_json).read_text())
    if not args.skip_audio:
        payload["notes"] = [attach_audio(dict(note)) for note in payload.get("notes", [])]
    request = urllib.request.Request(
        args.base_url.rstrip("/") + "/v1/notes/sync",
        data=json.dumps(payload, ensure_ascii=False).encode(),
        headers={
            "Authorization": f"Bearer {args.token}",
            "Content-Type": "application/json",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            sys.stdout.write(response.read().decode())
            sys.stdout.write("\n")
    except urllib.error.HTTPError as exc:
        raise SystemExit(exc.read().decode() or str(exc)) from exc


if __name__ == "__main__":
    main()

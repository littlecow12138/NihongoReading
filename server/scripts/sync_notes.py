#!/usr/bin/env python3
"""Push Cursor practice notes to the NihongoReading server."""
from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("notes_json", help="JSON file with source/mark_miss/notes")
    parser.add_argument("--base-url", default=os.environ.get("NIHONGO_BASE_URL", "https://sunjingshuang.tech"))
    parser.add_argument("--token", default=os.environ.get("NIHONGO_APP_TOKEN", ""))
    args = parser.parse_args()
    if not args.token:
        raise SystemExit("Set NIHONGO_APP_TOKEN or pass --token")
    payload = json.loads(Path(args.notes_json).read_text())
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
        with urllib.request.urlopen(request, timeout=30) as response:
            sys.stdout.write(response.read().decode())
            sys.stdout.write("\n")
    except urllib.error.HTTPError as exc:
        raise SystemExit(exc.read().decode() or str(exc)) from exc


if __name__ == "__main__":
    main()

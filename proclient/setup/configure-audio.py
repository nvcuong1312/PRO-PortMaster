"""Disable streamed music before Unity reads its saved settings."""
import argparse
import json
from pathlib import Path
import re
import sys


def without_streaming(data):
    pattern = rb"(?m)^i\tStreamMusic\t[^\r\n]*"
    if re.search(pattern, data):
        return re.sub(pattern, b"i\tStreamMusic\t0", data)
    return data + (b"" if not data or data.endswith(b"\n") else b"\n") + b"i\tStreamMusic\t0\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    args = parser.parse_args()
    settings = json.loads((args.root / "audio.json").read_text(encoding="utf-8"))
    disabled = settings.get("disable_stream_music", True)
    if not isinstance(disabled, bool):
        raise ValueError("audio.json: disable_stream_music must be true or false")
    if not disabled:
        return
    prefs = args.root / "data/shared_prefs/com.PROTeam.PROClient.v2.playerprefs.prefs"
    prefs.parent.mkdir(parents=True, exist_ok=True)
    before = prefs.read_bytes() if prefs.exists() else b""
    after = without_streaming(before)
    if before == after:
        return
    backup = prefs.with_name(prefs.name + ".before-audio-fix")
    if not backup.exists():
        backup.write_bytes(before)
    temporary = prefs.with_name(prefs.name + ".audio-fix.tmp")
    temporary.write_bytes(after)
    temporary.replace(prefs)
    print("[audio-config] StreamMusic=0: streamed music disabled; other saved settings retained", flush=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        print("Audio configuration failed: " + str(error), file=sys.stderr)
        sys.exit(1)

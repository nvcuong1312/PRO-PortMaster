"""Disable streamed music before Unity reads its saved settings."""
import argparse
from pathlib import Path
import re


def without_streaming(data):
    pattern = rb"(?m)^i\tStreamMusic\t[^\r\n]*"
    if re.search(pattern, data):
        return re.sub(pattern, b"i\tStreamMusic\t0", data)
    return data + (b"" if not data or data.endswith(b"\n") else b"\n") + b"i\tStreamMusic\t0\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    args = parser.parse_args()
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
    main()

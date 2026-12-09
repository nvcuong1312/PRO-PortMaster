"""Fix PRO's vertical controller axis in the installed, known ARM64 host.

Only send_axes' call to up_inject_axes is redirected. A 28-byte trampoline in
existing RX alignment padding negates val[1] (left Y) and val[5] (hat Y), then
tail-calls the original function. The pointer and OSK have already consumed
their axes at this point; no game data or system-wide controller map changes.

For release builds, strip the original first, then apply this patch. Stripping
the corrected file again would erase its trampoline in RX alignment padding.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct

ORIGINAL_SHA256 = "535eecd12091b345c998954072f264c376ddae4d263dc7438acbeeedeff63e3e"
UPSTREAM_ORIGINAL_SHA256 = "3f5230f5a9ef9c1e5dddd5cb6082305908d196c931df374f319f91e5757d6c41"
CALL = 0x331E4
CAVE = 0x1E18A0
TARGET = 0xB7CE0


def branch(pc, target, link=False):
    delta = target - pc
    if delta % 4 or not -(1 << 27) <= delta < (1 << 27):
        raise ValueError("ARM64 branch is out of range")
    return (0x94000000 if link else 0x14000000) | ((delta // 4) & 0x3FFFFFF)


def trampoline(pc=CAVE, target=TARGET):
    words = [
        0xBD400480,  # ldr s0, [x4, #4]
        0x1E214000,  # fneg s0, s0
        0xBD000480,  # str s0, [x4, #4]
        0xBD401480,  # ldr s0, [x4, #20]
        0x1E214000,  # fneg s0, s0
        0xBD001480,  # str s0, [x4, #20]
        branch(pc + 24, target),
    ]
    return struct.pack("<7I", *words)


def patch(original):
    if hashlib.sha256(original).hexdigest() not in (ORIGINAL_SHA256, UPSTREAM_ORIGINAL_SHA256):
        raise ValueError("Unsupported runtime; refusing to patch")
    if original[CALL:CALL + 4] != struct.pack("<I", branch(CALL, TARGET, True)):
        raise ValueError("Unexpected controller call site")
    code = trampoline()
    if any(original[CAVE:CAVE + len(code)]):
        raise ValueError("Runtime alignment padding is occupied")
    # Both virtual addresses equal their file offsets in the original RX LOAD.
    phoff = struct.unpack_from("<Q", original, 32)[0]
    phsize, phcount = struct.unpack_from("<HH", original, 54)
    if not any(
        kind == 1 and flags & 1 and offset == address == 0 and filesz > CAVE + len(code)
        for kind, flags, offset, address, _, filesz, _, _ in
        (struct.unpack_from("<IIQQQQQQ", original, phoff + i * phsize) for i in range(phcount))
    ):
        raise ValueError("Unexpected ELF executable segment")
    result = bytearray(original)
    result[CALL:CALL + 4] = struct.pack("<I", branch(CALL, CAVE, True))
    result[CAVE:CAVE + len(code)] = code
    return bytes(result)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("runtime", type=Path)
    args = parser.parse_args()
    backup = args.runtime.with_name(args.runtime.name + ".original")
    original = backup.read_bytes() if backup.exists() else args.runtime.read_bytes()
    fixed = patch(original)
    current = args.runtime.read_bytes()
    if current not in (original, fixed):
        raise ValueError("Runtime has unrelated modifications; refusing to replace it")
    if not backup.exists():
        backup.write_bytes(original)
    temporary = args.runtime.with_name(args.runtime.name + ".new")
    temporary.write_bytes(fixed)
    temporary.chmod(0o755)
    temporary.replace(args.runtime)
    record = {
        "original_sha256": hashlib.sha256(original).hexdigest(),
        "patched_sha256": hashlib.sha256(fixed).hexdigest(),
        "controller_axes_negated": ["left_y", "hat_y"],
        "call_offset": hex(CALL), "trampoline_offset": hex(CAVE),
    }
    args.runtime.with_name("controller-y-fix.json").write_text(json.dumps(record, indent=2))
    print(json.dumps(record, indent=2))


if __name__ == "__main__":
    main()

"""Install/update the player's PRO APK using the libraries in that same APK."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import sys
import tempfile
import zipfile

from android_manifest import manifest_info

PACKAGE = "com.PROTeam.PROClient"
LIBRARIES = ("libmain.so", "libunity.so", "libil2cpp.so")


def file_hash(path):
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def is_arm64(path):
    with path.open("rb") as f:
        header = f.read(64)
    return (len(header) == 64 and header[:6] == b"\x7fELF\x02\x01"
            and struct.unpack_from("<H", header, 18)[0] == 183)


def archive_signature(archive):
    # The ZIP central directory can detect an overwritten APK without reading
    # hundreds of MB every launch, even if the replacement has the same size.
    entries = [(item.filename, item.CRC, item.file_size) for item in archive.infolist()]
    return hashlib.sha256(json.dumps(entries, separators=(",", ":")).encode("utf-8")).hexdigest()


def unity_version(archive):
    names = set(archive.namelist())
    for name in ("data.unity3d", "globalgamemanagers", "mainData"):
        path = "assets/bin/Data/" + name
        if path in names:
            with archive.open(path) as f:
                match = re.search(rb"(?:20\d\d|[6-9]\d{3})\.\d+\.\d+[abfp]\d+", f.read(256))
            if match:
                return match.group().decode("ascii")
    return "unknown"  # Informational only; the APK carries its own engine.


def installed(root):
    if (root / ".install-in-progress").exists():
        return False
    try:
        info = json.loads((root / "android_package.json").read_text(encoding="utf-8"))
        with zipfile.ZipFile(root / "base.apk") as archive:
            signature = archive_signature(archive)
        return (info["package"] == PACKAGE
                and info["abi"] == "arm64-v8a" and info["apk"] == "base.apk"
                and info["apk_signature"] == signature
                and (root / "base.apk").stat().st_size == info["source_size"]
                and set(LIBRARIES).issubset(info["library_sizes"])
                and all(Path(name).name == name
                        and (root / "lib" / name).stat().st_size == size
                        and is_arm64(root / "lib" / name)
                        for name, size in info["library_sizes"].items()))
    except (OSError, ValueError, KeyError, TypeError, struct.error, zipfile.BadZipFile):
        return False


def new_apks(root):
    result = []
    for folder in (root / "gamedata", root):
        if folder.is_dir():
            result += [p for p in folder.iterdir() if p.is_file()
                       and p.suffix.lower() == ".apk"
                       and not (folder == root and p.name.lower() == "base.apk")]
    return sorted(result)


def install(apk, root):
    print("Checking your APK: " + apk.name, flush=True)
    with zipfile.ZipFile(apk) as archive:
        info = manifest_info(archive.read("AndroidManifest.xml"))
        if info.get("package") != PACKAGE:
            raise ValueError("This is not the Pokemon Revolution Online APK.")
        version = unity_version(archive)
        with archive.open("assets/bin/Data/Managed/Metadata/global-metadata.dat") as f:
            header = f.read(8)
        magic, metadata_version = struct.unpack("<II", header) if len(header) == 8 else (0, None)
        if magic != 0xFAB11BAF:
            metadata_version = None  # The game's own libil2cpp handles its format.
        for name in LIBRARIES:
            archive.getinfo("lib/arm64-v8a/" + name)
        libraries = sorted({Path(item.filename).name for item in archive.infolist()
                            if re.fullmatch(r"lib/arm64-v8a/[^/]+\.so", item.filename)})
        signature = archive_signature(archive)
        digest = file_hash(apk)
        size = apk.stat().st_size
        with tempfile.TemporaryDirectory(prefix=".setup-", dir=str(root)) as work:
            stage = Path(work)
            sizes = {}
            for name in libraries:
                print("Extracting ARM64 " + name, flush=True)
                dest = stage / name
                with archive.open("lib/arm64-v8a/" + name) as src, dest.open("wb") as out:
                    shutil.copyfileobj(src, out)
                if not is_arm64(dest):
                    raise ValueError(name + " is not an ARM64 library.")
                sizes[name] = dest.stat().st_size
            info.update(apk="base.apk", abi="arm64-v8a", backend="il2cpp",
                        unity_version=version, il2cpp_metadata=metadata_version,
                        source="apk", source_sha256=digest, source_size=size,
                        apk_signature=signature, library_sizes=sizes)
            ready = stage / "android_package.json"
            ready.write_text(json.dumps(info, indent=2), encoding="utf-8")
            marker = root / ".install-in-progress"
            marker.touch()
            (root / "lib").mkdir(exist_ok=True)
            try:
                previous = json.loads((root / "android_package.json").read_text(encoding="utf-8"))
                old_libraries = set(previous.get("library_sizes", {}))
            except (OSError, ValueError, TypeError):
                old_libraries = set()
            for name in libraries:
                os.replace(stage / name, root / "lib" / name)
            for name in old_libraries - set(libraries):
                if Path(name).name == name and name.endswith(".so"):
                    (root / "lib" / name).unlink(missing_ok=True)
            # The supplied APK is kept byte-for-byte, under the runtime's base.apk name.
            # On FAT/exFAT this is a rename, so it needs no second APK-sized copy.
            if apk.resolve() != (root / "base.apk").resolve():
                os.replace(apk, root / "base.apk")
            os.replace(ready, root / "android_package.json")
            marker.unlink()
    print("Setup complete: PRO / Unity " + version + " / ARM64", flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    args = parser.parse_args()
    root = args.root.resolve()
    root.mkdir(parents=True, exist_ok=True)
    candidates = new_apks(root)
    if len(candidates) > 1:
        raise ValueError("Keep exactly one APK in proclient/gamedata/ (or proclient/).")
    if not candidates and installed(root):
        print("APK already installed; no extraction needed.")
        return
    if not candidates and (root / "base.apk").is_file():
        candidates = [root / "base.apk"]  # Recover an interrupted installation.
    if not candidates:
        raise ValueError("Copy your PRO APK into proclient/gamedata/ and launch again.")
    install(candidates[0], root)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, EOFError, struct.error, zipfile.BadZipFile) as error:
        print("Setup failed: " + str(error), file=sys.stderr)
        sys.exit(1)

"""Make a targeted Windows ZIP update without invoking Godot or copying a full PCK."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import runpy
import struct
import zipfile

HERE = Path(__file__).resolve().parent
verify = runpy.run_path(str(HERE.parent / "Verify-GamePackage.py"))
identity = verify["packed_identity"]
ENTRY = struct.Struct("<QQ16sI")
LIMIT = 16 << 20


def read_index(stream):
    header = stream.read(104)
    magic, fmt, major, minor, patch, flags, base, cut = struct.unpack_from("<4s5IQQ", header)
    if (magic, fmt, major, flags) != (b"GDPC", 4, 4, 2) or not 104 <= base <= cut or cut % 16:
        raise ValueError("Expected a standalone unencrypted FloorProtocol PCK v4")
    stream.seek(cut)
    entries = {}
    count, = struct.unpack("<I", stream.read(4))
    for _ in range(count):
        length, = struct.unpack("<I", stream.read(4))
        if not 0 < length < 32768:
            raise ValueError("Bad packed name length")
        name = stream.read(length).rstrip(b"\0").decode()
        row = ENTRY.unpack(stream.read(ENTRY.size))
        if name in entries or row[3] or base + row[0] + row[1] > cut:
            raise ValueError(f"Unsupported entry: {name}")
        entries[name] = row
    if stream.read(1):
        raise ValueError("Unknown PCK trailer")
    return base, cut, entries


def invalid_constant(value):
    raise ValueError(f"Invalid JSON constant: {value}")


def replacement(root, name, entries, read):
    if not re.fullmatch(r"(?:scripts/(?:[\w-]+/)*[\w-]+\.gd|data/(?:[\w-]+/)*[\w-]+\.json)", name):
        raise ValueError(f"Unsupported path: {name}")
    if name == "scripts/game.gd":
        raise ValueError("Version/protocol entry point requires a full release")
    source = (root / name).resolve(strict=True)
    if not source.is_relative_to(root) or not 0 < source.stat().st_size <= LIMIT:
        raise ValueError(f"Invalid source: {name}")
    data = source.read_bytes()
    text = data.decode("utf-8-sig")
    if name.endswith(".json"):
        json.loads(text, parse_constant=invalid_constant)
    else:
        for path in re.findall(r'(?:preload|load)\(\s*["\']res://([^"\']+)["\']\s*\)', text):
            if not any(path + ext in entries for ext in ("", ".remap", ".import")):
                raise ValueError(f"Missing dependency: {path}")
    if name in entries and name + ".remap" not in entries:
        return None if read(name) == data else ([name], data)
    remap, compiled = name + ".remap", name + "c"
    if name.endswith(".gd") and name not in entries and {remap, compiled} <= entries.keys():
        if read(remap).split() == [b"[remap]", f'path="res://{compiled}"'.encode()]:
            return [remap, compiled], data
    raise ValueError(f"Missing or incompatible base resource: {name}")


def make_tail(pack, project, names, *, tokens=None):
    """Use compiled replacements for incremental exports; ZIP fixes use source."""
    with pack.open("rb") as stream:
        base, cut, entries = read_index(stream)

        def read(name):
            offset, length, digest, _ = entries[name]
            if length > LIMIT:
                raise ValueError(f"Oversized: {name}")
            stream.seek(base + offset)
            data = stream.read(length)
            if hashlib.md5(data).digest() != digest:
                raise ValueError(f"Corrupt entry: {name}")
            return data

        changes = {}
        for name in sorted(set(names)):
            change = replacement(project.resolve(), name, entries, read)
            if tokens is not None and name.endswith(".gd"):
                compiled = name + "c"
                if not change or change[0] != [name + ".remap", compiled]:
                    raise ValueError(f"Expected compiled base script: {name}")
                original, new = read(compiled), tokens[name]
                if (len(new) < 16 or new[:4] != b"GDSC" or new[:8] != original[:8]
                        or new[8:12] == bytes(4)):
                    raise ValueError(f"Wrong script format: {compiled}")
                if new != original:
                    changes[compiled] = ([compiled], new)
                continue
            if change:
                changes[name] = change
    if not changes and tokens is None:
        raise ValueError("No changed resources")
    tail = bytearray()
    for name, (obsolete, data) in changes.items():
        for old in obsolete:
            del entries[old]
        entries[name] = (cut + len(tail) - base, len(data), hashlib.md5(data).digest(), 0)
        tail.extend(data)
        tail.extend(bytes(-len(tail) % 16))
    directory = cut + len(tail)
    tail.extend(struct.pack("<I", len(entries)))
    for name, row in sorted(entries.items()):
        raw = name.encode()
        raw += bytes(-len(raw) % 4)
        tail.extend(struct.pack("<I", len(raw)) + raw + ENTRY.pack(*row))
    return cut, directory, tail, list(changes)


def checksums(pack, cut, directory, tail):
    # Bind both ends of the delta in a single pass, including offsets above 4 GiB.
    before, after = hashlib.sha256(), hashlib.sha256()
    with pack.open("rb") as src:
        header = src.read(40)
        before.update(header)
        after.update(header[:32] + struct.pack("<Q", directory))
        while src.tell() < cut:
            block = src.read(min(4 << 20, cut - src.tell()))
            if not block:
                raise ValueError("Truncated base")
            before.update(block)
            after.update(block)
        before.update(src.read())
    after.update(tail)
    return before.hexdigest(), after.hexdigest()


def runtime(folder):
    files = [folder / p for p in ("FloorProtocol.exe", "FloorSakura.exe", "ASSET_CREDITS.md")]
    files.extend(sorted(folder.glob("*.dll")))
    files.extend(sorted(p for p in (folder / "licenses").rglob("*") if p.is_file()))
    result = []
    for path in files:
        if not path.resolve().is_relative_to(folder.resolve()):
            raise ValueError(f"External file: {path}")
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        result.append(dict(path=path.relative_to(folder).as_posix(), sha256=digest))
    return result


def build(base, project, names, tag, out):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,47}", tag):
        raise ValueError("Invalid patch ID")
    pack = base / "FloorProtocol.pck"
    features, version = identity(pack)
    if not version or "five-day-original-v6-preview" not in features:
        raise ValueError("Unexpected player edition")
    cut, directory, tail, changed = make_tail(pack, project, names)
    files = runtime(base)
    before, after = checksums(pack, cut, directory, tail)
    manifest = dict(format=1, id=tag, version=version, changed=changed, cut=cut,
                    directory=directory, base=before, target=after, runtime=files)
    prefix = f"Patch-{tag}/"
    with zipfile.ZipFile(out, "x", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr(prefix + "patch.json", json.dumps(manifest, indent=2))
        archive.writestr(prefix + "delta.bin", tail)
        archive.write(HERE / "Install.ps1", prefix + "Install.ps1")
        archive.writestr(prefix + "Install.cmd", '@echo off\r\npowershell.exe -NoProfile -File "%~dp0Install.ps1"\r\npause\r\n')
    return manifest


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("base", "project", "out"):
        parser.add_argument("--" + key, type=Path, required=True)
    parser.add_argument("--id", required=True)
    parser.add_argument("--file", action="append", required=True)
    args = parser.parse_args()
    result = build(args.base, args.project, args.file, args.id, args.out)
    print(args.out, result["version"], result["changed"])

"""Check the authored street after saving it in Godot (CPython 3.14.5, stdlib).

    py -3.14 dev/order_street_collision.py          # audit only
    py -3.14 dev/order_street_collision.py --write  # fix before preparing pages

The binary loader sets properties in disk order. ConcavePolygonShape3D
rebuilds the entire collision tree when backface_collision is set AFTER
data. Setting the flag on the empty shape first builds exactly one tree.
Only exchange these two complete fields; never resave the surrounding scene.
"""

import argparse
from compression import zstd
from io import BytesIO
from pathlib import Path
from struct import pack, unpack
from tempfile import NamedTemporaryFile

STREET = Path(__file__).resolve().parents[1] / "scenes/neighborhood/huaiyin_v6_package.res"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read_package():
    with STREET.open("rb") as source:
        header = source.read(16)
        magic, codec, block, size = unpack("<4sIII", header)
        require((magic, codec, block) == (b"RSCC", 2, 4096), "Expected Zstd RSCC")
        count = size // block + 1
        lengths = unpack(f"<{count}I", source.read(4 * count))
        chunks = [source.read(n) for n in lengths]
        require(source.read() == magic, "Unexpected RSCC trailer")
    stream = BytesIO()
    for i, chunk in enumerate(chunks):
        data = zstd.decompress(chunk)
        require(len(data) == min(block, size - i * block), "Wrong block size")
        stream.write(data)
    stream.seek(0)
    return stream, header, block, chunks


def ordered_fields(stream):
    """Yield (start, end, flag length) for the exact v6 two-sided records."""
    def u32():
        return unpack("<I", stream.read(4))[0]

    def string():
        return stream.read(u32()).removesuffix(b"\0").decode()

    # Little endian, 32-bit real, named subresources and UIDs. Refuse
    # unfamiliar formats, including a record with unexpected properties.
    require(unpack("<5I", stream.read(20)) == (0, 0, 4, 5, 6), "Expected Godot 4.5 format 6")
    require(string() == "Resource", "Not a street package")
    stream.read(8)
    require(u32() == 3, "Unexpected resource flags")
    stream.read(8 + 11 * 4)
    strings = [string() for _ in range(u32())]
    for _ in range(u32()):
        string()
        string()
        stream.read(8)
    offsets = []
    for _ in range(u32()):
        string()
        offsets.append(unpack("<Q", stream.read(8))[0])

    # Binary variant tags: nil=1, bool=2, packed Vector3 array=35.
    flag = pack("<III", strings.index("backface_collision"), 2, 1)
    data = pack("<II", strings.index("data"), 35)
    script = pack("<II", strings.index("script"), 1)
    found = 0
    for start, end in zip(offsets, offsets[1:]):
        stream.seek(start)
        if string() != "ConcavePolygonShape3D":
            continue
        count = u32()
        body = stream.tell()
        first = stream.read(len(flag)) == flag
        stream.seek(body + (len(flag) if first else 0))
        require(stream.read(len(data)) == data, "Unexpected collision payload")
        points = u32()
        require(points > 0 and points % 3 == 0, "Invalid triangle list")
        stream.seek(12 * points, 1)
        if not first and count == 3:
            require(stream.read(len(flag)) == flag, "Unexpected collision flag")
        else:
            require(count == (3 if first else 2), "Unexpected property count")
        stop = stream.tell()
        require(stream.read(len(script)) == script and stream.tell() == end, "Unexpected shape tail")
        if count == 3:
            found += 1
            if not first:
                yield body, stop, len(flag)
    require(found > 0, "Missing two-sided shapes")
    print(f"Two-sided shapes: {found}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    stream, header, block, chunks = read_package()
    moves = list(ordered_fields(stream))
    print(f"Redundant tree builds: {len(moves)}")
    if not moves:
        return
    if not args.write:
        raise SystemExit("Use --write to order the collision fields.")
    touched = set()
    raw = stream.getbuffer()
    for begin, end, size in moves:
        raw[begin:end] = bytes(raw[end-size:end]) + bytes(raw[begin:end-size])
        touched.update(range(begin // block, (end - 1) // block + 1))
    for index in touched:
        part = raw[index * block:(index + 1) * block]
        chunk = zstd.compress(part, level=3)
        require(zstd.decompress(chunk) == part, "Compression round trip failed")
        chunks[index] = chunk
    # Write beside the original and replace only after a complete write.
    with NamedTemporaryFile(dir=STREET.parent, delete_on_close=False) as out:
        out.write(header)
        out.write(pack(f"<{len(chunks)}I", *map(len, chunks)))
        out.writelines(chunks)
        out.write(header[:4])
        out.close()
        Path(out.name).replace(STREET)


if __name__ == "__main__":
    main()

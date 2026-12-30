"""Fit the supplied McLaren Elva (161 primitives, +Z nose) for the street rig.

Python 3.12 / NumPy 2.3.5 / meshoptimizer 1.3. This authoring step is not
needed to play the game. See assets/rides/Elva.md. No texture or source GLB
is unpacked to the game directory.
"""
import argparse
import ctypes as ct
import json
from pathlib import Path
import struct
import zipfile

import numpy as np

from elva_foley import foley

# Axes are in metres in the car frame: -Z nose, left seat at -X.
SCALE = 1.08
WHEEL = np.array([.845, .337, -1.218])
AXLES = {"FL": [-.845, .337, -1.218], "FR": WHEEL,
         "RL": [-.845, .337, 1.545], "RR": [.845, .337, 1.545]}
PIVOTS = {
    "Shell": [0, 0, 0], "Lights": [0, 0, 0],
    "Wing": [0, .78, 1.92], "Wheel": [-.2985, .702, -.491],
    "DoorL": [-.844, .54, -.811], "DoorR": [.844, .54, -.811],
    "BrakeL": AXLES["FL"], "BrakeR": AXLES["FR"],
    "Rim": WHEEL,
}
# One opaque pass. Type selects lacquer, lamps or trim in elva.gdshader.
TRIM = ("242830", .52, .19, 0)
CARBON = ("23272e", .32, .44, 0)
ALLOY = ("b3b6b9", .24, .77, 0)
SILK = ("636872", .28, .73, 0)
PAINT = ("ff8214", .24, .37, 1)
LAMP = ("e51a0d", .18, .22, 2)
LED = ("d8eafa", .15, .45, 3)
GLASS = ("364451", .14, .57, 0)
TYRE = ("24252b", .71, .01, 4)
CALIPER = ("ff6411", .3, .41, 0)
LEATHER = ("844527", .55, .025, 0)
FINISH = [
    TRIM, SILK, LAMP, LAMP, CARBON, TRIM, GLASS, PAINT, ALLOY, CARBON,
    SILK, LEATHER, GLASS, ("a3b7c5", .12, .97, 0), GLASS, ALLOY, LED,
    SILK, TYRE, TYRE, TYRE,
]


def read_glb(path):
    with zipfile.ZipFile(path) as archive:
        item = archive.getinfo("McLaren Elva.glb")
        if item.file_size != 79196656:
            raise ValueError("Expected the supplied McLaren Elva GLB")
        raw = archive.read(item)
    end = 20 + struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:end])
    blob = memoryview(raw)[end + 8:]
    sections = doc["meshes"][0]["primitives"]
    if len(sections) != 161 or len(doc["materials"]) != len(FINISH):
        raise ValueError("Unexpected source layout")

    def accessor(index):
        a = doc["accessors"][index]
        v = doc["bufferViews"][a["bufferView"]]
        dtype = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        width = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        offset = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(blob, dtype, a["count"] * width, offset).reshape(-1, width)

    stitched = []
    for index, section in enumerate(sections):
        attr = section["attributes"]
        x = accessor(attr["POSITION"]).copy()
        n = accessor(attr["NORMAL"]).copy()
        t = accessor(section["indices"]).reshape(-1, 3).astype("u4")
        x -= np.array([.0026, .002, -.035], "f")
        x *= np.array([-SCALE, SCALE, -SCALE], "f")
        n *= np.array([-1, 1, -1], "f")
        # The exporter split the rear clamshell for 16-bit indexing. Weld
        # across the splits before decimating, or the low LOD has cracks.
        if index in (84, 85, 86):
            stitched.append((x, n, t + sum(len(v[0]) for v in stitched)))
            if index != 86:
                continue
            x, n, t = (np.vstack(group) for group in zip(*stitched))
        yield index, x, n, t, section["material"]


def connected(x, t, seeds):
    # Follow the original shell, including hard-normal seams. A spatial
    # cutoff tears open both the inner door and the steering column.
    _, ids = np.unique(x.round(5), axis=0, return_inverse=True)
    triangles = ids.ravel()[t]
    tags = np.arange(ids.max() + 1)
    while True:
        previous = tags.copy()
        low = tags[triangles].min(1)
        for k in range(3):
            np.minimum.at(tags, triangles[:, k], low)
        tags = tags[tags]
        if np.array_equal(tags, previous):
            break
    return np.isin(tags[triangles[:, 0]], tags[ids.ravel()[seeds]])


def parts(i, x, n, t, mat):
    # All four wheels use a single instanced ring. The brake yokes
    # steer with the knuckles, but don't spin with the wheels.
    if i in (22, 23, 31, 32, 33, 34, 35, 36, 90, 91) or 113 <= i <= 124 or i >= 145:
        if i not in (146, 147, 148, 152, 160):
            return
    finish = FINISH[mat]
    part = "Shell"
    ratio = .085
    if i in (129, 131, 132, 136, 144, 146, 147, 148, 152, 160):
        part = "BrakeR" if i < 145 else "BrakeL"
        finish = CALIPER if i in (129, 146) else TRIM
        ratio = .032
    elif 130 <= i <= 143:
        part = "Rim"
        if i in (130, 135):
            finish = ("414553", .23, .8, 6)
        if i == 134:
            finish = ("c4c2ba", .25, .85, 6)
        if i == 138:
            finish = ("7d7a74", .43, .5, 0)
        if i == 142:
            finish = ("191b1e", .84, .01, 4)
        ratio = .037 if mat in (18, 19, 20) else .078
    elif i in (38, 39, 40, 43, 125, 126, 127, 128):
        finish = CALIPER if i in (39, 125) else TRIM
        ratio = .028
    elif i in (67, 75, 87):
        # 87 contains two separate doors and the fixed dashboard caps.
        center = x[t].mean(1)
        if i == 87:
            inside = ~connected(x, t, np.abs(x[:, 0]) > .94)
        for side, key in ((-1, "DoorL"), (1, "DoorR")):
            take = center[:, 0] * side > 0
            if i == 87:
                yield "Shell", x, n, t[take & inside], TRIM, .21
                take &= ~inside
            yield key, x, n, t[take], finish, .26 if i == 87 else .105
        return
    elif i in (62, 64, 72):
        part = "Wheel"
        finish = ALLOY if i == 62 else TRIM if i == 64 else SILK
        if i == 72:
            fixed = connected(x, t, x[:, 2] < -.68)
            yield "Shell", x, n, t[fixed], TRIM, .06
            t = t[~fixed]
    elif i in (2, 3, 7, 9, 11, 12, 101, 109):
        # Nested lenses and reflectors behind the same opaque strips.
        return
    elif i in (4, 8, 98, 100, 104, 106, 108, 112):
        part = "Lights"
        finish = LAMP if i in (4, 8) else LED
        if i == 108:
            finish = ("5e6f81", .12, .57, 5)
        ratio = .18
    elif i == 16:
        yield "Shell", x - np.array([0, .031, .005], dtype="f"), n, t, TRIM, .025
        part = "Wing"
        ratio = .135
    elif i in (86, 89):
        ratio = .185 if i == 86 else .24
    elif i in (24, 28, 46, 48, 49, 54, 92):
        ratio = .12
        if i in (24, 54, 92):
            finish = CARBON
        elif i == 28:
            finish = ("303036", .48, .065, 0)
    elif i in (71, 74, 76, 77, 79, 80):
        finish = TRIM
    elif i == 1:
        finish = ("998877", .3, .88, 0)
    elif i in (25, 82):
        ratio = .32
    elif i in (88, 19):
        ratio = .13
    yield part, x, n, t, finish, ratio


class Simplify:
    def __init__(self, file):
        lib = ct.CDLL(str(file.resolve()))
        self.reduce = lib.meshopt_simplifyWithAttributes
        count = ct.c_size_t
        ptr = ct.c_void_p
        self.reduce.restype = count
        self.reduce.argtypes = [ptr, ptr, count, ptr, count, count, ptr, count, ptr,
                                count, ptr, count, ct.c_float, ct.c_uint, ptr]
        self.reorder = lib.meshopt_optimizeVertexCache
        self.reorder.restype = None
        self.reorder.argtypes = [ptr, ptr, count, count]

    def __call__(self, x, n, indices, goal, weight, error, *, seams=None):
        out = np.empty_like(indices)
        w = np.broadcast_to(np.array(weight, np.float32), (n.shape[1],)).copy()
        length = self.reduce(out.ctypes.data, indices.ctypes.data, indices.size,
                             x.ctypes.data, len(x), 12, n.ctypes.data, n.strides[0],
                             w.ctypes.data, len(w), None if seams is None else seams.ctypes.data,
                             max(12, goal * 3), error, 4 | 8 | 32, None)
        result = np.empty(length, "u4")
        self.reorder(result.ctypes.data, out.ctypes.data, length, len(x))
        return result.reshape(-1, 3)


def compact(x, n, t):
    used, inv = np.unique(t.ravel(), return_inverse=True)
    # The source splits almost every edge for textures we no longer use.
    rows = np.column_stack((x[used], n[used])).round(6)
    rows, remap = np.unique(rows, axis=0, return_inverse=True)
    faces = remap.ravel()[inv.ravel()].reshape(-1, 3).astype("u4")
    return rows[:, :3].copy(), rows[:, 3:].copy(), faces


def fittings(groups):
    # The supplied shell was modelled with the doors shut. Bridge the gap
    # between the cockpit tub and the rocker, and add the pump receiver.
    def strip(a, b, finish, name="Shell"):
        tint, rough, metal, kind = finish
        rgb = np.array(list(bytes.fromhex(tint))) / 255
        x = np.array([(a[j], a[j + 1], b[j + 1], b[j]) for j in range(len(a) - 1)])
        n = np.cross(x[:, 1] - x[:, 0], x[:, 3] - x[:, 0])
        n /= np.maximum(np.linalg.norm(n, axis=1)[:, None], 1e-8)
        props = np.tile([*rgb, 1, rough, metal, kind, 0], (len(x)*4, 1))
        v = np.column_stack((x.reshape(-1, 3), np.repeat(n, 4, axis=0), props))
        t = np.arange(len(x)*4).reshape(-1, 4)[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3).astype("u4")
        groups[name].append((v.astype("<f4"), [t, t, t]))

    edge = [(-.87, .37), (-.61, .371), (-.28, .389), (-.06, .41),
            (.12, .449), (.22, .488), (.30, .545), (.37, .64)]
    for side in (-1, 1):
        inner = [(side*.54, .318, z) for z, y in edge]
        middle = [(side*.68, .345, z) for z, y in edge]
        outer = [(side*.845, y-.028, z) for z, y in edge]
        strip(inner, middle, TRIM)
        strip(middle, outer, CARBON)
        strip(outer, [(side*.83, .185, z) for z, y in edge], TRIM)
        strip(inner, [(side*.54, .199, z) for z, y in edge], TRIM)
        # Black hydraulic supports under the active air brake.
        for off in (-.009, .009):
            x = side * .453 + off
            strip([(x, .637, 2.), (x, .764, 2.)],
                  [(x, .637, 2.068), (x, .764, 2.068)], TRIM, "Wing")

    def ring(radius, h):
        a = np.linspace(0, 2*np.pi, 29)
        return np.column_stack((.913 + h - .34*radius*np.cos(a),
                                .722 + radius*np.cos(a), .832 + radius*np.sin(a)))

    strip(ring(.088, -.018), ring(.086, .006), TRIM)
    strip(ring(.086, .006), ring(.071, .008), ALLOY)
    strip(ring(.071, .008), ring(.058, .005), TRIM)
    strip(ring(.058, .005), ring(.0, .006), SILK)


def collect(path, simplify):
    groups = {k: [] for k in PIVOTS}
    shell = []
    for i, *data in read_glb(path):
        for name, x, n, t, finish, ratio in parts(i, *data):
            x, n, t = compact(x, n, t)
            if name == "Shell":
                shell.append(x)
            goal = max(28, int(len(t) * ratio))
            t = simplify(x, n, t, goal, .007 if finish == PAINT else .003, .013)
            if len(t) == 0:
                continue
            x, n, t = compact(x, n, t)
            lower = simplify(x, n, t, max(12, len(t) // 3), .003, .015)
            far = simplify(x, n, lower, max(6, len(t) // 12), .001, .044)
            tint, roughness, metal, kind = finish
            rgb = np.array(list(bytes.fromhex(tint))) / 255
            props = np.tile([*rgb, 1, roughness, metal, kind, 0], (len(x), 1))
            if i == 87:
                # Re-trim just the recessed door card, not the exterior.
                core = (abs(x[:, 0]) < .645) & (x[:, 1] < .726)
                props[core, :3] = [.175, .156, .15]
                props[core, 4:] = [.51, .1, 0, 0]
            groups[name].append((np.column_stack((x, n, props)).astype("<f4"), [t, lower, far]))
    fittings(groups)
    return groups, np.vstack(shell)


def merge(pieces):
    index = 0
    vertices = []
    tiers = [[], [], []]
    for v, lods in pieces:
        vertices.append(v)
        for parts, t in zip(tiers, lods):
            parts.append(t + index)
        index += len(v)
    return np.vstack(vertices), [np.vstack(t) for t in tiers]


def shade(points, shell):
    # Static occlusion of the body only. Do not bake a door or a moving
    # wheel's shadow into the paint. The voxel grid is discarded at export.
    grid = np.zeros((164, 100, 270), dtype=bool)
    offset = np.array([82, 24, 135], "f")
    grid[tuple((shell * 47 + offset).astype(int).T)] = True
    x, n = points[:, :3], points[:, 3:6]
    occlusion = np.zeros(len(x))
    for k in range(24):
        y = (k + .5) / 12 - 1
        r = np.sqrt(1 - y*y)
        axis = np.array([np.cos(k*2.4)*r, y, np.sin(k*2.4)*r], "f")
        dots = (n * axis).sum(1)
        taken = dots > .16
        origin = x[taken]*47 + n[taken]*.69 + offset
        hits = np.zeros(len(origin))
        for distance in (1.1, 2.1, 3.1, 4.2, 5.4, 6.6, 8, 9.5, 11, 13, 16, 19):
            hit = grid[tuple((origin + axis*distance).astype(int).T)]
            hits = np.maximum(hits, hit * (1 - distance / 25))
        occlusion[taken] += hits * dots[taken] / 6
    points[:, 9] = np.clip(1 - occlusion * .92, .24, 1)


def bake(path, library, output):
    groups, shell = collect(path, Simplify(library))
    parts = {}
    proxy = []
    for name, pieces in groups.items():
        vertices, tiers = merge(pieces)
        if name not in ("Rim", "Wheel", "BrakeL", "BrakeR"):
            shade(vertices, shell)
        vertices[:, :3] -= PIVOTS[name]
        print(name, len(vertices), [len(t) for t in tiers])
        parts[name] = vertices, tiers
        if name in ("Wheel", "BrakeL", "BrakeR"):
            continue
        take, remap = np.unique(tiers[2].ravel(), return_inverse=True)
        for pivot in (AXLES.values() if name == "Rim" else [PIVOTS[name]]):
            v = vertices[take].copy()
            if name == "Rim" and pivot[0] < 0:
                v[:, (0, 2, 3, 5)] *= -1
            v[:, :3] += pivot
            proxy.append((v, [remap.astype("<u4").reshape(-1, 3)] * 3))
    vertices, tiers = merge(proxy)
    parts["Distant"] = vertices, tiers[:1]
    with output.open("wb") as f:
        f.write(struct.pack("<I", len(parts)))
        for name, (v, tiers) in parts.items():
            f.write(struct.pack("<I", len(name)) + name.encode("ascii"))
            f.write(struct.pack("<3fII", *PIVOTS.get(name, (0, 0, 0)), len(v), len(tiers)))
            for first, last in ((0, 3), (3, 6), (6, 10), (10, 12), (12, 14)):
                f.write(v[:, first:last].tobytes())
            for t in tiers:
                f.write(struct.pack("<I", t.size))
                f.write(t[:, (0, 2, 1)].astype("<u4").tobytes())
        foley(f)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("archive", type=Path)
    cli.add_argument("library", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    bake(args.archive, args.library, args.output)

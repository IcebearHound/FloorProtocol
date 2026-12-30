"""Assemble the selected street fleet directly from licensed local archives.

Source axes are converted once (game forward -Z, driver at -X). Resolve the
opening windows, free the steering rims and split the additional door skins.
Do not check the archives or output data into the public repository.
"""
import argparse
from io import BytesIO
import json
from pathlib import Path
import struct
import zipfile

import numpy as np
from PIL import Image

from prepare_elva import Simplify

# Measured centre of the moving steering ring and inclination from vertical.
RACK = {
    "BWC_Diligence": (0.4, 0.85, -0.405, 0.42),
    "BWC_360": (0.4, 0.84, -0.33, 0.42),
    "BWC_Koerier": (0.385, 0.828, -0.275, 0.42),
    "BWC_Klomp": (0.37, 0.775, -0.06, 0.4),
    "BWC_Hoogland": (0.43, 1.05, -0.255, 0.45),
    "BWC_Commissaris": (0.42, 0.845, -0.35, 0.42),
    "Frack_Cruiser_91_B_Aero": (0.43, 0.88, -0.43, 0),
    "Frack_Enforcer": (0.4, 0.87, -0.43, 0.46),
    "Frack_Hearth": (0.42, 1.05, -0.62, 0.48),
    "Frack_Homestead": (0.4, 1.07, -0.62, 0.48),
    "Frack_Stampede": (0.4, 0.85, -0.215, 0.41),
    "Frack_Warden": (0.4, 1.07, -0.62, 0.48),
    "Spagatti_Alfresco": (0.4, 0.79, -0.29, 0.41),
    "Spagatti_Shu": (0.415, 0.625, -0.335, 0.39),
    "Spagatti_Vongola": (0.41, 0.78, -0.165, 0.42),
}
# Centre of the B pillar and the trailing edge of each extra rear door.
REAR = {
    "Frack_Cruiser_91_B_Aero": (.305, 1.18),
    "Frack_Enforcer": (.27, 1.01),
    "Frack_Hearth": (.062, 1.069),
    "Frack_Homestead": (.227, .99),
    "Frack_Warden": (.227, .99),
}
NAMES = {
    "Body": "Shell", "SoftTop_Roll": "Shell",
    "Door_Front_Left": "DoorL", "Door_Front_Right": "DoorR",
    "Door_Rear_Left": "RearL", "Door_Rear_Right": "RearR",
    "Wheel_Front_Left": "FL", "Wheel_Front_Right": "FR",
    "Wheel_Rear_Left": "RL", "Wheel_Rear_Right": "RR",
}
TURN = np.array([-1, 1, -1], dtype="f4")
ZERO = np.zeros(3, "f4")


def extract(doc, buf, index):
    prim = doc["meshes"][index]["primitives"][0]

    def read(i):
        a = doc["accessors"][i]
        view = doc["bufferViews"][a["bufferView"]]
        dtype = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]
        count = a["count"] * {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(buf, dtype, count, offset).reshape(a["count"], -1)

    tri = read(prim["indices"]).reshape(-1, 3)
    pos, normal, uv = (read(prim["attributes"][field])[tri]
                       for field in ("POSITION", "NORMAL", "TEXCOORD_0"))
    return pos * TURN, normal * TURN, uv


def millimetres(x):
    pts = np.rint(x.reshape(-1, 3) * 1000).astype("i8")
    return pts[:, 0] * 100000000 + pts[:, 1] * 10000 + pts[:, 2]


def group_faces(pos):
    """Union shared positions. UV seams and split normals are not hinges."""
    unique, indices = np.unique(millimetres(pos), return_inverse=True)
    faces = indices.reshape(-1, 3)
    a = faces.ravel()
    b = faces[:, (1, 2, 0)].ravel()
    parent = np.arange(len(unique))
    while True:
        i, j = parent[a], parent[b]
        if (i == j).all():
            break
        np.minimum.at(parent, np.maximum(i, j), np.minimum(i, j))
        while not (parent[parent] == parent).all():
            parent = parent[parent]
    ids = parent[faces[:, 0]]
    order = np.argsort(ids)
    yield from np.split(order, np.where(np.diff(ids[order]))[0] + 1)


# Inset lining, B pillar, rear trailing jamb, sill and base of the
# window. On these exports large flat polygons join the fixed floor
# even though the door handles, trims and windows are separate.
JAMBS = {
    "Frack_Cruiser_91_B_Aero": (.86, .302, 1.161, .202, .946),
    "Frack_Enforcer": (.832, .250, 1.010, .265, .961),
    "Frack_Hearth": (.820, .040, 1.100, .235, 1.138),
    "Frack_Homestead": (.845, .215, .983, .330, 1.271),
    "Frack_Warden": (.845, .215, .983, .330, 1.271),
    "Spagatti_Shu": (.765, .500, .500, .115, .766),
}


def free_panels(name, pos, parts, donor):
    if name not in JAMBS:
        return
    lining, split, rear, sill, belt = JAMBS[name]
    x, y, z = pos.mean(1).T
    outer = np.abs(pos[:, :, 0])
    zmin, zmax = pos[:, :, 2].min(1), pos[:, :, 2].max(1)
    start = donor[:, :, 2].min()
    # Use the jamb vertices, not just face centres: the sill, roof
    # and wheel arch continue *past* the opening and must stay put.
    shell = (outer.min(1) > lining - .012) & (y > sill) & (y < belt)
    front_door = (zmin >= start - .009) & (zmax <= split + .012)
    parts[(x > 0) & shell & front_door] = "DoorR"
    if rear == split:
        return
    back = (zmin >= split - .009) & (zmax <= rear + .012)
    side = shell & back
    if name == "Frack_Warden":
        # Grilles across the police windows follow the rear doors.
        side |= (outer.min(1) > .73) & (y > 1.245) & (y < 1.821) & (zmin > .15) & (zmax < 1.005)
    parts[side & (x < 0)] = "RearL"
    parts[side & (x > 0)] = "RearR"


def articulation(name, pos, pivots, donor):
    x, y, z, incline = RACK[name]
    centre = np.array([-x, y, z], "f4")
    pivots["Wheel"] = centre
    parts = np.full(len(pos), "Shell", dtype="U8")
    # The factory exports some passenger skins welded to the body. Keep
    # their own UVs (badges and door typography must not be mirrored).
    fixed = "DoorR" not in pivots
    twin = np.zeros(len(pos), bool)
    if fixed:
        twin = np.isin(millimetres(pos), millimetres(donor * [-1, 1, 1])).reshape(-1, 3).all(1)
        parts[twin] = "DoorR"
        pivots["DoorR"] = pivots["DoorL"] * [-1, 1, 1]
    if name in REAR:
        start, end = REAR[name]
        for side in ("L", "R"):
            pivots["Rear" + side] = pivots["Door" + side].copy()
            pivots["Rear" + side][2] = start
    steering = np.array([0., np.sin(incline), np.cos(incline)])
    for indices in group_faces(pos):
        pts = pos[indices].reshape(-1, 3)
        low = pts.min(0)
        high = pts.max(0)
        cx, cy, cz = (high + low) * .5
        w, h, d = high - low
        if abs(cx + x) < .22 and abs(cy - y) < .22 and abs(cz - z) < .15:
            rel = pts - centre
            if (np.linalg.norm(rel, axis=1).max() < .236
                    and np.abs(rel @ steering).max() < .108):
                parts[indices] = "Wheel"
                continue
        if fixed and cx > .55 and d < 1.52 and np.mean(twin[indices]) > .27:
            parts[indices] = "DoorR"
        if name in REAR and abs(cx) > .69 and w < .305 and d < end - start + .085:
            if low[2] >= start - .049 and high[2] <= end + .04 and cy > .36:
                parts[indices] = "RearL" if cx < 0 else "RearR"
    free_panels(name, pos, parts, donor)
    return parts


def colours(pos, uv, maps, name):
    mr, lamps, base, reverse = maps
    coords = uv.mean(axis=1)
    x, y = (np.clip(coords, 0, .999999) * mr.shape[0]).astype(int).T
    rough, metal = mr[y, x, 1:].T
    tag = np.zeros(len(pos), "f4")
    if name in ("FL", "FR", "RL", "RR"):
        tag[metal > 150] = 6
    elif name.endswith("Glass"):
        tag[:] = 4
    else:
        tag[(rough == 46) & (metal == 0)] = 1
        if name == "Shell":
            tag[lamps[y, x, 0] > 128] = 3
            tag[lamps[y, x, 1] > 128] = 2
            u, v = coords.T
            left, top, right, bottom = reverse
            tag[(u >= left) & (u <= right) & (v >= top) & (v <= bottom)
                & (pos.mean(1)[:, 2] > 1.5)] = 5
    rgb = base[y, x].max(axis=1)
    ref = np.percentile(rgb[tag == 1], 91) if (tag == 1).any() else 255
    shade = np.where(tag == 6, .41 + .59 * rgb / 255., np.clip(rgb / max(1., ref), .42, 1.))
    return np.column_stack((rough / 255., metal / 255., shade, np.ones(len(pos)), tag))


def geometry(zipfile_, root, info):
    name = info["name"]

    def read(key):
        return zipfile_.read(root + key)

    glb = read(info["files"]["glb"])
    nbytes = struct.unpack_from("<I", glb, 12)[0]
    doc = json.loads(glb[20:20 + nbytes])
    buf = memoryview(glb)[28 + nbytes:]
    png = read(info["textures"]["base_color"])

    def pixels(raw):
        return np.array(Image.open(BytesIO(raw)).convert("RGB"))

    maps = (pixels(read(info["textures"]["metallic_roughness"])),
            pixels(read(info["textures"]["light_mask"])), pixels(png),
            info["lens_uv"].get("reverse_lights", (-1, -1, -1, -1)))
    nodes = {i["name"]: i for i in info["nodes"]}
    pieces, pivots = {}, {"Shell": ZERO}
    source = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        assert not any(field in node for field in ("rotation", "scale", "matrix"))
        key = node["name"]
        point = np.array(nodes[key]["position"], "f4") * TURN
        pos, normal, uv = extract(doc, buf, node["mesh"])
        source[key] = (pos + point, normal, uv)
        if key in NAMES:
            pivots[NAMES[key]] = point

    def add(key, p, norm, tex):
        if not len(p):
            return
        tone = np.repeat(colours(p, tex, maps, key), 3, axis=0)
        data = np.column_stack((p.reshape(-1, 3), norm.reshape(-1, 3),
                                tone[:, :4], tex.reshape(-1, 2), tone[:, 4], np.zeros(len(tone))))
        pieces.setdefault(key, []).append(data.astype("f4"))

    pos, normal, uv = source.pop("Body")
    part = articulation(name, pos, pivots, source["Door_Front_Left"][0])
    for key in np.unique(part):
        mask = part == key
        add(str(key), pos[mask], normal[mask], uv[mask])
    for node, (pos, normal, uv) in source.items():
        if node in NAMES:
            add(NAMES[node], pos, normal, uv)
            continue
        assert node.startswith("Glass"), node
        if node in ("Glass_Front_Left", "Glass_Front_Right"):
            key = "Door" + node.split("_")[-1][0] + "Glass"
        elif node in ("Glass_Rear_Left", "Glass_Rear_Right") and "RearL" in pivots:
            key = "Rear" + node.split("_")[-1][0] + "Glass"
        else:
            key = "Glass"
        if key.startswith("Rear") and name in REAR:
            end = REAR[name][1]
            panel = pos.mean(axis=1)[:, 2] < end + .055
            add("Glass", pos[~panel], normal[~panel], uv[~panel])
            pos, normal, uv = pos[panel], normal[panel], uv[panel]
        pivots[key] = pivots.get(key[:-5], ZERO)
        add(key, pos, normal, uv)
    for key in ("Wheel", "DoorL", "DoorR", "FL", "FR", "RL", "RR"):
        if key not in pieces:
            raise ValueError(f"{name}: missing {key}")
    return png, pieces, pivots


def pack(file, rows, pivot, simplify, proxy=False):
    fields = np.vstack(rows).round(5).astype("f4")
    vertices, remap = np.unique(fields, axis=0, return_inverse=True)
    tri = remap.astype("<u4").reshape(-1, 3)
    x = vertices[:, :3].copy()
    # The texture atlas has hard material boundaries. A purely geometric
    # simplifier could replace a large door triangle with one from the
    # jamb and then stretch a strip of vinyl across the painted shell.
    channels = vertices[:, [3, 4, 5, 6, 7, 8, 10, 11, 12]].copy()
    order = np.argsort(millimetres(x))
    keys = millimetres(x)[order]
    changes = (np.abs(np.diff(channels[order, 3:], axis=0)) > [.1, .1, .27, .08, .08, .5]).any(1)
    boundaries = keys[1:][changes & (keys[:-1] == keys[1:])]
    seams = np.isin(millimetres(x), boundaries).astype(np.uint8) * 2

    def reduce(ratio, weight, limit):
        weights = (weight, weight, weight, .08, .105, .018, .105, .105, .33)
        return simplify(x, channels, tri, int(ratio * len(tri)), weights, limit, seams=seams)

    tiers = [tri]
    if proxy:
        tiers[0] = reduce(.12, .016, .037)
    elif len(tri) > 240:
        for ratio, error in ((.56, .006), (.23, .018)):
            tiers.append(reduce(ratio, .028, error))
    take, inv = np.unique(np.concatenate(tiers).ravel(), return_inverse=True)
    vertices = vertices[take]
    vertices[:, :3] -= pivot
    file.write(struct.pack("<3fII", *pivot, len(vertices), len(tiers)))
    for start, stop in ((0, 3), (3, 6), (6, 10), (10, 12), (12, 14)):
        file.write(vertices[:, start:stop].astype("<f4").tobytes())
    offset = 0
    inv = inv.reshape(-1, 3)
    for level in tiers:
        file.write(struct.pack("<I", level.size))
        file.write(inv[offset:offset + len(level), (0, 2, 1)].astype("<u4").tobytes())
        offset += len(level)
    return len(tiers[0])


def bake(archives, library, dest, which):
    simplify = Simplify(library)
    dest.mkdir(exist_ok=True, parents=True)
    for name in RACK:
        key = name.lower().replace("_", "")
        if which and key not in which:
            continue
        path = archives / (name.split("_")[0].lower() + "-vehicle-pack-glb-blend.zip")
        with zipfile.ZipFile(path) as archive:
            root = next(m for m in archive.namelist() if m.endswith("/vehicles.json")).removesuffix("vehicles.json")
            meta = json.loads(archive.read(root + "vehicles.json"))
            record = next(r for r in meta["vehicles"] if r["name"] == name)
            png, pieces, pivots = geometry(archive, root, record)
        with (dest / (key + ".tmp")).open("wb") as out:
            out.write(struct.pack("<I", len(png)))
            out.write(png)
            out.write(struct.pack("<fI", RACK[name][3], len(pieces) + 1))
            near = 0
            distant = []
            for part, rows in pieces.items():
                out.write(struct.pack("<I", len(part)) + part.encode("ascii"))
                near += pack(out, rows, pivots[part], simplify)
                if part != "Wheel":
                    distant.extend(rows)
            out.write(struct.pack("<I", 7) + b"Distant")
            far = pack(out, distant, ZERO, simplify, True)
        print(key, near, far, {k: sum(len(i) // 3 for i in v) for k, v in pieces.items()
                              if k in ("DoorL", "DoorR", "RearL", "Wheel")}, flush=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("archives", type=Path)
    cli.add_argument("library", type=Path)
    cli.add_argument("output", type=Path)
    cli.add_argument("keys", nargs="*")
    args = cli.parse_args()
    bake(args.archives, args.library, args.output, args.keys)

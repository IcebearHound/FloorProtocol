"""Prepare the small in-place 100STYLE bank, not a copy of the full corpus.

Python 3.14.5, numpy==2.6.0, scipy==1.18.1. Pass the extracted 100STYLE
directory (Frame_Cuts.csv beside Neutral/, Balance/, ...). Flat input with
just the selected BVHs is also accepted. No network or engine is required.
Source & attribution: ../licenses/100STYLE-CC-BY-4.0.txt.
"""
import argparse
import csv
from pathlib import Path
import re

import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as R

# Zero-based frames in the original 60 Hz BVHs. Walk/runs share left/right
# contact phase, not a file start, and follow a straight part of each lap.
# Keep both sidesteps: leading and trailing knees have quite different arcs.
CUTS = {
    "idle": ("Neutral_ID", 835, 1285),
    "relaxed": ("ArmsBySide_ID", 996, 1248),
    "walk": ("Neutral_FW", 555, 637),
    "stride": ("BigSteps_FW", 457, 549),
    "run": ("Neutral_FR", 483, 531),
    "sprint": ("Rushed_FR", 1667, 1707),
    "walk_back": ("Neutral_BW", 570, 652),
    "run_back": ("Neutral_BR", 4625, 4664),
    "walk_left": ("Neutral_SW", 592, 661),
    "walk_right": ("Neutral_SW", 5483, 5557),
    "run_left": ("Neutral_SR", 801, 842),
    "run_right": ("Neutral_SR", 2706, 2743),
    "crouch": ("Crouched_FW", 1016, 1095),
    "crouch_back": ("Crouched_BW", 3144, 3224),
    "crouch_left": ("Crouched_SW", 1324, 1394),
    "crouch_right": ("Crouched_SW", 4964, 5035),
    "crouch_idle": ("Crouched_ID", 667, 919),
    "carry": ("Heavyset_FW", 798, 876),
    "carry_back": ("Heavyset_BW", 916, 1001),
    "carry_left": ("Heavyset_SW", 1833, 1916),
    "carry_right": ("Heavyset_SW", 5300, 5377),
    "carry_idle": ("Heavyset_ID", 1190, 1442),
    "jump": ("TwoFootJump_FR", 591, 619),
    "land": ("TwoFootJump_FR", 619, 629),
    "climb": ("HighKnees_FW", 592, 683),
    "board": ("Balance_ID", 684, 1020),
    "bike": ("BentKnees_ID", 970, 1222),
    "pillion": ("WideLegs_ID", 1027, 1279),
    "inspect": ("InTheDark_ID", 1199, 1451),
    "guard": ("ShieldedRight_ID", 985, 1237),
    "slump": ("Depressed_ID", 1334, 1586),
    "strike": ("Punch_FR", 2821, 2857),
}
ONCE = {"jump", "land", "strike"}
# Advancement per full cycle on a reference leg. The normal walk in the
# original session is a stroll. Fit it to the game's faster walking speed.
STRIDES = {
    "walk": 1.65, "run": 2.66, "carry": 1.52, "crouch": 1.08,
    "walk_back": 1.42, "run_back": 1.93,
    "walk_left": 1.14, "walk_right": 1.14, "run_left": 1.74, "run_right": 1.74,
    "crouch_back": .98, "crouch_left": .84, "crouch_right": .84,
    "carry_back": 1.31, "carry_left": 1.06, "carry_right": 1.06,
}
# Contact keys of the leading left and right feet in each sampled cycle.
# A side shuffle in particular does not land at the widest stance.
CONTACTS = {
    "walk": (7, 23), "run": (9, 26), "carry": (6, 22), "crouch": (7, 23),
    "walk_back": (9, 25), "run_back": (12, 29),
    "walk_left": (7, 22), "walk_right": (9, 27), "run_left": (7, 31), "run_right": (14, 27),
    "crouch_back": (5, 21), "crouch_left": (8, 23), "crouch_right": (7, 23),
    "carry_back": (7, 22), "carry_left": (8, 24), "carry_right": (6, 23),
}
N = 32
PARENTS = [-1, 0, 1, 2, 3, 4, 5, 4, 7, 8, 9, 4, 11, 12, 13, 0, 15, 16, 17, 0, 19, 20, 21]
NAMES = ["Hips", "Chest", "Chest2", "Chest3", "Chest4", "Neck", "Head"]
for group in (("Collar", "Shoulder", "Elbow", "Wrist"), ("Hip", "Knee", "Ankle", "Toe")):
    NAMES.extend(side + bone for side in ("Right", "Left") for bone in group)


def unit(v):
    return v / np.maximum(1e-8, np.linalg.norm(v, axis=-1, keepdims=True))


def swing(a, b):
    """Minimal swing between segment directions, without copying XSens twist."""
    a, b = unit(a), unit(b)
    cross = np.cross(a, b)
    return R.from_quat(np.column_stack((cross, 1 + (a * b).sum(axis=-1))))


def read(folder, name, start, end, limits):
    style, kind = name.split("_")
    row = limits[style]
    margin = max(7, round(.14 * (end - start)))
    if not (int(row[kind + "_START"]) <= start - margin < end + margin < int(row[kind + "_STOP"])):
        raise ValueError(f"{name}: outside Frame_Cuts.csv")
    path = folder / style / (name + ".bvh")
    if not path.exists():
        path = folder / path.name
    header, motion = path.read_text(encoding="ascii").split("MOTION")
    names = re.findall(r"(?:ROOT|JOINT) (\w+)", header)
    channels = re.findall(r"CHANNELS (\d+ .+)", header)
    order = "Yrotation Xrotation Zrotation"
    if names != NAMES or channels != ["6 Xposition Yposition Zposition " + order] + ["3 " + order] * 22:
        raise ValueError(f"{name}: expected the original XSens 100STYLE skeleton")
    offsets = np.array([line.split() for line in re.findall(
        r"(?:ROOT|JOINT) \w+\s+\{\s+OFFSET ([^\n]+)", header)], dtype=float) * .01
    count, step, *frames = motion.strip().splitlines()
    if abs(float(step.split(":")[1]) - 1/60) > 1e-6 or len(frames) != int(count.split(":")[1]):
        raise ValueError(f"{name}: unexpected timeline")
    data = np.array([f.split() for f in frames[start-margin:end+margin+1]], dtype=float)
    local = R.from_euler("YXZ", data[:, 3:].reshape(-1, 3), degrees=True)
    local = local.as_matrix().reshape(len(data), len(NAMES), 3, 3)
    # Remove heading along the path, not pelvis twist. World travel and the
    # ballistic trajectory belong to the simulation; keep small weight shifts.
    yaw = np.unwrap(np.arctan2(local[:, 0, 0, 2], local[:, 0, 2, 2]))
    span = slice(margin, -margin)
    trend = np.polyval(np.polyfit(np.arange(len(yaw))[span], yaw[span], 1), np.arange(len(yaw)))
    facing = R.from_euler("Y", -trend[:, None])
    local[:, 0] = facing.as_matrix() @ local[:, 0]
    root = data[:, :3] * .01
    root -= (root[margin] + np.arange(-margin, end-start+margin+1)[:, None] *
             (root[-margin-1] - root[margin]) / (end-start)) * [1, 0, 1]
    root = facing.apply(root)
    root[:, [0, 2]] -= root[span][:, [0, 2]].mean(axis=0)
    glob, points = np.empty_like(local), np.zeros(local.shape[:3])
    glob[:, 0] = local[:, 0]
    for i, parent in enumerate(PARENTS[1:], 1):
        glob[:, i] = glob[:, parent] @ local[:, i]
        points[:, i] = points[:, parent] + glob[:, parent] @ offsets[i]
    return root, points, [R.from_matrix(glob[:, i]) for i in range(len(NAMES))], margin


def sample(values, margin, loop):
    """Crossfade overlapping ends, including the tangent at the wrap."""
    length = len(values) - 1 - 2 * margin
    f = CubicSpline(np.arange(len(values)) - margin,
                    gaussian_filter1d(values, max(.65, length/N*.28), axis=0))
    x = np.linspace(0, length, N + 1)
    out = f(x)
    if loop:
        distance = np.where(x > length/2, x-length, x)
        edge = abs(distance) < margin
        x = distance[edge, None]
        w = .5 + .5 * np.sin(x * np.pi / (2 * margin))
        out[edge] = f(x[:, 0] + length) * (1-w) + f(x[:, 0]) * w
        out[-1] = out[0]
    return out


def extract(folder, key, ref, limits):
    name, start, end = CUTS[key]
    # Solve the two parts of a jump with a shared heading and trajectory.
    leap = key in ("jump", "land")
    first, last = (CUTS["jump"][1], CUTS["land"][2]) if leap else (start, end)
    root, p, g, margin = read(folder, name, first, last, limits)
    p0, rest = ref
    out = {}
    for role, i, parent in [("hips", 0, None), ("spine", 4, 0), ("neck", 5, 4), ("head", 6, 5)]:
        # Express the local articulation in the actor's anatomical axes,
        # not any target rig's bind axes. The four chest links collapse here.
        pose = g[i] if parent is None else rest[parent] * g[parent].inv() * g[i]
        out[role] = (pose * rest[i].inv()).as_rotvec()
    for side, arm, hip in (("left_", 12, 19), ("right_", 8, 15)):
        basis = rest[4] * g[4].inv()
        upper = swing(p0[arm+1]-p0[arm], basis.apply(p[:, arm+1]-p[:, arm]))
        lower = swing(p0[arm+2]-p0[arm+1], upper.inv().apply(basis.apply(p[:, arm+2]-p[:, arm+1])))
        out[side+"arm"] = upper.as_rotvec()
        out[side+"forearm"] = lower.as_rotvec()
        wrist = rest[arm+1] * g[arm+1].inv() * g[arm+2] * rest[arm+2].inv()
        out[side+"hand"] = wrist.as_rotvec() * .55
        if key == "board":
            out[side+"reach"] = p[:, arm+2]
        if key == "climb":
            # A vault is supported by the hands, not by level ground. Use
            # recorded hip/knee angles instead of pinning either ankle.
            thigh = unit(p[:, hip+1] - p[:, hip])
            shin = unit(p[:, hip+2] - p[:, hip+1])
            lift = np.arctan2(thigh[:, 2], -thigh[:, 1])
            flex = np.arccos(np.clip((thigh*shin).sum(axis=1), -1, 1))
            for joint, pitch in (("thigh", -lift*.8), ("shin", flex*.56),
                                 ("foot", (lift*.8-flex*.56)*.7)):
                out[side+joint] = pitch[:, None] * [1., 0., 0.]
        if key in STRIDES or key in ("sprint", "stride", "jump", "land"):
            foot = p[:, hip+2]
            step = foot.copy()
            step[:, 0] -= .1075 if hip == 19 else -.1075
            step[:, 1] += root[:, 1]
            out[side+"step"] = step
            out[side+"foot"] = (g[hip+2] * rest[hip+2].inv()).as_rotvec()
            # Lateral knee travel, separate from the ankle path.
            out[side+"knee"] = p[:, hip+1] - .5*(p[:, hip]+foot)
    root[:, 1] -= .99
    out["root"] = root
    if leap:
        out = {k: v[start-first:end-first+2*margin+1] for k, v in out.items()}
    return {k: sample(v, margin, key not in ONCE) for k, v in out.items()}


def ease(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2*t)


def fit_steps(key, take):
    """Contact-correct the reference soles. Live rigs solve their own lengths."""
    if "left_step" not in take:
        return
    leap = key in ("jump", "land")
    side = key.endswith(("_left", "_right"))
    run = key.startswith("run")
    if not leap:
        a, b = CONTACTS[key]
        t = np.interp(np.arange(N+1), [-8, 8, 24, 40], [b-N, a, b, a+N]) % N
        for channel, samples in take.items():
            take[channel] = CubicSpline(np.arange(N+1), samples, bc_type="periodic")(t)
            take[channel][-1] = take[channel][0]
    left, right = take["left_step"], take["right_step"]
    root = take["root"]
    # Remove the common above-ground component, even for a two-foot jump.
    # Keep the ankle difference and the *time* of flight, never root motion.
    support = np.minimum(left[:, 1], right[:, 1]).copy()
    flight = np.zeros(N+1)
    if run:
        # Ground both contact keys even when the performer's heel is raised.
        since = (np.arange(N+1) - N//4) % (N//2)
        window = ease((since-8)/3) * ease((16-since)/3)
        flight = np.clip((support - .139) * .52, 0, .021) * window
    if leap:
        root[:, 1] -= np.maximum(0, support - .12)
    if key.startswith("crouch"):
        root[:, 1] -= .255
    axis = 0 if side else 2
    for sign, limb in ((1, "left_"), (-1, "right_")):
        step, ankle = take[limb+"step"], take[limb+"foot"]
        step[:, 1] = np.maximum(0, step[:, 1] - support - .006) + flight
        if not leap:
            stride = STRIDES[key]
            forward = -1 if key.endswith(("_back", "_right")) else 1
            stance = (7 if side else 8) if run else (11 if side else 14)
            phase = (np.arange(N+1) - (8 if sign == 1 else 24) - stance/2 + N/2) % N - N/2
            outside = np.abs(phase) - stance/2
            # The planted segment travels at ground speed. Leave room for
            # toe-off: extending a flat-footed line into the swing forces
            # the pelvis to drop at each reach, especially on side shuffles.
            weight = ease(1 - outside/3.4)
            center = sign*.123 if side else 0.
            plant = center - forward * stride * phase/N
            raw = step[:, axis]
            width = np.ptp(raw)
            if width < .1:
                raise ValueError(f"{key}.{limb}: no swing")
            span = stride * (stance + 1.5) / N
            swing = (raw - (raw.min() + raw.max())/2) * span/width + center
            path = plant*weight + swing*(1-weight)
            path = gaussian_filter1d(path[:-1], 1.05, mode="wrap")
            step[:, axis] = np.r_[path, path[0]]
            if side:
                step[:, 0] = sign * np.maximum(sign*step[:, 0], -.039)
                step[:, 2] = (step[:, 2] - step[:, 2].mean()) * .65
            else:
                step[:, 0] = (step[:, 0] - step[:, 0].mean()) * .52
            step[:, 1] = flight + (step[:, 1]-flight)*ease(outside/2.5)*(1.17 if run else 1.)
        if leap:
            step[:, 0] *= .4
        # Do not put a long boot toe into the floor on a tiny support shift.
        lift = step[:, 1] - flight
        if key == "jump":
            # Keep the pointed feet through flight. Open the ankle again
            # before the physics body reports contact, including a long fall
            # that holds the final frame until the landing clip is started.
            lift += np.maximum(0, support - .12) * ease((N-np.arange(N+1))/5)
        freedom = np.clip(lift/.25, 0, .85)
        ankle[:, 0] = np.clip(ankle[:, 0], -freedom, freedom)
        ankle[:, 1] = np.clip(ankle[:, 1], -.18, .18)
        ankle[:, 2] = np.clip(ankle[:, 2], -.15*freedom, .15*freedom)


def generate(folder):
    with (folder / "Frame_Cuts.csv").open(encoding="utf-8-sig") as csv_file:
        limits = {row["STYLE_NAME"]: row for row in csv.DictReader(csv_file)}
    _, points, rotations, margin = read(folder, *CUTS["idle"], limits)
    ref = (points[margin], [r[margin] for r in rotations])
    bank = {key: extract(folder, key, ref, limits) for key in CUTS}
    # Blend phase-matched strides, not an arm swing layered over another walk.
    mix = {"walk": ("stride", .35), "run": ("sprint", .46)}
    for key, (other, blend) in mix.items():
        longer = bank.pop(other)
        for channel, values in bank[key].items():
            values += (longer[channel] - values) * blend
    # Transfer a little of Balance_ID's actual shift without its spread
    # arms. This gives the neutral stance a readable supporting side and
    # the seated torsos some movement without moving the saddle anchor.
    for key, amount in (("idle", .24), ("bike", .28), ("pillion", .38)):
        for channel in ("hips", "spine", "neck", "head", "root"):
            balance = bank["board"][channel]
            bank[key][channel] += (balance - balance[:-1].mean(axis=0)) * amount
    for key, take in bank.items():
        fit_steps(key, take)
        if key == "crouch_idle":
            take["root"][:, 1] -= .20
        for name, values in take.items():
            if values.shape != (N+1, 3) or not np.isfinite(values).all():
                raise ValueError(f"{key}.{name}: bad channel")
            if key not in ONCE and not np.allclose(values[0], values[-1]):
                raise ValueError(f"{key}.{name}: unclosed loop")
        if key in STRIDES:
            axis = 0 if key.endswith(("_left", "_right")) else 2
            sign = -1 if key.endswith(("_back", "_right")) else 1
            travel = sign * STRIDES[key] * 3/N
            for limb, strike in (("left_step", 8), ("right_step", 24)):
                if take[limb][strike, 1] != 0:
                    raise ValueError(f"{key}.{limb}: missed contact")
                sweep = take[limb][strike+2, axis] - take[limb][strike+5, axis]
                if abs(sweep - travel) > .005:
                    raise ValueError(f"{key}.{limb}: inconsistent support speed")
    for k, pose in bank["jump"].items():
        if not np.allclose(pose[-1], bank["land"][k][0]):
            raise ValueError(f"discontinuous landing: {k}")
    return bank


def resource(bank):
    # Plain Godot resource: export discovers it through preload. No Python,
    # BVH parser, file-system scan or network fetch in the player.
    yield '[gd_resource type="Resource" format=3]\n\n[resource]'
    yield 'resource_name = "100STYLE — Ian Mason (CC BY 4.0), Floor Protocol adaptation"'
    for key, take in bank.items():
        yield f'metadata/{key} = {{'
        fields = []
        for name, values in take.items():
            data = ", ".join(f"{v:.5f}".rstrip("0").rstrip(".") if abs(v) >= .000005 else "0"
                             for v in values.flat)
            fields.append(f'"{name}": PackedVector3Array({data})')
        if key in STRIDES:
            fields.append(f'"stride": {STRIDES[key]}')
            fields.append(f'"mean_y": {take["root"][:-1, 1].mean():.5f}')
        yield ",\n".join(fields)
        yield "}"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--out", type=Path,
                        default=Path(__file__).resolve().parents[1] / "assets/motion/100style.tres")
    args = parser.parse_args()
    clips = generate(args.folder)
    args.out.parent.mkdir(exist_ok=True, parents=True)
    args.out.write_text("\n".join(resource(clips)) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(clips)} takes, {sum(len(t) for t in clips.values())} curves -> {args.out}")

"""Author the east-street runners. No skeleton or sample library is shipped.

Source: The 100STYLE Dataset - Ian Mason, CC BY 4.0, Zenodo 8127870.
https://www.ianxmason.com/100style/  (100STYLE.zip, original 60 Hz BVH).
Python 3.10, pip install numpy==1.26.4 scipy==1.15.3
python dev/cast/bake_retreat.py /path/to/100STYLE

Use the extracted directory or just the five <Style>_FR.bvh files beneath
it. Only short forward performances are used. Remove curved room travel,
crossfade at matching contacts and keep whole-body rotation, weight shift
and time in the air. The trailing glance is a separate, non-looping take.
"""

import sys
from pathlib import Path
import io
import numpy as np
from scipy.spatial.transform import Rotation
from scipy.ndimage import gaussian_filter1d as blur


def read_bvh(path):
    header, body = path.read_text("ascii").split("MOTION")
    clip = np.loadtxt(io.StringIO(body.strip()), skiprows=2)
    stack = []
    count = 0
    xyz = {}
    rot = {}
    for line in header.splitlines():
        fields = line.split()
        if not fields:
            continue
        if fields[0] in ("ROOT", "JOINT"):
            name = fields[1]
        elif fields[0] == "End":
            name = stack[-1] + "End"
        elif fields[0] == "{":
            parent = stack[-1] if stack else None
            stack.append(name)
        elif fields[0] == "}":
            stack.pop()
        elif fields[0] == "OFFSET":
            offset = np.array(fields[1:], float) / 100
            if parent:
                xyz[name] = xyz[parent] + rot[parent] @ offset
        elif fields[0] == "CHANNELS":
            if not parent:
                xyz[name] = clip[:, :3] / 100
                count = 3
            assert fields[-3:] == ["Yrotation", "Xrotation", "Zrotation"]
            r = Rotation.from_euler("YXZ", clip[:, count : count + 3], degrees=True).as_matrix()
            count += 3
            rot[name] = rot[parent] @ r if parent else r
    assert count == clip.shape[1]
    return xyz, rot


OUT = Path(__file__).resolve().parents[2] / "assets" / "after_hours"
CUTS = {
    "pace": ("Neutral", 499, 547),
    "veer": ("CrowdAvoidance", 447, 493),
    "hurry": ("Rushed", 469, 504),
    "drive": ("Angry", 519, 552),
}
# Avoidance leaves an open hand, while the two sprints have a closed grip.
GRIP = {"pace": 0.70, "veer": 0.30, "hurry": 1.0, "drive": 1.0}
# Source absolute rotations on a +Z-facing T-stance, keyed by Mixamo joint.
JOINTS = {
    "Hips": "Hips",
    "Spine": "Chest",
    "Spine1": "Chest2",
    "Spine2": "Chest4",
    "Neck": "Neck",
    "Head": "Head",
}
for side in ("Left", "Right"):
    for target, source in zip(
        ("Shoulder", "Arm", "ForeArm", "UpLeg", "Leg", "Foot", "ToeBase"),
        ("Collar", "Shoulder", "Elbow", "Hip", "Knee", "Ankle", "Toe"),
    ):
        JOINTS[side + target] = side + source


def take(root, style):
    (path,) = root.rglob(style + "_FR.bvh")
    xyz, rot = read_bvh(path)
    pelvis = xyz["Hips"]
    travel = blur(pelvis, 9, axis=0, order=1)
    yaw = np.arctan2(travel[:, 0], travel[:, 2])
    facing = Rotation.from_euler("y", -yaw).as_matrix()
    return xyz, {bone: facing @ r for bone, r in rot.items()}, facing


def look_back(root):
    # Spine, neck and head turn in succession. Don't make him check behind
    # himself on every stride or bake the turn into everyone else's cycle.
    _, rot, _ = take(root, "Followed")

    def angle(joint):
        forward = rot[joint][346:407:3, :, 2]
        return np.unwrap(np.arctan2(forward[:, 0], forward[:, 2]))

    chest = angle("Chest4")
    head = angle("Head")
    lean = angle("Neck")
    twist = np.column_stack((chest, lean - chest, head - lean))
    twist -= np.linspace(twist[0], twist[-1], len(twist))
    return blur(twist, 0.7, axis=0) * np.hanning(len(twist))[:, None] ** 0.42


def stitch(values, start, end, quaternion=False):
    length = end - start
    # Blend both sides of the seam across a short window of the *same*
    # step, preserving velocity rather than inserting a static last key.
    frame = np.linspace(0, length, int(np.ceil(length / 2)), endpoint=False)

    def sample(t):
        i = np.floor(t).astype(int)
        a, b = values[i], values[i + 1]
        if quaternion:
            b = b * np.sign(np.sum(a * b, axis=1, keepdims=True))
        return a + (b - a) * (t - i)[:, None]

    normal = sample(start + frame)
    other = sample(start + frame + np.where(frame < length / 2, length, -length))
    if quaternion:
        other *= np.sign(np.sum(normal * other, axis=1, keepdims=True))
    t = np.minimum(frame, length - frame) / 6.0
    weight = (0.5 + 0.5 * np.cos(np.pi * np.minimum(t, 1.0))) * 0.5
    result = normal + (other - normal) * weight[:, None]
    if quaternion:
        result /= np.linalg.norm(result, axis=1, keepdims=True)
    return result


def direct(turns, name, direction, target):
    # Shortest swing preserves the recorded twist.
    axis = np.cross(direction, target)
    size = np.linalg.norm(axis, axis=1, keepdims=True)
    angle = np.arctan2(size, (direction * target).sum(axis=1, keepdims=True))
    swing = Rotation.from_rotvec(axis * angle / np.maximum(size, 1e-8)).as_matrix()
    turns[name] = swing @ turns[name]


def stage(turns, xyz, style):
    # The XSens head's forward axis points down even on a level gaze. Fit it
    # to the face on the district casts and keep the original glances.
    pitch = {"Neutral": 21, "CrowdAvoidance": 26, "Rushed": 36, "Angry": 34}[style]
    for joint, part in [("Neck", 0.42), ("Head", 1.0)]:
        turns[joint] = (
            turns[joint] @ Rotation.from_euler("x", -part * pitch, degrees=True).as_matrix()
        )
    for side, sign in [("Left", 1), ("Right", -1)]:
        shoulder, elbow = side + "Shoulder", side + "Elbow"
        arm = sign * turns[shoulder][:, :, 0]
        fore = sign * turns[elbow][:, :, 0]
        if style != "Neutral":
            # The original Angry and Rushed performances throw a straight
            # arm far behind the body. Keep timing and asymmetric drive but
            # soften the elbow and bring the wrist back in under the ribs.
            a = np.arctan2(arm[:, 2], -arm[:, 1])
            b = np.arctan2(fore[:, 2], -fore[:, 1])
            if style == "CrowdAvoidance":
                a = 0.72 * a - 0.13
                b = 0.78 * b + 0.34
            else:
                thigh = -turns[side + "Hip"][:, :, 1]
                reach = np.arctan2(thigh[:, 2], -thigh[:, 1])
                a = 0.77 * a + (0.065 if style == "Angry" else 0.19) + 0.59 * (0.17 - reach)
                b = 0.10 * b + 0.90 * (a + 1.78 + 0.22 * np.clip(0.36 - reach, 0.0, 1.0))
            for joint, link, angle in [(shoulder, arm, a), (elbow, fore, b)]:
                out = link[:, 0] * 0.68 + sign * (0.075 if joint == shoulder else -0.055)
                reach = np.sqrt(1.0 - out * out)
                target = np.column_stack((out, -np.cos(angle) * reach, np.sin(angle) * reach))
                direct(turns, joint, link, target)
        # Make thumbs lead, keeping the recorded wrist trajectories. A
        # literal transfer to mitten rigs leaves both palms facing up.
        x = turns[elbow][:, :, 0]
        hint = np.array([sign, 0.63 if style == "CrowdAvoidance" else 0.4, 0.04])
        z = np.cross(x, hint)
        z /= np.maximum(1e-7, np.linalg.norm(z, axis=1, keepdims=True))
        y = np.cross(z, x)
        turns[elbow] = np.stack((x, y, z), axis=2)
        if style in ("Rushed", "Angry"):
            # Recover the heel only after the toes have left the pavement.
            lift = np.clip((xyz[side + "Toe"][:, 1] - 0.14) / 0.24, 0.0, 1.0)
            roll = Rotation.from_euler("x", lift * lift * (3.0 - 2.0 * lift) * 0.33).as_matrix()
            for joint in ["Knee", "Ankle", "Toe"]:
                turns[side + joint] = roll @ turns[side + joint]


def extract(root, style, start, end):
    xyz, rot, face = take(root, style)
    stage(rot, xyz, style)
    hips = xyz["Hips"]
    metres = np.linalg.norm((hips[end] - hips[start])[[0, 2]])
    shift = (face @ (hips - blur(hips, 7, axis=0))[:, :, None])[:, :, 0]
    contact = np.minimum(xyz["LeftToe"][:, 1], xyz["RightToe"][:, 1])
    shift[:, 1] = np.maximum(0, contact - 0.022)
    shift = stitch(shift, start, end)
    turns = []
    for joint in JOINTS.values():
        quat = Rotation.from_matrix(rot[joint]).as_quat()
        turns.append(stitch(quat, start, end, True))
    # Match the game's existing left / right footfall events at 1/4 and 3/4.
    left = xyz["LeftToe"]
    relative = (face @ (left - hips)[:, :, None])[:, :, 0]
    leading = np.argmax(relative[start:end, 2] - 0.7 * left[start:end, 1])
    slip = round(len(shift) * (0.25 - (leading + 3) / (end - start)))
    return metres, np.roll(shift, slip, axis=0), np.roll(np.stack(turns, axis=1), slip, axis=0)


def packed(values):
    assert np.isfinite(values).all()
    return ", ".join(f"{x:.5f}".rstrip("0").rstrip(".") for x in values.flatten())


def bake(root):
    look = look_back(root)
    for name, (style, start, end) in CUTS.items():
        metres, shift, turns = extract(root, style, start, end)
        rows = [
            '[gd_resource type="Resource" load_steps=2 format=3]',
            "",
            '[ext_resource type="Script" path="res://scripts/campaign/retreat_take.gd" id="1"]',
            "",
            "[resource]",
            'script = ExtResource("1")',
            'resource_name = "100STYLE / ' + style + ' / Ian Mason"',
            f"metres = {metres:.5f}",
            f"period = {(end - start) / 60:.6f}",
            f"grip = {GRIP[name]}",
            "joints = PackedStringArray(" + ", ".join(f'"{key}"' for key in JOINTS) + ")",
            "shift = PackedVector3Array(" + packed(shift) + ")",
            "turns = PackedVector4Array(" + packed(turns) + ")",
        ]
        if name == "veer":
            rows.append("glance = PackedVector3Array(" + packed(look) + ")")
        (OUT / f"escape_{name}.tres").write_text(
            "\n".join(rows) + "\n", encoding="utf8", newline="\n"
        )
        print(f"{name}: {len(shift)} poses, {metres:.2f} m, {metres * 60 / (end - start):.2f} m/s")


if __name__ == "__main__":
    bake(Path(sys.argv[1]))

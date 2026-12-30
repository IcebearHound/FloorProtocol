"""Author the east-street runners. No skeleton or sample library is shipped.

Source: The 100STYLE Dataset - Ian Mason, CC BY 4.0, Zenodo 8127870.
https://www.ianxmason.com/100style/  (100STYLE.zip, original 60 Hz BVH).
Python 3.10, pip install numpy==1.26.4 scipy==1.15.3
python dev/cast/bake_retreat.py /path/to/100STYLE

Use the extracted directory or just the five <Style>_FR.bvh files beneath
it. Only short forward performances are used. Remove curved room travel,
crossfade at matching contacts and keep whole-body rotation, weight shift
and timing between the limbs. Refit the support and flight to a faster
sprint. The trailing glance is a separate, non-looping take.
"""

import sys
from pathlib import Path
import io
import numpy as np
from scipy.spatial.transform import Rotation
from scipy.interpolate import CubicSpline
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
    shift = np.roll(shift, slip, axis=0)
    turns = np.roll(np.stack(turns, axis=1), slip, axis=0)
    # Use the same capture precision as the original jogging takes.
    return shift.round(5), turns.round(5)


# Distance and period of a full LEFT-to-LEFT stride. The source studio
# runs are short (1.4–1.9 m). Playing them at street speed without
# lengthening the stride would produce as many as eight steps a second.
RUN = {
    "pace": (2.48, 0.562, 0.50, 6.0),
    "veer": (2.57, 0.544, 0.58, 8.0),
    "drive": (2.89, 0.506, 0.82, -3.0),
    "hurry": (3.09, 0.478, 1.00, -5.0),
}


def loop(t, keys, values):
    """Smooth periodic curve with a continuous velocity across touchdown."""
    return CubicSpline(keys, [*values, values[0]], bc_type="periodic")(t)


def sprint(name, shift, turns):
    stride, period, drive, lean = RUN[name]
    frames = len(shift)
    # Align the recorded forward reaches, including unequal left/right steps.
    # The hip, shoulders and hands keep their original timing relative to
    # the legs. A full cycle passes through 1/4 and 3/4 at foot contact.
    def leading(side):
        def down(bone):
            i = list(JOINTS).index(side + bone)
            return -Rotation.from_quat(turns[:, i]).as_matrix()[:, 2, 1]

        z = 0.44 * down("UpLeg") + 0.43 * down("Leg")
        return np.argmax(z) / frames

    a, b = leading("Left"), leading("Right")
    assert 0.32 < b - a < 0.68, name
    beat = np.arange(32) / 32
    sample = beat + loop(beat, [0, 0.15, 0.65, 1], [
        (a + b - 0.8) / 2, a - 0.15, b - 0.65
    ])
    pos = (sample % 1) * frames
    i = np.floor(pos).astype(int)
    j = (i + 1) % frames
    mix = (pos - i)[:, None]
    shift = shift[i] + mix * (shift[j] - shift[i])
    first, second = turns[i], turns[j]
    second *= np.sign((first * second).sum(axis=2, keepdims=True))
    timed = first + mix[:, None] * (second - first)
    pose = {k: Rotation.from_quat(timed[:, i]).as_matrix() for i, k in enumerate(JOINTS)}
    # Short contact, long flight. Away from the ground follow the actual
    # recovery leg, extending the heel fold and bringing the next knee up.
    contact = 0.82 / stride
    shift[:, 2] *= 0.55
    air = np.clip(((beat - 0.25) % 0.5 - contact) / (0.50 - contact), 0, 1)
    supports = []
    for joint, part in (("Spine", 0.52), ("Spine1", 0.8), ("Spine2", 1.0), ("Neck", 0.52)):
        pose[joint] = Rotation.from_euler("x", lean * part, degrees=True).as_matrix() @ pose[joint]

    for side, sign in [("Left", 1), ("Right", -1)]:
        t = (beat - (0.25 if sign == 1 else 0.75)) % 1
        thigh, shin, foot = [side + k for k in ("UpLeg", "Leg", "Foot")]
        # Set ankle pitch first. At toe-off the toe, not the ankle, is
        # stationary on the pavement. Preserve foot yaw and outside roll.
        sole = np.array([0.0, -0.097, 0.1915])
        tip = pose[foot] @ sole
        roll = np.arctan2(-tip[:, 1], tip[:, 2]) - np.arctan2(0.097, 0.1915)
        bend = loop(t, [0, 0.085, 0.17, 0.29, 0.46, 0.62, 0.77, 0.87, 1],
                    [0.0, 0.0, 0.095, 0.78, 1.25, 0.86, 0.14, -0.115])
        tilt = Rotation.from_euler("x", (bend - roll) * 0.84).as_matrix()
        for joint in [foot, side + "ToeBase"]:
            pose[joint] = tilt @ pose[joint]
        tip = pose[foot] @ sole
        upper, lower = -pose[thigh][:, :, 1], -pose[shin][:, :, 1]
        ankle = 0.44 * upper + 0.43 * lower
        swing = [0, 0.12, 0.27, 0.36, 0.5, 0.63, 0.74, 0.88, 1]
        forward = loop(t, swing, [0.25, -0.075, -0.43, -0.55, -0.415, -0.16, 0.145, 0.39])
        drop = loop(t, swing, [0.79, 0.745, 0.70, 0.54, 0.255, 0.36, 0.55, 0.73])
        strength = 0.54 + 0.32 * drive
        forward = ankle[:, 2] + (forward - ankle[:, 2]) * strength
        drop = -ankle[:, 1] + (drop + ankle[:, 1]) * strength
        # Lock the supporting toe in world space throughout the loaded
        # portion of the stride. Blend back to capture before heel recovery.
        distance = (t + 0.32) % 1 - 0.32
        weight = np.clip(1 + np.minimum(distance, contact - distance) / 0.115, 0, 1)
        weight = weight**2 * (3 - 2 * weight)
        hip = pose["Hips"] @ np.array([0.092 * sign, 0, 0])
        pressure = np.sin(np.pi * np.clip(distance / contact, 0, 1))
        locked = 0.448 - stride * distance - tip[:, 2] - shift[:, 2] - hip[:, 2]
        load = 0.886 - 0.056 * pressure + hip[:, 1] - np.maximum(0.097, -tip[:, 1])
        forward += weight * (locked - forward)
        drop += weight * (load - drop)
        reach = np.hypot(forward, drop)
        angle = np.arctan2(forward, drop)
        flex = np.arccos(np.minimum(0.989, reach / 0.86958))
        for key, vector, direction in [(thigh, upper, angle + flex), (shin, lower, angle - flex)]:
            turn = np.arctan2(vector[:, 2], -vector[:, 1]) - direction
            pose[key] = Rotation.from_euler("x", turn).as_matrix() @ pose[key]

        # Project both shoe soles back into the capture's bind space.
        heel = hip[:, 1] - 0.44 * pose[thigh][:, 1, 1] - 0.43 * pose[shin][:, 1, 1]
        supports.append(heel + np.minimum(tip[:, 1], -0.097))

        # Pump against the opposite leg. Keep the asymmetry and lateral
        # deflection of the crowd-avoidance take, including its open hand.
        arm, elbow = side + "Arm", side + "ForeArm"
        link = sign * pose[arm][:, :, 0]
        pump = -0.16 - 1.02 * blur(angle + flex, 1.45, mode="wrap")
        captured = np.arctan2(link[:, 2], -link[:, 1])
        amount = {"pace": 0.61, "veer": 0.58, "drive": 0.46, "hurry": 0.30}[name]
        sweep = captured + amount * (pump - captured)
        stroke = 0.5 + 0.5 * np.cos(2 * np.pi * (t - 0.34))
        sweep += (0.18 + 0.27 * drive) * stroke - 0.035
        bend = sweep + 1.56 + 0.41 * stroke
        # Let the hand cross in front of the chest, but clear the coat on
        # its way back past the hips. The narrowest shoulders are only
        # 28 cm across; a tucked elbow used to bury the fist in the side.
        tuck = np.clip((0.11 - sweep) / 0.57, 0, 1)
        clearance = tuck**2 * (3 - 2 * tuck)
        for joint, arc in [(arm, sweep), (elbow, bend)]:
            link = sign * pose[joint][:, :, 0]
            out = link[:, 0] * sign * 0.76 + (0.066 if joint == arm else -0.039)
            limit = 0.26 if joint == arm else 0.012
            x = sign * (out + clearance * np.maximum(0, limit - out))
            length = np.sqrt(1 - x * x)
            target = np.column_stack((x, -np.cos(arc) * length, np.sin(arc) * length))
            direct(pose, joint, link, target)

    # When neither foot bears weight, don't let a tucked heel pull the
    # hips down. Keep a short ballistic arc above the two fitted soles.
    lift = 0.886 + (0.051 + 0.034 * drive) * air * (1 - air)
    space = np.maximum(0, lift + np.minimum(*supports))
    shift[:, 1] = np.where((air > 0) & (air < 1), space, 0)
    quats = np.stack([Rotation.from_matrix(pose[k]).as_quat() for k in JOINTS], axis=1)
    return stride, period, shift, quats


def packed(values):
    assert np.isfinite(values).all()
    return ", ".join(f"{x:.5f}".rstrip("0").rstrip(".") for x in values.flatten())


def bake(root):
    look = look_back(root)
    for name, (style, start, end) in CUTS.items():
        metres, period, shift, turns = sprint(name, *extract(root, style, start, end))
        rows = [
            '[gd_resource type="Resource" load_steps=2 format=3]',
            "",
            '[ext_resource type="Script" path="res://scripts/campaign/retreat_take.gd" id="1"]',
            "",
            "[resource]",
            'script = ExtResource("1")',
            'resource_name = "100STYLE / ' + style + ' / Ian Mason"',
            f"metres = {metres:.5f}",
            f"period = {period:.6f}",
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
        print(f"{name}: {len(shift)} poses, {metres:.2f} m, {metres / period:.2f} m/s")


if __name__ == "__main__":
    bake(Path(sys.argv[1]))

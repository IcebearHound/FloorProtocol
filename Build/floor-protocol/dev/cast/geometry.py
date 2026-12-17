"""Offline skin construction. Coordinates are fitted standing millimetres, +Z forward."""
from dataclasses import dataclass
import numpy as np


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0., 1.)
    return t * t * (3. - 2. * t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1.e-9)


def normals(p, tri, weld=False):
    a, b, c = p[tri.T]
    per_face = unit(np.cross(b-a, c-a))
    out = np.zeros_like(p)
    ids = np.arange(len(p))
    if weld:
        ids = np.unique(np.round(p, 2), axis=0, return_inverse=True)[1].ravel()
    for corners in tri.T:
        np.add.at(out, ids[corners], per_face)
    return unit(out[ids])


def quads(rows, cols, wrap=False):
    ids = np.arange(rows*cols).reshape(rows, cols)
    if wrap:
        ids = np.column_stack((ids, ids[:, 0]))
    a, b = ids[:-1, :-1], ids[:-1, 1:]
    c, d = ids[1:, :-1], ids[1:, 1:]
    return np.stack((a, b, c, b, d, c), axis=-1).reshape(-1, 3)


@dataclass
class Surface:
    p: np.ndarray
    tri: np.ndarray
    weights: np.ndarray
    uv: np.ndarray
    uv2: np.ndarray
    color: np.ndarray
    motion: np.ndarray = None
    normal: np.ndarray = None

    def write(self, stream):
        # CW winding and up to eight original Skin binds per vertex in Godot.
        count = len(self.p)
        np.array([count, self.tri.size, self.motion is not None], '<i4').tofile(stream)
        order = np.argsort(-self.weights, axis=1, kind='stable')[:, :8]
        w = np.take_along_axis(self.weights, order, axis=1)
        assert w.sum(1).min() > .99
        w /= w.sum(axis=1, keepdims=True)
        n = normals(self.p, self.tri) if self.normal is None else self.normal
        for values, width in [(self.p, 3), (n, 3), (self.uv, 2), (self.uv2, 2), (self.color, 4), (w, 8)]:
            assert values.shape == (count, width) and np.isfinite(values).all()
            values.astype('<f4').tofile(stream)
        order.astype('<i4').tofile(stream)
        self.tri[:, ::-1].astype('<i4').tofile(stream)
        if self.motion is not None:
            assert self.motion.shape == (count, 4)
            self.motion.astype('<f4').tofile(stream)


class Fit:
    def __init__(self, key, params, joints):
        self.key = key
        self.female = "Female" in key
        self.params = params
        self.slot = params["tailor"]
        self.cut = params['cut']
        self.joints = joints
        self.head, self.neck, self.chest = (max(i for i, j in enumerate(joints) if j[0] == name)
                                           for name in ("head", "neck", "chest"))
        self.scale_x, self.scale_y, self.jaw, self.cheeks, self.bridge, self.lids, self.radius, self.eye = params["shape"]
        self.head_z = joints[self.head][2] + 8.
        self.neck_z = joints[self.neck][2] + 13.
        self.depth = .945 if self.female else .976

    def rigid(self, count, bone=None):
        w = np.zeros((count, len(self.joints)))
        w[:, self.head if bone is None else bone] = 1.
        return w

    def socket(self, angle):
        # The shirt edge slopes down from the nape to the clavicles.
        c = np.cos(angle)
        # Sharpen the blue scrub neckline without extending below the chest.
        dip = 22.*np.maximum(0.,1.-np.sqrt(2.*(1.-c)+.002)/.71)**1.42 if self.slot==1 else 0.
        return self.eye - 149. - 30.*c - dip

    def aperture(self, angle):
        return self.radius + 8. + 9.*np.sin(angle)**2

    def position(self, p):
        return p + [0, self.eye, self.head_z]

    def transform(self, scan):
        x, y, z = scan.T
        a = np.abs(x)
        front = ease(75, 120, z)
        cheek = np.exp(-((y+32)/30)**2) * ease(13, 45, a) * front
        jaw = np.exp(-((y+77)/30)**2) * ease(7, 50, a) * ease(27, 94, z)
        nose = np.exp(-(x/16)**2 - ((y+24)/23)**2) * front
        eye = np.exp(-((a-33.)/21.)**4 - (y/12.)**4) * front
        # Small profile differences avoid scaling every feature with the skull.
        xx = x*self.scale_x + np.sign(x)*(self.cheeks*cheek + self.jaw*jaw)
        yy = y*self.scale_y + eye*(1.-self.lids)*(-y-1.)
        zz = (z-45.)*self.depth + nose*self.bridge + cheek*self.cheeks
        zz += 1.7*front*np.exp(-((a-33.)/20.)**2-(y/18.)**2)
        # Define an individual ear angle, nose width, chin and mouth on the
        # common sculpt, without moving the actual ocular centres.
        ear = ease(69.,81.,a) * ease(59.,26.,np.abs(z-44.)) * ease(54.,32.,abs(y+22.))
        xx -= np.sign(x) * ear * (3.7 - self.jaw * .45)
        yy += (y+20.) * ear * (.98 - self.lids) * .5
        zz -= ear * (3.1 + self.bridge * .42)
        xx += (.32*self.cheeks - .21*self.bridge) * (x/9.) * nose
        xx += .052*self.jaw*x*np.exp(-((y+68.)/19.)**2-(x/26.)**2)*front
        zz += (.56*self.jaw - .4*self.cheeks)*np.exp(-((y+92.)/14.)**2-(x/24.)**2)*front
        return np.column_stack((xx, yy, zz))

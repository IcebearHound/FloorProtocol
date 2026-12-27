"""Offline fittings for the two rain apparitions. No images are rasterized here."""
import json
from pathlib import Path
import sys

import numpy as np

from geometry import Surface, ease, normals, quads
from portrait import eyes
from rain_bindings import TAU, bindings, combine, refine


def fixed(n, part=0):
    w = np.zeros((n, 8))
    w[:, part] = 1.
    return w


def torso(model):
    """Bind Monster 03's ribs and arms. Graft at the wrist and lower neck."""
    points = np.asarray(model["p"])
    tri = np.asarray(model["tri"]).reshape(-1, 3)[:, ::-1]
    # The original hair cards and fingers must not project through the fit.
    cut = (points[:, 1] > 1629.) | ((abs(points[:, 0]) > 450.) & (points[:, 1] < 974.))
    tri = tri[~cut[tri].any(axis=1)]
    ids, remap = np.unique(tri, return_inverse=True)
    p, tri, uv = refine(points[ids], remap.reshape(tri.shape),
                        np.asarray(model["uv"])[ids], 2)
    x, y, z = p.T
    arm = ease(120., 214., abs(x))*ease(721., 956., y)
    lower = ease(1338., 1221., y)
    weights = fixed(len(p))
    weights[:, 0] = 1.-arm
    for i in range(2):
        side = arm*((x >= 0.) == bool(i))
        weights[:, 2+i*2] = side*(1.-lower)
        weights[:, 3+i*2] = side*lower
    shade = (.66+.32*ease(1090., 1490., y))*(1.-.31*ease(1534., 1607., y))
    core = Surface(p, tri, weights, uv, np.column_stack((x, y)),
                   np.column_stack((shade, shade, shade, np.ones(len(x)))),
                   normal=normals(p, tri, weld=True))
    return combine([core, cuff(-1), cuff(1)])


def cuff(side):
    # Cover the cut on the forearm. The last four rows follow the palm
    # instead of stretching a fixed cylinder through a turning wrist.
    a, t = np.meshgrid(np.linspace(-np.pi,np.pi,31), np.linspace(0.,1.,19))
    a, t = a.ravel(), t.ravel()
    base = np.array([540.*side,998.,26.])
    radius = 34.-4.*np.cos(t*6.)+1.5*np.sin(3.*a+11.*t)+2.*np.cos(t*42.+a)
    delta = np.column_stack((radius*np.sin(a),83.-116.*t+6.*np.cos(a*3.+t),radius*.85*np.cos(a)))
    p = base+delta
    p[:,0] -= side*delta[:,1]*.58
    p[:,2] -= .29*delta[:,1]
    w = fixed(len(p), 5 if side>0 else 3)
    fuse = ease(.51,.92,t)
    w *= 1.-fuse[:,None]
    w[:,7 if side>0 else 6] = fuse
    uv = np.column_stack((.41+.038*np.cos(a),.5+.09*t))
    shade = .32+.29*(.5+.5*np.sin(a*3.+t*59.))
    return Surface(p, quads(19,31)[:,::-1], w, uv, uv,
                   np.column_stack((shade,shade,shade,np.ones(len(p)))))


def wax(sculpt):
    """Register the two lid seams and lip edge to the drowned wax plate."""
    raw, faces = sculpt["F"].astype(float), sculpt["F_tri"].astype(int)
    globe, eye_faces = eyes()
    n = len(raw)
    scan = np.vstack((raw, globe))
    tri = np.vstack((faces, n+eye_faces))
    x, y, z = scan.T
    a = abs(x)
    # The upper bust narrows into the existing PSX neck. Sink the orbits,
    # stretch the jaw and hollow the flesh underneath the zygomatic arch.
    rim = ease(102., 126., z)
    orbit = np.exp(-((a-33.)/21.)**2-(y/17.)**2)
    cheek = np.exp(-((a-51.)/23.)**2-((y+52.)/28.)**2)
    depth = z-7.*cheek*rim-4.2*orbit*ease(84., 117., z)
    px = x*(1.033-.088*cheek)
    py = 1817.+y*(1.055+.058*ease(-13., -106., y))
    pz = 9.+depth*.992
    # Keep the jaw independent of the collar. Use the back of the scan to
    # continue the narrow throat into the ribcage, not over the shoulders.
    narrow = ease(-83., -156., y)*ease(120., 77., z)
    angle = np.arctan2(x, z-25.)
    px += narrow*(47.*np.sin(angle)-px)
    pz += narrow*(-4.+53.*np.cos(angle)-pz)
    p = np.column_stack((px, py, pz))
    wt = fixed(len(p))
    wt[:, 1] = np.maximum(ease(1603., 1717., py), rim)
    wt[:, 0] = 1.-wt[:, 1]
    # Leave the edge of the diffuse mask before the ears and the throat.
    u = 386.+np.sign(x)*np.interp(a,[0.,15.,33.,48.,61.,76.],[0.,77.,157.,230.,274.,323.])
    v = np.interp(y,[-110., -68., -40., -1., 45., 105.],[1003.,801.,658.,444.,239.,14.])
    uv = np.column_stack((u/1536., v/1024.))
    mask = ease(41., 103., z)*ease(76., 59., a)*ease(-112., -96., y)*ease(96., 67., y)
    ao = .05+.95*np.r_[sculpt["F_cavity"]/255., np.ones(len(globe))]
    ao *= 1.-.56*ease(-47., -103., y)*ease(128., 67., z)
    ao *= 1.-.4*cheek
    shade = np.column_stack((mask, ao, np.zeros(len(p)), np.ones(len(p))))
    shade[n:, :3] = [0., .91, 1.]
    return Surface(p, tri, wt, uv, np.column_stack((x, y)), shade)


def palm(sculpt):
    src = sculpt["F_palm"].astype(float)
    faces = sculpt["F_fingers"].astype(int)[:, ::-1]
    data = np.column_stack((sculpt["F_shade"]/255., np.zeros(len(src))))
    raw, tri, aux = refine(src, faces, data, 2)
    u, v, s = raw.T
    # Retain the thumb web and a little negative space between every pair.
    long = ease(75., 204., v)
    far = np.where(s > 75., 1., 0.)
    x = 4.-s*(.968+.199*long)+7.*ease(24., 107., v)
    y = 131.-v*(.97+.327*long)-13.*far*ease(85., 132., v)
    z = (u+9.+long*8.)*.83-4.
    p = np.column_stack((x,y,z))
    finger = np.digitize(s, [-24., 5., 34.])
    tips = np.where(far>.5, 134., np.array([179.,205.,215.,198.])[finger])
    shade = np.column_stack((aux[:, 0], ease(39., 2., tips-v), (finger+1.)/5., np.ones(len(p))))
    # Marbling comes from the hairless temple area of the same plate.
    uv = np.column_stack(((298.+1.57*x)/1536., (143.+.66*y)/1024.))
    return Surface(p, tri, fixed(len(p)), uv, np.column_stack((x, y)), shade)


def locks():
    """Solid scalp, then ribbon clumps, loose hairs and rain-soaked fringe."""
    rng = np.random.default_rng(17041)
    pieces = []

    def lock(xyz, t, u, lighter=.0):
        p = np.stack(xyz, axis=2).reshape(-1, 3)
        tri = quads(*u.shape)
        uv = np.column_stack((u.ravel(), t.ravel()))
        color = np.ones((len(p), 4))
        color[:, 0] = .41+lighter
        color[:, 1] = rng.uniform(.0, 1.)
        color[:, 2] = .87*t.ravel()
        pieces.append(Surface(p, tri, fixed(len(p)), uv, uv, color))

    a, v = np.meshgrid(np.linspace(-np.pi, np.pi, 101), np.linspace(.002, 1., 23))
    t = v*(1.187+1.23*ease(.21,1.68,abs(a))+.038*np.sin(a*11.))
    r = np.sin(t)*(1.+.014*np.sin(48.*a+t*3.))
    lock([94.*np.sin(a)*r, 1819.+122.*np.cos(t), 39.+135.*np.cos(a)*r], v, a/TAU)
    for j in range(152):
        thick = j < 51
        width = rng.uniform(8.,26.) if thick else rng.uniform(.69,4.7)
        side = 1. if j % 2 else -1.
        start = side*rng.uniform(.517, np.pi)
        fringe = j > 125
        if fringe:
            start = side*rng.uniform(.12,.67)-.18
            width *= .56
        length = rng.uniform(348., 593.) if not fringe else rng.uniform(185., 374.)
        phase = rng.uniform(0., TAU)
        u, v = np.meshgrid(np.linspace(-.5,.5,5 if thick else 3), np.linspace(0., 1., 26))
        a = start+.062*np.sin(v*6.+phase)+.149*side*ease(.0,.36,v)
        if fringe: a += side*.26*ease(.18,.54,v)
        a += u*width/96.*(1.-.997*v**1.65)
        radius = .464+.59*ease(.0,.168,v)+.034*np.sin(7.*v+phase)
        radius += .02*np.sin(17.*v+phase)+.04*np.cos(5.*u+v*6.)
        x = radius*94.*np.sin(a)+side*(13.+9.*np.cos(14.*v+phase))*v*v
        y = 1922.-length*v-6.*np.cos(a*4.)+u*2.
        z = 42.+radius*129.*np.cos(a)+23.*v
        z += 10.*np.sin(v*5.+phase)+8.*v*np.sin(14.*v+phase)
        if fringe: z += 17.*ease(.0,.23,v)
        lock([x,y,z],v,u,rng.uniform(-.18,.37))
    return combine(pieces)


def main(folder):
    climber, wrapped = json.loads((folder/'rest.json').read_text(encoding="utf-8"))
    with np.load(Path(__file__).with_name("anatomy.npz")) as sculpt, (folder/'fitted.bin').open('wb') as f:
        for layer in (torso(climber), wax(sculpt), locks(), palm(sculpt), bindings(wrapped)):
            layer.write(f)


if __name__=="__main__":
    main(Path(sys.argv[1]))

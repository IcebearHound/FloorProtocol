"""Rebuild the wet linen in the native bind pose, in standing millimetres."""
import numpy as np
from geometry import Surface, ease, normals, quads, unit

TAU = 2.*np.pi


def refine(p, tri, channels, steps):
    """Round the small facets, keeping duplicate texture seams watertight."""
    _, ids, remap = np.unique(np.column_stack((p, channels)).round(5), axis=0,
                              return_index=True, return_inverse=True)
    p, channels, tri = p[ids], channels[ids], remap.ravel()[tri]
    for _ in range(steps):
        edges = np.stack((tri, np.roll(tri, -1, axis=1)), axis=-1)
        pair, indices = np.unique(np.sort(edges.reshape(-1, 2), axis=1),
                                  axis=0, return_inverse=True)
        mid = len(p)+indices.reshape(tri.shape)
        a, b, c = tri.T
        u, v, w = mid.T
        tri = np.column_stack((a,u,w, u,b,v, w,v,c, u,v,w)).reshape(-1, 3)
        channels = np.vstack((channels, channels[pair].mean(axis=1)))
        p = np.vstack((p, p[pair].mean(axis=1)))
        # Only spatial positions are shared at the garment seams.
        _, unique, weld = np.unique(p.round(3), axis=0, return_index=True, return_inverse=True)
        weld = weld.ravel()
        shape = p[unique]
        ring = weld[tri]
        src = ring.ravel()
        dest = np.roll(ring, 1, axis=1).ravel()
        mean = np.zeros_like(shape)
        np.add.at(mean, src, shape[dest])
        degree = np.bincount(src, minlength=len(shape))
        offset = mean/np.maximum(degree, 1)[:, None]-shape
        shift = .41*np.minimum(1., 18./np.maximum(1., np.linalg.norm(offset, axis=1)))
        p = (shape + (shift*(degree > 2))[:, None]*offset)[weld]
    return p, tri, channels


def combine(pieces):
    offset = np.cumsum([0]+[len(s.p) for s in pieces])
    result = Surface(np.vstack([s.p for s in pieces]),
                     np.vstack([s.tri+i for s, i in zip(pieces, offset)]),
                     *[np.vstack([getattr(s, field) for s in pieces])
                       for field in ("weights", "uv", "uv2", "color")])
    result.normal = np.vstack([s.normal if s.normal is not None else normals(s.p, s.tri)
                               for s in pieces])
    return result


def transfer(points, body):
    # Four nearby bind samples keep a strip seated over multiple moving
    # bones. Work in small batches, not a full garment by body matrix.
    out = []
    for batch in np.array_split(points, max(1, len(points)//64)):
        low, high = batch[:, 1].min()-52., batch[:, 1].max()+52.
        keep = (body.p[:, 1] >= low) & (body.p[:, 1] <= high)
        source = body.p[keep]
        delta = source[None]-batch[:, None]
        distance = np.einsum("ijk,ijk->ij", delta, delta)
        ids = np.argpartition(distance, 4, axis=1)[:, :4]
        scale = 1./(63.+np.take_along_axis(distance, ids, axis=1))
        out.append(np.einsum('ij,ijk->ik', scale/scale.sum(axis=1, keepdims=True),
                             body.weights[keep][ids]))
    return np.vstack(out)


class Roll:
    """Measure horizontal sections, spanning gaps between the folded arms."""

    def __init__(self, body, bottom, top, centre):
        self.body = body
        self.origin = np.array(centre)
        self.heights = np.arange(bottom, top+10., 10.)
        angle = np.arange(96)*TAU/96
        self.directions = np.column_stack((np.sin(angle), np.cos(angle)))
        projection = (body.p[:, [0, 2]]-self.origin) @ self.directions.T
        self.support = np.array([projection[abs(body.p[:, 1]-h)<18.].max(axis=0)
                                 for h in self.heights])
        self.support[1:-1] = (.27*self.support[:-2]+.46*self.support[1:-1]+.27*self.support[2:])

    def outer(self, a, y, margin):
        # Radius of the convex cross-section along the ray at 'a'.
        v = np.column_stack((np.sin(a), np.cos(a)))
        q = np.clip((y-self.heights[0])*.1, 0., len(self.heights)-1.0001)
        i = q.astype(int)
        span = self.support[i]+(q-i)[:, None]*(self.support[i+1]-self.support[i])
        r = np.min(span/np.maximum(.01, v@self.directions.T), axis=1)
        x, z = (self.origin + v*(r+margin)[:, None]).T
        return np.column_stack((x, y, z))

    def wind(self, height, width, slope, row, cord=False, phase=0.):
        # The folded selvage catches a sliver of light. The rest is
        # translucent-looking old gauze, without per-pixel alpha sorting.
        rows, cols = (6, 81) if cord else (8, 81)
        a, v = np.meshgrid(np.linspace(-np.pi, np.pi, cols), np.linspace(0., 1., rows))
        a, v = a.ravel(), v.ravel()
        twist = np.sin(a*5.+phase)*1.6 + np.cos(a*19.+phase)*.8
        middle = height+slope*np.sin(a+.26*phase)+4.*np.cos(2.*a+phase)+twist
        if cord:
            y = middle+3.7*np.sin(TAU*v)
            bias = 16.+3.7*np.cos(TAU*v)
        else:
            y = middle+(v-.5)*(width+2.*twist)
            bias = 6.+3.9*np.cos(TAU*v)+1.4*np.sin(a*27.+v*5.+phase)
        p = self.outer(a, y, bias)
        tri = quads(rows, cols)
        uv = np.column_stack((.512+.47*(a/TAU+.5), .036+(row+v*.72)*.061))
        tint = np.array([.51, .135, .083]) if cord else np.array([.92, .83, .72])
        color = np.column_stack((tint*(.76+.19*np.cos(v*TAU-1.)+.05*np.sin(a*23.))[:, None],
                                 np.ones(len(p))))
        return Surface(p, tri, transfer(p, self.body), uv, uv, color)


def masked_head(model):
    """Stretched linen over a gaunt profile, separate folds and tying thread."""
    joint = model["names"].index("head")
    neck = model["names"].index("neck")
    levels = [1716,1785,1821,1837,1854,1877,1906,1944,1968,2008,2035,2054,2063,2067]

    def wrap(a, y, lift=0.):
        centre = -109.+29.*ease(1801.,1892.,y)
        width = np.interp(y, levels, [47,59,65,64,63,75,84,93,95,90,76,51,26,1])
        front = np.interp(y, levels, [68,63,94,124,136,129,125,117,124,112,89,57,28,1])
        back = np.interp(y, levels, [56,66,71,76,85,106,119,124,126,111,87,64,33,1])
        x = width*np.sin(a)
        g = abs(x)
        def ridge(q): return np.exp(-q*q)
        # Paired hollows below the brow; pull the cloth tight across the
        # bridge, philtrum and lips. No flat eye decal or light source.
        face = 10.*ridge((g-38.)/30.)*ridge((y-1963.-.13*g)/12.)
        face -= 17.*ridge((g-37.)/24.)*ridge((y-1942.)/13.)
        face += 10.*ridge((g-54.)/25.)*ridge((y-1918.)/15.)
        face -= 11.*ridge((g-41.)/14.)*ridge((y-1895.)/23.)
        face += 21.*ridge(g/13.)*ridge((y-1931.)/38.)+25.*ridge(g/15.)*ridge((y-1908.)/11.)
        face += 13.*ridge((g-14.)/8.)*ridge((y-1904.)/6.)
        face -= 6.*ridge((g-10.)/5.)*ridge((y-1900.)/3.)
        lip = y-1878.+.22*g
        face += ridge(g/27.)*(9.*ridge((lip-4.)/4.4)+9.*ridge((lip+6.)/5.3)-4.*ridge(lip/2.))
        face *= ease(.3,.84,np.cos(a))
        fold = np.sin(4.1*a+.151*y)+.65*np.sin(12.*a+y*.29)
        r = (lift+fold)*ease(2067.,2053.,y)
        z = centre+(np.where(np.cos(a)>0.,front,back)+r)*np.cos(a)+face
        x += -35.+.068*(y-1934.)+r*np.sin(a)
        return np.column_stack((x,y,z))

    def section(a, y, u, tone, roll, height):
        p = wrap(a, y, height)
        w = np.zeros((len(p), len(model["names"])))
        w[:,joint] = ease(1760.,1836.,y)
        w[:,neck] = 1.-w[:,joint]
        uv = np.column_stack((.516+.47*(a/TAU+.5), u))
        color = np.column_stack((tone, np.ones(len(a))))
        return Surface(p, quads(roll, len(a)//roll), w, uv, uv, color)

    a, y = np.meshgrid(np.linspace(-np.pi,np.pi,99), np.linspace(1716.,2067.,112))
    a, y = a.ravel(), y.ravel()
    valley = np.exp(-((abs(a)-.38)/.265)**2-((y-1942.)/15.)**2)
    jaw = np.exp(-(a/.39)**2-((y-1875.)/6.)**2)
    shade = (.72+.24*ease(1833.,1933.,y))*(1.-.82*valley-.59*jaw)
    tone = np.array([1.,.96,.89])*shade[:,None]
    parts = [section(a,y,.18+(2067.-y)*.00093+.012*np.sin(2.*a),tone,112,0.)]
    for i,(h,width,slope) in enumerate([(1805.,37.,7.),(1843.,39.,-21.),(1987.,42.,19.),(2021.,31.,-16.)]):
        a,v=np.meshgrid(np.linspace(-np.pi,np.pi,86),np.linspace(0.,1.,8))
        a,v=a.ravel(),v.ravel()
        y=h+slope*np.sin(a)+width*(v-.5)+3.*np.sin(5.*a-i)
        tone=np.array([.81,.73,.64])*(.84+.13*np.cos(v*TAU))[:,None]
        parts.append(section(a,y,.061+i*.141+.049*v,tone,8,3.+2.7*np.cos(v*TAU)))
    for i in range(3):
        a,v=np.meshgrid(np.linspace(-np.pi,np.pi,121),np.linspace(0.,TAU,7))
        a,v=a.ravel(),v.ravel()
        y=1930.+i*6.+(19.+6.*i)*np.sin(a)+2.8*np.sin(v)+2.*np.sin(5.*a)+np.cos(a*51.)
        tone=np.array([.485,.143,.087])*(.88+.09*np.cos(v+a*33.))[:,None]
        parts.append(section(a,y,.091+.006*np.cos(v),tone,7,5.+2.8*np.cos(v)))
    return combine(parts)


def streamer(anchor, weights, length, width, side, phase, red):
    """Torn lengths of loose binding with a fixed root and a mobile end."""
    u, t = np.meshgrid(np.linspace(-.5,.5,9), np.linspace(0.,1.,27))
    u,t = u.ravel(),t.ravel()
    end = 1.-.24*ease(.89,1.,t)
    x = anchor[0]+side*(31.*np.sin(t*2.8)+15.*t)+np.cos(phase+t*7.)*12.*t
    x += u*width*np.cos(phase+t*5.)*end
    y = anchor[1]-t*length+3.*np.sin(phase+u*8.)+width*.49*np.cos(29.*u+phase)*ease(.86,1.,t)
    z = anchor[2]+t*43.+13.*np.sin(phase+t*11.)*ease(.0,.23,t)+u*width*np.sin(phase+t*5.)*end
    uv = np.column_stack((u, t))
    linen = np.column_stack((.724+.28*t,.071+.051*(u+.5)))
    hue = [.59,.168,.099] if red else [.91,.84,.7]
    tone = np.array(hue)*(.89+.07*np.sin(22.*u-12.*t)-.25*t)[:,None]
    color = np.column_stack((tone, np.full(len(x), .659 if anchor[1]>1760. else .59)))
    return Surface(np.column_stack((x,y,z)), quads(27,9),
                   np.tile(weights,(len(x),1)), uv, linen, color)


def bindings(model):
    points = np.asarray(model["p"])
    bones = np.asarray(model["binds"]).reshape(len(points), -1)
    weights = np.zeros((len(points), len(model["names"])))
    np.add.at(weights, (np.arange(len(points))[:, None], bones),
              np.asarray(model["w"]).reshape(bones.shape))
    tri = np.asarray(model["tri"]).reshape(-1, 3)[:, ::-1]
    p, tri, data = refine(points, tri, np.column_stack((model["uv"], weights)), 2)
    x, y, z = p.T
    # Use a second, stable bind-space mapping on top of the original diffuse.
    # Separate the calf from the waist instead of stretching one projection.
    limb = ease(1030., 950., y)
    lateral = np.where(x< -50., -164., 132.)
    theta = np.arctan2(x+32.-limb*(lateral+32.), z+116.)
    across = np.arcsin(np.sin(theta*.96+.19)) / np.pi
    down = np.abs(((y/715.+.023*np.sin(theta*3.4)+.51) % 2.)-1.)
    linen = np.column_stack((.752+.461*across, .029+.941*down))
    n = normals(p, tri, weld=True)
    ridge = 1.5*np.sin(.11*y+.033*x)+1.1*np.cos(.17*y+.053*z)
    p += n*(ridge*ease(76., 132., y))[:, None]
    mud = .32+.65*ease(66., 810., y)
    tone = np.array([.91, .88, .81])*mud[:, None]
    # Replace the featureless solid above the neck of the low-poly model.
    tri = tri[(p[tri,1] < 1813.).all(axis=1)]
    ids, remap = np.unique(tri, return_inverse=True)
    body = Surface(p[ids], remap.reshape(tri.shape), data[ids, 2:], data[ids, :2], linen[ids],
                   np.column_stack((tone[ids], np.zeros(len(ids)))), normal=n[ids])
    chest = Roll(body, 1110., 1690., [-37., -107.])
    pieces = [body, masked_head(model)]
    for j, (h, width, slope) in enumerate([(1198., 55., -32.), (1286., 41., 28.),
                                          (1371., 85., -44.), (1466., 77., 97.),
                                          (1541., 41., 94.)]):
        pieces.append(chest.wind(h, width, slope, 3*j+1, phase=.48*j))
    for j in range(4):
        pieces.append(chest.wind(1345.+9.*j, 0., -51.+j*5., 4, True, .41*j))
    for j, (a, y, length, width) in enumerate([(-1.02,1401.,409.,24.),(-1.06,1392.,303.,11.),
                                             (-1.17,1388.,184.,8.),(1.38,1320.,319.,41.),
                                             (1.39,1319.,493.,14.),(.41,1330.,218.,9.)]):
        anchor = chest.outer(np.array([a]),np.array([y]),13.)
        pieces.append(streamer(anchor[0],transfer(anchor,body)[0], length, width, np.sign(a),
                               .43+1.37*j, j in (1,2,5)))
    band = np.zeros(len(model["names"]))
    band[model["names"].index("head")] = 1.
    for j in range(3):
        pieces.append(streamer([54.,1965.,-55.],band,154.+52.*j,8.-1.8*j,1.,2.23*j,True))
    return combine(pieces)

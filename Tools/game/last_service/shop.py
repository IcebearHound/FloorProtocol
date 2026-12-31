"""Last service · small forming tools for the Y-up, metre-scale travelling sets.

Keep the surface names on the glTF nodes. Godot supplies the same finish to an
object at the station, behind the spectator camera and in the outgoing film.
"""
from contextlib import contextmanager
from functools import lru_cache
from math import atan2, cos, exp, pi, sin, sqrt, tau, ceil
from pathlib import Path
from random import Random

from mathutils import Euler, Matrix, Vector as V
from mathutils.bvhtree import BVHTree
import numpy as np

GAME = Path(__file__).resolve().parents[3] / 'Build/floor-protocol'
FOLDER = GAME / 'assets/last_service'
Q = pi / 2
O = (0, 0, 0)
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
BOTH = (-1, 1)
WHITE, INK, IVORY = 'ffffff', '191a1b', 'ebdec3'
STEEL, BRASS, RED, BLUE = 'bac5c6', 'd8a04e', '9c2014', '55dedb'
BLACK, RUST, RUBY = '0b0b0d', '954b32', 'ff492b'
FULL = (0., 0., 1., 1.)
TL, TR, BL, BR = [(x+.004, y+.004, x+.496, y+.496)
                  for y in (0., .5) for x in (0., .5)]
LEFT, RIGHT = (.004, .004, .496, .996), (.504, .004, .996, .996)
rng = Random(7)
pick, rand = rng.choice, rng.uniform

# Image, roughness, metal, emission, relief (mm), warp family.
# Rainwater, hand oils and oxide live at different physical scales.
FINISH = {
    'Xray': ('carbon', .29, .03, 1.35, .04, 0),
    'Breath': ('carbon', .25, .08, .53, .21, 6),
    'Parcel': ('carbon', .73, .0, .059, .24, 0),
    'Chipped': ('carbon', .413, .38, 0., .72, 0),
    'Grey': ('old_zinc', .53, .16, 0., .52, 0),
    'Linen': ('clinic_linen', .64, .02, 0., .18, 0),
    'Enamel': ('enamel', .45, .22, 0., .33, 0),
    'Steel': ('old_zinc', .28, .64, 0., .23, 0),
    'Rubber': ('', .71, .05, 0., 0., 0),
    'Oil': ('', .21, .4, 0., 0., 0),
    'Brass': ('old_brass', .34, .55, 0., .29, 0),
    'Tiles': ('salt', .33, .12, 0., .77, 0),
    'Plaster': ('salt', .83, .03, 0., 1.15, 0),
    'Scale': ('salt', .38, .5, 0., 1.82, 0),
    'Stone': ('huaiyin_aggregate', .3, .12, 0., .83, 0),
    'Lime': ('rain_limewash', .77, .04, 0., 1.12, 0),
    'Suitcase': ('passage', .47, .09, 0., .92, 0),
    'Shirt': ('passage', .75, .04, 0., .54, 0),
    'Silk': ('passage', .47, .11, 0., .41, 0),
    'Skin': ('rain_limewash', .46, .01, 0., .43, 0),
    'Hair': ('', .34, .13, 0., 0., 1),
    'Stamp': ('silver_halide', .41, .047, .18, .41, 0),
    'Negative': ('silver_halide', .19, .06, .65, .11, 0),
    'Pilot': ('pilot_lamps', .31, .21, 1.31, .14, 0),
    'Pupil': ('daemon_optics', .22, .11, .79, .31, 0),
    'Oracle': ('daemon_optics', .38, .35, .23, .75, 0),
    'Manifest': ('stranded', .33, .09, .97, .096, 0),
    'Shade': ('', 1., 0., .29, 0., 7),
    'Face': ('effigies', .37, .05, .069, .28, 0),
    'Mask': ('rain_veils', .56, .01, .047, .51, 0),
    'Veil': ('rain_brocade', .53, .13, 0., .45, 0),
    'Fin': ('passage', .225, .34, .143, .8, 2),
    'Gill': ('', .21, .06, .037, 0., 2),
    'Pearl': ('', .14, .33, 2.1, 0., 2),
    'Paper': ('', .69, .01, 0., 0., 0),
    'Notice': ('huaiyin_platform', .47, .08, .086, .1, 0),
    'Print': ('huaiyin_dawn', .55, .02, .19, .21, 0),
    'Track': ('opposite_track', .42, .14, .47, .1, 0),
    'AtrBreath': ('carriage_condensation', .19, .19, .04, .26, 0),
    'Glass': ('carriage_condensation', .19, .19, .04, .26, 0),
    'Lamp': ('', .36, .06, 3.2, 0., 0),
    'Dial': ('', .32, .12, .96, 0., 0),
    'Beacon': ('', .26, .15, 1.75, 0., 0),
    'Wick': ('', .45, .06, 1.63, 0., 5),
    'Furnace': ('', .61, .13, 2.8, 0., 3),
    'Dawn': ('rain_limewash', .84, .0, .63, .0, 0),
    'Cotton': ('clinic_linen', .82, .0, 0., .13, 0),
    'Rota': ('check_timecards', .492, .065, .212, .047, 0),
    'Gazette': ('check_personnel', .64, .02, .135, .047, 0),
    'Supper': ('check_supper', .69, .02, .095, .041, 0),
    'Municipal': ('check_municipal', .341, .143, .365, .052, 0),
    'Folio': ('check_folio', .61, .02, .117, .074, 0),
    'Unit': ('check_units', .337, .103, .271, .037, 0),
    'Station': ('check_survey', .36, .123, .305, .061, 0),
    'Storey': ('check_levels', .39, .103, .247, .06, 0),
    'CrateSeal': ('check_pledge', .636, .05, .141, .069, 0),
    'ToolCoat': ('check_lacquer', .389, .285, .038, .146, 0),
    'ToolStrap': ('check_lacquer', .756, .014, .036, .34, 0),
    'CallSlip': ('check_patchlog', .647, .015, .265, .041, 0),
    'SwitchInk': ('check_exchange', .337, .16, .32, .066, 0),
    'BellRules': ('check_ringing', .633, .01, .236, .032, 0),
    'SurveyInk': ('check_asbuilt', .541, .018, .28, 0., 0),
    'Census': ('check_headcount', .34, .127, .35, .043, 0),
    'MeterDrum': ('check_headcount', .478, .056, .235, .14, 0),
    'PinkStub': ('check_carbonstub', .688, .01, .184, .055, 0),
    'ReturnSign': ('check_return_signs', .33, .143, .68, .044, 0),
    'Circular': ('check_notices', .64, .01, .205, .038, 0),
    'Interlock': ('check_interlock', .442, .122, .238, .073, 0),
    'Transom': ('check_transom', .38, .12, .317, .061, 0),
    'Instructions': ('check_instructions', .363, .135, .293, .056, 0),
    'Fascia': ('check_fascia', .35, .18, .36, .056, 0),
    'Registry': ('check_print', .45, .13, .26, .08, 0),
    'Civic': ('check_service', .48, .1, .21, .06, 0),
    'Counterfoil': ('check_carbon', .44, .09, .26, .05, 0),
    # HY-07 · the service building, supplemental survey 03.
    'AtrWay': ('atrium_way03', .26, .09, .68, .02, 0),
    'AtrRoute': ('atrium_route03', .26, .09, .68, .02, 0),
    'AtrLatch': ('atrium_latch03', .39, .14, .31, .035, 0),
    'AtrDatum': ('atrium_datum03', .45, .38, .215, .09, 0),
    'AtrFitting': ('atrium_utility03', 0.4, 0.238, 0, 0.235, 0),
    'AtrGlow': ('atrium_utility03', 0.3, 0.115, 2.14, 0.021, 0),
    'AtrVideo': ('atrium_utility03', 0.32, 0.22, 0.63, 0.012, 0),
    'AtrSeal': ('atrium_seal03', 0.36, 0.36, 0.28, 0.66, 0),
    'AtrOrder': ('atrium_order03', 0.68, 0.03, 0.158, 0.082, 0),
    'AtrPublic': ('atrium_public03', 0.436, 0.172, 0.116, 0.082, 0),
    'AtrCall': ('atrium_public03', 0.305, 0.134, 1.96, 0.016, 0),
    'Powder': ('atrium_powder03', 0.424, 0.19, 0, 0.128, 0),
    'AtrFeed': ('atrium_feeds03', 0.239, 0.135, 1.032, 0.08, 0),
    'AtrPhoto': ('atrium_staffing03', 0.35, 0.02, 0.188, 0.074, 0),
    'AtrChart': ('atrium_roster03', 0.46, 0.158, 0.081, 0.109, 0),
    'AtrPulse': ('atrium_roster03', 0.312, 0.115, 1.393, 0.016, 0),
    'AtrNotice': ('atrium_cautions03', 0.394, 0.23, 0.072, 0.199, 0),
    'AtrSignal': ('atrium_cautions03', 0.27, 0.129, 1.144, 0.021, 0),
    'AtrSerial': ('atrium_serial03', 0.368, 0.221, 0.171, 0.067, 0),
    'AtrExpose': ('atrium_attic03', 0.286, 0.064, 0.212, 0.111, 0),
    'AtrOptics': ('atrium_attic03', 0.312, 0.117, 1.19, 0.181, 0),
    'AtrHistoric': ('atrium_archive03', 0.32, 0.047, 0.192, 0.127, 0),
    'AtrImpeller': ('atrium_impeller03', 0.335, 0.218, 0.124, 0.042, 0),
    'AtrSwitchgear': ('atrium_switchgear03', 0.31, 0.22, 0.112, 0.031, 0),
    'AtrRatings': ('atrium_ratings03', 0.41, 0.382, 0.055, 0.028, 0),
    'AtrCanteen': ('atrium_canteen03', 0.54, 0.064, 0.037, 0.067, 0),
    'AtrBlanket': ('atrium_blanket03', 0.93, 0, 0, 0.248, 0),
    'AtrCheckup': ('atrium_receiving03', .51, .047, .065, .075, 0),
    'AtrInterlock': ('atrium_interlock03', 0.355, 0.165, 0.141, 0.07, 0),
    'AtrIntake': ('atrium_service03', 0.43, 0.17, 0.127, 0.143, 0),
    'AtrMemo': ('atrium_papers03', 0.715, 0.042, 0.219, 0.053, 0),
    'AtrReel': ('atrium_repeat03', 0.32, 0.18, 0.084, 0.15, 0),
    'AtrDatumShift': ('atrium_datumshift03', 0.312, 0.14, 0.063, 0.128, 0),
    'AtrFreight': ('atrium_freight03', 0.472, 0.193, 0.049, 0.142, 0),
    'AtrShipment': ('atrium_freightfolio03', 0.847, 0, 0.035, 0.071, 0),
    'AtrSills': ('atrium_sills03', 0.322, 0.176, 0.042, 0.122, 0),
    'AtrFoyer': ('atrium_foyer03', 0.374, 0.147, 0.31, 0.042, 0),
    'AtrWorksway': ('atrium_worksway03', 0.374, 0.147, 0.31, 0.042, 0),
    'AtrDirectory': ('atrium_folio03', .513, .02, .304, .037, 0),
    'AtrPilot': ('atrium_draft03', 0.406, 0.023, 0.09, 0, 0),
    'AtrExtract': ('atrium_extract03', 0.352, 0.23, 0.124, 0.06, 0),
    'AtrDesk': ('atrium_desk03', .343, .142, .338, .043, 0),
    'AtrStaff': ('atrium_staff03', .343, .142, .338, .043, 0),
    'AtrClinic': ('atrium_clinic03', .343, .142, .338, .043, 0),
    'AtrWard': ('atrium_ward03', .343, .142, .338, .043, 0),
    'AtrWorks': ('atrium_works03', .343, .142, .338, .043, 0),
    'AtrProof': ('atrium_proof03', .343, .142, .338, .043, 0),
    'AtrAnnex': ('atrium_annex03', .343, .142, .338, .043, 0),
    'AtrCores': ('atrium_cores03', .343, .142, .338, .043, 0),
    'AtrPaper': ('atrium_paper03', .72, .028, .124, .047, 0),
    'Terrazzo': ('atrium_stone03', .254, .094, .021, .163, 0),
    'Veneer': ('atrium_oak03', .37, .071, .0, .185, 0),
    'Alloy': ('', .401, .335, .0, .0, 0),
    'Emulsion': ('atrium_walls03', .782, .021, 0., .318, 0),
    'Linoleum': ('atrium_walls03', .361, .037, .016, .081, 0),
    'Shuttered': ('atrium_walls03', .751, .047, 0., .678, 0),
    'Fibre': ('atrium_walls03', .824, .0, 0., .12, 0),
    'Etch': ('atrium_glass03', .439, .01, 0., 0., 0),
}
UVS = {'ToolCoat': (.004,.004,.996,.495), 'ToolStrap': (.004,.504,.996,.995),
       'Xray': TL, 'Breath': TR, 'Parcel': BL, 'Chipped': BR, 'Linen': RIGHT, 'Cotton': LEFT,
       'Tiles': TL, 'Plaster': TR, 'Scale': BL, 'Suitcase': BL, 'Shirt': TR,
       'Silk': TL, 'Fin': BR, 'Face': LEFT, 'Mask': RIGHT, 'Veil': TL}


def section(rect, u0, v0, u1, v1):
    x, y, a, b = rect
    return (x+(a-x)*u0, y+(b-y)*v0, x+(a-x)*u1, y+(b-y)*v1)


def mix(a, b, f):
    return a + (b-a)*f


@lru_cache(maxsize=None)
def dye(code):
    if not isinstance(code, str):
        return code
    return tuple(((v/255+.055)/1.055)**2.4 if v > 10 else v/(255*12.92)
                 for v in bytes.fromhex(code))


def tint(code, scale):
    return tuple(min(1., c*scale) for c in dye(code))


class Surface:
    def __init__(self):
        self.vertices = []
        self.faces = []


class Stock:
    def reset(self, label):
        self.key = label
        self.parts = {}
        self.frame = Matrix.Identity(4)
        rng.seed('HY07/'+label)

    def normals(self):
        for s in self.parts.values():
            data = np.array(s.vertices, dtype=np.float32)
            tri = np.array(s.faces, dtype=np.int32)
            p = data[:, :3]
            a, b, c = (p[tri[:, i]] for i in range(3))
            normals = np.cross(b-a, c-a)
            length = np.linalg.norm(normals, axis=1)
            valid = length > 1e-11
            tri = tri[valid]
            normals = normals[valid]/length[valid, None]
            n = np.zeros_like(p)
            for i in range(3):
                np.add.at(n, tri[:, i], normals)
            for i, j in s.weld:
                n[i] = n[j] = n[i]+n[j]
            used, compressed = np.unique(tri, return_inverse=True)
            s.tri = compressed.reshape((-1, 3)).astype(np.uint32)
            s.p = p[used]
            n = n[used]
            n[np.linalg.norm(n, axis=1)<1e-6] = (0., 1., 0.)
            s.n = n/np.linalg.norm(n, axis=1)[:, None]
            s.uv = data[used, 3:5]
            s.rgb = data[used, 5:8]

    def occlude(self):
        """Bake contact at two scales. No runtime light map or live GI."""
        vs, fs = [], []
        for k, s in self.parts.items():
            if FINISH[k][3] >= .5 or k in ('Glass', 'AtrBreath', 'Steam'):
                continue
            fs.extend((s.tri+len(vs)).tolist())
            vs.extend(s.p.tolist())
        if not fs:
            return
        tree = BVHTree.FromPolygons(vs, fs, all_triangles=True)
        directions = [V((cos(a)*sqrt(1-y*y), y, sin(a)*sqrt(1-y*y)))
                      for a, y in [(j*2.4, j/6.-.917) for j in range(12)]]
        for k, s in self.parts.items():
            if FINISH[k][3] >= .5 or k in ('Glass', 'AtrBreath', 'Steam'):
                continue
            ao = []
            for p, n in zip(s.p.tolist(), s.n.tolist()):
                normal = V(n)
                origin = V(p)+normal*.0018
                total = 0.
                for ray in directions:
                    strength = normal.dot(ray)
                    if strength < .12:
                        continue
                    d = tree.ray_cast(origin, ray, .82)[3]
                    if d is not None:
                        total += strength * (1.-d/.82) / (1.+d*4.)
                ao.append(max(.33, 1.-.264*total))
            s.rgb *= np.array(ao, dtype=np.float32)[:, None]


stock = Stock()


@contextmanager
def at(p=O, rot=O, scale=1.):
    frame = stock.frame
    rot = rot if isinstance(rot, Matrix) else Euler(rot).to_matrix()
    if isinstance(scale, (float, int)):
        scale = (scale,)*3
    stock.frame = frame @ Matrix.Translation(V(p)) @ rot.to_4x4() @ Matrix.Diagonal((*scale, 1))
    try:
        yield
    finally:
        stock.frame = frame


def grid(finish, color, steps, point, uv=None, closed=False, reverse=False):
    """Parametric patch. U right, V down, as on the painted artwork."""
    if finish not in stock.parts:
        surf = stock.parts[finish] = Surface()
        surf.weld = []
    s = stock.parts[finish]
    p = stock.frame
    nu, nv = steps
    a, b, c, d = FULL if callable(uv) else uv or UVS.get(finish, FULL)
    start = len(s.vertices)
    flip = reverse ^ (p.determinant() < 0)
    solid = None if callable(color) else dye(color)
    for j in range(nv+1):
        v = j/nv
        for i in range(nu+1):
            u = i/nu
            pos = p @ V(point(u, v))
            rgb = solid or dye(color(u, v))
            st = uv(u,v) if callable(uv) else (mix(a, c, u), mix(b, d, v))
            s.vertices.append((*pos, *st, *rgb))
        if closed:
            x = start+j*(nu+1)
            s.weld.append((x, x+nu))
    for j in range(nv):
        for i in range(nu):
            x = start+j*(nu+1)+i
            y = x+nu+1
            if flip:
                s.faces.extend(((x, x+1, y), (x+1, y+1, y)))
            else:
                s.faces.extend(((x, y, x+1), (x+1, y, y+1)))


def panel(m, c, p, size, uv=None, steps=(1, 1)):
    x, y, z = p
    w, h = size
    grid(m, c, steps, lambda u, v: (x+(u-.5)*w, y+(.5-v)*h, z), uv)


def paving(m, c, p, size, uv=None, steps=(1, 1)):
    x, y, z = p
    w, h = size
    grid(m, c, steps, lambda u, v: (x+(u-.5)*w, y, z+(v-.5)*h), uv)


def box(m, c, p, size, uv=None):
    x, y, z = p
    w, h, d = size
    for s in BOTH:
        grid(m, c, (1, 1), lambda u, v: (x+s*(u-.5)*w, y+(.5-v)*h, z+s*d*.5), uv)
        grid(m, c, (1, 1), lambda u, v: (x+s*w*.5, y+(.5-v)*h, z-s*(u-.5)*d), uv)
        grid(m, c, (1, 1), lambda u, v: (x+(u-.5)*w, y+s*h*.5, z+s*(v-.5)*d), uv)


def rounded(w, h, r, n):
    r = min(r, w*.4999, h*.4999)
    for j, (sx, sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for i in range(n+1):
            a = Q*(j+i/n)
            yield ((w*.5-r)*sx+cos(a)*r, (h*.5-r)*sy+sin(a)*r)


def press(m, c, p, size, r=.02, edge=.006, n=2, uv=None):
    """Machined enclosure, rounded in XY. UVs follow the broad face."""
    w, h, d = size
    e = min(r*.78, edge, d*.44)
    loops = [list(rounded(w-2*a, h-2*a, r-a, n)) for a in (e, 0)]
    with at(p):
        count = len(loops[0])
        # Clockwise as seen from the back of the die.
        def side(u, v):
            j = round(3*v)
            x, y = loops[0 if j in (0,3) else 1][round(u*count) % count]
            return (x, y, (d*.5, d*.5-e, -d*.5+e, -d*.5)[j])
        grid(m, c, (count, 3), side, uv, True)
        a, b, t, f = uv or UVS.get(m, FULL)
        for s in BOTH:
            surf = stock.parts[m]
            start = len(surf.vertices)
            for x, y in [(0,0), *loops[0]]:
                surf.vertices.append((*(stock.frame @ V((x, y, d*s*.5))),
                                     mix(a, t, .5+x/w), mix(b, f, .5-y/h), *dye(c)))
            for i in range(count):
                tri = (start, start+1+i, start+1+(i+1)%count)
                surf.faces.append(tri if stock.frame.determinant()*s>0 else tri[::-1])


def ball(m, c, p, radii, n=14, rows=9, uv=None, span=(-pi, pi)):
    x, y, z = p
    rx, ry, rz = radii if not isinstance(radii, (float, int)) else (radii,)*3
    def point(u, v):
        a = mix(*span, u)
        b = pi*(v*.998+.001)
        return (x+rx*sin(a)*sin(b), y+ry*cos(b), z+rz*cos(a)*sin(b))
    grid(m, c, (n, rows), point, uv, span==(-pi, pi))


def lathe(m, c, profile, n=24, uv=None, span=(-pi, pi), pleat=None):
    """Top → hem: (height, half width, half depth [, centre X, centre Z])."""
    def point(u, v):
        j = round(v*(len(profile)-1))
        y, w, h, *shift = profile[j]
        x, z = shift if shift else (0., 0.)
        a = mix(*span, u)
        if pleat:
            dw, dy, dz = pleat(a, v)
            w, h, y = w+dw, h+dz, y+dy
        return (x+w*sin(a), y, z+h*cos(a))
    grid(m, c, (n, len(profile)-1), point, uv, span==(-pi, pi))


def cable(m, c, pts, radius, n=8, uv=None, smooth=1, oval=1., caps=False):
    """Parallel transport along a bent tube; taper at any knot."""
    coords = [V(p) for p in pts]
    rs = radius if isinstance(radius, (list, tuple)) else [radius]*len(pts)
    if smooth>1:
        knots, widths = [], []
        for i in range(len(coords)-1):
            a, b, c1, d = coords[max(0,i-1)], coords[i], coords[i+1], coords[min(len(coords)-1,i+2)]
            for j in range(smooth):
                t = j/smooth
                knots.append(b+((c1-a)*t+(a*2-b*5+c1*4-d)*t*t+(b*3-a-c1*3+d)*t*t*t)*.5)
                widths.append(mix(rs[i],rs[i+1],t))
        coords, rs = knots+[coords[-1]], widths+[rs[-1]]
    if caps:
        a, b = (coords[1]-coords[0]).normalized(), (coords[-1]-coords[-2]).normalized()
        coords = [coords[0]-a*.0001]+coords+[coords[-1]+b*.0001]
        rs = [.0001]+list(rs)+[.0001]
    axis = (coords[1]-coords[0]).normalized()
    front = Z.copy() if abs(axis.z)<.9 else Y.copy()
    frames = []
    for i in range(len(coords)):
        tangent = (coords[min(len(coords)-1,i+1)]-coords[max(i-1,0)]).normalized()
        right = front.cross(tangent)
        if right.length<.001:
            right = tangent.orthogonal()
        right.normalize()
        front = tangent.cross(right).normalized()
        frames.append((front.copy()*rs[i]*oval, right*rs[i]))
    def point(u, v):
        j = round(v*(len(coords)-1))
        f, r = frames[j]
        return coords[j]+f*cos(tau*(u-.5))+r*sin(tau*(u-.5))
    grid(m, c, (n, len(coords)-1), point, uv, True)


def rod(m, c, a, b, r, n=9, caps=False):
    cable(m, c, [a,b], r, n, caps=caps)


def ring(m, c, p, radius, r, n=20, sides=6, span=(0.,tau)):
    x, y, z = p
    a, b = radius if isinstance(radius, tuple) else (radius,radius)
    def point(u, v):
        t, q = mix(*span,u), tau*v
        return (x+(a+r*cos(q))*cos(t), y+(b+r*cos(q))*sin(t), z+r*sin(q))
    grid(m, c, (n, sides), point, closed=span==(0.,tau), reverse=True)


def line(m, c, a, b, w, d=None):
    axis = V(b)-V(a)
    with at((V(a)+V(b))*.5, Y.rotation_difference(axis.normalized()).to_matrix()):
        box(m, c, O, (w, axis.length, d or w))

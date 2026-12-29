"""Model the joinery and desk fittings for the night registry, in millimetres.

Authoring only: run with Python 3.11+ (stdlib) from anywhere. The generated
Godot 4.9 scene is ready to use without Python, a DCC or a runtime mesh builder.
One indexed surface per moving object; the original textured models own the
collision, UVs, light switch, title anchors and interactions.
"""
from base64 import b64encode
from math import sin, cos, pi, tau, hypot, radians, sqrt
from pathlib import Path
from struct import pack

GAME = Path(__file__).resolve().parents[2] / "Build/floor-protocol"
OUTPUT = GAME / "assets/ui/registry/desk_fittings.tscn"
# Tint (sRGB) and finish code, shared with desk_fittings.gdshader.
WOOD, CLOTH, BAKELITE, BRASS, ENAMEL, TEA = range(6)
walnut, oak, ebony = ("683b24", WOOD), ("966044", WOOD), ("351d17", WOOD)
bronze, gold, rubbed = ("926238", BRASS), ("cf9e55", BRASS), ("efcf8b", BRASS)
black, pitch, oxblood = ("252722", BAKELITE), ("110f0c", CLOTH), ("712b22", CLOTH)
red, cream, jade = ("a72b1c", ENAMEL), ("e6d8b2", ENAMEL), ("25493e", ENAMEL)
paper, buff = ("c3a776", CLOTH), ("967a4e", CLOTH)


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def plus(a, b):
    return tuple(x + y for x, y in zip(a, b))


def mul(a, k):
    return tuple(x * k for x in a)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    x, y, z = a
    i, j, k = b
    return y*k-z*j, z*i-x*k, x*j-y*i


def unit(v):
    return mul(v, 1 / hypot(*v))


def rotate(v, axis, angle):
    x, y, z = v
    a, b = cos(angle), sin(angle)
    if axis == 'x':
        return x, a*y-b*z, b*y+a*z
    if axis == 'z':
        return a*x-b*y, b*x+a*y, z
    return a*x+b*z, y, -b*x+a*z


class Part:
    """Local drafting axes. Child frames write into the same vertex/index buffers."""
    def __init__(self, name):
        self.name = name
        self.points = []
        self.triangles = []
        self.center = (0, 0, 0)
        self.axes = lambda v: v

    def at(self, center, axis='y', angle=0):
        local = Part(self.name)
        local.points, local.triangles = self.points, self.triangles
        local.center = plus(self.center, self.axes(center))
        local.axes = lambda v: self.axes(rotate(v, axis, angle))
        return local

    def point(self, p, n, finish):
        self.points.append((mul(plus(self.center, self.axes(p)), .001), self.axes(n), finish))
        return len(self.points)-1

    def face(self, a, b, c):
        p, na, _ = self.points[a]
        q, nb, _ = self.points[b]
        r, nc, _ = self.points[c]
        geometric = cross(sub(q, p), sub(r, p))
        if hypot(*geometric) > 1e-14:
            # Godot uses clockwise front faces.
            if dot(geometric, plus(na, plus(nb, nc))) > 0:
                b, c = c, b
            self.triangles.append((a, b, c))

    def join(self, a, b):
        for i in range(len(a)):
            self.face(a[i-1], a[i], b[i])
            self.face(b[i], b[i-1], a[i-1])

    def lid(self, loop, normal, finish):
        ids = [self.point(p, normal, finish) for p in loop]
        for i in range(2, len(ids)):
            self.face(ids[0], ids[i-1], ids[i])

    def box(self, at, size, finish, corner=1., bevel=.5, steps=2, *, band=False):
        """Rounded plan with a chamfer along both arrises, or a hollow edge band."""
        x, y, z = at
        w, h, d = (v*.5 for v in size)
        corner = min(corner, w*.99, d*.99)
        b = min(bevel, h*.95, corner*.93)
        outline = []
        for j, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for i in range(steps+1):
                t = (j + i/steps)*pi*.5
                outline.append((x+sx*(w-corner), z+sz*(d-corner), cos(t), sin(t)))
        profile = [(-h+b, corner, 0), (h-b, corner, 0)]
        if b > 0:
            profile = [(-h, corner-b, -1.6)] + profile + [(h, corner-b, 1.6)]
        last = None
        for dy, rad, slope in profile:
            loop = [(a+rad*u, y+dy, c+rad*v) for a, c, u, v in outline]
            row = [self.point(p, unit((u, slope, v)), finish)
                   for p, (_, _, u, v) in zip(loop, outline)]
            if last is not None:
                self.join(last, row)
            if not band and abs(dy) == h:
                self.lid(loop, (0, 1 if dy > 0 else -1, 0), finish)
            last = row

    def turn(self, x, z, profile, finish, n=16, caps=True):
        """Lathe a profile of (height, radius) about its vertical axis."""
        last = None
        for j, (y, r) in enumerate(profile):
            dy, dr = sub(profile[min(j+1, len(profile)-1)], profile[max(0, j-1)])
            loop, row = [], []
            for i in range(n):
                u, v = cos(tau*i/n), sin(tau*i/n)
                p = (x+r*u, y, z+r*v)
                loop.append(p)
                row.append(self.point(p, unit((u*dy, -dr, v*dy)), finish))
            if last is not None:
                self.join(last, row)
            if caps and j in (0, len(profile)-1):
                self.lid(loop, (0, -1 if j == 0 else 1, 0), finish)
            last = row

    def disk(self, at, r, height, finish, n=12):
        x, y, z = at
        self.turn(x, z, [(y, r), (y+height, r)], finish, n)

    def wire(self, points, radius, finish, n=7, closed=False):
        """Transport the cross section along a rail, cord, rolled edge or pull."""
        side = None
        rows = []
        for i, p in enumerate(points):
            a = points[i-1] if i or closed else p
            b = points[(i+1) % len(points)] if closed or i+1 < len(points) else p
            tangent = unit(sub(b, a))
            if side is None:
                side = (0, 1, 0) if abs(tangent[1]) < .94 else (1, 0, 0)
            up = unit(cross(tangent, side))
            side = cross(up, tangent)
            row = []
            for j in range(n):
                normal = plus(mul(side, cos(tau*j/n)), mul(up, sin(tau*j/n)))
                row.append(self.point(plus(p, mul(normal, radius)), normal, finish))
            if rows:
                self.join(rows[-1], row)
            rows.append(row)
        if closed:
            self.join(rows[-1], rows[0])

    def bead(self, x, y, z, r, tube, finish, n=24):
        self.wire([(x+r*cos(tau*i/n), y, z+r*sin(tau*i/n)) for i in range(n)],
                  tube, finish, 6, True)

    def rule(self, x, y, z, width, depth, finish):
        self.lid([(x+sx*width/2, y, z+sz*depth/2)
                  for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))], (0, 1, 0), finish)


def desk(d):
    # Match the slab's radiused silhouette. The rounded three-step edge is
    # wrapped around it, never a second coplanar desktop.
    d.box((0, 788, 0), (2916, 42, 1316), walnut, 69, 7, 6, band=True)
    d.box((0, 789, 0), (2919, 5, 1319), gold, 70, 1.2, 6, band=True)
    d.box((0, 769, 0), (2910, 10, 1310), ebony, 66, 2, 6, band=True)
    d.box((0, 751, 0), (2846, 33, 1242), oak, 44, 8, 4)
    d.box((0, 731, 0), (2820, 12, 1215), ebony, 36, 4, 4)
    # Cabinetmaker's rail, fluted stiles and worn foot ferrules over the
    # four existing tubular leg cores. Leave the kneehole and rear panel open.
    d.box((0, 675, 512), (2600, 119, 82), ebony, 6, 3)
    for side in (-1, 1):
        x = side*1305
        d.box((x, 668, 0), (72, 134, 1070), walnut, 5, 3)
        d.box((x, 604, 0), (79, 17, 1080), oak, 6, 4)
        d.box((x, 170, 0), (49, 63, 1060), walnut, 4, 3)
        for z in (-547, 547):
            d.box((x, 390, z), (100, 690, 101), walnut, 15, 5, 3)
            for h, width, height, finish in [(24,105,47,bronze), (53,109,14,gold),
                                             (572,111,16,ebony), (590,116,18,oak),
                                             (687,115,32,ebony), (716,122,25,oak)]:
                d.box((x,h,z), (width,height,width), finish, 14, 3, 3)
            if z > 0:
                for dx in (-22, 0, 22):
                    d.box((x+dx, 317, z+50), (9, 449, 6), ebony, 2, 1, 1)
        # A folded corner boot, inlaid flush with the writing surface.
        path = [(side*(1392+68*cos(t)), 790, 582+78*sin(t))
                for t in (i*pi/16 for i in range(9))]
        path = [(side*1460,790,505)] + path + [(side*1316,790,660)]
        for i in range(1, len(path)):
            a, b = path[i-1], path[i]
            da = unit((a[0]-1392*side, 0, max(0,a[2]-582))) if i>1 else (side,0,0)
            db = unit((b[0]-1392*side, 0, b[2]-582)) if i<len(path)-1 else (0,0,1)
            l = [d.point(plus(p,(0,dy,0)), n, bronze) for p,n in [(a,da),(b,db)] for dy in (-18,18)]
            d.face(l[0],l[1],l[2]); d.face(l[1],l[2],l[3])
            # The plate folds back onto the slab, closing the bevel gap.
            lip = [d.point(plus(plus(p,(0,dy,0)),mul(n,-inset)),(0,1,0),bronze)
                   for p,n in [(a,da),(b,db)] for dy,inset in [(18,0),(21,23)]]
            d.face(lip[0],lip[1],lip[2]); d.face(lip[1],lip[2],lip[3])
        for dy in (-18, 18):
            d.wire([plus(p,(0,dy,0)) for p in path], 2.1, gold, 5)
        for px in (1338, 1372):
            d.at((side*px,790,660),'x',pi/2).disk((0,0,0),5,3,rubbed)
            d.disk((side*px,810.5,642),4,1.3,gold)
    # Recessed drawer fronts and cast bail handles.
    for x, width in [(-862, 748), (0, 944), (862, 748)]:
        front = d.at((x,668,555),'x',pi/2)
        front.box((0,0,0),(width,27,105),walnut,6,4)
        front.box((0,14,0),(width-36,7,77),oak,7,3)
        front.box((0,18,0),(width-49,5,65),walnut,5,2)
        for a in (-73,73):
            front.disk((a,20,0),19,6,bronze,16)
            front.disk((a,26,0),11,5,gold)
        front.wire([(-73,29,0),(-72,42,5),(-58,53,15),(-43,55,19),
                    (43,55,19),(58,53,15),(72,42,5),(73,29,0)],6,gold,9)
        if x == 0:
            front.disk((0,20,-9),15,4,gold,16)
            front.disk((0,24,-12),5,1,pitch,8)
            front.rule(0,25,-6,6,11,pitch)
    # A low, rolled leather blotter. Its top is 8 mm above the walnut.
    pad = d.at((-103,810,345))
    pad.box((0,3,0),(538,6,484),ebony,16,2,4)
    pad.box((0,6,0),(528,4,476),("274740",CLOTH),13,1.7,4)
    for s in (-1,1):
        pad.box((s*240,7,0),(45,7,477),oxblood,6,2)
        pad.rule(s*211,8.4,0,1.8,437,buff)
        pad.rule(0,8.4,s*219,423,1.8,buff)
        for j in range(27):
            pad.rule(s*226,10.8,j*16-208,1.6,8,paper)
        for z in (-218,218):
            pad.disk((s*244,10,z),6.2,1.8,gold)
    # A small clip sits over the top edge of the shift sheet.
    clip = pad.at((-8,10,-137),'y',.021)
    clip.box((0,3,0),(105,6,33),bronze,7,2,3)
    clip.box((0,7,0),(85,3,24),gold,4,1)
    clip.wire([(-42,8,6),(-42,14,-5),(-31,15,-24),(-23,15,-27),
               (23,15,-27),(31,15,-24),(42,14,-5),(42,8,6)],2.4,rubbed)
    clip.wire([(-54,9,13),(54,9,13)],4,bronze,8)
    # Fabric power lead and land line terminate in grommets, not in mid air.
    for socket, lead in [
        (d.at((-865,810,-218),'y',1.86+.164),
         [(124,10,0),(148,6,-10),(186,6,-56),(212,6,-140),
          (240,6,-185),(314,6,-218),(402,6,-225)]),
        (d.at((974,810,-182),'y',-.45+.164),
         [(107,33,-207),(107,29,-260),(132,6,-289),(203,6,-309),
          (249,6,-345),(262,6,-401)]),
    ]:
        x, _, z = lead[-1]
        socket.wire(lead+[(x,0,z)],5,black)
        socket.disk((x,.2,z),21,2,bronze,16)
        socket.disk((x,2.3,z),14,1,pitch,16)
    # Tea rings remain where the cup stood, not on the cup's mesh.
    for r, length in [(54, 34), (49, 19)]:
        d.wire([(-953+r*cos(i*.16),810.2,262+r*sin(i*.16)) for i in range(length)],.85,("582f1f",CLOTH),4)
    # Recessed vermilion pad and a turned rosewood seal.
    pad = d.at((641,810,155),'y',-.1)
    pad.box((0,11,0),(174,22,126),black,13,4,3)
    pad.box((0,22,0),(170,5,122),bronze,10,2,3)
    pad.box((0,24,0),(161,5,113),ebony,8,2,3)
    pad.box((0,26,0),(150,4,103),("921911",CLOTH),5,1)
    pad.box((0,13,63),(46,11,6),gold,2,1)
    stamp = d.at((754,810,62),'y',.42)
    stamp.box((0,13,0),(75,26,67),ebony,6,3)
    stamp.box((0,25,0),(77,8,69),bronze,6,2)
    stamp.turn(0,0,[(29,30),(35,30),(39,23),(47,17),(64,14),(83,18),
                    (98,29),(107,32),(116,30),(122,23),(124,12)],("762516",BAKELITE),20)
    stamp.bead(0,43,0,20,2.6,gold)
    stamp.disk((0,123,0),11,2,gold)


def number(p, digit, x, y, z, scale=1., ink=pitch):
    # Recessed numeric legends on the cream keys. All digits share seven bars.
    segments = ("abcdef","bc","abged","abgcd","fgbc","afgcd","afgcde","abc","abcdefg","abcdfg")
    for bar in segments[digit]:
        dx, dz = {'a':(0,-5),'b':(3,-2.5),'c':(3,2.5),'d':(0,5),
                  'e':(-3,2.5),'f':(-3,-2.5),'g':(0,0)}[bar]
        w, h = (1.3,5.4) if dx else (6.6,1.3)
        p.rule(x+scale*dx, y, z+scale*dz, scale*w, scale*h, ink)


def phone(p):
    # The two original UV groups include a real coiled lead but a printed
    # keypad. Rise 15 degrees with the sloping ABS body, from the front lip.
    f = p.at((0,76.4,0),'x',radians(15))
    f.box((105,1,-16),(159,3,239),black,6,1)
    f.box((84,3,-20),(104,4,162),ebony,8,1.4)
    for j in range(4):
        for i in range(3):
            x, z = 52+32*i, -77+38*j
            digit = 1+3*j+i
            f.box((x,7,z),(28,10,29),("72664e",BAKELITE),3,1.3,1)
            f.box((x,12,z),(26,6,27),cream if digit<12 else red,4,2,2)
            if digit < 10 or digit == 11:
                number(f,digit%11,x,15.35,z,1.29)
            elif digit == 10:
                f.disk((x,15.2,z),4,.3,pitch,8)
            else:
                f.rule(x,15.35,z,12,3,cream)
    f.box((157,4,-18),(35,6,208),cream,4,1)
    for i in range(9):
        f.rule(157,7.3,-109+22*i,30,1.5,buff)
        f.rule(154,7.4,-101+22*i,14+(i*7)%12,3,ebony)
    for i in range(6):
        f.box((48+14*i,3,-118),(7,2,17),pitch,2,0,1)
    f.box((82,5,79),(98,7,23),black,3,1)
    for x in (51,82,113):
        f.box((x,10,79),(25,9,17),("77766a",BAKELITE),2,1,1)
        f.rule(x,14.8,79,11,2,cream)
    # An extension strip behind glass, with a brass bezel and ruby pilot.
    display = p.at((107,134,-178),'x',radians(29))
    display.box((0,2,0),(121,5,56),bronze,5,1)
    display.box((0,5,0),(113,4,49),pitch,4,1)
    display.box((-9,7,0),(87,2,35),("aeb99b",ENAMEL),2,.6)
    number(display,0,-21,8.3,0,2.2)
    number(display,7,0,8.3,0,2.2)
    display.disk((45,7,0),8,2,gold)
    display.disk((45,9,0),6,3,red)
    # Two mould seams across the receiver and grip fluting down the crown.
    rubber = ("191817", BAKELITE)
    for z, h in [(-145,163), (63,107)]:
        p.wire([(-60,h-30,z-5),(-51,h-3,z),(-24,h+1,z),(3,h-3,z),(12,h-30,z-5)],2.5,rubber)
    for i in range(5):
        z = -53 + 10*i
        h = 142.3 - (z+38)*.314
        p.wire([(-48,h-2.6,z),(-24,h+.6,z),(0,h-2.6,z)],1.6,rubber,5)
    # Wind along the indexed handset's U bend. The original cord is the
    # core; turn spacing follows arc length, even where the loop tightens.
    spine = [(-33,205),(-49,213),(-67,215),(-88,212),(-109,201),(-129,186),
             (-145,167),(-157,144),(-169,118),(-179,90),(-183,60),(-184,32),
             (-181,10),(-174,-8),(-162,-25),(-146,-40),(-129,-49),(-112,-56),(-97,-60)]
    path, length = [], 0
    for a, b in zip(spine, spine[1:]):
        dx, dz = sub(b, a)
        span = hypot(dx,dz)
        steps = round(span*.76)
        for j in range(steps):
            t = j/steps
            phase = (length+t*span)*tau/13
            r = 11.4*sin(phase)/span
            path.append((a[0]+dx*t-dz*r,12.7+10.4*cos(phase),a[1]+dz*t+dx*r))
        length += span
    p.wire(path,2.15,rubber,5)


def lamp(p):
    # Retain the black Olaph shade, pull chain, counterweight and emissive
    # bulb. Edge the rolled lip, socket collars and the two pivot thumbscrews.
    p.turn(24,0,[(2,111),(9,115),(16,112),(19,105),(20,90)],bronze,24,False)
    p.bead(24,16,0,110,3.6,gold,28)
    p.turn(24,0,[(63,27),(68,28),(73,26),(80,16),(86,17)],gold,20,False)
    for y in (99, 293):
        p.turn(24,0,[(y-8,15),(y-4,20),(y+2,20),(y+5,16)],bronze,16,False)
        p.bead(24,y+2,0,19,1.8,rubbed,16)
    for s in (-1,1):
        end = p.at((-45,486,s*205),'x',s*pi*.5)
        end.turn(0,0,[(0,19),(7,20),(9,15),(15,14),(17,11)],bronze,14)
        end.disk((0,17,0),8,2,gold)
        end.rule(0,19.2,0,12,2,ebony)
        p.wire([(-135,460,121*s),(-131,479,124*s),(-121,510,126*s),
                (-99,540,126*s),(-70,557,126*s),(-38,555,126*s),
                (-14,541,126*s),(12,514,126*s),(24,480,126*s)],3.6,bronze)
    p.wire([(-136,459,-126),(-137,459,0),(-136,459,126)],3.8,gold,8)
    p.wire([(26,453,-139),(28,453,0),(26,453,139)],3.2,gold,8)
    # Catch light on the original pull.
    p.turn(-44.8,106,[(250,4),(256,10),(265,12),(275,9),(280,6)],gold,12)


def book(p):
    # A cloth spine, brass shoes and a slim recessed frame for the title card.
    p.box((-184,34,0),(37,66,327),oxblood,5,3)
    for z in (-128,-110,110,128):
        p.box((-185,34.5,z),(40,69,6),bronze,2,1,1)
    for side in (-1,1):
        p.box((182,61,145*side),(40,10,36),gold,5,2)
        p.box((183,4,146*side),(38,7,34),bronze,5,1)
        p.disk((176,66,141*side),4,1.5,ebony,8)
    p.box((-23,65,-25),(267,3,160),bronze,7,1)
    p.box((-23,67,-25),(258,2,151),("582420",CLOTH),5,.8)
    for x in (-147,101):
        for z in (-94,44):
            p.disk((x,68.5,z),3.1,1.1,gold,8)
    # Inset signatures break up the blank fore-edge below the title.
    for i, depth in enumerate((147,151,149,146,152,149)):
        p.box((3,11+i*8.4,134),(357,8,2*(depth-134)),
              (("c4b191","d8c8a8","bea887")[i%3],CLOTH),2,.8,1)
    for i in range(3):
        p.box((201,16+i*11,-78+i*72),(31,2,54),[paper,oxblood,buff][i],3,.6)
    for i in range(4):
        p.rule(-108,64.6,78+i*5,63,1.7,bronze)


def archive(p):
    # String-and-button closure next to (not over) the original seal, an
    # inspection tag and a pair of folded dividers between signatures.
    for z in (-48,49):
        p.disk((-68,84,z),23,3,oxblood,20)
        p.disk((-68,87,z),10,4,gold,14)
        p.disk((-68,91,z),4,.6,ebony,10)
    p.wire([(-77,89,53),(-79,89,47),(-57,89,-46),(-59,89,-55),
            (-68,89,-59),(-77,89,-54),(-79,89,-47),(-57,89,48),
            (-59,89,56),(-67,89,60),(-77,89,54),(-112,88,82),(-137,86,75)],2.2,paper)
    for i in range(2):
        p.box((119-i*128,28+i*24,179),(73,2,44),[buff,oxblood][i],5,.8)
    tag = p.at((143,85,35),'y',-.05)
    tag.box((0,0,0),(117,1.8,138),paper,4,.6)
    for i in range(4):
        tag.rule(0,1.2,1+i*16,88,1.7,buff)
    tag.rule(-21,1.3,-32,49,12,oxblood)
    tag.disk((37,1,-45),9,1.4,gold)
    tag.disk((37,2.5,-45),4,.5,ebony)
    tag.wire([(-36,1,-69),(-36,4,-32),(-29,5,-28),(-22,5,-32),
              (-22,4,-78),(-27,4,-83),(-39,4,-83),(-43,3,-78),(-43,2,-39)],1.8,bronze)


def cup(p):
    # Blue-green rolled enamel, a kettle stripe, tea and a small red star
    # fired onto the mug. The air above is still the live steam card.
    p.bead(-25,117.7,0,49.2,3.7,jade,32)
    p.wire([(25,102,0),(36,106,0),(50,106,0),(62,103,0),(72,92,0),
            (75,77,0),(75,42,0),(72,27,0),(62,16,0),(50,12.5,0),
            (35,13,0),(25,17,0)],2.4,jade)
    p.turn(-25,0,[(101,51.4),(106,51.6)],jade,32,False)
    p.turn(-25,0,[(10,51.4),(13,51.4)],jade,32,False)
    p.turn(-25,0,[(4,51.4),(8,51.4)],("35574b",ENAMEL),32,False)
    p.turn(-25,0,[(101,44),(108,44),(109,42)],("552715",TEA),28)
    p.bead(-25,109,0,41,1.15,("94633c",TEA))
    mark = p.at((-25,58,0),'y',.55)
    for i in range(10):
        ids = []
        for j in (i,i+1):
            r = 22 if j % 2 == 0 else 9
            x, y = r*sin(pi*j/5), r*cos(pi*j/5)
            z = sqrt(52**2 - x*x)
            ids.append(mark.point((x,y,z),unit((x,0,z)),red))
        mark.face(*ids,mark.point((0,0,52),(0,0,1),red))


def pen(p):
    # The original barrel follows local +X. Fit a clip and a split gold nib.
    cap = p.at((0,6.75,0),'z',-pi*.5)
    for x, r, h in [(-89,7.9,5),(-48,7.9,2),(-44,7.9,4),(49,6.5,3),(72,6.4,3)]:
        cap.disk((0,x,0),r,h,gold,16)
    p.wire([(-83,12,1),(-80,16,1),(-74,17,1),(-34,16,1),(-30,14,1)],2,gold)
    cap.turn(0,0,[(75,6.5),(84,6.6),(90,6.7),(95,5),(112,.8)],rubbed,12)
    p.wire([(92,12.5,0),(105,9.3,0),(112,7.5,0)],.48,pitch,5)


def normal16(n):
    """RG16 octahedral encoding used by uncompressed Godot 4 ArrayMesh."""
    x, y, z = mul(n, 1 / sum(map(abs,n)))
    if z < 0:
        x, y = (1-abs(y)) * (-1 if x<0 else 1), (1-abs(x)) * (-1 if y<0 else 1)
    return pack('<HH',round((x*.5+.5)*65535),round((y*.5+.5)*65535))


def resource(part):
    # ArrayMesh v2: positions, then normals. An sRGB tint + one finish byte
    # per vertex avoids material splits at every tiny ferrule or pin.
    positions, normals, colors, indices = (bytearray() for _ in range(4))
    lookup = {}
    for triangle in part.triangles:
        for i in triangle:
            p, n, (tint, finish) = part.points[i]
            pos = pack('<3f',*p)
            norm = normal16(n)
            attr = bytes.fromhex(tint) + bytes([finish*51])
            key = pos+norm+attr
            if key not in lookup:
                lookup[key] = len(lookup)
                positions.extend(pos)
                normals.extend(norm)
                colors.extend(attr)
            indices.extend(pack('<H',lookup[key]))
    lo = [min(v[0][j] for v in part.points) for j in range(3)]
    hi = [max(v[0][j] for v in part.points) for j in range(3)]
    bounds = ', '.join(format(v,'.8g') for v in (*lo, *sub(hi, lo)))
    flags = (1 << 35) | (1 << 12) | (1 << 3) | (1 << 1) | 1
    def data(raw):
        return 'PackedByteArray("' + b64encode(raw).decode() + '")'
    return f'''[sub_resource type="ArrayMesh" id="Fittings_{part.name}"]
resource_name = "{part.name}"
_surfaces = [{{
"aabb": AABB({bounds}),
"attribute_data": {data(colors)},
"format": {flags},
"index_count": {len(indices)//2},
"index_data": {data(indices)},
"material": SubResource("Patina"),
"name": "{part.name}",
"primitive": 3,
"vertex_count": {len(lookup)},
"vertex_data": {data(positions+normals)}
}}]
'''


def fittings():
    for name, draw in [('desk',desk),('new',book),('continue',archive),('network',phone),
                       ('mug',cup),('lamp',lamp),('pen',pen)]:
        part = Part(name)
        draw(part)
        yield part


def export():
    parts = list(fittings())
    blocks = [f'''[gd_scene load_steps={len(parts)+4} format=4]

[ext_resource type="Shader" path="res://shaders/desk_fittings.gdshader" id="1_patina"]
[ext_resource type="Texture2D" path="res://assets/menu_registry/Desk/Desk_Base_Color.png" id="2_wood"]

[sub_resource type="ShaderMaterial" id="Patina"]
shader = ExtResource("1_patina")
shader_parameter/wood = ExtResource("2_wood")
''']
    blocks.extend(map(resource,parts))
    blocks.append('[node name="Joinery" type="Node3D"]\n')
    for part in parts:
        blocks.append(f'''[node name="{part.name}" type="MeshInstance3D" parent="."]
mesh = SubResource("Fittings_{part.name}")
''')
    OUTPUT.write_text('\n'.join(blocks),encoding='utf-8',newline='\n')


if __name__ == '__main__':
    export()

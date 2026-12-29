"""Model the joinery and loose hardware of the night registry, in millimetres.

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
WOOD, CLOTH, BAKELITE, BRASS, ENAMEL, TEA, IRON, LEATHER, SCAR = range(9)
walnut, oak, ebony = ("613e2c", WOOD), ("845739", WOOD), ("33221c", WOOD)
bronze, gold, rubbed = ("89603b", BRASS), ("bc9356", BRASS), ("dfc38d", BRASS)
black, pitch, oxblood = ("252722", BAKELITE), ("110f0c", CLOTH), ("63221a", LEATHER)
red, cream, jade = ("9d2818", ENAMEL), ("decca5", ENAMEL), ("294a43", ENAMEL)
paper, buff = ("c3a776", CLOTH), ("85613e", CLOTH)
steel, tin, iron = ("768078", IRON), ("b7b9a6", IRON), ("393d37", IRON)
cord, rust = ("87775a", CLOTH), ("6e3423", CLOTH)
cut, splinter = ("24140e", SCAR), ("ac855c", SCAR)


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

    def score(self, path, depth, width, finish=cut, lip=None):
        """An irregular, tapered cut with a sliver of light on just one bank."""
        for i, (x, z) in enumerate(path):
            a, b = path[max(i-1, 0)], path[min(i+1, len(path)-1)]
            dx, dz = unit(sub(b, a))
            r = (.045 + .48*sin(pi*i/(len(path)-1))) * width
            row = [self.point((x+dz*k*r, depth, z-dx*k*r), (0,1,0), finish) for k in (-1,1)]
            if lip:
                row.extend(self.point((x+dz*k*r, depth+.12, z-dx*k*r), (0,1,0), lip) for k in (1,1.93))
            if i:
                for j in range(0,len(row),2):
                    self.face(prev[j],prev[j+1],row[j])
                    self.face(row[j],row[j+1],prev[j+1])
            prev = row

    def rivet(self, x, y, z, radius, finish=steel):
        self.disk((x,y,z),radius*1.27,1.3,rust,9)
        self.disk((x,y+1,z),radius,2.6,finish,10)
        self.at((x,y+3.9,z),'y',sin(x+z)*2).rule(0,0,0,radius*1.52,radius*.34,pitch)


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
    pad.box((0,6,0),(528,4,476),("29433b",LEATHER),13,1.7,4)
    for s in (-1,1):
        pad.box((s*240,7,0),(45,7,477),oxblood,6,2)
        pad.rule(s*211,8.4,0,1.8,437,buff)
        pad.rule(0,8.4,s*219,423,1.8,buff)
        for j in range(27):
            if s==1 and j in (17,18,20,21): continue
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
    # Loose waxed thread and knife marks at the torn corner of the blotter.
    pad.wire([(226,11,48),(231,14,56),(244,15,76),(256,13,80),(265,9,87),
              (273,2,108),(286,1,105)],1.25,cord,5)
    pad.score([(204,54),(183,109),(185,131),(161,202)],8.6,2.8,cut,buff)
    # Four grooves arc away from the palm stain in registry_timber.gdshader.
    # Shorter return strokes pick up the bevel; the stain itself is in the varnish.
    for path, width in [
        ([(422,318),(415,355),(403,396),(386,473),(359,551),(342,584)],3.2),
        ([(468,297),(463,335),(449,379),(426,488),(399,552),(384,618),(376,638)],5.1),
        ([(501,321),(492,376),(479,418),(464,451),(439,551),(428,589),(421,627)],4.2),
        ([(531,358),(517,415),(501,450),(492,507),(476,538)],2.8),
        ([(426,485),(407,502),(393,511)],1.8),
    ]:
        d.score(path,810.47,width,cut,splinter)
    for x, z, length in [(-1264,448,220),(-963,419,111),(-802,476,307),(-755,501,352),
                         (-408,61,123),(187,575,161),(828,405,179),(753,418,413),(986,354,362)]:
        d.score([(x,z),(x+length*.37,z-8),(x+length*.61,z-6),(x+length,z-14)],810.44,2.2,cut,splinter)
    apron=d.at((0,789,660),'x',pi/2)
    for x in (-1182,-933,-576,209,312,349,404,761,1254):
        apron.score([(x,-13),(x+4,-2),(x+27,5),(x+57,8)],.4,7,cut,buff)
    # Seven heavy tally cuts under the lock, visible from the room view.
    drawer=d.at((176,668,576),'x',pi/2)
    for x in (0,14,29,43,78,91):
        drawer.score([(x,-21+sin(x)*5),(x-3,3),(x-7,24)],0,4.8,cut,splinter)
    drawer.score([(-16,16),(19,3),(53,-16)],.28,5.1,cut,splinter)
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
            # The lacquer has worn off the two most-used keys: 0 and 7.
            colour = ("bb9763",ENAMEL) if digit in (7,11) else (cream if digit<12 else red)
            f.box((x,12,z),(26,6,27),colour,4,2,2)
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
    for z in (26,30,34):
        f.score([(140,z+6),(158,z-1),(176,z-4)],7.65,2.2,oxblood)
    for x in (34,178):
        f.rivet(x,2.3,92,2.8)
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
    # The cracked receiver had to be bound with two turns of cloth tape.
    for z in (-3,6):
        h = 142.3-(z+38)*.314
        tape=p.at((-24,h,z),'z',-.03).at((0,0,0),'y',.065)
        for i in range(-5,6,2):
            tape.wire([(-26,-20,i),(-25,-4,i),(-16,.3,i),(0,1.6,i),
                       (16,.3,i),(25,-4,i),(26,-20,i)],1.52,cord if i!=3 else buff,5)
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
    for z in (-109,109):
        p.at((-137,467,z),'z',pi/2).rivet(0,0,0,4)
    # Small tension spring where a loop of the shade guard has come loose.
    p.wire([(-136+4.7*cos(i*.84),459+4.7*sin(i*.84),70-i*.59) for i in range(47)],1.25,steel,5)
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
    # The cover has split along its hinge. A later repair is hand-laced.
    p.score([(-171,-117),(-166,-64),(-169,-12),(-164,31),(-168,102)],67.38,3.8,cut,splinter)
    for i in range(6):
        z=25+i*13
        p.wire([(-182,67,z+3),(-177,69,z),(-161,69,z-5),(-151,65,z-7),
                (-151,62,z-7)],1.5,cord,5)
    for x,z,span in [(41,78,51),(34,85,77),(61,95,37)]:
        p.score([(x,z+9),(x+17,z+8),(x+span*.8,z-3),(x+span,z-10)],64.7,1.9,buff)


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
    for i,x in enumerate((-172,-154,-126,65,181)):
        p.score([(x,181),(x-6,171),(x-2,166),(x-11,147-i*4)],84.37,2.1,buff,paper)
    # Buckled, untrimmed signatures just below the front cover.
    for i in range(4):
        slip=p.at((-110+i*6,57+i*4.7,168),'y',.035*i-.08)
        slip.box((0,0,0),(155-11*i,1.7,38+i*3),[buff,paper,cord,paper][i],2,.4,1)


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
    # Missing enamel breaks both green bands and runs into a hairline fracture.
    for a, y, r in [(.03,10,6),(.25,106,4),(.38,115,4),(.47,117.8,5),(.65,104,3),(1.28,7,5)]:
        chip=p.at((-25,y,0),'y',a).at((0,0,51.7),'x',pi/2)
        chip.disk((0,-2,0),r+1,3,rust,6)
        chip.disk((1,.95,0),r*.84,1.16,iron,7)
    p.wire([(-25+51.7*sin(a),y,51.7*cos(a)) for a,y in
            [(.39,117),(.34,105),(.19,94),(.25,86),(.15,82),(.08,67)]],.76,cut,4)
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


def chair(p):
    # Native coordinates of TRAPPED_chair_0, before the slight skew to the door.
    # A bowed replacement slat bridges the tubular steel uprights.
    slat=p.at((0,856,-241),'x',-.068).at((0,0,0),'z',-.024).at((0,0,0),'x',pi/2)
    slat.box((0,0,0),(568,25,138),walnut,11,5,3)
    slat.box((0,10,-63),(541,9,7),oak,3,2)
    slat.box((0,10,63),(528,9,7),ebony,3,2)
    for s in (-1,1):
        x=s*262
        slat.box((x,12,0),(37,7,112),iron,6,2)
        for z in (-40,40):
            slat.rivet(x,15,z,7,tin)
        # Dirty rubber feet and pressed collars at the seat welds.
        for x, z in ((s*245.5,304),(s*269,-274)):
            p.turn(x,z,[(1,24),(6,26),(31,24),(36,23)],black,12,False)
            p.bead(x,34,z,23,3,iron,12)
        p.wire([(245*s,282,278),(257*s,263,-33),(264*s,286,-268)],10.5,iron,8)
        p.turn(245*s,250,[(491,21),(502,23),(517,21)],steel,12,False)
    p.wire([(-257,263,-33),(0,257,-28),(257,263,-33)],9,steel,8)
    for x,z,span in [(-226,-45,340),(-239,28,114),(-112,-22,319),(-195,37,256),(28,48,227)]:
        slat.score([(x,z),(x+23,z+2),(x+span*.54,z-4),(x+span,z-2)],12.94,3.3,cut,splinter)
    slat.score([(138,-67),(146,-52),(131,-48),(124,-22),(86,-10),(70,23),(35,37)],13.2,5.1,cut,splinter)
    # A frayed strip of faded fabric, not a flat painted stripe.
    for i,x in enumerate((-193,-171,-147)):
        wrap=slat.at((x,0,0),'y',(.18,.105,-.19)[i])
        wrap.box((0,0,0),(32,30+i*2,143+i*2),[oxblood,rust,oxblood][i],4,2)
        wrap.score([(-8,-67),(-10,-23),(-8,44),(-8,68)],15.4+i,2,cord)
    for i,x in enumerate((-194,-182,-169,-160)):
        slat.wire([(x,15,61),(x+4,17,80),(x+2,8,104),(x-6,7,112+12*i),
                   (x-2,2,135+11*i)],2.3,[rust,oxblood,cord,oxblood][i],5)
    # Rusted seat pins follow the pitch of the original seat, not the floor.
    seat=p.at((0,586,0),'x',-.031)
    for s in (-1,1):
        for z in (-197,125):
            seat.rivet(s*208,0,z,6,iron)
    for x in (26,50,72):
        seat.score([(x,-151),(x-14,-81),(x-12,-51),(x-5,86+(x%11)*5)],1.1,3.5,rust,tin)


def clock(p):
    # Recessed around the original live hands. A hard glint on the outer
    # bank of each fracture reads as cracked glass without a transparent pane.
    face=p.at((0,0,0),'x',pi/2)
    face.turn(0,0,[(-22,205),(-20,219),(-12,222),(13,222),(23,215),
                   (26,199),(23,193),(14,189)],iron,52,False)
    face.bead(0,21,0,214,4.2,bronze,48)
    face.bead(0,20,0,192,3.7,tin,48)
    for i in range(4):
        a=i*pi/2+pi/4
        face.rivet(204*cos(a),25,204*sin(a),5)
    face.turn(0,0,[(13,13),(18,14),(22,10),(24,6)],bronze,18)
    face.disk((0,24,0),4.7,1.2,red)
    face.score([(-116,151),(-112,130),(-126,102),(-94,67),(-106,41),(-55,-4),(-23,-52)],18,2.8,iron,tin)
    face.score([(-186,41),(-143,64),(-123,53),(-94,67),(-72,61),(-61,81),(-27,84)],18.28,2,cut,steel)
    face.score([(-126,102),(-94,107),(-87,129),(-75,141),(-72,177)],18.42,1.8,cut)
    face.score([(142,-125),(137,-101),(120,-112),(112,-80),(84,-67)],18,2.1,iron,steel)


def notice(p):
    # The rain-facing side is backed with remnants of older postings.
    frame=p.at((0,0,0),'x',pi/2)
    frame.box((0,-17,0),(539,23,714),ebony,7,3)
    frame.at((0,-4,0),'y',.027).box((0,0,0),(509,1.8,673),buff,5,.5)
    frame.at((0,-2,0),'y',-.035).box((0,0,0),(495,1.7,687),cord,3,.4)
    for side in (-1,1):
        frame.box((265*side,-8,0),(16,26,712),walnut,4,3)
        frame.box((0,-8,352*side),(548,29,17),iron,5,2)
        frame.wire([(173*side,-9,-358),(99*side,-12,-391),(0,-19,-435)],3.6,iron,5)
        for z in (-328,328):
            frame.rivet(265*side,5,z,5)
        frame.rivet(180*side,3,-297,6,bronze)
    frame.rivet(0,-21,-435,9,iron)
    # Bent bulldog clip with one missing ear on the upper rail.
    frame.box((-26,6,-338),(85,16,34),iron,5,3)
    frame.wire([(-54,13,-348),(-51,19,-381),(-46,21,-386),(-5,21,-386),
                (0,19,-380),(3,13,-348)],3.5,steel)
    frame.wire([(-71,15,-323),(20,15,-323)],4.5,steel,9)
    for x in (-62,10):
        frame.rivet(x,14,-342,3.2)


def radio(p):
    # The existing LT dial art occupies the first .676 x .377 UV island.
    face=p.at((0,0,54.45),'x',pi/2)
    for x in (-147,147):
        face.box((x,0,-84),(8,10,164),bronze,3,2)
    for z in (-4,-164):
        face.box((0,0,z),(296,9,7),iron,3,1)
    # Perforations and frequency print underneath remain visible.
    face.bead(-67,3,-87,63,3,iron,32)
    for j in (-1,0,1):
        face.wire([(-129,2,-87+j*29),(-97,7,-87+j*29),
                   (-35,7,-87+j*29),(-6,2,-87+j*29)],1.7,bronze,6)
    for x in (20,78):
        face.box((x,2,-85),(4,7,90),tin,1,.5,1)
    face.rule(49,6,-90,55,2.7,red)
    for j,(z,r) in enumerate([(-133,14),(-84,19),(-32,12)]):
        dial=face.at((115,0,z),'y',(.57,.29,-.58)[j])
        dial.turn(0,0,[(0,r+5),(4,r+5),(6,r+2),(7,r)],iron,18)
        dial.turn(0,0,[(6,r),(18,r),(21,r-2)],black,18)
        dial.disk((0,21,0),r-3,1.5,tin if j==1 else bronze,18)
        dial.rule(0,23,-r*.52,2,r*.86,cream)
    for y,r in [(178,10),(376,6),(401,4),(802,4)]:
        p.disk((112.5,y,-47),r,11,steel)
    p.wire([(-85,176,22),(-46,194,22),(0,204,22),(46,194,22),(85,176,22)],4,oxblood)
    for i in range(-3,4):
        h=204-abs(i)*1.8
        p.wire([(i*7,h-2,-13),(i*7,h+1,-8),(i*7,h+1,23),(i*7,h-2,28)],2.2,cord,5)


def drawer(p):
    # All coordinates are in the closed cabinet's space, even the brass
    # card holder. It will be parented to FirstDrawerFront, not the cabinet.
    f=p.at((0,865,299),'x',pi/2)
    for side in (-1,1):
        f.box((side*328,0,0),(26,6,157),iron,5,2)
        for z in (-66,65):
            f.rivet(side*328,3,z,5)
    f.box((-191,2,0),(166,8,70),bronze,7,2)
    f.box((-191,6,0),(151,4,54),pitch,5,1)
    f.at((-192,8,0),'y',-.022).box((0,0,0),(141,1.9,49),paper,3,.5)
    for x,k in enumerate((0,7)):
        number(f,k,-226+x*25,9.45,0,2.9,oxblood)
    for z in (-10,5,13):
        f.rule(-158,9.5,z,48 if z<0 else 39,3,ebony)
    for x in (-267,-115):
        f.rivet(x,5,0,3.6)
    f.disk((222,-1,0),32,7,iron,24)
    f.disk((222,6,0),23,4,bronze,24)
    f.bead(222,11,0,18,2.1,rubbed)
    f.disk((222,10,-4),7,1,pitch,10)
    f.rule(222,11.2,5,8,15,pitch)
    for x in (-68,83):
        f.disk((x,0,-6),20,4,bronze,16)
    grip=p.at((8.3,870.8,338.9),'z',-pi/2)
    grip.turn(0,0,[(-56,10),(-51,12),(-36,13),(42,13),(52,12),(55,10)],oxblood,14,False)
    for x in (-48,-40,46):
        grip.bead(0,x,0,12.5,1.8,bronze,12)


def television(p):
    # Leave the convex screen, receiver plate and two calibrated dials alone.
    for s in (-1,1):
        side=p.at((320*s,0,0),'z',-s*pi*.5)
        for i in range(9):
            side.box((-s*(252+i*17),1,-24),(8,5,204),iron,4,1.8,1)
            side.rule(-s*(251+i*17),3.8,-25,4,192,pitch)
        for z in (-147,153):
            for x in (51,416):
                side.rivet(-x*s,0,z,6)
        p.box((s*128,462,36),(61,11,72),iron,7,2)
        for x in (112,145):
            p.rivet(s*x,467,58,4,steel)
        p.wire([(-190,460,-95),(-190+s*42,520,-107)],6,steel)
        p.disk((-190+s*134,645,-132),5,14,iron,9)
    p.turn(-190,-95,[(456,39),(471,37),(486,23),(489,18)],iron,16)
    p.box((0,461,-89),(176,5,108),pitch,5,2)
    for i in range(9):
        p.box((i*18-72,464,-89),(8,4,103),iron,2,1,1)
    for z in (16,53):
        p.wire([(-126,464,z),(-119,495,z),(-101,513,z),
                (103,513,z),(119,497,z),(126,464,z)],6,bronze)
    p.box((1,511,34),(199,26,53),("432920",LEATHER),12,6,3)
    for i in range(5):
        p.at((36+i*9,511,34),'z',.038*i).box((0,0,0),(8.6,28,56),cord,3,1,1)


def rack(p):
    face=p.at((0,0,55),'x',pi/2)
    # Align 30 hooks to the photographed numbered pockets. Leave empty
    # hooks empty. The fob on 709 belongs to its own rocking pivot.
    for j,y in enumerate((-341,-178,-20,127,274)):
        for i,x in enumerate((-266,-149,-42,70,180,284)):
            n=1+i+j*6
            face.wire([(x,0,y),(x,18,y+3),(x,26,y+2),(x,28,y-6)],3.5,bronze,5)
            if n in (5,9,14,16,18,24,25,29): continue
            face.bead(x,17,y+18,17,2.6,gold,14)
            if n not in (2,3,7,10,12,13,17,21,23,26,30): continue
            key=face.at((x,18,y+32),'y',sin(n*5)*.155)
            key.bead(0,1,8,12,4.5,gold,12)
            key.box((0,0,39),(8,7,46),bronze,3,1,1)
            for a in (50,59):
                key.box((7,0,a),(10,7,5),gold,1,0,1)
    for x in (-344,344):
        for z in (-389,0,389):
            face.rivet(x,11,z,6,steel)
    for s in (-1,1):
        p.box((413*s,540,68),(43,66,83),iron,8,3)
        for x in (366,382):
            p.at((x*s,541,69),'z',pi/2).disk((0,-4,0),31,8,bronze,18)


def tag709(p):
    face=p.at((0,0,0),'x',pi/2)
    face.bead(0,8,20,16,3.6,bronze,18)
    face.box((0,6,66),(58,12,79),("d42e18",ENAMEL),10,3,4)
    face.box((0,13,73),(52,4,38),bronze,4,1)
    face.rule(0,15.5,73,46,31,paper)
    for j,k in enumerate((7,0,9)):
        number(face,k,j*14-14,16,73,1.63,cut)
    face.disk((0,12,42),8,3,gold)
    face.disk((0,15,42),4,1,pitch)
    face.wire([(0,9,33),(0,20,36),(0,19,42),(0,11,42)],2.7,tin,6)


def recorder(p):
    # Retain the 402 mm authoring space. The deck parent scales the entire
    # assembly (including these guards) to the same 26 cm working width.
    front=p.at((0,215,90),'x',pi/2)
    for s in (-1,1):
        front.box((194*s,-1,0),(13,9,397),walnut,3,2)
        for z in (-184,184):
            front.rivet(s*194,3,z,4)
        front.box((s*101,-1,196),(161,7,7),iron,3,1)
    for x in (-132,-72,-12,48):
        front.box((x,10,158),(50,2,29),("bcad89",ENAMEL),4,.7,1)
        front.rule(x,11.3,147,38,2,bronze)
    front.bead(129,17,144,23,2.6,bronze,22)
    front.rule(129,17.5,130,3,11,paper)
    for i in range(3):
        p.at((191,321+i*9,0),'z',-.06).box((0,0,0),(19,10,177),cord,4,1,1)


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
            attr = bytes.fromhex(tint) + bytes([finish*17])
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
                       ('mug',cup),('lamp',lamp),('pen',pen),('tape',recorder),
                       ('chair',chair),('clock',clock),('notice',notice),('cabinet',drawer),
                       ('settings',radio),('tv',television),('keys',rack),('tag709',tag709)]:
        part = Part(name)
        draw(part)
        yield part


def export():
    parts = list(fittings())
    blocks = [f'''[gd_scene load_steps={len(parts)+6} format=4]

[ext_resource type="Shader" path="res://shaders/desk_fittings.gdshader" id="1_patina"]
[ext_resource type="Texture2D" path="res://assets/fieldwork/ash.png" id="2_wood"]
[ext_resource type="Texture2D" path="res://assets/library/haunted/surfaces/damp.jpg" id="3_damp"]
[ext_resource type="Texture2D" path="res://assets/fieldwork/old_brass.png" id="4_brass"]

[sub_resource type="ShaderMaterial" id="Patina"]
shader = ExtResource("1_patina")
shader_parameter/wood = ExtResource("2_wood")
shader_parameter/damp = ExtResource("3_damp")
shader_parameter/bronze = ExtResource("4_brass")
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

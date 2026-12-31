"""Shared authoring measurements for the section, in metres. North is -Z."""
from collections import defaultdict
from dataclasses import dataclass, field
from math import pi, hypot
import json
from pathlib import Path
from shop import Q, at, stock, V, Matrix, Euler

H = 3.38
RISE = 4.2
SPEC = json.loads(Path(__file__).with_name('survey.json').read_text('utf8'))
SPIRALS = {'W 西梯', 'A 主梯', 'C 梯', 'D 梯', 'E 检修梯', '07-乙'}
LIFTS = {'F1', 'F2', 'F2 底坑', 'F2 井道'}
PNEUMATIC = {'入闸外门', '入闸内门', '出闸外门', '出闸内门'}
FLOOR_TINT = {'B1': '8e3b2c', 'B2': '355b96', 'B3': 'ce8017', 'B4': '762a1e', 'P':'cf6126'}


def pencil(t):
    return round(t, 5)


def coords(p):
    return tuple(pencil(n) for n in p)


def portions(lo, hi, gaps):
    """Subtract all jambs including overlaps, clipped to wall bay."""
    for a,b in sorted(gaps):
        if b <= lo or a >= hi: continue
        if a > lo+.001: yield lo,a
        lo = max(lo,b)
    if hi > lo+.001: yield lo,hi


def merged(intervals):
    out = []
    for a,b in sorted(intervals):
        if out and out[-1][1] >= a: out[-1][1] = max(out[-1][1], b)
        else: out.append([a,b])
    return out


@dataclass
class Bay:
    title: str
    l: float
    t: float
    r: float
    b: float
    cat: str
    symbol: str
    use: str
    index: int
    apertures: list = field(default_factory=list)

    @property
    def x(self): return .5*(self.l+self.r)
    @property
    def z(self): return .5*(self.t+self.b)
    @property
    def w(self): return self.r-self.l
    @property
    def d(self): return self.b-self.t

    def sides(self):
        # Wall origin, along limits, rotation about Y. A panel always looks toward the room.
        yield ('h',self.t),self.l,self.r,0
        yield ('v',self.l),self.t,self.b,Q
        yield ('h',self.b),self.l,self.r,pi
        yield ('v',self.r),self.t,self.b,-Q

    def inside(self,x,z):
        return self.l<=x<self.r and self.t<=z<self.b


@dataclass
class Opening:
    axis: str
    x: float
    z: float
    w: float
    side: int
    kind: str
    gate: str
    a: int
    b: int
    index: int

    @property
    def pos(self): return (self.x,0,self.z)
    @property
    def yaw(self): return 0 if self.axis=='h' else Q
    @property
    def run(self): return self.x if self.axis=='h' else self.z
    @property
    def key(self): return self.axis,(self.z if self.axis=='h' else self.x)
    @property
    def interval(self): return (self.run-self.w/2,self.run+self.w/2)
    @property
    def glass(self): return self.kind in ('wicket','pane')


class Drawing:
    def __init__(self, code):
        self.code = code
        data = SPEC[code]
        self.ox,self.oz = data['origin']
        self.depth = 0 if code=='P' else int(code[1])
        self.y = pencil(-max(0,self.depth-1)*RISE)
        self.rooms = [Bay(*s,i) for i,s in enumerate(data['rooms'])]
        self.edges = defaultdict(list)
        self.breaks = defaultdict(list)
        for r in self.rooms:
            for side,a,b,_ in r.sides(): self.edges[side].append((a,b))
        self.doors = [Opening(*s,i) for i,s in enumerate(data['doors'])]
        self.windows = [Opening(axis,x,z,w,0,'wicket' if counter else 'pane','',a,b,i)
                        for i,(axis,x,z,w,counter,a,b) in enumerate(data['glass'])]
        for g in self.doors+self.windows:
            self.breaks[g.key].append(g.interval)
            for i in [g.a,g.b]:
                if i>=0: self.rooms[i].apertures.append(g)
        self.routes = data['flows']
        self.solids = []
        self.hulls = {}
        self.pieces = []
        self.lamps = []
        self.targets = {}
        self.bays = []
        self.fittings = {}
        self.motions = {}
        self.accent = FLOOR_TINT[code]

    def room(self,name):
        return next(r for r in self.rooms if r.title==name)

    def names(self,g):
        return tuple('' if i<0 else self.rooms[i].title for i in [g.a,g.b])

    def real(self,x,y,z):
        return coords((x-self.ox,y+self.y,z-self.oz))

    def solid(self,p,size,category='casework',yaw=0.,pitch=0.,roll=0.,*,rise=0.):
        """Record physics in the same local frame as its visible hardware."""
        frame=stock.frame @ Matrix.Translation(V(p)) @ Euler((pitch,yaw,roll)).to_matrix().to_4x4()
        translation,rotation,scale=frame.decompose()
        extent=coords(abs(s*n) for s,n in zip(scale,size))
        if min(extent) <= .0001: raise ValueError((p,size))
        if rise:
            # Shear along local Z without tilting the end faces. The survey
            # keeps the bounding box; the scene uses the actual eight corners.
            w,h,d=extent
            dy=rise*scale.y
            self.hulls[len(self.solids)]=tuple(
                coords((i*w/2,(j*h+k*dy)/2,k*d/2))
                for i in (-1,1) for j in (-1,1) for k in (-1,1))
            extent=coords((w,h+abs(dy),d))
        self.solids.append([category,coords(translation),extent,coords(rotation.to_euler('ZXY'))])

    def piece(self,key,p,yaw=0.,scale=1.,label='',solid=None,reach=0):
        """Instanced joinery, local +Z faces the user, pivot at floor unless noted."""
        before=stock.frame
        with at(p,(0,yaw,0),scale):
            location,orientation,factor=stock.frame.decompose()
            self.pieces.append([key,coords(location),coords(orientation.to_euler('ZXY')),coords(factor),label,reach])
            if solid:
                if len(solid)==3:
                    w,h,d=solid
                    self.solid((0,h/2,0),solid,key.removeprefix('atrium_') if key in ('atrium_bench','atrium_double','check_seat','atrium_diner') else 'casework')
                else:
                    self.solid(*solid)
        assert stock.frame==before

    def lamp(self,p,color,energy,reach,tag='room',direction=None):
        where=coords(stock.frame@V(p))
        rot=coords((stock.frame.to_3x3() @ V(direction)).normalized()) if direction else None
        self.lamps.append([where,color,energy,reach,tag,rot])

    def target(self,key,p,size,title,yaw=0.,**meta):
        assert key not in self.targets,key
        where=coords(stock.frame@V(p))
        a=stock.frame.to_euler('ZXY').y
        self.targets[key]=[where,size,title,pencil(a+yaw),meta]

    def flag(self,key,p,yaw=0.,**data):
        assert key not in self.fittings,key
        self.fittings[key]=[coords(stock.frame@V(p)),pencil(stock.frame.to_euler('ZXY').y+yaw),data]

    def skin(self,r):
        if r.title in SPIRALS: return 'stair'
        if r.title in LIFTS: return 'iron'
        if r.title in ('卫生间','盥洗','员工盥洗','卫浴','洗手穿戴','脱卸','洗消','后厨'): return 'tile'
        if self.code=='P':
            if r.title in ('东寝室','西寝室','更衣'): return 'inn'
            if r.title in ('处置室','02 医务检查'): return 'clinic'
            return 'station'
        if self.code=='B1':
            if r.cat=='lock' or r.title=='玻璃核验室': return 'lock'
            if r.cat=='file': return 'records'
            if r.cat=='guard': return 'guard'
            if r.l>=54 and r.t<39: return 'office'
            return 'court'
        if self.code=='B2':
            if r.cat in ('plant','svc'): return 'iron'
            if r.cat in ('sick','lock'): return 'isolation'
            if r.cat=='ward': return 'scrub'
            return 'clinic'
        if self.code=='B3':
            if r.cat=='wet': return 'water'
            if r.title in ('运行控制室','维修更衣','电话交换室','双梯前室','中廊'): return 'board'
            return 'iron'
        return 'vault'

    def can_put(self,x,z,w,d,margin=.25,door_space=1.05):
        for g in self.doors:
            a=abs(x-g.x)-w/2
            b=abs(z-g.z)-d/2
            if g.axis=='v': a,b=b,a
            if a < g.w/2+margin and b < door_space: return False
        return True


def wall_frame(key,a,b,yaw=0):
    u=(a+b)*.5
    axis,j=key
    return at((u,0,j) if axis=='h' else (j,0,u),(0,yaw,0))

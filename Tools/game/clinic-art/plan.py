"""B01 / 槐荫社区医院. One measured drawing for the linings, joinery, wayfinding
maps, fixed bodies and the walkable polygons. Local metres looking in from the
north road. A quarter-turn of +1 faces +X. All heights relative to finished floor.
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2]/'Build/floor-protocol/assets/clinic_2013'
KEYS = ['outpatient', 'diagnostics', 'inpatient']
# A single section controls the stair mesh, headroom, infill slabs, guard
# bodies, directions on the boards and the navigation strips. Back and front
# are finished-floor break lines, not the first and last nosing.
CORE = dict(front=-1.50, turn=-4.70, rear=-6.80, half=2., rise=.16, count=10)
# The three bedroom entrances and the therapy suite share one nursing unit.
# The key also identifies the physical door blade and matching duty roster.
WARD = {11:'11—12床', 13:'13—15床', 16:'16—18床', 'gym':'康复训练室'}
BAY = 5.56
JADE, NAVY, RED, MULBERRY, OCHRE = '125a53','164577','b73129','833c68','9e501b'

# Footprints of modules, not their swept bounds at head height.
SIZES = dict(
    waiting=(1.96,.61,.91), chair=(.48,.49,.87), stool=(.38,.38,.51),
    recliner=(.81,1.44,1.12), exam=(.73,1.97,.78), screen=(1.39,.4,1.81),
    workstation=(1.47,.7,1.09), storage=(1.06,.45,1.88), basin=(.67,.47,.82),
    toilet=(.45,.69,.83), pail=(.34,.34,.55), trolley=(.79,.5,1.03),
    locker=(.5,.46,.74), drip=(.39,.39,1.76), crash=(.82,.5,1.22),
    bench=(1.44,.61,.86), plant=(.32,.32,.66), bookcase=(1.24,.45,1.89),
    herbs=(1.79,.56,1.92), sonar=(.73,.72,1.23), monitor=(.56,.59,1.08),
    fridge=(.66,.62,1.73), scale=(.44,.61,1.7), lamp=(.43,.47,1.24),
    cot=(.72,1.23,.88), shortseat=(.34,.31,.51), redchair=(.51,.5,.88),
    linen=(1.31,.51,1.89), icebox=(.79,.67,1.5), mop=(.56,.46,.65),
    walker=(.585,.497,.899), plinth=(2.04,1.16,.761), ladder=(.944,.225,2.229),
    rescue=(.8,2.05,.9), desk=(1.34,.68,.77), rack=(.66,.44,1.39),
    bottles=(1.08,.45,1.88), trays=(.61,.36,1.28), lampstand=(.48,.48,1.5),
)
# Each furnishing occurs either once in a floor's glTF or as a reusable
# individual mesh. Never bake a copy of a stock bed or a live story prop.
class Level:
    def __init__(self, number):
        self.index = number-1
        self.name = KEYS[self.index]
        self.walls, self.doors, self.solids, self.retained = [], [], [], []
        self.modules, self.rooms, self.pictures, self.signs = [], [], [], []
        self.tubes, self.lights, self.beds, self.trims = [], [], [], []
        self.stations, self.gates = {}, []
        self.routes, self.lines, self.rosters = [], [], {}
        self.core = CORE

    def route(self, caption, tint, x,z, width, *bends, branches=()):
        """Enter the vinyl strips in print order, top to bottom. Read 1F
        from the street, the upper floors as you come off the stairs.
        Path starts at the printed arrow and ends short of a real doorway.
        """
        h=width*.283
        forward=1 if self.index else -1
        if caption.startswith('↑'):
            start=(x,z+forward*h*.5)
        else:
            direction=forward if caption.startswith('←') else -forward
            assert caption.startswith('←') or caption.endswith('→')
            start=(x+direction*width*.5,z)
        paths=[[(x,z),start,*bends],*branches]
        for points in paths:
            for (a,b),(u,v) in zip(points,points[1:]):
                assert (a==u)!=(b==v),(caption,points)
        assert (bends[0][0]-start[0])*(start[0]-x)+(bends[0][1]-start[1])*(start[1]-z)>0
        self.routes.append(dict(label=caption,tint=tint,stamp=(x,z,width,h),paths=paths))

    def station(self, name, aim, stand, extent):
        y=3.2*self.index
        self.stations[name]=((aim[0],aim[1]+y,aim[2]),(stand[0],.04+y,stand[1]),extent)

    def block(self, x, z, w, d, h, y=0., retained=False, label=''):
        (self.retained if retained else self.solids).append(
            (round(x,4),round(z,4),round(w,4),round(d,4),h,y,label))

    def wall(self, axis, coord, start, end, *gaps, retained=False):
        """The first coordinate is fixed: x walls run north/south.
        Gaps: middle, width, name in the sign atlas, face, sill, lintel.
        A dash = reuse the old header, a blank = full-width open passage.
        """
        side = axis == 'x'
        def part(a,b,h=2.5,y=0):
            if b-a<.01: return
            m = (a+b)/2
            if side: self.block(coord,m,.14,b-a,h,y,retained,'wall')
            else: self.block(m,coord,b-a,.14,h,y,retained,'wall')
        cuts = []
        prev = start
        for mid, width, name, face, *opening in sorted(gaps):
            bottom, top = opening or (0., 2.5 if name in ('-','') else 2.14)
            a,b = mid-width/2,mid+width/2
            assert a>=prev-.001 and b<=end+.001,(axis,coord,name,a,b,start,end)
            jamb = .065 if name not in ('-','') and bottom==0 else (.13 if name=='-' else 0.)
            part(prev,a+jamb)
            if bottom>0: part(a,b,bottom)
            if top<2.5: part(a,b,2.5-top,top)
            if name not in ('-','') and not retained:
                self.doors.append((coord if side else mid, mid if side else coord,
                                   face,width,name,bottom,top))
            cuts.append([round(a,4),round(b,4),bottom,top])
            prev=b-jamb
        part(prev,end)
        self.walls.append([axis,coord,start,end,cuts,retained])

    def room(self, caption, x, z, w, d, kind=0):
        self.rooms.append((caption,x,z,w,d,kind))

    def item(self, name, x,z, q=0, y=0):
        if name=='basin':
            # Fasten the mirror and trap to the closest wall behind this basin.
            axis='x' if q%2 else 'z'
            u,v=(x,z) if q%2 else (z,x)
            sign=1 if q in (0,1) else -1
            backing=[-sign*(12 if q%2 else 10)]+[c for ax,c,l,r,_,_ in self.walls
                     if ax==axis and l<=v<=r and sign*(u-c)>0]
            anchor=max(backing,key=lambda c:sign*c)
            assert abs(anchor-u)<.6
            if q%2: x=anchor+sign*.306
            else: z=anchor+sign*.306
        self.modules.append((name,x,z,q,y))
        if name in SIZES:
            w,d,h=SIZES[name]
            if q%2: w,d=d,w
            self.block(x,z,w,d,h,y,label=name)

    def sign(self,key,x,z,q,w,h,y=2.285,style='hang'):
        self.signs.append((key,x,z,q,w,h,y,style))

    def picture(self,name,x,z,q,w,h,y=1.66):
        self.pictures.append((name,x,z,q,w,h,y))

    def trim(self,kind,x,z,q,*params):
        self.trims.append((kind,x,z,q,*params))

    def tube(self,x,z,q=0,mode='cool'):
        self.tubes.append((x,z,q,mode))

    def light(self,x,z,radius,lumens=.61,shade='ecfff8',y=2.24):
        self.lights.append((x,y,z,radius,lumens,shade))

    def shaft(self):
        # Single stack, all levels: an actual recessed service elevator,
        # shut for maintenance. It is never a second working exit.
        self.wall('x',-9.96,-.85,1.95)
        self.block(-10.98,.55,2.04,2.8,2.5,label='shaft')
        self.trim('lift',-9.9,.55,1,self.index+1)
        self.room('医梯',-10.98,.55,2.04,2.8,4)

    def gate(self,x,z,q,caption):
        """Reuse an authored 2 m header, jambs, blue plaque and icon together.
        The four routes are keyed by wing and end, not by original position.
        """
        assert q in (-1,1,2)
        self.gates.append((x,z,q,caption))
        return (z if q%2 else x,2,'-',q)

    def stairs(self):
        s=CORE
        rear,front,half=s['rear'],s['front'],s['half']
        self.room('楼梯',0,(rear+front)/2,2*half,front-rear,4)
        if self.index:
            for x in (-half,half): self.wall('x',x,rear,front)
        self.wall('z',rear,-half,half)
        if self.index<2:
            self.item('switchback',0,0)
            self.sign('up',-1.,front+.112,0,1.56,.26,2.292)
            # Different approaches to the switchback see the floor they are
            # heading to. Never show a level number as the mezzanine itself.
            self.sign('level'+str(self.index+1),-1.,front+.018,2,1.56,.26,2.292,'reverse')
            self.trim('bend',0,rear+.16,0,self.index)
            self.light(0,-5.97,3.36,.65,'ffeac3' if self.index==0 else 'bcdad7',3.947)
        if self.index:
            self.sign('down',1.,front+.112,0,1.56,.26,2.292)
            self.sign('level'+str(self.index+1),1.,front+.018,2,1.56,.26,2.292,'reverse')
        else:
            self.trim('under',1.,front+.01,0)
            self.block(1.,front-.115,1.92,.24,2.5,label='hose')
        if self.index==2:
            self.trim('head',-1.,front,0)
            self.block(-1.,front,2.01,.14,1.13,label='rail')
        self.light(.01,-.637,3.41,.52,'efefe1')
        self.tube(0,-.534)
        if self.index==0: return
        self.shaft()
        for side in (-1,1):
            self.tube(3.46*side,-4.86,1)
            self.tube(3.54*side,4.865,1)
            self.light(3.38*side,-4.81,3.67,.53,'dceaff')
            self.light(3.54*side,4.865,3.68,.5,'fff1cd')

    def bed(self, number, x,z,q, side, drip=True):
        # The old steel frame's pillow is local +X. q here is the face
        # of the wall rail. Measure both the locker and the foot tag from
        # the same rail, so neither follows an arbitrary bed index.
        right,front={0:((1,0),(0,1)), 1:((0,-1),(1,0)), -1:((0,1),(-1,0))}[q]
        def local(u,v):
            return (x+u*right[0]+v*front[0],z+u*right[1]+v*front[1])
        mid=local(0,1.411)
        self.beds.append((*mid,number,q+1))
        w,d=(2.15,1.119) if q else (1.119,2.15)
        self.block(*mid,w,d,1.29,retained=True,label='bed')
        self.trim('gas',x,z,q,number)
        self.trim('bed_linen',*mid,q,number)
        if number in (11,13,17): self.trim('basin_under_bed',*local(-.15,1.876),q)
        self.item('locker',*local(side*.877,.466),q)
        if drip: self.item('drip',*local(side*.829,2.35),q)

    def restroom(self, x,z,q):
        self.item('toilet',x,z,q)
        self.trim('accessible',x,z,q)

    def public_wc(self,back):
        # Turn the pan away from the open waiting gallery. The return is
        # a short cubicle panel, not a new room or a door across the aisle.
        self.restroom(-11.205,back-.459,2)
        self.trim('return_panel',-10.425,back-.62,1)
        self.block(-10.425,back-.62,.052,1.10,1.958,label='cubicle')


def outpatient():
    a=Level(1)
    # Original pressure and service doors, body pivots and side passages
    # remain authoritative. Include their outlines in charts / navigation.
    for s in (-1,1):
        a.wall('x',2*s,CORE['rear'],1.97,(1,1.26,'-',0),retained=True)
        # The return no longer opens under a stair. Rear tiles are replaced
        # by the injection suite and the clean-side dispensary wall.
        a.block(2*s,-5.,.14,1.30,2.5,label='wall')
        a.block(2*s,-6.4,.14,.8,2.5,label='wall')
        a.wall('z',1.97,2 if s==1 else -11.95,11.95 if s==1 else -2,
               (8.7 if s>0 else -9.45,2.30,'-',0),retained=True)
    a.stairs()
    a.shaft()
    # The consultation corridor leads to a single L-shaped dressing suite
    # which occupies the old inaccessible rear of the stair. A glazed hatch
    # passes supplies from clean preparation, never through used instruments.
    a.wall('z',-.85,-11.95,-8.15)
    a.wall('z',-.85,-5.85,-2.)
    a.wall('x',-5.85,-9.95,-.85,(-6.42,1.63,'103',-1),(-2.13,1.41,'101',-1))
    a.wall('x',-8.15,-9.95,-.85,(-8.87,1.4,'clean',1),(-6.38,1.48,'wc',1),(-2.13,1.41,'102',1))
    for p,q in [(-11.95,-8.15),(-5.85,-2.)]: a.wall('z',-5.12,p,q)
    a.wall('z',-7.66,-11.95,-8.15)
    a.wall('x',2.,-9.95,-6.8,(-8.45,1.39,'supply',-1,1.,2.02))
    a.wall('z',-3.10,2.,11.95,(3.62,1.82,'105',0))
    a.wall('x',5.72,-9.95,-6.8,(-7.93,1.47,'prep',1))
    a.wall('z',-6.8,2.,5.72,(3.91,2.28,'supply',0,1.,2.02))
    a.wall('x',8.82,-5.70,-3.1,(-4.4,1.43,'dirty',-1))
    a.wall('z',-5.70,8.82,11.95)
    a.wall('x',8.10,-3.1,-.31)
    a.wall('z',-.31,8.10,11.95,(10.3,2.1,'104',0))
    # Reception is a staffed enclosure with a side return, not a second
    # freestanding delivery desk. Keep the old nurse and the west approach.
    a.wall('x',-5.35,2.02,5.875,(3.174,1.39,'staff',1))
    a.wall('x',-8.30,2.02,5.875)
    a.wall('z',5.81,-8.30,-5.35,(-6.94,2.57,'cash',0,1.049,2.115))
    for label,x,z,w,d,k in [
        ('101 全科一室',-3.93,-2.985,3.85,4.27,0),('102 全科二室',-10.08,-2.985,3.85,4.27,0),
        ('103 注射换药',-3.93,-7.56,3.85,4.88,0),('处置',0.,-8.4,4.,3.2,0),
        ('卫生间',-10.08,-6.39,3.85,2.54,4),('保洁',-10.08,-8.83,3.85,2.34,4),
        ('104 抢救室',10.05,-1.71,3.9,2.79,2),('105 输液厅',7.,-6.55,10.,6.9,1),
        ('配液',3.86,-8.4,3.72,3.2,3),('污洗',10.41,-4.4,3.18,2.6,4),
        ('留观 06',6.18,-1.8,3.84,2.46,2),('挂号收费',-6.825,3.89,2.95,3.84,0),
        ('收货处',6,3.68,3.06,2.59,3),('电话',-3.12,2.98,2.,1.81,1),
        ('西药房',10.74,7.24,2.51,3.11,0),('候诊',-10.74,6.7,1.96,5.09,1)
    ]: a.room(label,x,z,w,d,k)
    # Live desks, queue positions, call station and the cot's day-three rig.
    for x,z,w,d in [(-7,5,2.46,1.64),(-7,3.76,.86,.99),(6,4,2.46,1.64),
                    (11.24,7.15,1.,.85),(6.55,-1.515,2.15,1.21),(6.05,1.62,.55,.42),
                    (4.69,2.82,.56,.64),(3.8,7.2,.48,.48)]:
        a.block(x,z,w,d,1.05,retained=True,label='live')
    # Triage and queue. No new furniture within the actual gurney track.
    a.trim('entrance',0,10.,0)
    # Stay beyond the trolley's parked wheels. Red has its own turn,
    # across the island to the wide emergency entrance, not to receiving.
    a.route('← 挂号收费',JADE,-1.24,7.855,1.625,(-6.94,7.855),(-6.94,7.171))
    a.route('西药房 →',NAVY,1.24,7.855,1.625,(5.641,7.855),(5.641,7.15),(8.181,7.15))
    a.route('急诊 →',RED,.919,5.922,1.48,(8.7,5.922),(8.7,4.622))
    a.route('↑ 急诊',RED,8.7,4.176,1.48,(8.7,2.426))
    # After registration, stay left of the window and turn at the lift.
    a.route('↑ 全科门诊',JADE,-9.456,6.726,1.474,(-9.456,.446),(-7.,.446),(-7.,-1.889))
    a.route('↑ 注射换药',JADE,-7.,-3.552,1.33,(-7.,-6.42),(-6.124,-6.42))
    # Queue markings belong at public windows, not by the supply table.
    a.lines=[(-6.94,6.9,0),(8.594,7.15,-1)]
    a.trim('skirt',-6.94,5.881,0,'register')
    a.trim('skirt',6,4.82,0,'transfer')
    a.trim('receiving',6.,4.937,0)
    a.station('five_medical_table',(5.35,1.2,4.53),(4.6,5.63),(.61,.36,.44))
    a.station('five_medical_nurse',(5.27,1.2,3.42),(4.19,3.91),(.66,.46,.48))
    # The phone and its photograph are across the entire lobby from stock.
    # There is no common reach cone, not even before a story task is live.
    a.trim('call_box',-3.12,2.084,0)
    a.block(-3.12,2.595,1.24,1.11,1.048,label='extension')
    a.station('five_medical_phone',(-3.12,1.163,2.847),(-3.12,4.03),(.579,.34,.491))
    a.trim('dispensary',11.89,7.15,-1)
    a.trim('counter',10.009,7.15,-1)
    a.block(10.009,7.15,.83,2.389,1.048,label='pharmacy')
    a.block(11.14,5.974,1.46,.092,2.47,label='return')
    a.station('hospital_pharmacy',(9.58,1.217,7.15),(8.443,7.15),(.259,.524,1.376))
    a.trim('queue',-.04,3.13,0)
    a.light(-3.12,2.95,1.45,.393,'ffdda6',1.673)
    # The two numbered desks share a single fascia in rounds.registration.
    a.sign('transfer',6.02,4.994,0,2.13,.348,2.266,'wall')
    a.sign('pharmacy',9.693,7.15,-1,2.107,.351)
    a.sign('gp',-9.68,5.27,0,2.041,.341)
    a.sign('care',8.844,4.94,0,2.223,.36)
    a.sign('one',-7.,-.55,0,2.12,.3)
    a.sign('infusion',6.64,-3.207,2,1.79,.29,2.26,'wall')
    a.sign('exit',0,9.78,2,1.25,.211)
    a.sign('wards',-11.87,4.22,1,1.662,1.194,1.655,'map')
    a.sign('hours',-11.292,2.086,0,1.171,.726,1.77,'map')
    a.sign('index',2.977,2.526,0,1.694,1.108,1.384,'plinth')
    a.block(2.977,2.526,1.735,.435,1.99,label='kiosk')
    a.picture('pennant',7.079,2.09,0,.704,1.056,1.668)
    a.picture('doctor',-11.87,8.46,1,.86,1.29,1.58)
    a.picture('nonsmoking',11.87,3.65,-1,.74,1.11,1.67)
    a.picture('doctor',-4.29,-.764,0,.62,.93)
    a.picture('roster',-8.038,-3.889,1,1.71,.855,1.692)
    a.trim('clipboard',7.668,-2.983,0)
    a.trim('fire',-5.336,-.736,0)
    a.trim('plug',-5.747,-3.384,1)
    a.trim('plug',-2.113,-6.217,-1)
    a.item('rack',-5.018,5.136,1)
    for z in (6.11,8.36): a.item('waiting',-11.47,z,1)
    a.item('waiting',11.47,4.44,-1)
    a.item('plant',-10.56,9.35)
    a.item('plant',10.94,2.96)
    a.item('rack',-11.341,2.5)
    a.item('rack',10.43,9.49,2)
    # Two consultation rooms, different fits (examination / chronic care).
    a.item('workstation',-3.46,-3.05)
    a.item('chair',-3.31,-3.87)
    a.item('stool',-3.78,-2.34)
    a.item('basin',-2.37,-1.49,-1)
    a.item('storage',-5.02,-4.764)
    a.picture('radiograph',-2.12,-3.06,-1,.86,.86)
    a.item('workstation',-10.36,-3.08)
    a.item('chair',-10.29,-3.88)
    a.item('stool',-10.56,-2.36)
    a.item('scale',-11.49,-1.83,1)
    a.item('basin',-8.98,-4.74)
    a.picture('doctor',-11.88,-3.17,1,.69,1.035)
    a.item('bench',-10.76,-4.71)
    a.item('exam',.139,-9.115,1)
    a.item('lampstand',1.434,-9.373)
    a.item('trolley',-1.491,-9.39)
    a.item('exam',-4.54,-8.94,1)
    a.trim('curtain',-2.218,-8.431,1,2.837,1.516,1)
    a.item('basin',-4.901,-5.48,2)
    a.item('pail',-5.488,-5.492)
    a.item('bottles',-2.411,-6.035,-1)
    a.item('stool',-.561,-8.307)
    a.trim('plug',.37,-9.888,0)
    a.public_wc(-5.12)
    a.item('basin',-9.51,-7.27)
    a.item('mop',-10.86,-8.77)
    a.item('storage',-9.73,-9.54)
    a.item('pail',-11.34,-8.051)
    # Three window seats and two short-stay chairs. Keep a free aisle from
    # each side of the hall to its own door. 06 belongs to observation.
    for i,(x,z) in enumerate([(7.421,-8.75),(8.811,-8.75),(10.235,-8.75),
                              (5.962,-3.961),(7.324,-3.961)]):
        a.item('recliner',x,z,0 if i<3 else 2)
        a.item('drip',x+(.611 if i<3 else -.611),z+(.469 if i<3 else -.449))
        a.trim('chair_number',x,-9.79 if i<3 else -3.209,0 if i<3 else 2,i+1)
    a.item('basin',2.45,-4.312,1)
    a.item('trolley',2.585,-5.74,1)
    a.picture('nonsmoking',5.828,-8.985,1,.67,1.005)
    a.item('bench',3.067,-9.541)
    a.item('icebox',4.376,-9.427)
    a.item('bottles',5.364,-9.289,-1)
    a.item('basin',2.35,-7.351,1)
    a.item('basin',11.55,-4.196,-1)
    a.item('bench',10.07,-5.297)
    a.item('pail',11.36,-5.2)
    a.item('pail',11.36,-3.56)
    a.item('rescue',10.44,-2.365,1)
    a.item('crash',8.69,-1.2,1)
    a.item('lampstand',11.52,-1.09,2)
    a.trim('gas',10.44,-3.006,0,0)
    a.trim('vitals',8.96,-2.998,0)
    a.trim('bay06',2.106,-1.32,1)
    for x,z,q in [(-7.,-6.,1),(-7.,-1.65,1),(-10.,-2.7,0),(-3.74,-2.44,0),
                   (-3.55,-7.65,1),(-.17,-8.03,0),(-10.,-6.37,0),(-10.,-8.75,0),
                   (4.,-5.42,0),(7.034,-6.602,0),(9.851,-8.,0),(4.04,-8.295,0),
                   (10.125,-4.4,0),(10.,-1.39,0),(3.83,-1.38,0),(-9.56,3.88,1),
                   (-6.78,4.55,0),(-4.04,7.53,0),(-9.43,7.75,1),(10.63,7.19,1),
                   (9.71,3.72,1),(-.02,6.91,0),(-3.067,3.623,0),(4.04,6.26,0)]:
        a.tube(x,z,q,'weak' if (x,z) in [(-10.,-8.75),(3.83,-1.38)] else 'cool')
    for x,z,r in [(-7,-2,3.91),(-3.64,-7.5,3.5),(-.3,-8.32,2.98),(7.62,-6.65,4.24),
                  (3.77,-8.42,3.29),(10,-1.7,2.62),(-10,-5.99,2.71)]:
        a.light(x,z,r,.52)
    # Same four T8 pools and circuit. The pharmacy reflector hangs inside
    # the hatch, between the tube at x=10.63 and the glazing at x=9.93.
    a.light(-.2,6.92,4.52,.62,'fff5e5')
    a.light(-9.49,7.61,3.99,.71,'fff0d9')
    a.light(-6.517,4.382,3.27,.52,'f6f8ff')
    a.light(10.29,7.25,3.62,.62,'fff6e9')
    return a


def diagnostics():
    a=Level(2)
    a.stairs()
    # Fork for tests first; the two consultation routes continue beside
    # 204. No tape under the children's chairs or the archive counter.
    a.route('← 心电·B超',NAVY,1.201,.451,1.48,(3.,.451),(3.,-4.965),(3.752,-4.965))
    a.route('采血·检验 →',JADE,-1.201,.451,1.48,(-3.,.451),(-3.,-3.85),(-3.752,-3.85))
    a.route('← 妇幼保健',MULBERRY,1.201,1.553,1.48,(3.411,1.553),(3.411,4.763),(6.16,4.763),(6.16,5.761))
    # The 201 doorway is on the way to 202, recessed past the WC.
    a.route('中医理疗 →',OCHRE,-1.201,1.553,1.48,(-3.411,1.553),(-3.411,5.345),
            (-9.86,5.345),(-9.86,5.86),branches=[((-5.48,5.345),(-5.48,5.86))])
    a.lines=[(-5.931,-4.765,0),(.791,2.28,2)]
    # Front clinics share one continuous waiting gallery. 204 projects
    # into it as a staffed island directly opposite the arrival flight.
    # The rear short corridors lead to diagnostics, not more consulting rooms.
    a.wall('x',-4.,-9.95,-.85,a.gate(-4.,-3.85,1,'采血 · 检验'),(-8.198,1.43,'205',1))
    a.wall('x',4.,-9.95,0.,a.gate(4.,-4.965,-1,'心电 · B超'))
    a.wall('z',-6.11,-7.87,-4.,(-5.931,2.766,'draw',0,.88,2.08))
    a.wall('z',-4.83,-11.95,-7.87,(-10.68,1.5,'206',0))
    a.wall('x',-7.87,-9.95,-4.83,(-8.19,1.46,'labglass',1,1.,2.02))
    a.wall('z',-.85,-11.95,-4.)
    a.wall('z',1.95,-11.95,-4.71)
    a.wall('x',-9.35,1.95,4.74,(3.27,1.42,'wc',1))
    a.wall('z',4.74,-11.95,-9.35)
    a.wall('z',6.11,-11.95,-2.34,(-9.86,1.62,'202',2),a.gate(-5.48,6.11,2,'201 中医科'))
    a.wall('x',-8.,6.11,9.95)
    a.wall('z',-6.11,4.,11.95,(6.64,1.62,'207',0))
    a.wall('z',-3.83,4.,11.95,(5.63,1.57,'208',2))
    a.wall('z',0.,4.,11.95)
    for s in (-1,1): a.wall('x',s*2.34,3.55,9.95)
    a.wall('z',3.55,-2.34,2.34,(-1.449,1.38,'204',2),(.791,2.499,'archive',2,.96,2.03))
    a.wall('z',6.11,2.34,11.95,a.gate(6.16,6.11,2,'203 妇幼保健'),(10.48,1.33,'nursery',2))
    a.wall('x',9.14,6.11,9.95)
    for label,x,z,w,d,k in [
        ('205 采血室',-5.935,-8.055,3.87,3.89,1),('206 检验科',-9.935,-7.415,4.13,5.17,1),
        ('卫生间',-10.675,3.345,2.65,2.79,4),('候诊',-6.68,4.02,5.35,4.14,3),
        ('201 中医科',-5.17,8.055,5.66,3.89,0),('202 针灸理疗',-10.,8.055,4.,3.89,0),
        ('207 超声检查',8.,-8.055,8.,3.89,1),('208 心电图室',8.,-1.92,8.,3.83,1),
        ('204 健康档案室',0.,6.775,4.68,6.45,3),('203 妇幼保健',5.74,8.055,6.8,3.89,0),
        ('母婴室',10.57,8.055,2.86,3.89,0),('候检',0.,-8.4,4.,3.2,3),
        ('儿童候诊',8.,2.9,7.62,5.1,3),('采血等候',-7.89,-2.31,7.02,2.92,3)]:
        a.room(label,x,z,w,d,k)
    # An internal hand-off hatch links 205 directly to 206. No tubes,
    # stools or sharps carts need to cross the waiting queue.
    for x in (-6.596,-5.25):
        a.item('stool',x,-5.434)
        a.item('chair',x,-6.843)
    a.block(-5.931,-6.11,2.82,.68,.88,label='phlebotomy')
    a.item('trolley',-4.688,-9.461)
    a.item('pail',-7.451,-6.881)
    a.item('basin',-7.352,-9.589)
    a.item('bench',-6.268,-9.566)
    a.item('bench',-9.148,-9.563)
    a.item('bench',-10.641,-9.563)
    a.trim('lab',-9.836,-9.54,0)
    a.trim('sharps',-6.513,-9.523,0)
    a.item('workstation',-11.366,-7.614,1)
    a.item('chair',-10.47,-7.55,-1)
    a.item('fridge',-8.371,-5.89,-1)
    a.item('basin',-9.243,-5.21,2)
    a.sign('bio',-8.817,-4.724,0,1.09,.39,1.65,'wall')
    for x in (-8.231,-5.693): a.item('waiting',x,-1.36,2)
    a.item('rack',-11.415,-3.391,1)
    a.picture('nonsmoking',-5.667,-.756,0,.69,1.035)
    a.trim('fire',3.878,-7.659,-1)
    a.trim('plug',-2.455,9.213,-1)
    a.trim('plug',11.889,-7.755,-1)
    # Two treatment / examination rooms with privacy, not wards.
    a.item('exam',10.07,-8.73,1)
    a.item('sonar',9.16,-7.64,-1)
    a.item('stool',10.21,-7.91)
    a.item('workstation',5.36,-8.94)
    a.item('chair',5.43,-9.66)
    a.item('stool',5.83,-8.27)
    a.item('basin',11.5,-6.96,-1)
    a.item('storage',4.4,-7.15,1)
    a.trim('curtain',7.93,-8.07,1,3.55,2.04,1)
    a.item('exam',10.53,-1.16,1)
    a.item('monitor',9.19,-1.84,2)
    a.item('stool',10.08,-1.99)
    a.item('screen',8.2,-1.17,1)
    a.item('workstation',5.62,-1.33,2)
    a.item('chair',5.51,-.57,2)
    a.item('stool',6.24,-2.11)
    a.item('basin',11.5,-3.04,-1)
    a.trim('heart_trace',6.97,-.114,2)
    a.sign('quiet',8.94,-6.02,0,1.48,.44,1.64,'wall')
    # TCM on the near side of the same landing; dark apothecary drawers,
    # examination lamp, curtains, a bolster, a low stool.
    a.item('herbs',-7.62,8.62,1)
    a.item('workstation',-5.64,8.62,2)
    a.item('chair',-5.51,9.44,2)
    a.item('stool',-5.55,7.9)
    a.item('basin',-7.39,6.5)
    a.item('exam',-3.033,8.44,2)
    a.item('screen',-4.248,8.743,1)
    a.picture('botany',-2.448,8.02,-1,.81,1.215)
    a.item('exam',-11.14,8.37,2)
    a.item('lamp',-10.23,8.64,2)
    a.item('stool',-10.25,7.91)
    a.item('trolley',-8.63,9.21,-1)
    a.item('storage',-8.4,7.12,-1)
    a.picture('botany',-8.115,8.68,-1,.66,.99)
    a.item('waiting',-6.45,2.43)
    a.picture('pennant',2.448,4.919,1,.73,1.095)
    a.item('plant',-8.66,2.58)
    a.public_wc(4.74)
    a.trim('shade',-11.955,4.74,1)
    a.trim('privacy',-11.859,4.453,1,.379,1.128)
    a.item('basin',-10.23,2.34)
    # Face the landing and keep records behind the glass. The carbon,
    # photo, lamp and physical action target use the same shelf.
    for s in (-1,1):
        for z in (7.562,8.991): a.item('bookcase',s*1.964,z,-s)
    a.item('workstation',.586,4.878,2)
    a.item('chair',.586,5.699,2)
    a.item('storage',-1.956,5.979,1)
    a.item('trays',1.974,5.482,-1)
    a.block(.791,3.55,2.56,.54,.96,label='counter')
    a.trim('folder',.993,3.36,2)
    a.station('five_visit_carbon',(.993,1.073,3.332),(.993,2.24),(.542,.27,.254))
    a.light(.946,3.068,2.688,.73,'ffe3a7')
    a.item('desk',3.567,9.499,2)
    a.trim('staff',3.567,9.514,2)
    a.item('chair',3.567,8.578,2)
    a.item('workstation',5.71,8.61,2)
    a.item('chair',5.68,9.41,2)
    a.item('shortseat',5.62,7.85,2)
    a.item('shortseat',6.09,7.85,2)
    a.item('scale',8.64,7.08,-1)
    a.item('cot',8.04,9.28,1)
    a.item('basin',2.694,7.11,1)
    a.picture('vaccination',9.016,8.16,-1,.78,1.17)
    a.picture('vaccination',8.37,6.011,2,.74,1.11)
    # Privacy in the nursing room, with an opaque return where the
    # partition meets the original north-facing window.
    a.trim('shade',9.14,9.953,2)
    a.trim('privacy',9.467,9.866,2,.506,1.128)
    a.item('recliner',10.06,8.83,2)
    a.item('basin',11.49,7.44,-1)
    a.item('bench',11.26,9.03,-1)
    a.item('pail',10.91,8.08)
    # Short seats and small play table mark the well-child bay. No queue
    # in the cross aisle between the stairs, archive and passenger lift.
    a.item('waiting',6.338,.534)
    a.item('waiting',8.539,.534)
    a.item('waiting',11.524,2.448,-1)
    a.item('scale',4.493,.571)
    a.item('plant',11.343,.472)
    a.trim('play',9.31,2.496,1)
    a.block(9.31,2.496,.943,.943,.51,label='play')
    for x,z in [(10.176,2.522),(9.156,3.332),(8.438,2.484)]:
        a.item('shortseat',x,z,1)
    a.sign('two',-6.79,1.846,2,1.921,1.261,1.735,'map')
    a.sign('south2',0,.977,2,3.26,.315,2.296)
    a.sign('north2',0,1.047,0,3.26,.315,2.296)
    # Two separate service plates are fitted above the 205 transom.
    a.sign('filewindow',.791,3.435,2,2.292,.364,2.256,'wall')
    a.sign('lift',-7.177,-.713,0,1.61,.255,2.26,'wall')
    a.picture('vaccination',9.12,.108,0,.78,1.17)
    a.picture('roster',6.322,.108,0,1.633,.817,1.721)
    a.picture('pennant',-2.447,4.874,-1,.76,1.14)
    a.item('waiting',-.983,-9.424)
    a.item('waiting',1.061,-9.424)
    a.item('plant',-2.607,-9.349)
    a.item('rack',2.628,-9.392)
    for x,z in [(-10.,-8),(-5.9,-8),(-7.,-3.33),(-7.,.45),(-10.,8),(-5.4,8),
                (6.,-8.),(10.,-8.),(6.,-2.),(10.,-2.),(8.,2.),(6.,8.),(10.53,8.),
                (-6.846,4.483),(8.361,4.976),(0.,-8.376),(0.,4.796),(0.,8.491)]:
        a.tube(x,z,0,'warm' if z>7 and x<0 else 'cool')
    for x,z,col in [(-9.8,-7.63,'e6f1ff'),(-6.,-7.28,'f9fbff'),(-6.62,-3.954,'edf4ff'),
                    (9.29,-7.92,'c1f4ff'),(-6.,8.,'ffdfa9'),(-10.24,8.12,'ffd5ae'),
                    (6.32,8.18,'ffe9c9'),(9.,-2.,'d3fcfb'),(7.6,3.21,'ffe8c1'),
                    (0.,-8.22,'cee7f3'),(0.,7.44,'ffe7ba'),(-6.37,.54,'e2f9eb')]:
        a.light(x,z,3.754,.62 if x==-6.62 else .53,col)
    return a


def ward_rooms(a):
    # Consecutive bed numbers, one small nursing unit. The wet bays use
    # the inner corners; head rails must sit on masonry, never across glass.
    for side in (-1,1):
        front,back=(11,'gym') if side<0 else (13,16)
        for direction,key in [(1,front),(-1,back)]:
            a.trim('shade',5.10*side,9.953*direction,2 if direction>0 else 0)
            a.room(WARD[key],8.548*side,direction*6.025,6.9,7.95,3 if key=='gym' else 0)
            # From down the corridor read a projecting, two-sided blade.
            # Face the jamb for the staff on duty or treatment hours.
            a.sign('bay'+str(key),4.621*side,4.318*direction,2 if direction>0 else 0,.744,.372,2.271,'blade')
            px,pz=4.991*side,3.917*direction
            a.sign('card'+str(key),px,pz,-side,.646,.485,1.546,'wall')
            a.rosters[WARD[key]]=(px,1.876,pz)
            # The full panel is parked on the wall, past the jamb. Do not
            # narrow the 1.74 m clear opening or add a fake door prompt.
            a.trim('slider',5.1*side,BAY*direction,-side,side*direction)
            a.block(4.939*side,(BAY+1.929)*direction,.104,1.818,2.119,label='slider')
        a.trim('privacy',5.449*side,9.866,2,.537,1.128)
        a.trim('privacy',9*side,9.866,2,1.497,.287 if side>0 else .629)
        a.room('卫生间',6.33*side,8.587,2.46,2.826,4)
        a.wall('z',7.174,*sorted((5.1*side,7.56*side)))
        a.wall('x',7.56*side,7.174,9.95,(8.413,1.441,'wc',side))
        a.restroom(5.536*side,9.109,side)
        a.item('basin',6.262*side,7.551)
        a.room('卫生间',6.43*side,-3.247,2.66,2.394,4)
        # The one beside the training suite is a public WC off the waiting
        # area. No need to enter a closed therapy room to reach the toilet.
        a.wall('z',-4.444,*sorted((5.1*side,7.76*side)))
        a.wall('x',7.76*side,-4.444,-2.05,*([(-3.17,1.407,'wc',1)] if side>0 else []))
        a.restroom(5.55*side,-3.673,side)
        a.item('basin',6.852*side,-2.392 if side>0 else -4.087,2 if side>0 else 0)

    # Two beds with room for an accompanying family member close to the
    # red chair. Pull the curtain just far enough to shade the window.
    a.bed(11,-11.901,3.262,1,-1)
    a.bed(12,-11.901,7.066,1,-1,False)
    a.trim('curtain',-10.191,5.298,0,3.174,1.319,-1)
    a.trim('privacy',-11.859,5.,1,1.497,.235)
    a.item('stool',-10.286,5.939)
    a.item('basin',-6.931,2.419)
    a.item('pail',-6.212,2.496)
    a.trim('belongings',-10.352,9.156,2,'fruit')
    a.picture('doctor',-8.296,2.156,0,.69,1.035)
    a.item('chair',-11.42,9.259,2)
    a.item('walker',-8.136,2.497)
    # Daylight from the side, all three feet on a common transfer aisle.
    for i,u in enumerate((6.96,8.981,11.002)):
        a.bed(13+i,u,2.156,0,-1,i!=1)
    for x,length in [(7.97,.703),(9.991,1.622)]:
        a.trim('curtain',x,3.966,1,2.258,length,1)
    a.trim('privacy',11.859,5.,-1,1.497,.458)
    a.item('chair',11.462,6.269,-1)
    a.item('basin',11.584,7.299,-1)
    a.item('pail',11.571,7.975)
    a.trim('belongings',10.937,9.365,2,'bag')
    a.item('waiting',9.128,9.452,2)
    a.picture('nonsmoking',6.413,7.069,2,.644,.966)
    # 18 faces across the aisle. Its pillow stays on +X: observation 06
    # borrows the surfaces of just this unrotated source bed.
    a.bed(16,7.022,-9.901,0,1)
    a.bed(17,10.864,-9.901,0,-1,False)
    a.bed(18,11.901,-3.251,-1,-1)
    a.trim('curtain',8.875,-8.212,1,3.274,2.301,1)
    a.trim('curtain',10.274,-4.734,0,3.191,1.347,1)
    a.item('stool',6.123,-8.575)
    a.item('chair',5.63,-7.304,1)
    a.trim('privacy',9.,-9.866,0,1.497,.681)
    a.item('chair',11.448,-5.592,1)
    a.trim('cardigan',11.448,-5.592,1)
    a.trim('belongings',9.198,-2.856,1,'shoes')
    a.picture('doctor',6.719,-4.549,2,.617,.926)


def therapy(a):
    # Flat training lane, with a through route and two real side bodies.
    # The walkable centre doubles as the clear approach to the far window.
    a.trim('bars',-8.966,-5.829,1)
    for z in (-6.31,-5.348):
        a.block(-8.966,z,3.568,.093,.982,label='handrail')
    a.item('ladder',-7.06,-9.819)
    a.item('plinth',-9.824,-8.727)
    a.item('stool',-9.137,-7.676)
    a.item('walker',-11.32,-7.571,-1)
    a.item('chair',-5.658,-9.111,-1)
    a.item('storage',-5.581,-7.498,-1)
    a.item('desk',-8.809,-2.487,2)
    a.item('chair',-8.863,-3.363)
    a.trim('staff',-8.809,-2.487,2)
    a.item('basin',-11.07,-2.419,2)
    a.item('pail',-11.647,-2.456)
    a.picture('rehab',-6.716,-4.559,2,.789,1.184,1.651)
    a.picture('pennant',-10.073,-2.159,2,.633,.95,1.731)
    a.trim('wheel',-11.904,-3.632,1)
    a.block(-11.787,-3.632,.261,.996,1.125,.916,label='wheel')


def inpatient():
    a=Level(3)
    a.stairs()
    # As at the mezzanine, +X is on the left when leaving the stairs.
    a.route('← '+WARD[16],NAVY,1.211,.451,1.51,(3.49,.451),(3.49,-BAY),(4.803,-BAY))
    a.route(WARD['gym']+' →',OCHRE,-1.211,.451,1.51,(-3.49,.451),(-3.49,-BAY),(-4.803,-BAY))
    for s,key in [(1,13),(-1,11)]:
        a.route(('← '+WARD[key]) if s>0 else (WARD[key]+' →'),JADE,s*1.211,1.553,1.51,
                (s*3.203,1.553),(s*3.203,BAY),(s*4.803,BAY))
    # A wide central cross-aisle connects a visitor recess and lift lobby
    # on the left to the two distinct utility rooms on the right. The
    # nursing desk looks down both ward corridors and into the stair mouth.
    for side in (-1,1):
        a.wall('x',5.1*side,-9.95,-2.05,
               a.gate(5.1*side,-BAY,-side,WARD['gym' if side<0 else 16]))
        a.wall('x',5.1*side,.85 if side<0 else 2.05,9.95,
               a.gate(5.1*side,BAY,-side,WARD[11 if side<0 else 13]))
        a.wall('z',2.05,*sorted((5.1*side,11.95*side)))
        a.wall('x',2.39*side,6.28,9.95)
    a.wall('z',-2.05,-11.95,-5.1,(-6.424,1.502,'wc',0))
    a.wall('z',-2.05,5.1,11.95)
    a.wall('z',6.28,-2.39,2.39,(-1.204,1.58,'treat',2))
    a.wall('z',-6.8,-2.458,-2.)
    a.wall('z',-6.8,2.,2.458)
    a.wall('x',-2.458,-9.95,-6.8,(-8.446,1.48,'duty',-1))
    a.wall('x',2.458,-9.95,-6.8)
    a.wall('x',7.76,-2.05,2.05,(-1.017,1.365,'soiled',-1),(1.017,1.365,'linen',-1))
    a.wall('z',0.,7.76,11.95)
    a.wall('z',-.85,-11.95,-9.96)
    a.room('污物间',9.88,-1.025,4.24,2.05,4)
    a.room('被服间',9.88,1.025,4.24,2.05,3)
    a.room('治疗室',0.,8.14,4.78,3.72,1)
    a.room('值班室',0.,-8.40,4.916,3.2,3)
    a.room('护士站',0.,4.39,4.78,3.78,0)
    a.room('家属等候',-7.53,0,4.86,4.10,3)
    # Dirty carts do not pass through treatment or the linen store.
    a.item('linen',9.627,1.685,2)
    a.item('linen',11.049,1.685,2)
    a.item('trolley',11.28,.526)
    a.item('mop',11.353,-1.512)
    a.item('basin',9.847,-1.694)
    a.item('pail',10.614,-1.724)
    a.item('pail',11.372,-.441)
    a.item('storage',-11.193,-1.688)
    a.item('trolley',-10.153,-1.62)
    a.item('bench',.079,9.557,2)
    a.item('basin',1.65,6.707)
    a.item('bottles',1.991,8.154,-1)
    a.item('trolley',-1.887,8.17,1)
    a.item('fridge',-1.701,9.424,2)
    a.item('desk',-1.049,-7.262,2)
    a.item('chair',-1.149,-8.132)
    a.item('exam',1.677,-8.374)
    a.item('storage',-.663,-9.62)
    a.trim('staff',-1.049,-7.263,2)
    a.trim('plug',.286,-6.906,2)
    a.trim('fire',2.572,-8.283,1)
    a.trim('station',0.,3.337,2)
    a.block(0.,3.337,2.97,.83,1.09,label='station')
    for s in (-1,1):
        a.block(s*1.22,4.137,.52,.79,1.08,label='station')
    a.item('chair',.195,4.355,2)
    a.item('trays',1.99,5.945,2)
    a.picture('shift',.981,6.17,2,1.62,.81,1.798)
    a.sign('nurse',0.,3.065,2,2.104,.346)
    a.sign('three',6.421,1.941,2,1.943,1.276,1.738,'map')
    # The blade faces the arriving family; the same name is on the wall
    # and on the old faceplate. Keep the physical keys in their own frame.
    a.picture('lineup',-4.991,2.17,1,1.706,.853,1.688)
    a.item('redchair',-4.522,2.567,1)
    a.trim('relay',-4.946,1.716,1)
    a.sign('visiting',-4.981,2.171,1,1.737,.274,2.305,'wall')
    a.sign('visiting',-4.065,.835,2,1.686,.278,2.301,'blade')
    a.station('five_visit_relay',(-4.841,1.017,1.716),(-3.691,1.716),(.262,.451,.861))
    a.sign('lift_back',-7.575,1.939,2,1.61,.255,2.26,'wall')
    a.sign('hush',-7.542,1.94,2,.831,.831,1.64,'wall')
    a.sign('south3',0,.985,2,3.21,.304,2.29)
    a.sign('north3',0,1.054,0,3.21,.304,2.29)
    a.item('waiting',-7.561,1.556,2)
    a.item('rack',-9.17,-1.675)
    a.picture('pennant',-8.394,-1.941,0,.7,1.05,1.693)
    a.item('waiting',3.749,-9.456)
    a.item('plant',4.651,-8.838)
    a.item('waiting',-3.749,9.456,2)
    a.item('plant',-4.651,8.838)
    a.picture('nonsmoking',-2.506,7.635,-1,.72,1.08)
    a.item('rack',6.068,-1.688)
    a.item('trolley',6.47,1.611,2)
    ward_rooms(a)
    therapy(a)
    for x,z in [(-1,1),(1,1),(-1,-1),(1,-1)]:
        late=x>0 and z<0
        a.tube(7.46*x,5.04*z)
        a.tube(9.99*x,7.02*z,1,'weak' if late else 'warm' if x<0 else 'cool')
        a.light(8.12*x,5.07*z,4.65,.29 if late else .57,'ffebc6' if z>0 else 'c4e8df')
        a.light(10.13*x,7.03*z,2.982,.11 if late else .29,'ffe4b7')
    for x,z in [(0.,3.71),(0.,8.),(0.,-8.39),(9.65,1.02),(9.65,-1.02),
                (6.428,.09),(-7.745,.048),(-3.825,1.922),(3.565,-8.093)]:
        a.tube(x,z,0,'warm' if z>=0 else 'cool')
    a.light(0.,3.671,4.127,.87,'fff1d7')
    a.light(-4.01,1.86,2.56,.7,'ffd69f')
    a.light(-7.353,.053,3.64,.51,'e4eeff')
    a.light(6.07,.01,3.12,.54,'eff4ff')
    a.light(0.,-8.131,3.124,.46,'efe9db')
    a.light(0.,8.199,3.139,.49)
    return a


def drawing():
    return [outpatient(),diagnostics(),inpatient()]


if __name__=='__main__':
    import sys
    Path(sys.argv[1]).write_text(json.dumps([vars(a) for a in drawing()],ensure_ascii=False),encoding='utf8')

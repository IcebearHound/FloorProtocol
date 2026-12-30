"""B01 / 槐荫社区医院. One measured drawing for the linings, joinery, wayfinding
maps, fixed bodies and the walkable polygons. Local metres looking in from the
north road. A quarter-turn of +1 faces +X. All heights relative to finished floor.
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2]/'Build/floor-protocol/assets/clinic_2013'
KEYS = ['outpatient', 'diagnostics', 'inpatient']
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
        self.stations = {}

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

    def upper(self):
        for side in (-1,1):
            opening = (.55,2.8,'',0) if side<0 else (0,6.,'',0)
            halls = [opening] if side<0 or self.index==2 else []
            self.wall('x',4*side,-9.95,9.95,(-5,2,'-',0),(5,2,'-',0),*halls)
        self.shaft()
        self.room('楼梯',0,-4.5,3.1,7.65,4)
        for z in (-9.,3.6,7.9): self.tube(0,z)
        self.light(0,-9.,3.42,.48)
        self.light(0,4.,4.65,.53)
        self.light(0,7.9,3.29,.41,'ffe8c7')
        self.trim('rail_notice',0,-8.05,0,self.index+1)
        self.sign('exit',0,.172,0,1.16,.24)

    def restroom(self, x,z,q):
        self.item('toilet',x,z,q)
        self.trim('accessible',x,z,q)


def outpatient():
    a=Level(1)
    # Original pressure and service doors, body pivots and side passages
    # remain authoritative. Include their outlines in charts / navigation.
    for s in (-1,1):
        a.wall('x',2*s,-9.95,1.97,(-5,1.26,'-',0),(1,1.26,'-',0),retained=True)
        a.wall('z',1.97,2 if s==1 else -11.95,11.95 if s==1 else -2,
               (8.7*s,2.30,'-',0),retained=True)
    a.shaft()
    a.wall('z',-.85,-11.95,-8.15)
    a.wall('z',-.85,-5.85,-2.)
    a.wall('x',-5.85,-9.95,-.85,(-6.5,1.63,'103',-1),(-2.13,1.41,'101',-1))
    a.wall('x',-8.15,-9.95,-.85,(-8.49,1.4,'clean',1),(-5.73,1.48,'wc',1),(-2.13,1.41,'102',1))
    for p,q in [(-11.95,-8.15),(-5.85,-2.)]: a.wall('z',-4.43,p,q)
    a.wall('z',-7.15,-11.95,-8.15)
    a.wall('z',-3.10,2.,11.95,(3.62,1.82,'105',0))
    a.wall('x',8.36,-9.95,-3.10,(-7.94,1.54,'prep',-1),(-4.67,1.48,'dirty',-1))
    a.wall('z',-6.35,8.36,11.95)
    a.wall('x',8.10,-3.1,-.31)
    a.wall('z',-.31,8.10,11.95,(10.3,2.1,'104',0))
    for label,x,z,w,d,k in [
        ('全科一',-3.93,-2.64,3.85,3.58,0),('全科二',-10.08,-2.64,3.85,3.58,0),
        ('注射换药',-3.93,-7.2,3.85,5.57,0),('卫生间',-10.08,-5.79,3.85,2.72,4),
        ('保洁',-10.08,-8.56,3.85,2.8,4),('抢救室',10.05,-1.71,3.9,2.79,2),
        ('输液厅',5.18,-6.55,6.36,6.9,1),('配液',10.18,-8.16,3.64,3.65,3),
        ('污洗',10.18,-4.73,3.64,3.25,4),('留观 06',6.18,-1.8,3.84,2.46,2),
        ('挂号收费',-7,5,3.18,2,0),('物资核验',6,3.68,3.06,2.59,3),
        ('内线',3.03,2.98,2.,1.81,1),('西药房',10.74,7.24,2.51,3.11,0),
        ('候诊',-10.74,6.7,1.96,5.09,1),
        ('楼梯',0,-4.5,3.1,7.65,4)]: a.room(label,x,z,w,d,k)
    # Live desks, queue positions, call station and the cot's day-three rig.
    for x,z,w,d in [(-7,5,2.46,1.64),(-7,3.76,.86,.99),(6,4,2.46,1.64),
                    (11.24,7.15,1.,.85),(6.55,-1.515,2.15,1.21),(6.05,1.62,.55,.42),
                    (4.69,2.82,.56,.64),(3.8,7.2,.48,.48)]:
        a.block(x,z,w,d,1.05,retained=True,label='live')
    # Triage and queue. No new furniture within the actual gurney track.
    a.trim('entrance',0,10.,0)
    a.trim('skirt',-7,5.82,0,'register')
    a.trim('skirt',6,4.82,0,'transfer')
    a.station('five_medical_table',(5.35,1.2,4.53),(4.6,5.63),(.61,.36,.44))
    a.station('five_medical_nurse',(5.27,1.2,3.42),(4.19,3.91),(.66,.46,.48))
    # Room to turn the chair and a continuous 2.35 m cross-aisle to the ward.
    a.trim('call_box',2.915,2.084,0)
    a.block(2.915,2.595,1.24,1.11,1.048,label='extension')
    a.station('five_medical_phone',(2.915,1.163,2.847),(2.915,4.03),(.579,.34,.491))
    a.trim('dispensary',11.89,7.15,-1)
    a.trim('counter',10.009,7.15,-1)
    a.block(10.009,7.15,.83,2.389,1.048,label='pharmacy')
    a.block(11.14,5.974,1.46,.092,2.47,label='return')
    a.station('hospital_pharmacy',(9.58,1.217,7.15),(8.443,7.15),(.259,.524,1.376))
    a.trim('queue',-.04,3.13,0)
    a.light(2.93,2.95,1.45,.393,'ffdda6',1.673)
    a.sign('register',-7.,5.63,0,2.33,.345)
    a.sign('transfer',6.06,4.94,0,2.23,.345)
    a.sign('pharmacy',9.693,7.15,-1,2.29,.345)
    a.sign('gp',-8.70,2.095,0,2.12,.28,2.31,'wall')
    a.sign('care',8.72,4.94,0,2.12,.314)
    a.sign('stair',0,.413,0,2.16,.31)
    a.sign('one',-7.,-.55,0,2.12,.3)
    a.sign('exit',0,9.78,2,1.25,.244)
    a.sign('wards',-11.87,4.22,1,1.662,1.194,1.655,'map')
    a.sign('hours',-10.86,2.086,0,1.65,1.01,1.69,'map')
    a.sign('index',-3.64,4.63,0,1.79,1.17,1.38,'plinth')
    a.block(-3.64,4.63,1.835,.435,1.99,label='kiosk')
    a.picture('pennant',6.771,2.09,0,.746,1.119,1.668)
    a.picture('doctor',-11.87,8.46,1,.86,1.29,1.58)
    a.picture('nonsmoking',11.87,3.65,-1,.74,1.11,1.67)
    a.picture('doctor',-4.29,-.764,0,.62,.93)
    a.picture('roster',-8.038,-3.889,1,1.71,.855,1.692)
    a.trim('clipboard',7.668,-2.983,0)
    a.trim('fire',-5.336,-.736,0)
    a.trim('plug',-5.747,-3.384,1)
    a.trim('plug',-2.109,-6.94,-1)
    a.item('waiting',-4.4,2.535)
    for z in (6.11,8.36): a.item('waiting',-11.47,z,1)
    a.item('waiting',11.47,4.44,-1)
    a.item('plant',-10.56,9.35)
    a.item('plant',10.94,2.96)
    a.item('rack',-10.85,2.5)
    a.item('rack',10.43,9.49,2)
    # Two consultation rooms, different fits (examination / chronic care).
    a.item('workstation',-3.46,-3.05)
    a.item('chair',-3.31,-3.87)
    a.item('stool',-3.78,-2.34)
    a.item('basin',-2.37,-1.49,-1)
    a.item('storage',-5.02,-4.087)
    a.picture('radiograph',-2.12,-3.06,-1,.86,.86)
    a.item('workstation',-10.36,-3.08)
    a.item('chair',-10.29,-3.88)
    a.item('stool',-10.56,-2.36)
    a.item('scale',-11.49,-1.83,1)
    a.item('basin',-8.98,-4.06)
    a.picture('doctor',-11.88,-3.17,1,.69,1.035)
    a.item('exam',-2.82,-7.64)
    a.item('trolley',-4.26,-9.4)
    a.item('screen',-4.8,-7.8)
    a.item('basin',-4.78,-4.81,2)
    a.item('pail',-5.43,-4.84)
    a.item('bottles',-5.5,-8.91,1)
    a.restroom(-11.53,-5.33,1)
    a.item('basin',-9.51,-6.79)
    a.item('mop',-10.86,-8.77)
    a.item('storage',-9.73,-9.54)
    a.item('pail',-11.34,-7.61)
    # Clean preparation at the far end, soiled return nearer the emergency bay.
    for i in range(4):
        x=2.797+1.277*i
        a.item('recliner',x,-8.65)
        a.item('drip',x+.604,-8.18)
        a.trim('chair_number',x,-9.74,0,i+1)
    a.item('waiting',5.71,-3.62,2)
    a.item('trolley',2.585,-6.65,1)
    a.item('basin',7.14,-3.48,2)
    a.picture('nonsmoking',5.75,-3.224,2,.67,1.005)
    a.item('bench',10.09,-9.51)
    a.item('icebox',11.43,-8.61,-1)
    a.item('bottles',9.3,-6.69,2)
    a.item('basin',11.56,-7.28,-1)
    a.item('basin',11.55,-4.54,-1)
    a.item('bench',9.99,-5.88)
    a.item('pail',11.36,-5.7)
    a.item('pail',11.36,-3.91)
    a.item('rescue',10.44,-2.365,1)
    a.item('crash',8.69,-1.2,1)
    a.item('lampstand',11.52,-1.09,2)
    a.trim('gas',10.44,-3.006,0,0)
    a.trim('vitals',8.96,-2.998,0)
    a.trim('bay06',2.106,-1.32,1)
    for x,z,q in [(-7.,-6.,1),(-7.,-1.65,1),(-10.,-2.7,0),(-3.74,-2.44,0),
                   (-3.55,-7.65,1),(-10.,-5.7,0),(-10.,-8.23,0),(5.,-6.08,0),
                   (5.,-8.43,0),(10.12,-8.,0),(10.12,-4.76,0),(10.,-1.39,0),
                   (3.83,-1.38,0),(-8.65,3.88,1),(-5.24,4.55,0),(-4.04,7.53,0),
                   (-9.43,7.75,1),(10.63,7.19,1),(9.71,3.72,1),(-.02,6.91,0),
                   (-.02,1.42,0),(4.04,6.26,0)]:
        a.tube(x,z,q,'weak' if (x,z) in [(-10.,-8.23),(3.83,-1.38)] else 'cool')
    for x,z,r in [(-7,-2,3.91),(-3.64,-7.5,3.5),(5,-7.6,4.24),(10,-1.7,2.62),
                  (-10,-5.99,2.71),(-.2,6.92,4.52),(-9.49,7.61,3.48),(9.68,7.49,3.62)]:
        a.light(x,z,r,.52)
    return a


def diagnostics():
    a=Level(2)
    a.upper()
    a.wall('z',-6.11,-11.95,-4.,(-5.64,1.57,'206',0),(-9.64,1.48,'labglass',0,1.,2.02))
    a.wall('z',-3.83,-11.95,-4.,(-10.93,1.37,'205',2),(-7.45,2.97,'draw',2,.88,2.08))
    a.wall('z',-.85,-11.95,-4.)
    a.wall('z',1.95,-11.95,-4.)
    a.wall('x',-9.35,1.95,4.36,(3.17,1.42,'wc',1))
    a.wall('z',4.36,-11.95,-9.35)
    a.wall('z',6.11,-11.95,-4.,(-9.86,1.62,'202',2),(-5.48,1.46,'201',2))
    a.wall('x',-8.,6.11,9.95)
    a.wall('z',-6.11,4.,11.95,(6.64,1.62,'207',0))
    a.wall('z',-3.83,4.,11.95,(5.63,1.57,'208',2))
    a.wall('z',0.,4.,11.95)
    a.wall('z',3.83,4.,11.95,(5.54,1.57,'204',0),(8.95,2.48,'archive',0,.96,2.03))
    a.wall('z',6.11,4.,11.95,(6.26,1.71,'203',2),(10.48,1.33,'nursery',2))
    a.wall('x',9.14,6.11,9.95)
    for label,x,z,w,d,k in [
        ('采血',-8,-2.34,8.,2.98,1),('检验科',-8,-8.06,8.,3.89,1),
        ('卫生间',-10.68,3.16,2.65,2.41,4),('候诊',-6.68,4.02,5.35,4.14,3),
        ('中医科',-6.,8.06,4.,3.89,0),('针灸理疗',-10.,8.06,4.,3.89,0),
        ('超声检查',8.,-8.06,8.,3.89,1),('心电图',8.,-1.92,8.,3.83,1),
        ('健康档案',8.,1.92,8.,3.83,3),('妇幼保健',6.57,8.06,5.14,3.89,0),
        ('母婴室',10.57,8.06,2.86,3.89,0),('候检',0.,6.,6.67,5.81,3)]:
        a.room(label,x,z,w,d,k)
    # Two-height counter: public seating outside, sharps bin & cold store
    # behind the pass-through. Specimen transfer visible across the corridor.
    for x in (-8.13,-6.75):
        a.item('stool',x,-4.48)
        a.item('chair',x,-3.09,2)
    a.block(-7.45,-3.83,3.12,.68,.88,label='phlebotomy')
    a.item('trolley',-10.69,-1.48,2)
    a.item('pail',-9.76,-1.29)
    a.item('basin',-8.8,-1.23,2)
    a.item('bench',-6.49,-1.29,2)
    a.item('fridge',-4.66,-1.42,2)
    a.item('bottles',-4.38,-2.89,-1)
    a.item('storage',-4.38,-8.76,-1)
    a.item('bench',-6.65,-9.49)
    a.item('bench',-8.14,-9.49)
    a.trim('lab',-7.91,-9.48,0)
    a.trim('sharps',-6.51,-1.321,2)
    a.item('workstation',-11.14,-8.1,1)
    a.item('chair',-10.3,-8.06,-1)
    a.item('icebox',-9.91,-9.46)
    a.item('basin',-8.04,-6.49,2)
    a.sign('bio',-7.89,-6.018,0,1.09,.39,1.65,'wall')
    a.picture('nonsmoking',-6.01,-.756,0,.69,1.035)
    a.trim('fire',3.878,-7.659,-1)
    a.trim('plug',-4.095,9.213,-1)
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
    a.picture('botany',-4.14,8.02,-1,.81,1.215)
    a.item('exam',-11.14,8.37,2)
    a.item('lamp',-10.23,8.64,2)
    a.item('stool',-10.25,7.91)
    a.item('trolley',-8.63,9.21,-1)
    a.item('storage',-8.4,7.12,-1)
    a.picture('botany',-8.115,8.68,-1,.66,.99)
    a.item('waiting',-6.45,2.43)
    a.picture('pennant',-6.43,2.075,0,.73,1.095)
    a.item('plant',-8.66,2.58)
    a.restroom(-11.53,3.11,1)
    a.item('basin',-10.23,2.34)
    # The cooler is locked on the staff side; the survey room has its own door.
    for x in (5.02,6.33,7.64,8.95): a.item('bookcase',x,.356)
    a.item('workstation',8.79,2.55)
    a.item('chair',8.79,1.75)
    a.item('bottles',11.48,2.62,-1)
    a.item('trays',6.96,3.47,2)
    a.block(8.95,3.83,2.53,.53,.96,label='counter')
    a.trim('folder',8.365,4.02,0)
    a.station('five_visit_carbon',(8.365,1.052,4.048),(8.36,5.127),(.542,.27,.254))
    a.item('workstation',5.71,8.61,2)
    a.item('chair',5.68,9.41,2)
    a.item('shortseat',5.62,7.85,2)
    a.item('shortseat',6.09,7.85,2)
    a.item('scale',8.64,7.08,-1)
    a.item('cot',8.04,9.28,1)
    a.item('basin',4.46,7.11,1)
    a.picture('vaccination',9.016,8.16,-1,.78,1.17)
    a.picture('vaccination',8.37,6.011,2,.74,1.11)
    a.item('recliner',10.06,8.83,2)
    a.item('basin',11.49,7.44,-1)
    a.item('bench',11.26,9.03,-1)
    a.item('pail',10.91,8.08)
    # Landing: a directory at eye level before either junction; stairs clear.
    a.sign('two',3.886,.12,-1,1.91,1.24,1.668,'map')
    a.sign('south2',0,1.79,2,3.28,.328)
    a.sign('north2',0,1.85,0,3.28,.328)
    a.sign('sample',-7.43,-3.938,2,2.47,.25,2.282,'wall')
    a.sign('filewindow',8.95,3.937,0,2.012,.268,2.282,'wall')
    a.sign('lift',-7.11,-.713,0,1.61,.255,2.26,'wall')
    for side in (-1,1):
        a.item('waiting',3.435*side,7.526,-side)
        a.item('waiting',3.516*side,-2.11,-side)
        a.tube(7.1*side,-4.97)
        a.tube(7.1*side,4.93)
        a.light(6.3*side,-4.99,4.09,.49)
        a.light(6.7*side,5.04,3.75,.5)
    for x,z in [(-10.,-8),(-6.,-8),(-7.,-2.64),(-7.,.45),(-10.,8),(-6.,8),
                (6.,-8.),(10.,-8.),(6.,-2.),(10.,-2.),(8.,2.),(6.,8.),(10.53,8.)]:
        a.tube(x,z,0,'warm' if z>7 and x<0 else 'cool')
    for x,z,col in [(-8.,-8.03,'d7fffe'),(9.29,-7.92,'c1f4ff'),(-6.,8.,'ffdfa9'),
                    (-10.24,8.12,'ffd5ae'),(6.32,8.18,'ffe9c9'),(9.,-2.,'d3fcfb')]:
        a.light(x,z,3.49,.46,col)
    return a


def inpatient():
    a=Level(3)
    a.upper()
    a.wall('z',-3.5,-11.95,-4.)
    a.wall('z',-.85,-11.95,-4.,(-5.33,1.46,'linen',0),(-8.61,1.42,'soiled',0))
    a.wall('x',-7.12,-3.5,-.85)
    a.wall('z',1.95,-11.95,-4.)
    for z in (-3.,3.): a.wall('z',z,4.,11.95)
    a.wall('x',7.58,-3.,3.,(-1.62,1.4,'treat',-1),(1.62,1.4,'duty',-1))
    a.wall('z',0.,7.58,11.95)
    a.room('污物间',-9.56,-2.18,4.88,2.65,4)
    a.room('被服',-5.56,-2.18,3.12,2.65,3)
    a.room('治疗室',9.79,-1.5,4.42,3.,1)
    a.room('值班室',9.79,1.5,4.42,3.,3)
    a.room('护士站',5.79,0,3.58,6.,0)
    a.room('探视等候',.02,6.55,6.98,5.05,3)
    a.item('linen',-4.94,-3.119)
    a.item('linen',-6.36,-3.119)
    a.item('mop',-10.88,-2.61)
    a.item('basin',-8.52,-3.14)
    a.item('pail',-9.51,-2.96)
    a.item('pail',-10.24,-2.76)
    a.item('bench',10.77,-.431,2)
    a.item('basin',9.25,-.39,2)
    a.item('bottles',9.41,-2.647)
    a.item('trolley',10.68,-2.54)
    a.item('fridge',11.43,-1.97,-1)
    a.item('desk',10.49,.481)
    a.item('chair',10.53,1.27,2)
    a.item('exam',9.85,2.36,1)
    a.item('storage',8.39,.363)
    a.trim('staff',10.36,.5,0)
    # A single open work island explicitly looking *across* the stairs.
    a.trim('station',4.89,0,-1)
    a.block(4.89,0,.83,2.97,1.09,label='station')
    for s in (-1,1):
        a.block(5.69,s*1.22,.79,.52,1.08,label='station')
    a.item('chair',5.91,.22,-1)
    a.trim('fire',3.878,8.848,-1)
    a.item('trays',7.24,.05,-1)
    a.picture('shift',7.459,.013,-1,1.62,.81,1.798)
    a.sign('nurse',4.61,0,-1,2.404,.331)
    a.sign('three',-3.89,-2.347,1,1.86,1.21,1.65,'map')
    a.picture('lineup',-3.89,2.99,1,1.706,.853,1.688)
    a.item('redchair',-3.421,3.387,1)
    a.trim('relay',-3.845,2.536,1)
    a.sign('visiting',-3.88,2.991,1,1.74,.268,2.305,'wall')
    a.station('five_visit_relay',(-3.74,1.017,2.536),(-2.59,2.536),(.262,.451,.861))
    a.sign('lift_back',-6.728,1.846,2,1.61,.255,2.26,'wall')
    a.sign('quiet',-6.04,1.84,2,1.59,.44,1.58,'wall')
    a.sign('south3',0,1.79,2,2.921,.326)
    a.sign('north3',0,1.85,0,2.921,.326)
    for side in (-1,1):
        a.item('waiting',side*3.398,7.571,-side)
        a.item('plant',side*3.317,8.91)
        a.tube(side*3.24,5.,1)
        a.tube(side*3.21,-5.,1)
        a.light(3.12*side,5.,3.95,.43,'fff1cd')
        a.light(3.12*side,-5.,3.96,.4,'c3e3da')
    # Ward plumbing sits back to back on each facade; the entry sees
    # the beds first. Bed roots are movable source furniture (Bay Six).
    for wing,direction,room,number in [(-1,1,301,11),(1,1,302,13),(-1,-1,303,15),(1,-1,304,17)]:
        x,z=wing,direction
        edge=3. if x>0 else (3.5 if z<0 else 1.95)
        side=-x
        a.room(str(room)+' 病房',8*x,z*(edge+10)*.5,8,10-edge,0 if z>0 else 1)
        a.room('卫',5.35*x,8.49*z,2.7,3.02,4)
        a.wall('z',6.99*z,*sorted([4*x,6.70*x]))
        a.wall('x',6.7*x,*sorted([6.99*z,9.95*z]),(8.086*z,1.42,'wc',x))
        a.restroom(4.47*x,8.939*z,x)
        a.item('basin',4.986*x,7.36*z,0 if z>0 else 2)
        a.trim('shade',4.998*x,9.766*z,0 if z<0 else 2)
        # Beds face across the front wards but toward the rear garden
        # in 303/304. All eight call panels land on masonry, not in the glass.
        if z>0:
            for i,dist in enumerate((3.291 if x<0 else 3.755,7.066)):
                a.beds.append((x*10.49,dist,number+i,0 if x>0 else 2))
                a.block(x*10.49,dist,2.15,1.119,1.,retained=True,label='bed')
                a.item('locker',11.435*x,dist+.864,side)
                a.trim('gas',11.901*x,3.606 if x>0 and i==0 else dist,side,number+i)
                a.item('drip',x*9.42,dist+.838,side)
            a.trim('curtain',10.191*x,5.674,0,3.174,1.163 if x<0 else 1.689,x)
            a.item('stool',8.866*x,4.38)
            a.item('basin',6.92*x,edge+.357,0)
            a.item('pail',6.289*x,edge+.382)
            a.trim('belongings',10.352*x,9.156,2,room)
            a.picture('doctor' if x<0 else 'nonsmoking',8.196*x,edge+.106,0,.69,1.035)
        else:
            for i,dist in enumerate((7.053,10.376)):
                a.beds.append((x*dist,-edge-1.362,number+i,-1))
                a.block(x*dist,-edge-1.362,1.119,2.15,1.,retained=True,label='bed')
                a.item('locker',x*(dist+.865),-edge-.486,2)
                a.trim('gas',x*dist,-edge-.101,2,number+i)
                a.item('drip',x*(dist+.822),-edge-2.204,2)
            a.trim('curtain',8.677*x,-edge-1.786,1,3.274,2.67 if x>0 else 1.36,-1)
            a.item('stool',11.35*x,-edge-1.34)
            a.item('basin',5.127*x,-edge-.355,2)
            a.item('pail',5.722*x,-edge-.344)
            a.trim('belongings',10.356*x,-9.071,0,room)
            a.item('plant',11.363*x,-8.473)
        a.item('waiting',8.393*x,9.443*z,2 if z>0 else 0)
        a.trim('bedlist',5.468*x,6.88*z,2 if z>0 else 0,room)
        a.tube(7.46*x,5.04*z)
        a.tube(9.99*x,7.02*z,1,'warm' if room==301 else 'weak' if room==304 else 'cool')
        a.light(8.12*x,5.07*z,4.65,.57 if room!=304 else .29,'ffebc6' if z>0 else 'c4e8df')
        a.light(10.13*x,7.03*z,2.982,.29 if room!=304 else .11,'ffe4b7')
    for x,z in [(5.,0.),(9.75,1.5),(9.75,-1.5),(-6.,-2.28),(-9.34,-2.12),(-6.6,.6)]:
        a.tube(x,z,1 if x==5. else 0,'warm' if z>=0 else 'cool')
    a.light(4.96,.04,4.127,.88,'fff1d7')
    a.light(-3.12,2.9,2.561,.65,'ffdaa6')
    a.light(-6.74,.48,3.648,.52,'d1efec')
    a.light(9.74,-1.52,3.192,.48)
    return a


def drawing():
    return [outpatient(),diagnostics(),inpatient()]


if __name__=='__main__':
    import sys
    Path(sys.argv[1]).write_text(json.dumps([vars(a) for a in drawing()],ensure_ascii=False),encoding='utf8')

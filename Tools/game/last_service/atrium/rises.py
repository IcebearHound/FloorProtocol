"""True split landings and continuous stacked cores. All plans use one survey."""
from math import atan2, cos, pi, hypot
from shop import at, box, panel, paving, grid, rod, cable, press, line, O, BOTH, Q
from drawing import SPIRALS, LIFTS, H, RISE
from fabric import shade, floor_uv
from plates import benchmark, sign, datum, safety

from egress import LIMITS
from haul import installation, label as fleet
RUN=3.48
HALF=RISE*.5
MID=2.8
LIP=MID+RUN
LANE=1.484
PITCH=atan2(HALF,RUN)
RAIL_OFFSET=1.23
# The curved returns on check_flight end 194 and 196 mm past the landings.
RAIL_SPAN=RUN+.4
# East lane downwards (local -Z), west lane coming back. E is turned
# through 180 degrees as the equipment corridor lies north of this well.


def slab(dwg,p,w,d,finish='Terrazzo',tone='c1bbb1',h=.241):
    with at(p):
        box('Shuttered','838488',(0,-h*.5-.004,0),(w,h,d),floor_uv('Shuttered',w,d))
        paving(finish,shade(tone,w,d,.311),O,(w,d),floor_uv(finish,w,d),(11,9))
        dwg.solid((0,-h*.5,0),(w,h,d),'landing')


def roof(dwg,w,d):
    grid('Shuttered',shade('bab9b7',w,d,.386),(9,12),
         lambda u,v:((u-.5)*w,H,v*d),floor_uv('Shuttered',w,d),reverse=True)
    dwg.solid((0,H+.117,d*.5),(w,.234,d),'soffit')
    for i in range(1,4):
        box('Shuttered','96938e',(0,H-.074,i*d/4),(w,.158,.27))


def block(dwg,x,z,width):
    # A glazed balustrade guards the unused side of the very first and last landings.
    with at((x,0,z)):
        for i in range(4):
            u=(i/3-.5)*(width-.072)
            box('Alloy','3b4351',(u,.508,0),(.049,1.016,.065))
            box('Steel','bbbcc2',(u,.032,0),(.117,.064,.136))
            if i<3:
                w=(width-.072)/3
                panel('Glass','ffffff',(u+w*.5,.524,0),(w-.018,.846))
        box('Powder','313b4e',(0,.137,0),(width,.046,.075))
        box('Brass','b57d38',(0,.911,0),(width,.019,.079))
        rod('Steel','dad6cd',(-width/2,1.019,0),(width/2,1.019,0),.043,10,True)
        dwg.solid((0,.51,0),(width,1.044,.101),'rail')


def flight(dwg):
    # Die and collider have identical end points. No stacked invisible floors.
    dwg.piece('check_flight',O,Q,(1.,1.,1.207))
    depth=.191
    with at((0,-HALF*.5,-RUN*.5),(-PITCH,0,0)):
        dwg.solid((0,-depth*.5,0),(2.717,depth,hypot(HALF,RUN)+.035),'flight')
    # Pitch the long faces only. A rotated box projects 457 mm onto the
    # lower landing and leaves a hook above the feet. The vertical ends
    # follow the returns at 1.12 m above the head and 1.00 m above the toe.
    for x in (-RAIL_OFFSET,RAIL_OFFSET):
        dwg.solid((x,.45-HALF*.5,-RUN*.5),(.115,1.22,RAIL_SPAN),'rail',rise=HALF+.12)
    for i in (0,3,6,9):
        with at((0,-.175*(i+.5),-.29*(i+.5))):
            for s in BOTH:
                box('Steel','6a6d73',(1.21*s,.151,0),(.069,.066,.077))
                if i==0: panel('Dial','ffd48a',(1.21*s,.153,.042),(.037,.023))


def land(dwg):
    slab(dwg,(0,0,(LIP+9)*.5),6,9-LIP)
    for color,z,width in [('493f43',LIP+.128,.207),('c79549',LIP+.197,.026),('fcfbef',LIP+.258,.021)]:
        paving('Powder',color,(0,.004+(z-LIP)*.006,z),(5.784,width))
    for s in BOTH:
        for i in range(2):
            for j in range(12):
                x=s*(.41+.182*j)
                paving('Alloy','b9a997',(x,.006,LIP+.411+.077*i),(.093,.042))


def middle(dwg):
    slab(dwg,(0,-HALF,MID*.5),6,MID)
    for s in BOTH:
        with at((s*LANE,0,LIP) if s>0 else (-LANE,-HALF,MID),(0,0 if s>0 else pi,0)):
            flight(dwg)
    # Closed stringer between the runs, including the large triangular headroom void.
    # The collision guard on each individual flight by itself would not close the
    # 2.1 m slot where a player can step between returning flights at full speed.
    # Close the notch between the two inner returns flush with their ends.
    dwg.solid((0,-HALF+.358,(LIP+MID)/2),(2*(LANE-RAIL_OFFSET),RISE+1.165,RAIL_SPAN),'divider')
    for x in [-.125,.125]:
        box('Alloy','3e4453',(x,-HALF,(LIP+MID)/2),(.08,RISE,.128))
    for j in range(7):
        z=MID+.247+j*.495
        high=-HALF+(z-MID)*HALF/RUN
        low=-RISE-high
        box('Alloy','3f4751',(0,-HALF,z),(.047,abs(high-low)+.196,.041))
    for s in BOTH:
        line('Steel','727582',(0,-HALF+.08*s,MID+.042),(0,-HALF+2.15*s,LIP-.033),.071,.079)
    dwg.piece('check_bulkhead',(0,.598,.12))
    dwg.lamp((0,.313,.728),'ffefd7',1.07,4.48,'landing')
    dwg.piece('check_riser',(2.358,-HALF,.135),scale=(1.,.889,1.))
    dwg.solid((2.358,-.001,.284),(.62,4.2,.412),'rail')
    # Relief panel and three real valve wheels on the A/W half-landing are wired by
    # the anomaly controller. Their brackets are here even on an ordinary descent.
    for h in (-1.717,-.103):
        box('Alloy','52565f',(0,h,.133),(1.552,.063,.052))
    for side in BOTH:
        box('Alloy','2e3442',(side*2.70,-1.686,.129),(.019,.77,.032))


def spandrel(width,depth=RISE-H):
    box('Shuttered','aaa497',(0,-depth*.5,0),(width,depth+.004,.198),floor_uv('Shuttered',width,depth))
    for s in BOTH:
        box('Powder','343b48',(0,-.126,.107*s),(width,.062,.027))


def stairs(dwg,r):
    top,bottom=LIMITS[r.title]
    tag=r.title.split(' ')[0]
    if r.title=='E 检修梯':
        pos=(r.x,0,r.b);yaw=pi
    else:
        pos=(r.x,0,r.t);yaw=0
    with at(pos,(0,yaw,0)):
        dwg.flag('stair_'+tag,O,first=top,last=bottom)
        land(dwg)
        if dwg.depth==top:
            roof(dwg,6,9)
            block(dwg,-1.49,LIP+.08,2.798)
        if dwg.depth==bottom:
            # Screen the underside of the descending run without putting a
            # slab between floors. Ward doors and the 07-B inlet stay open.
            with at((1.486,0,LIP-.047)):
                box('Shuttered','88898f',(0,.968,0),(2.808,1.935,.114))
                box('Alloy','434954',(0,1.927,0),(2.809,.093,.16))
                box('Alloy','47494d',(0,.217,.073),(2.682,.115,.067))
                for i in range(5):
                    panel('Powder','565961',(0,.555+i*.056,.063),(1.146,.033))
                dwg.solid((0,.996,0),(2.854,1.992,.151),'blank')
        else:
            middle(dwg)
            if dwg.depth==1 and tag in ('A','W'):
                dwg.solid((0,-HALF+1.246,.227),(1.481,2.492,.346),'valves')
            # Complete the slab edge between the top of one storey and the next.
            # C/D share a wall, so draw it only on the C side.
            for x in BOTH:
                if x==-1 and tag=='D': continue
                if x==1 and tag=='C':
                    for lo,hi in ((0,1.27),(6.15,9)):
                        with at((3,0,(lo+hi)/2),(0,Q,0)): spandrel(hi-lo)
                    continue
                with at((x*3,0,4.5),(0,Q,0)): spandrel(9)
            for z in (0,9):
                with at((0,0,z)): spandrel(6)
            dwg.solid((0,-.413,0),(5.92,.852,.219),'wall')
            dwg.solid((0,-.413,9),(5.92,.852,.219),'wall')
            for x in BOTH:
                if x==-1 and tag=='D':continue
                runs=((0,1.27),(6.15,9)) if x==1 and tag=='C' else ((0,9),)
                for lo,hi in runs:dwg.solid((x*3,-.413,(lo+hi)/2),(.219,.852,hi-lo),'wall')
        # Low datum and large landing letter are on the wall opposite the descending visitor.
        if dwg.depth<=3:
            benchmark(dwg.depth-1,(-1.906,1.907,8.887),.864,pi)
            benchmark(dwg.depth+2,(-1.906,.749,8.817),.49,pi)
        else:
            benchmark(6,(-1.912,1.656,8.881),.676,pi)
        benchmark(7 if tag=='07-乙' else 8,(2.894,1.596,7.703),.277,-Q)
        dwg.piece('check_bulkhead',(-1.848,2.697,8.865),pi)
        dwg.lamp((-1.264,2.404,7.927),'ffe3ba',.915,4.39,'landing')
        if dwg.depth==top:
            # At eye height on the descent this sign is just above the water riser.
            sign('↑原路返回' if tag=='07-乙' else r.title,(0,1.467,.115),width=1.578)


def sounding(dwg,r):
    # This is an actual half-flight descending alongside a long rectangular measuring
    # well. A tell-tale on the brass sill records the sixth level not in the survey.
    with at((r.x,0,r.t)):
        roof(dwg,12,9)
        slab(dwg,(0,0,7.64),12,2.72)
        for side in BOTH:
            slab(dwg,(side*3.81,0,3.14),4.38,6.28)
            with at((side*1.66,0,4.54),(0,Q,0)): block(dwg,0,0,3.49)
        slab(dwg,(0,-HALF,1.4),3.24,2.8)
        with at((0,0,LIP)): flight(dwg)
        for x in (-1.602,1.602):
            box('Shuttered','817466',(x,-1.163,3.138),(.072,2.46,6.28))
            dwg.solid((x,-.877,3.138),(.127,2.39,6.28),'wall')
            with at((x,0,1.4),(0,Q,0)): block(dwg,0,0,2.791)
        box('Shuttered','7a7064',(0,-1.181,0),(3.283,2.38,.20))
        dwg.solid((0,-1.1,0),(3.28,2.2,.212),'wall')
        for y in [-1.547,-.194,1.678]:
            benchmark(8,(-.885,y,.116),.257)
        for i in range(39):
            y=i*.1-2.
            panel('Powder','bf9d70',(.994,y,.111),(.17 if i%5==0 else .096,.023))
        dwg.piece('check_bulkhead',(0,.589,.126))
        dwg.lamp((0,.318,.716),'ffb975',1.22,4.55,'landing')
        dwg.lamp((0,2.161,7.392),'ffdeb0',.923,4.68,'landing')


def shaft(dwg,r):
    """F2 does not stop on the other decks. F1 has one full height shaft, not three cars."""
    f1=r.title=='F1'
    with at((r.x,0,r.t)):
        if dwg.depth==1: roof(dwg,6,9)
        if dwg.depth==3: slab(dwg,(0,-.68,4.5),6,9,'Shuttered','747477')
        if dwg.depth<3:
            for x in BOTH:
                with at((3*x,0,4.5),(0,Q,0)): spandrel(9)
            for z in (0,9):
                with at((0,0,z)): spandrel(6)
        for s in BOTH:
            box('Steel','73747a',(2.507*s,1.289,6.288),(.129,4.2,.214))
            rod('Rubber','35312f',(s*2.18,-.82,2.572),(s*2.18,3.38,2.572),.053)
            for y in [.666,2.479]: box('Alloy','464b53',(s*2.711,y,6.288),(.417,.134,.087))
        if f1:
            installation(dwg)
            dwg.flag('freight',(0,0,6.279))
            benchmark(dwg.depth-1,(-1.755,1.863,9.128),.461)
            box('Alloy','313a46',(1.783,2.042,9.157),(.697,.239,.077))
            box('Alloy','313a46',(-1.767,.629,9.157),(.546,.19,.079))
            safety('呼叫货梯',(1.783,2.042,9.201),.679)
            safety('当心夹脚',(-1.767,.629,9.203),.53)
            for s in BOTH:
                box('Steel','b8b9bc',(s*1.22,1.27,9.153),(.257,2.54,.139))
                if s==1:
                    box('Powder','2a354a',(s*1.22,1.553,9.247),(.234,.533,.065))
                    dwg.piece('atrium_keycap',(1.22,1.506,9.316),label='hall_call')
                    box('Rubber','161315',(1.22,1.697,9.281),(.182,.111,.024))
                    for i in BOTH:
                        for y in [1.327,1.788]:
                            rod('Steel','d4c3ac',(1.22+.081*i,y,9.265),
                                (1.22+.081*i,y,9.291),.011,7,True)
        elif r.title=='F2':
            # Isolation receiving lift; locked controls to the surface. Only B2 has a sill.
            dwg.piece('check_freight',(0,0,6.279),scale=(1.487,1.047,2.103))
            dwg.solid((0,-.085,6.279),(3.493,.17,5.36),'landing')
            dwg.solid((0,2.679,6.279),(3.493,.167,5.36),'soffit')
            for s in BOTH:dwg.solid((s*1.666,1.31,6.279),(.165,2.62,5.25),'wall')
            box('Steel','9b9b9c',(0,1.271,3.832),(3.357,2.587,.126))
            dwg.solid((0,1.271,3.832),(3.357,2.587,.126),'wall')
            dwg.lamp((0,2.132,6.25),'ffe8d8',1.128,3.72,'lock')
            fleet(7,(0,1.916,3.926),1.17)


def core(dwg,r):
    if r.title in SPIRALS: stairs(dwg,r)
    elif r.title in LIFTS: shaft(dwg,r)
    elif r.title=='沉降观测梯': sounding(dwg,r)

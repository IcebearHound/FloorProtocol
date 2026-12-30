"""Light is fitted to the architecture: return grilles, fire lines, troffers and shade."""
from math import ceil, floor, pi, cos, sin, tau, sqrt
from shop import (at, O, stock, BOTH, Q, box, grid, line, cable, lathe, press,
                  rod, panel, ring, ball, tint, rand, pick)
from plates import device, station
from drawing import H, SPIRALS, LIFTS
from fabric import INDUSTRIAL, MEDICAL

PALE='f3ead8'
WARM='ffdb9f'
ICE='deeaff'
HOT='ffb874'
WHITE='e3dfd6'
CONDUIT='5b5f65'


def bottom(m,c,p,size,uv=None):
    with at(p,(Q,0,0)):panel(m,c,O,size,uv)


def diffuser():
    box('Powder','b4b1aa',(0,-.024,0),(.692,.051,.692))
    bottom('AtrFitting','ffffff',(0,-.052,0),(.669,.669),device(1))
    for i in range(3):
        r=.182+i*.063
        for n in range(4):
            with at(O,(0,n*Q,0)):
                box('Alloy','e2ddcf',(0,-.051,r),(r*2,.022,.015))


def trough(style):
    # Three families share the spring hangers. A chromed eggcrate in the public
    # zone, sealed prismatic lens over the beds, wire cages in mechanical spaces.
    public=style=='brass'
    closed=style=='closed'
    naked=style=='cage'
    dark=style=='cold'
    trim='3b3640' if public else '4e555f' if naked else 'adb3bb'
    pale='fff0d4' if public else 'ffc180' if naked else 'f3f7ff'
    drop=.301 if public else .374 if naked else .118 if closed else .182
    w=1.741 if public else 1.446
    d=.519 if public or closed else .312
    for side in BOTH:
        x=w*.424*side
        box('Alloy',trim,(x,-.034,0),(.087,.068,d*.69))
        rod('Steel','c0bdb7',(x,-drop,0),(x,-.034,0),.014,8)
    with at((0,-drop,0)):
        box('Alloy',trim,O,(w,.127,d))
        for side in BOTH:
            box('Brass' if public else 'Steel','b88d59' if public else 'b9bcbf',
                  (0,-.021,side*d*.498),(w-.024,.021,.015))
        if closed or public:
            bottom('AtrGlow',pale,(0,-.066,0),(w-.105,d-.047),device(0))
            if public:
                for j in [-1,0,1]:
                    box('Steel','b0a491',(0,-.079,j*.118),(w-.069,.038,.012))
                for i in range(17):
                    x=(i-8)*.094
                    box('Alloy','aaa59b',(x,-.072,0),(.013,.043,d-.04))
            return
        bottom('Powder','efe6da',(0,-.066,0),(w-.124,d-.037))
        for side in BOTH:
            for end in BOTH:
                box('Powder',WHITE,(end*.638,-.081,side*.073),(.064,.085,.063))
            rod('Powder' if dark else 'Lamp',('aba495' if dark else pale),
                (-.617,-.091,side*.073),(.617,-.091,side*.073),.026,10)
        if naked:
            for i in range(9):
                x=(i-4)*.153
                cable('Steel','b6b2a6',[(x,-.057,-.155),(x,-.153,-.087),
                                      (x,-.153,.087),(x,-.057,.155)],.007,5)
            for side in BOTH:rod('Alloy',trim,(-.59,-.158,.081*side),(.59,-.158,.081*side),.006,6)


def eye():
    # Wall bracket with cable gland, tilting collar and a striped tinted lens.
    press('Powder','e2d8c9',(0,0,.039),(.18,.22,.066),.024)
    box('Steel','878887',(0,-.039,.189),(.064,.078,.243))
    rod('Alloy','373635',(0,-.053,.267),(0,.024,.267),.055,10,True)
    cable('Rubber','201e27',[(-.072,-.028,.046),(-.11,-.105,.149),(-.084,-.094,.239),
                             (-.026,.071,.177)],.011,7,smooth=3)
    with at((0,.133,.298),(.24,-.416,0)):
        press('Powder','d7d5ce',O,(.221,.182,.459),.023)
        box('Alloy','242331',(0,-.002,.223),(.197,.148,.041))
        box('Steel','787882',(0,.091,.053),(.233,.016,.541))
        for m,c,r,z in [('Alloy','9b9991',.062,.248),('Rubber','25232a',.055,.265),('Oil','272739',.041,.276)]:
            rod(m,c,(0,0,z-.023),(0,0,z),r,15,True)
        ball('Oil','512a41',(0,0,.275),(.034,.034,.011))
        rod('Dial','ee2828',(.076,.046,.239),(.076,.046,.246),.006,7,True)


def drop():
    lathe('Powder','e1dfd5',[(0,.098,.098),(-.018,.098,.098),(-.022,.075,.075),
                              (-.063,.068,.068),(-.069,.065,.065),(-.069,.001,.001)],16)
    for j in range(10):
        with at(O,(0,tau*j/10,0)):
            panel('Rubber','5a5a5b',(0,-.043,.072),(.023,.011))
    rod('Beacon','e9322b',(0,-.067,0),(0,-.077,0),.008,6,True)


def conduit(dwg,r,kind):
    wet=kind=='water'
    xrun=r.w>=r.d
    width=max(r.w,r.d);dim=min(r.w,r.d)
    with at((r.x,H,r.z),(0,0 if xrun else Q,0)):
        z=dim*.5-.488
        # The red service feeds sprinklers; electrical trays occupy the dry side.
        for i,(d,colour) in enumerate([(.069,'9a3023'),(.124,'48577c' if wet else '8e8a86')]):
            y=-.188
            v=z-i*.236
            rod('Powder',colour,(-width/2+.09,y,v),(width/2-.09,y,v),d,9)
            n=max(1,round(width/2.278))
            for j in range(n):
                x=width*((j+.5)/n-.5)
                rod('Steel','9a948b',(x-.029,y,v),(x+.029,y,v),d+.016,9,True)
                rod('Alloy','64636a',(x,y,v),(x,-.003,v),.016,6)
        box('Alloy','4b5058',(0,-.246,-z),(width-.184,.118,.412))
        for s in BOTH: box('Steel','7b7e87',(0,-.205,-z+s*.21),(width-.191,.183,.024))
        for j in range(1,ceil(width/.44)):
            x=width*(j/ceil(width/.44)-.5)
            bottom('Alloy','2b3038',(x,-.307,-z),(.095,.278))
        for j in range(round(width/2)):
            x=2*j-width/2+.96
            box('Steel','aaa9a5',(x,-.329,-z),(.046,.044,.556))
            for s in BOTH:rod('Alloy','484e56',(x,-.327,-z+.239*s),(x,0,-z+.239*s),.01,6)


def ceiling(dwg,r):
    if r.title in SPIRALS | LIFTS | {'沉降观测梯','电话交换室'}: return
    kind=dwg.skin(r)
    plant=kind in INDUSTRIAL
    hall=r.symbol in ('','link','v') and min(r.d,r.w)<=3.75
    primary=kind in ('court','station')
    sealed=kind in MEDICAL+('tile','lock')
    vintage=kind=='vault'
    if vintage:
        import proof
        proof.lighting(dwg,r)
        return
    if plant:conduit(dwg,r,kind)
    style='cage' if plant or vintage else 'closed' if sealed else 'brass' if primary else 'office'
    tone=HOT if vintage else 'ffdaab' if plant else PALE if primary else ICE if sealed else 'ffecdd'
    xcount=max(1,round(r.w/(5.2 if plant or hall else 4.465)))
    zcount=max(1,round(r.d/(5.2 if plant or hall else 4.465)))
    yaw=Q if r.d>r.w else 0.
    if kind=='lock': yaw=0 if r.d>r.w else Q
    region=dwg.code
    for xi in range(xcount):
        u=r.l+r.w*(xi+.5)/xcount
        for zi in range(zcount):
            v=r.t+r.d*(zi+.5)/zcount
            if r.title=='八角观察厅' and (abs(u-42)<4.1 and abs(v-24)<4.1):continue
            if r.title=='七号梯' and v<6.:continue
            if r.title=='来访前厅' and zi==0 and abs(u-42)<.3:
                # A pendant pair below the service plenum, not through a luminaire.
                v-=.47
            bad=((int(v*10)+r.index*47+xi*79)%13==4 and xcount*zcount>2 and
                 (plant or vintage or r.title in ('旧办公室','员工通道','密集档案库','留观二室','机线室')))
            dwg.piece('atrium_light_'+('cold' if bad else style),(u,H,v),yaw,reach=31)
            if bad: continue
            key=xi+zi*xcount+r.index
            intensity=.937 if hall else 1.28
            if plant or vintage: intensity=.791 if key%3 else .51
            if region=='B4' and key%2: intensity=.339
            if r.title in ('底片暗室','回执库'): light='ff492e';intensity=.478
            elif key%4==0 and not primary: light='ffedce' if plant or vintage else 'e2e7ff'
            else:light=tone
            drop=.839 if style=='cage' else .556 if style=='brass' else .47
            dwg.lamp((u,H-drop,v),light,intensity,5.9 if plant else 5.14,'tube')
    if plant or vintage: return
    # Register, detector and ceiling-mounted fresh-air grilles. Equal distances
    # from the partition, not the midpoint of the next bay's fluorescent.
    length=max(r.w,r.d)
    breadth=min(r.w,r.d)
    with at((r.x,H,r.z),(0,yaw,0)):
        for n in range(max(1,round(length/9))):
            x=(n+.266)*length/max(1,round(length/9))-length/2
            if length>3.4:
                dwg.piece('atrium_grille',(x,0,breadth*.5-.634),reach=17)
        dwg.piece('atrium_detector',(-length*.24,0,-breadth*.5+.536),reach=14)


def switches(dwg,g):
    if g.kind=='gap' or g.gate or min(g.a,g.b)<0:return
    if set(dwg.names(g))&(SPIRALS|LIFTS):return
    # The short face next to a latch must be free of a window before fitting a switch.
    for side in (-1,1):
        u=g.run+side*(g.w*.5+.246)
        if any(lo-.109<u<hi+.109 for lo,hi in dwg.breaks[g.key]):continue
        point=(u,1.394,g.z) if g.axis=='h' else (g.x,1.394,u)
        room=dwg.rooms[g.a if g.side<0 else g.b]
        if not (room.l+.18<u<room.r-.18 if g.axis=='h' else room.t+.18<u<room.b-.18): continue
        with at(point,(0,g.yaw+(pi if g.side<0 else 0),0)):
            station(5,(0,0,.109),.116,depth=.018)
        return


DIES={'light_'+k:(lambda k=k:trough(k)) for k in ('office','cold','brass','cage','closed')}
DIES.update(grille=diffuser,detector=drop,camera=eye)

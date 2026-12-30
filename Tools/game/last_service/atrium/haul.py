"""F1, HY-07: riveted service car, spring-contact control strip and collapsible inner gates.

A single reference assembly is parked on B1. Bind the independent gates, floor
keys and light cages to it at runtime. Keep a continuous, 1.86 m clear sill.
"""
from math import pi
from shop import (press, rod, ring, line, panel, paving, box, at, grid, cable,
                  Q, WHITE, BOTH, O, rand, pick)
from fittings import grille, warning, strip
from plates import rect

IRON='36313a'
GREY='b1afab'
ZINC='d5c9b7'
CLAY='aa5432'
SAND='e2b778'
BLACK='1b1821'
HONEY='edac39'
CHALK='e4ddd0'
SATIN='a7a3a1'
LIP=2.721


def label(k,p,w,yaw=0):
    with at(p,(0,yaw,0)):
        uv=rect(k,[0,768,1536],[0,256,512,768,1024],2)
        press('Alloy',BLACK,(0,0,-.01),(w+.014,w/3+.014,.029),.012,.003,3)
        press('AtrFreight',WHITE,(0,0,.007),(w,w/3,.008),.009,.001,4,uv)


def cage():
    """One half of the telescoping grille, axial datum on the centre pivot."""
    for j in range(7):
        x=.193*(j-3)
        box('Steel',IRON,(x,1.18,0),(.05 if j in (0,6) else .032,2.329,.031))
        for y in (.064,2.29):
            box('Grey',SATIN,(x,y,.004),(.077,.065,.087))
            rod('Brass',SAND,(x,y,-.047),(x,y,.059),.018,8,True)
        if j==6: continue
        for t in range(4):
            y=.355+t*.551
            for s in BOTH:
                line('Steel','706869',(x,y-s*.27,s*.019),(x+.193,y+s*.27,s*.019),.022,.013)
            rod('Brass','bda989',(x+.0965,y,-.034),(x+.0965,y,.037),.013,7,True)
    for s in BOTH:
        box('Rubber',BLACK,(s*.579,1.18,0),(.044,2.347,.102))
        for h in (.339,1.99):
            for i in range(3):
                with at((s*.579,h+i*.069,0),(0,0,-s*.232)):
                    box('Powder',HONEY,O,(.058,.031,.112))


def button():
    # The porcelain centre, wire retaining clip and ring lens move together.
    rod('Alloy',BLACK,(0,0,-.051),(0,0,-.011),.091,21,True)
    rod('Steel',SATIN,(0,0,-.019),(0,0,.001),.084,24,True)
    rod('Beacon','ff9638',(0,0,-.004),(0,0,.009),.071,24,True)
    rod('Enamel','faf0ca',(0,0,.004),(0,0,.013),.057,24,True)
    ring('Steel',GREY,(0,0,.013),.044,.0029,22,5)
    rod('Alloy','3c3433',(0,0,.012),(0,0,.0139),.017,10,True)


def rear():
    with at((0,0,-2.531)):
        box('Alloy',IRON,(0,1.325,0),(3.439,2.661,.117))
        # Split zinc faces with kick plates, two leather bump strips and ferrules.
        for j in range(6):
            x=(j-2.5)*.551
            box('Steel',GREY,(x,1.497,.071),(.547,2.12,.029))
            box('Grey',IRON,(x,.327,.077),(.546,.631,.045))
            for h in (.11,.519,2.397):
                for s in BOTH:
                    rod('Brass','a69885',(x+.191*s,h,.081),(x+.191*s,h,.107),.013,8,True)
        for h in [.22,.503,.773]:
            box('Rubber',BLACK,(0,h,.134),(3.342,.123,.084))
            box('Steel',GREY,(0,h,.178),(3.321,.044,.012))
        box('Oil',CLAY,(0,2.32,.108),(3.287,.105,.018))
        grille((-.732,2.178,.096),.91,.145,6)
        # Glazed clipboard and punched sheet. A blue audit date occurs
        # after the subject's disappearance in the night register.
        with at((-.752,1.548,.118)):
            press('Steel',IRON,O,(.881,1.114,.066),.024,.005)
            press('Brass','ad8851',(0,0,.037),(.847,1.081,.021),.018,.005)
            box('Veneer','664b39',(0,0,.056),(.813,1.053,.024))
            with at((0,.013,.072),(0,0,.018)):
                panel('AtrShipment',WHITE,O,(.727,.964),rect(0,[0,768,1536],[0,1024],3))
            for s in BOTH:
                box('Steel',GREY,(s*.206,.472,.084),(.139,.066,.019))
                for j in BOTH:
                    rod('Brass',SAND,(s*.206+j*.044,.466,.077),(s*.206+j*.044,.466,.102),.011,8,True)
            box('Steel',SATIN,(0,-.529,.081),(.817,.022,.089))
            for j in range(2):
                x=-.223+.087*j
                rod('Paper','eacb8f',(x,-.501,.088),(x+.081,-.501,.088),.009,7,True)
        with at((.561,1.443,.16)):
            press('Steel',IRON,O,(1.191,1.437,.153),.064,.017,5)
            press('Brass','af8c61',(0,0,.081),(1.16,1.411,.048),.054,.009,5)
            press('Powder','272b3b',(0,0,.102),(1.12,1.369,.038),.053,.011,4)
            label(6,(0,.512,.147),.729)
            for i in range(3):
                h=.224-.319*i
                label(2*i,(-.111,h,.153),.684)
                rod('Steel',GREY,(.354,h,.104),(.354,h,.141),.128,24,True)
                rod('Rubber',BLACK,(.354,h,.14),(.354,h,.147),.111,24,True)
                for s in BOTH:
                    rod('Steel',SATIN,(.354+.122*s,h,.135),(.354+.122*s,h,.162),.011,6,True)
            for s in BOTH:
                for t in BOTH:
                    x=s*.511; y=t*.634
                    rod('Steel',SATIN,(x,y,.114),(x,y,.128),.023,10,True)
                    box('Alloy',BLACK,(x,y,.13),(.029,.005,.006))
            for i in range(3):
                u=-.08+i*.082
                rod('Steel',BLACK,(u,.682,-.01),(u,1.244,-.01),.025,7)
                rod('Brass','92582d',(u,.702,-.01),(u,.79,-.01),.034,9)
        # Painted corner channels, each fixed into its own shoe.
        for s in BOTH:
            x=s*1.501
            box('Powder',CLAY,(x,1.32,.154),(.116,2.662,.131))
            for y in (.104,.68,1.539,2.511):
                rod('Alloy',IRON,(x,y,.197),(x,y,.228),.023,8,True)


def side_wall(s):
    with at((-s*1.696,0,0),(0,s*Q,0)):
        box('Alloy',IRON,(0,1.305,0),(5.214,2.623,.111))
        for i in range(9):
            x=(i-4)*.548
            tone=pick(['c0bcb7','b9b5b0','ada8a4','bdb8b1'])
            box('Steel',tone,(x,1.497,.068),(.544,2.051,.03))
            box('Grey','685650',(x,.401,.068),(.545,.786,.023))
            for h in [.127,.602,2.407]:
                for q in BOTH:
                    x1=x+q*.191
                    rod('Steel',ZINC,(x1,h,.074),(x1,h,.104),.012,7,True)
        for h in [.209,.573,.793]:
            box('Rubber',BLACK,(0,h,.133),(4.997,.1,.096))
            box('Steel','dedad8',(0,h,.178),(4.98,.047,.021))
        for q in BOTH:
            grille((q*1.36,2.116,.087),.753,.186,7)
            for dx in (-.776,0,.776):
                x=q*1.127+dx
                rod('Steel',GREY,(x,1.021,.081),(x,1.021,.149),.065,11,True)
                rod('Alloy','bfad92',(x,1.021,.12),(x,1.021,.276),.029,10)
            rod('Steel','f5dbb2',(q*1.127-.872,1.021,.261),(q*1.127+.872,1.021,.261),.034,13,True)
        box('Oil',CLAY,(0,2.32,.108),(5.012,.105,.018))
        with at((.342,1.626,.121)):
            if s==1:
                box('Grey',IRON,O,(.71,.945,.058))
                panel('AtrShipment',WHITE,(0,0,.032),(.652,.878),rect(1,[0,768,1536],[0,1024],2))
            else:
                label(1,(0,.161,0),.855)
                label(3,(0,-.163,0),.863)
        if s>0:
            with at((-1.434,1.622,.147)):
                press('Powder','76413a',O,(.318,.597,.135),.027,.007)
                grille((0,.113,.069),.247,.216,8)
                rod('Steel',ZINC,(0,-.141,.041),(0,-.141,.092),.088,15,True)
                rod('Powder','bd452c',(0,-.141,.089),(0,-.141,.142),.066,16,True)


def car():
    rear()
    side_wall(1)
    side_wall(-1)
    box('Grey','3c3439',(0,-.098,.033),(3.501,.191,5.359))
    box('Steel',IRON,(0,2.664,0),(3.481,.117,5.199))
    for i in range(6):
        z=(i-2.5)*.801
        box('Steel','716b67',(0,-.019,z),(3.269,.044,.796))
        box('Grey','bcb9ae',(0,2.595,z),(3.299,.044,.783))
        for s in BOTH:
            for x in (1.178,1.241):
                paving('Oil',HONEY,(s*x,.008,z),(.036,.795))
    # Dimpled tread plate, a different orientation on each run.
    for i in range(22):
        for j in range(13):
            z=(i-10.5)*.197
            x=(j-6)*.173
            with at((x,.006,z),(0,.53 if (i+j)%2 else -.53,0)):
                box('Alloy','aaa9a6',O,(.017,.007,.103))
    for h in (-1.091,1.073):
        strip((0,2.418,h),1.92,color='ffefd0',hang=.061)
        for s in BOTH:
            x=1.367*s
            box('Alloy','49474c',(x,2.503,h),(.491,.137,.443))
            for j in range(7):
                box('Steel',GREY,(x,2.433,h+.053*(j-3)),(.384,.042,.023))
    # Gate tracks end at a continuous checkered sill. The closed cage
    # and the lower lobby door have different depths and widths.
    for s in BOTH:
        with at((s*1.332,0,2.537)):
            box('Grey','797677',(0,1.213,0),(.55,2.491,.137))
            box('Alloy',IRON,(-s*.246,1.193,-.085),(.112,2.44,.104))
            for side in BOTH:
                with at((0,1.231,side*.081),(0,0 if side>0 else pi,0)):
                    for h in (-.861,.861):
                        warning((0,h,.001),(.333,.318),HONEY,3)
            # Landing beam optics behind an amber lens.
            box('Rubber',BLACK,(-s*.307,.736,-.073),(.039,.205,.084))
            box('Dial','e54013',(-s*.326,.736,-.071),(.011,.059,.059))
    box('Alloy',IRON,(0,2.458,2.469),(3.329,.206,.282))
    with at((0,2.459,2.318),(0,pi,0)):
        label(5,O,.594)
    box('Steel',ZINC,(0,-.037,2.555),(2.213,.092,.338))
    for i in range(7):
        z=2.428+i*.042
        box('Alloy',IRON,(0,.008,z),(2.163,.015,.017))
    for s in BOTH:
        with at((0,.014,s*1.882),(-Q,0,0)):
            warning(O,(2.147,.103),HONEY,13)
    for x in (-1.136,1.136):
        box('Rubber',BLACK,(x,.759,2.313),(.043,.209,.092))
        box('Rubber',BLACK,(x,2.306,2.313),(.234,.09,.092))


def installation(dwg):
    """Inside the shaft's local frame."""
    n=dwg.depth
    dwg.target('haul_call_'+str(n),(1.22,1.539,9.338),(.401,.625,.276),
               '呼叫 F1 · B'+str(n),reach=1.971)
    dwg.flag('hall_'+str(n),(1.22,1.547,9.317))
    # On leaving the car the reader faces south (east is to the left).
    x,w=(.665,1.647) if n==3 else (0,2.47)
    with at((x,1.826,11.865),(0,pi,0)):
        h=w/4.5
        for s in BOTH:
            box('Steel',GREY,(s*w*.373,0,.017),(.156,h+.091,.074))
        press('Alloy',IRON,(0,0,.046),(w+.021,h+.022,.072),.033,.01,4)
        press('AtrSills',WHITE,(0,0,.084),(w,h,.015),.027,.003,5,
              rect(n-1,[0,1536],[0,344,683,1024],3))
    for s in BOTH:
        x=s*.622
        rod('Brass',SAND,(x,2.793,9.141),(x,2.793,9.23),.039,11,True)
    if n!=1:return
    with at((0,0,6.279)):
        dwg.piece('atrium_f1',O,label='f1_car')
        for i in range(3):
            h=1.667-.319*i
            p=(.915,h,-2.179)
            dwg.piece('atrium_keycap',p,label='f1_cap_'+str(i))
            dwg.target('haul_stop_'+str(i+1),(.568,h,-2.179),(1.018,.279,.197),
                       'B'+str(i+1)+' · '+['档案交接','医务收货','机电运维'][i],reach=2.328)
        for i,s in enumerate(BOTH):
            dwg.piece('atrium_cage',(s*1.061,0,2.345),scale=(.221,1,1),label='f1_grate_'+str(i))
            dwg.lamp((0,2.154,s*1.093),'ffe2b3',1.584,3.84,'cab')
        dwg.flag('monthly',(-.752,1.558,-2.335))


DIES={'f1':car,'keycap':button,'cage':cage}

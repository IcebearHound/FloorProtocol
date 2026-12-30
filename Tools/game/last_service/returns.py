"""HY-07 / night admissions. One section every 3200 mm. The end walls are
open; a suspended direction cassette runs the length of both trolley rails.
"""
from risers import *
from induction import carbon_sign, MARINE, OXBLOOD, ZINC, PARCHMENT, PLINTH, binders


def tablet(k, p, width, height=None, backing=True):
    y,x=divmod(k,2)
    cuts=[0,223,444,665,887]
    uv_box=((887*x+4)/1774,(cuts[y]+4)/887,(887*x+883)/1774,(cuts[y+1]-4)/887)
    h=height or width*.246
    if backing:
        press('Steel',SLATE,V(p)-Z*.026,(width+.026,h+.026,.045),.014,.002)
    panel('ReturnSign',WHITE,p,(width,h),uv_box,(4,2))


def step_mark(p):
    # Split tread and heel, a worn seam between the two pieces.
    with at(p):
        for s in BOTH:
            with at((s*.127,.0,.006),(0,-s*.147,0)):
                for j in range(6):
                    length=(.104,.112,.123,.119,.112,.102)[j]
                    box('Paper',YELLOW,(0,.002,(j-3.6)*.031),(length,.002,.029))
                box('Paper',YELLOW,(-s*.006,.002,.096),(.092,.002,.076))
                box('Paper',YELLOW,(-s*.006,.002,.142),(.066,.002,.018))


def walkway():
    # Built at the actual stride. Lighting ducts and dark reveals conserve
    # perspective even when the viewer is lining up with the far horizon.
    box('Stone','b8b1a6',(0,-.047,0),(3.2,.094,3.08))
    box('Plaster','eee8de',(0,3.161,0),(3.2,.124,3.08))
    for j in range(4):
        x=(j-2)*.8+.004
        box('Paper',SMOKE,(x,.0007,0),(.005,.0017,3.026))
        box('Grey',ZINC,(x,3.088,0),(.012,.022,3.017))
    for s in BOTH:
        box('Paper','827e77',(0,.0007,.735*s),(3.2,.0017,.004))
        box('Grey',ZINC,(0,3.088,.735*s),(3.2,.021,.017))
        box('Steel',FERROUS,(0,3.029,.497*s),(3.2,.116,.075))
        box('Steel',ZINC,(0,2.966,.497*s),(3.2,.019,.112))
        box('Grey',MARINE,(0,.003,1.177*s),(3.2,.003,.103))
        box('Paper',YELLOW,(0,.003,.999*s),(3.2,.003,.019))
    # One yellow rectangle and a mechanical stamp per glazed window.
    for s in BOTH:
        box('Paper',YELLOW,(.08+s*.555,.003,-.536),(.045,.004,.894))
        box('Paper',YELLOW,(.08,.003,-.536+s*.426),(1.073,.004,.043))
    step_mark((.08,.003,-.536))
    for s in BOTH:
        with at((0,3.035,s*1.023)):
            box('Steel',SLATE,(0,0,0),(1.396,.114,.288))
            box('Lamp','fff4e3' if s<0 else 'edf2ff',(0,-.063,0),(1.341,.016,.252))
            for j in range(7):
                box('Steel',ALLOY,((j-3)*.192,-.073,0),(.011,.008,.279))
    # South wall with a fire-door reveal, hospital handrail and crash rail.
    box('Plaster',ENAMEL,(0,1.55,1.571),(3.2,3.1,.102))
    box('Tiles','a9bad0',(0,.564,1.492),(3.2,1.128,.062))
    for j in range(10):
        box('Grey',SMOKE,((j-4.5)*.32,.601,1.458),(.004,.957,.008))
    for y in [.163,.513,.829,1.102]:
        box('Grey',SMOKE,(0,y,1.457),(3.2,.005,.009))
    box('Grey',MARINE,(0,1.126,1.462),(3.2,.092,.072))
    box('Grey',FERROUS,(0,.085,1.447),(3.2,.17,.064))
    for y in [.069,.547,.672]:
        box('Steel',ALLOY,(0,y,1.411),(3.2,.016,.023))
    rod('Steel',WHITE,(-1.6,.904,1.342),(1.6,.904,1.342),.031,10)
    for x in [-1.34,-.65,.3,1.18]:
        box('Steel',SLATE,(x,.854,1.407),(.03,.096,.147))
    box('Grey',BONE,(-1.492,1.549,1.476),(.198,3.098,.181))
    box('Steel',FERROUS,(-1.488,1.55,1.381),(.086,3.099,.012))
    # Intake glazing and folded sill. One public face, one staff face.
    box('Grey',MARINE,(0,.457,-1.508),(3.2,.914,.114))
    for j in range(4):
        box('Grey','b6c1d3',((j-1.5)*.796,.477,-1.422),(.781,.719,.056))
    box('Grey',FERROUS,(0,.065,-1.426),(3.2,.13,.151))
    box('Grey',MARINE,(0,2.646,-1.502),(3.2,.92,.113))
    box('Grey',BONE,(-1.252,1.53,-1.478),(.695,1.347,.197))
    box('Grey',BONE,(1.446,1.536,-1.478),(.305,1.342,.197))
    for x in (-.92,.733,1.279):
        box('Steel',ALLOY,(x,1.579,-1.506),(.079,1.354,.226))
        box('Grey',SLATE,(x,1.579,-1.381),(.038,1.359,.032))
    box('Glass',PANE,(.182,1.563,-1.495),(2.173,1.301,.018))
    box('Steel',ZINC,(.14,.916,-1.481),(2.516,.063,.524))
    box('Grey',SLATE,(.14,.869,-1.248),(2.51,.049,.059))
    box('Grey',SLATE,(.152,1.031,-1.48),(2.21,.019,.038))
    box('Steel',ZINC,(.13,2.207,-1.406),(2.83,.071,.169))
    for j in range(6):
        box('Steel',ALLOY,(.201,2.152-j*.019,-1.572),(2.211,.012,.035))
    box('Steel',FERROUS,(.093,2.454,-1.431),(1.89,.427,.197))
    box('Lamp','fff2d6',(.082,2.224,-1.344),(1.758,.017,.072))
    for x in [-1.23,1.34]:
        box('Steel',SLATE,(x,2.477,-1.416),(.344,.52,.124))
        for j in range(8):
            box('Steel',ALLOY,(x,2.29+j*.05,-1.349),(.267,.024,.035))
    # Beyond the pane: a lit room rather than a decal.
    box('Plaster','dad5cc',(0,1.476,-3.71),(3.2,2.955,.115))
    box('Grey',ENAMEL,(0,2.823,-2.67),(3.19,.116,2.284))
    box('Grey',MARINE,(0,.132,-2.67),(3.19,.262,2.284))
    box('Grey',BONE,(-1.536,1.427,-2.645),(.127,2.857,2.264))
    box('Grey','827664',(.121,.813,-2.019),(2.388,.217,.843))
    box('Lamp',MILK,(.094,2.567,-2.418),(1.31,.061,.221))
    for y in [1.217,1.279,1.328,1.389,1.451,1.519]:
        box('Grey',BONE,(.026,y,-3.611),(3.066,.036,.078))


def pigeonhole():
    # These parts cull before the continuous architectural shell.
    works_notice(1,(-1.256,1.575,-1.338),.547)
    with at((.934,1.837,1.501),(0,pi,0)):
        works_notice(1,O,.642)
    grille((.13,.5,-1.384),.612,.282,9)
    with at((.115,1.544,1.479),(0,pi,0)):
        press('Steel',ALLOY,(0,.26,0),(.579,.801,.1),.016)
        press('Grey',SLATE,(0,.26,.061),(.508,.733,.036),.012)
        for j in range(13):
            box('Grey','e5e0d9',(0,.566-j*.052,.107),(.462,.028,.055))
    # A cart of identical buff folders left behind the glass.
    binders((.78,.91,-3.27),11,3)
    with at((-.664,1.53,-3.505)):
        box('Grey','766452',O,(1.135,.891,.086))
        for k in range(4):
            x=(k%2)*.49-.251
            y=.208-.408*(k//2)
            box('Paper',PARCHMENT,(x,y,.051),(.405,.352,.008))
            for j in range(8):
                box('Paper',SLATE,(x,y+.093-j*.027,.056),(.32,.005,.001))
            box('Paper',OXBLOOD,(x,y+.154,.062),(.037,.02,.013))
    imprinter()
    # A detached operator's seat is just visible under the tubes.
    press('Grey',MARINE,(-.14,1.154,-2.667),(.52,.514,.153),.058)


def imprinter():
    press('Steel',FERROUS,(.967,1.019,-1.435),(.443,.133,.327),.021)
    box('Grey',SLATE,(.97,1.126,-1.485),(.187,.119,.11))
    box('Grey',INK,(.936,1.312,-1.423),(.561,.283,.142))
    tablet(6,(.936,1.312,-1.342),.488,.196)
    for j in range(4):
        box('Paper',PARCHMENT,(-.642,.976+j*.065,-1.973),(.334,.061,.505))
        box('Paper',OXBLOOD,(-.697,.981+j*.065,-1.716),(.129,.021,.011))
    # Ticket punch: motor, guide shafts, recording strip and return tray.
    press('Steel',ALLOY,(.081,.979,-1.437),(.576,.052,.375),.02)
    press('Grey',SLATE,(.08,.995,-1.364),(.507,.056,.261),.014)
    ticket((.11,1.026,-1.356),.219)
    for x in [-.153,.319]:
        rod('Steel',ALLOY,(x,1.,-1.432),(x,1.437,-1.432),.022,10,True)
        rod('Steel',FERROUS,(x,1.379,-1.432),(x,1.425,-1.432),.033,8,True)
    box('Steel',SLATE,(.08,1.422,-1.417),(.519,.073,.152))
    rod('Steel',ZINC,(.08,1.197,-1.418),(.08,1.435,-1.418),.028,10)


def die():
    rod('Steel',ZINC,O,(0,.223,0),.033,10)
    ball('Oil','b82924',(0,.099,0),(.086,.071,.086))
    press('Oil',OXBLOOD,(0,0,0),(.217,.067,.123),.018,.005)
    box('Rubber',INK,(0,-.043,0),(.205,.027,.113))


def exit_box():
    # The print and its reflection ride on insulated rollers. Access from
    # the narrow end lets the engineer change the cassette in place.
    press('Steel',SLATE,O,(1.429,.397,.156),.036,.008)
    for s in BOTH:
        with at((0,0,.084*s),(0,0 if s==1 else pi,0)):
            tablet(0,O,1.382,.352,False)
        box('Steel',ZINC,(s*.496,.321,0),(.036,.285,.036))
        box('Grey',PLINTH,(s*.496,.454,0),(.14,.061,.304))
    box('Lamp','fff5d9',(0,-.206,0),(1.197,.017,.077))


def terminus():
    # The flat wall at the end of the return run has a fourth window.
    # It sits on an independent truss and has no ink pad on the public side.
    box('Grey',MARINE,(0,.498,-1.449),(2.956,.996,.118))
    box('Grey',MARINE,(0,2.636,-1.448),(2.954,.948,.119))
    box('Grey',BONE,(0,1.487,-3.072),(2.98,2.974,.123))
    box('Steel',ZINC,(0,1.013,-1.389),(2.893,.052,.298))
    box('Grey',FERROUS,(0,.085,-1.351),(2.925,.17,.132))
    for s in BOTH:
        box('Grey','b6c1d3',(s*.773,.547,-1.37),(1.15,.641,.041))
        grille((s*.862,.541,-1.341),.667,.369,10)
        box('Grey',BONE,(s*1.111,1.591,-1.448),(.714,1.196,.156))
        box('Steel',ALLOY,(s*.751,1.59,-1.448),(.061,1.183,.177))
        box('Grey',SLATE,(s*.764,1.59,-1.351),(.038,1.183,.038))
        box('Grey',SLATE,(s*1.371,1.55,-1.414),(.106,3.10,.273))
        box('Steel',ZINC,(s*1.371,1.55,-1.269),(.019,3.098,.029))
    box('Glass',PANE,(0,1.597,-1.462),(1.45,1.133,.018))
    box('Grey',FERROUS,(0,1.428,-1.438),(1.45,.026,.069))
    box('Grey',ZINC,(0,2.028,-1.521),(1.442,.038,.098))
    for j in range(3):
        box('Grey',ZINC,(0,2.058+j*.035,-1.521),(1.442,.038,.098))
    box('Steel',FERROUS,(0,2.453,-1.37),(1.95,.425,.124))
    carbon_sign('stub',(0,2.453,-1.289),1.879)
    box('Lamp',MILK,(0,2.211,-1.376),(1.775,.029,.135))
    box('Lamp',MILK,(0,2.459,-2.025),(1.114,.064,.249))
    for j in range(14):
        box('Grey',ZINC,(0,.943+.086*j,-2.971),(2.74,.073,.09))
    box('Grey',MARINE,(0,2.429,-2.344),(2.92,.102,1.583))
    for s in BOTH:
        for j in range(5):
            box('Paper',PARCHMENT,(s*.562,1.071+j*.061,-1.803),(.258,.057,.52))
            box('Paper',OXBLOOD,(s*.531,1.073+j*.061,-1.538),(.091,.019,.013))
    tablet(7,(0,.53,-1.323),.955,.264)
    for x in [-.87,.87]:
        box('Grey',INK,(x,1.886,-1.35),(.107,.394,.073))
        for j in range(3):
            box('Lamp','ff6335' if j==2 else FERROUS,(x,1.784+j*.101,-1.298),(.072,.071,.043))


def perforator():
    """Withdrawal side of the duplicate feed. Zero on the sill; the
    removable sheet rests between two platen rollers. Rubber feet are
    over the sill, the die and rack overhang the public side."""
    for s in BOTH:
        for z in [-.096,-.009]:
            rod('Rubber',INK,(s*.169,.001,z),(s*.169,.019,z),.022,10)
    # The unused length runs into this under-sill cassette. Keep the
    # body clear of the steel ledge rather than scaling the typography.
    press('Grey',MARINE,(0,-.069,.125),(.411,.144,.191),.016,.004)
    press('Steel',SLATE,(0,-.066,.221),(.378,.106,.014),.009,.002)
    for s in BOTH:
        rod('Steel',ZINC,(s*.174,-.071,.226),(s*.174,-.071,.232),.006,8,True)
    for i in range(4):
        box('Grey',INK,(.0,-.049-i*.013,.229),(.292,.006,.003))
    press('Steel',FERROUS,(0,.029,.049),(.472,.037,.362),.011,.002)
    press('Grey','bfc2b9',(0,.067,.052),(.465,.067,.348),.012,.004)
    press('Steel',SLATE,(-.026,.073,.222),(.376,.047,.017),.009,.002)
    box('Steel',INK,(-.026,.076,.232),(.331,.014,.006))
    for j in range(27):
        box('Steel','b5ad9e',(-.18+j*.01188,.078,.236),(.007,.012,.003))
    box('Steel',ZINC,(0,.104,.044),(.443,.01,.318))
    # Narrow slot, fluted spindle and brass draw wheels.
    press('Grey',FERROUS,(0,.111,.158),(.397,.026,.112),.006,.002)
    box('Rubber',INK,(0,.125,.160),(.344,.004,.081))
    for z in (.129,.191):
        rod('Steel',ZINC,(-.213,.128,z),(.213,.128,z),.012,10,True)
        rod('Rubber','28292b',(-.129,.128,z),(.129,.128,z),.022,16,True)
        for s in BOTH:
            x=s*.151
            rod('Steel','be8744',(x-.015,.128,z),(x+.015,.128,z),.022,16,True)
    # Copper clips, service seams and a run of louvres on the casing.
    for s in BOTH:
        x=s*.197
        with at((x,0,0)):
            press('Steel',ALLOY,(0,.123,.159),(.036,.062,.133),.007,.002)
            for z in [.116,.197]:
                rod('Steel',FERROUS,(.023*s,.129,z),(.017*s,.129,z),.009,8,True)
            for z in (-.087,.041):
                rod('Steel',SLATE,(0,.108,z),(0,.112,z),.006,8,True)
            for j in range(9):
                box('Grey',SLATE,(.0363*s,.072,-.069+j*.018),(.002,.027,.008))
    press('Rubber',INK,(.187,.07,.23),(.058,.033,.013),.006,.001)
    press('Lamp','fea33b',(.187,.07,.237),(.041,.017,.006),.004,.001)
    # Starter guide behind the page. The black tongue masks the feed line.
    with at((0,.1,.066),(-.31,0,0)):
        press('Steel','858987',(0,.058,0),(.337,.118,.016),.01,.002)
        box('Rubber',SLATE,(0,.105,.009),(.282,.013,.003))
        for s in BOTH:
            press('Steel',ZINC,(.157*s,.065,.012),(.014,.09,.009),.004,.002)


def fourth():
    # Pivot on the tear-off line, 303 x 202 mm pin feed stock. The upper
    # edge curls towards the glass at one corner. All ink is a single scan.
    def warp(u,v):
        x=(u-.5)*.303
        y=(1.-v)*.202
        z=.008*(u-.52)**2+.0007*sin(5*pi*u+.8*v)
        z-=.009*(1-v)**3+.011*u**8*(1.-v)**4
        z-=.0018*abs(v-.801)
        return x,y,z
    grid('PinkStub',WHITE,(19,18),warp)
    def back(u,v):
        x,y,z=warp(u,v)
        return x,y,z-.00062
    grid('Paper','e2a397',(19,18),back,reverse=True)


MODELS={'check_perforator':perforator,'check_stub04':fourth,
        'check_stop':terminus,'check_wicket':walkway,'check_punch':pigeonhole,'check_die':die,
        'check_exitbox':exit_box}

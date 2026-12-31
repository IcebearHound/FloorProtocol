"""B01 only. Two static finishes with vertex contact, in surveyed metres.
No lamp, lettering, collision, moving shutter or interactive item here.
"""
from math import cos, sin
from shop import BOTH, IVORY, O, Q, STEEL, WHITE, at, box, cable, grid, lathe, press, rod, tint

P, A, G, F = 'Grey', 'Steel', 'Enamel', 'Cotton'
PEARL, JADE, NAVY = 'dfdecd', '31766c', '385778'
SEAL, ZINC = '323f42', '8e9a98'


def duct(width, accent):
    # Flush to the grids at 2.50. Removable covers, folded edge,
    # air slot and shadow reveal, not another row of glowing strips.
    box(P, 'a4b0ac', (0,2.436,0), (width,.125,.36))
    box(G, PEARL, (0,2.381,0), (width,.047,.375))
    for side in BOTH:
        box(P, SEAL, (0,2.427,.181*side), (width,.059,.008))
        box(G, accent, (0,2.425,.189*side), (width,.048,.013))
        box(A, STEEL, (0,2.366,.189*side), (width,.012,.011))
        box(P, accent, (0,2.354,.136*side), (width,.008,.058))
    count=max(1,round(width/.84))
    for j in range(count+1):
        x=(width-.013)*(j/count-.5)
        box(A, ZINC, (x,2.352,0), (.013,.01,.37))


def vent(x,z):
    # Stamped egg-crate return between existing fluorescent fittings.
    with at((x,2.475,z)):
        box(A,ZINC,O,(.611,.049,.589))
        box(P,SEAL,(0,-.029,0),(.562,.016,.53))
        for i in range(11):
            with at((0,-.044,(i-5)*.047),(-.41,0,0)):
                box(P,'c3c7b9',O,(.555,.016,.033))
        for s in BOTH: box(A,STEEL,(s*.153,-.061,0),(.012,.009,.532))


def pump():
    # A mechanical elbow pump with a catch dish; no display or buttons.
    press(A,ZINC,(0,0,.011),(.19,.359,.022),.018,.004,1)
    box(P,SEAL,(0,-.132,.084),(.167,.03,.167))
    with at((0,-.114,.087)):
        lathe(G,'9ecfc0',[(.241,.024,.024),(.212,.057,.057),(.007,.059,.059),
                            (0,.051,.051)],10)
        lathe(P,'f1efe0',[(.156,.059,.059),(.066,.06,.06)],10)
        for y in (.049,.16):
            rod(A,STEEL,(0,y,0),(0,y+.013,0),.062,10)
        rod(P,PEARL,(0,.237,0),(0,.286,0),.023,10,True)
        cable(P,WHITE,[(0,.282,0),(0,.282,.102),(0,.264,.119)],.008,6)
        cable(A,STEEL,[(0,.26,-.083),(0,.303,-.066),(0,.303,.104),
                       (.029,.303,.132),(.054,.303,.095),(.054,.303,-.065),
                       (.054,.268,-.083)],.006,6,smooth=2)
    press(G,PEARL,(0,-.169,.105),(.186,.032,.195),.015,.005,1)


def return_trim(span, shade):
    # Aluminium retrofit over vulnerable corners, with a scuffed shoe.
    box(A, ZINC,(0,1.228,0),(.037,2.429,.037))
    box(G,shade,(0,1.738,.024),(.029,1.247,.019))
    box(A,STEEL,(0,.219,.016),(.043,.411,.027))
    for y in (.119,.387,1.144,2.29):
        rod(A,SEAL,(0,y,.022),(0,y,.037),.005,6,True)
    for j in range(span):
        y=.151+j*.036
        box(A,'717e7e',(.006*cos(y*13.),y,.03),(.023,.004,.002))


def concourse():
    # The same two colours used by the vinyl at z=7.855. Leave the centre
    # line of sight to the amber number board and rear stairs open.
    for x,width,accent in [(-3.823,6.204,JADE),(3.181,4.92,NAVY)]:
        with at((x,0,7.855)): duct(width,accent)
    with at((-6.738,0,6.824),(0,Q,0)): duct(1.682,JADE)
    # Run the last return outside the sightline to 03, along its jamb.
    box(A,ZINC,(5.454,2.421,8.079),(.342,.132,.098))
    with at((7.421,0,8.303)): duct(4.312,NAVY)
    vent(2.132,6.467)
    vent(-1.992,6.467)
    # Reception staff door: stop the rails before the glazed leaf, above
    # the pamphlet rack on the return. The D3 trolley lane stays empty.
    with at((-5.296,0,4.868),(0,Q,0)):
        box(P,PEARL,(0,2.257,.04),(1.728,.28,.083))
        for k in range(6):
            box(A,ZINC,(0,2.157+.037*k,.09),(1.625,.013,.031))
        box(G,JADE,(0,2.113,.064),(1.737,.026,.076))
    with at((-5.29,1.595,4.204),(0,Q,0)): pump()
    with at((10.009,0,7.15),(0,-Q,0)):
        # Weathered zinc toe rail, capped stone and the binder lip.
        box(A,ZINC,(0,.984,.413),(2.318,.016,.038))
        for s in BOTH:
            box(A,STEEL,(s*1.173,.186,.426),(.089,.371,.021))
            box(G,NAVY,(s*1.175,1.722,.433),(.046,1.254,.013))
            box(A,ZINC,(s*.967,.201,.372),(.047,.117,.087))
        rod(A,STEEL,(-1.018,.214,.405),(1.018,.214,.405),.018,9,True)
        # A short rack of bag stock under the left frosted pane and three
        # stoppered bottles on the inside shelf. Leave the signed tray free.
        box(G,JADE,(-.803,1.077,.148),(.518,.054,.076))
        for k in range(4):
            box(P,'c2a472',(-1.012+.004*k,1.128,.149+.011*k),(.113,.156,.009))
        # Seat the rim on the 1.5525–1.6055 m chrome transom.
        box(P,PEARL,(.781,1.579,-.072),(.544,.04,.292))
        box(A,ZINC,(.781,1.605,-.209),(.541,.034,.019))
        for k in range(3):
            with at((.628+.127*k,1.599,-.087)):
                vial(.17 if k==0 else .136,('763a26','81462a','63897d')[k])


def vial(h,colour):
    lathe(G,colour,[(h,.019,.019),(h-.026,.042,.042),(.008,.044,.044),(0,.038,.038)],9)
    lathe(P,IVORY,[(h*.69,.044,.044),(.03,.045,.045)],9)
    rod(P,PEARL,(0,h,0),(0,h+.022,0),.024,9,True)


def towel_cassette():
    press(G,PEARL,(0,0,.069),(.342,.284,.139),.028,.009)
    press(P,NAVY,(0,-.017,.138),(.041,.14,.008),.018,.003)
    press(A,ZINC,(0,.107,.137),(.054,.02,.01),.009,.002,1)
    box(P,SEAL,(0,-.142,.083),(.241,.011,.042))
    # Folded tissue hanging from the lower slot, with a lifted crease.
    def edge(u,v):
        return ((u-.5)*.194,-.144-v*(.119-.028*u),
                .077+.032*v**2+.008*sin(10*u+v)*v)
    for flip in (True,False): grid(F,'f7f5e6',(6,4),edge,reverse=flip)


def consumables():
    # A shallow steel hutch straddles the 1.44 m lab bench. Both uprights
    # stand on the stone, behind the tray and either side of the sink stock.
    for s in BOTH:
        box(A,ZINC,(s*.685,.514,-.147),(.025,1.028,.121))
        box(A,STEEL,(s*.685,.009,-.147),(.049,.018,.187))
    for j in range(3):
        y=.423+.302*j
        box(P,PEARL,(0,y,-.131),(1.411,.037,.317))
        box(G,NAVY,(0,y,.033),(1.426,.028,.016))
        if j==2: continue
        box(P,'8aa7a1',(0,y+.15,-.283),(1.344,.28,.019))
    # One empty landing and two loaded cubbies. Packs are banded, not
    # invented medicine labels or pick-up props on the patient side.
    for x in (-.156,.324):
        box(P,PEARL,(x,.724,-.123),(.029,.596,.283))
    for i in range(3):
        with at((-.524+.137*i,.442,-.109)):
            vial(.137 if i==2 else .168,('654233','854524','6f8878')[i])
    for layer,x,w,n in [(0,.498,.243,3),(1,.077,.37,2),(1,-.41,.421,3)]:
        for i in range(n):
            with at((x+.011*sin(i*2.),.442+layer*.302+i*.064,-.135),(0,.038*cos(i*3.),0)):
                box(F,('e6dfc6','ecede2','cfded9')[i],(0,.031,0),(w,.062,.21))
                for s in BOTH:
                    box(P,'78989a' if layer else 'aa9a79',(s*w*.269,.031,0),(.02,.063,.215))
    # Lidded cotton drum, turned handle and enamel tin sharing the lower shelf.
    for i,x in enumerate((-.029,.172)):
        with at((x,.442,-.113)):
            rod(A if i else G,STEEL if i else IVORY,O,(0,.164,0),.084,14,True)
            rod(A,ZINC,(0,.164,0),(0,.183,0),.092,14,True)
            cable(A,STEEL,[(-.03,.181,0),(-.03,.207,0),(.03,.207,0),
                           (.03,.181,0)],.006,6,smooth=2)


def collection():
    # Exchange bay. Recessed panels, split wear plates and a crimped
    # stone apron stay within the pre-existing 340 mm shelf footprint.
    with at((-5.931,0,-6.11)):
        box(P,'345262',(0,.456,.069),(2.776,.621,.031))
        box(A,ZINC,(0,.783,.198),(2.873,.023,.309))
        for s in BOTH:
            dye=JADE if s<0 else NAVY
            x=s*.682
            box(G,'779399',(x,.472,.091),(1.335,.565,.026))
            box(P,'abc1bc',(x,.51,.111),(1.277,.43,.019))
            box(G,dye,(x,.708,.123),(1.259,.034,.008))
            # Shoes left a polished band in the centre of the foot guard.
            box(A,ZINC,(x,.273,.132),(.949,.177,.036))
            for i in range(6):
                box(A,tint(STEEL,.62+.2*cos(i*1.48)),(x,.208+.025*i,.151),(.876,.011,.009))
            for j in BOTH:
                rod(A,SEAL,(x+j*.454,.275,.15),(x+j*.454,.275,.155),.006,6,True)
            box(A,STEEL,(1.389*s,1.491,.062),(.029,1.185,.055))
            box(G,dye,(1.414*s,1.546,.067),(.027,1.04,.024))
            box(P,'cecfbd',(s*1.646,2.249,.09),(.479,.35,.081))
            for k in range(5):
                box(A,'758984',(s*1.646,2.161+k*.045,.131),(.39,.023,.019))
            box(G,dye,(s*1.647,2.079,.086),(.48,.036,.088))
        # Folded pelmet catches the light over 04/05; no fabricated lamp.
        box(A,STEEL,(0,2.439,.125),(3.727,.018,.195))
        box(A,ZINC,(0,2.073,.141),(2.775,.013,.159))
        box(P,PEARL,(0,2.051,.219),(2.777,.041,.018))
        # A simple run of washable trim continuing back to the hatch.
        for s in BOTH:
            x=s*1.872
            box(G,'91a6a5',(x,2.32,.563),(.037,.155,1.021))
            box(A,STEEL,(x,2.249,.563),(.059,.018,1.02))
        # Clamped tray runners are centred below each patient cut-out.
        for x in (-.665,.681):
            for s in BOTH:
                box(A,'52666a',(x+s*.258,.692,.197),(.037,.195,.232))
                rod(A,ZINC,(x+s*.258,.502,.133),(x+s*.258,.706,.275),.016,7)
    # A wall of gauze on both sides would look like a shop. Separate the
    # elbow-operated pump and towel slot. Keep clear of the door at -3.85.
    with at((-7.814,1.528,-5.548),(0,Q,0)): pump()
    with at((-4.056,1.701,-5.508),(0,-Q,0)): towel_cassette()
    for x in (-7.812,-4.058):
        with at((x,0,-6.049)): return_trim(4,NAVY)
    vent(-5.537,-4.47)
    with at((-6.268,.861,-9.566)): consumables()

"""The two B01 desks. Keep working equipment in Reception and small
filing-room details in one near batch. Dimensions in clinic_lining metres.
"""
from math import sin, pi
from shop import BOTH, IVORY, O, Q, STEEL, WHITE, at, box, cable, grid, lathe, panel, press, rod, tint

P, A, G = 'Grey', 'Steel', 'Enamel'
ENAMEL, TRIM, SHADOW = 'e7e0ce', '50759b', '293b50'
SHOE, BLACK, CLIP = '384553', '1d262e', 'afbac1'
OAK, WINE, BUFF = 'bc8756', '9f4235', 'd4a566'
# Existing effects.png: outpatient booklet, handover sheet and kraft wrap.
RECORD = (.0064,.0064,.327,.327)
HANDOVER = (.34,.0064,.660,.327)
WRAP = (.673,.674,.993,.993)


def terminal_frame(x):
    return at((x+.355,1.048,5.552),(0,.533,0))


def loom():
    # The swivel plate covers the stem. Power and data pair up just
    # behind the case, then enter the *same* split desk grommet.
    box(P,BLACK,(0,.189,.056),(.078,.093,.006))
    box(A,'788390',(0,.189,.062),(.057,.071,.009))
    rod(A,CLIP,(-.043,.199,.065),(.043,.199,.065),.012,8,True)
    for s in BOTH:
        box(P,'202b35',(s*.144,.213,.026),(.006,.166,.003))
        box(P,BLACK,(s*.084,.14,.049),(.071,.011,.005))
    rod(P,BLACK,(.161,0,-.062),(.161,.004,-.062),.026,12,True)
    rod(A,'717c86',(.161,.004,-.062),(.161,.005,-.062),.022,12,True)
    box(P,BLACK,(.161,.005,-.062),(.027,.002,.018))
    for side in BOTH:
        x=.08+.011*side
        box(P,SHOE,(x,.139,.055),(.016,.024,.017))
        cable(P,BLACK if side<0 else '555d67',
              [(x,.135,.062),(.089+.005*side,.091,.094),(.105+.005*side,.063,.099),
               (.135+.005*side,.032,.06),(.154+.005*side,.015,-.018),
               (.161+.005*side,.011,-.052),(.161+.005*side,.005,-.062)],.004,5)
    box(P,'b4a078',(.105,.063,.099),(.023,.011,.013))


def printer():
    # Rubber sole, faded ABS, separate hinged lid and tear bar. The tail
    # shows its unprinted reverse to the public, not a second transaction.
    box(P,SHOE,(0,.004,0),(.182,.008,.113))
    press(P,'d5d0bf',(0,.038,0),(.193,.060,.122),.009,.004,1)
    box(P,'525255',(0,.069,0),(.187,.004,.117))
    press(P,'f0e9d7',(0,.088,0),(.192,.034,.121),.009,.004,1)
    box(P,BLACK,(0,.106,0),(.132,.004,.019))
    box(G,WINE,(0,.11,.012),(.134,.008,.004))
    box(A,STEEL,(0,.114,.012),(.133,.002,.004))
    for i in range(6):
        box(P,'676962',(.034+.009*i,.038,.0614),(.004,.022,.001))
    def slip(u,v):
        return ((u-.5)*.104,.107+.068*(1-v)+.002*u,.002+.047*(1-v)**2)
    for reverse in (False,True):
        grid(P,lambda u,v:tint('faf5e4',1.-.26*v),(1,5),slip,reverse=reverse)


def record_rack():
    # West return. Three pressed pockets on one mounting channel, with
    # open tops and folded-over retaining lips below the printed titles.
    box(A,SHADOW,(0,.27,.009),(.878,.483,.018))
    for y in (.043,.50):
        box(G,TRIM,(0,y,.025),(.887,.026,.016))
    for i,x in enumerate((-.287,0,.287)):
        with at((x,.058,.018)):
            box(G,'96b4cc',(0,.011,.061),(.271,.022,.122))
            for s in BOTH:
                box(A,CLIP,(s*.131,.084,.061),(.009,.156,.122))
            for j in range((3,4,2)[i]):
                y=(.318,.30,.279,.257)[j]
                z=.022+j*.023
                dye=('bd8e54','a7b5ce','efe2bd','cbd6d9')[j]
                box(P,dye,(0,.022+y/2,z),(.222,y,.022))
                box(P,'eee4ce',(0,.022+y,z),(.205,.002,.017))
                if j==0: box(P,'bc804f',(.061,.349,z),(.069,.018,.003))
                if j==((2,3,1)[i]):
                    panel(P,WHITE,(0,.022+y/2,z+.0114),(.216,y-.002),WRAP if i==2 else RECORD)
            box(G,ENAMEL,(0,.069,.126),(.271,.135,.012))
            box(G,TRIM,(0,.137,.128),(.274,.018,.018))
            box(A,STEEL,(0,.147,.129),(.266,.003,.016))
            for s in BOTH:
                rod(A,CLIP,(s*.102,.052,.131),(s*.102,.052,.136),.006,6,True)
    for s in BOTH:
        rod(A,STEEL,(s*.416,.464,.018),(s*.416,.464,.024),.008,7,True)


def receipt_rail():
    # East wall, clear of the staff door. A wooden spring file and one
    # clipped fan of old counterfoils. Both hang from the same steel rail.
    box(P,'705034',(0,.433,.012),(.617,.079,.024))
    box(G,'b08053',(0,.446,.026),(.616,.042,.008))
    for x in (-.157,.143):
        rod(A,CLIP,(x,.432,.023),(x,.432,.069),.009,7,True)
        box(A,'576577',(x,.397,.041),(.019,.076,.006))
    with at((-.157,0,.034)):
        box(P,'98693e',(0,.21,.009),(.262,.358,.018))
        box(P,'f5e7cb',(0,.202,.024),(.236,.318,.012))
        panel(P,WHITE,(0,.202,.0305),(.236,.318),HANDOVER)
        box(A,'546675',(0,.372,.036),(.102,.033,.021))
        rod(A,STEEL,(-.059,.359,.049),(.059,.359,.049),.005,6)
    for j in range(3):
        with at((.137,.35,.047+.009*j),(0,0,.094*(j-1))):
            box(P,('d5a46b','afcde6','f0cfb4')[j],(0,-.119,.004),(.19,.24,.008))
            if j==2: panel(P,WHITE,(0,-.119,.0085),(.189,.239),WRAP)
    box(P,SHOE,(.14,.352,.064),(.059,.049,.038))
    cable(A,CLIP,[(.117,.368,.082),(.128,.402,.059),(.156,.402,.059),(.164,.368,.082)],.003,5)


def paper_roll(width,r,tail):
    # The working roll lies crosswise so the strip unwinds over the lip.
    # Store the others end-on with the cardboard bore visible.
    with at(rot=(0,0,-Q) if tail else (Q,0,0)):
        lathe(P,'ede3ce',[(width/2,.011,.011),(width/2,r,r),(-width/2,r,r),
                          (-width/2,.011,.011)],16)
        lathe(P,'916a40',[(-width/2,.011,.011),(width/2,.011,.011)],16)
    if not tail: return
    path=[(r,.0),(r+.001,.048),(.83*r,.082),(.55*r,.106),(.16*r,.117),
          (-.076,.119),(-.118,.125),(-.143,.14)]
    def end(u,v):
        y,z=path[round(v*7)]
        return ((u-.5)*width,y+.002*u*v,z)
    for flip in (True,False): grid(P,IVORY,(1,7),end,reverse=flip)


def archive():
    # Between the top of the existing binders and the two vent returns.
    # Wood grain follows the long, rubbed front edge. No paper over vents.
    box(P,'6886a0',(0,.199,.008),(1.89,.398,.016))
    for y in (.012,.386):
        box(P,ENAMEL,(0,y,.156),(1.89,.024,.28))
        box(P,'96623b',(0,y,.302),(1.89,.024,.012))
        panel(G,lambda u,v:tint(OAK,.93+.084*sin(34*u+6*v)-.17*v),
              (0,y,.3084),(1.888,.023),steps=(20,2))
        box(A,'c6a572',(0,y+.009,.309),(1.888,.004,.003))
    for x in (-.936,-.233,.257,.936):
        box(G,TRIM,(x,.199,.156),(.018,.35,.28))
        box(A,CLIP,(x,.199,.297),(.016,.35,.005))
    # Registration side: worn buff jackets, re-used indigo spines, tabs.
    for j in range(11):
        x=-.883+j*.056
        h=.278+.013*(j%3)
        z=.176-.009*(j%2)
        color=('b88859','d7ab70','507394','e3c28c','9c603a')[j%5]
        box(P,color,(x,.024+h/2,z),(.053,h,.222))
        box(P,'eeead6',(x,.024+h,z),(.042,.003,.207))
        box(P,'815534',(x,.041,z+.112),(.051,.004,.003))
        if j%3!=1: box(P,color,(x,.029+h,z+.108),(.04,.015,.005))
    # Carbon sets, tied into packets for settlement at the end of the day.
    for j in range(4):
        with at((.005+.013*(j%2),.024+j*.063,.16),(0,.042*(j-1),0)):
            box(P,'dec4a0',(0,.0315,0),(.334,.063,.224))
            for k,color in enumerate(('99b1c3','efccad','f1e7d2')):
                box(P,color,(0,.012+k*.019,.112),(.332,.018,.003))
            for x in (-.108,.108):
                box(P,'a05738',(x,.0315,.115),(.006,.063,.004))
            if j==3:
                for x in (-.108,.108): box(P,'a05738',(x,.064,0),(.006,.002,.232))
    # Cashier: shallow cradle, reserve rolls and one in use.
    box(G,'adc4d6',(.597,.145,.156),(.662,.014,.28))
    for x in (.289,.889):
        box(P,'76593f',(x,.039,.168),(.028,.03,.123))
    for j in range(5):
        x=.353+.118*j
        with at((x,.076,.169)): paper_roll(.104,.052,False)
    for j in range(3):
        x=.371+.147*j
        with at((x,.204,.205 if j==2 else .167)): paper_roll(.104,.052,j==2)
    for z in (.161,.249):
        box(P,'886441',(.665,.158,z),(.121,.012,.009))


def office():
    # Wall faces in B01/Clinic2013. The side door ends at z=3.869.
    with at((-8.25,1.248,4.275),(0,Q,0)): record_rack()
    with at((-5.4,1.337,4.666),(0,-Q,0)): receipt_rail()
    with at((-6.963,1.451,2.02)): archive()
    # Keep even the screws and loom of the terminals in the near batch.
    # Folded leading edge of each transfer mat. Hands burnish the middle;
    # leave the smaller dark returns intact. Keep both original top planes.
    for x in (-7.44,-6.44):
        with terminal_frame(x): loom()
        box(A,'59646e',(x,1.102,5.9075),(.477,.011,.002))
        panel(A,lambda u,v:tint('dde2e1',.39+.54*sin(pi*u)+.092*sin(38*u+v)),
              (x,1.103,5.9089),(.475,.006),steps=(22,1))
    box(A,'c9c3ae',(-7,1.035,3.061),(2.37,.012,.002))
    # Clipped surface trunking to the rear vent, above the collection
    # rail, returning down the solid pier rather than across the door.
    box(P,'c7bda6',(-5.416,2.279,3.67),(.032,.046,3.3))
    box(P,'d4cbb7',(-5.416,1.782,5.294),(.032,.97,.052))
    for z in (2.411,3.642,5.261):
        box(A,'909599',(-5.434,2.279,z),(.005,.064,.018))
    for y in (1.347,2.047):
        box(A,'909599',(-5.434,y,5.294),(.005,.018,.066))
    box(P,'8d9192',(-5.42,1.27,5.294),(.04,.069,.111))

"""03 hatch. Two opaque batches: standing stock and the removable order.
Metres in the public-facing worktop frame, original work surface y=1.048.
The existing neighbourhood shader: prints=kraft, desk=cartons,
keybed=held-medicine band, forms=prescription. All four are matte.
"""
from math import sin, cos, pi
from shop import BOTH, O, Q, STEEL, WHITE, at, box, cable, grid, lathe, panel, paving, press, rod, rounded, tint

P, A, G, F = 'Grey', 'Steel', 'Enamel', 'Cotton'
EDGE, RUBBER, LINEN = 'd4c8ae', '383c35', 'ded6be'
TEAL, JADE, DARK = '296963', '81a99f', '274744'
AMBER, CAP = '65321c', 'ebdfc9'
BADGE = (4.003,.001,4.997,.33)
KRAFT = (.673,.675,.994,.994)
SCRIPT = (5.504,.504,5.994,.993)
ORIGIN = (10.009,1.048,7.15)
TRAY = (0,0,.181)


def slab(c,p,w,h,d,r,m=P):
    with at(p,(-Q,0,0)):
        press(m,c,O,(w,d,h),r,min(.003,h*.31),2)


def rim(c,y,w,d,r,t,m):
    points=[(x,y,z) for x,z in rounded(w,d,r,3)]
    cable(m,c,points+points[:1],t,7)


def decant(angle,n=18):
    # Profile and label of field_clinic.medicine(), in its standing frame.
    # Reduce the thread knurl away from the hand, not the silhouette.
    with at(O,(0,angle,0)):
        lathe(G,AMBER,[(y,r,r) for y,r in [(.112,.022),(.102,.022),(.095,.032),
              (.089,.034),(.083,.033),(.013,.033),(.007,.034),(.002,.032),(0,.027)]],n)
        rod(P,TEAL,(0,.104,0),(0,.110,0),.026,n)
        rod(P,CAP,(0,.110,0),(0,.132,0),.025,n,True)
        for i in range(n):
            with at(O,(0,2*pi*i/n,0)):
                box(P,'ede7d7',(0,.121,.025),(.002,.017,.002))
        lathe(P,WHITE,[(.076,.03345,.03345),(.022,.03345,.03345)],n,BADGE,(-3.114,3.114))


def refill():
    # Held by the existing 1.5525–1.6055 m transom, just behind the pane.
    box(P,'dedfd0',(.781,.531,-.072),(.544,.04,.292))
    box(A,STEEL,(.781,.557,-.209),(.541,.034,.019))
    for i,(x,turn) in enumerate([(.63,.24),(.752,-.36),(.91,1.48)]):
        with at((x,.551,-.056-.026*i),O,(1.15,1.29 if not i else 1.14,1.15)):
            decant(turn,14)


def envelopes():
    # Spring-steel slip divider and two short runs of stock. The prescription
    # copy sits in the front of the file, away from Chen's reading copy.
    with at((-.809,0,.155)):
        slab(DARK,(0,.005,0),.507,.01,.084,.009,G)
        for s in BOTH:
            box(A,STEEL,(s*.247,.054,0),(.009,.091,.082))
        box(P,TEAL,(0,.065,-.037),(.495,.119,.01))
        box(G,TEAL,(0,.031,.038),(.491,.049,.01))
        rod(A,STEEL,(-.249,.071,.035),(.249,.071,.035),.004,8)
        box(A,STEEL,(.01,.071,0),(.005,.125,.073))
        for i in range(4):
            h=.188-.007*i
            for s in BOTH:
                x=s*.125+.003*sin(i*3.+s)
                z=-.021+i*.012
                box(F,EDGE,(x,.01+h*.5,z),(.207,h,.0118))
                if i==3:
                    panel(P,WHITE,(x,.01+h*.5,z+.00625),(.206,h-.001),KRAFT if s<0 else SCRIPT)
                    if s<0: panel(P,WHITE,(x,.121,z+.0067),(.157,.039),BADGE)
    # Bundled flat paper bags: staggered mouths, double-fold bottom, a
    # narrow return of the sealing strip and two tensioned elastic bands.
    with at((-.788,0,.304),(0,-.056,0)):
        for i in range(5):
            x=sin(i*2.)*.0035
            with at((x,.009*i,0)):
                box(F,'c2a172',(0,.0045,0),(.268,.009,.164))
                box(F,'89603b',(0,.004,.082),(.262,.001,.001))
                box(F,'d2b17d',(0,.006,.083),(.264,.003,.002))
        paving(F,WHITE,(x,.0453,0),(.268,.164),KRAFT)
        box(F,'d8bc89',(x,.046,.072),(.265,.001,.024))
        paving(F,WHITE,(x,.0458,-.004),(.169,.042),BADGE)
        for s in BOTH:
            box(F,TEAL,(s*.099,.023,0),(.008,.046,.17))
            box(F,'528779',(s*.099,.0467,0),(.008,.0015,.17))


def bench():
    with at(ORIGIN,(0,-Q,0)):
        refill()
        envelopes()
        with at(TRAY):
            # Pressed enamel insert and folded aluminium lip. The floor
            # of the tray is 20 mm above the stone; the heel sits on it.
            slab(RUBBER,(0,.002,0),.531,.004,.282,.033)
            slab(DARK,(0,.007,0),.549,.008,.294,.034,G)
            slab(JADE,(0,.015,0),.558,.01,.306,.035,G)
            rim(TEAL,.023,.541,.289,.032,.009,G)
            rim(STEEL,.031,.542,.29,.032,.0035,A)
            # A few short chips at the public edge, no marker or light.
            for x,w in [(-.178,.024),(-.143,.007),(.107,.039)]:
                rod(A,STEEL,(x,.024,.153),(x+w,.024,.153),.0016,5)


def carton(i):
    # The two deck and two batch prints are complete ImageGen faces.
    # Top runs away from the recipient. Fold the cuffs around the ends.
    x=3+.5*i
    top=(x+.004,.006,x+.495,.661)
    face=(x+.004,.679,x+.495,.995)
    side=('89382c','285c57')[i]
    press(P,EDGE,(0,.028,0),(.15,.056,.106),.003,.0017,1)
    paving(P,WHITE,(0,.0566,0),(.148,.104),top)
    panel(P,WHITE,(0,.028,.0534),(.148,.054),face)
    for s in BOTH:
        with at((s*.075,0,0),(0,s*Q,0)):
            box(P,side,(0,.008,.0003),(.101,.014,.001))
            box(F,LINEN,(0,.047,.0004),(.098,.015,.001))
            box(P,'98886f',(0,.039,.0009),(.098,.001,.001))
            # A tamper strip crosses the tucked flap and the top fold.
            panel(F,'ebd9b5',(0,.045,.0016),(.023,.022))
            paving(F,'ebd9b5',(0,.057,-.004),(.023,.011))


def issue():
    with at(ORIGIN,(0,-Q,0)), at(TRAY):
        # One shallow removable liner for the two cartons and a stoppered
        # bottle. AO is baked onto the paper under their real footprints.
        box(F,EDGE,(0,.021,0),(.472,.002,.231))
        paving(F,'f1ecd6',(0,.02225,0),(.472,.231),steps=(27,13))
        with at((-.19,.02235,-.005)):
            decant(-.16,22)
        for i,(x,z,angle) in enumerate([(-.064,.022,.047),(.115,-.006,-.097)]):
            with at((x,.02235,z),(0,angle,0)):
                carton(i)

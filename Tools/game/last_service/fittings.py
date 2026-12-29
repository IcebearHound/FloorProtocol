"""Hardware shared across platform, furnace, hospital and intake."""
from shop import *

JADE = '347567'
COAL = '32373b'
GILT = 'e6b956'
MINT = 'aee9da'
ORANGE = 'e5851b'


def studs(p, size, r=.012):
    x,y,z = p
    for s in BOTH:
        for t in BOTH:
            a = (x+s*size[0]*.5,y+t*size[1]*.5,z)
            rod('Steel',STEEL,a,V(a)+Z*r*.45,r,6,True)


def flange(p, r, color=STEEL, n=8, metal='Steel'):
    x,y,z = p
    rod(metal,color,(x,y,z-r*.088),(x,y,z+r*.088),r,22,True)
    ring('Oil',INK,(x,y,z+r*.093),r*.713,r*.039,22)
    for j in range(n):
        a = tau*j/n
        at1 = (x+r*.844*sin(a),y+r*.844*cos(a),z+r*.071)
        rod('Steel',WHITE,at1,V(at1)+Z*r*.107,r*.071,6,True)


def wheel(color='ffb529', source='Oil'):
    ring(source,color,O,.297,.037,36,9)
    ring('Brass',WHITE,(0,0,-.005),.281,.014,36)
    for i in range(6):
        with at(rot=(0,0,i*pi/3)):
            cable(source,color,[(0,.032,.051),(.027,.157,.026),(0,.296,0)],[.027,.018,.03],8,smooth=3)
            ball('Steel',STEEL,(0,.273,.013),.013,7,4)
    flange((0,0,.066),.094,n=6)
    rod('Oil',INK,(0,0,-.222),(0,0,.087),.049,8,True)
    rod(source,color,(0,0,.079),(0,0,.094),.037,8,True)
    # Knurled brass handle on one spoke makes each revolution visible.
    rod('Brass',WHITE,(0,.284,0),(0,.284,.136),.022,8,True)
    rod('Oil',COAL,(0,.284,.059),(0,.284,.13),.028,8,True)


def pressure(p,r,angle=.54):
    with at(p,scale=r):
        rod('Enamel',WHITE,(0,0,-.32),O,1.,24,True)
        rod('Paper',IVORY,(0,0,-.016),(0,0,.049),.932,24,True)
        ring('Steel',WHITE,(0,0,.073),.949,.089,24,7)
        for j in range(17):
            with at(rot=(0,0,2.28-j*.285)):
                box('Paper',RED if j>=13 else INK,(0,.752,.059),(.031,.186 if j%4 else .26,.014))
        with at(rot=(0,0,-angle)):
            box('Oil',RED,(0,.26,.083),(.048,1.05,.042))
        rod('Brass',WHITE,(0,0,.067),(0,0,.122),.117,8,True)


def vent(p, size, c=WHITE, lit=False):
    w,h=size
    with at(p):
        press('Steel','92908c',(0,0,-.029),(w+.058,h+.058,.048),.028)
        press('Oil',INK,O,(w,h,.022),.014)
        panel('Scale',c,(0,0,.013),size,BR)
        if lit:
            for i in range(5):
                panel('Furnace','fb5717',(0,h*(.408-i*.059),.017),(w*.901,.017))


def warning(p, size, color=ORANGE, n=7):
    x,y,z=p
    w,h=size
    panel('Oil',INK,p,(w,h))
    for i in range(n):
        ox=x+w*((i+.5)/n-.5)
        grid('Paper',color,(1,1),lambda u,v:(ox+((u-.5)*.537+(.5-v)*.46)*w/n,
                                            y+(.5-v)*h,z+.002))


def first_aid(p, w, color=RED):
    x,y,z=p
    for a,b in ((.316,1.),(1.,.316)):
        panel('Paper',color,(x,y,z), (w*a,w*b))
        z+=.0011


def strip(p, w, live=True, color=MINT, hang=0.):
    # Small guard, ceramic ends, reflector, two distinct tubes well clear
    # of the reflector. Mounting hardware can never share a lit face.
    with at(p):
        box('Enamel',WHITE,(0,.068,0),(w+.127,.065,.269))
        box('Steel',STEEL,(0,.034,0),(w,.019,.241))
        for s in BOTH:
            box('Rubber',COAL,(s*(w*.5+.026),.014,0),(.069,.088,.257))
            if hang:
                rod('Steel',STEEL,(w*.397*s,.098,0),(w*.397*s,hang+.1,0),.009,6)
            rod('Lamp' if live else 'Steel',color if live else STEEL,(-w*.5,0,s*.062),(w*.5,0,s*.062),.023,8)
            with at((0,.025,s*.132),(s*.172,0,0)):
                box('Steel',WHITE,O,(w,.078,.016))


def grille(p, w, h, n=8):
    x,y,z=p
    panel('Rubber',BLACK,p,(w,h))
    for i in range(n):
        with at((x,y+h*(.5-(i+.5)/n),z+.022),(.437,0,0)):
            box('Steel','b8b1a1',O,(w,.558*h/n,.027))


def raceway(p, length, color=INK):
    # Long service run along Z, with a slightly different sag in each cable.
    x,y,z=p
    for s in BOTH:
        box('Enamel',STEEL,(x+s*.147,y,z),(.039,.122,length))
    for i in range(5):
        sag = rand(.023,.179)
        cable('Rubber',color if i!=3 else RUST,
              [(x+.045*(i-2),y+.015-sag*abs(sin(j*pi/4)),z+(j/8-.5)*length) for j in range(9)],
              rand(.014,.026),6)
    for i in range(3):
        box('Steel',STEEL,(x,y-.084,z+(i-1)*length*.5),(.388,.046,.056))


def lead(p, end, drop, r=.01, color=INK):
    cable('Rubber',color,[V(p).lerp(V(end),j/12)-Y*drop*sin(j*pi/12) for j in range(13)],r,6)


def valve():
    wheel('ffb328','Beacon')


def manifold():
    # The housing is anchored to the car; only the wheel turns.
    press('Enamel',WHITE,(0,0,-.461),(.79,1.371,.452),.087,.035)
    press('Steel',STEEL,(0,0,-.257),(.727,1.211,.122),.047,.023)
    press('Rubber',INK,(0,0,-.189),(.657,.99,.047),.127)
    flange((0,0,-.132),.282)
    ring('Brass',WHITE,(0,0,-.094),.198,.022,24)
    for s in BOTH:
        cable('Oil',RUST,[(s*.212,-1.183,-.384),(s*.212,-.746,-.384),
              (s*.214,-.368,-.346),(s*.151,-.181,-.239)],.071,12,smooth=3)
        cable('Steel',WHITE,[(s*.447,-.659,-.52),(s*.417,-.499,-.163),
              (s*.419,.584,-.153),(s*.416,.734,-.514)],.023,8,smooth=3)
        with at((s*.214,-.79,-.384),(Q,0,0)):
            flange(O,.103,n=6)
    pressure((-.189,.433,-.109),.118)
    pressure((.169,.433,-.109),.098,-.711)
    warning((0,-.541,-.181),(.646,.072))
    press('Oil','2d2722',(0,.742,-.198),(.729,.197,.067),.031)
    studs((0,.742,-.162),(.648,.123))
    for s in BOTH:
        panel('Beacon','ffba35',(s*.318,.741,-.154),(.026,.076))

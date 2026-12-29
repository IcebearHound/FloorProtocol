"""Below the flood line. Through the shutters of No. 7 furnace."""
from fittings import *

MUCUS = '631d1a'


def lamprey():
    # One skin from collar to tail, including the lateral line & membranes.
    # The material bends the entire specimen, not a collection of spheres.
    def radius(t):
        return .293*(1.-t)**.743+.041*exp(-((t-.107)/.105)**2)+.006
    def hide(u,v):
        a=tau*v
        r=radius(u)
        return (sin(a)*r,cos(a)*r*.92,-.121-u*4.563)
    for i in range(5):
        for j in range(2):
            def section_scale(u,v):
                return hide((u+i)/5.,(v+j)/2.)
            grid('Fin',WHITE,(10,14),section_scale,BR if not j else (BR[0],BR[3],BR[2],BR[1]))
    # Raised dorsal comb and broken web fins behind the gills.
    for i in range(19):
        t=.087+i*.042
        r=radius(t)
        a=hide(t,0)
        b=V(a)+V((0,r*rand(.42,1.06),-.187))
        c=V(hide(t+.042,0))
        cable('Gill','34615b',[V(a)-Y*.021,b],[.015,.001],6)
        grid('Fin','889c91',(3,2),lambda u,v:V(a).lerp(c,v).lerp(b,u))
    for s in BOTH:
        for j in range(4):
            with at((s*.241,.062,-.671-j*.074),(.033,0,s*(.31*j-.711))):
                def membrane(u,v):
                    return (s*(.527*u+.006*sin(v*33)),.388*u*(.5-v),-.714*u-.278*v+.067*sin(21*v)*u)
                grid('Fin','bed9cb',(8,14),membrane,reverse=s>0)
                for i in range(4):
                    cable('Gill','58767a',[membrane(u,i/4) for u in (0.,.3,.6,1.)],[.016,.014,.008,.002],5)
        for i in range(5):
            z=.103-i*.139
            cable('Gill','542120',[(s*.144,.201,z-.044),(s*.307,.128,z),
                  (s*.345,0,z+.038),(s*.294,-.134,z+.007),(s*.19,-.202,z-.042)],
                  [.013,.033,.041,.031,.009],8,smooth=3)
            cable('Fin','aac4b3',[(s*.171,.231,z-.057),(s*.348,.098,z-.019),
                  (s*.357,-.03,z),(s*.22,-.222,z-.06)],[.018,.041,.034,.006],7,smooth=3)
        for i in range(17):
            u=.073+i*.048
            x,y,z=hide(u,.174*s)
            r=radius(u)
            ball('Pearl',pick(['549295','55d3ce','4f8386']),(x,y,z),(.052*r,.043*r,.132*r),6,4)
        # Tiny, blind, almost human eye grown over by a fold of skin.
        with at((s*.231,.151,.154),(0,s*.852,-s*.346)):
            ball('Gill','153032',O,(.086,.058,.06),14,8)
            ring('Pearl','91d5b9',(0,0,.044),(.048,.029),.006,15)
            ball('Gill',BLACK,(0,0,.055),(.036,.02,.01),10,6)
            ball('Pearl','c8e9cb',(.014,.007,.062),.007,6,4)
        for j in range(3):
            start=V((s*(.17+.051*j),-.171-.027*j,.273-j*.091))
            cable('Gill','213537',[start,start+V((s*.167,-.141,.21)),
                  start+V((s*.387,-.278,.093)),start+V((s*.56,-.439,-.142)),
                  start+V((s*.62,-.311,-.38))],[.027,.022,.015,.008,.001],7,smooth=4)
    with at(rot=(Q,0,0)):
        lathe('Fin',WHITE,[(.334,.269,.235),(.287,.299,.266),(.221,.316,.292),
            (.105,.321,.31),(-.039,.298,.285),(-.182,.299,.266)],36)
        lathe('Gill',MUCUS,[(.393,.207,.193),(.344,.281,.263),(.269,.254,.237),
              (.196,.18,.157),(.093,.144,.127),(.015,.081,.074),(-.067,.003,.003)],
              39,pleat=lambda a,v:(.009*sin(a*16),.011*cos(a*8-v*6),.012*sin(a*16)))
    # Irregular staggered teeth on three rings, curling inwards.
    for i in range(3):
        n=31-6*i
        r=.267-.057*i
        z=.333-.095*i
        ring('Gill',('75463a','732521','220f10')[i],(0,0,z),(r,r*.937),.037-i*.007,44,9)
        for j in range(n):
            a=tau*(j+i*.371+rand(-.156,.156))/n
            x,y=cos(a),sin(a)*.921
            l=rand(.056,.128)*(1.-.127*i)
            d=rand(.014,.024)
            cable('Gill',lambda u,v:tint('e3d6a9',.317+v*.653),
                  [(x*r,y*r,z+.012),(x*(r-.026),y*(r-.026),z+.069),
                   (x*(r-l*.74)-y*.016,y*(r-l*.74)+x*.016,z+.117),
                   (x*(r-l),y*(r-l),z+.095)],[d,d*.765,d*.356,.0011],6,smooth=2)
    ball('Gill','0a0608',(0,0,.046),(.128,.12,.041))


def furnace():
    # A cast-iron inspection port has grown tendons between the shutters.
    flange((0,0,-.226),1.319,n=24)
    for r,t,c in ((1.294,.072,'485253'),(1.147,.076,'907362'),(1.033,.043,'4e4d49'),(.849,.061,'625247')):
        ring('Steel',c,(0,0,-.039),r,t,63)
    for i in range(32):
        with at(rot=(0,0,i*tau/32)):
            box('Steel','988b77',(0,1.322,-.04),(.117,.17,.143))
            rod('Steel',WHITE,(0,1.19,-.061),(0,1.19,.073),.04,7,True)
            with at((0,.798,0),(0,-.594,.278)):
                press('Scale','d49367',O,(.274,.561,.083),.049,.023)
                panel('Furnace','f58027',(-.111,.019,.049),(.018,.341))
                rod('Brass',WHITE,(0,.19,.022),(0,.19,.083),.047,8,True)
            a=.185*sin(i*7)
            cable('Oil','47120d',[(0,1.019,.003),(a,.881,.201),
                  (a*.7,.661,.338),(a+.097,.44,.284)],[.061,.059,.047,.01],7,smooth=3)
        if i%2==0:
            with at(rot=(0,0,i*tau/32+.03)):
                cable('Enamel','b49787',[(0,1.28,-.156),(.151,1.504,-.124),
                      (.004,1.823,-.605),(.359,rand(2.36,3.51),-1.403)],[.107,.084,.106,.133],9,smooth=3)
    ball('Oil','260d06',(0,0,.031),(.824,.816,.334),35,22)
    ring('Furnace','ec430c',(0,0,.186),.748,.028,49)
    for i in range(23):
        with at(rot=(0,0,i*tau/23)):
            cable('Oil','872416',[(0,.764,.176),(.094,.642,.257),
                  (-.07,.493,.327),(0,.328,.349)],.014,6,smooth=3)


def eye():
    # The pupil is literally a draught vent: the blades open before a pulse.
    ball('Furnace','ff7221',(0,0,.111),(.496,.491,.199),36,21)
    for j in range(3):
        ring('Oil','923419',(0,0,.239-j*.028),.39+j*.035,.019,36)
    for i in range(32):
        with at(rot=(0,0,i*tau/32)):
            cable('Oil',pick(['9a270c','b7350b','7d2c11']),[(0,.413,.234),(.013,.32,.269),(.011,rand(.166,.274),.296)],
                  [.015,.009,.001],5)
    ring('Lamp','ffe386',(0,0,.302),.206,.016,32)
    ball('Oil','0d0807',(0,0,.317),(.184,.184,.041),23,11)
    for j in range(5):
        box('Enamel','994122',((j-2)*.064,0,.356),(.013,.274,.01))


MODELS={'flood':lamprey,'kiln':furnace,'iris':eye,'valve':valve,'manifold':manifold}

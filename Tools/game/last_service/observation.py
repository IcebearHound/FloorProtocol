"""Fabrication set C. All apertures have real depth and finished returns.
An inverted visitors' floor fits above the observation shaft, not on a card.
"""
from fittings import *
from checkpoint import sign, talk, lens, BLUE, DEEP, BONE, PORCELAIN, ALLOY, YELLOW
from service_marks import CUT, uv

BAND='234e8d'
WINE='9a3324'
FAWN='ae805d'
LACQUER='eae6d9'
PANE='ecf3ff'


PLATES=('line','return','records','compare','well','file','supply','guard',
        'kitchen','phone','cabinet','stairs')


def municipal(key):
    y,x=divmod(PLATES.index(key),2)
    rows=[0,164,324,475,619,762,887]
    return ((x*887+4)/1774,(rows[y]+4)/887,(x*887+883)/1774,(rows[y+1]-4)/887)


def legend(key,p,w,pad=.012):
    if key in PLATES:
        h=w*(.171 if key!='file' else .195)
        ink,trim='Municipal',municipal(key)
    else:
        _,_,sw,sh=CUT[key]
        h=w*(sh-12)/(sw-12)
        ink,trim='Civic',uv(key)
    if pad:
        press('Steel',ALLOY,V(p)-Z*(pad+.002),(w+pad*2,h+pad*2,2*pad),pad,pad*.3)
    panel(ink,WHITE,p,(w,h),trim,(5,2))


def ticket(p,w=.24,name='transfer'):
    _,_,sx,sy=CUT[name]
    paving('Civic',WHITE,p,(w,w*(sy-12)/(sx-12)),uv(name))


def pull(p,w=.167):
    x,y,z=p
    for a in BOTH:
        rod('Steel',WHITE,(x+w*a,y,z),(x+w*a,y,z+.055),.013,8)
    rod('Steel',ALLOY,(x-w-.009,y,z+.057),(x+w+.009,y,z+.057),.012,8,True)


def steel_seats(p,n):
    # Ribbed blue shells on a single slot beam. The common front corner
    # follows the same 589 mm pitch as the seats downstairs.
    w=n*.589
    with at(p):
        box('Steel',COAL,(0,.318,0),(w-.12,.075,.108))
        for side in BOTH:
            x=(w*.5-.237)*side
            rod('Steel',WHITE,(x,.037,0),(x,.322,0),.046,9)
            box('Steel',ALLOY,(x,.028,0),(.084,.056,.576))
        for i in range(n):
            with at((.589*(i-(n-1)*.5),0,0)):
                for s in BOTH:
                    box('Steel',ALLOY,(s*.19,.359,0),(.038,.043,.451))
                with at((0,.399,0),(-Q,0,0)):
                    press('Steel',ALLOY,O,(.561,.546,.059),.054)
                    press('Oil',BAND,(0,0,.031),(.522,.482,.027),.05)
                with at((0,.692,-.271),(-.155,0,0)):
                    press('Steel',WHITE,O,(.565,.525,.047),.083)
                    press('Grey','4167ae',(0,0,.022),(.511,.477,.038),.076)
                    for j in range(5):
                        box('Rubber',DEEP,(0,j*.028-.09,.043),(.344,.008,.005))
                for x in [-.29,.29] if not i else [.29]:
                    cable('Steel',WHITE,[(x,.33,.047),(x,.534,.161),(x,.602,.14),
                                        (x,.606,-.126),(x,.565,-.212),(x,.314,-.17)],.016,7)


def cell():
    """A sealed interview cubicle on the existing 2500 mm concrete bed."""
    box('Rubber',INK,(0,.046,0),(2.666,.086,2.666))
    box('Grey',PORCELAIN,(0,.383,0),(2.557,.048,2.557))
    for i in range(4):
        with at(rot=(0,Q*i,0)):
            box('Steel',ALLOY,(0,.232,1.268),(2.608,.294,.085))
            box('Grey',DEEP,(0,.258,1.312),(2.594,.171,.011))
            box('Grey',BONE,(0,.537,1.25),(2.58,.341,.122))
            box('Steel',ALLOY,(0,.714,1.251),(2.628,.061,.161))
            box('Rubber',INK,(0,.748,1.25),(2.513,.026,.065))
            box('Steel',ALLOY,(0,2.356,1.25),(2.661,.121,.213))
            box('Grey',BLUE,(0,2.475,1.25),(2.582,.128,.14))
            box('Rubber',DEEP,(0,2.547,1.25),(2.603,.067,.104))
            rod('Lamp','fff6e8',(-.879,2.429,1.162),(.879,2.429,1.162),.015,8)
            box('Steel',ALLOY,(1.25,1.505,1.25),(.122,2.119,.122))
            panel('Glass',PANE,(0,1.529,1.251),(2.451,1.58))
            for y in [1.046,1.092,2.204]:
                panel('Paper',WHITE,(0,y,1.257),(2.47,.013))
            for s in BOTH:
                box('Steel',ALLOY,(s*.62,1.528,1.25),(.042,1.594,.068))
                box('Rubber',INK,(s*1.148,1.528,1.25),(.067,1.607,.075))
                for h in [.866,2.163]:
                    press('Steel',WHITE,(s*1.139,h,1.298),(.182,.1,.03),.012)
                    studs((s*1.14,h,1.315),(.12,.048),.006)
                grille((s*.874,.525,1.317),.477,.201,5)
            if i==1:
                pull((.476,1.137,1.297),.097)
                with at((-.313,1.558,1.25)): talk()
            if i==3:
                # Floor-to-floor pneumatic communication tube.
                rod('Steel',ALLOY,(-.803,.013,1.415),(-.803,2.616,1.415),.067,12)
                for y in [.15,1.09,2.027]:
                    rod('Grey',DEEP,(-.803,y,1.415),(-.803,y+.066,1.415),.089,14)
                pressure((-.803,1.71,1.515),.118)
            if i in [0,2]:
                legend('well',(0,.54,1.339),1.072)
                for s in BOTH:
                    press('Oil',INK,(s*1.25,1.942,1.324),(.082,.575,.047),.018)
                    box('Dial','ffb442',(s*1.25,1.944,1.352),(.035,.49,.016))
            for j in range(-3,4):
                box('Steel',ALLOY,(j*.347,.278,1.326),(.228,.013,.021))
            # Non-slip border around the observation pit.
            paving('Oil',BAND,(0,.006,1.482),(3.002,.073))
    for i in range(2):
        box('Steel',DEEP,(0,2.557,i*1.834-.917),(2.441,.065,.041))


R=3.48
K=sqrt(2)-1


def ocular():
    # Shell of the original octagon in shaft coordinates. A real aperture:
    # neither the optical well nor the moving blinds require a subviewport.
    perimeter=[(-4,-7),(3,-7),(7,-3),(7,3),(3,7),(-4,7),(-7,4),(-7,-4)]
    inside=[(-K,-1),(K,-1),(1,-K),(1,K),(K,1),(-K,1),(-1,K),(-1,-K)]
    for i in range(8):
        a,b=perimeter[i-1],perimeter[i]
        h,j=inside[i-1],inside[i]

        def face(u,v):
            return (mix(mix(a[0],b[0],u)*1.005,mix(h[0],j[0],u)*R,v),0.,
                    mix(mix(a[1],b[1],u)*1.005,mix(h[1],j[1],u)*R,v))

        grid('Grey','c7c3bc',(7,5),face,lambda u,v:(face(u,v)[0]*.33,face(u,v)[2]*.33))
        for offset in [.28,.65]:
            line('Steel',ALLOY,V(face(0,offset))-Y*.035,V(face(1,offset))-Y*.035,.068,.09)
        line('Grey',DEEP,V(face(0,0))-Y*.115,V(face(0,1))-Y*.115,.164,.259)
        with at(rot=(0,i*pi/4,0)):
            box('Steel',DEEP,(0,.002,R),(2*K*R+.041,.397,.118))
            box('Grey',BLUE,(0,-.17,R+.103),(2*K*R+.083,.266,.297))
            box('Steel',ALLOY,(0,-.327,R+.136),(2*K*R+.228,.065,.356))
            box('Rubber',INK,(0,-.366,R+.131),(2*K*R-.07,.026,.211))
            rod('Lamp','ffddb9',(-1.05,-.37,R+.094),(1.05,-.37,R+.094),.027,8)
            for x in [-1.02,1.02]:
                box('Steel',ALLOY,(x,-.375,R+.147),(.041,.11,.267))
            for x in [-.64,.64]:
                box('Rubber',COAL,(x,-.042,R+1.44),(1.174,.076,.536))
                for j in range(6):
                    box('Steel',ALLOY,(x,-.098,R+1.223+j*.084),(1.055,.081,.036))
    # Central suspension spine for the original inspection tube.
    box('Steel',DEEP,(0,-.14,0),(.97,.27,7.104))
    for x in [-.43,.43]:
        box('Steel',ALLOY,(x,-.277,0),(.083,.069,7.272))
    for i in range(15):
        box('Grey',BONE,(0,-.278,-3.047+i*.435),(.646,.036,.334))
    for s in BOTH:
        rod('Steel',ALLOY,(s*.297,-.326,-3.773),(s*.297,-.326,3.773),.024,8)


def louvre():
    # 580 mm louvre, centred on its axle. Length trimmed to the lightwell.
    box('Grey','c8c6c0',O,(1.,.049,.591))
    for side in BOTH:
        box('Steel',DEEP,(0,0,.279*side),(1.,.101,.032))
    box('Grey','a4a6a9',(0,-.029,0),(.97,.014,.414))
    box('Steel',ALLOY,(0,.049,0),(1.,.079,.079))


def gallery():
    """A second, discontinuous night shift looks down from the service gallery."""
    for i in range(8):
        with at(rot=(0,pi+i*pi/4,0)):
            z=-R-.478
            box('Grey',LACQUER,(0,.354,z),(3.421,.828,.179))
            box('Steel',DEEP,(0,2.983,z),(3.419,.655,.196))
            box('Grey',BAND,(0,.694,z+.096),(3.335,.093,.065))
            box('Rubber','1c2029',(0,1.716,z-.496),(4.014,2.206,.024))
            for s in BOTH:
                box('Grey',BONE,(s*1.617,1.58,z+.16),(.234,3.168,.556))
                box('Steel',DEEP,(s*1.618,1.58,z+.452),(.128,3.168,.075))
                rod('Steel',ALLOY,(s*1.247,.069,z+.569),(s*1.247,1.123,z+.569),.028,8)
            for k in range(3):
                x=(k-1)*.961
                panel('Glass',PANE,(x,1.673,z+.045),(.971,1.988))
                box('Steel',ALLOY,(x-.478,1.723,z+.099),(.069,2.08,.124))
                box('Grey','b6c8df',(x,1.341,z-.107),(.927,.05,.423))
                if (i+k)%3==1:
                    for j in range(5):
                        box('Paper',pick([BONE,FAWN,BAND]),(x-.25+j*.097,1.573,z-.141),(.08,.421,.24))
                for j in range(4 if (i+k)%4 else 10):
                    box('Grey',PORCELAIN,(x,2.603-j*.144,z-.014),(.945,.071,.091))
            for y in [.37,.756,1.1]:
                rod('Steel',BRASS if y==1.1 else ALLOY,(-1.453,y,z+.552),(1.453,y,z+.552),.036,9)
            if not i%2:
                strip((0,2.599,z-.236),1.764,True,'fff4e6')
                with at((0,.357,z+.239)):
                    legend('line',O,1.988)
            else:
                grille((0,.393,z+.116),2.21,.38,6)
            box('Steel',ALLOY,(0,3.12,z+.236),(3.228,.129,.67))
            box('Rubber',COAL,(0,.019,z+.279),(3.225,.238,.681))
            box('Grey',BLUE,(0,-.072,z+.522),(3.04,.231,.237))


def upper():
    # Authored right way up. The assembly, including the unfallen paper
    # and the repeated queue footprint, is bolted *upside down* in the well.
    box('Grey','f2ede4',(0,-.094,0),(8.,.188,8.))
    for i in range(-6,7):
        paving('Rubber','76777e',(i*.6,.005,0),(.017,7.794))
        paving('Rubber','76777e',(0,.005,i*.6),(7.794,.017))
    for side in BOTH:
        with at((side*1.88,0,0),(0,-side*Q,0)):
            steel_seats(O,5)
            steel_seats((0,0,-.976),5)
            for i in range(6):
                ticket((rand(-1.6,1.6),.012+i*.001,rand(.42,1.09)),rand(.17,.235))
    for z in [-2.07,2.07]:
        steel_seats((0,0,z),3)
    paving('Paper',BAND,(0,.012,0),(.243,3.879))
    for j in range(4):
        for side in BOTH:
            with at((side*.064,.016,-1.684+j*.916),(0,side*.72,0)):
                paving('Paper',WHITE,O,(.042,.164))
    for x in [-1.19,1.19]:
        rod('Steel',ALLOY,(x,.01,-2.388),(x,1.27,-2.388),.037,9)
    box('Grey',DEEP,(0,1.112,-2.407),(2.77,.44,.095))
    with at(rot=(pi,0,0)):
        panel('Municipal',WHITE,(0,-1.112,2.459),(2.716,.388),municipal('line'))


MODELS={'check_cell':cell, 'check_ocular':ocular, 'check_gallery':gallery,
        'check_louvre':louvre, 'check_upper':upper}

"""HY-07 feeder sets. +Z is the operator aisle; all dimensions metres.
The pump skid centres align with the original 302 mm header risers. Keep
the two independent handwheel instruments proud of the cage at z=.92.
"""
from clinical import *
from fittings import flange, grille, pressure, warning, strip

BALTIC='315dad'
CERULEAN='4281ce'
PLATE='9bbedb'
CADMIUM='f1ad23'
PRIMER='b65729'
DIESEL='e0a62b'
LIVERY='e6ded0'
IRON='434852'
ORANGE='e4591e'
ROCK='aba39a'
POINT='e5e2dd'
FLEX='221e1e'
BELT='272b35'


def skid(w,d,y):
    # Two longitudinal channels over neoprene isolation shoes.
    box('Grey',IRON,(0,y+.132,0),(w,.123,d))
    box('Grey',ALLOY,(0,y+.204,0),(w-.054,.027,d-.024))
    for s in BOTH:
        z=s*(d*.5-.092)
        box('Steel',FERROUS,(0,y+.103,z),(w,.156,.142))
        with at((0,y+.119,s*(d*.5+.007)),(0,0 if s>0 else pi,0)):
            warning((0,0,0),(w-.15,.073),CADMIUM,17)
        for j in range(4):
            x=(j-1.5)*(w-.229)/3
            rod('Rubber',FLEX,(x,y,z),(x,y+.083,z),.067,10,True)
            rod('Steel',ALLOY,(x,y+.209,z),(x,y+.237,z),.044,10,True)
            rod('Steel',CHROME,(x,y+.211,z),(x,y+.254,z),.025,6,True)


def lug(x,y,z,d):
    for s in BOTH:
        box('Oil',BALTIC,(x,y,z+s*d),(.108,.201,.084))
    box('Oil',CERULEAN,(x,y-.079,z),(.149,.059,d*2+.164))
    for s in BOTH:
        rod('Steel',PEWTER,(x,y-.053,z+s*(d+.044)),(x,y-.027,z+s*(d+.044)),.026,6,True)


def motor(length=.902):
    # Axis +X. Individual longitudinal cooling ribs and a screened fan.
    r=length*.342
    dx=.5*length
    rod('Oil',BALTIC,(-dx,0,0),(dx,0,0),r,26,True)
    for j in range(27):
        with at(rot=(tau*j/27,0,0)):
            box('Oil',CERULEAN,(-.013,r+.019,0),(length-.216,.046,.018))
    for s in BOTH:
        x=(dx-.069)*s
        rod('Oil',CERULEAN,(x-.035,0,0),(x+.035,0,0),r+.028,28,True)
        with at((x+s*.032,0,0),(0,s*pi*.5,0)):
            for j in range(8):
                y,z=.289*cos(tau*j/8),.289*sin(tau*j/8)
                rod('Steel',CHROME,(y,z,0),(y,z,.027),.018,6,True)
    with at((dx,0,0),(0,pi*.5,0)):
        ring('Oil',BALTIC,O,r*.901,.028,26)
        rod('Rubber',BELT,(0,0,.0),(0,0,.019),r*.83,24,True)
        for j in range(-5,6):
            y=j*.041
            w=1.94*sqrt((r*.86)**2-y*y)
            box('Steel',SILVER,(0,y,.031),(w,.016,.023))
    press('Oil',BALTIC,(.0,.318,.027),(.365,.212,.332),.024)
    box('Steel',PLATE,(.0,.429,.027),(.374,.029,.347))
    rod('Grey',FLEX,(.021,.354,.133),(.021,.354,.274),.039,9,True)
    cable('Rubber',FLEX,[(.021,.354,.253),(.024,.354,.411),(.147,.071,.489),
          (.264,-.308,.474),(.296,-.526,.402)],.022,8,smooth=3)
    rod('Grey',IRON,(.296,-.541,.402),(.296,-.432,.402),.041,8,True)
    box('Steel',SILVER,(-.103,.052,r+.058),(.283,.157,.015))
    for j in range(5):
        box('Paper',IRON,(-.117,.108-.025*j,r+.066),(.209-.017*(j%3),.005,.002))


def cage():
    # Angle-iron frame behind the existing front stiles and lifting eyes.
    for s in BOTH:
        x=1.199*s
        box('Steel',IRON,(x,.997,-.761),(.068,1.651,.076))
        for h in [.247,1.761]:
            box('Steel',SILVER,(x,h,.037),(.071,.084,1.667))
        for j in range(6):
            box('Steel',IRON,(x,.58+j*.124,-.512),(.034,.042,.493))
        line('Steel',ALLOY,(x,.238,-.712),(x,1.647,-.118),.036,.039)
    box('Steel',IRON,(0,1.741,-.76),(2.45,.156,.083))
    for j in range(6):
        x=(j-2.5)*.39
        box('Steel',IRON,(x,1.802,.016),(.053,.033,1.523))
    for x in [-1.084,-.133]:
        box('Steel',ALLOY,(x,1.253,.804),(.052,1.003,.074))
        rod('Steel',IRON,(x,1.33,.821),(x,1.33,.981),.031,10,True)
    box('Grey',FLEX,(-.6,1.39,.793),(.979,.851,.197))
    box('Steel',ALLOY,(-.6,1.41,.878),(.991,.811,.077))
    for x in [.177,1.103]:
        box('Steel',ALLOY,(x,1.586,.84),(.055,.341,.051))
    # Hangers and backplates for the two enamel plates on the frame.
    press('Grey',BELT,(.641,1.576,.873),(1.132,.301,.049),.019)
    press('Steel',IRON,(.684,1.361,.795),(.787,.141,.031),.015)
    for s in BOTH:
        cable('Steel',CADMIUM,[(1.073*s,.213,.694),(1.073*s,.81,.696),
              (.986*s,.872,.697),(.809*s,.876,.697),(.794*s,.816,.69),
              (.793*s,.216,.694)],.022,8,smooth=2)
    strip((.589,1.654,.547),.763,True,'fff4d9')
    box('Grey',ALLOY,(.583,1.73,.593),(.91,.074,.132))


def pressure_set():
    skid(2.532,1.634,.004)
    cage()
    # Front suction, thrust bearing, coupling and flanged vertical discharge.
    for j in [-.893,-.476,.357,.954]:
        lug(j,.357,-.067,.207)
    with at((.661,.727,-.067)):
        motor(.958)
    rod('Steel',ALLOY,(-.447,.727,-.067),(.244,.727,-.067),.086,16,True)
    for x in [-.289,.071]:
        rod('Grey',PRIMER,(x-.052,.727,-.067),(x+.052,.727,-.067),.156,18,True)
    with at((-.07,.727,-.067),(0,pi*.5,0)):
        for i in range(5):
            z=(i-2)*.079
            ring('Grey',CADMIUM,(0,0,z),.167,.03,19,6)
        for i in range(12):
            with at(rot=(0,0,tau*i/12)):
                box('Oil',CADMIUM,(.174,0,0),(.029,.041,.411))
    # Split volute and radial reinforcing flutes.
    with at((-.674,.723,-.061)):
        ball('Oil',CERULEAN,O,(.372,.438,.412),24,14)
        for s in BOTH:
            rod('Oil',BALTIC,(0,.013,.113*s),(0,.013,.32*s),.381,22,True)
            ring('Oil',PLATE,(0,.013,.198*s),.378,.023,22,7)
            for i in range(8):
                with at(rot=(0,0,pi*i*.25)):
                    box('Oil',CERULEAN,(0,.262,.314*s),(.053,.229,.061))
            with at((0,.013,.354*s),(0,0 if s==1 else pi,0)):
                flange(O,.302,BALTIC,10,'Oil')
        rod('Grey',ALLOY,(0,.013,-.678),(0,.013,.671),.164,22)
        flange((0,.013,.637),.236,PLATE)
        cable('Oil',BALTIC,[(0,.013,.607),(0,.012,.752),(.0,-.071,.752),
              (.0,-.409,.752),(0,-.528,.752)],.132,18,smooth=2)
        rod('Oil',BALTIC,(0,.012,.341),(0,.012,.622),.179,18)
        # Align the outlet with the existing pipe at (0,1.772,+.01).
        cable('Oil',CERULEAN,[(.172,.15,0),(.281,.472,.013),(.619,.542,.073),
              (.674,.683,.071),(.674,1.061,.071)],.153,18,smooth=2)
        with at((.674,.888,.071),(-pi/2,0,0)):
            flange(O,.219,ALLOY)
    # The capillary tubes terminate in the measuring heads, not thin air.
    for i in range(2):
        x=.271+.74*i
        rod('Brass',WHITE,(x,1.135,.48),(x,1.267,.48),.021,8)
        pressure((x,1.27,.526),.091,.804-.68*i)
        cable('Steel',CHROME,[(x,1.152,.48),(x,.969,.48),(x-.193,.92,.411),
              (-.308,.879-.047*i,.373+i*.069),(-.482,.831,.35)],.014,8,smooth=2)
    for i in range(3):
        x=-.282-.071*i
        cable('Rubber',BELT,[(x,1.08,.751),(x,.707,.747),(x-.212,.545,.635),
              (-.582,.496,.53),(-.719,.27,.376)],.017,7,smooth=3)


def generator():
    # Sound-deadened standby set with louvred radiator doors; the feeder
    # conduits on the rear and the cast plinth belong to the switchroom.
    skid(2.193,1.435,.074)
    box('Grey',IRON,(0,.863,0),(2.097,1.135,1.323))
    press('Grey',DIESEL,(0,1.44,0),(2.212,.119,1.418),.038,.014)
    for x in [-1.052,1.052]:
        press('Grey',DIESEL,(x,.848,0),(.106,1.123,1.384),.029)
        with at((x*1.05,.908,0),(0,pi*.5 if x>0 else -pi*.5,0)):
            grille((0,0,.017),.811,.563,12)
    for side in BOTH:
        with at((0,0,.672*side),(0,0 if side>0 else pi,0)):
            for i in range(3):
                x=.671*(i-1)
                press('Oil',DIESEL,(x,.838,.001),(.646,1.051,.072),.039,.009)
                for j in BOTH:
                    box('Steel',IRON,(x-.289,.836+j*.297,.046),(.039,.093,.035))
                    rod('Steel',CHROME,(x-.29,.778+j*.297,.062),(x-.29,.89+j*.297,.062),.015,7)
                press('Grey',IRON,(x+.246,.843,.04),(.087,.153,.029),.018)
                box('Steel',ALLOY,(x+.25,.86,.066),(.036,.067,.032))
                if i==0 or side<0:
                    grille((x-.013,.87,.044),.403,.773,16)
            if side<0: continue
            box('Grey',BELT,(0,1.053,.049),(.507,.463,.027))
            pressure((-.1,1.126,.103),.082,-.695)
            pressure((.09,1.126,.103),.082,.457)
            for j in range(5):
                x=-.182+.085*j
                rod('Grey',SILVER,(x,.934,.057),(x,.934,.089),.034,10,True)
                rod('Dial',('ff642a','ff9531','ffee95','647499','2c2e38')[j],(x,.934,.086),(x,.934,.094),.023,10,True)
            grille((-.012,.548,.044),.466,.201,6)
            # Electric hazard and equipment identity.
            box('Grey',BELT,(.663,1.078,.058),(.565,.119,.041))
            tag(6,(.661,1.245,.081),.54)
            rod('Steel',ALLOY,(.538,.784,.04),(.538,.784,.097),.092,16,True)
            rod('Oil',LEVER,(.538,.784,.091),(.538,.784,.171),.069,16,True)
            press('Steel',LIVERY,(.677,.509,.057),(.307,.162,.022),.012)
            for j in range(6):
                box('Paper',IRON,(.673,.562-.023*j,.069),(.245-.039*(j%3),.007,.002))
    for x in [-.836,.836]:
        with at((x,1.527,-.098)):
            ring('Grey',IRON,O,.061,.014,12,6)
            box('Steel',ALLOY,(0,-.026,0),(.144,.026,.146))
    rod('Grey',SLATE,(.416,1.471,-.339),(.416,1.544,-.339),.123,16,True)
    rod('Oil',PRIMER,(.416,1.53,-.339),(.416,1.559,-.339),.136,16,True)


def lifting_beam():
    # Parallel to the valve line, just behind the risers. A short chain
    # block hangs over the motor, leaving 2.18 m clear below the hook.
    z=-.714
    box('Grey',CADMIUM,(0,3.076,z),(12.064,.194,.062))
    for side in BOTH:
        box('Grey',DIESEL,(0,3.076+.119*side,z),(12.084,.043,.242))
        for k in range(6):
            x=side*(k+.279)
            box('Steel',IRON,(x,3.408,z),(.094,.514,.139))
            box('Steel',SILVER,(x,3.662,z),(.231,.058,.291))
            box('Steel',SILVER,(x,3.22,z),(.148,.067,.251))
            for j in BOTH:
                rod('Steel',CHROME,(x+.046*j,3.22,z),(x+.046*j,3.22,z+.153),.017,6,True)
        for x in [1.77,4.89]:
            warning((x*side,3.077,z+.034),(1.13,.188),CADMIUM,7)
        strip((side*3.41,2.731,z),1.4,True,'ebefff',.127)
    with at((-2.643,2.865,z)):
        for s in BOTH:
            x=.208*s
            rod('Steel',ALLOY,(x,.169,.041),(x,.169,.164),.083,16,True)
            press('Grey',IRON,(x,.106,.162),(.122,.266,.046),.016)
            rod('Steel',CHROME,(x,.169,.167),(x,.169,.213),.041,8,True)
        press('Grey',PRIMER,(0,-.065,0),(.662,.283,.419),.053,.012)
        grille((-.04,-.061,.211),.36,.163,4)
        rod('Grey',IRON,(.342,-.077,.0),(.46,-.077,0),.127,14,True)
        for j in range(8):
            with at((.0,-.221-.038*j,.028),(0,j*pi*.5,0)):
                ring('Steel',CHROME,O,(.023,.034),.008,9,5)
        ring('Grey',PRIMER,(.056,-.569,.017),.081,.022,17,7,(-.24*pi,1.811*pi))
        box('Steel',CHROME,(.0,-.499,.02),(.087,.068,.066))
        warning((.215,-.052,.211),(.116,.113),CADMIUM,3)
    # Cable ladder, independently suspended along the rear wall.
    for j in BOTH:
        box('Steel',SILVER,(.0,2.844,-2.356+j*.189),(12.34,.114,.034))
    for i in range(33):
        box('Steel',ALLOY,(-5.991+i*.372,2.811,-2.356),(.071,.044,.354))
    for j in range(5):
        z=-2.475+j*.058
        cable('Rubber',PRIMER if j==2 else BELT,[(-5.984,3.687,z),(-5.981,2.946,z),
              (-5.861,2.873,z),(-5.561,2.868,z),(5.502,2.868,z),(5.896,2.91,z),
              (6.005,3.045,z),(6.011,3.697,z)],.029,7)
    for x in [-5.173,-2.206,.11,2.051,5.212]:
        box('Steel',SILVER,(x,2.757,-2.356),(.069,.062,.461))
        for j in BOTH:
            z=-2.356+j*.219
            rod('Steel',ALLOY,(x,2.703,z),(x,3.697,z),.012,7)


MODELS={'check_pump':pressure_set,'check_standby':generator,'check_overhead':lifting_beam}

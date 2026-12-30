"""HY-07. A staffed registry, an interview recess and a two-way pressure lock.
All dimensions in metres. Jamb origin = rail centre; sash origin = carriage.
"""
from fittings import *
from check_print import uv, CUT

BLUE = '4a6487'
DEEP = '2a3444'
BONE = 'f5f4f0'
PORCELAIN = 'e2e1de'
ALLOY = 'd5d6da'
YELLOW = 'ffbb30'
INNER, OUTER = 1.76, 6.75


# Original 1536 x 1024 ImageGen lightbox sheet. The aluminium channels
# are unequal: take the trims from the scan, not a sixth of the height.
COVERS = ('desk', 'seal', 'audio', 'guard', 'enter', 'leave', 'hall',
          'lift', 'wait', 'service', 'hatch', 'office')


def lightbox(key):
    j,i = divmod(COVERS.index(key), 2)
    seams = [0, 172, 343, 512, 681, 843, 1024]
    return ((i*768+4)/1536, (seams[j]+4)/1024,
            (i*768+764)/1536, (seams[j+1]-4)/1024)


CAUTION = {
    'A': (0,0,417,722), 'B': (417,0,835,722), 'rules': (835,0,1254,722),
    'bar': (0,722,1254,852), 'track': (0,852,1254,973),
    'step': (0,973,1254,1099), 'valve': (0,1099,1254,1254)
}


def sign(key, p, width, backing=True):
    """Flush vitreous enamel or an insert in a separate light box."""
    _, _, w, h = CUT[key]
    height = width * (h-10) / (w-10)
    if key == 'rules':
        height = .633
    if backing:
        press('Steel', ALLOY, V(p)-Z*.015, (width+.029, height+.029, .029), .017, .004)
    if key in CAUTION:
        a,b,c,d = CAUTION[key]
        trim = ((a+3)/1254,(b+3)/1254,(c-3)/1254,(d-3)/1254)
        panel('Interlock', WHITE, p, (width, height), trim, (4,2))
    elif key in COVERS:
        panel('Fascia', WHITE, p, (width, height), lightbox(key), (4, 2))
    else:
        panel('Registry', WHITE, p, (width, height), uv(key), (4, 2))


def instruction(index, p, width, backing=True):
    # Small equipment enamel; the pictographs stay readable at hand height.
    x=(index%2)*887
    y=[0,444,887]
    t,b=y[index//2:index//2+2]
    uv_box=((x+3)/1774,(t+3)/887,(x+884)/1774,(b-3)/887)
    if backing:
        press('Steel',ALLOY,V(p)-Z*.013,(width+.016,width*.5+.016,.025),.016,.004)
    panel('Instructions',WHITE,p,(width,width*.5),uv_box,(4,2))


def rim(m, c, sections, n=5, uv_box=None):
    """Sweep a sequence of rounded-rectangle sections, from the throat out.
    Apertures are hollow throughout, including where the carriage is parked.
    """
    loops = []
    for w,h,r,z,*y in sections:
        loops.append([(a,b+(y or [0.])[0],z) for a,b in rounded(w,h,r,n)])
    count = len(loops[0])
    def point(u,v):
        return loops[round(v*(len(loops)-1))][round(u*count) % count]
    def planar(u,v):
        x,y,_ = point(u,v)
        return (.5+x/uv_box[0], .5-(y+uv_box[2])/uv_box[1])
    grid(m,c,(count,len(loops)-1),point,planar if uv_box else None,closed=True)


def lens(m,c,p,w,h,r,n=6,rect=FULL):
    """Single plane: no stack of transparent surfaces through a sight line."""
    x,y,z=p
    def half(v):
        a=max(0,abs(v-.5)*h-h*.5+r)
        return w*.5-r+sqrt(max(0,r*r-a*a))
    def point(u,v):
        return (x+(2*u-1)*half(v), y+(.5-v)*h, z)
    a,b,j,k=rect
    grid(m,c,(2,4*n),point,lambda u,v:(mix(a,j,.5+(2*u-1)*half(v)/w),mix(b,k,v)))


def leaf():
    # 1050 x 2560 mm. The 106 mm deep stainless throat carries one pane.
    # Crossbars never sit at eye level, even on the lower crouch approach.
    lens('Glass','e7f2ff',(0,.298,0),.49,.824,.155)
    for face in (0,pi):
        with at(rot=(0,face,0)):
            with at((0,.298,0)):
                rim('Grey',BONE,[(.673,1.002,.221,.071), (1.018,2.517,.044,.071,-.298),
                                    (1.038,2.541,.05,.059,-.298),(1.038,2.541,.05,0,-.298)],
                    uv_box=(1.04,2.56,.298))
                rim('Rubber',INK,[(.454,.775,.146,0),(.454,.775,.146,.037),
                                  (.49,.812,.169,.067),(.7,1.03,.238,.074)])
                rim('Steel',WHITE,[(.475,.803,.16,.054),(.522,.849,.175,.091),
                                   (.609,.936,.198,.096),(.658,.985,.218,.078),(.662,.99,.219,.068)])
                rim('Oil',DEEP,[(.529,.856,.176,.094),(.551,.878,.187,.096)])
                for s in BOTH:
                    for h in (-.264,0,.264):
                        rod('Steel',WHITE,(s*.294,h,.091),(s*.294,h,.1),.011,6,True)
            for s in BOTH:
                # Replaceable black pressure bulb, guide shoe, recessed hand well.
                box('Rubber',COAL,(s*.517,0,0),(.016,2.554,.104))
                press('Steel',STEEL,(s*.42,-.037,.078),(.103,.401,.021),.04)
                press('Rubber',INK,(s*.42,-.037,.092),(.078,.36,.018),.032)
                box('Steel',WHITE,(s*.443,-.037,.106),(.02,.29,.026))
                box('Steel',STEEL,(s*.308,1.311,0),(.105,.101,.095))
            panel('Grey',BLUE,(0,-.377,.073),(1.024,.23))
            for y in (-.51,-.239):
                panel('Oil',YELLOW,(0,y,.074),(1.024,.023))
            sign('bar',(0,-.375,.076),.772,False)
            press('Steel',ALLOY,(0,-1.042,.079),(.955,.353,.023),.039)
            studs((0,-1.042,.091),(.888,.293),.009)
            for y in [-1.13,-1.045,-.96]:
                box('Steel',STEEL,(0,y,.094),(.767,.018,.009))
            panel('Grey',BLUE,(0,1.149,.073),(1.014,.091))
            box('Rubber',INK,(0,-1.264,0),(1.026,.034,.13))


def actuator(side):
    with at((side*1.692,2.723,.149),scale=(.72,.88,.84)):
        rod('Steel',WHITE,(-side*.7,0,0),(side*.37,0,0),.069,14,True)
        rod('Steel',ALLOY,(-side*.816,0,0),(-side*.684,0,0),.034,10)
        for x in [-.676,.344]:
            press('Grey',DEEP,(side*x,0,0),(.095,.19,.167),.022)
            studs((side*x,0,.084),(.058,.133),.01)
        for y in [-.066,.066]:
            rod('Steel',STEEL,(-side*.66,y,.046),(side*.35,y,.046),.009,6)
        cable('Rubber',INK,[(side*.379,0,0),(side*.481,0,0),(side*.51,-.06,0),
                            (side*.51,-.123,-.067),(side*.51,-.123,-.151)],.019)


def gauge():
    # The needle is mounted separately and follows the actual cycle.
    rod('Rubber',INK,(0,0,-.061),(0,0,.023),.147,32,True)
    lens('Registry',WHITE,(0,0,.028),.266,.266,.133,9,uv('dial'))
    ring('Steel',WHITE,(0,0,.035),.137,.011,32,8)
    rod('Steel',INK,(0,0,.027),(0,0,.047),.012,12,True)
    sign('valve',(0,-.215,.009),.248)
    for side in BOTH:
        rod('Steel',ALLOY,(side*.076,.134,-.031),(side*.076,.421,-.031),.011,8)
        rod('Steel',BRASS,(side*.076,.159,-.031),(side*.076,.218,-.031),.021,6)


def gate(exterior=0):
    # A deep U-section on each side encloses the sliding leaf, NOT a solid
    # across the rail. The rear skin clears the existing masonry at B.
    box('Grey',DEEP,(0,2.886,.071),(4.436,.619,.677))
    box('Rubber',INK,(0,2.6,0),(4.386,.057,.231))
    for side in BOTH:
        box('Steel',STEEL,(side*2.18,1.285,.066),(.073,2.57,.69))
        box('Rubber',INK,(side*1.645,.059,.068),(1.15,.118,.678))
        for z,t in [(.285,.254),(-.196,.124)]:
            if exterior == pi and z > 0:
                # Inner gate shares the old wall (and the clock on its west return).
                box('Grey',BONE,(side*1.294,1.315,z),(.45,2.554,t))
            else:
                box('Grey',BONE,(side*1.641,1.315,z),(1.14,2.554,t))
            box('Steel',ALLOY,(side*1.085,1.296,z),(.072,2.58,t+.027))
    for face in (0,pi):
        outside = face == exterior
        # Local zero on the outside of the pocket.
        with at((0,0,.412 if face==0 else -.258),(0,face,0)):
            box('Grey',BLUE,(0,2.92,.024),(4.428,.55,.058))
            box('Oil',INK,(0,2.636,.066),(4.326,.14,.055))
            box('Steel',STEEL,(0,2.572,.08),(2.199,.027,.074))
            for s in BOTH:
                if outside:
                    actuator(s)
                if not outside:
                    # The inside of the lock is narrower. Only the illuminated
                    # seal and a stainless jamb return into the chamber.
                    box('Grey',PORCELAIN,(s*1.31,1.329,.027),(.405,2.474,.061))
                    box('Rubber',INK,(s*1.165,1.475,.064),(.079,1.841,.052))
                    box('Beacon',WHITE,(s*1.165,1.475,.094),(.042,1.799,.019))
                    box('Steel',ALLOY,(s*1.36,1.329,.063),(.13,2.241,.027))
                    continue
                with at((s*1.633,0,0)):
                    press('Grey',PORCELAIN,(0,1.367,.024),(1.041,2.504,.055),.05)
                    press('Grey','b1b6bf',(0,1.589,.059),(.776,1.63,.042),.047)
                    press('Steel',ALLOY,(0,.425,.062),(.877,.494,.035),.047)
                    grille((0,.425,.083),.744,.353,8)
                    studs((0,1.348,.055),(.961,2.357),.012)
                    box('Rubber',INK,(-s*.488,1.475,.064),(.069,1.841,.052))
                    box('Beacon',WHITE,(-s*.488,1.475,.094),(.042,1.799,.019))
                    for y in [.664,1.256,1.836,2.29]:
                        box('Steel',ALLOY,(-s*.488,y,.103),(.083,.018,.029))
                    box('Steel',STEEL,(s*.539,1.35,.038),(.061,2.592,.091))
                    for y in [.179,2.467]:
                        box('Steel',ALLOY,(s*.539,y,.103),(.082,.249,.036))
                warning((s*1.625,2.906,.065),(.863,.091),YELLOW,8)
            for s in BOTH:
                box('Rubber',COAL,(s*1.049,1.313,-.158),(.037,2.61,.256))
                box('Steel',WHITE,(s*1.033,1.292,.029),(.042,2.554,.109))
            if outside:
                press('Steel',ALLOY,(0,2.927,.093),(2.211,.425,.099),.046)
                press('Rubber',INK,(0,2.927,.142),(2.174,.392,.026),.024)
                press('Rubber',BLACK,(0,2.646,.113),(.542,.132,.129),.044)
                press('Beacon',WHITE,(0,2.65,.181),(.456,.059,.012),.024)
            else:
                press('Steel',ALLOY,(0,2.749,.093),(1.91,.351,.099),.037)
                press('Rubber',INK,(0,2.749,.142),(1.856,.323,.026),.021)
            box('Lamp','fffaf6',(0,2.556,-.093),(1.817,.014,.049))
            if outside:
                sign('rules',(1.644,1.194,.107),.512)
                with at((1.644,1.84,.124)):
                    gauge()

    # Narrow steel wheel tracks, with raised yellow danger bands either side.
    box('Steel',STEEL,(0,.012,.065),(2.166,.024,.771))
    for i in range(7):
        paving('Rubber',INK,(0,.025,.055+(i-3)*.082),(2.14,.012))
    for s in BOTH:
        with at((0,.028,s*.505),(-Q,0,0)):
            with at(rot=(0,0,0 if s>0 else pi)):
                sign('track',O,1.73,False)


def chamber():
    for z,letter,a,b in [(OUTER,'A','enter','lift'), (INNER,'B','hall','leave')]:
        for turn,key,dz in [(0,a,.412),(pi,b,-.258)]:
            with at((0,0,z+dz),(0,turn,0)):
                if key in ('enter','leave'):
                    sign(key,(0,2.927,.157),2.145,False)
                    sign(letter,(-1.631,1.621,.085),.686,False)
                else:
                    sign(key,(0,2.749,.157),1.815,False)
    # The inner face of the chamber has a low insulated ceiling and two
    # rows of filtered slot diffusers. The monitor has a view along it.
    with at((0,0,4.336)):
        box('Grey',DEEP,(0,3.15,0),(3.116,.087,4.32))
        for i in range(4):
            z=(i-1.5)*.89
            box('Grey',BONE,(0,3.003,z),(2.931,.184,.881))
            for side in BOTH:
                box('Rubber',INK,(side*.897,2.9,z),(.281,.074,.853))
                box('Lamp','f1f5ff',(side*.897,2.849,z),(.213,.043,.812))
                for t in (-.39,-.13,.13,.39):
                    box('Steel',STEEL,(side*.897,2.824,z+t),(.26,.019,.012))
            with at((0,2.906,z),(Q,0,0)):
                grille(O,.736,.626,13)
        for side in BOTH:
            # Channel, drip groove and segmented access panels.
            box('Steel',STEEL,(side*1.298,.011,0),(.377,.022,4.326))
            for i in range(8):
                paving('Rubber',COAL,(side*(1.174+i*.033),.024,0),(.017,4.302))
            for i in range(10):
                box('Steel',STEEL,(side*1.298,.026,(i-4.5)*.433),(.356,.012,.039))
            for y in [2.702,2.833]:
                rod('Steel',ALLOY,(side*1.285,y,-2.145),(side*1.285,y,2.145),.046,12)
                for z in [-1.8,-.61,.61,1.8]:
                    rod('Grey',BLUE,(side*1.285,y,z-.084),(side*1.285,y,z+.084),.057,12)
            with at((side*1.519,0,0),(0,-side*Q,0)):
                sidewall(side)
        paving('Grey',DEEP,(0,.009,0),(2.284,4.506))
        for i in range(6):
            z=(i-2.5)*.718
            box('Grey','71747b',(0,.012,z),(2.224,.013,.703))
            for side in BOTH:
                paving('Oil',YELLOW,(side*.867,.02,z),(.053,.699))
                for j in range(6):
                    paving('Rubber',DEEP,(side*.988,.02,z+(j-2.5)*.107),(.125,.049))
        # Central diamond: reference mark, not a one-way arrow.
        for side in BOTH:
            with at(rot=(0,Q*side*.5,0)):
                for j in BOTH:
                    paving('Oil','f2f0e7',(j*.359,.021,0),(.036,.751))

    # Service lane to the east, from the lobby to security.
    for x in [2.479,3.62]:
        rod('Steel',STEEL,(x,2.834,7.191),(x,3.17,7.191),.017,8)
    box('Grey',DEEP,(3.045,2.669,7.191),(1.486,.371,.107))
    sign('guard',(3.045,2.669,7.249),1.428,False)
    # Read on arrival. Walking back to the lift, follow the amber rail.
    for x in [2.394,3.694]:
        paving('Oil',YELLOW,(x,.008,6.665),(.033,3.08))
    for i in range(3):
        with at((3.055,.009,7.436-i*.452)):
            for s in BOTH:
                with at((s*.127,0,0),(0,-s*.585,0)):
                    paving('Oil',YELLOW,O,(.343,.074))
    for z in (7.934,.77):
        with at((0,.009,z),(-Q,0,0)):
            with at(rot=(0,0,0 if z>1 else pi)):
                sign('step',O,1.774,False)
        for side in BOTH:
            paving('Oil',YELLOW,(side*1.272,.009,z),(.751,.092))


def sidewall(side):
    # +Z faces into the chamber. Both sides are fully finished.
    box('Grey',DEEP,(0,.399,0),(4.355,.798,.153))
    box('Grey',DEEP,(0,2.769,0),(4.355,.847,.161))
    for j in range(4):
        x=(j-1.5)*1.074
        panel('Glass','e8f2ff',(x,1.568,0),(1.065,1.584))
        for t in BOTH:
            box('Rubber',INK,(x+t*.511,1.579,0),(.02,1.63,.049))
            press('Grey',PORCELAIN,(x,.406,t*.089),(1.015,.639,.034),.035)
            for y in [.892,.935,2.232]:
                panel('Grey','f4f5f5',(x,y,t*.007),(1.033*t,.019))
        # High privacy louvres and a row of grounded grille slots below.
        for i in range(4):
            with at((x,2.025+i*.079,-.023),(-.42,0,0)):
                box('Steel','ccced1',O,(1.034,.039,.064))
        grille((x,.359,.108),.812,.303,7)
        for t in BOTH:
            box('Steel',STEEL,(x,2.576,t*.085),(.982,.316,.021))
    for i in range(5):
        x=(i-2)*1.074
        box('Steel',ALLOY,(x,1.57,0),(.055,1.681,.126))
        for t in BOTH:
            box('Grey',DEEP,(x,1.57,t*.07),(.026,1.584,.02))
        rod('Steel',ALLOY,(x,.772,.08),(x,.772,.192),.026,8)
    for y in [.784,2.37]:
        box('Steel',ALLOY,(0,y,0),(4.323,.077,.206))
    rod('Steel',WHITE,(-2.15,.772,.195),(2.15,.772,.195),.035,10,True)
    if side < 0:
        sign('office',(0,2.57,.117),1.297)


def canopy(x, width, front, caption, panel_w, height):
    # Separate face planes: the interview recess reads before the clerk's window.
    with at((x,height,front)):
        d=front-5.689
        box('Grey',DEEP,(0,(3.193-height)*.5,-d*.52),(width,3.193-height,d))
        box('Grey',BLUE,(0,.059,-d*.5),(width,.13,d+.075))
        box('Steel',ALLOY,(0,.004,.021),(width,.022,.048))
        box('Grey',BONE,(0,-.015,-d*.5),(width-.131,.021,d-.12))
        box('Rubber',INK,(0,-.034,-.224),(width*.822,.031,.171))
        for dz in (-.04,.04):
            rod('Lamp','fff4dd',(-width*.391,-.054,-.224+dz),(width*.391,-.054,-.224+dz),.019,10)
        h=panel_w*(CUT[caption][3]-10)/(CUT[caption][2]-10)
        press('Steel',WHITE,(0,h*.5+.076,.068),(panel_w+.084,h+.08,.089),.035)
        sign(caption,(0,h*.5+.076,.115),panel_w,False)
        for s in BOTH:
            box('Grey',PORCELAIN,(s*(width*.5-.046),.37,-.02),(.061,.731,.101))
        # Shadow gap above the lightbox is an air return.
        for j in range(4):
            box('Steel','878b96',(0,h+.167+j*.041,.022),(width-.149,.017,.056))


def plinth(lo,hi,front,top):
    w=hi-lo
    x=(hi+lo)*.5
    d=front-5.393
    box('Rubber',INK,(x,.077,front-d*.5-.113),(w-.048,.154,d-.064))
    box('Grey',DEEP,(x,top*.5+.037,front-d*.5-.089),(w,top-.146,d-.069))
    n=round(w/.668)
    for i in range(n):
        a=lo+(i+.5)*w/n
        press('Grey','d9d4ca',(a,top*.5+.031,front-.114),(w/n-.02,top-.212,.062),.034)
        press('Steel',ALLOY,(a,.244,front-.08),(w/n-.037,.217,.019),.014)
        studs((a,.556,front-.081),(w/n-.107,.722),.008)
    box('Steel',ALLOY,(x,top-.076,front-d*.5-.027),(w,.054,d+.039))
    with at((x,top-.03,front-d*.5),(-Q,0,0)):
        press('Grey',BONE,O,(w,d,.06),.067,.011,4)
        rim('Steel',ALLOY,[(w-.116,d-.111,.034,.031),(w-.098,d-.093,.04,.032)])


def talk():
    # Stainless sound labyrinth. The screens are slightly staggered.
    for turn in (0,pi):
        with at(rot=(0,turn,0)):
            rod('Rubber',DEEP,O,(0,0,.019),.144,32,True)
            ring('Steel',WHITE,(0,0,.029),.127,.016,36,8)
            rod('Steel',STEEL,(0,0,.015),(0,0,.036),.109,32,True)
            for i in range(-4,5):
                w=sqrt(.097**2-(i*.02)**2)
                press('Rubber',INK,(0,i*.02,.036),(w*2,.012,.008),.005,.001)
            for i in range(4):
                a=i*pi/2+.78
                rod('Steel',WHITE,(.13*cos(a),.13*sin(a),.038),(.13*cos(a),.13*sin(a),.046),.008,6,True)


def hatch():
    # 560 mm dog-legged transfer slot. The carriage fits under this hood.
    for s in BOTH:
        box('Steel',ALLOY,(s*.278,.09,0),(.04,.171,.616))
        box('Rubber',INK,(s*.24,.009,.08),(.034,.011,.811))
    press('Steel',ALLOY,(0,.17,0),(.626,.066,.663),.017)
    press('Grey',DEEP,(0,.207,.033),(.616,.082,.584),.025)
    sign('hatch',(0,.218,.354),.434)
    box('Dial','b7eaff',(0,.134,.234),(.491,.023,.053))


def drawer():
    with at(rot=(-Q,0,0)):
        press('Steel',WHITE,O,(.466,.354,.032),.039,.007,4)
        press('Rubber',DEEP,(0,0,.012),(.417,.321,.014),.027)
        press('Grey','87543b',(0,.012,.023),(.33,.24,.01),.009)
        panel('Registry',WHITE,(0,.017,.03),(.304,.209),uv('form'))
    press('Steel',ALLOY,(0,.027,.176),(.472,.067,.022),.019)
    press('Rubber',INK,(0,.028,.195),(.211,.027,.026),.01)
    box('Dial','dee3ff',(0,.029,.211),(.118,.01,.007))


def receipt():
    # Curled carbon-copy slip; pivot is the pinch roller in the fascia.
    grid('Registry',WHITE,(3,9),lambda u,v: ((u-.5)*.139,-.193*v+.052*v*v,.033*v+.051*v*v),
         uv('receipt'))
    grid('Paper',IVORY,(1,9),lambda u,v: ((u-.5)*.139,-.193*v+.052*v*v,.033*v+.051*v*v-.0016),
         reverse=True)


def recorder():
    plinth(-7.165,-5.146,6.433,1.07)
    canopy(-6.153,2.034,6.556,'audio',1.706,2.495)
    # Cork behind the telephone. Narrow slats leave an acoustic cavity.
    box('Grey',DEEP,(-6.135,1.829,5.762),(2.05,1.518,.133))
    for i in range(30):
        x=-7.096+i*.0648
        box('Steel','9e795e',(x,1.803,5.852),(.02,1.456,.043))
    with at((-6.183,1.832,5.91)):
        press('Grey',BONE,O,(1.406,.852,.073),.054)
        press('Steel',ALLOY,(0,0,.045),(1.305,.737,.039),.038)
        press('Grey',BLUE,(0,0,.07),(1.268,.701,.043),.026)
        studs((0,0,.096),(1.21,.639),.008)
        # Speaker and a small VU meter beside the archive telephone.
        with at((-.293,0,.095),scale=1.28):
            talk()
        instruction(0,(.234,.102,.096),.552,False)
        press('Rubber',INK,(.238,-.156,.096),(.531,.104,.036),.022)
        for i in range(17):
            box('Dial',('ffca47' if i<13 else 'e06a43') if i<5 else '232327',
                (.016+i*.027,-.153,.118),(.015,.051,.01))
    # Cradles for the existing phone and the playable cassette.
    for x,w in [(-6.62,.566),(-5.8,.505)]:
        paving('Rubber',DEEP,(x,1.071,6.163),(w,.414))
        for s in BOTH:
            paving('Oil',YELLOW,(x+s*(w*.5-.019),1.073,6.167),(.016,.392))
    for s in BOTH:
        grille((-6.155+s*.425,.549,6.36),.61,.259,7)


def wing(x,front):
    back=5.796
    w=front-back
    with at((x,0,(front+back)*.5),(0,Q,0)):
        box('Grey',DEEP,(0,.39,0),(w,.78,.118))
        for s in BOTH:
            press('Grey',BLUE,(0,.403,s*.061),(w-.116,.618,.033),.029)
            box('Steel',STEEL,(0,.136,s*.071),(w-.096,.174,.021))
        # A stepped return, not a cubicle extruded all the way to the ceiling.
        box('Grey',DEEP,(w*.288,1.615,0),(w*.421,3.2,.122))
        pane_w=.58*w
        cx=-w*.21
        panel('Glass','dfeaff',(cx,1.495,0),(pane_w,1.476))
        for s in BOTH:
            box('Grey',DEEP,(cx+pane_w*.5*s,1.506,0),(.059,1.482,.118))
            for y in (.777,2.21):
                box('Steel',WHITE,(cx,y,0),(pane_w,.057,.102))
            # Dense ceramic frit through the lower third of the pane.
            for i in range(14):
                panel('Grey','d8dfe9',(cx,.861+i*.052,.008*s),(s*pane_w,.038-i*.0019))
            for y in (1.642,1.679):
                box('Steel',BONE,(cx,y,0),(pane_w,.014,.025))
        rod('Steel',ALLOY,(-w*.5,.022,0),(-w*.5,2.193,0),.064,14,True)
        rod('Grey',DEEP,(-w*.5,.023,0),(-w*.5,.439,0),.078,14,True)
        ball('Steel',WHITE,(-w*.5,2.195,0),.065,12,6)
        for y in [.12,.18,1.036,1.089]:
            rod('Oil',YELLOW,(-w*.5,y,0),(-w*.5,y+.031,0),.068 if y>1 else .079,14)


def camera():
    # Swivel joint and strain relief under the window's return soffit.
    rod('Steel',STEEL,(0,.101,0),O,.043,12,True)
    ball('Rubber',INK,O,.054,12,7)
    with at((0,-.086,.033),(.388,-.588,0)):
        press('Grey',BONE,O,(.143,.122,.285),.027)
        press('Rubber',INK,(0,0,.141),(.126,.108,.029),.017)
        rod('Steel',WHITE,(0,0,.152),(0,0,.197),.039,16,True)
        rod('Oil',DEEP,(0,0,.171),(0,0,.202),.034,16,True)
        ball('Oil','121c23',(0,0,.196),.026,12,6)
        box('Dial','ff7245',(.048,.032,.156),(.012,.011,.006))
        for s in BOTH:
            box('Steel',ALLOY,(s*.076,0,.008),(.006,.048,.254))
    cable('Rubber',INK,[(.029,.079,0),(.058,-.043,-.102),
                        (.063,-.107,-.164),(.092,-.084,-.06)],.008,6,smooth=4)


def registry():
    # The old working bell, banker's lamp, timepiece, telephone, tape and
    # back-office pigeonholes are all separate, usable mechanisms in Godot.
    recorder()
    wing(-7.17,8.365)
    wing(-5.145,8.837)
    with at((-7.241,0,6.266),(0,-Q,0)):
        sign('seal',(0,1.627,.022),.871)
    plinth(-5.126,-2.207,6.674,1.07)
    canopy(-3.676,2.951,7.059,'desk',2.619,2.485)
    # The raised stationery run supports both original brass mechanisms.
    box('Grey',BLUE,(-4.239,1.195,5.94),(1.737,.249,1.032))
    with at((-4.237,1.343,6.014),(-Q,0,0)):
        press('Grey',DEEP,O,(1.769,1.208,.054),.04,.007)
    box('Steel',ALLOY,(-4.237,1.334,6.619),(1.672,.023,.014))
    for i in range(2):
        x=-4.669+i*.807
        with at((x,1.216,6.494)):
            press('Grey',PORCELAIN,O,(.745,.175,.067),.017)
            press('Steel',ALLOY,(0,.023,.047),(.224,.043,.048),.018)
            box('Rubber',INK,(0,.01,.074),(.145,.008,.011))
    # Flush seal and sliding documents below the observation glass.
    with at((-2.931,1.07,5.946)):
        hatch()
    for x,span,bottom in [(-4.505,1.196,1.359),(-3.083,1.517,1.311)]:
        # The public sightline is one continuous, clear laminated screen.
        panel('Glass','e8f3ff',(x,(2.49+bottom)*.5,5.946),(span,2.49-bottom))
        box('Rubber',INK,(x,2.422,5.946),(span,.04,.092))
        box('Steel',ALLOY,(x,bottom,5.946),(span,.032,.071))
        for y in (2.164,2.206):
            box('Steel','d6d6d8',(x,y,5.946),(span,.014,.024))
    for x in (-5.092,-3.868,-2.266):
        box('Grey',DEEP,(x,1.78,5.946),(.069,1.437,.137))
        box('Steel',WHITE,(x,1.78,6.021),(.025,1.437,.022))
    for a,w in [(-3.347,.184),(-2.46,.282)]:
        box('Steel',ALLOY,(a,1.183,5.949),(w,.241,.113))
    with at((-3.624,1.643,5.946)):
        talk()
    # Flank enclosure. The right cheek meets the outer interlock's west pocket.
    box('Grey',BLUE,(-1.885,1.599,6.207),(.672,3.196,.579))
    box('Grey',DEEP,(-2.231,1.789,6.499),(.116,1.476,1.122))
    for i in range(13):
        box('Steel',ALLOY,(-2.295,1.769,6.075+i*.074),(.019,1.391,.014))
    # Coupon printer and a brushed kick panel on the visitor side.
    press('Steel',ALLOY,(-2.925,.785,6.627),(.538,.282,.148),.04)
    press('Rubber',INK,(-2.925,.817,6.704),(.312,.043,.033),.019)
    box('Dial','78ccff',(-2.925,.737,6.709),(.094,.013,.016))
    instruction(1,(-4.064,.613,6.626),1.112)
    parking()
    with at((-2.485,2.404,6.097),(0,.233,0)):
        camera()
    # The narrow, projecting canopy on the waiting side is also readable
    # when approaching from the west, past the queue return.
    with at((-7.267,2.539,7.644),(0,-Q,0)):
        for s in BOTH:
            rod('Steel',ALLOY,(s*.602,0,0),(s*.602,.666,0),.012,8)
        box('Grey',DEEP,O,(1.767,.401,.091))
        sign('service',(0,0,.053),1.526,False)
        with at(rot=(0,pi,0)):
            sign('wait',(0,0,.053),1.704,False)


def parking():
    # Hard separation between the window and the gate, open cross aisle
    # on the lift side. All handrails terminate in rounded returns.
    x=-2.17
    for z in (7.28,8.783):
        rod('Steel',ALLOY,(x,0,z),(x,.828,z),.043,12,True)
        rod('Grey',BLUE,(x,0,z),(x,.217,z),.062,12,True)
        rod('Steel',WHITE,(x,0,z),(x,.047,z),.112,12,True)
    for y in (.288,.875):
        cable('Steel',WHITE,[(x,y-.087,7.28),(x,y,7.28),(x,y,7.42),
                             (x,y,8.653),(x,y,8.783),(x,y-.087,8.783)],.037,10,smooth=3)
    box('Grey',BLUE,(x,.576,8.033),(.048,.434,1.412))
    for s in BOTH:
        box('Oil',YELLOW,(x+s*.026,.764,8.033),(.006,.024,1.363))
        with at((x,.555,8.033),(0,s*Q,0)):
            instruction(2 if s<0 else 3,(0,0,.049),.615)
    for a,b in [(-6.148,1.885),(-3.644,2.796)]:
        box('Rubber','2c2c34',(a,.004,7.711),(b,.008,2.114))
        for i in range(38):
            paving('Grey','515158',(a,.009,6.685+i*.055),(b-.132,.025))
        for s in BOTH:
            paving('Oil',YELLOW,(a+s*(b*.5-.068),.012,7.697),(.037,2.042))
        paving('Oil',YELLOW,(a,.012,8.71),(b-.084,.067))
        for s in BOTH:
            with at((a+s*.144,.012,7.618),(-Q,0,-s*.127)):
                press('Grey','f8f8f4',(0,.063,0),(.103,.173,.004),.044,.001,4)
                press('Grey','f8f8f4',(0,-.077,0),(.081,.076,.004),.027,.001,4)


def meter(row):
    # A-side census. The carriage leaves 62 mm between door and pocket.
    # Only the two recessed reels turn; their UV at rest is the real 00 page.
    press('Rubber',INK,(0,0,.005),(.952,.231,.01),.028,.003,4)
    press('Steel',ALLOY,(0,0,.015),(.937,.222,.024),.025,.007,4)
    press('Oil',DEEP,(-.144,0,.026),(.62,.166,.009),.014,.003)
    panel('Census',WHITE,(-.144,0,.031),(.608,.15),
          (5/1536,(4+row*341)/1024,1530/1536,(337+row*341)/1024),(12,4))
    studs((-.144,0,.027),(.572,.187),.0075)
    press('Rubber',INK,(.304,0,.025),(.278,.205,.012),.014,.003)
    press('Steel',ALLOY,(.304,0,.032),(.269,.199,.012),.012,.003)
    press('Rubber',COAL,(.304,0,.038),(.255,.188,.008),.009,.002)
    for cx in (.239,.37):
        grid('MeterDrum',WHITE,(3,14),
             lambda u,v:(cx+(u-.5)*.112,(.5-v)*.181,.054-.011*(v*2-1)**2),
             (16/1536,704/1024,156/1536,1016/1024))
        for sy in BOTH:
            box('Oil',INK,(cx,sy*.091,.044),(.12,.005,.007))
        box('Steel',COAL,(cx,0,.055),(.113,.0019,.0015))
    box('Oil',DEEP,(.304,0,.047),(.011,.188,.013))
    for x in (.17,.438):
        rod('Steel',STEEL,(x,0,.034),(x,0,.043),.006,6,True)


def cutaway():
    # Recessed case over the old screw holes. The two leaves of glass
    # share the same thickness; only the lamps on the left travel.
    press('Grey',DEEP,(0,0,.063),(3.016,1.367,.125),.044,.016,4)
    press('Steel',ALLOY,(0,0,.126),(3.041,1.392,.043),.038,.009,4)
    press('Rubber',INK,(0,0,.148),(2.993,1.344,.013),.023,.004)
    press('Grey','384555',(0,0,.153),(2.966,1.313,.019),.014,.004)
    h=2.68*827/1902
    with at((.079,0,0)):
        press('Steel',STEEL,(0,0,.168),(2.746,h+.075,.019),.021,.006)
        press('Rubber',INK,(0,0,.178),(2.709,h+.035,.011),.012,.004)
        panel('SurveyInk',WHITE,(0,0,.185),(2.68,h),FULL,(18,9))
        panel('Glass',WHITE,(0,0,.195),(2.688,h+.008))
        rim('Steel',ALLOY,[(2.683,h+.003,.005,.192),(2.699,h+.019,.012,.214),
                            (2.728,h+.048,.018,.214),(2.751,h+.071,.024,.192),(2.751,h+.071,.024,.164)])
        for s in BOTH:
            for x in (-1.26,-.84,-.42,0,.42,.84,1.26):
                rod('Steel',ALLOY,(x,s*.637,.161),(x,s*.637,.176),.01,6,True)
    press('Oil',INK,(-1.385,-.226,.164),(.149,.76,.017),.013,.003)
    for s in BOTH:
        x=-1.385+s*.077
        box('Steel',ALLOY,(x,-.225,.182),(.008,.76,.028))
        for j in range(19):
            box('Oil',STEEL,(x-s*.017,.117-j*.038,.173),(.011,.003,.004))
    for j in range(9):
        y=.293+j*.033
        press('Steel',STEEL,(-1.385,y,.165),(.155,.021,.011),.009,.003)
        press('Rubber',INK,(-1.385,y,.171),(.133,.011,.004),.005,.001)
    rod('Steel',ALLOY,(-1.385,.21,.162),(-1.385,.21,.188),.036,16,True)
    box('Oil',INK,(-1.385,.21,.188),(.006,.042,.004))
    # Weather lip and a replaceable fluorescent strip under its return.
    press('Oil',DEEP,(0,.708,.147),(3.103,.074,.283),.017,.006)
    box('Steel',ALLOY,(0,.713,.291),(3.086,.031,.009))
    for k in BOTH:
        box('Lamp','f4ede2',(k*.681,.668,.253),(1.321,.015,.039))
        for dx in (.293,1.341):
            press('Steel',STEEL,(k*dx,.002,.024),(.083,1.484,.041),.012)
        press('Steel',ALLOY,(k*1.151,-.704,.152),(.229,.024,.115),.009,.003)
    for x in (-1.304,-1.232):
        rod('Steel',ALLOY,(x,.723,.05),(x,1.584,.05),.019,10,True)
        for y in (.761,.913,1.42,1.548):
            rod('Oil',DEEP,(x,y-.021,.05),(x,y+.021,.05),.027,10,True)
    # Double-sided flag sign, perpendicular to the cabinet. The plates
    # insert from the public side, not against the west-facing wall.
    with at((1.48,1.053,1.155),(0,Q,0)):
        press('Oil',DEEP,O,(2.25,.488,.092),.039,.011,4)
        for side in BOTH:
            press('Steel',ALLOY,(0,0,side*.045),(2.216,.454,.024),.022,.006)
            press('Rubber',INK,(0,0,side*.055),(2.18,.421,.012),.016,.003)
            rod('Steel',ALLOY,(side*.824,.226,0),(side*.824,.535,0),.013,10,True)
            rod('Oil',DEEP,(side*.824,.505,0),(side*.824,.534,0),.046,12,True)
        for h in (-.146,.146):
            rod('Steel',ALLOY,(1.115,h,0),(1.266,h,0),.026,10,True)


def signal_carrier():
    press('Grey',DEEP,(0,0,.007),(.13,.128,.014),.022,.006)
    press('Steel',ALLOY,(0,0,.016),(.12,.118,.009),.018,.003)
    studs((0,0,.02),(.089,.088),.006)
    rod('Rubber',INK,(0,0,.02),(0,0,.034),.047,24,True)
    ring('Steel',STEEL,(0,0,.036),.041,.005,24,6)
    rod('Beacon',WHITE,(0,0,.034),(0,0,.044),.035,24,True)
    ring('Oil',INK,(0,0,.044),.03,.0013,24,4)


MODELS = {'check_cutaway': cutaway, 'check_carrier': signal_carrier,
          'check_headbook': lambda: meter(0), 'check_headscale': lambda: meter(1),
          'check_gate': gate, 'check_inner': lambda: gate(pi), 'check_leaf': leaf,
          'check_lock': chamber, 'check_office': registry, 'check_tray': drawer,
          'check_receipt': receipt}

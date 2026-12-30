"""B3 telephone exchange. +Z towards the gallery, y=0 at the terrazzo.
The public hall has four workstations, the glass annulus has five. Its
extra corner, not an outside corridor, is the long path back to No.1.
"""
from personnel import *
from fittings import strip, grille, studs
from induction import binders

WINE='713628'
RUSTRED='ba4c24'
GLAZE='e3d7bd'
IRONBLUE='414965'
HONEY='f5b743'
NEON='ffd399'
WHITEHOT='fcf5e3'
CEDAR='783e24'
BELL='e7c080'
SOCKET='272432'
WALL='e9ddc3'
LOW='998679'
FLOOR='c6b9a3'
POST=3.60
LINTEL=2.86
RADIUS=6.36


def switch_label(index,p,w):
    y,x=divmod(index,2)
    uv=((887*x+4)/1774,(222*y+4)/887,(887*x+883)/1774,(222*y+218)/887)
    press('Steel',STEEL,V(p)-Z*.021,(w+.025,w*.25+.025,.041),.026,.006)
    panel('SwitchInk',WHITE,p,(w,w*.25),uv,(6,2))


def bench():
    # Sectional fruitwood base and telephone cords. The operator's
    # position stays empty even when the pair of headphones is in use.
    box('Grey',CEDAR,(0,.382,-.125),(1.975,.736,.291))
    for sign in BOTH:
        x=.951*sign
        box('Grey',COCOA,(x,.392,.194),(.071,.784,.772))
        box('Steel',CASE,(x,.725,.196),(.032,.133,.783))
    flat('Oil',BEECH,(0,.776,.181),(2.124,.067,.872),.04)
    flat('Steel',BRASS,(0,.766,.184),(2.128,.016,.876),.04)
    flat('Grey',SOCKET,(0,.817,.296),(1.87,.019,.558),.023)
    box('Grey',CEDAR,(0,1.235,-.149),(2.01,.875,.263))
    press('Grey',FLEX,(0,1.253,.006),(1.903,.771,.06),.026)
    flat('Oil',BEECH,(0,1.669,-.124),(2.064,.062,.367))
    for k in range(4):
        x=(k-1.5)*.456
        box('Steel',STEEL,(x,1.364,.04),(.428,.386,.019))
        box('Grey',CHARCOAL,(x,1.364,.056),(.416,.375,.018))
        box('Paper',PLASTIC,(x,1.152,.052),(.384,.029,.02))
        for i in range(6):
            u=x+(i-2.5)*.065
            for j in range(5):
                y=1.23+j*.066
                rod('Brass',BELL,(u,y,.064),(u,y,.078),.022,7,True)
                rod('Rubber',BLACK,(u,y,.077),(u,y,.08),.014,7,True)
            box('Oil',pick([FLEX,WINE,TAN]),(u,.921,.063),(.041,.092,.06))
            box('Oil',BRASS,(u,.935,.094),(.013,.042,.017))
            box('Rubber',INK,(u,1.057,.055),(.043,.061,.037))
            on=pick([1,0,0,0])
            box('Dial' if on else 'Grey',NEON if on else WINE,(u,1.061,.079),(.031,.037,.018))
        for i in range(3):
            u=x+(-.146,.052,.178)[i]
            y=1.23+.066*((k+2*i)%5)
            tone=pick(['692d21',CHARCOAL,SOCKET,IRONBLUE,RUSTRED])
            rod('Rubber',FLEX,(u,y,.064),(u,y,.184),.019,8,True)
            cable('Rubber',tone,[(u,y,.18),(u-.021,y,.263),
                  (u+rand(-.18,.19),.86,.296),(u-.043,.842,.438),
                  (u-.046,.852,.488),(u-.046,.873,.41)],.011,6,smooth=2)
            rod('Steel',STEEL,(u-.046,.82,.411),(u-.046,.889,.411),.023,8,True)
    with at((.16,0,1.051),(0,pi+.28,0)):
        stool()
    with at((1.232,.812,.258),(0,-.44,0)):
        phone(O)
    with at((-1.155,.813,.122),(0,.18,0)):
        lamp()
    for sign in BOTH:
        box('Grey',COCOA,(1.339*sign,.398,.069),(.478,.796,.874))
        flat('Oil',BEECH,(1.335*sign,.785,.105),(.633,.056,.973),.039)
        for i in range(3):
            y=.16+i*.228
            box('Grey',TAN,(1.339*sign,y,.514),(.437,.209,.035))
            box('Steel',STEEL,(1.339*sign,y+.032,.543),(.141,.028,.057))
    binders((.0,.136,-.826),9,5)
    strip((0,2.588,.436),1.517,True,'ffecd1',.161)


def headset():
    # The headband keeps its shape on the fifth shift. No head to hold it.
    for z in (-.02,.02):
        cable('Oil',SOCKET,[(.133*cos(t),.201*sin(t),z) for t in
            [pi*k/18 for k in range(19)]],.009,7)
    for side in BOTH:
        x=side*.136
        rod('Steel',ALLOY,(x,-.056,0),(x,.059,0),.008,8,True)
        rod('Oil',FLEX,(side*.093,-.038,0),(side*.163,-.038,0),.068,16,True)
        rod('Brass',BELL,(side*.164,-.038,0),(side*.17,-.038,0),.046,16,True)
        ball('Rubber',SPINDLE,(side*.086,-.038,0),(.043,.083,.076),14,7)
    cable('Steel',STEEL,[(-.175,-.04,0),(-.157,-.081,.103),(-.025,-.113,.173)],.007,7)
    ball('Rubber',CHARCOAL,(-.025,-.113,.173),(.05,.04,.028))
    cable('Rubber',SPINDLE,[(.136,-.042,0),(.139,-.339,.045),(.154,-.547,.064),(.202,-.789,.021),(.153,-1.191,-.012),(.162,-1.365,-.442)],.006,6,smooth=2)


def window():
    # Deep box frame, wardrobe at the ends and just enough Venetian slat
    # to obscure the cables on the next side of the square.
    box('Grey',IRONBLUE,(0,.47,-.067),(7.20,.94,.137))
    box('Grey',SOCKET,(0,.066,.017),(7.20,.129,.053))
    box('Grey',GLAZE,(0,2.582,-.069),(7.20,.576,.143))
    for i in range(8):
        x=(i-3.5)*.894
        box('Grey',GLAZE,(x,.524,.018),(.872,.749,.033))
        box('Grey','c2ab94',(x,.519,.041),(.745,.619,.017))
        box('Grey','d6c8b0',(x,.519,.052),(.719,.593,.016))
    for y,w,d,c in [(.904,.073,.127,RUSTRED),(.971,.073,.114,WINE),
                    (2.297,.081,.131,IRONBLUE),(2.342,.017,.141,RUSTRED),
                    (2.793,.039,.16,IRONBLUE),(2.824,.046,.182,SOCKET)]:
        box('Grey',c,(0,y,.027),(7.205,w,d))
    for sign in BOTH:
        x=sign*2.872
        box('Grey',HOOD,(x,1.604,-.045),(1.41,1.331,.119))
        for i in range(2):
            u=sign*(2.52+i*.70)
            press('Grey',IRONBLUE,(u,1.611,.026),(.659,1.27,.091),.03)
            box('Grey','53586a',(u,1.605,.075),(.611,1.144,.029))
            grille((u,2.012,.095),.438,.199,5)
            box('Oil',FLEX,(u-sign*.206,1.471,.114),(.044,.226,.074))
            box('Steel',STEEL,(u,1.767,.097),(.267,.082,.015))
            box('Paper',APRON,(u,1.767,.106),(.235,.049,.006))
            for j in range(4):
                box('Rubber',SPINDLE,(u-.073+j*.049,1.767,.111),(.029,.018,.004))
        for y in (1.068,2.204):
            box('Grey',GLAZE,(sign*2.147,y,.055),(.099,.095,.146))
        for i in range(8):
            box('Grey',INK,(sign*(3.411-i*.163),2.56,.012),(.119,.033,.026))
        with at((sign*1.605,1.0,-.091)):
            for i in range(22):
                with at((0,1.247-.051*i,0),(.50,0,0)):
                    box('Grey',SWAN,O,(1.019,.021,.07))
            for j in BOTH:
                box('Grey',PLASTIC,(.291*j,.711,.019),(.014,1.158,.016))
        for x in (1.07,2.141,3.563):
            box('Grey',SOCKET,(sign*x,1.637,-.011),(.084,1.348,.221))
            box('Steel',STEEL,(sign*x,1.637,.09),(.056,1.317,.043))
        box('Grey',IRONBLUE,(sign*3.558,1.432,.049),(.125,2.864,.178))
    panel('Glass',WHITE,(0,1.634,-.023),(4.26,1.301),FULL,(8,4))
    flat('Grey',IRONBLUE,(0,.954,.063),(4.354,.046,.298),.019)
    box('Steel',STEEL,(0,.956,.218),(4.293,.026,.013))
    with at((1.611,1.644,.112)):
        press('Grey',CEDAR,O,(1.03,1.053,.068),.021)
        press('Steel',ALLOY,(0,0,.03),(.976,.972,.026),.016)
        panel('BellRules',WHITE,(0,0,.045),(.946,.946),(.003,.003,.997,.997),(5,5))
        studs((0,0,.047),(.902,.908),.013)
    with at((0,0,-1.671)):
        bench()
    with at((-1.595,1.642,.115)):
        press('Grey',COCOA,O,(1.015,1.075,.071),.022)
        press('Grey',WINE,(0,0,.043),(.959,1.012,.062),.019)
        press('Steel',ALLOY,(0,-.046,.079),(.804,.645,.048),.026)
        press('Oil',FLEX,(0,-.046,.108),(.711,.562,.029),.031)
        studs((0,0,.08),(.879,.917))
        for sign in BOTH:
            x=.197*sign
            rod('Oil',FLEX,(x,.341,.063),(x,.341,.136),.123,18,True)
            ball('Brass',BELL,(x,.341,.135),(.107,.105,.078),18,8)
            rod('Steel',STEEL,(x,.341,.208),(x,.341,.226),.021,9,True)
            box('Grey',SOCKET,(x,-.434,.081),(.212,.053,.038))
        box('Steel',STEEL,(.009,.289,.116),(.021,.237,.029))
        ball('Oil',INK,(.009,.361,.11),.041,9,6)
    for sign in BOTH:
        x=sign*1.739
        rod('Grey',CASING,(x,2.151,.159),(x,2.431,.159),.016,8)
        rod('Steel',STEEL,(x,2.431,.159),(x,2.431,.007),.018,8)
    strip((0,2.619,1.313),1.642,True,'fff6ed',.143)



def horizontal():
    # Another 90 degrees of red pilot cable. Local z=0 on the inside of
    # the parapet, facing the glass. Incoming connections are in the soffit.
    for s in BOTH:
        x=3.853*s
        box('Plaster',WALL,(x,1.431,-.117),(5.018,2.862,.234))
        box('Grey',LOW,(x,.575,.012),(5.018,1.15,.037))
        box('Grey',CHARCOAL,(x,.084,.046),(5.018,.168,.053))
        for j in range(1,8):
            u=(1.358+j*.622)*s
            box('Grey','665555',(u,.589,.034),(.008,.94,.012))
        box('Grey',IRONBLUE,(x,1.095,.051),(5.018,.068,.093))
        box('Grey',RUSTRED,(x,1.163,.049),(5.018,.036,.052))
        for j in range(4):
            u=s*(1.78+j*1.188)
            box('Steel',STEEL,(u,2.695,.207),(.067,.322,.065))
            box('Grey',HOOD,(u,2.614,.269),(.071,.061,.528))
        for i in range(2):
            u=(3.016+i*.301)*s
            rod('Steel',STEEL,(u,.164,.076),(u,2.562,.076),.024,8)
            for y in (.296,1.386,2.106):
                box('Grey',IRONBLUE,(u,y,.071),(.12,.042,.091))
        press('Grey',GLAZE,(s*3.161,1.639,.096),(.751,.652,.163),.05)
        press('Grey',CASE,(s*3.161,1.639,.19),(.705,.604,.028),.029)
        grille((s*3.161,1.724,.206),.451,.151,5)
        studs((s*3.161,1.639,.208),(.638,.503))
        press('Grey','ece0be',(s*3.161,1.5,.213),(.215,.106,.021),.01)
        box('Oil',INK,(s*3.161,1.5,.226),(.143,.04,.016))
        box('Grey',GLAZE,(s*4.871,1.427,.079),(.548,2.856,.17))
        box('Grey',LOW,(s*4.871,.553,.17),(.551,1.106,.047))
        box('Grey',SOCKET,(s*4.871,.099,.192),(.564,.198,.054))
        box('Grey',WINE,(s*4.871,1.147,.172),(.564,.097,.094))
        for i in range(3):
            with at((s*4.871,1.53+i*.164,.201),(0,0,.458)):
                box('Grey',HONEY,O,(.424,.081,.033))
    box('Grey',HOOD,(0,2.659,.305),(12.178,.042,.497))
    for i in range(6):
        c=[SOCKET,SPINDLE,BLACK,RUSTRED,SOCKET,IRONBLUE][i]
        z=.141+.061*i
        h=2.718+.008*(i%2)
        cable('Rubber',c,[(x,h,z+.012*sin(x)) for x in (-6,-4,-2,-.9,.3,1.9,3.4,4.8,6)],.028,7)
    for z in [.109,.508]:
        box('Steel',STEEL,(0,2.748,z),(12.159,.126,.027))
    # A red lead in its own saddle: it turns the corner but has no splice.
    for i in range(2):
        z=.212+.103*i
        rod('Grey',RUSTRED if i==0 else HONEY,(-RADIUS+z,2.482,z),(RADIUS-z,2.482,z),.033,9)
    for x in (-4.72,-2.659,-1.42,0,1.42,2.659,4.72):
        box('Grey',INK,(x,2.567,.269),(.04,.174,.061))
        box('Steel',STEEL,(x,2.437,.269),(.047,.04,.23))


def relay():
    # Blanked cross-passage opposite a numbered telephone. The jamb is
    # still just visible below the later infill on the fifth circuit.
    box('Plaster',WALL,(0,1.431,-.117),(2.723,2.862,.234))
    box('Grey',HOOD,(0,1.128,.049),(2.648,2.261,.148))
    for i in range(4):
        x=(i-1.5)*.631
        box('Grey','9c9994',(x,1.176,.143),(.603,2.099,.071))
        box('Grey','6e6b6b',(x,1.284,.191),(.518,1.748,.026))
        box('Grey','a29f99',(x,1.284,.202),(.48,1.711,.019))
        for y in (.288,1.91):
            grille((x,y,.22),.34,.178,5)
        box('Oil',INK,(x+.139,1.142,.239),(.068,.228,.091))
        box('Steel',STEEL,(x,1.625,.22),(.31,.105,.043))
        box('Paper',WAX,(x,1.625,.244),(.258,.059,.012))
        for k in range(6):
            box('Grey',SOCKET,(x-.09+k*.036,1.625,.253),(.017,.02,.011))


def launch():
    # Mouth of the room at the +Z fire wall, paired sill and dark lintel.
    for s in BOTH:
        x=s*1.408
        box('Grey',WALL,(x,1.43,1.169),(.185,2.86,2.338))
        box('Grey',LOW,(1.308*s,.562,1.169),(.043,1.124,2.338))
        box('Grey',SOCKET,(1.28*s,.089,1.169),(.04,.178,2.338))
        box('Grey',WINE,(1.27*s,1.114,1.169),(.066,.079,2.338))
        for j in range(2):
            z=.119+2.194*j
            box('Grey',IRONBLUE,(1.327*s,1.419,z),(.194,2.838,.25))
            box('Steel',STEEL,(1.24*s,1.171,z),(.083,2.32,.184))
            box('Grey',RUSTRED,(1.235*s,1.138,z),(.096,.107,.212))
        for j in range(3):
            z=.459+.139*j
            box('Steel',STEEL,(1.232*s,.018,z),(.043,.036,.067))
    box('Lime',WALL,(0,2.945,1.17),(2.847,.181,2.34))
    box('Grey',IRONBLUE,(0,2.546,2.314),(2.976,.589,.316))
    box('Grey',SOCKET,(0,2.264,2.314),(2.814,.064,.399))
    box('Steel',STEEL,(0,2.294,2.535),(2.729,.017,.073))
    switch_label(5,(0,2.551,2.517),1.841)
    for s in BOTH:
        box('Lamp',WHITEHOT,(s*1.168,2.552,2.477),(.167,.374,.035))
        for i in range(5):
            box('Grey',HOOD,(s*1.168,2.427+i*.062,2.51),(.231,.016,.067))
    strip((0,2.627,1.259),1.07,True,'f7e8cd',.127)
    box('Stone',FLOOR,(0,-.098,1.17),(2.803,.196,2.34))
    for i in range(4):
        box('Steel',STEEL,(0,.002,2.247+.035*i),(2.557,.004,.027))
    for x in BOTH:
        box('Grey',HONEY,(.879*x,.002,1.175),(.043,.004,2.156))


def slab():
    # Full-size grid on both sheets: the floor always meets its rotation.
    size=2*RADIUS
    box('Grey',CASE,(0,-.102,0),(size,.19,size))
    box('Plaster',WALL,(0,2.946,0),(size,.17,size))
    step=size/22
    for i in range(22):
        x=(i-10.5)*step
        for j in range(22):
            z=(j-10.5)*step
            c=pick([FLOOR,FLOOR,'bfad98','cfbfab','cabeb0'])
            paving('Stone',c,(x,0,z),(step-.004,step-.004))
            with at((x,2.855,z),(pi,0,0)):
                paving('Lime',GLAZE,O,(step-.016,step-.016))
    for i in range(4):
        with at(rot=(0,Q*i,0)):
            for z,w,c in [(4.161,.038,WINE),(4.237,.013,LOW),(5.558,.047,HONEY),
                          (5.67,.099,WINE),(5.788,.021,RUSTRED)]:
                grid('Grey',c,(9,1),lambda u,v: ((u*2-1)*(z+v*w),.002,z+v*w))
            box('Grey',SOCKET,(0,2.799,3.943),(7.865,.129,.135))
            for sign in BOTH:
                x=sign*3.165
                box('Grey','cab7a5',(x,2.741,4.477),(.193,.235,3.768))
                box('Steel',CASE,(x,2.625,4.466),(.22,.031,3.79))
            strip((4.876,2.675,4.735),.787,True,'ffecc5',.078)


def bells():
    # Four removable smoked windows on the reply comparator. The brass
    # plungers are separate parts. Their centres coincide with both Areas.
    press('Grey',SOCKET,(0,1.213,.177),(1.99,.66,.383),.054,.019)
    press('Grey',IRONBLUE,(0,1.231,.367),(1.941,.598,.053),.039)
    press('Steel',STEEL,(0,1.235,.394),(1.861,.528,.034),.025)
    press('Grey',WINE,(0,1.116,.419),(1.798,.248,.034),.029)
    for i in range(4):
        x=(i-1.5)*.422
        press('Oil',FLEX,(x,1.364,.43),(.392,.218,.063),.026,.009)
        press('Grey',SOCKET,(x,1.365,.462),(.344,.181,.009),.021)
    for s in BOTH:
        x=.45*s
        press('Grey',INK,(x,1.117,.442),(.799,.224,.057),.033)
    studs((0,1.214,.399),(1.857,.497),.016)


def pad(i):
    press('Brass',BELL,(0,0,-.054),(.749,.208,.108),.037,.014)
    switch_label(6+i,(0,0,.005),.666)


def subscriber():
    # Dial telephone and voucher exit. The handset shakes on its runners.
    for s in BOTH:
        box('Steel',CASE,(s*.42,.926,.165),(.069,.171,.341))
        line('Grey',IRONBLUE,(s*.42,.729,.043),(s*.42,.967,.313),.047)
    flat('Grey',CEDAR,(0,.993,.201),(1.299,.081,.497),.043)
    flat('Grey',TAN,(0,1.035,.201),(1.292,.015,.491),.042)
    press('Grey',IRONBLUE,(.255,1.138,.196),(.56,.219,.281),.033)
    press('Steel',STEEL,(.255,1.164,.337),(.49,.153,.023),.022)
    box('Grey',INK,(.255,1.165,.356),(.461,.049,.026))
    for i in range(5):
        box('Grey',WINE,(.069+i*.093,1.104,.352),(.048,.009,.01))


def ticket():
    # Along the guide, over the edge. UV follows the length of the paper.
    def pos(u,v):
        a=clamp_turn(v)
        return ((u-.5)*.42,-.086*(1.-cos(a))-.147*max(0,v-.423)/.577,
                .084*sin(a)+.078*max(0,v-.423)/.577)
    def clamp_turn(v):
        return min(1.,v/.423)*1.106
    grid('CallSlip', WHITE,(10,16),pos)


def symbol(short):
    if short:
        rod('Lamp',NEON,(0,0,0),(0,0,.008),.087,24,True)
    else:
        press('Lamp',NEON,(0,0,.005),(.412,.112,.01),.023,.004)


MODELS={'check_switchroom': window, 'check_pilot': horizontal,
        'check_relay': relay,'check_call_hall':launch,'check_cordfloor':slab,
        'check_headset':headset,'check_respond':bells,'check_caller':subscriber,
        'check_receiver':lambda:phone(O),'check_patchlog':ticket,
        'check_dashkey':lambda:pad(1),'check_dotkey':lambda:pad(0),
        'check_long':lambda:symbol(False),'check_short':lambda:symbol(True),
        **{'check_jack'+str(i+1):lambda k=i:switch_label(k,O,1.484) for i in range(5)}}

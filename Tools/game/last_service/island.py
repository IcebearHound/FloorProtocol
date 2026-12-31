"""HY-07 stock and the island platform. All window bays face local +Z."""
from fittings import *
from procession import blossom
from stockroom import suitcase, umbrella

ELM = '46675c'
BONE = 'c6c6b0'


def grab(p, skew=0.):
    with at(p,(0,skew,0)):
        rod('Rubber',INK,(-.041,0,0),(.041,0,0),.039,8)
        box('Suitcase','bcb4ad',(0,-.098,0),(.057,.177,.014))
        ring('Oil','b98854',(0,-.251,0),(.088,.096),.016,14)
        rod('Steel',WHITE,(0,-.132,-.009),(0,-.132,.011),.012,7,True)


def window(w,h,shadow=False,glass=True):
    # Glazing held clear of the gasket; faded advertisements show through.
    press('Steel','b4b6b8',O,(w+.108,h+.125,.032),.118,n=5)
    press('Rubber',INK,(0,0,.021),(w+.064,h+.073,.041),.104,n=4)
    press('Enamel','474b49',(0,0,.046),(w,h,.02),.087,n=4)
    if shadow:
        panel('Breath','cbded2',(0,0,.058),(w-.081,h-.077))
    else:
        panel('Track','b4d7d0',(0,0,.058),(w-.083,h-.079))
    if glass:
        panel('Glass',WHITE,(0,0,.067),(w-.077,h-.077))
    for s in BOTH:
        rod('Steel',STEEL,(-w*.372,s*(h*.5+.039),.051),(w*.372,s*(h*.5+.039),.051),.008,6)


def door():
    # Origin on the vertical middle of one sliding leaf, +Z inside the car.
    press('Steel',WHITE,(0,1.225,0),(1.054,2.449,.088),.033)
    press('Grey','e6e1cb',(0,1.626,.043),(.971,1.488,.022),.064)
    with at((0,1.587,.062)):
        window(.787,1.094)
    press('Chipped',WHITE,(0,.519,.049),(.961,.741,.037),.039)
    press('Steel',STEEL,(0,.109,.067),(.983,.171,.018))
    for s in BOTH:
        box('Rubber',INK,(s*.518,1.221,.052),(.039,2.442,.039))
        box('Dial','ffd793',(s*.47,1.224,.073),(.012,2.287,.018))
    warning((0,.946,.07),(.821,.087),GILT,11)
    grille((0,.462,.073),.724,.296,7)
    studs((0,.171,.082),(.813,.073))


def seats(span=3.72,n=6):
    box('Enamel','8e9c96',(0,.342,.262),(span,.223,.423))
    for i in range(n):
        x=span*((i+.5)/n-.5)
        width=span/n-.012
        color=pick(['527b73','5f7971','637c72','54716a']) if i else '9f7243'
        # A pressed plastic profile with upturned edges and a rolled lip.
        profile=[(.986,.072),(.962,.097),(.931,.113),(.617,.183),(.552,.198),
                 (.51,.224),(.471,.313),(.492,.476),(.506,.53),(.474,.567),(.439,.559)]
        def shell(u,v):
            y,z=profile[round(v*(len(profile)-1))]
            rise=.049*(u*2-1)**4
            return (x+(u-.5)*width,y+rise*v,z+rise*(1.-v))
        grid('Oil',color,(8,len(profile)-1),shell)
        rod('Steel',STEEL,(x-width*.441,.441,.553),(x+width*.441,.441,.553),.015,7)
    for s in BOTH:
        cable('Steel',WHITE,[(s*span*.5,.283,.207),(s*span*.5,.438,.55),(s*span*.5,.711,.571),
               (s*span*.5,.809,.486),(s*span*.5,.807,.042)],.024,9,smooth=3)
        box('Dial','83b09a',(s*span*.33,.239,.385),(.522,.019,.043))


def bench():
    seats()
    for s in BOTH:
        with at((s*.902,1.682,.032)):
            window(1.583,1.132)
        rod('Steel',STEEL,(s*1.849,.57,.578),(s*1.849,2.698,.578),.027,10)
        for y in (.716,2.431):
            rod('Oil',INK,(s*1.849,y,.578),(s*1.849,y+.134,.578),.035,8)
        box('Steel',STEEL,(s*1.842,1.378,.046),(.104,2.173,.054))
    box('Rubber',INK,(0,2.454,.01),(3.512,.182,.043))
    panel('Dial','79aa9c',(0,2.463,.034),(3.279,.011))
    for j in range(12):
        ball('Dial','ffc366' if j==9 else 'a0beaf',((j-5.5)*.277,2.463,.047),.021,7,4)


def paired():
    # These doors are fixed; those on the decision stop below really open.
    for s in BOTH:
        with at((s*.529,0,.013)):
            door()
        with at((s*1.534,1.641,.023)):
            window(.764,1.039,s<0,False)
        vent((s*1.54,.659,.079),(.669,.667),'9daba4')
    box('Enamel',WHITE,(0,2.517,.038),(2.236,.169,.077))
    for s in BOTH:
        box('Dial','ff462d',(s*.95,2.517,.085),(.139,.019,.015))


def car():
    # Four-metre cross-section. Cove is continuous from roof to side panels.
    box('Enamel','8e8278',(0,-.056,0),(4.824,.1,4.))
    for s in BOTH:
        for j in range(2):
            paving('Stone','78807a',(1.203*s,0,2*j-.999),(2.398,1.994),steps=(7,6))
        box('Rubber','232d2d',(s*1.523,.004,0),(.076,.006,4.))
        box('Brass',IVORY,(s*1.467,.005,0),(.016,.006,4.))
        with at((s*2.415,0,0),(0,-s*Q,0)):
            box('Grey','afbbb1',(0,1.331,-.061),(4.,2.67,.113))
            box('Chipped',WHITE,(0,.537,-.003),(3.998,.968,.007))
            box('Steel',STEEL,(0,.092,.022),(4.,.169,.062))
            box('Brass',STEEL,(0,.978,.018),(4.,.041,.016))
            for a in BOTH:
                box('Oil',INK,(a*1.981,1.32,.006),(.023,2.613,.027))
            radius=.589
            def arc(u,v):
                a=Q*v
                return (4.*(u-.5),2.553+cos(a)*radius,.586-sin(a)*radius)
            grid('Grey','b7b8a5',(5,12),arc)
            for a in (.036,.74,1.351):
                box('Steel',STEEL,(0,2.553+cos(a)*radius-.012,.601-sin(a)*radius),(4.,.036,.026))
            with at((0,2.857,.115),(.54,0,0)):
                grille(O,3.461,.219,4)
        rod('Steel',WHITE,(s*1.169,2.686,-2.),(s*1.169,2.686,2.),.028,9)
        for j in range(6):
            with at((1.169*s,2.686,((j+.5)/6-.5)*4.),(0,Q,0)):
                grab(O,rand(-.233,.297))
        for a in BOTH:
            rod('Steel',STEEL,(1.169*s,2.691,a*1.626),(1.169*s,3.131,a*1.626),.024,7)
        with at((s*.844,3.035,0),(0,Q,0)):
            strip(O,3.431)
    box('Steel','a8aaa2',(0,3.199,0),(3.682,.112,4.))
    box('Enamel','a7aaa6',(0,3.094,0),(.976,.1,3.94))
    for z in (-1.46,1.46):
        with at((0,3.039,z),(Q,0,0)):
            vent(O,(.789,.711),'acb1a2')


def rack():
    # The numbered ceiling brackets sit over the three real lanes.
    for z in (-.181,.181):
        box('Steel','9c9b8d',(0,2.936,z),(4.327,.123,.089))
        for x in (-1.12,0,1.12):
            box('Enamel',WHITE,(x,2.869,z),(.499,.093,.116))
            for s in BOTH:
                ring('Steel','737d75',(x+s*.112,2.771,z),.112,.015,15)
    for s in BOTH:
        lead((s*1.892,2.791,.176),(s*.121,2.881,-.118),.237,.014)
        lead((s*1.823,2.691,.171),(s*.194,2.956,.099),.488,.009,RED)


def chevrons():
    for i in range(3):
        for s in BOTH:
            with at((s*.139,.012,-i*.233),(0,-s*.66,0)):
                box('Beacon',BLUE,O,(.361,.01,.069))


def wedding():
    for i in range(2):
        paving('Silk','be9978',(0,.009,-1.+2*i),(1.816,1.991),steps=(8,9))
    for s in BOTH:
        box('Brass',WHITE,(s*.925,.01,0),(.028,.009,4.))
        # Gathered silk under the luggage rack.
        def bight(u,v):
            a=sin(u*pi)
            return (s*(1.743+.092*sin(u*69+2*v)+.123*a),2.99-.284*v-a*(.36+.37*v)+.041*cos(u*91),4.*(u-.5))
        grid('Silk',WHITE,(56,6),bight,reverse=s>0)
        for y in (.0,.91):
            cable('Brass',WHITE,[bight(j/32,y) for j in range(33)],.012,6)
        for j in range(4):
            lead((s*1.851,2.99,-1.871),(s*1.85,2.99,1.89),.61+j*.133,.007,RED)
        for z in (-1.87,):
            with at((s*1.737,2.611,z),(0,-s*Q,0)):
                blossom(O,.174)
                for i in BOTH:
                    grid('Silk',WHITE,(4,11),lambda u,v:(.087*i+.051*sin(v*7)+u*.056,
                          -.084-v*.861,.077*sin(6*v)+u*.037))


def broken():
    # Branching radial damage catches the tunnel lights. No fullbright pane.
    with at((-.831,1.591,.104)):
        for i in range(13):
            a=tau*i/13
            u,v=cos(a),sin(a)
            l=rand(.283,.437)
            p = [(0,0,0),(u*.103,v*.103,0),(u*.203+.054*v,v*.203-.054*u,0),(u*l,v*l,0)]
            cable('Oil','adc7c5',p,[.009,.005,.003,.001],5)
            cable('Oil','789a96',[p[1],(u*.084-.077*v,v*.091+.077*u,0),p[2]],.0018,5)
    for i in range(15):
        x=rand(-1.813,1.818)
        cable('Oil',pick(['3a341b','4e4b35','30332d']),
              [(x,2.611,.15),(x-.059,2.41,.28),(x-.116,2.115,.361),(x+.029,rand(.932,2.071),.473)],
              [.015,.018,.027,.002],5,smooth=3,oval=.31)


def vestibule():
    # Sightline at standing height: empty threshold, real depth beyond it.
    for s in BOTH:
        x=s*2.536
        box('Grey','acbcb3',(x,1.435,-1.725),(2.929,2.877,.091))
        box('Chipped',WHITE,(x,.472,-1.521),(2.881,.942,.033))
        box('Steel',STEEL,(x,.106,-1.496),(2.903,.173,.059))
        box('Grey','cfccb7',(x,1.793,-1.515),(2.917,1.664,.044))
        with at((s*2.284,1.689,-1.476)):
            window(1.644,1.19)
        # Pocket behind the rubber jamb. Both door leaves slide inside it.
        press('Steel',STEEL,(s*1.117,1.271,-1.441),(.209,2.566,.161),.042)
        box('Rubber',INK,(s*1.01,1.238,-1.459),(.041,2.467,.163))
        box('Dial','d9bf85',(s*1.065,1.241,-1.357),(.019,2.37,.016))
        for y in (.42,1.864):
            with at((s*1.102,y,-1.348),(0,0,Q)):
                warning(O,(.512,.048),GILT,7)
        press('Oil',INK,(s*1.111,2.281,-1.348),(.116,.267,.042))
        for v in BOTH:
            ball('Dial',RUBY if v>0 else '54302d',(s*1.111,2.284+v*.054,-1.313),(.036,.036,.016),9,5)
        rod('Steel',WHITE,(s*1.239,.016,-1.194),(s*1.239,2.814,-1.194),.029,11)
        for y in (.227,1.19,2.216):
            rod('Steel',WHITE,(s*1.239,y,-1.411),(s*1.239,y,-1.195),.023,7)
            rod('Oil',INK,(s*1.239,y-.054,-1.194),(s*1.239,y+.058,-1.194),.037,7)
        press('Enamel',WHITE,(s*2.296,2.471,-1.467),(2.081,.19,.059),.025)
        box('Oil',INK,(s*3.993,1.44,.143),(.091,2.939,3.721))
        with at((s*3.919,0,.271),(0,-s*Q,0)):
            seats(2.878,4)
            window_high=(0,1.642,.023)
            with at(window_high):
                window(2.111,1.019,True)
    box('Enamel','a3aa9a',(0,2.737,-1.618),(7.947,.527,.248))
    press('Steel',WHITE,(0,2.666,-1.422),(2.878,.442,.142),.042)
    press('Rubber',INK,(0,2.675,-1.349),(2.739,.309,.026),.035)
    for s in BOTH:
        for i in range(7):
            panel('Dial',GILT,(s*(1.069+i*.031),2.68,-1.331),(.014,.107-i*.008))
        rod('Steel',WHITE,(-3.77,2.716,s*.681),(3.77,2.716,s*.681),.027,9)
        for i in range(11):
            grab(((i-5)*.607,2.716,s*.681),rand(-.539,.555))
        strip((0,2.936,s*.891),3.71)
    box('Grey',BONE,(0,3.112,.381),(8.,.131,4.094))
    box('Grey',BONE,(0,1.507,2.31),(8.,3.107,.128))
    with at((0,1.638,2.189),(0,pi,0)):
        window(3.069,1.322)
    paving('Stone','757670',(0,0,.431),(8.,3.72),steps=(19,9))
    for i in range(4):
        box('Steel',STEEL,(0,.002,-1.456-.076*i),(2.306,.019,.057))
    panel('Lamp','bad5c6',(0,2.485,-1.405),(1.977,.021))

def plinth():
    # Independent cast sign, lamp hoods & enamelled station name. Staircase
    # and platform continue behind the negative space beneath the beams.
    for s in BOTH:
        for y,w in ((.083,.504),(.192,.331),(1.611,.167)):
            box('Enamel',WHITE,(s*1.636,y,-6.399),(w,y*2 if y>1. else .136,w*.79))
        box('Steel',STEEL,(s*1.636,1.644,-6.286),(.029,2.622,.021))
        lead((s*1.616,3.117,-6.347),(s*2.94,4.35,-6.267),.397,.017)
    press('Steel','acb2ab',(0,1.777,-6.428),(3.854,2.147,.201),.116,.024,5)
    press('Chipped',WHITE,(0,1.77,-6.322),(3.72,2.016,.061),.102)
    press('Enamel','9fb8ac',(0,2.061,-6.277),(3.508,.893,.041),.051)
    press('Rubber','0e1b20',(0,2.073,-6.242),(3.401,.776,.037),.052)
    press('Rubber','19262a',(0,1.231,-6.271),(2.811,.667,.1),.118)
    for s in BOTH:
        panel('Brass',WHITE,(0,2.072+s*.361,-6.217),(3.202,.013))
        studs((0,2.071+s*.243,-6.211),(3.256,.131))
        vent((s*1.609,1.231,-6.24),(.298,.522),'abb9b1')
        box('Steel',STEEL,(s*1.636,2.853,-6.411),(.24,.045,.514))
        box('Dial',BLUE,(s*1.281,2.637,-6.283),(.853,.02,.022))
    box('Enamel',WHITE,(0,2.912,-6.294),(3.985,.126,.696))
    strip((0,2.796,-6.047),2.987)


def signal(circle=True):
    # The only lit shape in the housing is the punched symbol on the ticket.
    press('Oil','121519',(0,0,-.028),(.577,.567,.069),.076)
    studs((0,0,.012),(.462,.461),.014)
    if circle:
        ring('Brass',STEEL,(0,0,.019),.192,.056,31)
        ring('Beacon','ffbd27',(0,0,.044),.187,.042,36,9)
    else:
        points=[(0,.218,.051),(-.215,-.149,.051),(.215,-.149,.051)]
        for i in range(3):
            rod('Beacon','ffbd27',points[i],points[(i+1)%3],.036,8)
            ball('Beacon','ffbd27',points[i],.036,8,5)


def arch():
    # A pair of tiled piers and bowstring truss.
    for s in BOTH:
        with at((s*3.51,0,0)):
            box('Enamel',WHITE,(0,2.14,0),(.727,4.37,.749))
            for y in (.72,2.109,3.498):
                box('Tiles','c1d7cf',(0,y,0),(.791,1.385,.823))
            for y,h in ((.176,.336),(1.041,.132),(1.227,.039),(3.721,.209),(4.119,.189)):
                box('Chipped',WHITE,(0,y,0),(.864,h,.892))
            for sign in BOTH:
                box('Steel',WHITE,(sign*.374,2.069,.439),(.043,3.727,.042))
            box('Enamel',WHITE,(0,4.334,0),(1.041,.393,1.111))
            vent((0,.541,.441),(.395,.315),'8b9d96')
            with at((0,2.371,.45)):
                press('Steel',STEEL,O,(.64,1.434,.093),.087)
                press('Oil',ELM,(0,0,.052),(.568,1.37,.051),.067)
                panel('Print',IVORY,(0,.31,.083),(.537,.738),(.661,.021,.991,.973))
                panel('Dial',IVORY,(0,-.125,.085),(.508,.021))
        line('Enamel',WHITE,(s*3.22,3.831,0),(s*2.039,5.338,0),.194,.381)
    for y in (4.381,5.31):
        box('Enamel',WHITE,(0,y,0),(17.7,.184,.491))
    for i in range(16):
        line('Steel',STEEL,((i-8)*.991,4.423 if i%2 else 5.251,0),
            ((i-7)*.991,5.251 if i%2 else 4.423,0),.076,.117)


def stair():
    # Footbridge to nowhere. At eye level the handrails make a second
    # perspective behind the stand rather than terminating at a blank wall.
    for i in range(23):
        z=-8.17-i*.316
        box('Stone','8b9191',(0,.092+.181*i,z),(4.826,.18,.318))
        box('Brass',STEEL,(0,.177+.181*i,z+.136),(4.801,.017,.027))
        if i%5==1:
            panel('Dial',BLUE,(0,.108+.181*i,z+.162),(.194,.029))
    for x in (-2.26,0,2.26):
        for i in range(8):
            y=.184+.54*i
            z=-8.143-i*.948
            rod('Steel',STEEL,(x,y,z),(x,y+.936,z),.026,7)
        for h in (.276,.923):
            rod('Steel',WHITE,(x,.172+h,-8.107),(x,4.251+h,-15.17),.037,9)
    box('Enamel',WHITE,(0,4.161,-16.),(7.,.129,2.702))
    panel('Print','827463',(0,5.839,-17.23),(7.1,3.413))
    for s in BOTH:
        box('Tiles','aebbaa',(s*2.622,2.496,-12.971),(.307,5.014,8.407))
        for i in range(6):
            y=1.36+i*.546
            box('Dial',MINT,(s*2.379,y,-9.25-i*.892),(.198,.091,.496))


def island(open_sky=False):
    # Stone courses, tactile paving and the dark line of the other track.
    for j in range(4):
        for i in range(8):
            paving('Stone',pick(['8f9084','838885','8c9490']),((i-3.5)*2.79,-.014,-2.997-j*2.378),
                   (2.781,2.37),steps=(6,6))
    box('Rubber',INK,(0,-.084,-6.521),(22.5,.099,9.53))
    for z in (-1.817,-1.92,-2.661):
        box('Steel',STEEL,(0,-.006,z),(21.,.021,.051))
    for j in range(26):
        x=(j-12.5)*.739
        box('Oil','bf892b',(x,-.001,-2.302),(.73,.034,.489))
        for i in range(5):
            box('Oil','d7a242',(x+.117*(i-2),.021,-2.301),(.061,.017,.384))
    for z in (-5.799,-10.88):
        with at((0,0,z)):
            arch()
        if open_sky:
            for s in BOTH:
                lead((0,4.362,z),(s*3.71,4.376,z+.09),.537,.016)
                strip((s*1.525,4.067,z+1.03),2.198,True,'becfe7',.593)
                rod('Steel',STEEL,(s*1.525,4.768,z+1.23),(s*1.525,4.768,z),.048,7)
            plinth()
            return
    box('Lime','67695d',(0,5.553,-7.847),(21.,.252,13.041))
    box('Lime','41494b',(0,2.631,-18.369),(23.,5.422,.306))
    for s in BOTH:
        for i in range(3):
            x=s*(1.9+.34*i)
            rod('Steel','b09681',(x,4.637,-1.625),(x,4.637,-14.616),.104-i*.021)
        for i in range(4):
            x=s*(1.673+2.493*i)
            strip((x,4.079,-4.148),2.074,True,'c2edd9',1.23)
            strip((x,4.014,-8.433),2.067,i!=2,'9cbeb8',1.27)
            box('Rubber',INK,(s*(3.53+.691*i),.012,-6.262),(.054,.026,8.781))
        with at((s*6.091,0,-7.401)):
            box('Tiles','adb7ac',(0,2.311,-.498),(6.081,4.649,.496))
            box('Steel','667774',(0,2.11,-.244),(5.371,2.764,.051))
            panel('Print','cdbb9e',(0,2.11,-.207),(5.249,2.624))
            seats(4.641,8)
            for j in range(4):
                box('Steel',STEEL,((j-1.5)*1.167,.124,.241),(.094,.246,.329))
        with at((s*9.071,0,-6.34),(0,-s*Q,0)):
            # Local X runs along +/-Z. Keep the rear edge and vent fixed;
            # stop at z=-1.8885, behind the platform lip and clear of B10.
            box('Plaster',WHITE,(-s*.48,2.71,0),(9.863,5.418,.332))
            vent((0,2.15,.221),(3.744,3.123))
        # Lower catwalk ceiling over the train; suspension stays above sign.
        raceway((s*1.166,4.786,-6.015),8.3)
        for z in (-2.99,-6.91,-8.39):
            lead((s*3.623,4.344,z),(s*.027,4.64,z),rand(.539,.98),.022)
    stair()
    plinth()


def public_bench():
    seats(2.202,4)
    for side in BOTH:
        box('Steel',STEEL,(side*.809,.175,.25),(.103,.341,.299))
        box('Oil',INK,(side*.809,.029,.25),(.212,.063,.481))
    umbrella((.817,.087,.69),RED,.182)
    suitcase((-.431,.732,.331),.716,.457,.41,hero=True)


def baggage():
    for i in range(3):
        for j in range([3,4,2][i]):
            with at(((i-1)*.649,.22+j*.42,.079*rand(-1,1)),(0,rand(-.197,.281),rand(-.077,.07))):
                suitcase(O,.637,.396,.589,hero=j==1)
    umbrella((-.61,1.16,-.124),INK,.26)
    umbrella((-.567,1.17,-.15),RED,.08)


def stackpipe():
    # Bleeding elbows, stop cocks and a receding bank of return steam lines.
    for i in range(3):
        x=(i-1)*.469
        cable('Steel',('aa7852','b77045','997966')[i],
              [(x,-.19,0),(x,1.181,0),(x,1.893,0),(x,2.442,-.241),
               (x,2.577,-.691),(x,2.577,-3.276)],.199 if i!=1 else .232,16,smooth=2)
        for y in (.328,1.466):
            with at((x,y,0),(Q,0,0)):
                flange(O,.256,n=6)
        if i!=1:
            pressure((x,1.796,.191),.151,-1.49+i*1.912)
    with at((0,.962,.283)):
        flange(O,.319)
        with at((0,0,.168)):
            wheel('9b2c18')
    box('Enamel',WHITE,(0,.186,.188),(1.455,.149,.119))
    warning((0,.184,.254),(1.44,.104),GILT,14)


MODELS = {'car':car,'bench':bench,'doors':paired,'rack':rack,'arrows':chevrons,
          'wedding':wedding,'broken':broken,'threshold':vestibule,'door':door,
          'platform':island,'roundel':signal,'delta':lambda:signal(False),
          'seat':public_bench,'baggage':baggage,'bleeder':stackpipe}

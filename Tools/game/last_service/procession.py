"""A funeral pretending to be a red wedding. Hairpins and tassels face the doors."""
from patients import *


def fringe(p, length, strands, spread, color=RED, dark='550e11'):
    with at(p):
        rod('Brass',WHITE,(0,.012,0),(0,-.031,0),spread*.81,9,True)
        for i in range(strands):
            a = tau*i/strands
            x,z = cos(a)*spread,sin(a)*spread
            cable('Hair' if color==INK else 'Oil',pick([color,dark]),
                  [(x*.6,-.022,z*.6),(x,-length*.37,z),(x*1.3+.012,-length*rand(.84,1.08),z*1.3)],
                  [spread*.39,spread*.34,.0012],5)


def blossom(p, size):
    with at(p,(rand(-.26,.16),rand(-.17,.17),rand(-.27,.24)),size):
        for i in range(6):
            with at(rot=(0,0,i*tau/6)):
                ball('Oil','940c14',(0,.49,0),(.34,.495,.24),7,5)
                cable('Brass',WHITE,[(-.18,.133,.15),(0,.79,.19),(.192,.25,.11)],
                      .044,5)
        ball('Brass',WHITE,(0,0,.264),.266,8,6)


def bride():
    # The train flares away from the aisle. Separate front and back panels so
    # that the phoenix is centred at the front, not split over the UV seam.
    lower = [(1.09,.202,.165,0,-.01),(.897,.228,.201,0,-.026),(.729,.238,.239,.01,-.069),
             (.582,.246,.252,.012,-.094),(.404,.291,.306,.027,-.106),
             (.234,.341,.374,.021,-.133),(.092,.462,.501,0,-.187),
             (.043,.532,.601,0,-.259),(.005,.579,.703,0,-.341)]
    for start in (-Q,Q):
        def hem(a,v):
            ripple=.017*cos(a*16+v*1.2)+.009*cos(a*26-v*.8)
            return ripple,.019*v*v*(1.+sin(a*14+v*1.4)),ripple
        lathe('Silk',WHITE,lower,56,span=(start,start+pi),pleat=hem)
    lathe('Silk',WHITE,[(1.526,.102,.11),(1.443,.27,.132),(1.345,.287,.175),
          (1.267,.221,.183),(1.113,.181,.139),(.989,.239,.194),(.869,.261,.207),
          (.749,.288,.253),(.644,.272,.263)],52,pleat=drape)
    belts((0,1.076,0),.219,.118,.161,'6f2120')
    for side in BOTH:
        cable('Brass',WHITE,[(side*.069,1.536,.042),(side*.142,1.411,.133),
              (.006,1.247,.198),(-side*.184,1.119,.078)],.013,8,smooth=4)
        cable('Brass',WHITE,[(side*.121,1.03,.148),(side*.089,.863,.218),
              (side*.134,.681,.243),(side*.163,.289,.211),(side*.208,.081,.322)],.009,6,smooth=4)
        for j in range(3):
            cable('Brass',WHITE,[(0,1.208+j*.051,.2),(side*.142,1.233+j*.066,.193),
                  (side*.258,1.354+j*.043,.071)],.004,6,smooth=3)
        # The cuffs fall open, the palms too low for a human arm.
        sleeve = [(1.406,.093,.094,side*.215,.016),(1.33,.136,.161,side*.284,.037),
                  (1.195,.144,.170,side*.33,.069),(1.03,.129,.144,side*.364,.094),
                  (.856,.158,.207,side*.419,.1),(.714,.181,.264,side*.445,.063),
                  (.566,.194,.356,side*.469,-.016)]
        lathe('Silk',WHITE,sleeve,32,pleat=drape)
        lathe('Veil',WHITE,[(.679,.194,.293,side*.45,.051),(.64,.193,.304,side*.452,.039),
              (.612,.201,.329,side*.469,.019)],30)
        for j in range(2):
            cable('Brass',WHITE,[(side*.286,.62+j*.057,.172),(side*.472,.618+j*.053,.357),
                  (side*.647,.62+j*.071,.172)],.011,7,smooth=4)
        wrist=(side*.472,.649,.497)
        cable('Skin','c4b3a2',[(side*.41,.805,.136),(side*.436,.701,.338),wrist],
              [.071,.048,.034],12,smooth=3)
        with at(wrist,(-.296,-side*.637,side*.073),.971):
            hand(side,'hang','d4c6b8')
            for y in (.008,.037):
                with at((-side*y*.27,y,-y*.497),(Q-.417,0,0)):
                    ring('Brass',WHITE,O,.047,.007)
        fringe((side*.226,1.064,.084),.377,6,.019)
    for j in range(5):
        ball('Brass',WHITE,(0,1.329-j*.063,.18),.017,8,6)
    blossom((0,1.071,.182),.082)
    cable('Skin',ASH,[(0,1.4,0),(0,1.656,.11)],[.102,.08],15)
    with at((0,1.731,.147),(.093,.032,-.161)):
        ball('Hair','161117',(0,.04,-.138),(.229,.24,.193),24,15)
        ball('Hair','191115',(0,.217,-.161),(.17,.129,.128),18,12)
        mask('bride',.307,.384)
        for s in BOTH:
            ball('Hair','201517',(s*.177,.079,-.119),(.06,.122,.076))
            for j in range(5):
                x=s*(.12+.012*j)
                cable('Hair','1b1216',[(s*.112,.126,.014),(x,.012,.031-j*.012),
                    (x*1.1,-.109,.036-j*.009),(x*1.16,-.446-j*.062,.106-j*.013)],
                    [.013,.018,.012,.002],6,smooth=3)
            for i in range(11):
                x,z = s*rand(.124,.212),rand(-.301,-.019)
                cable('Hair',pick(['180f11','100d10','1e1b1b']),
                    [(x*.64,.11,-.084),(x,-.039,z),(s*.279,-.312,z-.073),
                     (s*rand(.294,.42),-.708,z-.153),(s*rand(.212,.413),rand(-1.047,-1.433),z-.203)],
                     [.024,.032,.024,.017,.001],6,smooth=3)
            # Double phoenix pins, flower comb and a chain brushing the cheek.
            for i in range(3):
                pin = (s*(.242+.061*i),.256-.058*i,.014)
                cable('Brass',WHITE,[(s*.035,.142,0),(s*.193,.175,.019),pin],
                      [.013,.018,.009],7,smooth=2)
                blossom(pin,.055-i*.005)
                length = .216+.115*i
                rod('Brass',WHITE,pin,V(pin)-Y*length,.0043,5)
                for j in range(4):
                    ball('Brass',WHITE,V(pin)-Y*(length*(j+1)/4),.011,6,4)
                fringe(V(pin)-Y*length,.137,5,.012,'871216')
            for i in range(6):
                a = i*.253+.1
                p = (s*.181*sin(a),.171+.031*sin(a),.111*cos(a))
                ball('Brass',WHITE,p,.022,7,6)
                if i in (2,4):
                    blossom(V(p)+V((.017,.044,.014)),.047)
        blossom((0,.213,.124),.067)


def veil():
    # A folded kerchief; the open edge lifts above the mouth on the bell.
    profile=[(.198,.013,.015,0,-.073),(.183,.174,.224,0,-.066),
             (.144,.277,.296,0,-.044),(.036,.31,.309,0,-.02),
             (-.137,.339,.324,0,-.007),(-.278,.362,.342,0,-.016),
             (-.417,.416,.369,0,-.008)]
    def fold(a,v):
        k = .022*sin(a*11+v*2.39)*v+.016*sin(a*17-v*1.6)*v
        return k, v**3*(.014*sin(9*a)+.032*cos(a*3)), k
    for start in (-Q,Q):
        lathe('Silk',WHITE,profile,48,span=(start,start+pi),pleat=fold)
    for i in range(42):
        a = i*tau/42
        w,dy,z = fold(a,1.)
        start = V(((.416+w)*sin(a),-.414+dy,(.369+z)*cos(a)-.008))
        cable('Brass',WHITE,[start,start-Y*.033,start-Y*rand(.05,.109)],[.006,.005,.002],5)
        if i%4==0:
            ball('Brass',WHITE,start-Y*.041,.009,6,4)


def lamp():
    profile = [(.244,.097,.097),(.211,.167,.167),(.142,.209,.209),(.062,.231,.231),
               (0,.235,.235),(-.062,.231,.231),(-.142,.209,.209),(-.211,.167,.167),(-.244,.097,.097)]
    lathe('Wick',lambda u,v: tint('ffb789',.91+.073*sin(v*97)-.32*abs(v*2-1)),profile,28)
    for i in range(12):
        a = (i+.5)*tau/12
        cable('Brass','d59961', [((r+.002)*sin(a),y,(r+.002)*cos(a)) for y,r,_ in profile],.0055,5)
    for s in BOTH:
        with at((0,s*.211,0),(Q,0,0)):
            ring('Brass',WHITE,O,.168,.012,24)
            ring('Rubber','521515',(0,0,-s*.03),.113,.023,24)
        rod('Brass',WHITE,(0,s*.237,0),(0,s*.276,0),.119,16,True)
    rod('Oil',CLOT,(0,.276,0),(0,1.274,0),.006,6)
    for y in (-.29,-.343):
        ball('Oil','a61211',(0,y,0),.043,9,6)
    fringe((0,-.37,0),.228,9,.044)


MODELS={'bride':bride,'veil':veil,'lamp':lamp}

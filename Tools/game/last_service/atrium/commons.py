"""Common hardware from reception to the service level, Y-up, surfaces facing +Z."""
from math import pi, cos, sin, tau, sqrt
from shop import (BOTH, O, Q, at, panel, paving, box, press, line, cable, rod, ring,
                  ball, lathe, grid, rand, pick, tint, WHITE)
from fittings import grille, warning, studs
from stationery import NEAR, BONE, BLUE, GREY, BRIGHT, COPPER, RUSSET, WAX, rounded
from plates import device, station, service, note, notice, sign
from fabric import pane, etch


def emergency_receiver():
    # Lower rubber boot is the live pivot. The armoured cord stays behind
    # while the top earpiece comes off the fork, never pulling a cable loose.
    red='bf3927'
    press('Powder',red,(0,.184,.067),(.085,.301,.072),.033,.013,5)
    for s in BOTH:
        y=.184+s*.177
        cable('Powder',red,[(0,.184+s*.084,.064),(0,.184+s*.14,.069),(0,y,.058),(0,y,.013)],
              .044,13,smooth=3)
        ball('Powder',red,(0,y,.032),(.065,.066,.059),17,10)
        for mat,c,depth,r in [('Rubber',NEAR,.006,.064),('Powder','a11f1a',-.006,.063),
                              ('Steel',GREY,-.017,.059),('Rubber','0d111d',-.021,.052)]:
            rod(mat,c,(0,y,depth),(0,y,depth+.013),r,22,True)
        for i in range(16):
            t=i*tau/16
            u,v=.039*cos(t),y+.039*sin(t)
            rod('Steel','6e6c73',(u,v,-.022),(u,v,-.02),.003,6,True)
    for i in range(6):
        rod('Rubber','302932',(0,-.046-i*.01,.052),(0,-.039-i*.01,.052),.021-i*.0015,10,True)


def quiet():
    """A real hiding bay, with a double wall, louvres and a viewing slot.
    Slot spans a standing and crouched sight line; no camera hiding behind a solid."""
    c='778298'
    box('Alloy',NEAR,(0,.059,0),(1.133,.116,.907))
    for x in BOTH:box('Powder',c,(x*.527,1.126,0),(.062,2.198,.921))
    box('Powder',c,(0,1.126,-.431),(1.113,2.207,.074))
    box('Powder',BRIGHT,(0,2.184,0),(1.139,.085,.936))


def vent_leaf(side):
    with at((side*.256,0,.453)):
        for y,h in [(.482,.772),(2.034,.182)]:
            press('Powder','a4aabd',(0,y,0),(.492,h,.045),.015,.006)
        for j in range(11):
            y=.877+.098*j
            with at((0,y,0),(.22,0,0)):
                box('Powder','989ca6',O,(.471,.047,.063))
            box('Steel','c1c4c9',(0,y+.019,.034),(.467,.013,.014))
        for x in BOTH:box('Powder',BRIGHT,(x*.233,1.392,0),(.03,1.198,.056))
        grille((0,.266,.023),.335,.132,4)
        box('Alloy','4f5468',(0,2.042,.029),(.173,.067,.014))
        for y in [.515,.776,1.775]:
            rod('Steel',BRIGHT,(side*.249,y-.048,.024),(side*.249,y+.048,.024),.016,8,True)
        if side>0:
            cable('Steel',BRIGHT,[(-.182,.544,.025),(-.182,.544,.091),
                                   (-.182,.754,.091),(-.182,.754,.025)],.016,8,smooth=2)
def bin_receptacle():
    lathe('Steel',GREY,[(.499,.198,.198),(.426,.191,.191),(.241,.165,.165),
                         (.031,.138,.138),(.008,.141,.141)],14)
    rod('Rubber',NEAR,(0,.437,0),(0,.481,0),.186,15,True)
    for i in range(7):
        with at((rand(-.112,.1),.479,rand(-.1,.087)),(rand(-.46,.31),rand(0,3.14),0)):
            ball('Paper',pick([WAX,NEAR,'cbaf91']),O,(.058,.046,.064),7,4)
    rod('Alloy',NEAR,(0,.459,0),(0,.478,0),.199,15)
    for j in range(12):
        with at(rot=(0,tau*j/12,0)):
            line('Alloy','858b99',(0,.032,.139),(0,.441,.193),.008,.008)


def urn():
    lathe('Powder','945d49',[(.532,.244,.244),(.51,.252,.252),(.49,.24,.24),
                       (.081,.166,.166),(.043,.144,.144),(.012,.147,.147)],20)
    rod('Rubber','37291e',(0,.451,0),(0,.5,0),.231,20,True)
    for i in range(19):
        az=rand(.0,tau)
        h=rand(.276,.942)
        width=rand(.036,.075)
        length=rand(.227,.576)
        with at((rand(-.112,.118),.47,rand(-.119,.112)),(0,az,0)):
            def curve(u,v):
                return ((u-.5)*2*width*(.009+sin(pi*v)**.72),
                        h*sin(v*1.931)+.028*(1-abs(u-.5)*2)*sin(pi*v)-v**3*length*.32,
                        .023+length*(v**1.416))
            color=pick(['575822','493d25','76601c','75632b','6b732e','aa8337'])
            grid('Cotton',color,(4,8),curve)
            cable('Powder','a1854c',[curve(.5,j/7) for j in range(8)],[.0049-j*.00063 for j in range(8)],4)


def extinguisher(p=O):
    with at(p):
        lathe('Powder','9a231b',[(.584,.032,.032),(.553,.061,.061),(.519,.086,.086),
                        (.477,.093,.093),(.053,.093,.093),(.014,.085,.085)],16)
        for y in [.03,.411]:
            rod('Rubber',NEAR,(0,y,0),(0,y+.034,0),.096,15,True)
        press('Paper','dfceb5',(0,.281,.087),(.119,.192,.012),.008,.003)
        for i in range(7):panel('Oil',RUSSET if i==0 else NEAR,(0,.336-.019*i,.095),(.093,.009))
        rod('Brass',COPPER,(0,.573,0),(0,.655,0),.025,9,True)
        cable('Rubber',NEAR,[(0,.603,0),(.114,.648,0),(.151,.583,0),(.124,.467,0),(.118,.206,0)],.014,8,smooth=2)
        box('Rubber',NEAR,(-.045,.647,0),(.174,.024,.045))
        line('Powder','c83c2c',(-.108,.702,0),(.026,.659,0),.017,.027)
        rod('Powder',WAX,(0,.597,0),(0,.597,.057),.026,10,True)
        rod('Alloy',NEAR,(0,.602,.058),(.014,.587,.058),.003,5)


def hydrant():
    press('Powder','8f271e',(0,1.212,.129),(.967,1.33,.227),.027)
    for h,w in [(.818,.231),(1.485,.588)]:
        panel('AtrPublic','ffffff',(0,h,.246),(.879,w),service(0))
    box('Powder',RUSSET,(0,.826,.249),(.904,.457,.013))
    grille((0,.837,.261),.659,.176,5)
    for s in BOTH:
        box('Alloy','561c16',(s*.451,1.212,.246),(.029,1.262,.029))
        rod('Steel',BRIGHT,(s*.424,1.097,.258),(s*.424,1.097,.29),.022,8,True)


def cooler():
    press('Powder','c4c4bc',(0,.361,0),(.452,.674,.408),.016)
    box('Rubber',NEAR,(0,.037,0),(.421,.073,.367))
    box('Powder','8a8580',(0,.836,-.116),(.441,.293,.162))
    for s in BOTH:box('Powder','eaddc9',(s*.196,.816,0),(.06,.354,.387))
    press('Powder','d6d4cd',(0,1.115,0),(.46,.304,.414),.029)
    panel('AtrPublic',WHITE,(0,1.108,.212),(.342,.224),service(2))
    for s in BOTH:
        rod('Powder',RUSSET if s<0 else BLUE,(s*.086,.892,.078),(s*.086,.968,.078),.019,9)
    for j in range(7):box('Steel',BRIGHT,(0,.704,.008+j*.028),(.31,.021,.014))
    lathe('Powder','597eab',[(1.784,.008,.008),(1.769,.141,.141),(1.737,.16,.16),
                              (1.422,.16,.16),(1.33,.078,.078),(1.252,.05,.05)],18)
    for y in [1.419,1.505,1.656,1.731]:rod('Oil','6988b3',(0,y,0),(0,y+.018,0),.164,20)


def drinks():
    press('Powder','683029',(0,.966,0),(1.104,1.886,.752),.066,.023)
    press('Powder','cbbba6',(0,1.008,.375),(.998,1.715,.084),.047)
    for i in range(2):
        y=1.552-i*.459
        press('Rubber',NEAR,(0,y,.424),(.747,.46,.041),.022)
        panel('AtrPublic',WHITE,(0,y,.446),(.701,.416),service(3))
        box('Lamp','ffcb8a',(0,y+.202,.457),(.635,.011,.023))
        for j in range(3):panel('Dial','ffc372',((j-1)*.215,y-.175,.449),(.074,.017))
    box('Alloy',NEAR,(0,.493,.424),(.731,.242,.056))
    box('Steel',GREY,(0,.541,.458),(.664,.103,.046))
    box('Rubber',NEAR,(0,.091,.341),(1.153,.176,.132))
    grille((0,.224,.424),.76,.081,3)


def stall():
    # Porcelain pan modelled around the opening; lift the cistern clear of the pipe.
    rounded('Powder','ccc7bd',(0,.198,-.061),(.298,.387,.449),.083)
    lathe('Powder','ededeb',[(.39,.121,.184),(.411,.171,.226),
           (.391,.201,.289),(.301,.176,.264),(.223,.129,.18)],22)
    rod('Oil','5b565d',(0,.281,0),(0,.319,0),.151,18,True)
    with at((0,.426,0),(Q,0,0)):ring('Powder','e5e3df',O,(.169,.221),.034,26,7)
    press('Powder','d1d1cd',(0,.618,-.334),(.432,.479,.193),.047,.019)
    rounded('Powder','ece7e2',(0,.871,-.334),(.47,.047,.23),.042)
    rod('Steel',BRIGHT,(0,.887,-.334),(0,.908,-.334),.032,10,True)
    box('Steel',BRIGHT,(0,.356,-.34),(.161,.204,.104))
    with at((.511,.773,0)):
        rod('Steel',GREY,(-.072,0,0),(.072,0,0),.014,8)
        rod('Paper',WAX,(-.052,0,0),(.054,0,0),.071,14,True)
        panel('Paper',WAX,(0,-.07,.071),(.098,.147))


def basin():
    # Wall mounted, plumbed underneath. Z=0 at the wall, front at .637.
    press('Powder','ebe5db',(0,.766,.336),(.857,.174,.554),.042)
    rounded('Powder','e0e0dd',(0,.763,.361),(.729,.199,.444),.116)
    rounded('Alloy','999795',(0,.864,.382),(.637,.017,.362),.129,.006)
    rounded('Powder','c3c6ca',(0,.874,.382),(.583,.018,.341),.124)
    rod('Steel',GREY,(0,.883,.396),(0,.888,.396),.026,10,True)
    cable('Steel','bababb',[(0,.87,.361),(0,.346,.372),(0,.296,.263),(0,.394,.156),
                              (0,.428,.029)],.034,10,smooth=2)
    for x in (-.28,.28):
        rod('Steel',BRIGHT,(x,.701,.036),(x,.701,.493),.026,8)
        line('Alloy',GREY,(x,.711,.427),(x,.441,.028),.046,.036)
    cable('Steel','d6d6da',[(0,.848,.147),(0,1.086,.147),(0,1.129,.217),
                            (0,1.102,.312),(0,1.029,.324)],.023,11,smooth=3)
    for s in BOTH:
        rod('Steel',BRIGHT,(s*.129,.843,.139),(s*.129,.932,.139),.022,9)
        rod('Oil','b1372e' if s<0 else BLUE,(s*.129,.916,.139),(s*.129,.948,.139),.034,9)
    box('Steel',BRIGHT,(0,1.648,.042),(.748,.912,.077))
    panel('Oil','888997',(0,1.648,.083),(.716,.879))
    panel('Glass','ffffff',(0,1.648,.089),(.711,.877))
    box('Alloy','dcdde1',(0,2.147,.136),(.767,.061,.217))
    box('Lamp','fff1d6',(0,2.117,.148),(.674,.017,.131))


def shower():
    for y in (.317,1.874):
        rod('Steel',GREY,(0,y,0),(0,y,.11),.033,9)
    cable('Steel',BRIGHT,[(0,.82,.109),(0,2.147,.109),(0,2.236,.337),(0,2.19,.527)],.016,9,smooth=2)
    with at((0,2.168,.507),(-.273,0,0)):
        rod('Steel',BRIGHT,(0,-.041,0),(0,.019,0),.091,13,True)
    for s in BOTH:
        rod('Steel',BRIGHT,(s*.12,.919,.069),(0,.919,.086),.026,8)
        rod('Powder',BLUE if s>0 else RUSSET,(s*.12,.922,.073),(s*.12,.922,.178),.037,10,True)
    box('Steel',GREY,(0,.006,.414),(.198,.011,.198))
    for i in range(6):paving('Rubber',NEAR,(0,.013,.353+i*.024),(.154,.014))


def terminal():
    # Console can be wall mounted or mounted at a desk end. User side +Z.
    press('Alloy',NEAR,(0,0,.114),(.706,.836,.239),.038,.018)
    press('Powder','c2c0b7',(0,0,.231),(.663,.791,.076),.029)
    press('Rubber',NEAR,(0,.105,.266),(.531,.422,.043),.021)
    box('Oil','101628',(0,.111,.291),(.487,.348,.019))
    for side in BOTH:
        for i in range(4):
            x=side*(.15+i*.034)
            panel('Alloy',GREY,(x,-.193,.272),(.016,.086))
    for i in range(3):
        x=(i-1)*.094
        rod('Steel',GREY,(x,-.308,.258),(x,-.308,.289),.034,10,True)
        rod('Oil',('ad3826','c0ac86','285089')[i],(x,-.308,.292),(x,-.308,.304),.024,10,True)
    panel('Dial','ffc36b',(-.219,.34,.272),(.05,.016))
    for s in BOTH:
        rod('Alloy',NEAR,(s*.214,-.383,.097),(s*.214,-.619,.097),.017,7)
        cable('Rubber',NEAR,[(s*.214,-.603,.097),(s*.214,-.714,.097),(s*.146,-.756,.072),
                              (s*.124,-.737,-.014)],.011,7,smooth=2)


def lockerbox():
    for i in range(3):
        x=(i-1)*.486
        for s in BOTH:
            box('Powder',BLUE,(x+s*.238,.992,0),(.021,1.955,.612))
        for j in range(4):
            y=.318+.451*j
            box('Alloy',NEAR,(x,y,0),(.471,.451,.585))
            press('Powder','b8bbc3',(x,y,.302),(.444,.419,.039),.014,.005,1)
            panel('Folio',WHITE,(x-.081,y+.086,.328),(.141,.059),face_index((i*4+j)%7))
            rod('Steel',GREY,(x+.157,y,.309),(x+.157,y,.356),.039,9,True)
            box('Alloy',NEAR,(x+.157,y,.357),(.009,.035,.005))
            for k in range(3):panel('Alloy',GREY,(x,y-.154+k*.023,.323),(.243,.009))
    for y in (.048,1.947):
        box('Steel','afb2b9',(0,y,0),(1.472,.099,.641))


def face_index(i):
    from filestore import face_uv
    return face_uv(i)


def reel():
    # Cassette on the counter. Authored for removal by the recorder interaction.
    press('Rubber',NEAR,(0,.018,0),(.247,.034,.156),.009,.004)
    paving('AtrPaper',WAX,(0,.036,0),(.217,.118),note(0))
    for side in BOTH:
        x=.061*side
        rod('Alloy',GREY,(x,.033,0),(x,.042,0),.026,11,True)
        rod('Rubber',NEAR,(x,.039,0),(x,.044,0),.014,10,True)
    box('Powder',RUSSET,(0,.037,.049),(.167,.003,.018))


DIES={'receiver':emergency_receiver,'hide':quiet,'left':lambda:vent_leaf(-1),'right':lambda:vent_leaf(1),
      'bin':bin_receptacle,'urn':urn,'hydrant':hydrant,'cooler':cooler,
      'extinguisher':extinguisher,'drinks':drinks,'stall':stall,'basin':basin,'shower':shower,
      'terminal':terminal,'deposit':lockerbox,'reel':reel}

"""The occupied bed, without an occupant. +Z at the foot, Y up.
All padding follows the actual 2100 × 1200 mm bay. Pivot travel, outer
casters and the head-wall tether are kept inside the old collision hull.
"""
from sounding import *
from fittings import studs

ABS='e7e6df'
INDIGO='405c8e'
RAIL='b8c6d2'
BONNET='f7f6f0'
CHROME='c5c5ca'
VINYL='5278ad'
PAD='9bb5cf'
BLUE_INK='284872'
CABLE='494a54'
LEVER='b92a20'
CERAMIC='efecdd'
SILVER='929baa'


def tag(k,p,w,h=None,back=True):
    i,j=k%2,k//2
    cuts=[0,223,444,665,887]
    uv=((887*i+4)/1774,(cuts[j]+4)/887,(887*i+883)/1774,(cuts[j+1]-4)/887)
    h=h or w*.245
    if back: press('Steel',ALLOY,V(p)-Z*.015,(w+.027,h+.027,.026),.015,.002)
    panel('Unit',WHITE,p,(w,h),uv,(5,2))


def caster(p,swivel=0.):
    with at(p,(0,swivel,0)):
        rod('Steel',PEWTER,(0,.128,0),(0,.206,0),.031,10,True)
        rod('Grey',ABS,(0,.142,0),(0,.177,0),.044,10,True)
        box('Grey',CERAMIC,(0,.129,-.017),(.085,.038,.118))
        for side in BOTH:
            a=side*.035
            box('Steel',RAIL,(a,.103,-.043),(.012,.079,.055))
            rod('Steel',CHROME,(a,.076,-.047),(a+side*.016,.076,-.047),.016,9,True)
        with at((0,.076,-.047),(0,pi*.5,0)):
            ring('Rubber',CABLE,O,.057,.018,16,7)
            rod('Grey',SILVER,(0,0,-.018),(0,0,.018),.055,16,True)
            rod('Oil',VINYL,(0,0,-.025),(0,0,.025),.033,10,True)
        with at((0,.134,.046),(.28,0,0)):
            box('Grey',LEVER,(0,0,.046),(.068,.016,.107))
            for j in range(4):
                box('Rubber','6e3327',(0,.009,.029+j*.019),(.053,.006,.008))


def frame():
    # Scissor carriage with an exposed linear drive and pedal brakes.
    for s in BOTH:
        z=s*.716
        for k in BOTH:
            caster((k*.389,0,z),.086 if s<0 else -.312)
        box('Steel',ABS,(0,.202,z),(.927,.066,.093))
        for f in BOTH:
            box('Steel',ABS,(f*.259,.209,0),(.063,.071,1.453))
            line('Steel',PEWTER,(f*.271,.224,z*.592),(f*.271,.433,-z*.608),.055,.047)
            rod('Steel',ALLOY,(f*.231,.33,.0),(f*.303,.33,.0),.039,10,True)
        box('Steel',CHROME,(0,.413,z),(.9,.052,.067))
    rod('Steel',ALLOY,(0,.256,-.54),(0,.361,.425),.031,10,True)
    rod('Grey',INDIGO,(0,.298,-.202),(0,.367,.425),.055,12,True)
    for x in [-.274,0,.274]:
        box('Grey',BONE,(x,.427,0),(.087,.061,1.791))
    box('Grey',BONNET,(0,.472,0),(1.022,.069,1.987))
    box('Grey',PAD,(0,.533,0),(.967,.079,1.951))
    box('Cotton',ABS,(0,.582,.013),(.959,.073,1.935))
    # Paired folding bed rails. Swivels separate the handles and the posts.
    for s in BOTH:
        x=.506*s
        for i in range(5):
            z=-.633+.291*i
            line('Steel',ALLOY,(x,.474,z),(x,.824,z+.197),.032,.027)
            for y,f in [(.482,0.),(.827,.197)]:
                rod('Oil',VINYL,(x-.028,y,z+f),(x+.028,y,z+f),.027,10,True)
        for h in [.592,.794]:
            rod('Steel',CHROME,(x,h,-.687),(x,h,.712),.016,9,True)
        cable('Grey',BONNET,[(x,.697,-.696),(x,.851,-.696),(x,.858,-.592),
              (x,.858,.627),(x,.858,.739),(x,.691,.739)],.029,11,smooth=2,caps=True)
        rod('Oil',VINYL,(x,.858,-.557),(x,.858,.387),.033,9,True)
        box('Grey',VINYL,(x,.474,0),(.063,.084,1.499))
        press('Grey',ABS,(x,.485,.786),(.082,.107,.138),.016)
    # Rounded end boards with negative hand holes, not coloured decals.
    for s in BOTH:
        z=s*.975
        h=.976 if s<0 else .875
        with at((0,0,z),(0,0 if s==1 else pi,0)):
            press('Grey',BONNET,(0,(h+.275)/2,.0),(.997,h-.529,.065),.052,.013)
            press('Oil',VINYL,(0,(h+.321)/2,.027),(.814,h-.666,.023),.048,.006)
            for side in BOTH:
                press('Grey',BONNET,(side*.37,h-.118,.0),(.252,.216,.061),.051,.013)
                box('Steel',ALLOY,(side*.379,.477,0),(.055,.286,.072))
                ball('Rubber',SILVER,(.486*side,.466,-.023),(.066,.038,.073),12,6)
            cable('Grey',ABS,[(-.456,h-.206,0),(-.446,h-.059,0),(-.352,h,0),
                  (.352,h,0),(.446,h-.059,0),(.456,h-.203,0)],.041,12,smooth=2)
            box('Grey',ABS,(0,h-.164,0),(.723,.067,.064))
            if s>0:
                press('Grey',SLATE,(.088,.646,.048),(.31,.211,.021),.018)
                # The card in this clip is changed under cover of the curtain.
                box('Steel',ALLOY,(.088,.741,.066),(.092,.032,.021))
                rod('Steel',ALLOY,(-.359,.446,0),(-.359,.446,.068),.019,10,True)
    # Cannula rail with flexible tubing and a disconnected empty sleeve.
    rod('Steel',CHROME,(.466,.396,-.785),(.466,1.912,-.785),.011,9)
    for y in [.523,1.18]:
        rod('Grey',INDIGO,(.466,y,-.785),(.466,y+.082,-.785),.026,10,True)
    cable('Steel',CHROME,[(.334,1.934,-.785),(.336,1.886,-.785),(.466,1.947,-.785),
          (.561,1.912,-.785),(.57,1.949,-.785)],.007,7,smooth=2)
    rod('Steel',PEWTER,(.343,1.834,-.785),(.343,1.91,-.785),.004,6)
    press('Glass','d4e1f2',(.343,1.696,-.785),(.137,.286,.059),.015)
    press('Grey','c0d2e8',(.343,1.643,-.785),(.117,.149,.041),.017)
    box('Paper',WHITE,(.343,1.698,-.746),(.091,.087,.003))
    for i in range(3):
        box('Paper',INDIGO,(.339,1.72-i*.022,-.744),(.062,.006,.002))
    rod('Grey',VINYL,(.343,1.523,-.785),(.343,1.562,-.785),.011,8)
    cable('Grey','e9e3c5',[(.343,1.549,-.785),(.349,1.162,-.764),(.466,.969,-.59),
          (.533,.721,-.56),(.544,.46,-.244),(.515,.854,-.213)],.004,7,smooth=3)


def linen():
    # Fine enough to carry the animated hollows without a faceted outline.
    # The warp occupies the upper side of the roll, never the lower fold.
    def pillow(u,v):
        a,b=(u-.5)*2,(v-.5)*2
        d=(1-a*a)*(1-b*b)
        return (.379*a*(1.-.064*b**4),.652+.123*d**.47+.009*sin(a*28)*b**4,
                -.693+.22*b*(1.-.15*a**4))
    grid('Cotton',BONNET,(40,24),pillow)
    for s in BOTH:
        cable('Cotton',ABS,[pillow(i/22,.5+.5*s) for i in range(23)],.018,6)
        cable('Cotton',ABS,[pillow(.5+.5*s,i/14) for i in range(15)],.017,6)
    def quilt(u,v):
        a=(u-.5)*2
        x=.488*a-.023*(a**9)
        z=-.536+1.485*v+.041*cos(4*a+.37)*(1.-v)**5
        y=.641+.021*(1.-a*a)-.112*abs(a)**14-.039*v**16
        y+=.0121*cos(17*a+z*2.2)+.0063*cos(42*a-5.3*z)
        y+=.0088*cos(25.*z+a*a*8.7)+.0048*sin(49*z+8.1*sin(7*a))
        return (x,y,z)
    def ticking(u,v):
        if v>.958 or v<.018: return '7a9cc7'
        return 'becfea' if .034<v<.058 or .07<v<.086 else 'e1ebf6'
    grid('Cotton',ticking,(52,82),quilt)
    # Fold back the band at the neck and roll the two selvedges under.
    for s in BOTH:
        for i in [0,1]:
            z0=.016+.038*i
            grid('Cotton',VINYL if i else RAIL,(3,72),lambda u,v:
                 V(quilt(.5+s*(.5-.003-.012*i+.003*u),v))+Y*.0018)
    grid('Cotton','f7f6ee',(52,10),lambda u,v:
         V(quilt(u,.094*v))+Y*(.009+.026*sin(pi*v)))


def headwall():
    # Vacant hospital room with communications, monitor and twin service strip.
    box('Steel','b1bfcd',(0,1.538,.036),(1.846,.806,.076))
    for i in [-1,0,1]:
        press('Grey',ABS,(i*.601,1.535,.081),(.594,.747,.092),.021)
    for y in [1.214,1.843]:
        box('Grey',INDIGO,(0,y,.125),(1.884,.055,.056))
        box('Steel',ALLOY,(0,y+.038,.132),(1.899,.014,.053))
    # One patient call point on the low voltage face.
    tag(3,(-.564,1.697,.168),.477)
    for x,color in [(-.731,'c4342e'),(-.558,'cf9240'),(-.392,INDIGO),(-.139,BLUE_INK),
                    (.028,'7a797c'),(.208,'eaab39')]:
        rod('Steel',PEWTER,(x,1.477,.126),(x,1.477,.158),.066,12,True)
        rod('Grey',color,(x,1.477,.158),(x,1.477,.179),.052,12,True)
        rod('Rubber',INK,(x,1.477,.179),(x,1.477,.189),.029,10,True)
        box('Paper',BLUE_INK,(x,1.378,.147),(.079,.021,.006))
    cable('Rubber',CABLE,[(-.726,1.478,.189),(-.74,.791,.218),(-.762,.598,.38),
          (-.791,1.021,.347),(-.721,1.286,.223)],.009,8,smooth=3)
    press('Grey',BONNET,(-.721,1.287,.212),(.071,.164,.041),.017)
    rod('Oil',LEVER,(-.721,1.321,.213),(-.721,1.321,.24),.026,12,True)
    # Upper reading light, a free head plate and a monitor on a swing arm.
    box('Steel',RAIL,(0,2.449,.082),(1.837,.12,.179))
    box('Lamp','fff0da',(0,2.403,.171),(1.613,.064,.087))
    box('Steel',FERROUS,(0,2.173,.049),(1.282,.334,.098))
    line('Steel',RAIL,(.673,1.308,.16),(.619,1.847,.337),.096,.098)
    line('Steel',ALLOY,(.619,1.847,.337),(.731,1.897,.46),.061,.082)
    with at((.739,1.781,.45),(0,-.153,.0)):
        press('Grey',LACQUER,O,(.597,.459,.175),.04,.011)
        press('Grey',SLATE,(0,0,.09),(.55,.411,.022),.022)
        press('Oil','171d2d',(-.046,0,.106),(.426,.377,.018),.016)
        for j in range(4):
            rod('Grey',INDIGO if j else LEVER,(.213,.126-j*.083,.092),(.213,.126-j*.083,.121),.031,10,True)
        for j in range(9):
            box('Grey',SILVER,(-.158+j*.039,.231,0),(.016,.006,.106))
        box('Dial','ff9e49',(-.076,-.195,.103),(.058,.009,.005))
        for k in BOTH:
            for j in range(2):
                y=.082*k
                box('Grey','385272',(-.05,y+.065-j*.09,.116),(.37,.003,.001))
            for j in range(7):
                box('Grey','385272',(-.21+j*.052,y,.116),(.002,.132,.001))
    cable('Rubber',CABLE,[(.727,1.59,.446),(.716,.966,.581),(.384,.822,.511),
          (.341,1.073,.361),(.207,1.476,.179)],.007,8,smooth=3)


def track():
    box('Steel',STEEL,(0,2.824,0),(3.39,.051,.052))
    box('Rubber',SLATE,(0,2.797,0),(3.368,.008,.019))
    for x in [-1.638,.0,1.638]:
        rod('Steel',ALLOY,(x,2.819,0),(x,3.66,0),.013,7)
        box('Grey',BONE,(x,3.635,0),(.091,.077,.091))
    for x in [-1.682,1.682]:
        box('Steel',FERROUS,(x,2.825,0),(.047,.064,.065))


def curtain():
    # Draw along local +X. The fabric stays full-height even when gathered.
    def points(u,v):
        a=16*u*tau+.317*sin(7*u+v*1.89)
        z=.054*cos(a)+.011*sin(2*a)+v**3*.041*sin(11.*u+1.)
        y=2.684-2.481*v+.023*sin(14*u+.6)*v**12
        return (u,y,z)
    def cloth(u,v):
        if v<.041 or .91<v<.94 or .952<v<.969:return '305491'
        return '6b91bd' if v>.259 else 'e7eced'
    grid('Cotton',cloth,(176,36),points)
    for i in range(17):
        u=i/16
        p=V(points(u,0))
        rod('Steel',CHROME,(p.x,2.666,p.z),(p.x,2.817,.0),.008,7)
        box('Grey',BONE,(p.x,2.792,0),(.017,.031,.029))
    rod('Grey',BONNET,points(.999,.0),points(.999,.98),.013,8)


def cold():
    # The thermometer and calibration wheel still belong to the live task.
    # The extent of its housing is reserved at +.6 m / y=1.35.
    for s in BOTH:
        for j in BOTH:
            rod('Grey',SLATE,(s*.347,.003,j*.223),(s*.347,.135,j*.223),.032,10,True)
        box('Grey',BONNET,(s*.389,1.008,.074),(.049,1.847,.731))
        box('Steel',CHROME,(s*.383,.667,.423),(.051,.836,.037))
    box('Grey','b3c6cd',(0,.977,-.256),(.781,1.744,.098))
    press('Grey',ABS,(0,1.878,.067),(.836,.109,.737),.019)
    press('Grey',SILVER,(0,.169,.054),(.841,.213,.73),.018)
    box('Grey',LACQUER,(0,1.415,.401),(.798,.868,.173))
    box('Steel',ALLOY,(0,1.348,.454),(.744,.738,.069))
    box('Grey',INDIGO,(0,1.819,.477),(.778,.162,.104))
    tag(2,(0,1.826,.543),.623,.143,False)
    box('Rubber',SLATE,(0,.177,.437),(.764,.141,.039))
    for i in range(5):
        box('Steel',CHROME,(0,.111+i*.031,.459),(.718,.016,.023))
    for s in BOTH:
        rod('Steel',ALLOY,(s*.251,.933,.445),(s*.251,.933,.523),.018,8)
        box('Grey',SLATE,(s*.358,.625,.447),(.041,.734,.063))
    rod('Steel',CHROME,(-.274,.933,.523),(.274,.933,.523),.019,10,True)
    for j in range(3):
        h=.306+j*.204
        box('Grey','a0afc9',(0,h,.122),(.717,.032,.522))
        box('Steel',CHROME,(0,h,.367),(.719,.038,.067))
        for i in range(8):
            x=(i-3.5)*.081
            rod('Glass',PANE,(x,h,.242),(x,h+.174,.242),.029,8,True)
            rod('Grey',pick(('b2cce1','c7ac75','e7d6c4')),(x,h,.242),(x,h+.103,.242),.023,8,True)
            rod('Grey',pick((INDIGO,LEVER,BAND)),(x,h+.159,.242),(x,h+.18,.242),.032,8,True)
            rod('Paper',WHITE,(x,h+.051,.242),(x,h+.108,.242),.03,8)
            box('Paper',BLUE_INK,(x,h+.083,.273),(.036,.008,.003))
    box('Lamp','bbdaff',(0,.931,.117),(.661,.032,.243))
    box('Glass',PANE,(0,.616,.421),(.681,.696,.011))
    box('Steel',ALLOY,(0,.844,.428),(.686,.017,.019))


MODELS={'check_patient_bed':frame, 'check_quilt':linen, 'check_headwall':headwall,
        'check_railtrack':track,'check_curtain':curtain,'check_cold':cold}

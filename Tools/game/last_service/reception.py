"""A civil defence hall. Same turnstiles before and after the last arrival."""
from fittings import *
from stockroom import suitcase
from patients import gurney

CIVIL = '266358'
FLASH = 'ffba48'


def reader():
    # Two terminals direct a rail into the sides of the gate, clear of
    # the actual walking aperture. Ticket printing happens behind them.
    press('Steel',STEEL,(0,.64,0),(.481,1.26,1.383),.069,.027)
    press('Chipped',WHITE,(0,.636,.709),(.418,1.03,.057),.047)
    vent((0,.309,.763),(.341,.284),'94a397')
    with at((0,1.284,.28),(-.198,0,0)):
        press('Oil','172427',O,(.393,.153,.719),.051)
        with at((0,.083,0),(-Q,0,0)):
            press('Steel',STEEL,O,(.338,.453,.028),.019)
            press('Oil',INK,(0,0,.026),(.271,.376,.041))
            for s in BOTH:
                panel('Lamp','6ef5de',(0,s*.149,.053),(.213,.029))
            ring('Dial',MINT,(0,0,.057),.081,.007)
    with at((0,.913,.766)):
        rod('Rubber',INK,(0,0,-.016),(0,0,.022),.158,24,True)
        for s in BOTH:
            with at((s*.047,.023,.036),(0,0,s*.629)):
                box('Lamp','68e5a8',O,(.031,.136,.015))
        box('Lamp','68e5a8',(0,-.031,.036),(.034,.134,.015))
    for s in BOTH:
        box('Lamp','58cde8',(s*.211,.816,.747),(.021,.819,.023))


def wing():
    # Half leaf centred locally. The pivot and the lettering are separate.
    press('Steel',WHITE,O,(.974,.639,.081),.097,.019,5)
    press('Chipped',WHITE,(0,.004,.045),(.93,.573,.043),.076)
    warning((0,.204,.073),(.849,.066),GILT,11)
    press('Oil','1a3335',(0,-.046,.072),(.706,.254,.017),.029)
    for s in BOTH:
        box('Lamp',BLUE,(s*.416,.004,.08),(.021,.316,.014))
    studs((0,-.014,.069),(.786,.425))


def lobby():
    for j in range(5):
        z=.899-j*2.716
        for i in range(4):
            paving('Stone','939d8d',((i-1.5)*2.157,.0,z),(2.147,2.71),steps=(6,7))
        box('Enamel',WHITE,(0,-.091,z),(8.686,.164,2.715))
        box('Lime','8da194',(0,4.484,z),(8.686,.149,2.707))
        for side in BOTH:
            x=side*4.164
            with at((x,0,z),(0,-side*Q,0)):
                box('Tiles','c8d8cb',(0,1.086,-.061),(2.709,2.176,.122))
                box('Plaster','acb7a1',(0,3.316,-.061),(2.71,2.293,.122))
                box('Chipped',WHITE,(0,.392,.016),(2.711,.78,.05))
                box('Brass',WHITE,(0,.783,.034),(2.711,.043,.031))
                if j%2:
                    press('Steel',WHITE,(0,2.196,.054),(2.261,1.586,.093),.041)
                    panel('Print',WHITE,(0,2.193,.103),(2.168,1.487))
                    strip((0,3.147,.193),1.701,True,'ffe19e',1.17)
                else:
                    vent((0,1.404,.069),(1.831,.854),'b5ae96')
                    panel('Notice',WHITE,(0,2.336,.073),(1.571,.496),(.016,.679,.483,.985))
                box('Steel',STEEL,(-1.326,2.214,.151),(.091,4.427,.366))
            strip((side*1.692,3.917,z),1.413,j!=1,'cee7e1',.416)
            box('Steel',STEEL,(side*3.511,3.994,z),(.317,.421,2.72))
            box('Brass','ddbc93',(side*1.694,.007,z),(.077,.009,2.71))
            box('Oil','6e7e75',(side*1.796,.006,z),(.026,.008,2.71))
    for side in BOTH:
        for i in range(4):
            z=1.263-i*2.694
            line('Enamel','989690',(side*4.014,2.994,z),(side*2.731,4.293,z),.161,.252)
            box('Grey','c6bfa3',(side*2.021,4.218,z),(4.15,.235,.222))
        raceway((side*.886,4.205,-4.341),12.841)
        rod('Steel',STEEL,(side*2.721,3.613,1.919),(side*2.721,3.613,-11.061),.129,11)
        box('Steel',STEEL,(side*1.411,1.821,-7.471),(.419,3.657,.514))
        box('Chipped',WHITE,(side*1.411,1.902,-7.182),(.31,3.478,.079))
        box('Lamp','89edff',(side*1.296,1.383,-7.132),(.039,2.243,.031))
        with at((side*1.292,0,-7.149)):
            reader()
        with at((side*2.807,0,-7.191)):
            box('Enamel',WHITE,(0,.641,0),(2.483,1.266,.174))
            warning((0,1.168,.106),(2.341,.117),ORANGE,17)
            for i in range(10):
                x=(i-4.5)*.236
                rod('Steel',WHITE,(x,1.213,0),(x,3.859,0),.019,7)
            box('Steel',WHITE,(0,2.416,.009),(2.438,.084,.067))
            panel('Notice',WHITE,(0,.646,.098),(1.531,.451),(.01,.684,.483,.983))
        for z in (-.37,-2.11,-3.943):
            with at((side*3.636,0,z),(0,rand(-.547,.273),0)):
                suitcase((0,.293,0),.728,.556,.583,hero=z==-.37)
    press('Steel',STEEL,(0,3.031,-7.391),(3.671,1.141,.337),.081,.032)
    press('Chipped',WHITE,(0,3.031,-7.207),(3.532,1.013,.069),.058)
    press('Rubber','0e272e',(0,3.124,-7.158),(3.364,.612,.052),.034)
    for s in BOTH:
        box('Lamp',BLUE,(s*1.51,3.12,-7.118),(.026,.426,.036))
        box('Dial','ffd388',(s*1.297,2.689,-7.147),(.621,.019,.021))
    strip((0,2.484,-7.181),2.256,True,'b4eeff')
    for j in range(4):
        for s in BOTH:
            with at((s*.176,.013,-1.16-j*1.52),(0,-s*.628,0)):
                box('Dial','77cdb8',O,(.437,.009,.061))
    box('Chipped',WHITE,(0,2.286,-11.029),(8.431,4.521,.114))
    for s in BOTH:
        vent((s*2.789,1.549,-10.941),(1.724,2.392))
        for i in range(3):
            box('Dial','ecae69',(s*(1.363+i*.111),2.197,-10.922),(.047,3.121,.138))
    box('Lime','938772',(0,2.28,2.126),(8.547,4.57,.09))


def lathe_desk():
    # The reader and press occupy the real final concourse; this is not a
    # different box substituted for the close shot. Front local Z = .05 m.
    press('Enamel',WHITE,(0,.221,-.367),(1.99,3.371,.586),.123,.047,5)
    press('Chipped',WHITE,(0,.114,-.091),(1.831,3.037,.076),.073)
    press('Steel',WHITE,(0,0,-.03),(1.612,.899,.069),.084,.016,4)
    press('Oil','121518',(0,0,.002),(1.511,.815,.042),.067)
    press('Steel','6d8582',(0,0,.02),(1.371,.662,.046),.037)
    studs((0,0,.049),(1.263,.593),.013)
    for s in BOTH:
        box('Steel',STEEL,(s*.872,.042,-.017),(.041,2.759,.107))
        box('Lamp','d0dcc3',(s*.729,.008,.034),(.009,.67,.013))
        vent((s*.389,-.858,-.011),(.638,.606),'b9b29e')
        pressure((s*.486,.973,-.007),.194,s*.619)
        for i in range(4):
            rod('Brass',WHITE,(s*(.713+i*.037),.553,-.068),(s*(.713+i*.037),1.493,-.068),.012,7)
    press('Oil','1f2e2c',(0,.619,-.022),(1.276,.222,.059),.032)
    press('Brass',IVORY,(0,.147,.051),(.981,.086,.027),.017)
    press('Rubber',INK,(0,.144,.064),(.932,.071,.019),.014)
    press('Rubber',BLACK,(0,-.149,.048),(1.213,.342,.019),.031)
    for i in range(7):
        x=(i-3)*.187
        rod('Steel',STEEL,(x-.078,-.341,.066),(x+.078,-.341,.066),.023,9,True)
        rod('Rubber',INK,(x-.063,-.341,.066),(x+.063,-.341,.066),.025,9)
    for s in BOTH:
        press('Steel',WHITE,(s*.597,-.141,.112),(.049,.354,.106),.019)
        studs((s*.597,-.141,.167),(.016,.273),.006)
    warning((0,-.414,.026),(1.228,.049),ORANGE,26)
    grille((0,1.103,-.01),.388,.392)
    strip((0,.445,.052),1.324,True,'e8cf99')


def postmark():
    press('Oil',INK,O,(.279,.143,.059),.022)
    press('Steel',WHITE,(0,0,.039),(.318,.177,.047),.019)
    studs((0,0,.066),(.276,.14),.01)
    rod('Enamel',WHITE,(0,0,.066),(0,.572,.066),.077,13,True)
    for i in range(7):
        rod('Steel','b6b59e',(0,.044+i*.063,.066),(0,.074+i*.063,.066),.094,14,True)
    rod('Brass',WHITE,(0,.49,.066),(0,.821,.066),.041,12)
    ring('Brass',WHITE,(0,0,.144),.031,.011,17)


def airlock():
    # Sliding leaf: gasket, kicker, porthole, storm guard and compressor.
    press('Steel',WHITE,O,(1.587,2.912,.144),.063,.027,4)
    press('Chipped',WHITE,(0,.005,.087),(1.484,2.783,.066),.056)
    for side in BOTH:
        box('Rubber',INK,(side*.772,0,.071),(.037,2.738,.086))
        box('Brass',IVORY,(side*.699,0,.117),(.027,2.573,.028))
        for i in range(7):
            y=.392*(i-3)
            rod('Steel',STEEL,(side*.633,y,.109),(side*.633,y,.158),.029,7,True)
    press('Steel','cbc9b0',(0,-.858,.127),(1.129,.676,.054),.059)
    grille((0,-.851,.167),.938,.459,8)
    press('Grey',WHITE,(0,-.221,.141),(1.144,.319,.053),.041)
    press('Oil','f1dfaa',(0,-.219,.174),(1.031,.217,.021),.029)
    studs((0,-.219,.183),(.964,.144))
    with at((0,.534,.209)):
        flange(O,.453,'9da49a',12)
        rod('Rubber',INK,(0,0,.031),(0,0,.063),.357,34,True)
        rod('Oil','294742',(0,0,.063),(0,0,.082),.314,31,True)
        ring('Brass',IVORY,(0,0,.097),.319,.024,41)
        for i in range(5):
            x=(i-2)*.099
            y=sqrt(.322**2-x*x)
            rod('Steel',STEEL,(x,-y,.109),(x,y,.109),.013,7)
        box('Dial','9cbbb4',(0,.195,.09),(.361,.046,.009))
    warning((0,-1.286,.132),(1.161,.066),ORANGE,17)


def portal():
    # Label plane at -3.21; top roll-up housing stays clear of both tracks.
    for side in BOTH:
        box('Lime','9aac9d',(side*3.991,2.246,-4.074),(4.739,4.642,.286))
        box('Chipped',WHITE,(side*3.991,2.246,-3.036),(4.739,4.642,.317))
        box('Steel',STEEL,(side*1.724,1.506,-3.389),(.201,3.09,1.04))
        box('Rubber',INK,(side*1.643,1.491,-3.291),(.147,2.993,1.113))
        box('Lamp','ffe3a3',(side*1.634,1.508,-2.709),(.028,2.822,.041))
        for j in range(4):
            press('Steel',STEEL,(side*1.891,.341+j*.693,-2.743),(.238,.314,.211),.061)
            studs((side*1.891,.341+j*.693,-2.632),(.139,.21),.027)
        vent((side*2.701,1.09,-2.807),(1.086,1.784))
        rod('Steel',STEEL,(side*2.234,2.166,-2.684),(side*2.234,4.391,-2.684),.089)
        pressure((side*2.219,2.494,-2.57),.18,-.631)
    box('Enamel',WHITE,(0,3.906,-3.508),(9.561,1.874,.726))
    press('Steel','989886',(0,3.458,-3.107),(4.377,1.028,.31),.088)
    press('Chipped',WHITE,(0,3.472,-2.941),(4.156,.916,.053),.027)
    press('Rubber','143b38',(0,3.477,-2.895),(3.13,.724,.061),.026)
    for s in BOTH:
        studs((0,3.461+s*.131,-2.859),(2.967,.286),.026)
        panel('Dial',MINT,(s*1.247,3.46,-2.856),(.374,.021))
        box('Rubber',INK,(s*1.817,3.468,-2.92),(.312,.653,.146))
        for i in range(4):
            box('Beacon',FLASH,(s*1.817,3.663-.132*i,-2.826),(.174,.063,.044))
    strip((0,2.958,-2.928),2.876,True,'fff2cf')
    for z in (-3.707,-3.59,-3.473):
        box('Steel',STEEL,(0,.007,z),(3.689,.023,.073))
    box('Lime','829284',(0,4.694,-1.831),(11.,.194,5.376))
    with at((0,0,-2.839),(-Q,0,0)):
        warning((0,0,.015),(3.231,.201),GILT,31)

def shelter():
    for s in BOTH:
        for t in BOTH:
            rod('Steel',WHITE,(s*1.886,0,t*1.847),(s*1.886,2.706,t*1.847),.041,8)
        line('Steel',WHITE,(s*1.905,2.543,1.845),(0,3.23,1.845),.062)
        def roof(u,v):
            return (s*u*2.113,3.35-.661*u-.119*sin(pi*v)+.031*sin(27*v),4.198*(v-.5))
        grid('Linen','b3c8bc',(11,19),roof,LEFT,reverse=s>0)
        rod('Steel',WHITE,(s*1.878,2.591,-1.891),(s*1.878,2.591,1.891),.039)
        with at((s*1.886,1.374,0),(0,-s*Q,0)):
            grid('Shirt','afc6b5',(42,12),lambda u,v:((u-.5)*3.822,(.5-v)*2.52,.048*sin(u*64+v*.843)))
        box('Chipped',WHITE,(s*.991,2.521,2.013),(1.984,.412,.096))
        press('Paper',IVORY,(s*1.633,2.521,2.081),(.341,.344,.039))
        first_aid((s*1.633,2.523,2.104),.267)
        for j in range(2):
            rod('Steel',STEEL,(s*1.516,0,.861-j*.582),(s*1.516,.826,.861-j*.582),.033,7)
    grid('Shirt','c3c3ac',(33,7),lambda u,v:((u-.5)*3.84,2.739-v*2.731,-1.878+.083*sin(u*48+v)))
    box('Steel',STEEL,(0,.86,.525),(3.137,.074,.816))
    box('Enamel',WHITE,(0,.426,.867),(3.104,.833,.039))
    for s in BOTH:
        rod('Steel',STEEL,(s*.943,.891,.331),(s*.943,1.145,.331),.039,9)
        pressure((s*.943,1.168,.351),.137)
        for i in range(3):
            with at((s*1.223,.899,.329+i*.159)):
                lathe('Oil','5b321b',[(.368,.036,.036),(.259,.041,.041),(.226,.064,.064),(0,.065,.065)],14)
                rod('Paper','d6ceb9',(0,.068,0),(0,.144,0),.067,10)
                rod('Steel',WHITE,(0,.306,0),(0,.37,0),.044,12,True)
        for i in range(5):
            with at((s*.528,1.018+i*.111,.531),(0,rand(-.288,.289),0)):
                press('Linen',WHITE,O,(.576,.11,.366))
        with at((s*1.332,.323,1.037),(0,-s*.418,0)):
            press('Grey','b0b6aa',O,(.517,.633,.526))
            first_aid((0,0,.267),.233)
    strip((0,2.507,.278),2.741,True,'f5f0ce',.72)


def sunrise():
    # Opaque sky and cut-out skyline remain local to the film's sky set.
    grid('Lamp',lambda u,v:tint('efaa79',.227+.357*v),
         (9,11),lambda u,v:((u-.5)*52.,18.-v*24.,-26.))
    ball('Lamp','ffdf9d',(1.913,5.296,-24.813),(1.476,1.476,.133),39,18)
    box('Lime','bda185',(0,-.202,-20.951),(32.,.38,10.148))
    for i in range(17):
        x=(i-8)*1.824
        h=rand(2.127,6.77) if abs(x)>3.85 else rand(1.7,3.37)
        z=-21.182+rand(-2.41,.19)
        box('Dawn',pick(['957568','754b3e','726057']),(x,h*.5,z),(1.821,h,1.344))
        box('Oil','353331',(x,h+.132,z),(1.876,.211,1.536))
        rod('Steel','5b5553',(x,h,z),(x,h+rand(.471,2.741),z),.031,6)
        for a in range(3):
            for b in range(int(h/.714)):
                panel('Dial',pick(['504239','43332d','493d3c','ba744b']),(x+.47*(a-1),h-.543-b*.714,z+.686),(.271,.379))
    for j in range(7):
        z=.047-j*2.67
        for i in range(6):
            paving('Stone',pick(['79786b','8f8a77','928372']),((i-2.5)*2.87,0,z),(2.86,2.659),steps=(8,8))
        box('Enamel',WHITE,(0,-.093,z),(17.33,.161,2.68))
    for s in BOTH:
        box('Oil','d27a2c',(s*.608,.009,-7.741),(.093,.009,9.162))
        for z in (-4.661,-6.972,-9.213,-11.374):
            with at((s*.164,.012,z),(0,-s*.57,0)):
                box('Paper','e7d5a5',O,(.409,.009,.061))
        with at((s*3.403,0,-8.13),(0,-s*.114,0)):
            shelter()
        for i in range(3):
            with at((s*(1.479+i*.61),0,-10.757),(0,.057*i,0)):
                box('Stone',WHITE,(0,.394,0),(.579,.778,.697))
                warning((0,.583,.363),(.557,.174),ORANGE,4)
        rod('Steel','7e7868',(s*4.731,0,-12.733),(s*4.731,5.351,-12.733),.066,9)
        line('Steel',STEEL,(s*4.731,5.159,-12.733),(s*4.071,5.159,-12.733),.097)
        strip((s*4.22,5.011,-12.731),.621,True,'fff3c6')
        for i in range(3):
            lead((s*4.731,5.155-i*.178,-12.732),(s*7.771,6.27-i*.136,-20.071),1.341,.019)
        with at((s*1.317,0,-12.891)):
            box('Steel',STEEL,(0,1.44,0),(.147,2.886,.327))
    for i in range(3):
        lead((-4.731,5.056-i*.212,-12.732),(4.731,5.166-i*.132,-12.732),.912+i*.079,.014)
    with at((0,0,-15.751)):
        for i in range(45):
            rod('Steel','706760',((i-22)*.29,0,0),((i-22)*.29,1.849,0),.023,6)
        for y in (.251,1.671):
            box('Steel','8a8479',(0,y,0),(13.771,.067,.087))
    press('Steel',STEEL,(0,2.513,-12.893),(3.419,.759,.341),.089)
    press('Chipped',WHITE,(0,2.506,-12.673),(3.296,.667,.114),.047)
    box('Lamp','ffeecc',(0,2.886,-12.662),(3.217,.046,.181))
    with at((-2.239,0,-5.478),(0,-.261,0)):
        gurney()
    for i in range(4):
        with at((1.807+i*.642,0,-4.982),(0,-.498+i*.167,0)):
            rod('Steel',STEEL,(0,0,0),(0,.917,0),.026)
            rod('Enamel',WHITE,(0,.007,0),(0,.059,0),.139,14,True)
            ball('Oil','bb4127',(0,.942,0),.059,9,6)


MODELS={'intake':lobby,'reader_wing':wing,'press':lathe_desk,'stamp':postmark,
        'airlock':airlock,'portal':portal,'sunrise':sunrise}

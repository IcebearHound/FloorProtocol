"""Reverse ward. Curtain rails, wet night floor, radiology & the service hatch."""
from fittings import *
from patients import gurney, saline, wheels

SEA = '52796d'
PINE = '1d413e'
BLOOD = '4d251f'


def cot():
    gurney(True)
    for s in BOTH:
        tip=saline(s,2.183 if s>0 else 1.911,-.624,.431)
        cable('Oil',BLOOD,[tip,(s*.521,1.263,-.489),(s*.641,.656,.071),(s*.565,.613,.256),(s*.275,.944,.375)],
              .006,6,smooth=3)


def curtain():
    # Suspended by individual rings. A slit down the middle, not a solid wall.
    rod('Steel',STEEL,(-1.47,2.974,0),(1.47,2.974,0),.017,8)
    for s in BOTH:
        rod('Steel',STEEL,(s*1.307,2.97,0),(s*1.307,3.367,0),.009,7)
        def fold(u,v):
            amount=.451+.282*abs(v-.573)
            x=s*(1.44-u*amount*1.87)
            y=2.841-v*2.66+v**4*(.039*cos(29*u+v)+.193*u**2)
            z=.078*cos(10*pi*u+v*3.3)+.039*sin(16*u+v*4)+v*v*.104
            return (x,y,z)
        grid('Shirt','96c4b9',(39,18),fold,reverse=s>0)
        for t in (.063,.876):
            grid('Oil','53786e',(39,1),lambda u,v:V(fold(u,t+v*.022))+Z*.004,reverse=s>0)
        for i in range(6):
            x,y,z=fold(i/5,0.)
            with at((x,2.974,0),(0,Q,0)):
                ring('Steel',WHITE,O,.044,.007,9,5)
            rod('Steel',WHITE,(x,2.941,0),(x,y-.046,z),.006,5)


def linoleum():
    box('Enamel',WHITE,(0,-.072,0),(8.63,.133,3.2))
    for i in range(10):
        for j in range(4):
            col=pick(['94978a','959d91','9da093']) if i not in (2,7) else '566959'
            paving('Stone',col,((i-4.5)*.813,0,(j-1.5)*.8),(.809,.796),steps=(3,3))
    for s in BOTH:
        box('Oil',SEA,(s*1.246,.004,0),(.036,.006,3.2))
        box('Lime','b5b8a5',(s*3.38,1.692,-1.554),(2.222,3.419,.087))
        box('Enamel',WHITE,(s*2.309,1.691,-1.556),(.193,3.382,.204))
        box('Chipped',WHITE,(s*2.296,.187,-1.563),(.229,.369,.236))
        box('Steel','c4c5b6',(s*2.301,1.548,-1.43),(.163,2.433,.037))
        box('Dial','a34430',(s*2.301,2.506,-1.406),(.067,.148,.022))
    for j in range(4):
        for i in range(6):
            box('Lime','879485',((i-2.5)*1.31,3.483,(j-1.5)*.8),(1.297,.071,.786))
    box('Rubber',INK,(0,3.553,0),(8.521,.053,3.2))
    for s in BOTH:
        box('Enamel',WHITE,(s*2.134,3.365,0),(.329,.166,3.2))
        box('Steel',STEEL,(s*2.104,3.281,0),(.034,.053,3.2))
        rod('Steel','907a63',(s*1.77,3.268,-1.6),(s*1.77,3.268,1.6),.054,8)
        for z in (-1.,1.):
            with at((s*1.77,3.268,z)):
                ring('Oil',RUST,O,.064,.011,11,5)
    raceway((-1.358,3.316,0),3.19)
    with at((1.229,3.391,.365),(Q,0,0)):
        vent(O,(.648,.716),'817f6e')


def lamp():
    strip((0,3.151,0),1.473,True,'adedd5',.174)


def baywall():
    box('Plaster','b7c4ae',(0,1.731,-.044),(3.174,3.462,.083))
    box('Tiles','78a699',(0,.687,.013),(3.17,1.37,.023))
    for y,h in ((.12,.215),(1.319,.112)):
        box('Enamel','a8bdb0',(0,y,.041),(3.179,h,.039))
    rod('Steel',WHITE,(-1.56,.83,.113),(1.56,.83,.113),.033,9)
    for s in BOTH:
        rod('Steel',STEEL,(s*1.239,.83,.019),(s*1.239,.83,.135),.029,7)


def isolation():
    with at((0,0,-.23)):
        baywall()
    # A narrow window and a hinged opaque door under a steel transom.
    press('Steel',STEEL,(-.267,1.286,-.096),(1.512,2.567,.264),.021)
    press('Rubber',INK,(-.267,1.271,.037),(1.434,2.532,.061),.035)
    press('Chipped',WHITE,(-.267,1.259,.083),(1.36,2.481,.059),.034)
    press('Steel','c6c8ba',(-.266,1.786,.114),(.841,.679,.026),.041)
    panel('Breath','a6c6b5',(-.266,1.786,.13),(.772,.591))
    for s in BOTH:
        rod('Steel',STEEL,(-.707,1.786+s*.185,.151),(.168,1.786+s*.185,.151),.016,8)
    vent((-.263,.397,.143),(.95,.437),'a4b0ad')
    press('Steel',WHITE,(.268,1.132,.124),(.113,.426,.037),.044)
    cable('Oil',INK,[(.263,1.184,.133),(.271,1.181,.256),(.118,1.184,.269)],.023,8,smooth=2)
    # Call bell. The cable is torn out at the floor.
    press('Grey','e7dfcd',(.957,1.58,-.116),(.381,.488,.129),.042)
    grille((.955,1.712,-.038),.271,.127,5)
    for s in BOTH:
        ball('Dial',RUBY if s>0 else '87704b',(.943+s*.072,1.521,-.041),(.039,.04,.024),10,6)
    cable('Oil',BLOOD,[(.916,1.382,-.099),(1.012,.857,.014),(.724,.106,.073),(.862,.013,.26),
          (1.427,.015,.541)],.011,6,smooth=4)
    box('Rubber',INK,(.894,2.247,-.115),(.636,.223,.063))
    strip((-.267,2.764,.039),.853,False)
    warning((-.272,2.474,.132),(1.213,.048),GILT,11)


def radiology():
    with at((0,0,-.39)):
        baywall()
    press('Steel','829491',(-.309,1.881,-.224),(1.693,1.371,.167),.036)
    press('Rubber',INK,(-.309,1.881,-.133),(1.591,1.282,.053),.024)
    panel('Xray','adcfc4',(-.366,1.882,-.102),(1.24,1.189))
    for j in range(4):
        box('Dial',RUBY if j==1 else MINT,(.362,2.304-.117*j,-.093),(.058,.031,.024))
    first_aid((.983,2.34,-.341),.473)
    grille((.997,1.781,-.216),.718,.38)
    # Medicine cart, bags of gauze and stoppered brown bottles.
    with at((.23,0,.016),(0,.096,0)):
        for s in BOTH:
            for z in (-.255,.255):
                wheels(s*.589,.101,z,.068)
                rod('Steel',WHITE,(s*.553,.182,z),(s*.553,1.001,z),.019,8)
        for y in (.214,.49,.93):
            box('Steel',WHITE,(0,y,0),(1.187,.052,.599))
        for i in range(5):
            with at((rand(-.391,.164),.997+i*.008,rand(-.113,.119)),(-Q,rand(-.431,.23),0)):
                press('Linen',WHITE,O,(.134,.136,.056))
        for i in range(4):
            x=.316+.083*(i%2)
            z=.081*(i//2)
            with at((x,.947,z)):
                lathe('Oil','693824',[(.193,.021,.021),(.158,.024,.024),
                      (.124,.037,.037),(0,.038,.038)],11)
                rod('Rubber',IVORY,(0,.188,0),(0,.222,0),.028,9,True)
                rod('Paper',IVORY,(0,.066,0),(0,.107,0),.0386,10)
        box('Chipped',WHITE,(0,.682,0),(1.059,.326,.541))
        for side in BOTH:
            press('Steel',STEEL,(side*.252,.684,.271),(.471,.261,.033))
            first_aid((side*.252,.685,.292),.128)


def privacy():
    with at((0,0,-1.616)):
        baywall()
        strip((0,3.079,.527),1.144,True,'d9854e',.261)
    with at((0,0,-.828),(0,Q+.118,0)):
        cot()
    with at((0,0,-.129)):
        curtain()
    press('Enamel',WHITE,(0,2.913,.13),(1.86,.374,.053),.027)


def plaster_end():
    for s in BOTH:
        box('Plaster',WHITE,(s*1.714,1.689,0),(3.396,3.38,.161))
        box('Tiles','89a497',(s*1.713,.692,.094),(3.399,1.38,.097))
        panel('Breath','78a38b',(s*1.347,1.931,.11),(.721,1.01))
        with at((s*.62,1.415,.25)):
            press('Chipped',WHITE,O,(1.18,2.811,.151),.066)
            panel('Xray','648377',(0,.427,.089),(.928,.974),section(TL,.51,.51,.993,.983))
            warning((0,-.279,.09),(1.007,.077))
        box('Dial','a93326',(s*1.231,1.486,.264),(.063,2.674,.064))


def papers():
    for i in range(11):
        with at((rand(-1.81,1.86),.011+rand(0,.004),rand(-1.47,1.47)),(-Q,rand(-1.88,2.37),0)):
            w=rand(.167,.318)
            grid('Linen' if i%4 else 'Xray','999c8e' if i%4 else '68968c',(3,4),
                 lambda u,v:((u-.5)*w,(.5-v)*w*1.266,.047*u**6+.026*v**8))
    # A trail of heel marks is visible from both standing and floor height.
    for j in range(6):
        with at(((-1)**j*.129+sin(j*.57)*.314,.0026,j*.516-1.238),(-Q,(-1)**j*.14,0)):
            press('Oil','34332d',(0,.044,0),(.091,.143,.001),.038,.0002,4)
            press('Oil','383427',(.006,-.082,0),(.067,.065,.001),.026,.0002,4)
            for k in range(6):
                x=rand(-.036,.051)
                panel('Oil','39382b',(x,rand(.091,.179),.0008),(.009,rand(.01,.067)))


MODELS={'cot':cot,'inverted':lambda: gurney(True),'curtain':curtain,'ward_bay':linoleum,'isolation':isolation,
        'xray':radiology,'treatment':privacy,'ward_end':plaster_end,'papers':papers,
        'strip':lamp}

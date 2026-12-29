"""A last service car going backwards and the two sides of its interlock."""
from fittings import *


def return_leaf():
    # Real aperture in each leaf. The power duct and distance lamps slide
    # across both panes continuously until the assigned island arrives.
    for s in BOTH:
        x=.468*s
        box('Grey','c7c4ad',(x,1.533,0),(.125,1.171,.093))
        box('Steel',WHITE,(x,1.554,.057),(.064,1.203,.032))
        box('Rubber',INK,(s*.516,1.213,.068),(.043,2.457,.046))
        box('Dial','faa350',(.474*s,1.242,.092),(.012,2.357,.009))
        box('Rubber',INK,(s*.4,1.537,0),(.037,1.16,.104))
        for y in (.973,2.095):
            with at((s*.41,y,.074),(0,0,s*(1 if y<1. else -1)*.724)):
                box('Steel',STEEL,O,(.107,.023,.025))
    box('Grey','c7c4ad',(0,2.293,0),(1.045,.348,.093))
    press('Steel',WHITE,(0,.466,0),(1.049,.967,.122),.018)
    for y in (.956,2.108):
        box('Steel',WHITE,(0,y,.053),(.882,.071,.043))
        box('Rubber',INK,(0,y+(.024 if y<1. else -.024),.038),(.801,.046,.038))
    panel('Glass',WHITE,(0,1.535,-.018),(.79,1.14))
    for y in (1.092,1.171):
        rod('Steel',WHITE,(-.454,y,.083),(.454,y,.083),.012,7)
    press('Chipped',WHITE,(0,.531,.061),(.937,.722,.028),.071)
    box('Steel',STEEL,(0,.099,.083),(.993,.129,.021))
    warning((0,.883,.08),(.804,.064),GILT,13)
    vent((0,.447,.1),(.736,.362))
    studs((0,.094,.104),(.774,.062))


def duct():
    # Reusable 8 m strip in the moving wall outside the car.
    panel('Plaster','363535',(0,1.57,0),(8.,3.31),steps=(15,5))
    for i in range(4):
        x=i*2-3
        box('Scale','93897a',(x,1.6,.123),(.211,3.167,.242))
        box('Grey','645249',(x,1.6,.277),(.297,3.201,.07))
        for j in range(4):
            y=1.046+.054*j
            sag=.024+.009*j
            cable('Rubber',RUST if j==0 else INK,[(x-1,y-sag,.374),(x,y,.374),(x+1,y-sag,.374)],.021,6)
        box('Steel',STEEL,(x,1.146,.411),(.059,.361,.027))
    for y in (.73,2.369):
        rod('Steel','66594b',(-4,y,.417),(4,y,.417),.066,11)
    press('Steel','7d8585',(-1.,1.724,.372),(.347,.644,.109),.064)
    for s in BOTH:
        box('Dial','f87536' if s>0 else 'ffdca8',(-1.+.078*s,1.724,.442),(.063,.531,.043))
        with at((1.912,1.782+.279*s,.087)):
            box('Steel',STEEL,O,(1.672,.109,.147))
            rod('Lamp' if s==-1 else 'Dial',MINT,(-.762,0,.096),(.762,0,.096),.042,8)
    warning((3,1.646,.321),(.265,.708),ORANGE,2)


def dungeon():
    # Two independently lit cells, a see-through divider and a short run
    # to the common exit. Keep both lever handles within touching distance.
    for i in range(5):
        z=-.017-i*2
        paving('Stone','a39a88',(0,0,z),(5.782,2.),steps=(14,7))
        for side in BOTH:
            x=side*2.87
            with at((x,0,z),(0,-side*Q,0)):
                panel('Plaster','d9bea6' if side<0 else 'a6bcb5',(0,2.529,0),(2.,2.42),steps=(4,4))
                panel('Tiles','c68768' if side<0 else '99bcbf',(0,.675,0),(2.,1.35),steps=(6,4))
                for y in (.12,1.348,3.177):
                    box('Enamel',STEEL if y!=1.348 else COAL,(0,y,.029),(2.,.077,.083))
                if i in [0,2,4]:
                    press('Chipped',WHITE,(.219,1.916,.106),(1.157,1.459,.142),.075)
                    press('Oil',INK,(.219,2.179,.194),(.913,.52,.048),.053)
                    vent((.219,1.61,.222),(.824,.26))
                    for j in range(4):
                        box('Wick' if side<0 else 'Dial',RUBY if side<0 else BLUE,
                            (.058*j-.089,2.22,.232),(.031,.132,.027))
                    pressure((.457,2.144,.262),.174,-.47+i*.32)
                    lead((.125,1.326,.196),(.738,2.917,.114),.692,.023)
                else:
                    for j in range(3):
                        xx=-.628+.21*j
                        rod('Scale',RUST if j==2 else STEEL,(xx,0,.226),(xx,3.6,.226),.067,9)
                        for y in (.68,2.89):
                            rod('Steel',STEEL,(xx,y,.226),(xx,y+.091,.226),.092,9)
            box('Steel',STEEL,(side*2.362,.002,z),(.213,.018,2.))
            for j in range(10):
                box('Rubber',INK,(side*2.361,.012,z-.922+.2*j),(.163,.008,.082))
            for j in range(5):
                box('Paper',ORANGE if side<0 else MINT,(side*(1.214 if i<3 else .493),.005,z-.83+.4*j),
                    (.042,.004,.296))
        box('Plaster','93887a',(0,3.769,z),(5.801,.268,2.))
        box('Steel','848279',(0,3.531,z+.538),(5.79,.235,.192))
    for s in BOTH:
        raceway((s*2.046,3.249,-3.688),9.425)
        for z in (.31,-2.677,-5.349,-7.38):
            strip((s*1.276,3.114,z),1.563,True,'ff9574' if s<0 and z>-4 else '97ddea',.359)
        box('Grey',COAL,(s*2.626,1.612,-4.094),(.342,3.256,.435))
        box('Chipped',WHITE,(s*2.637,1.614,-3.847),(.248,3.193,.064))
        box('Steel',STEEL,(s*2.417,1.535,-4.041),(.081,3.163,.218))
        for i in range(3):
            y=.527+i*.912
            box('Brass',GILT,(s*2.605,y,-3.803),(.293,.136,.048))
            studs((s*2.605,y,-3.772),(.231,.08))
        panel('Tiles','839393',(s*2.013,1.631,-8.302),(1.774,3.721),steps=(5,9))
    for n in range(4):
        d=-1.061+n*1.869
        box('Steel',STEEL,(0,1.701,-d),(.144,3.512,.157))
        for y in (.227,1.061,2.47):
            box('Chipped',WHITE,(0,y,-d),(.213,.178,.218))
        if n==3: break
        for i in range(9):
            rod('Steel','8c8572',(0,.127,-d-.187*(i+1)),(0,3.467,-d-.187*(i+1)),.017,8)
        for y in (.29,1.066,2.877):
            box('Steel',COAL,(0,y,-d-.9345),(.093,.082,1.863))
    box('Grey','777161',(0,1.714,1.153),(5.711,3.456,.233))
    press('Chipped',WHITE,(0,3.056,-4.054),(5.71,.796,.536),.094)
    press('Rubber',INK,(0,3.056,-3.76),(3.37,.506,.07),.036)
    for s in BOTH:
        vent((s*2.143,3.069,-3.758),(.654,.454))
    with at((0,.014,-3.629),(-Q,0,0)):
        warning(O,(5.28,.133),ORANGE,34)
    box('Grey',COAL,(0,3.511,-8.296),(5.759,.744,.282))


def shutter():
    for i in range(27):
        x=(i-13)*.179
        rod('Steel','aca990',(x,.114,0),(x,2.769,0),.021,8)
    for y,h in ((.15,.214),(.75,.084),(2.182,.083),(2.639,.183)):
        box('Steel','655745',(0,y,0),(4.961,h,.116))
        for i in range(11):
            x=(i-5)*.462
            rod('Brass',WHITE,(x,y,.051),(x,y,.089),.028,7,True)
    warning((0,2.627,.064),(4.878,.107),GILT,33)
    for s in BOTH:
        with at((s*1.13,1.238,.156)):
            press('Grey','d1b686',O,(.678,1.06,.232),.041)
            press('Chipped',WHITE,(0,.004,.126),(.606,.988,.054),.038)
            press('Oil',COAL,(0,.001,.161),(.451,.78,.034),.039)
            studs((0,.002,.158),(.529,.898),.018)
            for i in range(5):
                box('Steel','989488',(.173,(i-2)*.066,.184),(.034,.029,.031))
            flange((0,0,.199),.122,STEEL,6)
            for i in range(2):
                rod('Rubber',INK,(-.116+i*.231,.543,0),(-.116+i*.231,.781,0),.019,7)
            with at((0,.749,0)):
                press('Steel',WHITE,O,(.691,.237,.164),.054)
                press('Rubber',INK,(0,0,.086),(.608,.182,.033),.046)
            for y in (-.463,.458):
                warning((0,y,.161),(.453,.054),GILT,8)


def handle():
    flange(O,.084,GILT,6,'Brass')
    press('Steel',WHITE,(0,.151,.044),(.069,.341,.069),.024)
    press('Brass',WHITE,(0,.312,.108),(.497,.079,.138),.036)
    rod('Oil','ed4e24',(-.228,.312,.153),(.228,.312,.153),.054,13,True)
    for s in BOTH:
        rod('Brass',GILT,(s*.214,.312,.153),(s*.272,.312,.153),.06,9,True)


MODELS={'turn_door':return_leaf,'duct':duct,'interlock':dungeon,'shutter':shutter,'handle':handle}

"""Reversible twin bore, maintenance lights and the empty inspection train."""
from fittings import *

COPPER = 'a64a25'
GREASE = '243036'


def arch_points(radius, z, n=24):
    yield (-radius,-.17,z)
    for i in range(n+1):
        a=pi*i/n
        yield (-radius*cos(a),1.126+radius*sin(a),z)
    yield (radius,-.17,z)


def bore():
    # Base rail level is deliberately just proud of the running boards.
    paving('Scale','585754',(0,-.132,0),(7.816,4.),steps=(12,8))
    pts=list(arch_points(3.918,0))
    grid('Plaster','797368',(len(pts)-1,6),
         lambda u,v: (*pts[round(u*(len(pts)-1))][:2],(v-.5)*4),reverse=True)
    for z in (-1.75,.25):
        for delta,radius,gauge in ((0,3.801,.123),(.112,3.721,.067),(-.112,3.721,.067)):
            cable('Scale',pick([STEEL,'857974']),list(arch_points(radius,z+delta)),gauge,8)
        for j in range(9):
            a=(j-4)*.326
            with at((sin(a)*3.64,1.126+cos(a)*3.64,z),(0,0,-a)):
                box('Steel','836655',O,(.249,.076,.358))
                rod('Steel',STEEL,(0,-.117,0),O,.033,7,True)
    for side in BOTH:
        with at((side*1.614,0,0)):
            for j in range(7):
                z=(j-3)*4/7
                box('Lime','665647',(0,-.054,z),(2.794,.129,.254))
                for s in BOTH:
                    for t in BOTH:
                        x=s*.734+.112*t
                        box('Steel','8f6646',(x,.026,z),(.082,.048,.143))
            for s in BOTH:
                x=s*.734
                box('Scale',STEEL,(x,.033,0),(.168,.048,4.))
                box('Scale',STEEL,(x,.081,0),(.048,.131,4.))
                box('Oil','b2ae9d',(x,.149,0),(.082,.052,4.))
                box('Grey','a19886',(s*.327,-.006,0),(.618,.058,4.))
                box('Dial','6c887a',(s*.637,.057,0),(.024,.013,4.))
        x=side*3.427
        for i in range(5):
            y=.573+.081*i
            cable('Rubber',COPPER if i==3 else INK,[(x,y-.119,2),(x,y,.34),(x,y-.064,-.617),
                                                    (x,y,-1.74),(x,y-.119,-2)],.033,6)
        for z in (-1.761,.237):
            box('Steel',STEEL,(side*3.453,.683,z),(.242,.713,.106))
            with at((side*3.313,1.817,z),(0,-side*Q,0)):
                press('Scale',COAL,O,(.255,1.147,.168),.072)
                rod('Dial','ff783c',(0,-.476,.123),(0,.476,.123),.049,9)
                for s in BOTH:
                    box('Oil',INK,(0,s*.324,.121),(.187,.061,.132))
        rod('Steel','7b6555',(side*2.988,2.78,-2),(side*2.988,2.78,2),.11,11)
        rod('Rubber',INK,(side*2.618,3.224,-2),(side*2.618,3.224,2),.094,9)
        for y in (3.566,3.637,3.708):
            rod('Steel',COPPER,(side*1.614,y,-2),(side*1.614,y,2),.023,7)
    raceway((0,4.151,0),4.)
    strip((0,3.781,.191),1.719,True,MINT,.329)


def railway_signal():
    rod('Steel',STEEL,O,(0,2.292,0),.074,10)
    for i in range(3):
        rod('Chipped',WHITE,(0,.041+.317*i,0),(0,.209+.317*i,0),.081,10)
    rod('Scale','9d8b6b',O,(0,.221,0),.173,8,True)
    press('Steel',COAL,(0,1.746,0),(.681,1.717,.246),.311,.027,5)
    press('Oil',INK,(0,1.746,.132),(.603,1.613,.061),.283,.018,5)
    for j in range(3):
        y=2.238-.496*j
        ring('Steel',STEEL,(0,y,.163),.197,.024,21)
        grid('Oil',COAL,(16,2),lambda u,v:(.231*cos(pi*u),y+.231*sin(pi*u),.178+v*.336))
        ball('Beacon' if j==0 else 'Oil',RUBY if j==0 else '303333',(0,y,.187),(.182,.182,.075),18,8)
    with at((0,.694,.063)):
        press('Enamel',IVORY,O,(.436,.317,.087),.032)
        warning((0,0,.048),(.389,.246),GILT,4)


def runaway():
    # Front at z=0, tail at -6.34. The two headlamps are on the horizontal
    # line of an adult's waist. A split bumper opens into a stranded jaw.
    press('Chipped',WHITE,(0,1.824,-3.471),(2.745,2.659,5.713),.336,.074,5)
    press('Enamel','dbd1b0',(0,1.847,-.641),(2.764,2.654,.581),.379,.139,5)
    press('Steel',COAL,(0,2.047,-.333),(2.456,1.357,.214),.214,.041,4)
    press('Steel',STEEL,(0,1.197,-.263),(2.742,.282,.197),.091)
    press('Chipped',WHITE,(0,.856,-.411),(2.663,.637,.434),.146,.036,4)
    press('Oil',INK,(0,.469,-.317),(2.824,.246,.349),.081)
    for s in BOTH:
        x=.572*s
        press('Rubber',INK,(x,2.034,-.217),(1.127,1.223,.086),.126,n=4)
        press('Steel',STEEL,(x,2.034,-.177),(1.052,1.144,.051),.097,n=4)
        pane=(.752,.504,.996,.996) if s<0 else (.753,.005,.996,.497)
        press('Negative','a4c7b8',(x,2.031,-.148),(.99,1.083,.028),.084,n=4,uv=pane)
        panel('Glass',WHITE,(x,2.031,-.126),(.96,1.034))
        line('Oil',INK,(x+.387*s,1.499,-.111),(x-.189*s,2.031,-.107),.022)
        line('Oil',INK,(x-.166*s,1.786,-.1),(x-.329*s,2.419,-.099),.034)
        rod('Steel',STEEL,(x,1.456,-.147),(x,1.456,-.079),.039,9,True)
        with at((.967*s,.912,-.163)):
            flange(O,.278,COAL,9)
            ring('Brass',WHITE,(0,0,.047),.204,.026,25)
            ball('Lamp','fff1ce',(0,0,.046),(.177,.177,.088),19,9)
            for j in range(4):
                box('Steel',STEEL,(-.116+.077*j,0,.141),(.009,.369,.012))
        for j in range(3):
            with at((s*1.384,1.957,-1.415-1.798*j),(0,s*Q,0)):
                press('Steel',STEEL,O,(1.623,1.259,.061),.118)
                press('Rubber',INK,(0,0,.027),(1.571,1.218,.042),.098)
                panel('Breath','adbebb',(0,0,.052),(1.502,1.166))
                box('Grey',COAL,(0,.284,.079),(1.512,.048,.033))
                box('Oil',RED,(0,-.786,.01),(1.775,.119,.024))
                vent((0,-1.083,.014),(1.267,.307))
        for z in (-1.177,-1.916,-4.729,-5.483):
            x=s*.734
            rod('Rubber',INK,(x,.443,z),(x+s*.21,.443,z),.326,16,True)
        for j in range(4):
            cable('Rubber',INK,[(.33*s,.529,-.22),(.536*s,.177,-.082),(.82*s,.247,-.319),
                                (1.16*s,.527,-1.43)],.027,7,smooth=2)
        rod('Steel',STEEL,(s*1.308,1.364,-.21),(s*1.308,2.589,-.21),.024,8)
        for j in range(3):
            rod('Steel',STEEL,(s*1.298,1.382+.578*j,-.186),(s*1.298,1.382+.578*j,-.439),.023,8)
    press('Oil',BLACK,(0,.91,-.173),(1.279,.572,.113),.244,.029,4)
    ring('Brass','c0a06f',(0,.917,-.115),(.627,.268),.018,37)
    for i in range(23):
        x=(i-11)*.05
        for s in BOTH:
            y=.923+s*.224*sqrt(1-(x/.597)**2)
            cable('Enamel',pick([IVORY,'bda88f','a38775']),[(x,y,-.093),(x+.01,y-s*.05,-.046),
                  (x*.957,y-s*rand(.086,.187),-.082)],[.026,.021,.002],7)
    press('Rubber',BLACK,(0,2.876,-.304),(1.684,.319,.16),.048)
    for s in BOTH:
        ball('Beacon',RUBY,(s*.988,2.789,-.316),(.073,.073,.101))
        for i in range(4):
            y=3.171+.093*i
            x=s*(.551-.107*i)
            rod('Steel',STEEL,(x,y,-1.931),(x-s*.106,y+.093,-1.954),.021,7)
    rod('Steel',STEEL,(-.896,3.538,-1.953),(.896,3.538,-1.953),.031,8)


MODELS={'bore':bore,'block_signal':railway_signal,'runaway':runaway}

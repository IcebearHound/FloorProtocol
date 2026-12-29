"""Shadow contact line in the counterfoil gallery. Operator controls are
separate parts. Mount the light throw 1.42 m over the plinth and the reed
contact on the stainless sill. Local +Z looks into the pedestrian lane.
"""
from sounding import *
from fittings import studs


def cutout():
    # Old glazed knife switch. Two of the five stations share this circuit.
    box('Grey',MARINE,(-.482,1.5,.054),(.826,1.278,.118))
    press('Steel','cdc4af',(-.482,1.489,.124),(.773,1.222,.131),.042,.012)
    press('Grey',FERROUS,(-.482,1.422,.192),(.637,.766,.032),.029)
    press('Grey',COAL,(-.482,1.422,.206),(.577,.686,.024),.014)
    studs((-.482,1.5,.196),(.711,1.125))
    survey(2,(-.482,1.924,.222),.613)
    # The three phase connections are visible at both extremes of throw.
    for x in [-.639,-.482,-.325]:
        for i in BOTH:
            y=1.42+.217*i
            press('Grey',BISQUE,(x,y,.233),(.131,.168,.053),.013)
            for j in BOTH:
                box('Brass',SCALE,(x+j*.023,y,.282),(.013,.075,.043))
                rod('Steel',FERROUS,(x+j*.04,y-.056*i,.257),(x+j*.04,y-.056*i,.267),.008,7,True)
        box('Steel',SCALE,(x,1.423,.242),(.061,.21,.028))
        for j in BOTH:
            box('Brass',SCALE,(x+j*.028,1.42,.268),(.022,.117,.071))
    rod('Steel',ALLOY,(-.797,1.421,.299),(-.167,1.421,.299),.027,12,True)
    for x in [-.826,-.138]:
        box('Steel',FERROUS,(x,1.424,.249),(.068,.135,.251))
        for y in [1.183,1.682]:
            box('Steel',PEWTER,(x,y,.223),(.048,.083,.067))
    rod('Steel',OXBLOOD,(-.921,1.386,.039),(-.921,2.83,.039),.019,8)
    # Feed pipes, periodic rail clips, red paper inspection tab.
    for j in range(3):
        x=-.482+(j-1)*.133
        for y,h in [(0,.989),(2.002,.848)]:
            rod('Steel',ALLOY,(x,y,.063),(x,y+h,.063),.037,9,True)
    for y in [.129,.788,2.244,2.72]:
        box('Steel',FERROUS,(-.482,y,.103),(.492,.039,.055))
        studs((-.482,y,.131),(.456,.012),.007)
    box('Grey',SLATE,(-.479,.973,.193),(.59,.099,.042))
    for j in range(10):
        box('Steel',ALLOY,(-.7+j*.05,.971,.223),(.022,.065,.035))
    with at((.651,1.661,.0),(0,0,-.017)):
        box('Grey','786346',(0,0,.034),(1.062,1.102,.068))
        works_notice(3,(0,.006,.112),.995)
        cable('Steel',ZINC,[(-.428,.433,.069),(-.354,.683,.069),(.34,.683,.069),(.412,.433,.069)],.006,6)
    press('Steel',SLATE,(.629,2.432,.088),(1.041,.102,.159),.022)
    box('Lamp','ffeed8',(.63,2.391,.132),(.918,.057,.099))


def throw():
    for x in [-.157,0,.157]:
        box('Brass','c69144',(x,.127,0),(.043,.286,.026))
        rod('Steel',ZINC,(x,.109,-.022),(x,.109,.023),.014,7,True)
    for s in BOTH:
        cable('Steel','d7d9df',[(s*.171,.113,0),(s*.171,.172,.122),
            (s*.171,.206,.123),(s*.171,.226,.117)],.021,10, caps=True)
    rod('Steel',SLATE,(-.269,.224,.119),(.269,.224,.119),.045,12,True)
    rod('Oil','b22322',(-.23,.224,.119),(.23,.224,.119),.054,14,True)
    for s in BOTH:
        for j in range(4):
            rod('Rubber','661a1e',(s*(.11+j*.028),.224,.119),(s*(.119+j*.028),.224,.119),.056,11,True)


def contact():
    # Spring-loaded copper plate. The cover lip leaves the whole upper
    # image visible at crouched as well as standing eye level.
    press('Steel',FERROUS,(0,1.013,.259),(.757,.243,.183),.026)
    box('Steel',SLATE,(0,.915,.203),(.704,.211,.144))
    box('Steel',BONE,(0,.827,.206),(.514,.041,.126))
    for x in [-.253,.253]:
        press('Grey',BISQUE,(x,1.026,.361),(.137,.197,.033),.016)
        for n in range(3):
            box('Steel',ALLOY,(x,1.077-n*.049,.386),(.095,.019,.019))
        rod('Steel',ZINC,(x,.798,.235),(x,.956,.235),.013,8,True)
    press('Grey',ALLOY,(0,1.048,.36),(.334,.219,.052),.029)
    press('Rubber',SLATE,(0,1.057,.385),(.253,.157,.037),.017)
    # Both the service caption and red indicator are part of the shutter.
    survey(4,(0,.79,.324),.672)
    for s in BOTH:
        box('Steel',PLINTH,(s*.661,1.011,.123),(.432,.049,.182))
        box('Lamp','ff922e',(s*.661,1.015,.219),(.371,.024,.014))
    press('Steel',PLINTH,(0,2.57,.226),(.816,.205,.034),.017)


def contact_key():
    press('Steel','dba85b',O,(.221,.119,.053),.018,.006)
    press('Oil','b44224',(0,0,.025),(.162,.09,.036),.013,.003)
    for j in range(4):
        box('Oil','6f2015',(0,.027-.018*j,.043),(.115,.006,.006))


MODELS={'check_cutout':cutout,'check_throw':throw,'check_contact':contact,
        'check_contact_key':contact_key}

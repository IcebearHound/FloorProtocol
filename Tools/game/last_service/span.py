"""Last service · cutaway cars, bridges and the signal hardware on them.

The centre of each four-metre bay is the origin. Dressed once, then
instanced around the void. Keep the handrails below an adult eyeline.
"""
from fittings import *
import island

NICKEL = '7d8ca3'
FROST = '99dcff'
UMBER = '663723'
PITCH = '171825'


def footway(kind):
    width = {'ward':4.83,'kiln':7.67,'print':6.19,'claim':7.861,'switch':8.43}[kind]
    deck, paint, trim, light = {
        'ward': ('Tiles','c4cbce','546786','80c6e9'),
        'kiln': ('Scale','87705c','4b2b28','f77323'),
        'claim': ('Stone','807169','724836','ffd58a'),
        'print': ('Tiles','777576','231727','df3126'),
        'switch': ('Scale','4d505d','42333a','94b5ec')
    }[kind]
    n = 6 if kind=='ward' else 8
    depth = -.144 if kind=='switch' else 0.
    if kind=='switch':
        # When both tracks spread this narrower maintenance bridge is
        # exposed. The pilot and projected rail sit on steel, not air.
        box('Scale','6b6b79',(0,-.053,0),(1.457,.141,4.))
        for s in BOTH:
            box('Steel','8c9dbc',(s*.651,.017,0),(.067,.026,4.))
        for j in range(7):
            box('Oil','282537',(0,.021,j*.547-1.641),(.923,.013,.043))
    with at((0,depth,0)):
        box('Steel','312f35',(0,-.14,0),(width,.262,3.997))
        for j in range(4):
            for i in range(n):
                x=width*((i+.5)/n-.5)
                paving(deck,tint(paint,rand(.79,1.)),(x,0,j-1.5),(width/n-.012,.989),steps=(3,3))
        for s in BOTH:
            x = (width*.5-.171)*s
            with at((x,0,0),(0,-s*Q,0)):
                box('Chipped',trim,(0,.106,0),(4.,.217,.177))
                box('Steel',STEEL,(0,.191,.012),(3.991,.049,.216))
                for j in (-1.9,.1):
                    box('Steel',NICKEL,(j,.496,0),(.078,.981,.082))
                    box('Enamel',trim,(j,.291,0),(.105,.371,.113))
                    box('Brass',IVORY,(j,.561,0),(.102,.081,.111))
                    box('Dial',light,(j,.79,.048),(.044,.196,.014))
                for y,r in ((.498,.025),(.975,.041)):
                    rod('Steel',STEEL,(-2,y,0),(2,y,0),r,8)
                lead((-1.9,.84,.07),(.1,.84,.07),.25,.014)
                lead((.1,.84,.07),(2.1,.84,.07),.25,.014)
                for i in range(7):
                    z=(i-3)*.56
                    box('Steel',COAL,(z,-.258,0),(.181,.493,.216))
                    box('Dial',light,(z,.112,.096),(.263,.051,.016))
                if kind in ['ward','claim']:
                    lead((-1.88,1.04,.062),(.08,.96,.062),.58,.023,'48212d')
                if kind=='print':
                    # A continuous developer trough and paper clips.
                    box('Steel',STEEL,(0,.457,.142),(3.98,.162,.261))
                    box('Oil','4c0915',(0,.54,.16),(3.86,.014,.187))
                    for i in range(3):
                        with at((rand(-1.53,1.53),.551,.19),(-Q,0,rand(-.54,.41))):
                            panel('Negative',IVORY,O,(.191,.141),pick([( .506,.003,.748,.493),(.751,.503,.997,.996)]))
                if kind=='kiln':
                    for j in range(6):
                        line('Steel',UMBER,(j*.662-2.,.218,0),(j*.662-1.38,.879,0),.04,.027)
            if kind=='switch': continue
            rail = {'ward':1.779,'claim':3.353,'kiln':3.228,'print':2.287}[kind]
            for side in BOTH:
                box('Steel',trim,(s*rail+side*.057,.006,0),(.021,.01,4.))
            box('Brass',STEEL,(s*rail,.007,0),(.087,.012,4.))
            for i in range(8):
                box('Oil',PITCH,(s*rail,.015,i*.5-1.75),(.066,.009,.052))
            if kind=='ward':
                box('Enamel',trim,(s*.082,.006,0),(.044,.008,4.))
                for j in range(4):
                    with at((s*1.12,.006,j-1.5),(-Q,0,0)):
                        ring('Grey',NICKEL,O,.068,.005,10,4)
            if kind=='claim':
                for j in range(17):
                    rod('Steel','72422f',(s*3.513,.012,j*.223-1.788),(s*3.743,.012,j*.223-1.788),.022,6)
            if kind=='kiln':
                for j in range(18):
                    box('Oil',PITCH,(s*.18,.012,j*.211-1.788),(.307,.014,.067))
                    box('Furnace','ff6724',(s*.18,.021,j*.211-1.788),(.177,.012,.014))


def open_car():
    # The cabin has been stripped between the ribs. No opaque skybox
    # disguised as a window: the exterior stays upright as the car rolls.
    box('Enamel','827887',(0,-.083,0),(4.824,.144,4.))
    for s in BOTH:
        for j in range(2):
            paving('Stone','93959c',(1.203*s,0,2*j-.999),(2.397,1.994),steps=(7,6))
        box('Rubber','19253c',(s*1.523,.004,0),(.076,.006,4.))
        box('Brass',IVORY,(s*1.467,.006,0),(.016,.006,4.))
        with at((s*2.415,0,0),(0,-s*Q,0)):
            for y in (.126,3.014):
                box('Chipped',WHITE,(0,y,0),(4.,.271,.253))
                box('Steel',NICKEL,(0,y,.129),(4.,.092,.03))
            for y in (.331,.861,2.586):
                rod('Steel',STEEL,(-2,y,.118),(2,y,.118),.031,9)
            x=-1.901
            box('Enamel','d6d4d1',(x,1.568,0),(.196,3.132,.216))
            for a in BOTH:
                box('Steel',NICKEL,(x+.083*a,1.568,.118),(.017,2.986,.031))
                line('Steel',STEEL,(x,2.282,.058),(x+.695*a,3.07,.068),.107,.137)
                line('Steel',STEEL,(x,.712,0),(x+.525*a,.132,0),.063,.126)
            box('Steel',NICKEL,(x,1.751,.139),(.173,.576,.089))
            box('Beacon','de7648',(x,1.751,.189),(.047,.477,.015))
            lead((-1.91,2.791,.039),(2.09,2.781,.032),.423,.019)
            lead((-1.91,.857,.081),(2.09,.842,.081),.374,.012)
            with at((.01,.157,.332)):
                island.seats(1.791,3)
            for a in BOTH:
                rod('Steel',STEEL,(a*.72,.06,.46),(a*.72,.51,.469),.051,7)
        rod('Steel',WHITE,(s*1.396,2.716,-2.),(s*1.396,2.716,2.),.029,9)
        for j in range(4):
            with at((1.396*s,2.716,j-.931),(0,Q,0)):
                island.grab(O,rand(-.22,.19))
        for z in (-1.604,.323):
            rod('Steel',STEEL,(1.396*s,2.702,z),(1.396*s,3.132,z),.026,7)
        with at((s*1.12,3.037,0),(0,Q,0)):
            strip(O,3.436,True,'abc2ea')
        box('Steel','738097',(s*1.616,3.197,0),(1.54,.118,4.))
        box('Enamel','afb5c2',(s*.81,3.097,0),(.23,.101,4.))
        lead((s*.79,3.094,-1.862),(s*.791,3.084,1.702),.118,.018)
    # Narrow longitudinal observation slit, tied by crossmembers.
    for z in (-1.671,.327):
        box('Steel',STEEL,(0,3.168,z),(4.731,.12,.246))
        box('Chipped',WHITE,(0,3.107,z),(1.54,.127,.173))
    box('Rubber',PITCH,(0,3.145,0),(.079,.084,4.))


def sliding_rails():
    for j in range(7):
        z=(j-3)*4/7
        box('Lime','715448',(0,-.067,z),(2.794,.129,.254))
        for s in BOTH:
            for t in BOTH:
                box('Steel','8f6646',(s*.734+.111*t,.009,z),(.084,.048,.143))
    for s in BOTH:
        x=s*.734
        box('Scale',STEEL,(x,.021,0),(.169,.049,4.))
        box('Scale',STEEL,(x,.076,0),(.049,.127,4.))
        box('Oil','c9c8be',(x,.141,0),(.084,.05,4.))
        box('Grey','8a8291',(s*.322,-.014,0),(.624,.054,4.))
        box('Dial','47749c',(s*.637,.034,0),(.024,.013,4.))


def pilot(where):
    # The whole escutcheon, including its legend, screws and glass, is a
    # single approved transfer. Face towards the exit when laid flat.
    with at(rot=(-Q,0,0)):
        press('Steel','6c6259',(0,0,.007),(.691,.691,.024),.074,.009,4)
        press('Pilot',WHITE,(0,0,.026),(.661,.661,.024),.061,.008,5,uv=where)


def tie():
    # Four-metre span, repeated around the galleries.
    for y in (-.397,.438):
        box('Steel',NICKEL,(0,y,0),(4.018,.117,.378))
        box('Steel',COAL,(0,y-.106,0),(4.02,.171,.086))
    for j in range(5):
        x=-2.+.8*j
        line('Steel','606172',(x,-.407 if j%2 else .421,.071),(x+.81,.421 if j%2 else -.407,.071),.076,.073)
    box('Dial','e9ad69',(.037,.123,.051),(.339,.076,.083))
    for x in (-1.911,1.911):
        box('Steel','a5765b',(x,0,0),(.11,1.117,.22))
        rod('Steel','9b785d',(x,-4.,0),(x,4.,0),.051,6)
    for z in (-.13,.108):
        cable('Steel','6d5363',[(-2,-.431,z),(-.78,-1.114,z),(.43,-1.289,z),(2,-.446,z)],.021,5)


def roadblock():
    # Raise the whole gate, including both red swivels, by the top bail.
    for y in (.673,1.148):
        press('Enamel',WHITE,(0,y,0),(4.729,.157,.144),.049)
        for f in BOTH:
            with at((0,y,.073*f),(0,0 if f>0 else pi,0)):
                warning((0,0,.004),(4.582,.102),'eb4925',18)
    for s in BOTH:
        x=2.164*s
        line('Steel',COAL,(s*.045,.718,.002),(x,1.123,0),.043,.062)
        rod('Steel',NICKEL,(x,.311,0),(x,6.78,0),.039,7)
        box('Steel',COAL,(x,1.102,0),(.216,1.174,.23))
        for f in BOTH:
            with at((x,1.413,.111*f),(0,0 if f>0 else pi,0)):
                flange(O,.154)
                ball('Beacon','ff4223',(0,0,.042),(.112,.112,.089),12,6)
        for j in range(7):
            x=s*(.076+j*.291)
            line('Rubber',PITCH,(x,.068,-.006),(x,.612,0),.024,.024)


def sleeper():
    # Tangent along X. A lightweight, occupied car for the moving rings,
    # hanging stock and trains travelling beneath the platform floor.
    press('Steel','9195ad',O,(5.007,2.273,1.982),.216,.071,2)
    box('Steel',COAL,(0,-1.187,0),(4.412,.224,1.671))
    for s in BOTH:
        with at((0,0,s*1.),(0,0 if s>0 else pi,0)):
            box('Steel','793629',(0,-.566,.012),(4.969,.184,.054))
            box('Dial','ca702e',(0,.939,.013),(4.577,.06,.047))
            for i in range(6):
                x=(i-2.5)*.779
                box('Steel',PITCH,(x,.195,.044),(.715,.99,.037))
                panel('Dial','f8ad58' if i not in (0,4) else '6077a3',(x,.237,.069),(.63,.8))
                if i not in (2,4):
                    ball('Steel',PITCH,(x-.063,.255,.091),(.127,.192,.043),6,4)
                    ball('Steel',COAL,(x-.086,-.138,.081),(.218,.313,.051),6,4)
            for a in BOTH:
                box('Steel',PITCH,(a*1.557,.019,.093),(.041,2.008,.047))
                rod('Steel',COAL,(a*1.729,-1.261,-.351),(a*1.729,-1.261,.057),.263,8,True)
        for z in BOTH:
            box('Dial','ef3427',(s*2.51,-.517,z*.673),(.063,.117,.117))


MODELS = {
    **{'span_'+kind:lambda k=kind: footway(k) for kind in ('ward','kiln','claim','switch','print')},
    'open_car':open_car, 'open_quay':lambda: island.island(True),
    'slide_rails':sliding_rails, 'girder':tie, 'sleeper':sleeper, 'lift_arm':roadblock,
    **{'pilot_'+name:lambda p=uv: pilot(p) for name,uv in
       [('lane',TL),('bell',TR),('case',BL),('bow',BR)]}
}

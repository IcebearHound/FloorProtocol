"""HY-07 vertical circulation. The flight descends toward +X, landing at
(3.48, -2.1, 0). Leave clear space for the collective lift doors and beam.
"""
from observation import *

SLATE = '3c4657'
SMOKE = '575458'
CERAMIC = 'dad8d4'
HONEY = 'efac28'
SIGNAL = 'bf3223'


def flight():
    # 12 x 175, going 290. Half a riser at each end of the flight keeps the
    # capsule on its true pitch line. Step noses overhang the risers by 16 mm.
    run, pitch = .29, .175
    line('Grey','888790',(0,-.191,0),(3.48,-2.291,0),.22,2.16)
    for i in range(12):
        x=run*(i+.5)
        y=-pitch*(i+.5)
        v=pick(('dfdbd6','e3dfda','d7d5d1','d6d1c8'))
        with at((x,y,0)):
            box('Stone',v,(0,-.124,0),(.291,.233,2.167))
            box('Stone',v,(.009,-.021,0),(.308,.042,2.155))
            box('Steel',ALLOY,(.148,-.025,0),(.026,.046,2.05))
            for c in (.089,.115,.14):
                box('Rubber','403e3a',(c,.002,0),(.011,.004,1.992))
            if i in (0,11):
                box('Grey','ffc130',(.047,.002,0),(.049,.004,1.985))
            for s in BOTH:
                box('Grey',SLATE,(0,-.006,s*1.029),(.294,.084,.103))
                box('Grey',SLATE,(.142,-.076,s*1.029),(.029,.18,.102))
                if i%3==0:
                    box('Dial','fff3d5',(.16,-.077,s*1.029),(.01,.024,.05))
    for s in BOTH:
        z=s*.987
        for i in (0,3,6,9,11):
            x=run*(i+.5)
            y=-pitch*(i+.5)
            rod('Steel',WHITE,(x,y-.005,z),(x,y+.945,z),.023,10)
            rod('Steel',ALLOY,(x,y+.027,z),(x,y+.064,z),.056,9,True)
            for f in BOTH:
                rod('Oil',COAL,(x+.036*f,y+.061,z),(x+.036*f,y+.07,z),.007,6,True)
        for offset in (.24,.68):
            rod('Steel',WHITE,(.128,offset-.083,z),(3.353,offset-2.018,z),.014,8)
        cable('Steel',WHITE,[(-.035,.763,z),(-.035,.944,z),(.066,.944,z),
              (3.414,-1.076,z),(3.52,-1.076,z),(3.52,-1.252,z)],.033,12,smooth=2,caps=True)
        for i in range(3):
            a=.29*(1.39+i*.198)
            rod('Grey',HONEY,(a,.988-.603*a,z),(a+.031,.988-.603*(a+.031),z),.034,10)


def riser():
    # Individually clamped services, cast flanges and the red witness mark
    # are the visual invariant when the same landing passes a second time.
    for x,r,c in [(-.115,.07,SIGNAL),(.1,.042,'3464a5'),(.203,.028,ALLOY)]:
        rod('Grey',c,(x,-.006,.148),(x,4.73,.148),r,15)
        for y in [.26,2.61,4.37]:
            box('Steel',SLATE,(x,y,.051),(r*1.28,.059,.134))
            rod('Steel',WHITE,(x,y-.022,.148),(x,y+.022,.148),r+.008,14,True)
        for y in [1.89,1.948,3.42]:
            rod('Steel',ALLOY,(x,y-.019,.148),(x,y+.019,.148),r*1.51,10,True)
    with at((-.115,1.32,.148)):
        rod('Grey',SIGNAL,O,(0,0,.174),.052,12)
        flange((0,0,.181),.088)
        rod('Brass',WHITE,(0,0,.13),(0,0,.243),.029,10)
        with at((0,0,.237),scale=.57):
            wheel(SIGNAL)
        rod('Brass',WHITE,(0,.016,.157),(0,.263,.157),.015)
        pressure((0,.27,.168),.078,.86)
        with at((.121,-.286,.22),(0,0,.11)):
            box('Paper','efe1be',O,(.126,.153,.012))
            box('Paper',WINE,(0,.038,.009),(.107,.033,.003))
            for j in range(4):
                box('Rubber',COAL,(-.011,-.004-j*.011,.009),(.074,.002,.002))
            cable('Steel',WHITE,[(0,.075,.0),(-.005,.23,0),(-.1,.31,-.04)],.003,6)
    grille((0,.078,.016),.431,.123,6)


def wall_light():
    press('Steel',WHITE,(0,0,.068),(.953,.216,.136),.035,.008)
    press('Grey',COAL,(0,0,.148),(.884,.172,.055),.027,.006)
    press('Lamp','fff1dc',(0,0,.184),(.832,.116,.061),.025,.008)
    for x in [-.344,-.248,-.148,-.049,.049,.148,.248,.344]:
        cable('Steel',ALLOY,[(x,-.084,.136),(x,-.084,.224),(x,.084,.224),(x,.084,.136)],.006,6)
    for side in BOTH:
        rod('Steel',WHITE,(-.427,.054*side,.229),(.427,.054*side,.229),.005)


def cabin():
    # 2.36 m through-car, inside wall to wall. Both gate stacks are stationary
    # in the shaft; the car has open ends and integral checkered sills.
    for s in BOTH:
        with at((-s*1.146,0,0),(0,s*Q,0)):
            box('Grey',WHITE,(0,1.25,0),(2.386,2.51,.081))
            for j in range(5):
                x=(j-2)*.47
                box('Steel',ALLOY,(x,1.536,.054),(.466,1.874,.031))
                box('Grey',SLATE,(x,.297,.054),(.467,.565,.037))
                for y in (.054,.536,2.421):
                    for a in BOTH:
                        rod('Steel',COAL,(x+.169*a,y,.073),(x+.169*a,y,.079),.009,6,True)
            for y in (.126,.432,.784):
                box('Rubber','38353b',(0,y,.09),(2.36,.077,.042))
            for dx in (-.885,0,.885):
                rod('Steel',WHITE,(dx,1.027,.056),(dx,1.027,.158),.024)
            rod('Steel',WHITE,(-.917,1.027,.159),(.917,1.027,.159),.028,12,True)
            box('Oil',HONEY,(0,2.248,.075),(2.36,.087,.019))
            for a in BOTH:
                grille((a*.746,2.102,.073),.37,.151,6)
            if s<0:
                press('Grey',WHITE,(-.698,1.535,.105),(.251,.538,.071),.017)
                grille((-.698,1.664,.143),.179,.153,7)
                rod('Grey',COAL,(-.698,1.402,.144),(-.698,1.402,.181),.057,14,True)
                rod('Oil',SIGNAL,(-.698,1.402,.154),(-.698,1.402,.202),.047,14,True)
    box('Steel',SMOKE,(0,-.08,0),(2.37,.16,2.48))
    box('Grey',SLATE,(0,2.525,0),(2.368,.089,2.431))
    strip((0,2.32,0),1.518,color='fff8eb',hang=.086)
    for s in BOTH:
        box('Grey',HONEY,(s*.851,.003,0),(.047,.006,1.441))
        box('Grey',HONEY,(0,.003,s*.732),(1.744,.006,.037))
        box('Steel',WHITE,(0,.006,s*1.116),(2.151,.013,.194))
        for j in range(5):
            box('Rubber',SMOKE,(0,.013,s*(1.053+.033*j)),(2.139,.004,.009))
        for i in range(4):
            x=(.084+i*.201)*s
            with at((x,.009,0),(0,.48*s,0)):
                for j in range(-6,7):
                    box('Steel','b5b3b1',(0,0,j*.082),(.074,.005,.012))


def gate():
    # One moving plate. The frame seals its hinge side; the four shallow
    # horizontal swages locate the reference edge when the door rises.
    for i in range(6):
        y=.198+i*.396
        box('Grey','8e9198',(0,y,0),(2.15,.385,.086))
        box('Steel',ALLOY,(0,y-.182,0),(2.153,.021,.103))
        for s in BOTH:
            for j in (-.103,.103):
                box('Grey',SLATE,(0,y+j,s*.048),(2.09,.028,.023))
            with at((0,y,s*.051),(0,pi if s<0 else 0,0)):
                for x in (-.971,.971):
                    for dy in BOTH:
                        rod('Steel',WHITE,(x,.051*dy,0),(x,.051*dy,.014),.011,6,True)
                if i in (0,5): warning(O,(2.107,.165),HONEY,13)
                if i==3: grille((0,0,.007),1.538,.168,5)


MODELS={'check_flight':flight,'check_riser':riser,'check_bulkhead':wall_light,
        'check_freight':cabin,'check_shutter':gate}

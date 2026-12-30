"""Removable indicia and moving parts of the ventilation and wet services.

Positive Z is the face, X is along the header and Y the installed height.
The pin, not the rim of the dial or centre of the cast case, is the datum.
"""
from place import *


def identity(row, point, width):
    with at(point):
        h=width*.1875
        press('Steel',GREY,O,(width+.014,h+.014,.032),h*.136,.004)
        press('AtrExtract',WHITE,(0,0,.019),(width,h,.009),h*.129,.001,4,
              (.002,.125*row+.001,.998,.125*(row+1)-.001))
        for dx in BOTH:
            for dy in BOTH:
                x,y=.468*width*dx,.34*h*dy
                rod('Brass','c1a982',(x,y,.024),(x,y,.032),h*.044,8,True)
                box('Oil',NEAR,(x,y,.032),(h*.033,h*.073,.0017))


def instrument(index,r):
    # Cropped on the real zero mark. White ceramic is a pressed circle,
    # mechanically trapped under the knurled retaining ring.
    cx=(312,939,312,939)[index]/1254
    cy=(309,309,939,940)[index]/1254
    with at(scale=r):
        rod('Powder','34343a',(0,0,-.461),(0,0,-.029),1.,32,True)
        rod('Alloy',GREY,(0,0,-.228),O,1.046,32,True)
        ring('Steel',BRIGHT,(0,0,.136),1.014,.071,32,6)
        ring('Steel','9f9687',(0,0,.041),.989,.044,32,6)
        press('AtrPilot',WHITE,(0,0,.016),(1.949,1.949,.027),.974,.004,10,
              (cx-.244,cy-.244,cx+.244,cy+.244))
        for j in range(4):
            with at(rot=(0,0,pi*.25+Q*j)):
                rod('Brass',COPPER,(0,1.018,.144),(0,1.018,.212),.046,7,True)


def hand():
    # Height and depth are relative to the dial radius.
    press('Powder',NEAR,(0,.205,.079),(.058,1.064,.047),.023)
    press('Oil','bd2c1f',(0,.571,.107),(.037,.559,.021),.013)
    rod('Brass',COPPER,(0,0,.052),(0,0,.163),.103,14,True)
    rod('Alloy','47434c',(0,0,.153),(0,0,.193),.064,12,True)
    box('Steel',GREY,(0,0,.193),(.073,.021,.013))


def shaft():
    r=.419
    # Asymmetric warm leading marks make a stalled rotor easy to spot.
    for i in range(7):
        with at(rot=(0,0,i*tau/7)):
            with at((r*.581,0,0),(.394,0,-.084)):
                press('Steel','9294a1',O,(r*.713,r*.284,r*.027),r*.066,r*.008,3)
                if i==0:
                    press('Powder','eb9e3a',(.108,0,.007),(.043,.106,.005),.013)
    rod('Steel','81858c',(0,0,-.031),(0,0,.023),.113,15,True)


def glass_body():
    # A replaceable in-line rotor, between the return riser and its pressure tap.
    for s in BOTH:
        rod('Steel',BRIGHT,(0,s*.24,-.096),(0,s*.299,-.096),.124,16,True)
        rod('Powder',BLUE,(0,s*.109,-.096),(0,s*.256,-.096),.103,16,True)
    press('Powder',BLUE,(0,0,-.097),(.418,.421,.248),.084,.017,4)
    rod('Alloy',GREY,(0,0,.021),(0,0,.049),.198,22,True)
    rod('Oil','211b18',(0,0,.046),(0,0,.062),.178,26,True)
    ring('Brass',COPPER,(0,0,.113),.174,.019,26,7)
    ring('Steel',BRIGHT,(0,0,.082),.189,.025,26,6)
    for dx in BOTH:
        for dy in BOTH:
            x,y=dx*.157,dy*.157
            rod('Alloy',BRIGHT,(x,y,.027),(x,y,.063),.023,6,True)
    with at((0,0,.126)):
        press('Glass',WHITE,O,(.326,.326,.006),.162,.001,8)


def vane():
    for i in range(5):
        with at(rot=(0,0,i*tau/5)):
            with at((.088,0,0),(.21,0,.416)):
                press('Oil','c83722' if i==0 else 'f2deac',O,(.137,.045,.023),.011,.004,2)
                rod('Steel',BRIGHT,(.034,0,.012),(.034,0,.016),.008,7,True)
    rod('Brass',COPPER,(0,0,-.02),(0,0,.022),.045,14,True)
    rod('Steel',GREY,(0,0,.021),(0,0,.031),.021,6,True)


DIES={'vane':vane, 'axle':shaft, 'sweep':hand}

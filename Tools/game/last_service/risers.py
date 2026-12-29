"""HY07 • the intermediate landing. The glass, levers, indicators and
escutcheon are separate so that the hand wheels never drive the gauge.
+Z is the operator side; all cup lines are expressed in metres.
"""
from stairwell import *

FERROUS = '38414e'
CUP = 'd4c4a5'
ENAMEL = 'e8e7de'
MILK = 'fff5da'


def works_notice(which, p, w):
    # Four separate notices, not live text on a screen.
    i, j = which%2, which//2
    uv_box = ((i*627+3)/1254,(j*627+3)/1254,
              (i*627+624)/1254,(j*627+624)/1254)
    press('Steel',FERROUS,V(p)-Z*.018,(w+.036,w+.036,.032),.018,.004)
    panel('Circular',WHITE,p,(w,w),uv_box,(5,5))


def relief():
    # Flanged common supply, independent sight glasses, three drains.
    for x in (-.515,.515):
        box('Steel',SMOKE,(x,1.16,.022),(.061,1.51,.044))
    press('Grey',SLATE,(0,1.17,.054),(1.256,1.34,.086),.043,.012)
    press('Grey',ENAMEL,(0,1.187,.082),(1.222,1.258,.047),.024)
    studs((0,1.187,.106),(1.17,1.2),.011)
    for h in (.755,1.746):
        rod('Steel',SMOKE,(-.566,h,.158),(.566,h,.158),.047,17,True)
        for x in (-.535,.535):
            with at((x,h,.158),(0,Q,0)):
                flange(O,.082,n=6)
        for x in (-.201,.201):
            rod('Steel',ALLOY,(x-.021,h,.158),(x+.021,h,.158),.054,10,True)
            studs((x,h,.105),(.032,.154),.01)
    for k in range(3):
        with at(((k-1)*.379,0,0)):
            # Isolation cock and vitreous sleeve; wet fill is fitted in-game.
            rod('Steel',STEEL,(0,.751,.158),(0,1.757,.158),.03,10,True)
            for h in [1.179,1.652]:
                with at((0,h,.221),(-Q,0,0)):
                    flange(O,.085,ALLOY,n=5)
                rod('Brass',WHITE,(0,h-.028,.221),(0,h+.028,.221),.064,12,True)
            rod('Glass',PANE,(0,1.208,.221),(0,1.627,.221),.057,16,True)
            for s in BOTH:
                rod('Steel',WHITE,(s*.071,1.175,.221),(s*.071,1.653,.221),.0065,7)
                for i in range(15):
                    box('Paper',WINE if i>11 else FERROUS,(s*.10,1.235+.026*i,.109),
                        (.044 if i%4==0 else .017,.005,.006))
            box('Lamp',MILK,(0,1.417,.132),(.136,.463,.039))
            rod('Brass',WHITE,(0,.982,.123),(0,.982,.254),.055,10,True)
            flange((0,.982,.217),.091,ALLOY,n=5)
            # Stamped I / II / III on the branch identification flags.
            press('Grey',DEEP,(0,.61,.131),(.148,.082,.028),.009,.002)
            for i in range(k+1):
                box('Paper',BONE,((i-k*.5)*.027,.61,.149),(.014,.055,.01))
            box('Steel',STEEL,(0,1.82,.148),(.157,.082,.091))
            box('Rubber',INK,(0,1.82,.193),(.142,.064,.012))
    for s in BOTH:
        cable('Steel',FERROUS,[(s*.604,.75,.16),(s*.641,.75,.16),
              (s*.69,.68,.16),(s*.69,.32,.16),(s*.69,.232,.04),(s*.69,.232,-.022)],.026,9)
    # Sheet is mounted just over the indicators in the glass sightline.
    works_notice(0,(0,2.229,.064),.623)
    box('Steel',SMOKE,(0,2.603,.119),(.843,.069,.237))
    box('Lamp','ffedcf',(0,2.561,.146),(.797,.024,.165))
    for side in BOTH:
        with at((side*.448,2.279,.042)):
            pressure((0,0,.05),.107,side*.37)
            rod('Brass',WHITE,(0,-.106,.032),(0,-.468,.032),.009,8)
    # A real drip tray; sockets stay below the owner's feet.
    press('Steel',FERROUS,(0,.093,.16),(1.122,.134,.278),.035)
    box('Rubber',COAL,(0,.16,.16),(1.045,.012,.211))
    for j in range(29):
        box('Steel',ALLOY,((j-14)*.036,.17,.162),(.012,.009,.195))


def handle():
    with at(scale=.399):
        wheel('c83d28')
        # White paint witness mark on top of the rotating rim.
        box('Paper',MILK,(0,-.293,.038),(.048,.073,.014))


MODELS = {'check_relief': relief, 'check_handwheel': handle}

"""Reusable 1:1 sections for the extra landings, withdrawal hall and print corridor.

These are the interior faces of the ordinary building, including its exact
going, seals, queuing rails and folded corners. Do not scale or mirror a
span to fit a different aperture: even a small phase error can strand a
walker outside the public collision on release. Use metres throughout.
"""
from math import atan2, hypot
from place import *
from drawing import Bay, Drawing
from fabric import plane, dado, wicket
from rises import RISE, HALF, RUN, MID, LIP, PITCH, land, middle, slab, flight, spandrel
from plates import rect
from risers import works_notice
from returns import imprinter, step_mark
from sounding import datum
from proof import photograph
import overhead


def blind():
    # The bottom lath carries the stop, two catch pads and a recessed return.
    for i in range(14):
        y=-.044-i*.091
        box('Powder','838286',(0,y,0),(3.993,.089,.056))
        panel('Alloy','a3a2a6',(0,y+.013,.031),(3.978,.014))
    box('Steel','716764',(0,-1.294,0),(3.973,.062,.092))
    for side in BOTH:
        x=side*1.711
        box('Rubber','30252e',(x,-1.337,0),(.151,.032,.067))
        for u in [-.041,.041]:
            rod('Steel',BRIGHT,(x+u,-1.293,.045),(x+u,-1.293,.051),.009,8,True)
    box('Rubber','201823',(0,-1.258,.046),(.361,.061,.025))
    box('Alloy',BRIGHT,(0,-1.277,.068),(.383,.021,.038))


def chainage(index):
    # Enamel laid on a cast backing. The second print has the surveyed
    # level of the opposite landing; it swaps in situ without moving bolts.
    press('Alloy','39373b',(0,0,-.008),(.972,.656,.053),.04,.007)
    press('Steel','c0b6a5',(0,0,.016),(.952,.637,.017),.031,.003)
    press('AtrDatumShift',WHITE,(0,0,.027),(.939,.622,.012),.028,.002,5,
          rect(index,[0,768,1536],[0,512,1024],5))


DIES={'terminus':lambda:chainage(0),'initial':lambda:chainage(2),'blind':blind, 'desk_number':lambda:plate(0,O,1.479),
      'film_number':lambda:sign('复核 01',O,width=1.846,deep=True)}


def plate(n,p,w,yaw=0):
    """Two pressings at the same bench mark, one for each direction."""
    h=w/3
    with at(p,(0,yaw,0)):
        face=rect(n,[0,768,1536],[0,256,512,768,1024],3)
        press('Alloy','4b4146',(0,0,-.015),(w+.015,h+.015,.023),.019,.002)
        press('AtrReel',WHITE,O,(w,h,.009),.018,.001,4,face)


def shaft_walls(d):
    for point,turn,w in [((0,0,0),0,6),((0,0,9),pi,6),((-3,0,4.5),Q,9),((3,0,4.5),-Q,9)]:
        with at(point,(0,turn,0)):
            dado(d,'stair',w)
            spandrel(w)
            d.solid((0,H-RISE/2,0),(w,RISE,.216),'wall')
    d.piece('check_bulkhead',(-1.848,2.697,8.865),pi)
    d.lamp((-1.264,2.404,7.927),'ffe3ba',.915,4.39,'landing')


def cycle(d):
    land(d)
    middle(d)
    shaft_walls(d)
    # The door reveals itself as a painted recess. The indicators disagree
    # about the direction of travel, but never about the depth of the room.
    with at((0,0,8.844),(0,pi,0)):
        box('Alloy','323749',(0,1.212,0),(1.76,2.424,.109))
        for s in BOTH:
            with at((.417*s,0,.061)):
                box('Powder','766f6c',(0,1.18,0),(.816,2.344,.054))
                press('Alloy','303440',(0,1.678,.043),(.306,.57,.061),.056,.007)
                press('Glass','ffffff',(0,1.678,.081),(.252,.506,.012),.047,.002)
                box('Steel','969295',(0,.266,.039),(.751,.497,.023))
                for y in [.922,1.144]:
                    rod('Steel',GREY,(-s*.287,y,.051),(-s*.287,y,.124),.02,10)
                rod('Steel',BRIGHT,(-s*.287,.906,.124),(-s*.287,1.16,.124),.019,10,True)
        box('Steel',BRIGHT,(0,2.37,.039),(1.667,.034,.145))
        box('Lamp','ffbb75',(0,2.347,.093),(1.499,.009,.041))
        for s in BOTH:
            box('Steel','554a49',(s*.92,1.691,.091),(.076,1.718,.221))
        for i in range(7):
            y=.922+i*.253
            box('Alloy','726864',(0,y,.217),(1.913,.048,.038))
            for s in BOTH:
                rod('Steel',BRIGHT,(s*.924,y,.236),(s*.924,y,.243),.012,8,True)
    d.solid((0,1.214,8.747),(1.888,2.428,.317),'reveal')
    plate(4,(-1.906,1.958,8.804),1.387,pi)
    plate(5,(-1.906,1.438,8.804),1.387,pi)
    plate(6,(1.906,1.586,8.81),1.014,pi)
    # Straight flush channels carry the returning pilot light.
    for s in BOTH:
        x=s*2.901
        box('Steel','272e3b',(x,-HALF,4.537),(.069,RISE,.122))
        box('Alloy','606876',(x-s*.036,-HALF,4.537),(.039,RISE,.081))
        for i in range(6):
            box('Steel','303544',(x-s*.047,-.35-i*.7,4.537),(.057,.043,.148))
    # Recessed square on all but the first wet landing. On the central
    # landing this mounting receives check_relief and its three moving wheels.
    box('Powder','484856',(0,-HALF+1.179,.146),(1.364,2.241,.042))
    for s in BOTH:
        box('Steel',GREY,(s*.699,-HALF+1.161,.133),(.032,2.266,.056))
    for j in range(14):
        box('Alloy','626570',(0,-HALF+.221+j*.079,.172),(1.046,.034,.037))
    for s in BOTH:
        rod('Steel','717375',(s*.525,-HALF+1.484,.177),(s*.525,-HALF+1.937,.177),.019,8)
    # Brass shower drain on both sides of the true landing.
    for s in BOTH:
        strip('Alloy','323137',s*1.348,.375,.667,.261,-HALF+.009)
        for j in range(14):strip('Steel',GREY,s*1.348+(j-6.5)*.046,.375,.016,.236,-HALF+.011)


def rod_gallery(d):
    """B4 minus one flight, plus one instrument bay. Z runs from 0 to −6.28."""
    flight(d)
    slab(d,(0,-HALF,-RUN-MID*.5),3.24,MID,'Terrazzo','baafa5')
    lead=hypot(HALF,RUN)
    for z,y,a,w in [(-RUN/2,-HALF/2,-PITCH,lead),(-RUN-MID/2,-HALF,0,MID)]:
        with at((0,y+3.134,z),(a,0,0)):
            box('Shuttered','baad9e',O,(3.24,.21,w+.092))
            d.solid(O,(3.24,.21,w+.092),'soffit')
            for s in BOTH:
                box('Alloy','635253',(s*1.357,-.164,0),(.198,.133,w+.09))
                box('Steel','908887',(s*1.357,-.233,0),(.158,.014,w+.09))
    for s in BOTH:
        x=s*1.602
        with at((x,0,0),(0,-s*Q,0)):
            d.solid((-s*LIP*.5,.584,0),(LIP,5.997,.164),'wall')
            # The side linings stop at the pitch rather than cutting into
            # the steps. The lower band follows the slope of the handrail.
            for u,rise,width in [(0,0,RUN),(RUN,HALF,MID)]:
                slope=HALF if u==0 else 0
                for lo,hi,skin,paint in [(-.29,.218,'Powder','4d3940'),(.219,1.029,'Emulsion','93584b'),
                                          (1.03,1.106,'Brass','d1a465'),(1.107,3.176,'Shuttered','efe1ce')]:
                    def sample(q,v):
                        t=q if s<0 else 1-q
                        return (-s*(u+width*t),hi-rise-slope*t-v*(hi-lo),.088)
                    grid(skin,shade(paint,width,hi-lo,.24),(6,4),sample,(0,0,width/2.56,(hi-lo)/2.56))
            for j in range(3):
                u=(j+.5)*RUN/3
                box('Steel','867c74',(-s*u,-u*HALF/RUN+1.45,.092),(.018,2.443,.027))
        for j in range(12):
            y=-(j+.5)*.175
            u=(j+.5)*.29
            box('Alloy','453f42',(s*.98,y+.007,-u),(.338,.012,.072))
            box('Glass','ffffff',(s*.98,y+.014,-u),(.31,.006,.043))
        for j in range(6):
            u=RUN+.176+j*(MID-.352)/5
            strip('Steel','8c7161',s*1.197,-u,.359,.144,-HALF+.008)
    with at((-1.498,-HALF,-4.852),(0,Q,0)):
        datum(O)
        plate(7,(0,.464,.147),.934)
    with at((1.498,-HALF,-4.852),(0,-Q,0)):
        box('Alloy','3a3439',(0,1.639,.049),(1.246,1.363,.081))
        works_notice(2,(0,1.657,.128),1.083)
        for s in BOTH:
            rod('Steel',GREY,(s*.771,0,.061),(s*.771,2.837,.061),.026,9)
            for h in (1.024,2.227):
                box('Steel',BRIGHT,(s*.676,h,.081),(.273,.026,.071))
    d.lamp((-.718,.022,-4.852),'ffe0ae',1.381,4.842,'landing')
    # A real pair of dusted soles: the heel, not the toe, faces downhill.
    with at((0,-HALF+.013,-5.905),(0,pi,0)):step_mark(O)
    for s in BOTH:
        strip('Powder','b69970',s*1.086,-4.88,.033,MID,-HALF+.008)
        for z in [-3.671,-5.984]:
            strip('Brass','bba16c',s*.845,z,.716,.035,-HALF+.014)
    d.piece('check_bulkhead',(0,1.074,-2.643),0,scale=.713)
    d.lamp((.092,.853,-2.28),'ffc188',.47,2.897,'landing')


def lobby(d,room,glass,ink):
    """One backlit window with its real desk, wall sections, floor and soffit."""
    w=room.w
    with at((0,0,3)):plane(d,room,ink)
    for s in BOTH:
        span=(w-glass.w)*.5
        with at((s*(glass.w+span)*.5,0,0)):
            dado(d,ink,span)
            d.solid((0,H*.5,0),(span,H,.214),'wall')
    with at((0,0,6),(0,pi,0)):
        dado(d,ink,w)
        d.solid((0,H*.5,0),(w,H,.214),'wall')
    wicket(d,glass,'1b2d47' if ink=='court' else '442521')


def withdrawal(d):
    """The public fascia is retained; only the job the clerk performs has changed."""
    window=next(g for g in d.windows if g.a==11 and g.kind=='wicket')
    d.rooms[11].title=' ' # separate red enamel shown inside the headbox
    tile=Bay('候章',-3,0,3,6,'visit','gallery','',0)
    lobby(d,tile,window,'court')
    # Dwell mark, card punch and the spring fingers behind the two carbon copies.
    tile=Bay('钉档',-3,-4.5,3,0,'file','counter','',0)
    with at((0,0,-2.25)):plane(d,tile,'records')
    with at((0,0,-4.5)):dado(d,'records',6)
    for side in BOTH:
        with at((side*3,0,-2.25),(0,-side*Q,0)):dado(d,'records',4.5)
    d.piece('atrium_light_office',(0,H,-2.462),pi,reach=16.)
    d.piece('atrium_light_brass',(0,H,2.472),reach=28.)
    for dx in (-.496,.496):
        box('Alloy','323743',(0,3.289,4.017+dx),(6,.158,.082))
        box('Steel','9a948b',(0,3.208,4.017+dx),(6,.018,.153))
        for x in BOTH:
            box('Steel','564e50',(x*2.589,3.284,4.017+dx),(.106,.194,.183))
    for u in BOTH:
        box('Alloy','25293d',(u*1.431,2.851,.133),(.13,.417,.067))
        box('Veneer','43312b',(u*2.145,1.653,.163),(.199,3.315,.076))
        box('Brass',COPPER,(u*2.145,1.681,.214),(.046,3.294,.036))
    box('Alloy','2c2830',(0,2.873,.155),(1.593,.566,.135))
    box('Steel',BRIGHT,(0,2.879,.207),(1.533,.527,.067))
    # This face is in three versions. Each plate is keyed to its bay on installation.
    d.piece('atrium_desk_number',(0,2.879,.258),label='Number')
    put(d,'clock',-.018,5.848,pi,2.209,reach=16)
    put(d,'bench',0,5.284,pi)
    put(d,'check_seat',-.571,-1.593,pi+.446,size=False,reach=17)
    put(d,'drawers',-1.309,-4.038,size=False,reach=13)
    put(d,'drawers',0,-4.038,size=False,reach=13)
    put(d,'binders',.072,-4.062,y=1.293,reach=14)
    put(d,'lamp',-1.335,-.472,.142,.934,reach=17)
    put(d,'check_roller',-.687,-.753,pi,1.232,reach=11)
    box('Veneer','c7a783',(0,.898,-.556),(3.995,.063,.638))
    with at((-.08,.095,1.731)):imprinter()
    queue(d,0,0,1,'783036')
    with at((0,.018,1.437)):
        halo('Brass','af8464',1.099,.854,.039,.03,.003)
        strip('Rubber','272531',0,0,.93,.716,.001)
        step_mark((0,.003,0))
    plate(3,(-1.194,1.443,.105),.922)
    works_notice(1,(-2.568,1.846,.16),.684)
    with at((1.696,1.692,5.839),(0,pi,0)):works_notice(1,O,.811)
    strip_metal(d,-3,2.128,2.224,Q)
    strip('Terrazzo','743e37',0,3.516,6,.109,.014)
    strip('Brass','d3a758',0,3.573,6,.022,.018)


def printing(d):
    win=next(g for g in d.windows if g.a==9 and g.kind=='wicket')
    d.rooms[9].title=' '
    lobby(d,Bay('底联',-2.4,0,2.4,6,'visit','gallery','',0),win,'vault')
    # A false shadowbox beyond the glazing: the second office can travel
    # vertically without rubbing through the moving copper key or the glass.
    box('Alloy','33262a',(0,2.956,-.205),(4.803,.987,.096))
    box('Alloy','33262a',(0,.453,-.246),(4.804,.989,.119))
    for s in BOTH:
        box('Veneer','46302e',(s*2.098,1.566,-.19),(.693,3.163,.215))
        box('Alloy','483136',(0,3.224,3+s*2.746),(4.8,.117,.194))
    d.piece('atrium_hood',(0,H-.024,3))
    d.lamp((0,2.338,3),'ffe2b0',1.097,4.496,'slide')
    box('Alloy','59413c',(0,2.953,.156),(1.916,.432,.163))
    box('Brass','b98b51',(0,2.955,.204),(1.897,.401,.101))
    d.piece('atrium_film_number',(0,2.955,.256),label='Number')
    with at((0,0,.18)):
        strip('Brass','c3985f',0,1.716,1.023,.053,.016)
        for j in BOTH:
            strip('Brass','c3985f',j*.486,1.511,.047,.461,.016)
            rod('Brass','c3985f',(j*1.772,.002,1.722),(j*1.772,.026,1.722),.058,9,True)
        box('Steel','42383b',(0,2.554,.04),(3.605,.148,.267))
        box('Brass','c3985f',(0,2.523,.175),(3.591,.029,.013))
    for z in (.207,5.797):
        box('Veneer','6e4028',(-2.4,1.588,z),(.327,3.167,.201))
        for s in BOTH:
            box('Brass','c3985f',(-2.4+s*.134,1.603,z),(.028,3.179,.218))
        for y in (.158,.433,2.416,2.879):
            box('Brass','7e5d46',(-2.4,y,z),(.354,.058,.266))
    box('Alloy','42383b',(-2.4,3.169,3),(.359,.423,5.713))
    box('Brass','7e5d46',(-2.4,2.943,3),(.289,.038,5.739))
    strip('Terrazzo','7e5d46',-2.4,3,.144,5.654,.017)
    for v in [1.966,4.56]:strip('Brass','c3985f',0,v,4.8,.053,.016)
    for s in BOTH:
        rod('Brass','8c673e',(1.877*s,.247,5.789),(1.877*s,H,5.789),.035,9)
        for y in (.339,2.577,2.815): box('Steel','7c7572',(1.877*s,y,5.837),(.143,.069,.217))
    # The central five spans reuse the actual mouldings, knives and seats.
    # The remaining ones have no trip handles. Keep the columns clear.


LENGTHS={'Cycle':cycle,'Rod':rod_gallery,'Reel':withdrawal,'Glass':printing}


def length(code,fn):
    d=Drawing('B4' if code in ('Rod','Glass') else 'B1')
    fn(d)
    d.ox=d.y=d.oz=0
    d.rooms.clear(); d.doors.clear(); d.windows.clear()
    d.code=code
    assert not d.motions and not d.targets
    return d

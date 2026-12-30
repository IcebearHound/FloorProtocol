"""The administrative pattern book. Dies are made once; the set crews re-use them."""
from math import pi, cos, sin, tau, sqrt
from shop import (BOTH, O, Q, at, panel, paving, box, press, line, cable, rod, ring,
                  ball, lathe, grid, rand, pick, tint, WHITE)
from plates import note, device, station, rect, photo, screen
from observation import steel_seats
from personnel import phone, lamp as task_lamp, papers
from filestore import face_uv, row as folders
from fittings import grille, studs, pressure
from fabric import etch, pane

NEAR='282934'
BONE='e0d3ba'
BLUE='2a3f68'
GREY='777f8c'
BRIGHT='b9bfca'
COPPER='cd884a'
RUSSET='822e21'
WAX='eee1ca'


def rounded(m,c,p,size,r=.023,e=.006,n=2):
    w,h,d=size
    with at(p,(-Q,0,0)):press(m,c,O,(w,d,h),r,e,n)


def folder(index,p=O,rot=0,w=.218,thickness=.011):
    with at(p,(0,rot,0)):
        d=w*1.317
        box('Paper','ad8463',(0,.002,0),(w+.006,.005,d+.008))
        box('Paper','eddfbe',(0,.004+thickness*.5,0),(w-.006,thickness,d-.006))
        paving('AtrPaper',WHITE,(0,.006+thickness,0),(w,d),note(index))


def pen(p,rot,col='171d36'):
    with at(p,(0,rot,0)):
        rod('Oil',col,(0,.005,-.078),(0,.005,.049),.0055,8,True)
        rod('Brass',COPPER,(0,.005,-.079),(0,.005,-.067),.0058,7,True)
        rod('Steel',BRIGHT,(0,.005,.049),(0,.005,.065),.003,8)
        box('Steel',BRIGHT,(.006,.007,-.053),(.002,.003,.036))


def stamp(p):
    with at(p):
        lathe('Oil',RUSSET,[(.119,.008,.008),(.107,.024,.024),(.084,.024,.024),
                             (.066,.011,.011),(.041,.009,.009),(.022,.032,.032),
                             (.015,.036,.036),(.004,.036,.036)],15)
        rod('Rubber','582426',(0,.001,0),(0,.008,0),.036,16,True)


def blotter():
    rounded('Rubber','632820',(.087,.009,-.02),(.614,.018,.426),.032)
    for i in range(4):
        c='f1dfb5' if i<3 else 'ffffff'
        with at((-.095+.004*i,.022+i*.004,0),(0,.066*(i-2),0)):
            box('Paper','e0ceaa',(0,-.003,0),(.227,.004,.307))
            paving('AtrPaper',c,O,(.225,.306),note(i%2))
    stamp((.241,.022,-.125))
    rounded('Alloy','332829',(.287,.035,-.023),(.123,.022,.083),.019)
    rounded('Linen','9f2925',(.287,.047,-.023),(.114,.007,.076),.012,.002)
    pen((.179,.021,.021),-.147)
    # A short chain physically joins the pen to the writing mat.
    cable('Steel','a7a29c',[(.189,.026,-.053),(.17,.031,-.153),(.091,.025,-.176),
                            (.073,.029,-.147)],.002,5,smooth=3)
    rod('Brass',COPPER,(.073,.019,-.147),(.073,.031,-.147),.011,9,True)


def cup(p=O):
    with at(p):
        lathe('Powder','fff7e3',[(.107,.041,.041),(.108,.045,.045),(.098,.045,.045),
                                (.013,.043,.043),(.002,.037,.037)],18)
        rod('Oil','482c16',(0,.09,0),(0,.096,0),.041,18,True)
        for y,h in [(.098,.009),(.043,.015)]:
            rod('Powder','32519a',(0,y,0),(0,y+h,0),.0453,18)
        cable('Powder','365397',[(.04,.077,0),(.061,.078,0),(.078,.064,0),(.072,.035,0),(.042,.026,0)],
              .006,7,smooth=2)


def holder():
    # Two-tier incoming correspondence tray.
    for x in BOTH:
        for z in BOTH:
            rod('Steel','91847d',(x*.15,.012,z*.149),(x*.15,.229,z*.149),.006,7)
    for j in range(2):
        y=.027+j*.132
        box('Powder',BLUE,(0,y,0),(.321,.016,.393))
        for x in BOTH:box('Powder',BLUE,(x*.157,y+.027,0),(.009,.056,.397))
        box('Powder',BLUE,(0,y+.036,-.195),(.315,.074,.009))
        folder(2 if j==0 else 3,(0,y+.011,0),.018 if j==0 else -.036,.234,.038 if j==0 else .012)
    with at((-.024,.192,.021),(0,-.206,0)): folder(1,w=.202)


def banker():
    # Warm opal-glass night lamp, aged bronze standard, brass chain pull.
    lathe('Brass','bd854c',[(.386,.011,.011),(.317,.016,.016),(.302,.023,.023),
        (.283,.017,.017),(.107,.018,.018),(.081,.028,.028),(.041,.048,.048),
        (.036,.116,.097),(.022,.123,.109),(.006,.121,.108)],22)
    rod('Rubber',NEAR,(0,.002,0),(0,.012,0),.104,16)
    for side in BOTH:
        cable('Brass','d2994d',[(0,.268,0),(.122*side,.286,0),(.163*side,.319,0),(.173*side,.426,0)],.009,8,smooth=2)
        rod('Brass',COPPER,(side*.132,.399,0),(side*.189,.399,0),.015,10,True)
    with at((0,.412,0),(.19,0,0)):
        def glass(u,v):
            a=(v-.5)*3.99
            return ((u-.5)*.311,.087*cos(a),.094*sin(a))
        grid('Dial','ffc376',(7,20),glass)
        rod('Lamp','ffe8be',(-.114,-.029,.005),(.114,-.029,.005),.027,14,True)
        for x in BOTH:
            rod('Brass',COPPER,(.151*x,0,0),(.159*x,0,0),.079,18,True)
            ball('Brass','9b6a37',(x*.166,0.,0.),.018,10,5)
        for z in BOTH:rod('Brass',COPPER,(-.157,-.033,z*.085),(.157,-.033,z*.085),.005,7)
    rod('Steel',BRIGHT,(.124,.254,.033),(.124,.421,.033),.002,6)
    ball('Brass',COPPER,(.124,.249,.033),.009,9,6)


def monitor(live=True,channel=6):
    rounded('Powder',NEAR,(0,.021,0),(.431,.039,.351))
    box('Alloy',GREY,(0,.086,0),(.21,.124,.197))
    with at((0,.298,-.015),(-.065,0,0)):
        press('Powder','c6b99f',(0,0,-.047),(.427,.398,.357),.023,.012)
        press('Powder','ede2ca',(0,0,.146),(.497,.422,.106),.029,.016)
        press('Rubber','333339',(0,.02,.195),(.423,.328,.033),.038)
        # Bow the face of the cathode ray tube, keeping the corners inside the bezel.
        grid('AtrFeed' if live else 'Oil','ffffff' if live else '212535',(8,7),
             lambda u,v:((u-.5)*.396,.027+(.5-v)*.307,.212+.021*sin(u*pi)*sin(v*pi)),
             screen(channel))
        for i in range(4):
            rod('Alloy',GREY,(.085+i*.027,-.166,.195),(.085+i*.027,-.166,.209),.008,7,True)
        panel('Dial','ffad34',(.211,-.166,.204),(.013,.007))
        for x in BOTH:
            for i in range(11):box('Rubber','514c47',(x*.214,.13,-.173+i*.019),(.004,.055,.009))
        for i in range(13):
            box('Rubber','544e45',((i-6)*.023,.196,0),(.012,.009,.16))
        with at((0,0,-.227),(0,pi,0)):
            panel('Folio','dddddd',(0,.051,0),(.187,.089),face_uv(13))
            grille((0,-.064,.001),.294,.08,4)
    with at((.024,.024,.384),(.068,-.041,0)):
        rounded('Powder','cebda1',O,(.47,.032,.188),.013)
        for j in range(5):
            for i in range(15):
                if j==4 and 3<=i<11: continue
                box('Powder','f0ddbd' if 1<=i<13 else GREY,((i-7)*.029,.026,(j-2)*.031),(.026,.024,.025))
        box('Powder','f3e6d1',(-.012,.025,.061),(.22,.024,.024))
    cable('Rubber',NEAR,[(-.18,.024,.333),(-.263,.022,.209),(-.22,.024,.111),(-.187,.094,-.175)],.006,7,smooth=3)


def cards():
    for i in range(5):
        x=(i-2)*.058
        h=rand(.276,.33)
        col=('7d3125','ddd0b1','2a394e','a78056','7b8792')[i]
        with at((x,0,rand(-.022,.029))):
            box('Paper','ebe2ca',(0,h*.5,0),(.051,h-.014,.23))
            box('Powder',col,(0,h*.5,.118),(.056,h,.014))
            for s in BOTH:box('Paper',col,(s*.026,h*.5,0),(.004,h,.235))
            panel('Folio',WHITE,(0,h*.683,.126),(.043,.123),face_uv(i+1))
            rod('Steel','e6e1d4',(0,.069,.124),(0,.069,.132),.016,9,True)
            rod('Rubber',NEAR,(0,.069,.131),(0,.069,.134),.011,9,True)


def cabinet(style):
    # Width 1.18. A different mechanism, not a colour swap, for each use.
    col='838c9b' if style=='coat' else '9d9588' if style=='drawers' else '5f6573'
    depth=.589 if style=='coat' else .501
    height=2.042 if style=='coat' else 1.299 if style=='drawers' else 2.178
    box('Alloy','414249',(0,.049,0),(1.114,.098,depth-.044))
    box('Powder',col,(0,height*.5+.041,0),(1.18,height-.082,depth))
    box('Alloy',NEAR,(0,height*.5+.044,depth*.5),(1.149,height-.128,.023))
    for side in BOTH:
        x=.281*side
        z=depth/2+.024
        if style!='coat':
            for i in range(4):
                y=.252+i*.291
                press('Powder','cbc8ba' if style=='drawers' else '9a9bab',(x,y,z),(.549,.272,.03),.012,.005,1)
                box('Steel','cec6b7',(x,y+.042,z+.017),(.22,.077,.009))
                panel('Folio',WHITE,(x,y+.042,z+.023),(.194,.061),face_uv(12+(i%2)))
                cable('Steel','cfc8b7',[(x-.084,y-.054,z+.021),(x-.084,y-.054,z+.058),
                    (x+.084,y-.054,z+.058),(x+.084,y-.054,z+.021)],.012,6)
                if i==3: rod('Steel',GREY,(x+.214,y+.082,z+.014),(x+.214,y+.082,z+.028),.019,8,True)
        else:
            press('Powder','a0a9b5',(x,1.059,z),(.54,1.886,.033),.014,.005)
            for y in [.383,1.828]:grille((x,y,z+.015),.297,.143,4)
            box('Steel',BRIGHT,(x,1.593,z+.021),(.191,.069,.011))
            panel('Folio',WHITE,(x,1.593,z+.029),(.163,.052),face_uv(13 if side<0 else 12))
            press('Grey',NEAR,(x-side*.196,.991,z+.018),(.073,.211,.023),.032)
            rod('Steel',BRIGHT,(x-side*.191,.927,z+.053),(x-side*.191,1.053,z+.053),.011,8)
            for y in [.78,1.224]:
                rod('Steel',BRIGHT,(x-side*.191,y,z+.014),(x-side*.191,y,z+.028),.021,8,True)
            for y in [.35,1.,1.675]:box('Alloy',GREY,(x+side*.26,y,z+.014),(.023,.062,.017))


def bookcase():
    box('Alloy','262938',(0,.052,0),(1.215,.097,.387))
    box('Veneer','b1a38a',(0,1.146,-.19),(1.212,2.168,.04))
    for s in BOTH:
        box('Powder',GREY,(s*.594,1.13,0),(.038,2.226,.406))
    for i in range(7):
        y=.117+i*.35
        box('Powder','aba9a1',(0,y,0),(1.211,.034,.411))
        if i==6:break
        box('Alloy','5f687c',(0,y-.004,.211),(1.17,.035,.009))
        if i in [1,4]:
            for n in range(3):
                with at((-.376+n*.377,y+.02,.01),(0,rand(-.05,.05),0)):
                    if n==1 and i==4: cards();continue
                    box('Paper','b79069',(0,.129,0),(.342,.259,.304))
                    box('Paper','c59b74',(0,.238,0),(.352,.047,.311))
                    panel('Folio',WHITE,(0,.147,.154),(.169,.096),face_uv(n))
        else: folders((0,y+.019,-.088),1.152,0)


def clock(running=False):
    rod('Alloy',NEAR,(0,0,0),(0,0,.078),.294,40,True)
    ring('Steel',BRIGHT,(0,0,.083),.27,.013,42,7)
    rod('Powder','f2eddf',(0,0,.076),(0,0,.086),.262,40,True)
    for i in range(60):
        with at(rot=(0,0,-i*tau/60)):
            panel('Alloy',NEAR,(0,.224 if i%5==0 else .238,.087),
                  (.014,.053) if i%5==0 else (.005,.025))
    if running: return
    # 23:17. The fourth window's second hand is never allowed past 7.
    for i,w,h,z,c in [(56.42,.022,.143,.089,NEAR),(17,.016,.21,.091,NEAR),(7,.005,.241,.093,RUSSET)]:
        with at(rot=(0,0,-i*tau/60)):panel('Oil',c,(0,h*.42,z),(w,h))
    rod('Brass',COPPER,(0,0,.091),(0,0,.101),.017,9,True)


def rack():
    for s in BOTH:
        for t in BOTH: box('Alloy',NEAR,(s*.548,.483,t*.197),(.034,.966,.036))
    for i in range(3):
        y=.135+i*.354
        box('Steel',BRIGHT,(0,y,0),(1.157,.032,.466))
        box('Alloy',BLUE,(0,y-.014,.235),(1.17,.051,.011))
        for n in range(3):
            with at((.351*(n-1),y+.016,0)):
                if i==2 and n==0: papers(O)
                elif i==2 and n==1: cards()
                elif i==0 or n==2:
                    box('Paper','b69269',(0,.131,0),(.324,.262,.398))
                    box('Paper','cba27b',(0,.244,0),(.33,.049,.403))
                    panel('Folio',WHITE,(0,.12,.201),(.19,.122),face_uv(i+n))
                else: folders((0,0,-.12),.349,0,True)
    for s in BOTH:
        for t in BOTH:rod('Rubber',NEAR,(.512*s,.076,.183*t),(.562*s,.076,.183*t),.072,9,True)
        box('Steel',BRIGHT,(.559*s,.962,0),(.034,.036,.432))


def framed(n):
    # Four prints in an identical walnut and gilded frame. Only the image has changed.
    w,h=1.548,1.032
    box('Veneer','875439',(0,0,.044),(w+.188,h+.188,.081))
    box('Brass','cea35e',(0,0,.084),(w+.115,h+.115,.019))
    box('Paper','f4e8d3',(0,0,.096),(w+.092,h+.092,.012))
    panel('AtrPhoto','ffffff',(0,0,.104),(w,h),photo(n))
    for s in BOTH:
        panel('Alloy','47352c',(s*(w/2+.082),0,.088),(.023,h+.16))
        panel('Alloy','47352c',(0,s*(h/2+.082),.088),(w+.16,.023))


DIES={'bench':lambda:steel_seats(O,4),'double':lambda:steel_seats(O,2),
      'phone':lambda:phone(O,False),'angle':task_lamp,'folders':lambda:papers(O),
      'lamp':banker,'tray':holder,'type':lambda:monitor(False),'monitor':monitor,'clock':clock,'countdown':lambda:clock(True),
      'blotter':blotter,'binders':cards,'cup':cup,'cart':rack,'stacks':bookcase,
      'locker':lambda:cabinet('coat'),'drawers':lambda:cabinet('drawers')}

DIES.update({'print_'+str(n):(lambda n=n:framed(n)) for n in range(4)})
DIES.update({'channel_'+str(n):(lambda n=n:monitor(True,n)) for n in (0,1,7,8)})

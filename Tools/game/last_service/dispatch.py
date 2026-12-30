"""JX-07 shipping cases, toolbox and secure B-07 deposit.

Y up; front = +Z. The lid's origin is the *pin*, not the centre of
the cover. A latch has two links with independent pivots. The serial,
tamper strip, contents and the claimant's number are set at binding.
"""
from shop import *

INDIGO='315489'
SUN='d25b22'
BONE='ece2c7'
GUTTER='232636'
BUMP='20212a'
WASHER='676575'
ALU='d8d7d4'
GILT='edba69'
TRIM='f9a836'
TOOLS=(.580,.412,.320)
SAFE=(.842,.598,.674)


def pad(m,c,p,size,r=.009,e=.0024,n=3,uv=None):
    with at(p,(-Q,0,0)):
        press(m,c,O,(size[0],size[2],size[1]),r,e,n,uv)


def pan(m,c,w,d,profile):
    """Drawn sheet, with thickness and a continuous rolled top edge."""
    loops = [list(rounded(w+2*e,d+2*e,r,5)) for y,e,r in profile]
    count = len(loops[0])
    def point(u,v):
        j=round(v*(len(profile)-1))
        x,z=loops[j][round(u*count)%count]
        return x,profile[j][0],-z
    grid(m,c,(count,len(profile)-1),point,closed=True)


def screw(x,y,z,r=.004,slotted=True):
    with at((x,y,z),(Q,0,0),r):
        lathe('Steel',ALU,[(.45,0,0),(.39,.64,.64),(.18,1,1),(-.27,1,1)],9)
        if slotted:
            with at((0,.442,0),(0,rand(-1.6,1.6),0)):
                box('Rubber',INK,O,(1.34,.052,.214))


def rail(m,c,x0,x1,y,z,r,n=10):
    rod(m,c,(x0,y,z),(x1,y,z),r,n,True)


def handle():
    # Folding steel bail, riveted pivot shoes and ribbed hard-rubber grip.
    press('Steel',WASHER,(0,-.042,.003),(.229,.148,.009),.022,.0025)
    press('ToolCoat',GUTTER,(0,-.042,.007),(.22,.139,.007),.018,.0024)
    for side in BOTH:
        x=.082*side
        press('Steel',ALU,(x,0,.012),(.053,.05,.009),.007,.002)
        for i in BOTH: screw(x+i*.017,.015,.017)
        rail('Steel',ALU,x-.013,x+.013,0,.022,.009)
    cable('Steel',ALU,[(-.101,0,.022),(-.07,0,.022),(-.064,-.005,.023),(-.064,-.07,.029),
           (-.061,-.078,.030),(-.055,-.081,.03),(.055,-.081,.03),(.061,-.078,.03),
           (.064,-.07,.029),(.064,-.005,.023),(.07,0,.022),(.101,0,.022)],.0047,8,caps=True)
    rail('Rubber',BUMP,-.05,.05,-.081,.03,.0123)
    for j in range(-5,6):
        rail('Rubber','353440',j*.008-.0015,j*.008+.0015,-.081,.03,.0131,8)
    for side in BOTH:
        rail('Brass',GILT,.052*side,.057*side,-.081,.030,.0122)


def latch():
    # Part pivot at height -61 mm, 29 mm in front of the steel face.
    press('Steel',ALU,(0,-.029,0),(.053,.078,.012),.009,.003)
    press('Steel',WASHER,(0,-.031,.006),(.035,.038,.007),.005,.002)
    rail('Steel',ALU,-.033,.033,0,0,.007)
    for side in BOTH:
        press('Steel',ALU,(side*.022,-.026,.004),(.006,.048,.014),.003,.001)
        screw(.015*side,-.059,.006,.0032)
    press('Rubber',BUMP,(0,-.067,.008),(.051,.032,.013),.005,.002)
    for k in range(3):
        press('ToolCoat',TRIM,(0,-.060-k*.006,.014),(.038,.003,.0025),.001,.0007,n=1)
    rail('Brass',GILT,-.026,.026,-.02,.012,.0048)


def stirrup():
    # The hook sits 44 mm above the seam. Closed, the return of the bail
    # just clears its 8 mm crown; the lever first lifts it off the hook.
    cable('Steel',ALU,[(-.028,0,0),(-.029,.008,0),(-.027,.123,-.009),(-.024,.134,-.013),
          (-.019,.138,-.017),(.019,.138,-.017),(.024,.134,-.013),(.027,.123,-.009),
          (.029,.008,0),(.028,0,0)],.0038,9,caps=True)
    rail('Brass',GILT,-.016,.016,.138,-.017,.0057)


def irons(w,d,h):
    # Top and bottom stepped aluminium extrusions, a black seal between.
    for y in [.041,h-.023]:
        pan('Steel',ALU,w,d,[(y+.015,-.002,.033),(y+.012,.006,.04),(y+.01,.011,.042),
           (y+.006,.011,.042),(y+.003,.007,.041),(y-.003,.007,.041),(y-.005,.011,.042),
           (y-.011,.011,.042),(y-.014,.007,.04),(y-.017,-.002,.032)])
    pan('Rubber',BUMP,w,d,[(h+.004,-.018,.018),(h+.004,.004,.038),
          (h+.001,.009,.043),(h-.009,.009,.043),(h-.013,.004,.038)])
    for side in BOTH:
        for end in BOTH:
            x,z=side*(w*.5-.047),end*(d*.5-.048)
            pad('Rubber',BUMP,(x,.019,z),(.115,.038,.118),.021,.006)
            pad('Steel',ALU,(x,.041,z),(.11,.027,.114),.019,.005)
            # Corner cap, rolled edge and the line of the rivets.
            with at(scale=(side,1,end)):
                xx,zz=w*.5,d*.5
                for y,lift,f in ((.073,.085,'Steel'),(h-.054,.085,'Steel')):
                    def corner(u,v):
                        i=round(u*8)
                        a=min(6,max(0,i-1))*Q/6
                        q=[.000,.008,.010,.010,.007,-.002][round(v*5)]
                        r=.031+q
                        return (xx-.031+r*sin(a)-(.046 if i==0 else 0),
                                y+(.5-v)*lift,zz-.031+r*cos(a)-(.046 if i==8 else 0))
                    grid(f,ALU,(8,5),corner)
                    screw(xx-.061,y+.009,zz+.01,.005,False)
                    with at((xx+.01,y+.009,zz-.061),(0,Q,0)): screw(0,0,0,.005,False)
                # Extruded bump strip, wear at the ridge.
                with at((xx-.006,h*.5,zz-.006),(0,Q*.5,0)):
                    press('Rubber',BUMP,O,(.045,h-.097,.022),.009,.005)
                    press('Steel',WASHER,(0,0,.012),(.018,h-.127,.005),.008,.0018)
        with at((side*w*.5,h*(.597 if w<.7 else .688),0),(0,side*Q,0)):
            handle()
        # Upper and lower halves share the hinge axis.
        with at((side*(w*.5-.094),h, -d*.5),(0,pi,0)):
            press('Steel',WASHER,(0,-.047,.009),(.099,.076,.02),.009,.002)
            rail('Steel',ALU,-.052,.052,0,.013,.0068,12)
            for k in BOTH:
                rod('Steel',ALU,(k*.022,0,.013),(k*.049,0,.013),.012,10,True)
                screw(k*.033,-.057,.019)
        with at((side*(w*.5-(.092 if w<.7 else .13)),h,d*.5)):
            press('Steel',WASHER,(0,-.081,.012),(.08,.152,.019),.011,.004)
            press('Steel',ALU,(0,-.08,.022),(.071,.142,.006),.008,.002)
            press('Rubber',BUMP,(0,-.081,.025),(.058,.11,.003),.005,.001)
            for k in BOTH:
                screw(.024*k,-.142,.026)
                press('Steel',WASHER,(.029*k,-.068,.029),(.007,.046,.016),.003,.001)
        # Separate rivets on the handle side and clasp side.
        for end in BOTH:
            with at((0,0,end*d*.5),(0,0 if end>0 else pi,0)):
                for y in [.041,h-.023]:
                    screw(side*(w*.5-.113),y,.009,.004,False)
                    screw(side*.095,y,.009,.004,False)


def paint(w,d,h,color,pattern):
    pan('ToolCoat',color,w,d,[(h,-.007,.026),(h-.019,0,.033),(.063,0,.033),(.033,-.004,.029)])
    pad('Rubber',GUTTER,(0,.039,0),(w-.006,.033,d-.006),.031,.005)
    for side in BOTH:
        with at((0,h*.5,side*d*.5),(0,0 if side>0 else pi,0)):
            gap=.141 if w<.7 else .219
            # Stiffening swages are pressed out of the panel itself.
            for k in BOTH:
                press('ToolCoat',color,(k*gap,0,.002),(.023,h-.133,.018),.0108,.005,n=3)
            if pattern=='power':
                for tilt in BOTH:
                    with at((0,0,.001),(0,0,tilt*.51)):
                        press('ToolCoat',color,O,(.27,.024,.011),.011,.0042)
            elif pattern=='claim':
                for k in BOTH:
                    press('ToolCoat',SUN,(k*.239,0,.004),(.012,h-.128,.011),.003,.002)
                    press('ToolCoat',color,(k*.36,-.04,.001),(.028,h-.23,.025),.013,.009)
            else:
                for j in range(3):
                    press('ToolCoat',color,(0,-.061+.035*j,.002),(.238,.018,.012),.008,.004)
            if pattern!='claim':
                with at((-.079,.036,.013),(0,0,.018)):
                    press('Steel',WASHER,O,(.109,.103,.004),.005,.001)
                    panel('CrateSeal',WHITE,(0,0,.0023),(.106,.101),TR,(4,4))
                    for k in BOTH:
                        for q in BOTH:
                            screw(.047*k,.045*q,.0024,.0027,False)
                # Lot mark on opposite side of the seal.
                with at((.08,-.008,.012),(0,0,-.034)):
                    panel('CrateSeal',WHITE,O,(.092,.045),section(BR,.005,.505,.995,.995),(4,2))
                for k in BOTH:
                    press('ToolCoat',TRIM,(k*.145,.046,.011),(.018,.043,.002),.002,.0007)
        with at((side*w*.5,0,0),(0,side*Q,0)):
            for k in BOTH:
                press('ToolCoat',color,(k*(d*.5-.091),h*.485,.002),(.024,h-.142,.018),.011,.006)
            if pattern=='claim':
                panel('CrateSeal',WHITE,(0,.224,.002),(.188,.18),TR)
            else:
                if pattern=='clinic':
                    for width,height in [(.061,.015),(.015,.061)]:
                        box('ToolCoat',RED,(0,.068,.003),(width,height,.002))
                else:
                    panel('CrateSeal',WHITE,(0,.071,.003),(.096,.046),section(BR,.005,.005,.995,.494),(4,2))


def rim(w,d,h):
    # Dirty felt lining, reinforced at the mouth; open all the way around.
    pan('Rubber',GUTTER,w,d,[(.051,-.021,.021),(h-.034,-.021,.021),
           (h-.006,-.018,.023),(h+.002,-.012,.026),(h+.002,-.002,.029)])
    pad('Rubber',INK,(0,.077,0),(w-.027,.06,d-.027),.023)


def body():
    irons(*TOOLS)
    rim(*TOOLS)
    # Cloth-lined lift-out tray, recessed finger catches, six empty wells.
    pad('Rubber',GUTTER,(0,.204,0),(.539,.048,.374),.017,.006)
    for r in BOTH:
        for i in (-1,0,1):
            x,z=i*.176,r*.088
            pad('Rubber','10131a',(x,.229,z),(.169,.007,.165),.018,.002)
            for k in BOTH:
                press('Rubber','353849',(x,.24,z+k*.071),(.125,.021,.014),.007,.003)
                press('Rubber','40404a',(x+k*.063,.237,z),(.014,.017,.108),.006,.004)
    for x in [-.0875,.0875]:
        pad('Steel',WASHER,(x,.246,0),(.006,.044,.353),.003,.001,n=1)
    pad('Steel',WASHER,(0,.246,0),(.515,.044,.006),.003,.001,n=1)
    for side in BOTH:
        pad('Steel',ALU,(side*.26,.276,0),(.013,.012,.337),.004,.002)
        for k in BOTH:
            press('Steel',WASHER,(side*.260,.241,.108*k),(.011,.059,.016),.003,.002)


def lid(w,d,h,color,claim=False):
    with at((0,0,d*.5+.013)):
        pad('ToolCoat',color,(0,.043,0),(w,.08,d),.036,.011,n=5)
        pan('Steel',ALU,w,d,[(.028,-.008,.024),(.022,.009,.04),(.014,.011,.041),
            (.011,.009,.04),(.006,.011,.041),(.002,.005,.036),(.002,-.009,.023)])
        pad('Rubber',GUTTER,(0,.001,0),(w-.016,.013,d-.018),.032,.004)
        pad('ToolStrap','646475',(0,-.008,0),(w-.048,.007,d-.054),.027,.0024)
        for side in BOTH:
            for end in BOTH:
                xx=side*(w*.5-.042)
                zz=end*(d*.5-.04)
                pad('Rubber',BUMP,(xx,.062,zz),(.108,.067,.108),.026,.008)
                pad('Steel',WASHER,(xx,.091,zz),(.087,.008,.079),.019,.0025)
                with at((xx,.096,zz),(-Q,0,0)):
                    screw(0,0,0,.006)
                with at((xx,.048,end*(d*.5+.014)),(0,0 if end>0 else pi,0)):
                    screw(0,0,0,.005,False)
            with at((side*(w*.5-.094),0,-d*.5),(0,pi,0)):
                rail('Steel',ALU,-.019,.019,0,.013,.011,12)
                press('Steel',ALU,(0,.031,.01),(.042,.062,.015),.006,.003)
                screw(0,.047,.017)
            with at((side*(w*.5-(.13 if claim else .092)),0,d*.5)):
                press('Steel',ALU,(0,.045,.008),(.07,.048,.017),.006,.003)
                press('Steel',WASHER,(0,.047,.018),(.04,.03,.009),.005,.002)
                rail('Steel',ALU,-.021,.021,.044,.024,.008)
                for i in BOTH: screw(.026*i,.055,.0168,.0037)
            a=w*.5-(.119 if claim else .086)
            for k in range(3):
                pad('ToolCoat',color,(side*(a-.033*k),.084,0),
                    (.022,.016,d-.143-.025*k),.011,.004)
            pad('ToolCoat',TRIM,(side*(a+.025),.084,0),(.013,.013,d-.205),.005,.003)
            with at((side*w*.5,.052,0),(0,side*Q,0)):
                press('ToolCoat',TRIM,O,(.168,.025,.004),.004,.001)
                for i in BOTH: screw(i*.073,0,.002,.0036)
        if claim:
            pad('Steel',WASHER,(0,.085,0),(.344,.011,.450),.009,.003)
            for side in BOTH:
                pad('Steel',ALU,(0,.094,side*.214),(.234,.014,.019),.005,.003)
        else:
            # Serial escutcheon 252 x 126 mm, with metal bolts through the
            # four punched eyelets. The enamel insert rotates with its lid.
            pad('Steel',ALU,(0,.085,0),(.277,.012,.151),.014,.003)
            pad('Rubber',BUMP,(0,.092,0),(.26,.004,.134),.007,.0017)
            for side in BOTH:
                for end in BOTH:
                    with at((side*.118,.095,end*.055),(-Q,0,0)):
                        screw(0,0,0,.004)
                for i in range(2):
                    pad('ToolCoat',color,(0,.083,side*(.115+.042*i)),
                        (.292-.049*i,.018,.027),.013,.006)
            with at((0,-.012,0),(Q,0,0)):
                # The two last time stamps match the carbon and switch slip.
                with at((-.113,.003,.004),(0,0,.024)):
                    press('Steel',WASHER,O,(.242,.273,.01),.011,.003)
                    panel('CrateSeal',WHITE,(0,0,.0057),(.231,.252),TL,(6,6))
                    press('Steel',ALU,(0,.135,.008),(.089,.019,.008),.005,.002)
                for i in range(4):
                    press('ToolStrap','3d404c',(.131,.111-.072*i,.004),(.184,.045,.013),.019,.006)
                for i in BOTH:
                    press('ToolStrap','a38353',(.13+.054*i,0,.011),(.026,.292,.007),.004,.002)
                    for k in BOTH: screw(.13+.054*i,k*.134,.016,.005)


def strip(upper):
    # One strip spans both halves. The two UV domains and jagged edges
    # match at the pressure seal even when moved slowly through the break.
    def point(u,v):
        tear=.004*sin(49*v)+.003*sin(18*v)
        y=mix(.076,tear,u) if upper else mix(tear,-.098,u)
        # Conform to both stepped alloy beads. Leave the two torn edges
        # registered, without letting the outer roll pierce the paper.
        drape=min(1.,max(0.,(.051-abs(y+.009))/.013))
        return (.045*(.5-v),y,.0018+.012*drape)
    def ink(u,v):
        x,y,z=point(u,v)
        return (.006+.487*(.076-y)/.174,.503+.118*v)
    grid('CrateSeal',WHITE,(12,28),point,ink)


def deposit():
    irons(*SAFE)
    rim(*SAFE)
    paint(*SAFE,INDIGO,'claim')
    # A second pressure foot, four bronze guides, no solid cube under the tray.
    for side in BOTH:
        for direction in BOTH:
            x,z=side*.375,direction*.258
            rod('Steel',WASHER,(x,.08,z),(x,.547,z),.016,12)
            rod('Brass',GILT,(x,.54,z),(x,.624,z),.0105,12)
        with at((0,.335,.299*side),(0,0 if side>0 else pi,0)):
            press('Steel',ALU,O,(.417,.264,.021),.009,.004)
            for k in BOTH:
                for j in BOTH: screw(.202*k,.122*j,.011,.0041)
    with at((.421,.221,0),(0,Q,0)):
        press('Steel',ALU,O,(.294,.199,.007),.009,.003)
    for side in BOTH:
        with at((side*.066,.588,.31)):
            press('Steel',WASHER,O,(.029,.15,.028),.006,.004)
            press('Rubber',BUMP,(0,0,.014),(.011,.131,.006),.005,.0018)


def catch():
    press('Steel',ALU,(0,0,-.019),(.206,.126,.037),.018,.006)
    press('Rubber',BUMP,O,(.187,.109,.022),.013,.004)
    press('Steel',WASHER,(0,0,.01),(.142,.055,.018),.01,.003)
    press('Rubber',BLACK,(0,0,.02),(.122,.034,.012),.007,.0025)
    for i in BOTH:
        for j in BOTH: screw(.08*i,.041*j,.011,.0045)


def tray():
    pad('Steel',WASHER,(0,-.018,0),(.787,.037,.523),.019,.004)
    for i in BOTH:
        pad('Steel',ALU,(i*.389,.007,0),(.012,.046,.515),.005,.002)
        pad('Steel',ALU,(0,.007,i*.254),(.765,.046,.011),.005,.002)
        pad('Rubber',INK,(i*.127,.006,0),(.009,.02,.495),.004,.002)
    pad('Rubber',INK,(0,.006,0),(.767,.02,.009),.004,.002)


def drawer():
    pad('Rubber','242738',(0,.002,0),(.235,.011,.226),.014,.003)
    pad('ToolStrap','1c1e2a',(0,.011,-.013),(.211,.018,.166),.021,.005)
    for side in BOTH:
        pad('Steel',ALU,(side*.11,.011,0),(.011,.015,.203),.005,.002)
        pad('Rubber','353640',(0,.017,-.013+side*.072),(.17,.011,.015),.006,.003)
        for end in BOTH:
            with at((side*.109,.019,end*.082),(-Q,0,0)): screw(0,0,0,.0034,False)


MODELS={
    'check_case_frame':body, 'check_case_toggle':latch, 'check_case_bail':stirrup,
    'check_case_seal':lambda:strip(True), 'check_case_stub':lambda:strip(False),
    'check_deposit':deposit, 'check_deposit_cover':lambda:lid(*SAFE,INDIGO,True),
    'check_deposit_tray':tray, 'check_deposit_pad':drawer, 'check_deposit_lock':catch,
}
for suffix,pigment in [('registry',INDIGO),('power',SUN),('clinic',BONE)]:
    MODELS['check_case_'+suffix]=lambda c=pigment,s=suffix:paint(*TOOLS,c,s)
    MODELS['check_cover_'+suffix]=lambda c=pigment:lid(*TOOLS,c)

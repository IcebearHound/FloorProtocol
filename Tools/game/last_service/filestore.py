"""Basement HY-07 | Duplex stack, 670 x 2090 mm carriage.
The +Z end faces the clerk's aisle. Only the roller blind and handle
have travel. The 04 aperture contains a second, recessed service window.
"""
from works import *
from observation import steel_seats, ticket, legend

ARCHIVE='ece3cf'
WARM='d8c8ac'
MOCHA='604238'
INKPAD='862719'
FILE='d39d64'
TAPE='e4d3bf'
GREIGE='a59d92'
MARINE='273756'
RUBY='9c281b'
PARCHMENT='eee7d9'
BINDER='b2865f'
WAX='e7b366'
BAKELITE='343341'
EDGES=[0,313,626,941,1254]
ROWS=[0,293,604,916,1254]
LEAVES=[1,81,157,235,313,393,470,549,627,706,785,862,939,1018,1098,1177,1253]


def face_uv(i):
    x=i%4
    y=i//4
    return ((EDGES[x]+3)/1254,(ROWS[y]+3)/1254,(EDGES[x+1]-3)/1254,(ROWS[y+1]-3)/1254)


def spine(i):
    return ((LEAVES[i]+2)/1254,.484,(LEAVES[i+1]-2)/1254,.728)


def row(p,w,side,short=False):
    # Spine by spine; rows of four remain in running order even where
    # a case has been checked out. The lower storeys carry string ties.
    with at(p,(0,side*pi*.5,0)):
        n=3 if short else 12
        first=pick([0,4,8,12])
        dx=(w-.04)/n
        missing=pick((None,None,1,4,7))
        for j in range(n):
            if j==missing: continue
            x=(j-(n-1)*.5)*dx
            h=rand(.249,.279)
            d=rand(.228,.269)
            file=pick((WARM,'d1aa77','d7b07d','c0955e','d0ae84'))
            with at((x,0,0),(0,0,(.078 if j-1==missing else -.095 if j+1==missing else 0.))):
                box('Paper',file,(0,h*.5,d*.5),(dx-.002,h,d))
                box('Paper',PARCHMENT,(0,h-.001,d*.459),(dx-.012,.006,d*.866))
                panel('Folio',WHITE,(0,h*.5,d+.001),(dx-.002,h),spine((first+j)%16))
                if (first+j)%5==2:
                    box('Cotton',TAPE,(0,h*.56,d+.002),(dx-.002,.004,.002))


def carriage():
    for j in [-.707,.707]:
        for side in BOTH:
            x=.21*side
            with at((x,.061,j),(-pi*.5,0,0)):
                rod('Steel',ALLOY,(0,-.031,0),(0,.031,0),.051,11,True)
    box('Steel',IRON,(0,.096,0),(.661,.128,2.063))
    box('Steel',ALLOY,(0,.161,0),(.672,.057,2.091))
    box('Grey',WARM,(0,1.899,0),(.677,.045,2.087))
    for side in BOTH:
        x=.309*side
        for z in [-.989,0.,.99]:
            box('Grey',ARCHIVE,(x,1.033,z),(.049,1.722,.072))
            for j in range(16):
                box('Rubber',BAKELITE,(x+side*.026,.298+j*.097,z),(.003,.028,.01))
        box('Grey',ARCHIVE,(x,.472,0),(.044,.044,2.027))
        box('Grey',GREIGE,(x,1.868,0),(.052,.084,2.058))
        for f in range(5):
            y=.194+f*.327
            box('Grey',ARCHIVE,(x*.484,y,-.352 if f==4 else 0),(.328,.032,1.314 if f==4 else 2.018))
            box('Grey',ARCHIVE,(x,y+.001,0),(.035,.056,2.006))
            row((.026*side,y+.022,-.494),.921,side)
            if f>=3:
                row((.026*side,y+.022,.169),.254,side,True)
                # Opaque side walls of the upper 400 mm viewing recess.
                box('Grey',WARM,(x*.973,y+.168,.657),(.023,.324,.634))
                # Cases slide in from the other end. Shallow blind
                # spines conceal the inspection chamber on both sides.
                with at((x+side*.011,y+.028,.643),(0,side*pi*.5,0)):
                    base=pick([0,4,8])
                    for k in range(8):
                        u=.073*(k-3.5)
                        h=rand(.23,.274)
                        box('Paper',FILE,(u,h*.5,0),(.071,h,.014))
                        panel('Folio',WHITE,(u,h*.5,.008),(.071,h),spine(base+k))
                continue
            row((.026*side,y+.022,.491),.929,side)
        for i in [0,1]:
            z=-.4+i*.96
            with at((x+side*.024,1.207,z),(0,side*pi/2,0)):
                press('Grey',IRON,O,(.164,.141,.021),.011)
                panel('Folio',WHITE,(0,0,.012),(.154,.133),face_uv(12+i))
    box('Steel',GREIGE,(0,1.035,-.371),(.038,1.694,1.276))
    box('Grey',ARCHIVE,(0,1.022,-1.024),(.648,1.741,.042))
    with at((0,1.474,-1.052),(0,pi,0)):
        grille(O,.39,.226,7)
        panel('Folio',WHITE,(0,-.291,.001),(.195,.18),face_uv(13))
    # Front-panel casting, with a real opening behind the sign.
    press('Grey',ARCHIVE,(0,.685,1.015),(.649,1.15,.071),.02)
    box('Grey',WARM,(0,1.784,1.016),(.65,.208,.072))
    for side in BOTH:
        box('Grey',ARCHIVE,(side*.293,1.471,1.013),(.066,.44,.077))
        box('Steel',ALLOY,(side*.273,1.472,1.059),(.027,.447,.023))
        box('Grey',MOCHA,(side*.248,.589,1.058),(.007,.711,.005))
    for y in [1.244,1.694]:
        box('Steel',ALLOY,(0,y,1.058),(.563,.028,.031))
    tag(7,(0,1.807,1.082),.551,.128)
    # Stamped lower recess, circular boss, locking button and crank.
    press('Grey',WARM,(0,.738,1.055),(.473,.91,.033),.023)
    grille((.0,.434,1.076),.306,.157,6)
    for z,r,tone in [(1.081,.212,MOCHA),(1.096,.197,ALLOY),(1.112,.149,IRON),
                     (1.134,.091,SILVER)]:
        rod('Grey',tone,(0,.853,z-.02),(0,.853,z+.007),r,28,True)
    rod('Steel',CHROME,(0,.853,1.125),(0,.853,1.198),.031,12,True)
    for x in [-.182,.182]:
        rod('Grey',BAKELITE,(x,1.116,1.063),(x,1.116,1.099),.033,14,True)
        rod('Oil',RUBY if x<0 else ARCHIVE,(x,1.116,1.098),(x,1.116,1.107),.021,12,True)
    for z in [-.994,.991]:
        box('Rubber',FLEX,(0,.189,z),(.684,.058,.109))
    # Mask the recess on every side except the roll-up reveal.
    box('Grey',WARM,(0,1.478,.314),(.61,.609,.032))
    box('Grey',MOCHA,(0,1.241,.692),(.599,.025,.727))
    box('Grey',ARCHIVE,(0,1.699,.66),(.586,.011,.756))


def crank():
    ring('Rubber',BAKELITE,O,.188,.018,32,7)
    ring('Steel',ALLOY,(0,0,.005),.17,.007,28)
    for i in range(3):
        with at(rot=(0,0,i*tau/3)):
            line('Steel',ALLOY,(0,.023,0),(0,.178,0),.028,.019)
    rod('Grey',IRON,(0,0,-.037),(0,0,.027),.05,12,True)
    rod('Steel',ALLOY,(0,0,.027),(0,0,.034),.034,10,True)
    rod('Steel',ALLOY,(.0,.183,.0),(.0,.183,.105),.012,10)
    rod('Rubber',BAKELITE,(.0,.183,.041),(.0,.183,.126),.024,10,True)
    rod('Oil',RUBY,(.0,.183,.127),(.0,.183,.132),.017,9,True)


def roll():
    # The rolling number panel compresses upwards into its valance.
    for i in range(12):
        y=-.017-i*.035
        box('Grey',WARM,(0,y,0),(.529,.036,.029))
        box('Steel',GREIGE,(0,y-.016,.017),(.507,.002,.006))
    press('Steel',IRON,(0,-.203,.028),(.394,.392,.018),.019)
    box('Steel',IRON,(0,-.416,.01),(.529,.029,.049))


def small_window():
    # Room at a scale of 1 : 7.46. A real corridor behind the filing plate.
    # The glass, visitor and rolling number are attached independently.
    for side in BOTH:
        x=1.783*side
        box('Grey',PARCHMENT,(x,1.58,-2.326),(.16,3.28,5.145))
        box('Grey',PAD,(x*.989,.499,-2.326),(.166,1.062,5.145))
        box('Oil',INDIGO,(x*.97,1.034,-2.326),(.16,.079,5.145))
    box('Grey',PARCHMENT,(0,1.615,-4.91),(3.64,3.26,.177))
    box('Grey',PAD,(0,.48,-4.807),(3.44,.985,.126))
    box('Grey',SILVER,(0,.0,-2.204),(3.68,.086,5.038))
    for i in range(9):
        paving('Grey',BAKELITE,(0,.045,-.41-.5*i),(3.632,.016))
    strip((0,2.997,-1.397),2.01,True,'fff1d8')
    strip((0,2.84,-3.876),1.72,True,'ffe9ce')
    steel_seats((0,.043,-4.456),4)
    legend('cabinet',(0,1.887,-4.771),2.717)
    for side in BOTH:
        x=1.528*side
        for z in [-.827,-1.957,-3.115]:
            rod('Steel',ALLOY,(x,.03,z),(x,2.989,z),.048,8)
    paving('Paper',INDIGO,(0,.049,-2.067),(.32,3.789))
    with at((-.232,.061,-2.453),(0,.215,0)): ticket(O,.237)
    for j in range(4):
        with at((.731,.06,-.111),(0,.281,0)):
            ticket((.0,j*.006,0),.247)
    box('Grey',IRON,(0,3.158,-2.229),(3.51,.091,5.144))


def track():
    for z in [-.707,.707]:
        box('Steel',IRON,(0,.006,z),(1.,.012,.105))
        for k in BOTH:
            box('Steel',CHROME,(0,.016,z+k*.037),(1.,.012,.021))
    for i in [-1,1]:
        box('Steel',ALLOY,(i*.478,.019,0),(.017,.032,1.561))


def bins():
    # Zinc stock rack with a safety toe rail. The open back keeps
    # the sightline through B-07; no new solid over the usable item.
    for x in [-1.053,0.,1.053]:
        for s in BOTH:
            z=.313*s
            box('Grey',INDIGO,(x,1.,z),(.065,1.983,.063))
            box('Steel',ALLOY,(x,.047,z),(.121,.082,.11))
            for i in range(12):
                box('Rubber',FLEX,(x,.198+.138*i,z+.032*s),(.016,.054,.004))
        if x!=0:
            for j in range(3):
                line('Steel',SILVER,(x,.139+.594*j,-.307),(x,.683+.594*j,.307),.022,.016)
    for i in range(5):
        y=.178+i*.432
        box('Steel',ALLOY,(0,y,0),(2.146,.061,.611))
        for s in BOTH:
            box('Oil',DIESEL,(0,y,.313*s),(2.129,.073,.044))
        if i==4: break
        for j in range(4):
            x=(j-1.5)*.519
            with at((x,y+.032,rand(-.019,.019)),(0,rand(-.03,.03),0)):
                if i==2 and j<2:
                    for s in BOTH:
                        rod('Grey',MOCHA,(0,.165,s*.153),(0,.165,s*.177),.159,18,True)
                    for k in range(9):
                        ring('Rubber',PRIMER if j==0 else IRON,(0,.165,-.12+.03*k),.114,.021,14,5)
                    rod('Steel',CHROME,(0,.165,-.201),(0,.165,.201),.036,10,True)
                else:
                    h=.289 if i==0 or j==3 else .191
                    color=pick([BINDER,BLUE_INK,GREIGE,WARM,PRIMER])
                    press('Grey',color,(0,h*.5,0),(.441,h,.498),.013)
                    box('Steel',SILVER,(0,h-.011,.0),(.451,.027,.521))
                    for side in BOTH:
                        with at((0,0,side*.252),(0,0 if side>0 else pi,0)):
                            box('Rubber',FLEX,(.057,h*.54,0),(.142,.047,.011))
                            panel('Folio',WHITE,(-.131,.081,.008),(.098,.104),face_uv((i*4+j)%8))
                            box('Grey',ARCHIVE,(.165,h*.46,.002),(.052,.086,.011))
    for end in BOTH:
        with at((end*1.087,1.711,0),(0,end*pi*.5,0)):
            warning(O,(.617,.171),DIESEL,5)


MODELS={'check_carriage':carriage,'check_crank':crank,'check_roller':roll,
        'check_model_room':small_window,'check_track':track,'check_bins':bins}

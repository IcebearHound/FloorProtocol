"""The station where nobody will hold still long enough for a photograph."""
from fittings import *
from patients import hand
from inspector import grasp

FILMS=[(.504,.004,.746,.496),(.754,.004,.996,.496),
       (.504,.504,.746,.996),(.754,.504,.996,.996)]
SEPIA='ba9570'


def negative(index,w,h,wet=False):
    # Facing +Z; the small punched transport holes follow the curl.
    def point(u,v):
        return ((u-.5)*w,-h*v,.021*sin(u*pi)+.043*sin(v*7.)*v)
    grid('Negative',pick([WHITE,'b0b7c6','c7dfd9']),(8,11),point,FILMS[index])
    for s in BOTH:
        grid('Oil',INK,(1,11),lambda u,v:(s*(w*.5+u*.104*w),-h*v,.043*sin(v*7.)*v),reverse=s<0)
        for j in range(8):
            y=(j+.5)/8
            panel('Paper',SEPIA,(w*.552*s,-h*y,.043*sin(y*7.)*y+.004),(w*.044,h*.044))
    for x in (-.301*w,.301*w):
        box('Steel',STEEL,(x,.029,0),(.036,.148,.044))
    if wet:
        for i in range(4):
            x,y,z=point((i+.5)*.25,.996)
            ball('Oil',STEEL,(x,y,z),(.007,.018,.008),7,4)


def drying():
    # Both sides hold image strips. The dangling negatives in the aisle
    # are silhouettes, not part of the pickup or the safe pool.
    for s in BOTH:
        rod('Steel',STEEL,(s*.586,0,0),(s*.586,2.833,0),.028,8)
        rod('Steel','87846d',(s*.586,.049,-.47),(s*.586,.049,.47),.033,8)
        for q in BOTH:
            with at((s*.586,.062,.423*q),(0,Q,0)):
                rod('Rubber',INK,(0,0,-.026),(0,0,.026),.061,9,True)
    for i in range(3):
        y=2.717-i*.828
        rod('Brass',STEEL,(-.631,y,0),(.631,y,0),.019,9)
        for j in BOTH:
            with at((.28*j,y-.056,0),(rand(-.096,.097),.116*j,rand(-.044,.019))):
                negative((i+(1 if j<0 else 0))%4,.415,.646,True)


def cell():
    paving('Tiles','69574b',(0,0,0),(6.935,4.),steps=(14,7))
    for j in range(12):
        z=(j-5.5)*.33
        box('Steel','45423b',(0,.003,z),(.136,.008,.227))
    for s in BOTH:
        with at((s*3.483,0,0),(0,-s*Q,0)):
            panel('Tiles','a6a7a9',(0,1.838,0),(4.,3.711),steps=(6,6))
            for y in (.199,1.027,2.78,3.066):
                box('Enamel','543839',(0,y,.027),(4.,.133,.058))
            box('Lime','a39b87',(0,.458,.176),(3.968,.911,.358))
            box('Steel','707477',(0,.931,.269),(3.979,.117,.551))
            for j in range(3):
                with at((-1.249+1.22*j,1.029,.295)):
                    # Trays with images almost submerged in developer.
                    box('Enamel',IVORY,O,(1.113,.084,.494))
                    box('Oil','4c3322',(0,.046,.001),(1.039,.022,.427))
                    with at((rand(-.222,.222),.059,0),(-1.58,rand(-.29,.124),0)):
                        panel('Negative','c7a881',O,(.24,.311),pick(FILMS))
                vent((j*1.188-1.24,.642,.375),(.922,.339),'9e6f5a')
            for i in range(9):
                x=rand(-1.817,1.83)
                y=rand(1.07,1.51)
                for k in range(2):
                    box('Enamel',IVORY,(x,y+.019*k,.393),(.019,.009,.018))
            # Service cocks and amber chemical bottles.
            for x in (-1.777,.523,1.746):
                cable('Steel',WHITE,[(x,1.027,.108),(x,1.279,.172),(x,1.226,.323),
                       (x,1.173,.325)],.022,8,smooth=3)
                with at((x,1.182,.134),scale=.251):
                    wheel(RED)
            for j in range(7):
                x=rand(-1.593,1.597)
                with at((x,.983,.056),scale=rand(.638,1.076)):
                    lathe('Oil',pick([INK,'3b281c','563c25']),[(.314,.026,.026),(.263,.027,.027),
                          (.224,.059,.059),(.021,.057,.057),(.004,.043,.043)],8)
                    rod('Paper',IVORY,(0,.084,0),(0,.195,0),.061,8)
                    rod('Rubber',INK,(0,.294,0),(0,.319,0),.033,8,True)
            for i in BOTH:
                x=.989*i
                press('Steel',STEEL,(x,1.921,.097),(1.653,1.353,.107),.072)
                press('Oil',INK,(x,1.926,.153),(1.561,1.292,.055),.067)
                for j in BOTH:
                    panel('Negative','d9e8e5',(x+.383*j,1.921,.193),(.733,1.236),pick(FILMS))
                lampx=x-.85
                box('Steel',STEEL,(lampx,2.434,.128),(.096,.557,.166))
                rod('Beacon',RUBY,(lampx,2.211,.249),(lampx,2.661,.249),.051,9)
        for q in BOTH:
            x=2.363*s
            rod('Steel','5c5955',(x,2.919*q*.04+3.042,-2),(x,2.919*q*.04+3.042,2),.017,7)
        for i in range(8):
            z=(i-3.5)*.494
            with at((2.448*s,2.882,z),(rand(-.083,.161),-s*1.081+rand(-.395,.597),rand(-.058,.06))):
                negative((i+int(s>0))%4,.347,rand(.36,.727))
    box('Lime','645b53',(0,3.718,0),(7.,.211,4.))
    box('Steel',COAL,(0,3.461,-1.891),(6.926,.301,.177))
    for x in (-2.123,2.123):
        lead((x,3.511,-1.939),(x,3.406,2.038),.395,.017)
        rod('Steel',STEEL,(x,3.214,-2.),(x,3.214,2.),.083,7)
    strip((0,3.291,1.473),1.818,True,'ff4528',.221)
    for i in range(6):
        with at((rand(-2.419,2.419),.011+i*.003,rand(-1.792,1.792)),(-Q,rand(0,pi),0)):
            panel('Negative','a4a5a5',O,(.314,.455),pick(FILMS))


def developer():
    # Parked horizontally under the tracks, pointing down onto the tiles.
    with at(rot=(Q,0,0)):
        press('Oil',COAL,(0,0,-.168),(.703,.53,.396),.073)
        studs((0,0,.034),(.597,.461))
        for i in range(7):
            flange((0,0,.046+i*.06),.247-.013*i,STEEL if i%2 else INK,6)
        ball('Lamp','caedda',(0,0,.415),(.137,.137,.03))
        for s in BOTH:
            x=.423*s
            rod('Steel',STEEL,(x,0,-.275),(x,0,.148),.136,13,True)
            rod('Beacon','f9fadc',(x,0,.14),(x,0,.161),.092,11,True)
        for j in range(6):
            rod('Rubber',INK,(.12*j-.3,0,-.237),(.12*j-.3,0,-.771),.023,7)


def ghost():
    # The people in the tray have no skin. Their faces are photographic
    # paper that won't lie flat, held to the skull with negative clips.
    lathe('Rubber',INK,[(1.987,.089,.124),(1.891,.164,.141), (1.79,.154,.141),
                        (1.59,.114,.136),(1.493,.296,.161),(.992,.22,.157),
                        (.357,.175,.171),(.14,.217,.211),(-.06,.151,.149)],18)
    with at((0,1.985,.155),(-.022,.141,.071)):
        negative(1,.288,.422)
    for s in BOTH:
        cable('Oil',BLACK,[(s*.219,1.471,.013),(s*.431,1.412,.066),(s*.515,1.547,.347),
                            (s*.433,1.643,.582),(s*.313,1.58,.747)],
              [.099,.071,.061,.047,.043],9,smooth=3)
        with at((s*.314,1.58,.731),(-1.561,-s*.506,s*1.376),1.13):
            hand(s,'reach','615954')
        for j in range(7):
            x=s*rand(.011,.221)
            cable('Hair',INK,[(x,1.43,-.057),(x+.052,.997,.124),(x+.163*s,.539,.077),
                              (rand(.17,.39)*s,-.026,.366)],[.026,.038,.029,.003],5,smooth=2)
    for j in range(5):
        with at((0,1.437-.194*j,.197),(rand(-.411,0),.06,rand(-.573,.483))):
            negative(pick([0,1,2]),.139,.21)


def halo():
    with at(rot=(-Q,0,0)):
        ring('Lamp','ffe6a0',O,1.,.011,74,6)
        for s in BOTH:
            for i in range(4):
                a=s*Q+i*pi/4
                ring('Dial',IVORY,O,.933,.008,14,4,(a+.052,a+.37))
        for j in range(24):
            with at(rot=(0,0,j*tau/24)):
                panel('Dial','92d4cd',(0,.856,.007),(.016,.109 if j%3==0 else .037))


def proof():
    # The developed faces abruptly fill the screen on contact, split down
    # a ragged strip of emulsion. Two wet hands force their way through.
    for s in BOTH:
        def strip(u,v):
            tear=.049+.022*cos(v*7.3)+.008*sin(v*55.)+.014*sin(v*19.)
            x=s*mix(tear,.337,u)+.073*(v-.5)
            y=.411-v*.822
            z=.074*(1.-u)**3+.032*sin(v*6.)+.009*sin(u*14.)*(1.-u)
            return (x,y,z)
        grid('Negative','faffde',(14,39),strip,section(FILMS[1],.5,.02,.5+s*.5,.98),reverse=s<0)
        cable('Paper','c2bfb9',[strip(.001,i/64) for i in range(65)],.0029,5)
        grid('Oil',INK,(1,16),lambda u,v:(s*(.337+.063*u)+.073*(v-.5),.411-v*.822,.032*sin(v*6.)),reverse=s<0)
        for i in range(16):
            x,y,z=strip(1,(i+.5)/16)
            panel('Paper','c3c6ae',(x+.03*s,y,z+.008),(.019,.028))
        with at((-.026*s,.147*s,.073),(-.343,.061*s,1.186*s),(.627*s,.718,.631)):
            grasp()
        cable('Skin','857965',[(-.044*s,.165*s,-.129),(-.026*s,.156*s,.038),
                               (.023*s,.119*s,.098)],[.041,.029,.023],11,smooth=2,caps=True)
    panel('Oil',BLACK,(0,0,-.036),(.267,.818))


MODELS={'proof':proof,'drying':drying,'darkroom':cell,'enlarger':developer,'emulsion':ghost,'halo':halo}

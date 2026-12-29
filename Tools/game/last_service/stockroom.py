"""Unclaimed property. Luggage on conveyors, a counting cage, a porter."""
from fittings import *
from patients import mask, hand, belts, wheels

OXBLOOD = '853029'
LEATHERS = [WHITE,'756553','c68b63','c9b59b','b8a795','b28674','625252','a39e8b']
HANDLE = '462a1f'


def seal(p, w=.129, skew=.137, tied=True):
    with at(p,(.061,-.082,skew)):
        if rand(0,1)<.27:
            panel('Plaster','d8c699',(0,-w*.5,.006),(w*.85,w))
            panel('Paper','663626',(0,-w*.288,.009),(w*.73,w*.044))
        else:
            panel('Parcel',pick(['e6d8b8','fbddb5','cab996']),(0,-w*.5,.006),(w*.88,w))
        if tied:
            ring('Brass',WHITE,(0,-.011,.009),.009,.0025,7,4)
            cable('Oil',HANDLE,[(0,-.01,.01),(.019,.046,-.006),(.005,.074,-.028)],.003,5)


def suitcase(p, w, h, d, color=None, hero=False):
    color = color or pick(LEATHERS)
    with at(p):
        press('Suitcase',color,O,(w,h,d),min(w,h)*.126,.023,3)
        with at((0,0,d*.166)):
            # Leather band running around all four edges.
            press('Oil',HANDLE,O,(w+.007,h+.007,.024),min(w,h)*.115,.004,2)
        for s in BOTH:
            box('Oil',HANDLE,(s*w*.337,0,0),(.053,h+.013,d+.011))
            box('Brass',IVORY,(s*w*.337,h*.16,d*.5+.014),(.059,.076,.021))
            if hero:
                box('Oil',INK,(s*w*.337,h*.162,d*.5+.027),(.033,.043,.009))
                for t in BOTH:
                    with at((s*(w*.5-.052),t*(h*.5-.044),d*.5-.013),(0,0,.692*s*t)):
                        press('Brass',STEEL,O,(.055,.083,.043),.024)
                rod('Brass',WHITE,(s*.101,h*.49,0),(s*.101,h*.5+.044,0),.019,6)
                box('Brass',WHITE,(s*w*.336,h*.5+.011,d*.17),(.061,.014,.082))
        cable('Oil',HANDLE,[(-.103,h*.5,0),(-.097,h*.5+.066,0),(.097,h*.5+.066,0),(.103,h*.5,0)],
              .018,6,smooth=2 if hero else 1)
        if hero or rand(0,1)>.6:
            seal((w*.047,h*.24,d*.5+.018),min(.196,h*.473),rand(-.43,.493),hero)


def umbrella(p,color=INK,lean=.0):
    with at(p,(0,.172,lean)):
        rod('Steel',WHITE,O,(0,.971,0),.007,6)
        lathe('Veil' if color==INK else 'Silk',WHITE,
              [(.727,.09,.09),(.496,.045,.045),(.439,.042,.042),(.196,.028,.028),
               (.097,.012,.012)],20,pleat=lambda a,v:(.007*sin(7*a),.041*sin(7*a)*(1-v),.007*sin(7*a)))
        rod('Oil',HANDLE,(0,.444,0),(0,.481,0),.057,12)
        ring('Brass',WHITE,(.054,.958,0),.054,.013,12,5,(0,pi))


def conveyor(w,d):
    press('Enamel',WHITE,(0,.181,0),(w,.223,d),.037)
    for s in BOTH:
        box('Steel',WHITE,(0,.245,d*.489*s),(w,.083,.034))
        warning((0,.157,d*.5*s+.007),(w-.052,.063),GILT,round(w*6))
        box('Rubber',INK,(s*(w*.5-.166),.062,0),(.187,.124,d-.214))
    n=round(w/.117)
    for i in range(n):
        x=w*((i+.5)/n-.5)
        rod('Steel','8e897b',(x,.302,-d*.488),(x,.302,d*.488),w*.48/n,7,True)


def barrier(wide):
    # Unit width/depth. The authority's rectangular rack footprint scales
    # each assembly in X and Z without squashing its height or placement.
    w,d = (3.4,1.8) if wide else (2.7,1.5)
    with at(scale=(1./w,1.,1./d)):
        conveyor(w,d)
        for side in BOTH:
            with at(rot=(0,Q*(1-side),0)):
                n=4 if wide else 3
                for i in range(n):
                    x = (w-.088)*((i+.5)/n-.5)
                    y = .357
                    k = (2,3,2,4)[i] if side>0 else (1,2,3,1)[i]
                    for layer in range(k):
                        h=rand(.328,.48)
                        u=(w-.129)/n*rand(.795,.982)
                        z=rand(.199,.261)*d
                        with at((x,y+h*.5,z),(0,rand(-.153,.166),rand(-.061,.052))):
                            suitcase(O,u,h,d*rand(.316,.391),hero=layer==k-1 and side>0)
                        y+=h+.046
        with at((w*.309,1.037,-.097),(.174,.12,-.113)):
            umbrella(O)
            umbrella((.112,0,0),RED,.171)
        with at((-w*.361,1.201,.018),(.35,.61,.331)):
            suitcase(O,.562,.387,.284,'967e62',True)


def tag():
    # The only brass claim check. The little receipts are unlit paper.
    press('Beacon','ffbd3c',O,(.446,.681,.043),.079,.009,4)
    press('Oil',HANDLE,(0,0,.019),(.394,.609,.017),.05)
    panel('Parcel',WHITE,(0,.018,.032),(.362,.373))
    for s in BOTH:
        rod('Beacon','ffca62',(.159*s,-.236,.036),(.171*s,-.236,.043),.011,7)
        cable('Brass',WHITE,[(s*.146,.291,.034),(s*.084,.354,.032),
              (0,.375,.021)],.012,7,smooth=2)
    ring('Brass',WHITE,(0,.451,0),.101,.018,23)
    ring('Beacon','ffdc89',(0,.451,.011),.096,.007,23)
    for j in range(9):
        panel('Beacon','fed57e',((j-4)*.027,-.24,.033),(.013 if j%3 else .022,.073))


def porter():
    # A hunched bearer, with a porter's brass cap and a muzzle sewn shut.
    # Its load is laced directly to the coat. Caster legs fold inwards.
    with at((0,0,-.093),(.146,-.045,-.086)):
        for i in range(4):
            with at((-.078+(i%2)*.09,.673+i*.447,-.477),(0,.181*sin(i*3.4),-.1+i*.07)):
                suitcase(O,1.123-i*.031,.413,.57,pick(LEATHERS),True)
        lathe('Veil','afa6a6',[(1.726,.159,.192),(1.591,.363,.247),(1.404,.383,.24),
              (1.239,.271,.234),(.966,.24,.237),(.7,.339,.21),(.431,.391,.283),
              (.236,.511,.309)],39,pleat=lambda a,v:(.031*sin(17*a+v),v**3*.091*sin(a*7),.024*sin(a*17)))
        for j in range(3):
            belts((0,.98+j*.144,0),.305+j*.03,.064,.252,HANDLE)
        for s in BOTH:
            cable('Oil',HANDLE,[(s*.35,.571,-.692),(s*.437,2.176,-.768),
                    (s*.429,2.266,-.379),(s*.221,1.571,.189),
                    (-s*.218,.86,.241),(-s*.319,.591,-.311)],.039,9,smooth=2)
            for i in range(6):
                x=s*(.454+i*.047)
                cable('Oil',HANDLE,[(s*.3,1.644,-.336),(x,1.253,-.381),
                    (x*1.11,.971-i*.085,.281),(s*.166,.767-i*.051,.261)],
                    [.027,.016,.014,.012],6,smooth=3)
        with at((.041,1.724,.244),(.081,.137,.21)):
            mask('mourner',.358,.457)
            lathe('Veil',WHITE,[(.286,.061,.071),(.274,.277,.241),
                  (.173,.25,.204),(.147,.213,.162)],24)
            ball('Oil',INK,(0,.155,.128),(.242,.025,.148),21,6)
            ball('Brass',WHITE,(0,.212,.211),(.066,.056,.024),11,7)
            for s in BOTH:
                for i in range(3):
                    x=s*(.108+i*.054)
                    cable('Oil',HANDLE,[(x,.173,.066),(x*1.21,.04,.019),
                          (x*1.418,-.243-i*.054,.086)],.004,6)
                    seal((x*1.418,-.243-i*.054,.085),.094,.119*s)
        for s in BOTH:
            for i in range(3):
                start=(s*.234,1.49-i*.319,.047)
                elbow=(s*(.951-i*.088),1.597-i*.227,-.079+i*.289)
                wrist=(s*(.732-i*.113),.489+i*.292,.578+i*.137)
                cable('Veil',WHITE,[start,(s*.426,1.513-i*.311,.131),elbow],
                      [.16,.121,.047],11,smooth=2)
                cable('Oil',HANDLE,[elbow,(s*.814,1.179-i*.095,.427+i*.161),wrist],
                      [.063,.061,.038],10,smooth=3)
                for j in (0,1):
                    t=.679+j*.106
                    mid=V((s*.426,1.513-i*.311,.131)).lerp(V(elbow),t)
                    axis=V(elbow)-V((s*.426,1.513-i*.311,.131))
                    with at(mid,Y.rotation_difference(axis.normalized()).to_matrix()):
                        r=.091-j*.012
                        lathe('Suitcase','95775f',[(.021,r,r),(-.019,r,r)],12)
                        ball('Brass',STEEL,(0,0,r),.014,6,4)
                ball('Brass',STEEL,elbow,.074,9,5)
                with at(wrist,(-.287,s*.622,s*.35),1.12):
                    hand(s,'grip','99765a')
                    belts((0,.047,0),.069,.052,.065)
                seal((wrist[0],wrist[1]+.019,wrist[2]+.046),.15,-s*.31)
            for i in range(8):
                a = s*(.077+i*.061)
                y = 1.446-.089*sin(i*1.17)-.146*(i%2)
                cable('Oil',HANDLE,[(s*.235,1.644,.131),(a,y,.36)],.004,5)
                seal((a,y,.361),rand(.111,.179),rand(-.32,.32))
    for s in BOTH:
        cable('Steel',STEEL,[(s*.237,.707,-.183),(s*.546,.671,-.524),
              (s*.477,.176,-.251)],.028,8)
        wheels(s*.477,.104,-.251)


def cabinets():
    # Four-metre shelving bay along X, front +Z.
    box('Enamel',STEEL,(0,2.66,-.738),(4.,5.32,.111))
    for i in range(6):
        x = (i-2.5)*.662
        for j in range(8):
            y=.315+j*.574
            out = rand(0,.236) if rand(0,1)<.115 else -.133
            box('Suitcase',pick(LEATHERS),(x,y,out-.346),(.644,.55,.661))
            if out>.01:
                box('Rubber',INK,(x,y+.251,out-.288),(.589,.047,.47))
                for k in range(3):
                    box('Paper',pick(['c2a064','aba08a','9f522d']),
                        (x+rand(-.092,.094),y+.208+k*.017,out-.238),(.339,.13,.062))
            box('Brass',WHITE,(x,y+.082,out),(.317,.129,.042))
            panel('Parcel',IVORY,(x,y+.082,out+.022),(.263,.086),section(BL,0,.286,1.,.45))
            cable('Oil',INK,[(x-.086,y-.076,out-.02),(x-.086,y-.113,out+.051),
                        (x+.086,y-.113,out+.051),(x+.086,y-.076,out-.02)],.014,5)
        if i%2:
            box('Steel',STEEL,(x+.323,2.468,-.091),(.052,4.952,.211))
        suitcase((x,4.928,-.311),.617,.457,.63)
    for j in range(5):
        box('Brass','b3aea4',(0,j*1.148+.024,-.061),(4.,.061,.177))


def ledger():
    # A parcel cage and mantel-sized pigeon holes.
    box('Lime','9c826b',(0,2.401,-1.011),(4.,4.862,.092))
    box('Chipped','8e8678',(0,.566,-.211),(3.99,1.14,.45))
    box('Suitcase','846858',(0,1.153,-.19),(4.,.123,.677))
    for j in range(6):
        y=1.296+j*.437
        box('Steel','756656',(0,y,-.671),(4.,.044,.531))
        for i in range(8):
            with at(((i-3.5)*.5,y+.177,-.667),(rand(-.038,.049),0,rand(-.081,.08))):
                box('Suitcase',pick(LEATHERS),O,(.443,.311,.42))
                panel('Parcel','a7997f',(0,0,.213),(.153,.154))
    for i in range(23):
        x=1.91*(i/11-1.)
        bottom=1.175 if abs(x)>.691 else 1.88
        rod('Brass','a69e89',(x,bottom,0),(x,3.487,0),.014,6)
    for y in (1.888,3.5):
        box('Steel',STEEL,(0,y,0),(4.,.047,.049))
    grille((0,4.147,-.37),3.978,1.263)
    for side in BOTH:
        umbrella((side*1.591,.016,.147),RED if side==1 else INK,-.26*side)
        umbrella((side*1.832,.023,.164),INK,.127*side)
    suitcase((1.176,1.395,-.054),.647,.35,.443,hero=True)


def bunch():
    for i in range(23):
        z=rand(-1.571,1.571)
        x=rand(-1.207,1.141)
        y=rand(.39,1.967)
        cable('Oil',HANDLE,[(x,0,z),(x,-y*.731,z-.006),(x+.046,-y,z+.016)],.0036,5)
        with at((x+.045,-y,z+.013),(rand(-.411,.161),rand(-1.332,1.362),rand(-.262,.319))):
            seal(O,rand(.149,.267),.062,False)


MODELS={'claim':porter,'ticket':tag,'belt':lambda:barrier(False),'freight':lambda:barrier(True),
        'pigeon':cabinets,'cage':ledger,'bunch':bunch}

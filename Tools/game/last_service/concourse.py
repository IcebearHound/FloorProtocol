"""Heavy plant, parcel vault, civil defence gates and the 7th reception apron."""
from fittings import *
from patients import gurney
from stockroom import suitcase


def way_out():
    # A sideways bend, not a glowing rectangle. There is a visible second
    # pool of cold light behind the gate even with the grille shut.
    paving('Scale','b6c3be',(0,-.006,-1.91),(2.33,4.119),steps=(8,11))
    box('Tiles','688789',(0,1.53,-3.61),(2.673,3.052,.15))
    box('Enamel',WHITE,(0,2.568,-1.947),(2.491,.151,3.711))
    for s in BOTH:
        box('Chipped',WHITE,(s*1.171,1.241,-1.869),(.117,2.572,3.742))
        box('Steel',STEEL,(s*1.127,1.292,.042),(.162,2.584,.271))
        box('Enamel',WHITE,(s*1.073,1.266,.14),(.108,2.509,.121))
        box('Lamp','68cee8',(s*1.038,1.257,.206),(.046,2.49,.039))
        box('Brass',STEEL,(s*1.152,.325,.239),(.062,.654,.056))
        rod('Steel',STEEL,(s*1.016,.814,-.12),(s*1.016,.814,-3.63),.027,7)
        with at((s*1.011,1.892,-1.116),(0,-s*Q,0)):
            grille(O,.657,.536,7)
        box('Dial',BLUE,(s*.7,.004,-1.821),(.036,.009,3.674))
        for i in range(3):
            with at((s*.171,.009,-1.189-i*.531),(0,-s*.6,0)):
                box('Dial','7ee9e4',O,(.436,.007,.06))
    press('Steel',WHITE,(0,2.642,.022),(2.417,.528,.269),.061)
    box('Lamp',BLUE,(0,2.442,.186),(2.092,.053,.057))
    warning((0,2.551,.194),(1.989,.069),MINT,17)
    strip((0,2.361,-1.499),1.671,True,'62dfef')
    vent((0,1.581,-3.503),(1.747,1.347),'97a39c')
    for s in BOTH:
        with at((s*.39,1.683,-3.291),(0,0,s*.41)):
            box('Dial',MINT,O,(.559,.084,.041))


def barricade():
    for s in BOTH:
        with at((0,0,s*.034),(0,0,.704*s)):
            box('Rubber',INK,O,(.107,2.836,.043))
            with at((0,0,.031),(0,0,Q)):
                warning(O,(2.782,.097),RUBY,26)
    press('Enamel',WHITE,(0,0,.119),(.391,.315,.06),.056)
    ring('Beacon','f64125',(0,0,.166),.109,.021)
    box('Beacon','f64125',(0,0,.166),(.189,.029,.041))


def furnace_bay():
    # Exposed central grating spans a real drop to the incandescent channel.
    box('Furnace','b02206',(0,-1.699,0),(11.11,.133,3.981))
    for i in range(10):
        x=(i-4.5)*.663
        box('Steel','72554e',(x,-.197,0),(.123,.28,4.))
        if i%3:
            rod('Oil','491e15',(x,-.869,-1.988),(x,-.869,1.994),.147,8)
    for i in range(23):
        z=(i-11)*.173
        box('Steel','a79a82',(0,-.046,z),(2.343,.083,.112))
    for s in BOTH:
        for i in range(2):
            paving('Scale','cbb99b',(s*2.382,.001,(i-.5)*1.994),(2.293,1.978),steps=(8,6))
        box('Steel','af9982',(s*1.201,-.024,0),(.127,.074,4.))
        box('Oil','8d411e',(s*3.468,.006,0),(.132,.022,4.))
        for k in range(3):
            z=1.326*(k-1)
            box('Enamel',WHITE,(s*3.646,.517,z),(.129,1.209,.12))
        for y in (.499,1.076):
            rod('Steel','c47041',(s*3.644,y,-2.),(s*3.644,y,2.),.038,8)
        with at((s*4.23,0,0),(0,-Q*s,0)):
            box('Lime','844e38',(0,3.717,-1.428),(4.,9.313,.27))
            box('Scale','6a5044',(0,4.225,-.921),(3.961,6.127,.441))
            for i in range(4):
                x=(i-1.5)*.908
                z=-.377 if i%2 else -.212
                radius=.327 if i==1 else .224
                rod('Steel',('bb6a36','7e4a38','ba7657','985233')[i],(x,-.681,z),(x,7.471,z),radius,14)
                for y in (1.26,4.71):
                    with at((x,y,z),(Q,0,0)):
                        flange(O,radius*1.274,n=6)
            box('Enamel',WHITE,(0,2.736,.023),(2.412,1.218,.257))
            vent((0,2.744,.188),(2.261,1.041),'c89665',True)
            box('Steel',STEEL,(1.938,3.281,.129),(.126,8.116,.211))
            line('Steel','b59978',(-1.877,3.961,.231),(1.83,6.291,.231),.206)
            warning((0,2.199,.228),(2.41,.117),ORANGE,21)
            box('Enamel',WHITE,(0,6.451,.242),(4.,.311,.372))
            for i in range(6):
                x=-1.111+i*.198
                rod('Steel',STEEL,(x,.929,.344),(x,1.832,.344),.028,6)
                ring('Brass',WHITE,(x,1.764,.343),.11,.016,10,5)
        raceway((s*1.674,6.483,0),4.)
        rod('Steel','774536',(s*2.752,5.967,-2.),(s*2.752,5.967,2.),.369,13)
    box('Lime','633c32',(0,7.77,0),(10.891,.247,4.))
    box('Enamel',WHITE,(0,6.993,-1.781),(9.772,.337,.251))
    for i in range(5):
        lead((-3.843,6.439,-1.71),(3.86,6.287,-1.666),rand(.82,1.98),.016+i*.004)
    strip((0,6.194,0),2.472,True,'ff7835',1.372)


def refuge():
    # Origin at the middle of the physics pillar; +X points towards safety.
    box('Steel','ac8878',(0,1.8,0),(.717,3.603,2.512))
    for s in BOTH:
        for a in BOTH:
            box('Enamel',WHITE,(s*.302,1.861,a*1.177),(.144,3.723,.161))
        with at((0,0,s*1.261),(0,0 if s==1 else pi,0)):
            vent((0,2.169,.012),(.606,1.32),'bf835f')
            warning((0,.566,.007),(.631,.114),ORANGE)
            press('Oil',INK,(0,1.533,.073),(.539,.351,.102),.038)
            studs((0,1.532,.129),(.448,.273))
            for j in range(4):
                box('Steel','957a5f',(0,2.374+j*.139,.039),(.557,.063,.067))
            for side in BOTH:
                box('Steel',STEEL,(side*.293,1.937,.049),(.038,3.167,.067))
                for k in range(6):
                    rod('Brass',WHITE,(side*.29,.337+k*.579,.066),(side*.29,.337+k*.579,.098),.019,6,True)
            for j in range(3):
                rod('Steel','a48263',((j-1)*.157,.031,.009),((j-1)*.157,1.37,.009),.051,9)
        box('Steel',STEEL,(0,3.782,s*.885),(.57,.247,.511))
        rod('Steel',STEEL,(0,3.891,s*.882),(0,6.941,s*.882),.192,11)
    # Stiffeners on the hot face; a shallow manifold faces the recess.
    with at((-.372,0,0),(0,-Q,0)):
        panel('Scale','9e6547',(0,1.777,.001),(2.161,3.507))
        for side in BOTH:
            line('Steel','a67954',(-1.062,1.726,.017),(1.067,1.726+side*1.606,.017),.082,.036)
            box('Steel','c59473',(side*1.031,1.76,.024),(.077,3.428,.079))
            studs((0,1.733+side*.73,.067),(2.068,1.241),.019)
    with at((.383,0,0),(0,Q,0)):
        box('Steel','ab9581',(0,1.663,-.028),(2.183,2.793,.061))
        for side in BOTH:
            vent((side*.644,1.618,.066),(.806,1.466),'9ebbc1')
    # A blue cage lantern and a complete perimeter inlay on the deck.
    box('Enamel',WHITE,(1.354,3.31,0),(2.428,.154,2.429))
    for s in BOTH:
        box('Beacon','56c9fc',(1.465,3.191,s*1.19),(2.267,.059,.058))
        box('Beacon','48c6e8',(1.35,.031,s*1.369),(2.282,.014,.071))
    for x in (.431,2.421):
        box('Beacon','48c6e8',(x,.032,0),(.053,.014,2.677))
    box('Enamel',WHITE,(1.333,2.49,-.97),(1.337,.781,.156))
    box('Beacon','65def0',(1.333,2.181,-.881),(1.041,.031,.011))
    for y in (.31,.91,1.52,2.23):
        box('Lamp','4ddcfe',(.402,y,0),(.036,.387,.056))


def foundry_end():
    box('Scale','814331',(0,5.487,-.559),(12.,5.017,.484))
    for s in BOTH:
        for i in range(3):
            x=(1.637+i*.957)*s
            box('Steel','7f5346',(x,1.67,-.146),(.923,3.281,.284))
            vent((x,1.893,.061),(.744,1.945),'906454',True)
    box('Enamel',WHITE,(0,3.022,-.021),(9.934,.363,.308))


def archive():
    box('Enamel',WHITE,(0,-.07,0),(9.,.126,4.))
    for i in range(9):
        x=(i-4)*.851
        for j in range(4):
            paving('Grey',pick(['956d50','a37551','9d775a']),(x,0,j-1.5),(.843,.994),steps=(3,3))
    for s in BOTH:
        for x in (.77,2.416,3.541):
            box('Brass','987258',(s*x,.002,0),(.037,.011,4.))
        box('Enamel',WHITE,(s*3.847,2.715,-1.97),(.299,5.641,.125))
        box('Brass','b1997c',(s*3.667,2.16,-1.963),(.061,4.33,.087))
        for z in (-1.314,1.314):
            box('Dial','f0b55d',(s*3.699,.144,z),(.021,.027,.497))
        lead((s*3.601,4.696,-1.947),(s*.293,4.83,-1.946),1.204,.016)
        line('Steel',STEEL,(s*3.331,4.58,-1.931),(s*1.236,5.752,-1.931),.116)
        box('Lime','5a4e3f',(s*4.113,5.287,0),(.05,1.382,4.))
        raceway((s*1.036,4.851,0),4.)
        rod('Brass',IVORY,(s*2.23,5.23,-2.),(s*2.23,5.23,2.),.117,9)
    box('Enamel','a68b72',(0,5.989,0),(9.,.167,4.))
    box('Enamel',WHITE,(0,5.621,-1.941),(8.,.257,.133))
    rod('Oil',INK,(0,4.223,0),(0,5.917,0),.018,7)
    lathe('Chipped',WHITE,[(4.237,.12,.12),(4.013,.144,.144),(3.82,.38,.38),(3.713,.513,.513)],24)
    ball('Lamp','ffb764',(0,3.803,0),(.131,.217,.131),14,8)


def archive_end():
    for s in BOTH:
        box('Lime','806751',(s*2.892,2.922,-.169),(3.574,5.989,.331))
        vent((s*2.41,3.72,.046),(2.068,1.33))
        for i in range(3):
            suitcase((s*(1.749+i*.791),.258,.371),.736,.512,.553)
        box('Chipped',WHITE,(s*2.88,2.242,.066),(3.378,.571,.123))
    box('Enamel',WHITE,(0,4.441,-.171),(2.288,3.191,.249))


def return_car():
    for s in BOTH:
        box('Grey','a5b0a8',(s*1.809,1.547,-.074),(1.382,3.103,.129))
        vent((s*1.702,.812,.041),(.713,.957))
        panel('Breath','b8d8ca',(s*1.716,1.914,.012),(.735,.986))
    box('Enamel',WHITE,(0,2.951,-.078),(2.392,.428,.136))


def rear():
    box('Chipped','929c91',(0,1.871,-.143),(9.021,5.882,.261))
    for i in range(3):
        grille(((i-1)*2.12,1.589,.053),1.891,2.212,24)
    for s in BOTH:
        box('Steel',STEEL,(s*1.065,1.434,.023),(.113,3.198,.058))
    warning((0,1.19,.09),(4.741,.16),ORANGE,36)


MODELS={'exit':way_out,'barricade':barricade,'foundry':furnace_bay,
        'shelter':refuge,'furnace_end':foundry_end,'archive':archive,
        'archive_end':archive_end,'car_end':return_car,'rear':rear}

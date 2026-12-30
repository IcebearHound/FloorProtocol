"""B1 visitor rooms. Public and staff furniture never occupies the same side of a slot."""
from place import *
from plates import safety
from checkpoint import talk
from observation import ticket


def crest(d):
    # Bronze work backed by a fluted granite reveal, separate from the two pressure pockets.
    with at((42,0,39)):
        box('Alloy','342f33',(0,1.667,.173),(3.443,3.334,.117))
        for j in range(19):
            x=(j-9)*.177
            box('Veneer','e2ba82',(x,1.72,.248),(.137,3.135,.071))
            panel('Brass','b78b54',(x-.073,1.71,.281),(.008,3.087))
        box('Alloy',NEAR,(0,.119,.235),(3.443,.231,.18))
        box('Brass',COPPER,(0,1.893,.334),(2.31,1.551,.148))
        panel('AtrSeal',WHITE,(0,1.893,.411),(2.282,1.522),(.002,.002,.998,.998))
        ring('Brass','cc9a57',(-.007,2.183,.422),.396,.011,42,7)
        for side in BOTH:
            x=side*1.414
            box('Alloy','252738',(x,1.84,.303),(.128,1.481,.207))
            box('Dial','ffddb1',(x,1.906,.398),(.075,1.218,.052))
            for y in [1.249,2.566]:box('Brass','c3955f',(x,y,.402),(.117,.114,.115))
        d.lamp((0,2.738,.948),'ffde9c',.922,2.82,'work')
        d.solid((0,1.57,.248),(3.458,3.151,.454),'wall')
        # Large octagonal stone inlay, not arrows on every surface.
    with at((42,0,43.216)):
        for i in range(8):
            with at(rot=(0,tau*i/8,0)):
                for radius,width,mat,col in [(1.719,.019,'Brass','b08b52'),(1.619,.097,'Terrazzo','463b40'),
                                           (1.509,.019,'Brass','9b6c38')]:
                    paving(mat,col,(0,.009,radius),(2*radius*(sqrt(2)-1),width))


def arrivals(d):
    crest(d)
    # Waiting belts mark two short private approaches. Leave a full stretcher-width
    # route behind the line even when four players are consulting a receipt.
    for x in (35.544,48.463):
        strip_metal(d,x,41.585,2.768,Q)
    for x in (33,51):queue(d,x,39,1,'875440')
    for x in (38,46):
        ribbon([(x-.821,39.78),(x-.821,43.34),(x+.821,43.34),(x+.821,39.78)],
               '31456f' if x==38 else '8c3f2b',.057)
        for z in (41.48,42.141):arrow(x,z,pi if x==38 else 0,'3c5371' if x==38 else '964431')
    # Dark inset mat and ribbed brass transition to the car.
    with at((42,0,46.735)):
        strip('Rubber','303342',0,0,4.589,1.981,.009)
        halo('Steel','b7ad9f',4.61,2.01,.038,.057,.012)
        for i in range(44):strip('Alloy','454450',0,(i-21.5)*.041,4.451,.009,.012)
    pair('←来访登记','寄存处→',42,44.812,w=2.071,back2='B1 核验交档',back1='正门电梯')
    put(d,'bench',32.632,47.332,pi)
    put(d,'bench',35.243,47.332,pi)
    put(d,'urn',30.917,47.282,0)
    put(d,'bin',36.894,47.224)
    put(d,'bench',51.843,47.339,pi)
    put(d,'urn',53.598,47.282)
    board((33.829,1.99,47.872),pi)
    placard(2,(36.142,1.941,47.875),.867,pi)
    # South return: original elevator interface, purpose-built as-built indicator, power cradle.
    terminal(d,'exit',44.527,48,pi,h=1.372)
    terminal(d,'charge',38.168,48,pi)
    station(3,(37.451,1.329,47.813),.25,pi)
    put(d,'check_cutaway',47.595,47.814,pi,1.568,label='junction_chart')
    sign('B1 核验交档',(46.035,2.628,46.639),-Q,width=1.934)
    sign('来访核验',(46.191,2.628,46.639),Q,width=1.934)
    d.flag('asbuilt',(47.783,1.559,47.734),pi)
    put(d,'camera',45.313,47.56,pi,2.617)
    put(d,'camera',30.145,40.116,Q,2.709)
    put(d,'print_0',51.656,47.866,pi,1.996,.941,label='night_photo')
    put(d,'countdown',30.173,42.048,Q,2.251,label='closing_bell')
    d.flag('roster',(30.129,1.82,40.891),Q)
    # A night bell, the original recorder, and a ticket issuer on three different datums.
    put(d,'check_issuer',30.682,42.284,Q)
    put(d,'bin',30.562,42.991)
    put(d,'urn',53.431,39.739)
    placard(3,(53.861,1.926,41.551),.814,-Q)
    inspection(d,2,53.994,46.806,-Q)
    d.flag('arrival',(42,0,45.928))
    d.flag('clerk', (33.,0.,37.891),0)
    d.flag('incoming',(38.,0.,34.5))
    d.flag('outgoing',(46.,0.,34.5),pi)


def glass_lock(d,r):
    x=r.x
    s=1 if x<42 else -1
    # Stainless kick plates, a return air bed and side tie-bars in the chamber.
    with at((x,0,34.5),(0,0 if s>0 else pi,0)):
        for side in BOTH:
            for y in [.618,.969]:
                rod('Steel','cdcac8',(1.751*side,y,-3.15),(1.751*side,y,3.15),.029,9,True)
                for v in (-3.04,0.,3.04):
                    rod('Alloy',GREY,(1.736*side,y,v),(1.91*side,y,v),.026,7,True)
            d.solid((1.811*side,.63,0),(.148,.859,6.21),'rail')
            for v in [-2.796,-1.381,0,1.381,2.796]:
                strip('Rubber','161d29',1.36*side,v,.319,1.152,.006)
                for j in range(12):strip('Alloy','56585e',1.36*side,v-.481+j*.087,.293,.03,.008)
            strip('Powder','e6b158',side*1.085,0,.046,7.117,.008)
            box('Alloy','626c75',(1.665*side,3.222,0),(.423,.312,7.4))
            box('Dial','d1e0eb',(1.682*side,3.062,0),(.077,.024,6.364))
        for side in BOTH:
            with at((0,.011,3.117*side),(-Q,0,0)): warning(O,(2.16,.148),'eeb24b',13)
        halo('Powder','c4cbd7',1.524,2.093,.019,.036,.012)
        for j in BOTH:arrow(0,2.25*j,pi,'d1d3da',.431)
        station(4,(1.816,1.482,3.607),.326,-Q)
        put(d,'camera',-1.709,3.531,pi,2.456)
        d.flag('pad_'+('in' if s>0 else 'out'),O)


def wicket_back(d,r):
    x=r.x
    counter=r.title
    win=next(g for g in r.apertures if g.kind=='wicket')
    w=win.w
    with at((x,0,r.b)):
        for s in BOTH:
            box('Powder','3c404d',(s*(w/2-.134),.493,-.396),(.19,.99,.59))
        box('Veneer','c6b49a',(0,.872,-.597),(w,.048,.608))
        box('Alloy','6a6c73',(0,.836,-.855),(w,.054,.034))
        for side in BOTH:
            rod('Lamp','ffecc6',(side*.311,2.476,-.122),(side*(w/2-.16),2.476,-.122),.021,8)
        d.solid((0,.451,-.591),(w,.909,.62),'counter')
        put(d,'check_seat',-.147,-1.533,rand(-.378,.327))
        put(d,'lamp',-1.362,-.633,.361,.896)
        put(d,'binders',1.578,-.649,pi,.897)
        put(d,'phone',1.032,-.659,pi+.27,.896)
        d.lamp((-1.35,1.354,-.642),'ffcd78',.598,2.297,'work')
        folder(3,(.287,.899,-.684),pi-.14,w=.248)
        if counter=='07 问询登记':
            d.flag('registration',(0,1.099,-.076))
            d.target('reception',(0,1.324,.266),(1.864,.728,.364),'07 问询登记 · 核验证件')
            # The carriage passes under the hatch; keep the speaking disc 31 cm above it.
            for s in BOTH:
                box('Steel',BRIGHT,(s*.31,1.081,.026),(.033,.102,.647))
                paving('Rubber',NEAR,(s*.221,1.046,.036),(.039,.712))
            box('Steel',GREY,(0,1.249,.082),(.674,.073,.538))
            panel('Dial','ffe8c8',(0,1.245,.354),(.522,.012))
            box('Rubber','171c25',(0,.748,.336),(.451,.085,.125))
            panel('Steel',BRIGHT,(0,.741,.404),(.268,.028))
            put(d,'check_tray',0,.051,0,1.084,label='registration_tray')
            put(d,'check_receipt',0,.409,0,.733,label='registration_receipt')
            folder(1,(-1.057,1.027,.219),-.119)
            pen((-.849,1.033,.215),-.216)
            cassette(d,0,1.167,1.026,.242,-.137)
            with at((.736,1.026,.219)):
                # Spun brass shell with an independently sprung cap.
                rod('Rubber',NEAR,O,(0,.018,0),.095,24,True)
                rod('Brass',COPPER,(0,.018,0),(0,.028,0),.084,24,True)
                ball('Brass','bf9652',(0,.042,0),(.079,.061,.079),24)
                d.flag('bell_pin',O)
            box('Alloy',NEAR,(-1.521,1.878,.052),(.742,.466,.143))
            panel('AtrCall',WHITE,(-1.521,1.878,.126),(.691,.417),service(7))
            put(d,'channel_0',-.622,-.743,pi-.219,.897,.746)
            station(4,(1.602,1.477,.021),.287)
        elif counter=='原始回执':
            put(d,'blotter',.984,.191,0,1.026,scale=.887)
            folder(3,(0,1.069,.108),.055)
            d.flag('deposit_slip',(.09,1.12,.143))
            put(d,'tray',-.789,-.651,pi,.896)
        elif counter=='03 封存':
            put(d,'blotter',.094,.193,0,1.063)
            d.target('archive',(0,1.138,.259),(.78,.253,.632),'出楼档案 · 按住 E 封存')
            d.flag('seal',(0,1.11,.251))
            put(d,'check_die',-.68,.189,.019,1.131)
        elif counter=='02 复核':
            # A fold-down shelf in front of the 930 mm transfer slot.
            for u in BOTH:
                x=.457*u
                box('Alloy',NEAR,(x,.865,.341),(.052,.338,.084))
                rod('Steel',GREY,(x,.731,.34),(x,1.039,.647),.017,8)
                box('Steel','adb4ba',(x,1.072,.398),(.039,.08,.645))
            press('Steel',GREY,(0,1.064,.395),(.961,.058,.676),.016,.008)
            paving('Rubber','1a2134',(0,1.094,.398),(.868,.608))
            d.solid((0,.949,.536),(.943,.264,.386),'tray')
            safety('转运原件',(-1.064,.701,.312),.641)
            stamp((1.048,1.026,.233))
            put(d,'tray',-.834,-.646,pi,.898)
            d.flag('manifest',(0,1.113,.398))
        elif counter=='04 存根':
            # Pale slats descend just below the speaking grille. The under-slot is dark
            # until the return queue opens, when the fourth shutter becomes a landmark.
            d.piece('atrium_blind',(0,2.536,-.21),label='blind_04')
            with at((0,2.52,-.267)):
                box('Alloy',NEAR,O,(w,.196,.267))
                for u in BOTH:
                    box('Alloy','5b5d64',(u*(w/2-.063),-.7,.042),(.104,1.439,.139))
            with at((.772,1.187,.282),(-.234,0,0)):
                box('Alloy','422a2a',O,(.539,.287,.044))
                panel('AtrPublic',WHITE,(0,0,.024),(.517,.273),service(8))
            d.flag('cancelled',(0,1.052,.205))
        else:
            d.flag('comparison',(0,0,0))
            folder(0,(0,1.068,.141),-.044)
            stamp((1.068,1.027,.232))
            put(d,'tray',-.834,-.646,pi,.898)
        for j in (-1,1):
            panel('Steel',BRIGHT,(j*(w*.5-.155),.521,.338),(.063,.478))
            for i in range(5):panel('Alloy','4c505a',(j*(w*.5-.155),.416+i*.056,.34),(.046,.026))
    if r.d<6:
        filing(d,r.l+.881,r.t+.419,1,0,'drawers')
        put(d,'stacks',r.r-.873,r.t+.382)
        put(d,'clock',r.l+.986,r.t+.161,y=1.943)
        if counter in ('03 封存','01 收件'):put(d,'cart',r.l+.53,r.t+2.178,Q)
    elif counter=='07 问询登记':
        desk(d,32.511,34.471,-Q,'dispatch')
        filing(d,34.412,30.521,2,0,'drawers')
        put(d,'print_2',30.14,35.719,Q,2.015)
        issued(d,0,30.747,36.356,Q)
        put(d,'clock',33.199,30.129,y=2.213)
        board((34.476,2.042,30.146))
        put(d,'cart',34.78,31.952,-.197)
    else:
        filing(d,49.851,30.414,2)
        desk(d,50.623,34.611,Q,'watch')
        put(d,'cart',53.438,36.345,-Q)
        put(d,'bin',48.435,37.611)
        placard(3,(53.848,2.059,32.751),.713,-Q)


def transfer(d):
    # Operator sees both pressure lamps simultaneously, no thoroughfare.
    with at((42,0,36.337)):
        alcove(d,0,0,w=2.247,depth=1.134,metal=True)
        for s in BOTH:
            put(d,'monitor',s*.549,.035,pi-s*.11,.824)
            put(d,'check_seat',s*.556,-1.015,.12*s)
            station(8,(s*.826,1.891,2.512),.394,pi)
        put(d,'lamp',.011,.211,pi,.823,.894)
        station(4,(0,1.689,2.509),.436,pi)
        box('Steel',GREY,(0,1.093,2.491),(2.49,.247,.172))
        for i in range(11):
            u=(i-5)*.196
            panel('Dial','e9a546' if i%5==0 else '28272c',(u,1.076,2.402),(.11,.059))
        board((0,2.512,2.483),pi,0)
    box('Alloy','343b4c',(42,3.222,34.5),(.296,.264,8.739))
    put(d,'cart',43.411,31.837,-Q)
    inspection(d,1,43.348,30,0)


def island(d):
    """A staffed lantern, not an object in an open plane. Doors on the north return,
    uninterrupted visitor aisle to the south; book room and two full sightlines inside."""
    a=2.858
    width=2*a*(sqrt(2)-1)
    x=42.;z=23.641
    with at((x,0,z)):
        for i in range(8):
            with at(rot=(0,i*pi*.25,0)):
                # The rim follows the true miter; bevelled tiers cast a shadow line
                # above the clerestory and hide the ends of the mechanical louvres.
                for y,r,h,col in [(.038,a+.21,.049,'3a3131'),(2.531,a+.066,.117,'20293b'),
                     (2.631,a+.16,.069,'c59c55'),(2.828,a+.115,.319,'283247'),
                     (3.015,a+.191,.048,'bd9052'),(3.158,a+.251,.223,'352e2d'),
                     (3.292,a+.291,.177,'1e202c')]:
                    if y<.12 and i==4:continue
                    # Trapezoidal fascia from the exterior arris to its inner reveal.
                    for face in BOTH:
                        rad=r if face>0 else a-.181
                        w=2*rad*(sqrt(2)-1)
                        grid('Brass' if h<.085 else 'Alloy',col,(1,1),
                           lambda u,v:(face*(u-.5)*w,y+(.5-v)*h,rad))
                        sy=face
                        grid('Alloy',col,(1,1),lambda u,v:(
                            (u-.5)*2*(a-.181+(r-a+.181)*v)*(sqrt(2)-1),
                            y+sy*h*.5,a-.181+(r-a+.181)*v),reverse=sy<0)
                for j in range(13):
                    panel('Steel','8e8173',((j-6)*width/13,2.831,a+.118),(.024,.202))
                if i in (0,2,6):
                    sign('八角观察厅',(0,2.83,a+.125),width=1.535,deep=True)
                if i==4: # Staff passage faces the review window, not either public airlock.
                    for s in BOTH:
                        with at((s*(width*.5-.24),0,a)):
                            pane(.445,.241,2.49,0,'263246')
                            d.solid((0,1.274,0),(.43,2.55,.153),'glass')
                    sign('工作人员通道',(0,2.833,a+.127),width=1.418)
                else:
                    with at((0,0,a)):
                        box('Alloy',NEAR,(0,.438,0),(width,.874,.192))
                        panel('Veneer','c8a17f',(0,.447,.103),(width-.153,.593))
                        for j in range(-4,5):
                            panel('Brass','7e5a37',(.234*j,.432,.108),(.012,.553))
                        pane(width,.94,2.494,0 if i%2==0 else 2,'232f49')
                        box('Alloy',NEAR,(0,2.18,0),(width,.04,.11))
                        box('Terrazzo','c9bba7',(0,.887,-.124),(width+.032,.087,.708))
                        panel('Brass','986633',(0,.881,.233),(width,.027))
                        box('Dial','ffc580',(0,2.462,.071),(width-.146,.027,.044))
                        d.solid((0,1.269,-.044),(width,2.538,.399),'glass')
                        if i==6:
                            station(4,(0,1.648,.021),.332)
                        if i==0:
                            box('Alloy',NEAR,(0,1.437,.077),(.847,.926,.228))
                            terminal(d,'facility_hub',0,.048)
                        elif i==1:put(d,'binders',0,-.247,pi,.936)
                        elif i==5:put(d,'tray',.513,-.229,pi,.936)
                # Shared corner mullion, downstand and cap bolts.
                box('Alloy','242533',(width*.5,1.353,a),(.112,2.693,.119))
                rod('Brass','a68357',(width*.5+.021,.099,a+.067),(width*.5+.021,2.54,a+.067),.016,7)
                if i in (1,3,5,7):
                    put(d,'camera',0,a+.104,y=2.288,scale=.869)
                if i%2==1:
                    # The head of every camera is connected to its own tape bank,
                    # visible above the mullion even from a standing visitor's eye.
                    with at((0,2.035,a-.327),(-.114,0,0)):
                        box('Alloy',NEAR,O,(.624,.45,.44))
                        panel('AtrFeed',WHITE,(0,.021,.222),(.491,.345),screen([0,3,4,6][i//2]))
                        panel('Dial','ba281f',(.231,-.185,.222),(.036,.017))
                        box('Steel','4c5261',(0,.352,0),(.074,.308,.071))
                if i in (0,4):d.lamp((0,2.349,a+.438),'fed7a0',.517,2.574,'work')
        # Two half-width desks, a cable race and back-to-back monitors.
        for s in BOTH:
            with at((1.648*s,0,0),(0,-s*Q,0)):
                alcove(d,0,0,w=1.689,h=.807,depth=1.045)
                put(d,'monitor',.071,-.108,.096,.81)
                put(d,'check_seat',-.106,.792,pi+.136*s,label='watch_chair' if s>0 else '')
                put(d,'phone',.587,.184,.026,.811)
                put(d,'cup',-.522,-.093,0,.812)
        d.lamp((0,2.459,0),'ffe2ac',1.678,4.389,'work')
        put(d,'light_brass',0,0,y=H)
        # Ring illuminator and pressed aluminium eight sided ceiling.
        with at((0,3.029,0),(Q,0,0)):
            ring('Brass','ae804f',O,1.569,.08,8,7)
            ring('Dial','ffe1a7',(0,0,.057),1.573,.035,8,7)
        for i in range(8):
            with at(rot=(0,i*pi*.25,0)):
                for radius,ink,width in [(3.29,'503739',.039),(3.415,'ae724e',.116),(3.546,'725342',.025)]:
                    strip('Terrazzo',ink,0,radius,2*radius*(sqrt(2)-1),width,.009)
        d.flag('island',O)


def waiting(d):
    island(d)
    # Octagon is south of the review window. Standing eye to its north edge has 2.78 m.
    for x in [31.117,52.928]:
        turn=Q if x<42 else -Q
        put(d,'bench',x,21.633,turn)
        put(d,'bench',x,24.411,turn)
        put(d,'urn',x,26.354)
        put(d,'bin',x,19.668)
    put(d,'print_1',53.873,22.477,-Q,1.991,.983)
    board((31.879,1.929,18.138))
    pair('←交档大厅','员工通道→',36.628,27.735,w=1.916)
    pair('←交档大厅','员工通道→',47.61,27.735,w=1.916)
    placard(2,(30.122,1.886,22.431),.821,Q)
    put(d,'clock',42,18.172,0,2.94,.832)
    terminal(d,'rescue',36.46,18,0)
    d.flag('release',(34.21,0,19.217))
    ribbon([(38,29.347),(38,28.51),(30,28.51),(23.576,28.51)],'3b4d6f',.069)
    ribbon([(46,29.373),(46,28.732),(59.776,28.732)],'9e7037',.069)
    record_case(d,'oct_roll',26.948,29.879,pi)
    put(d,'hydrant',28.041,27.114)
    put(d,'camera',24.955,29.874,pi,2.643)
    put(d,'camera',56,27.123,0,2.677)


def queue_room(d):
    for i,x in enumerate((3.,9.,15.,21.)):
        queue(d,x,27.,1,'8c5a49' if i else '514348')
        if i:strip_metal(d,x-3.,29.128,2.224,Q)
        if i!=3:put(d,'bench',x,32.284,pi)
        else:
            # Four real drawers. Staff have the file bank; visitors have the index.
            with at((x,0,32.12),(0,pi,0)):
                put(d,'check_index',0,0,label='comparison')
                for k in range(4):
                    put(d,'check_drawer',(k-1.5)*.597,.032,y=.258+.291*(3-k),label='index_%s'%k)
                d.solid((0,.659,-.268),(2.467,1.319,.754),'index')
                d.flag('drawers',O)
    put(d,'urn',.712,32.434)
    put(d,'bin',22.894,32.41)
    put(d,'camera',.147,29.327,Q,2.621)
    put(d,'camera',23.883,31.097,-Q,2.74)
    placard(1,(18.019,1.968,27.129),.974)
    placard(3,(12.054,1.947,27.13),.872)
    placard(2,(6.032,1.95,27.13),.879)
    board((14.658,2.037,32.851),pi)
    put(d,'print_2',20.938,32.856,pi,2.34,.858)
    put(d,'print_1',3.313,32.856,pi,1.958)
    put(d,'clock',8.969,32.853,pi,2.34)
    # A ticket slides out of the iron wall at the far end of the dead queue.
    put(d,'check_issuer',.613,30.336,Q)
    d.flag('return_queue',(22.972,0,29.131),-Q)


def locker_room(d):
    filing(d,56.796,39.633,3,0,'deposit')
    filing(d,59.438,43.783,3,-Q,'deposit')
    filing(d,56.718,47.444,3,pi,'deposit')
    box('Alloy',NEAR,(56.47,2.469,39.224),(1.074,.619,.161))
    panel('AtrPublic',WHITE,(56.47,2.469,39.31),(1.042,.604),service(6))
    put(d,'camera',59.815,40.319,-Q,2.51)
    alcove(d,56.372,42.181,w=2.481,h=.708,depth=1.189)
    folder(1,(55.625,.709,42.477),.131)
    put(d,'lamp',57.257,41.932,-.115,.709,.867)
    d.flag('deposit',(56.427,.712,42.271))
    safety('原物寄存',(56.427,.543,42.576),.697)
    box('Veneer','975c40',(56.427,.547,42.528),(.754,.283,.061))
    for s in BOTH:box('Alloy',NEAR,(56.427+s*.257,.596,42.489),(.051,.23,.044))
    # The discrepancy meter can be collected on arrival, before the first strange landing.
    d.flag('emf',(57.199,.711,42.487),-.154)
    d.target('emf',(57.186,.87,42.498),(.48,.316,.388),'领取感应仪 · Z 扫描附近异常')
    d.lamp((57.187,1.037,42.213),'ffda93',.529,2.147,'work')
    d.flag('claim',(56.456,.018,44.066))

"""B1 administration: security controls the cross passage, not the public lobby."""
from place import *
from plates import safety, rect
from hall import (arrivals, glass_lock, wicket_back, transfer, waiting, queue_room, locker_room)


def deliveries(d):
    filing(d,18.334,.705,4,0,'check_bins')
    for x in (14.28,21.664):
        alcove(d,x,4.378,Q,3.912,.86,1.176,True)
        for j in range(3):
            with at((x,.863,3.422+j*.823),(0,rand(-.24,.24),0)):
                w=rand(.5,.762)
                box('Paper','c49c6d',(0,.179,0),(w,.359,.528))
                box('Paper','d8b17e',(0,.345,0),(w+.02,.062,.535))
                for s in BOTH:box('Cotton','cfbb89',(s*.117,.187,0),(.032,.381,.548))
                folder(2,(0,.385,0),.126)
    put(d,'cart',15.341,6.807,-Q-.074)
    put(d,'cart',20.971,7.475,.096)
    put(d,'bin',23.377,7.557)
    board((12.13,1.86,4.1),Q)
    put(d,'clock',23.852,1.952,-Q,2.166)
    placard(3,(22.08,1.972,8.862),.73,pi)


def store(d):
    # Only the drive handles face the aisle. Each carriage moves on the same plinth
    # as the rails. The middle six are the ones referred to by the sequence recorder.
    for side in BOTH:
        for i in range(5):
            x=5.177+side*2.652
            z=13.982+.842*i+(.277 if i>=3 else 0)
            turn=-side*Q
            k=(2*(i-1)+(0 if side<0 else 1)) if 1<=i<=3 else (6+(0 if i==0 else 2)+(0 if side<0 else 1))
            put(d,'check_carriage',x,z,turn,label='roller_%d'%k)
            with at((x,0,z),(0,turn,0)):
                put(d,'check_crank',0,1.18,y=.853,label='crank_%d'%k)
                put(d,'check_roller',0,1.039,y=1.684,label='blind_%d'%k)
        put(d,'check_track',5.177+side*2.652,15.931,-side*Q,scale=(5.792,1.,1.))
        filing(d,5.194+side*4.663,15.83,4,-side*Q)
    alcove(d,2.123,18.755,pi,1.429,.853,.691,True)
    put(d,'tray',2.511,18.76,pi-.092,.854)
    terminal(d,'facility_dense',7.879,19.5,pi)
    cassette(d,2,1.834,.856,18.642,pi-.123)
    d.flag('dense',(5.175,0,15.82))
    for z in [14.411,16.04,17.76]:
        d.lamp((5.147,2.391,z),'ffe4c0',.716,3.249,'work')


def records(d,r):
    t=r.title
    if t=='卷宗分拣': deliveries(d)
    elif t=='档案后廊':
        put(d,'hydrant',11.755,9.222)
        put(d,'camera',.158,10.623,Q,2.612)
        pendant('柜后内廊',22.5,10.973,pi,w=1.782)
    elif t=='密集档案库':store(d)
    elif t=='授权档案室':
        filing(d,10.904,14.214,3,Q)
        filing(d,16.046,15.716,4,-Q)
        shelter(d,'archive',11.342,18.653,pi)
        issued(d,2,11.244,16.71,Q)
        inspection(d,5,14.929,12)
        board((14.88,1.97,19.376),pi)
    elif t=='调卷室':
        desk(d,17.562,14.701,Q,'records')
        put(d,'drawers',20.521,15.481,-Q)
        put(d,'stacks',20.526,17.147,-Q)
        placard(1,(16.625,1.864,17.53),.827,Q)
    elif t=='移交':
        put(d,'check_bulkhead',21.165,15.44,Q,2.412)
        put(d,'cart',23.436,15.014,-Q)
        pendant('交接窗',22.5,17.938,w=1.346)
    elif t=='柜后内廊':
        put(d,'hydrant',1.416,19.667)
        put(d,'camera',.179,21.649,Q,2.528)
        put(d,'camera',23.817,20.342,-Q,2.648)
        put(d,'clock',16.393,19.678,0,2.051)
        board((6.425,1.959,22.381),pi)
        pendant('柜后内廊',20.069,21,Q,w=1.726,back='移交')
    elif r.symbol=='counter': wicket_back(d,r)
    elif t=='交档厅':queue_room(d)


def security(d):
    # Free sight line from the rear entry all the way to the night video bank.
    z=.414
    for n,x in enumerate((33.36,34.234,35.108,35.982,36.856,37.73,38.604)):
        box('Alloy','202435',(x,1.77,z),(.873,1.717,.502))
        for i in range(2):
            y=1.374+i*.749
            box('Oil','111728',(x,y,z+.263),(.741,.607,.042))
            ch=((0,1,-1,8,2,6,5),(-1,7,3,4,-1,8,-1))[i][n]
            if ch>=0:panel('AtrFeed','cedcf0',(x,y,z+.291),(.71,.548),screen(ch))
            panel('Dial','dc5726',(x-.302,y-.251,z+.298),(.016,.013))
    alcove(d,36.021,2.042,w=5.611,h=.901,depth=1.136,metal=True)
    for i in range(3):
        x=34.137+i*1.857
        put(d,'check_seat',x,3.113,pi+rand(-.293,.159))
        if i!=1:put(d,'channel_0' if i==0 else 'channel_7',x,1.883,0,.904)
        put(d,'phone' if i%2 else 'binders',x-.551,1.839,0,.906)
    put(d,'cup',35.511,2.343,y=.903)
    put(d,'lamp',38.491,1.934,y=.903)
    terminal(d,'security',36.014,1.719,h=1.269)
    d.flag('monitor',(36.014,1.428,2.183))
    d.lamp((36.114,2.056,1.138),'97c6ef',1.076,3.482,'work')
    terminal(d,'radio',30.,4.17,Q)
    put(d,'check_recordings',30.193,2.593,Q,1.655)
    issued(d,1,41.255,5.872,-Q)
    filing(d,41.222,2.394,2,-Q,'locker')
    put(d,'bin',30.617,5.173)
    desk(d,31.533,6.843,Q,'watch')
    put(d,'check_settee',38.961,8.26,pi)
    board((40.258,1.894,.126))
    put(d,'clock',36.13,.157,0,2.981)
    board((31.762,1.917,8.872),pi)
    put(d,'camera',41.765,7.314,-Q,2.711)
    d.flag('security_guard',(35.026,0,4.331),pi)


def relay_room(d,r):
    if r.title=='内线机房':
        desk(d,61.355,2.468,Q,'dispatch')
        alcove(d,65.007,3.611,-Q,1.934,.812,1.204,True)
        put(d,'check_teleprinter',65.007,3.611,-Q,.814,size=False)
        with at((65.007,.814,3.611),(0,-Q,0)):
            put(d,'check_platen',0,-.162,y=.318)
        put(d,'check_seat',63.946,3.673,Q+.25)
        put(d,'stacks',65.569,6.781,-Q)
        put(d,'cart',60.607,6.38,Q)
        put(d,'clock',63.661,.12,y=2.141)
        board((64.322,1.861,.122))
        terminal(d,'relay_office',62.032,0)
        return
    for i in BOTH:
        # Segmented service cabinets with patch and relay faces. Both runs open
        # toward the centre so a technician never stands in a stair doorway.
        for j in range(2):
            x=r.x+(r.w*.5-.417)*i
            z=r.t+2.141+j*2.864
            put(d,'check_relay',x,z,-i*Q,scale=(.951,.956,.976),size=(2.688,2.78,.523))
            with at((x,0,z),(0,-i*Q,0)):
                for m in range(4):
                    rod('Powder','6e3932' if m==2 else '3d455b',(-.272+.108*m,2.4,0),(-.272+.108*m,H,0),.033,7)
        box('Alloy','292e35',(r.x+(r.w*.5-.463)*i,3.096,r.z),(.616,.221,r.d-.212))
    station(7 if r.title=='门禁机房' else 4,(r.x,1.72,r.t+.12),.526)
    put(d,'check_bulkhead',r.x,r.t+.122,y=2.478)
    put(d,'extinguisher',r.l+.65,r.b-.732)


def guard(d,r):
    t=r.title
    if t=='安保值守室':security(d)
    elif t in ('内线机房','通信配线','门禁机房'):relay_room(d,r)
    elif t in ('员工盥洗','卫生间'):toilets(d,r)
    elif t=='值守后廊':
        put(d,'hydrant',31.029,9.192)
        put(d,'camera',39.17,9.146,y=2.516)
        pair('←货梯','主梯→',42,10.452,w=1.751)
        put(d,'clock',46.845,11.813,pi,2.026)
    elif t=='身份待核验室':
        put(d,'check_patient_bed',31.93,13.874,Q,label='isolation_cot')
        put(d,'check_quilt',31.93,13.874,Q)
        put(d,'camera',30.173,16.874,Q,2.714)
        put(d,'double',31.044,16.708,Q)
        put(d,'drawers',36.712,12.746)
        put(d,'bench',36.457,17.467,pi)
        put(d,'bin',37.997,16.737)
        d.flag('holding',(34.16,0,14.965))
    elif t=='收容复核':
        desk(d,41.681,16.734,pi,'camera')
        put(d,'check_seat',39.604,14.26,Q-.33)
        put(d,'drawers',39.753,12.642)
        put(d,'cart',44.064,13.34,-.431)
        put(d,'clock',44.873,16.598,-Q,2.786,.715)
        station(4,(41.882,1.557,17.894),.337,pi)
        put(d,'camera',44.856,17.397,-Q,2.474)
    elif t=='问询室':
        alcove(d,47.686,15.1,Q,2.038,.787,1.162,True)
        put(d,'check_seat',46.565,15.186,Q+.155)
        put(d,'check_seat',48.947,15.047,-Q)
        put(d,'phone',47.619,14.414,Q,.787)
        folder(0,(47.946,.788,15.285),Q+.048)
        pen((47.866,.798,15.452),Q)
        put(d,'drawers',50.408,13.337,-Q)
        issued(d,8,49.922,17.417,pi)
        put(d,'camera',50.832,16.824,-Q,2.561)
        put(d,'check_bulkhead',47.794,12.174,y=2.934)
        station(4,(45.149,1.592,15.159),.253,Q)
    elif t=='门禁':
        put(d,'camera',51.195,15.369,Q,2.672)
        station(4,(53.843,1.558,15.245),.351,-Q)
        ribbon([(52.5,12.581),(52.5,17.465)],'9f7e4e',.133)
        # A pair of optical beams announce the old low-clearance rule.
        with at((52.5,0,15.)):
            d.flag('gate',O)
            for s in BOTH:
                x=1.296*s
                box('Powder','aa322b',(x,1.247,0),(.131,2.494,.258))
                box('Steel','514c4d',(x,.281,0),(.168,.562,.284))
                box('Rubber','1b1719',(x-.067*s,1.458,0),(.022,1.614,.113))
                for z in BOTH:
                    box('Dial','f43718',(x,1.495,.131*z),(.05,1.756,.013))
                for i in range(7):
                    y=.84+.21*i
                    rod('Alloy','171720',(x-.082*s,y,0),(x-.113*s,y,0),.039,10,True)
                    rod('Dial','f85928',(x-.112*s,y,0),(x-.117*s,y,0),.016,8,True)
                d.solid((x,1.257,0),(.22,2.514,.263),'jamb')
            box('Powder','9e352c',(0,2.503,0),(2.723,.216,.267))
            box('Dial','ffbca6',(0,2.389,0),(2.298,.034,.031))
            for angle in (0,pi):
                with at(rot=(0,angle,0)):safety('低姿通行',(0,2.619,.151),1.143)
            d.lamp((0,2.118,0),'ff5632',.812,2.481,'sensor')


def circular(index,p,w,turn=0,tilt=0,bound=False):
    # Printed on the same 07 October stock as the teleprinter order.
    uv=rect(index,[0,517,1022,1536],[0,512,1024],8)
    with at(p,(0,turn,tilt)):
        if bound:
            box('Veneer','472a20',(0,0,-.012),(w+.042,w+.042,.043))
            panel('AtrMemo',WHITE,(0,0,.011),(w,w),uv)
            return
        box('Paper','b9a077',(0,0,0),(w*.993,w*.992,.004))
        grid('AtrMemo',WHITE,(13,8),lambda u,v:((u-.5)*w,(.5-v)*w,.003+
              v*v*(.011+.005*sin(7*u)+.003*sin(16*u+5*v))),uv)
        for s in BOTH:
            rod('Steel',GREY,(s*w*.464,w*.459,.003),(s*w*.464,w*.459,.012),.006,8,True)


def tape_unit():
    # A recorder in the low shelf. Socket, cable bundle and coax all end at
    # real points. V-031 is missing from the stack and still running in the deck.
    with at((63.656,0,26.317),(0,pi,0)):
        box('Veneer','693a29',(0,.398,0),(1.257,.033,.546))
        with at((-.117,.415,.048)):
            for s in BOTH:
                box('Rubber',NEAR,(s*.207,.011,0),(.083,.022,.312))
            press('Alloy','242434',(0,.094,0),(.594,.146,.339),.012,.003,2)
            press('Steel','807771',(0,.1,.161),(.593,.126,.023),.01,.002,2)
            box('Rubber',NEAR,(-.117,.119,.175),(.31,.052,.015))
            panel('Alloy','575361',(-.117,.119,.183),(.29,.041))
            panel('Rubber','0a0a17',(.153,.119,.174),(.161,.048))
            # 23:01 – one minute after the listed close of transmission.
            for x,glyph in zip([.109,.132,.168,.191],['abdeg','abcdg','abcdef','bc']):
                for part,y in zip('agd',[.132,.119,.106]):
                    if part in glyph:panel('Dial','ffd48a',(x,y,.175),(.011,.002))
                for part,u,v in [('b',1,1),('c',1,-1),('e',-1,-1),('f',-1,1)]:
                    if part in glyph:panel('Dial','ffd48a',(x+u*.006,.119+.006*v,.175),(.002,.01))
            for v in BOTH:panel('Dial','ffd48a',(.15,.119+v*.006,.175),(.003,.003))
            for j in range(8):
                key=(.265-.039*j,.064,.174)
                box('Powder','8b341c' if j==1 else '2b2838',key,(.034,.024,.015))
            panel('Beacon','fc5324',(-.236,.065,.174),(.012,.009))
            for j in range(14):panel('Rubber',NEAR,(-.032-.011*j,.059,.174),(.003,.021))
        for i in range(4):
            with at((.358,.432+i*.037,.069),(0,-.023+i*.024,0)):
                press('Powder',('353348','865537')[i%2],O,(.239,.036,.138),.008,.003)
                panel('Paper','d6ccb4',(0,0,.07),(.193,.027))
                for j in range(i+1):panel('Powder','94462b',(-.075+j*.011,0,.071),(.007,.021))
        for off in [-.094,.084]:
            cable('Rubber',NEAR,[(off,.539,-.122),(off,.578,-.267),(.138+off,.702,-.295),
               (.123+off,.891,-.296),(.214+off,.981,-.244)],.008,7,smooth=3)
        press('Powder','e1d6b2',(.92,.517,-.547),(.193,.1,.043),.008,.003)
        for s in BOTH:
            with at((.92+s*.047,.526,-.523)):
                for u in BOTH:panel('Rubber',NEAR,(u*.012,0,.001),(.006,.016))
                press('Rubber',NEAR,(0,-.02,.022),(.048,.035,.045),.005,.001)
        cable('Rubber',NEAR,[(.873,.501,-.484),(.839,.043,-.424),(.732,.031,-.388),
              (.644,.038,-.34)],.009,8,smooth=4)
        cable('Rubber',NEAR,[(.966,.503,-.483),(.811,.169,-.322),(.406,.28,-.307),(-.023,.48,-.217),
             (-.056,.532,-.111)],.008,7,smooth=4)
    circular(0,(64.62,1.827,26.855),.59,pi,.034)
    circular(1,(65.243,1.819,26.858),.445,pi,-.016)
    circular(5,(62.353,1.887,26.845),.716,pi,bound=True)


def personnel(d,r):
    t=r.title
    if t=='人事科':
        desk(d,62.62,14.588,0,'office')
        # Two facing machines with a clear 3.2 m path for the continuous form.
        put(d,'check_bureau',66.895,14.563)
        put(d,'check_teleprinter',66.895,14.563,y=.881,size=False,label='office_machine')
        put(d,'check_platen',66.895,14.401,y=1.199,label='office_platen')
        put(d,'check_seat',67.761,15.709,pi+.671)
        d.flag('personnel',(66.895,0,14.563))
        d.flag('tractor',(66.728,.803,18.834),pi)
        desk(d,62.613,17.829,pi,'dispatch')
        alcove(d,66.559,18.847,pi,2.353,.798,.85)
        put(d,'check_tractor',66.728,18.834,pi,.803)
        put(d,'folders',65.74,18.85,pi,.804)
        filing(d,60.483,15.168,3,Q,'drawers')
        put(d,'print_0',60.161,15.618,Q,2.082)
        put(d,'print_2',64.351,19.337,pi,2.039)
        terminal(d,'facility_office',69.21,12,h=1.454)
        put(d,'check_timeclock',66.314,12.198,0,1.375,label='staff_punch')
        circular(3,(66.574,1.722,19.343),.586,pi,-.017)
        circular(4,(67.249,1.746,19.342),.316,pi,.017)
        put(d,'clock',64.362,12.17,0,2.367)
        filing(d,69.952,18.334,1,-Q)
        shelter(d,'office',68.617,18.754,pi)
    elif t=='旧办公室':
        filing(d,79.361,12.449,5)
        filing(d,83.52,16.294,3,-Q,'drawers')
        desk(d,80.9,16.45,-Q+.104,'brief')
        desk(d,76.412,14.636,-.175,'watch')
        put(d,'check_settee',76.461,18.768,pi)
        put(d,'cart',79.323,18.013,.429)
        put(d,'bin',82.512,18.667)
        placard(2,(79.604,1.836,19.367),.778,pi)
        put(d,'print_3',83.867,16.231,-Q,2.12)
        put(d,'clock',75.211,12.146,0,2.179)
        # The seventh copy has already been pushed off the table.
        for i in range(7):
            folder(i%3,(77.902+rand(-.382,.611),.003+i*.005,16.301+rand(-.306,.332)),rand(-.63,.711),.222,.001)
    elif t=='员工休息室':
        put(d,'check_settee',62.446,20.252,label='watch_sofa')
        put(d,'check_calendar',62.446,19.731,y=1.913,label='watch_dial')
        put(d,'check_hand',62.446,19.893,y=2.051,label='watch_hand')
        put(d,'check_settee',61.149,23.218,Q)
        alcove(d,63.656,26.317,pi,1.467,.919,.733)
        put(d,'check_television',63.656,26.317,pi,.921,label='watch_tv',size=False)
        put(d,'check_meal',63.595,23.282,.054)
        put(d,'check_seat',65.097,23.257,-Q-.26)
        put(d,'check_seat',64.022,22.061,.325)
        put(d,'bin',61.193,25.013)
        put(d,'drinks',67.002,20.337,label='dispenser')
        terminal(d,'coffee',68.254,19.5,h=1.238)
        put(d,'cooler',69.592,20.233)
        alcove(d,68.295,26.27,pi,2.641,.781)
        cassette(d,1,68.876,.784,26.1,pi-.06)
        put(d,'cup',67.774,26.221,y=.781)
        put(d,'phone',68.359,26.189,pi+.16,.784,label="neighbor_line")
        d.flag('neighbor',(68.359,.91,26.189),pi+.16)
        safety('后方联络',(68.327,1.293,26.852),.508,pi)
        put(d,'lamp',67.415,26.321,pi,.784)
        with at((68.192,1.985,26.881),(0,pi,0)):
            box('Veneer','3b3030',(0,0,-.011),(1.16,.765,.022))
            panel('AtrPublic','fff0d3',(0,0,.001),(1.141,.746),service(4))
        put(d,'clock',60.146,23.357,Q,2.114)
        tape_unit()
        d.flag('television',(63.74,1.289,25.984),pi)
    elif t=='茶水间':
        put(d,'basin',78.188,19.637)
        put(d,'cooler',74.321,20.114)
        alcove(d,76.016,20.207,w=2.236,h=.907,depth=.813)
        for n in range(4): put(d,'cup',75.334+.415*n,20.161,rand(-.4,.16),.908)
        put(d,'check_meal',76.528,25.331)
        for side in BOTH: put(d,'check_seat',76.518+side*1.217,25.236,-side*Q+.151)
        put(d,'bin',78.881,20.04)
    elif t=='储藏间':
        filing(d,83.337,23.582,3,-Q,'check_bins')
        put(d,'cart',81.343,26.057,pi)
        filing(d,81.31,20.055,2,0,'locker')
    elif t=='更衣前室':
        filing(d,65.591,27.589,6,0,'locker')
        filing(d,78.796,27.589,6,0,'locker')
        for x in (64.582,67.11,76.312,78.775):put(d,'bench',x,31.422,pi)
        put(d,'check_timeclock',69.308,32.625,pi,1.267,label='punchclock')
        circular(2,(71.216,1.778,32.849),.672,pi,.012,True)
        put(d,'clock',74.58,32.82,pi,2.107)
        board((76.467,1.893,32.862),pi)
        put(d,'hydrant',83.88,30.236,-Q)
        put(d,'print_0',60.146,31.349,Q,1.895,.844)
        put(d,'camera',60.121,31.566,Q,2.646)
        put(d,'bin',61.339,31.858)
        ribbon([(72,27.612),(72,32.465)],'36527d',.115)
    elif t=='内勤走廊':
        put(d,'camera',83.813,10.242,-Q,2.683)
        put(d,'hydrant',73.612,9.192)
        pendant('主梯→',71.835,10.766,w=1.746)
    elif t=='员工廊':
        pendant('工作人员通道',58.538,10.5,-Q,'安保值守室')
    elif t=='员工通道':
        put(d,'camera',73.332,18.98,-Q,2.511)
        put(d,'clock',70.657,19.045,Q,2.066)
        put(d,'hydrant',70.658,25.719,Q)


def dress(d,r):
    t=r.title
    if t=='来访前厅':arrivals(d)
    elif t in ('入闸','出闸'):glass_lock(d,r)
    elif t=='玻璃核验室':transfer(d)
    elif t=='八角观察厅':waiting(d)
    elif t=='B-07 寄存':locker_room(d)
    elif t in ('员工盥洗','卫生间','内线机房','通信配线') or r.cat=='guard' and r.symbol!='counter':guard(d,r)
    elif r.cat=='file' or t in ('交档厅','07 问询登记','原始回执'):records(d,r)
    else:personnel(d,r)

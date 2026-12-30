"""B3 is a working floor, not extra office space. All services have two ends.

At the high-water line the blue roughing main is deliberately lower than the
cable ladder. Each skid's takeoff reaches the same header and its rear suction
reaches a buried main. The clean electrical half carries no blue pipe.
"""
from place import *
from plates import safety
import indication
from fittings import wheel, flange, vent
from works import motor, skid
from clinical import caster

HOT='e4a02a'
LICORICE='282930'
OLD='9d8e81'
CAP='c8c5be'
WATER='2f5ca2'
COLD='71a7c7'
DANGER='a93524'
BASALT='4b505c'
SAFE='d8d3c9'


def booth():
    # Galvanised feeder with front-access CT, three instruments and racking handle.
    box('Alloy',LICORICE,(0,1.211,0),(.956,2.409,.891))
    box('Powder','9b9a9e',(0,1.245,.021),(.913,2.316,.934))
    box('Powder',BASALT,(0,2.416,0),(.99,.134,1.034))
    for u in BOTH:
        box('Steel',BRIGHT,(u*.467,1.268,.429),(.049,2.263,.117))
        for z in [-.279,.275]:rod('Alloy',BASALT,(.382*u,.02,z),(.382*u,.183,z),.054,8)
    for y,h,paint in [(.542,.759,'878690'),(1.328,.765,'c4bfaf'),(2.018,.601,'d6d3c9')]:
        box('Powder',paint,(0,y,.496),(.862,h,.056))
        for s in BOTH:
            box('Alloy',GREY,(-.423,y+h*.353*s,.531),(.081,.091,.039))
            rod('Steel',BRIGHT,(-.44,y+h*.353*s-.06,.557),(-.44,y+h*.353*s+.06,.557),.021,7,True)
        rod('Steel',BRIGHT,(.35,y-.014,.522),(.35,y-.014,.572),.039,10,True)
        box('Oil',NEAR,(.35,y-.047,.579),(.023,.092,.02))
    grille((-.048,.319,.527),.556,.213,6)
    caution(0,(-.029,.678,.522),.292)
    press('Alloy',BASALT,(-.04,1.322,.543),(.514,.504,.037),.029)
    press('Oil',LICORICE,(-.04,1.278,.562),(.412,.285,.025),.019)
    warning((-.044,1.197,.581),(.348,.055),HOT,5)
    for x in [-.147,.065]:
        box('Steel',BRIGHT,(x,1.378,.637),(.042,.049,.149))
    rod('Oil',DANGER,(-.191,1.358,.703),(.115,1.358,.703),.042,12,True)
    box('Powder',SAFE,(-.04,1.52,.575),(.383,.065,.021))
    for i in range(3):
        u=(i-1)*.233
        press('Alloy',LICORICE,(u,1.926,.551),(.191,.202,.051),.019)
        pressure((u,1.926,.601),.082,(i-1)*.474)
        rod('Steel',BASALT,(u,1.789,.524),(u,1.789,.559),.028,8,True)
        rod('Dial',['e95537','eda22f','b4cfff'][i],(u,1.789,.552),(u,1.789,.581),.021,8,True)
    for x,col in zip([-.252,0,.252],(RUSSET,'cb8832','6076a3')):
        for j in range(4):
            y=2.483+.053*j
            rod('Oil','cdb1a1',(x,y,0),(x,y+.049,0),.059 if j%2 else .089,10,True)
        box('Brass',col,(x,2.703,0),(.037,.125,.086))
    panel('Steel',BRIGHT,(0,.118,.491),(.863,.043))


def ribbon_box():
    # A separate small ventilated rack with a visibly open bottom duct.
    box('Alloy',BASALT,(0,1.282,0),(1.019,2.461,.782))
    box('Steel',CAP,(0,.116,0),(.918,.196,.868))
    for s in BOTH:
        for t in BOTH:
            box('Steel',LICORICE,(s*.459,1.294,t*.406),(.071,2.441,.088))
    for j in range(7):
        y=.394+j*.288
        box('Alloy',GREY,(0,y,.421),(.834,.271,.108))
        box('Alloy',LICORICE,(0,y,.469),(.631,.198,.052))
        for k in range(8):
            x=(k-3.5)*.069
            box('Powder','9099a7',(x,y,.504),(.054,.147,.036))
            box('Powder',DANGER if j==5 else NEAR,(x,y+.031,.527),(.052,.059,.019))
            panel('Dial',pick([HOT,'a09a80','b02923','292521']),(x,y-.041,.524),(.039,.023))
        for s in BOTH:rod('Steel',BRIGHT,(s*.364,y,.469),(s*.364,y,.51),.021,7,True)
    caution(4,(0,2.324,.396),.33,h=.273)


def cable_drum():
    with at((0,.549,0),(0,Q,0)):
        for s in BOTH:
            z=s*.346
            rod('Veneer','b69771',(0,0,z-.042),(0,0,z+.042),.536,22,True)
            ring('Steel',GREY,(0,0,z),.534,.014,22,5)
            rod('Oil',LICORICE,(0,0,z),(0,0,z+s*.078),.089,13,True)
            ring('Steel',OLD,(0,0,z+s*.051),.139,.026,14,5)
            for i in range(10):
                with at(O,(0,0,i*tau*.1)):
                    rod('Steel',BASALT,(0,.411,z),(0,.411,z+s*.062),.019,6,True)
                    panel('Powder','6b4e31',(0,.303,z+s*.0425),(.007,.427))
        rod('Rubber','292327',(0,0,-.327),(0,0,.327),.408,22,True)
        for i in range(11):
            ring('Oil','3e3537',(0,0,(i-5)*.056),.404,.029,21,5)
    for s in BOTH:
        x=s*.313
        for j in BOTH:box('Veneer','bc823e',(x,.058,j*.313),(.242,.101,.177))


def feeder():
    # High voltage incomer behind a split expanded metal guard.
    box('Powder',BASALT,(0,.172,0),(2.102,.334,.906))
    for i in [-1,0,1]:
        x=i*.597
        col=['ab4930','c88227','4267a1'][i+1]
        rod('Alloy',OLD,(x,.228,0),(x,2.437,0),.089,11,True)
        for j in range(9):
            y=.554+.177*j
            rod('Oil','823f26',(x,y,0),(x,y+.104,0),.173,14,True)
            rod('Powder','b6a08f',(x,y+.017,0),(x,y+.076,0),.181,14)
        for y in [.406,2.123]:
            rod('Brass',COPPER,(x,y,0),(x,y+.131,0),.139,10,True)
        cable('Rubber',col,[(x,2.127,0),(x,2.539,0),(x,2.826,-.168),(x,2.826,-.72)],.064,9,smooth=2)
    for s in BOTH:
        box('Alloy',DANGER,(s*1.017,1.295,.686),(.063,2.543,.066))
        box('Powder',HOT,(0,1.296+s*1.227,.685),(2.121,.071,.062))
    for i in range(17):
        box('Alloy',NEAR,((i-8)*.12,1.3,.685),(.009,2.458,.012))
    for i in range(16):box('Steel',BASALT,(0,.183+i*.149,.694),(2.039,.007,.009))
    caution(0,(0,1.684,.708),.549)
    warning((0,.295,.707),(1.798,.138),HOT,12)


def conductor(d,p,turn,count,offset=0):
    with at(p,(0,turn,0)):
        width=count*.981
        for i in range(count):
            x=(i-(count-1)*.5)*.981
            put(d,'breaker',x,0)
            sign(['高压进线','动力回路','照明回路','应急供电'][(i+offset)%4],(x,2.203,.533),width=.724)
        for x,col in zip([-.21,0,.21],(RUSSET,'cb8832','6076a3')):
            box('Brass',col,(0,2.812,x),(width-.094,.098,.047))
        for u in BOTH:
            x=u*(width/2-.224)
            box('Alloy',GREY,(x,3.094,0),(.071,.573,.751))
            rod('Rubber',NEAR,(x,2.778,-.211),(x,H,.211),.042,9,True)
        box('Alloy',BASALT,(0,2.865,0),(width+.069,.074,.863))
        ribbon([(-width/2-.112,.661),(-width/2-.112,1.613),(width/2+.112,1.613),
                (width/2+.112,.661)],HOT,.067)
        for u in range(count):
            x=(u-(count-1)*.5)*.981
            strip('Rubber','2e303b',x,1.082,.963,.83,.011)
            for i in range(9):strip('Powder','49454a',x,1.08+(i-4)*.084,.883,.016,.012)


def worktable(camera=-1):
    # Sloping control desk in two finishes, twelve illuminated toggles,
    # a raster mimic and an inset log book. No flat wall of RGB screens.
    for s in BOTH:
        box('Alloy',BASALT,(s*.786,.374,-.091),(.236,.747,.706))
        box('Alloy',NEAR,(s*.79,.041,0),(.265,.079,.927))
        box('Alloy',BRIGHT,(s*.886,.378,.194),(.049,.623,.051))
    box('Powder','a89e8d',(0,.417,-.268),(1.771,.807,.317))
    box('Powder','c7c4ba',(0,.818,.061),(1.831,.207,.91))
    box('Alloy',NEAR,(0,.888,.531),(1.847,.094,.064))
    press('Alloy',BASALT,(0,1.294,-.243),(1.834,.853,.512),.041)
    press('Powder','dcd4bf',(0,1.312,.009),(1.764,.718,.056),.019)
    if camera<0: caution(5,(-.39,1.316,.044),.722,h=.562)
    else:
        press('Oil',NEAR,(-.39,1.316,.053),(.742,.569,.036),.029)
        panel('AtrFeed',WHITE,(-.39,1.316,.074),(.713,.538),screen(camera))
    caution(4,(.653,1.339,.049),.341,h=.297)
    for i in range(2):
        x=.103+i*.224
        pressure((x,1.398,.091),.098,-.591 if i else .429)
        grille((x,1.199,.041),.189,.134,3)
    for s in BOTH:box('Powder',DANGER,(0,1.314+s*.316,.041),(1.711,.021,.013))
    with at((0,.971,.239),(.218,0,0)):
        box('Alloy',GREY,(-.136,0,0),(1.379,.102,.369))
        for i in range(12):
            x=(i-5.5)*.109-.139
            panel_y=.052
            rod('Alloy',LICORICE,(x,.034,-.063),(x,.067,-.063),.032,8,True)
            rod('Dial',pick([HOT,'e68240','4b4d56','cb4823']),(x,.063,-.063),(x,.079,-.063),.022,8,True)
            rod('Steel',BRIGHT,(x,.049,.041),(x,.112,.057),.012,8,True)
            rod('Powder',DANGER if i==0 else NEAR,(x,.094,.05),(x,.142,.064),.017,8,True)
            box('Paper',WAX,(x,panel_y,.13),(.076,.006,.026))
    rod('Alloy',BASALT,(.678,.89,.294),(.678,.958,.294),.071,11,True)
    rod('Oil',DANGER,(.678,.949,.294),(.678,1.013,.294),.055,11,True)


def tool_board():
    box('Alloy',BASALT,(0,0,.027),(1.941,1.074,.072))
    box('Powder','94724b',(0,0,.067),(1.869,1.022,.025))
    for j in range(8):
        for i in range(18):
            panel('Rubber','44312a',((i-8.5)*.103,(j-3.5)*.121,.082),(.014,.014))
    for i in range(7):
        x=-.792+.152*i
        h=.197+.047*i
        r=.041+.004*i
        ring('Steel',BRIGHT,(x,.283,.103),r,.015,11,5,(-.493*pi,pi*1.347))
        box('Steel',BRIGHT,(x,.278-h*.5,.104),(.042,h,.022))
        ring('Steel',BRIGHT,(x,.274-h,.103),r-.019,.013,11,5)
        rod('Brass',COPPER,(x,.303,.074),(x,.303,.144),.009,6,True)
    for i in range(3):
        x=.379+.153*i
        rod('Steel',BRIGHT,(x,-.224,.108),(x,.181,.108),.014,7,True)
        rod('Oil',RUSSET if i%2 else HOT,(x,.106,.108),(x,.319,.108),.039,9,True)
    box('Alloy',BRIGHT,(.527,.081,.108),(.593,.025,.102))
    box('Steel',BRIGHT,(0,-.491,.13),(1.921,.036,.241))


def work_cabinet():
    for s in BOTH:
        for z in BOTH:
            with at((s*.407,0,z*.237),scale=.835):caster(O,.24*z)
    box('Powder',DANGER,(0,.558,0),(.965,.817,.609))
    box('Rubber',NEAR,(0,.988,0),(.997,.042,.647))
    for i in range(6):
        y=.261+i*.117
        box('Alloy',NEAR,(0,y,.307),(.881,.112,.026))
        box('Powder',RUSSET,(0,y,.327),(.861,.099,.021))
        box('Steel',BRIGHT,(0,y+.039,.354),(.797,.029,.071))
    for x in BOTH:box('Steel',BRIGHT,(x*.462,.985,0),(.022,.141,.583))
    for n in range(5):
        rod('Steel',BRIGHT,(n*.048,1.006,.132),(n*.048,1.078,.132),.021,8,True)
    rod('Oil',RUSSET,(-.174,1.038,-.154),(.069,1.038,-.135),.031,10,True)
    box('Steel',BRIGHT,(-.212,1.036,-.159),(.091,.062,.167))


def shelf_floor(d,x,z,w,b,turn=0):
    with at((x,0,z),(0,turn,0)):
        halo('Powder',HOT,w,b,.062,.078,.011)
        for s in BOTH:
            for t in BOTH:
                with at((s*(w/2-.19),0,t*(b/2-.173)),(0,pi*.25,0)):
                    strip('Rubber',LICORICE,0,0,.055,.492,.012)


def fuse_site(d,i,x,z,turn):
    # Bench mounting for the two live ceramic fuse trays.
    with at((x,0,z),(0,turn,0)):
        alcove(d,0,0,w=1.896,h=.927,depth=.878,metal=True)
        chest(d,i,0,.928,.053)
        put(d,'angle',-.627,-.16,.091,.93)
        folder(6,(.653,.93,.172),-.104)
        pen((.826,.942,.108),.123)
        sign('保险丝领用',(0,1.978,-.364),width=1.257,deep=True)
        for s in BOTH:
            box('Steel',BRIGHT,(s*.812,1.537,-.362),(.037,1.227,.037))
        box('Powder',BASALT,(0,1.968,-.419),(1.716,.342,.093))
        warning((.021,.796,.438),(1.656,.084),HOT,11)
        d.lamp((-.286,1.547,.127),'ffdfa0',.949,2.429,'work')


def dispatch(d,x,z,turn,count,seat=True):
    with at((x,0,z),(0,turn,0)):
        for j in range(count):
            u=(j-(count-1)*.5)*1.869
            camera=[4,5,7][j] if count==3 else [8,5][j] if count==2 else -1
            key='dispatch' if j==0 and count!=3 or j==1 and count==3 else 'cam'+str(camera)
            put(d,key,u,0,size=SIZES['dispatch'])
            if j==0 or j==2:form(6,(u+.311,1.211,.096),.159,slope=-.132)
            if j==1:put(d,'cup',u+.682,.018,0,1.72)
            if j==2:put(d,'binders',u+.51,-.211,0,1.725)
            if seat and (j%2==0 or count<3):
                put(d,'check_seat',u+.09,1.294+rand(-.14,.111),pi+rand(-.29,.294))
        d.lamp((0,1.726,.778),'f2ca84',.622,2.861,'work')


def generator(d,x,z,turn,n):
    with at((x,0,z),(0,turn,0)):
        box('Shuttered','bebab1',(0,.098,0),(3.645,.196,2.239))
        box('Alloy',NEAR,(0,.197,0),(3.401,.027,1.984))
        put(d,'check_standby',0,0,0,.104,(1.388,1.359,1.382),label='genset_'+str(n),size=False)
        d.solid((0,1.069,0),(3.563,2.13,2.162),'machine')
        sign('0%d 备用机组'%n,(0,2.597,-.107),width=1.276)
        for s in BOTH:
            xj=s*.534
            rod('Alloy',GREY,(xj,2.631,-.1),(xj,H,-.1),.013,7)
            xj=s*1.294
            for v in [-.958,.976]:
                rod('Steel','c6c2bc',(xj,.105,v),(xj,.264,v),.034,6,True)
                rod('Rubber',LICORICE,(xj,.169,v),(xj,.218,v),.062,9)
        for s in BOTH:
            pipe=[(s*1.147,.605,-.937),(s*1.277,.506,-1.039),(s*1.277,.031,-1.299)]
            cable('Rubber',NEAR,pipe,.039,9,smooth=2)
        # Flue from the cast cap to the ceiling extract.
        cable('Alloy',GREY,[(.576,2.182,-.468),(.576,2.684,-.468),(.576,2.806,-.601),
               (.576,2.826,-1.128),(.576,2.826,-2.423)],.125,14,smooth=3)
        for y in [2.261,2.508]:
            with at((.576,y,-.468),(-Q,0,0)):
                flange(O,.179)
        rod('Alloy','807a76',(.576,2.826,-.944),(.576,2.826,-2.043),.248,18,True)
        rod('Alloy',GREY,(.576,2.779,-1.592),(.576,H,-1.592),.033,7)
        shelf_floor(d,0,0,4.199,2.773)
        caution(7,(-.855,.922,1.003),.414,h=.286)


def western(d,r):
    t=r.title
    if t=='进线间':
        put(d,'incomer',21,.819)
        put(d,'incomer',23.284,4.823,-Q)
        conductor(d,(18.824,0,4.218),Q,3)
        put(d,'extinguisher',23.34,8.467)
        caution(0,(22.441,1.668,8.852),.491,pi)
        ribbon([(20.609,6.946),(21.524,6.946),(21.524,2.323),(19.925,2.323)],HOT)
    elif t=='西干管':
        # The west end of the official drawing: five ordinary cable drops and, in
        # between, a blank panel with the *wrong* twin survey bench mark.
        pendant('W 西梯',4.944,10.488,Q,back='设备仓',w=1.66)
        pair('←电气间','水泵房→',12,10.376,w=1.689,back1='电缆廊',back2='F1 货梯')
        sign('←货梯',(6.641,1.956,9.132),0,1.662)
        caution(0,(20.763,1.871,11.864),.479,pi)
        put(d,'hydrant',.142,10.463,Q)
        put(d,'camera',.337,10.723,Q,2.447)
        for x in [13.684,16.29]:
            for i in range(2):
                u=x+i*.115
                rod('Alloy',GREY,(u,.165,9.237),(u,3.242,9.237),.034,7)
                for h in [.487,1.684,2.832]:box('Steel',BRIGHT,(u,h,9.211),(.109,.088,.146))
        record_case(d,'oct_line',15.294,11.879,pi)
        d.flag('false_depth',(14.991,0,10.484),pi)
        put(d,'terminus',12.962,9.152,y=1.801,label='plate_end')
        d.flag('false_datum',(12.962,1.801,9.193))
        d.flag('west_walk',(6.362,0,10.53),-Q)
        ribbon([(23.998,10.913),(12.416,10.913),(12.416,12)],HOT,.052)
        ribbon([(12.416,10.913),(2.962,10.913),(2.962,9.164)],HOT,.052)
    elif t=='设备仓':
        filing(d,3.087,12.617,2,kind='check_bins',stride=2.341)
        filing(d,.587,15.789,2,Q,'check_bins',2.287)
        put(d,'check_bins',3.24,15.78,Q)
        put(d,'drum',4.492,16.043,Q-.178)
        put(d,'drum',9.487,14.382,0)
        put(d,'toolbox',6.336,13.046,.334)
        put(d,'spare',3.077,18.574,pi,scale=.78)
        fuse_site(d,6,7.476,18.847,pi)
        inspection(d,4,0,18.537,Q)
        shelter(d,'supply',9.556,18.658,pi)
        caution(1,(10.354,1.687,13.184),.488,-Q)
        put(d,'extinguisher',5.757,12.466)
        put(d,'camera',.175,13.184,Q,2.474)
        d.flag('picking',(7.465,0,16.551))
        ribbon([(6.264,12.371),(6.264,17.633),(8.668,17.633),(8.668,12.371)],HOT,.053)
    elif t=='备件领用':
        put(d,'phone',6.045,23.728,pi,1.026)
        put(d,'tray',4.181,23.679,pi,1.026)
        put(d,'check_seat',5.186,22.651,-.286)
        d.flag('counter',(5.25,1.261,24.427))
        sign('备件领用',(5.25,2.732,23.666),pi,width=1.648)
        put(d,'check_bins',.631,21.982,Q)
        put(d,'tool_board',8.589,19.627,0,1.937)
        issued(d,4,8.518,20.186)
        put(d,'drawers',2.406,20.071)
        put(d,'folders',2.34,20.162,.092,1.302)
        put(d,'toolbox',9.51,22.648,-Q)
    elif t=='电气廊':
        ribbon([(12.416,12),(12.416,24)],HOT,.052)
        pendant('备用配电室',12,18.469,pi,'←设备仓',1.689)
        put(d,'camera',13.291,22.867,-Q,2.476)
        caution(0,(10.636,1.679,19.993),.58,Q)
        d.flag('energize',(11.949,0,20.984),Q)
    elif t=='开关室':
        conductor(d,(18.676,0,17.182),pi,8)
        conductor(d,(23.21,0,14.201),-Q,3,1)
        caution(8,(16.169,1.91,12.123),1.318,h=1.007)
        put(d,'extinguisher',14.26,12.592)
        put(d,'toolbox',16.164,12.795,.081)
        sign('禁止合闸',(13.644,1.762,13.066),Q,.81)
        sign('有人工作',(13.644,1.567,13.066),Q,.81)
        d.flag('live',(18.38,0,14.861))
    elif t=='备用配电室':
        conductor(d,(18.796,0,18.852),0,7,1)
        fuse_site(d,9,16.256,23.409,pi)
        # The hard switch rig and its split fuse camera sit on the east wall.
        terminal(d,'power',24,21.327,-Q,h=1.391)
        sign('主配电盘',(23.825,2.388,21.319),-Q,1.452)
        for v in [20.374,22.271]:
            rod('Alloy',GREY,(23.727,.077,v),(23.727,H,v),.069,10,True)
            for h in [.311,1.061,2.213,2.879]:
                box('Steel',BRIGHT,(23.768,h,v),(.21,.073,.198))
        caution(0,(23.862,1.751,23.096),.498,-Q)
        ribbon([(23.569,20.114),(22.32,20.114),(22.32,22.454),(23.569,22.454)],HOT,.063)
        put(d,'rack',21.944,23.343,pi)
        put(d,'extinguisher',14.337,23.464)
        d.lamp((22.862,2.357,21.353),'ffdea6',.977,2.878,'work')
        d.flag('switchboard',(21.946,0,21.35),Q)
    elif t=='装卸廊':
        ribbon([(12.416,24),(12.416,25.134),(24,25.134)],HOT,.052)
        pendant('发电机房',10.41,25.518,Q,'备用配电室',1.747)
        put(d,'hydrant',.131,25.546,Q)
        put(d,'camera',.146,25.167,Q,2.544)
        for x in [3.76,6.746]:
            ribbon([(x,24.55),(x,26.441)],HOT,.049)
        put(d,'extinguisher',11.602,26.67)
        caution(2,(4.15,1.581,26.866),.518,pi)
        caution(1,(13.632,1.581,26.866),.518,pi)
    elif t=='发电机房':
        generator(d,4.484,29.848,0,1)
        generator(d,4.484,36.39,pi,2)
        put(d,'check_overhead',7.314,33.676,0,0,(1.137,.894,1.))
        put(d,'exhaust',12.177,28.317)
        put(d,'exhaust',11.923,37.626,pi)
        put(d,'drum',9.561,36.877,-.014)
        put(d,'toolbox',8.739,29.457,.089)
        for z in (31.306,34.841):
            ribbon([(.198,z),(13.241,z)],HOT,.074)
        for j in range(8):
            with at((1.81,0,31.563+j*.414),(0,.375,0)):
                strip('Powder',HOT,0,0,.633,.182,.012)
        put(d,'extinguisher',14.462,30.362)
        caution(2,(14.875,1.614,30.398),.502,-Q)
        caution(1,(14.875,1.616,35.689),.502,-Q)
        issued(d,3,13.911,35.628,-Q)
        d.flag('generator',(8.406,0,33.041))
    elif t=='机组控制':
        dispatch(d,16.338,33.17,Q,2)
        put(d,'clock',15.139,30.222,Q,2.26)
        conductor(d,(23.216,0,34.832),-Q,4,1)
        desk(d,18.129,37.148,pi,'dispatch')
        put(d,'rack',20.184,37.937,pi)
        put(d,'rack',21.241,37.937,pi)
        put(d,'print_2',18.607,38.842,pi,2.13)
        filing(d,21.694,27.623,2,kind='drawers')
        put(d,'tray',21.214,27.576,y=1.298)
        caution(8,(21.712,2.09,27.139),1.124,h=.911)
        put(d,'toolbox',22.493,30.343,-.523)
        put(d,'camera',18.814,27.161,0,2.603)
        put(d,'bin',15.592,35.863)
        d.flag('watch_genset',(17.925,1.512,33.424),-Q)
    elif t in ('电缆廊','送修廊'):
        z=10.913 if t=='电缆廊' else 25.134
        ribbon([(24,z),(30,z)],HOT,.052)
        caution(0 if t=='电缆廊' else 1,(27.733,1.698,r.t+.136),.539)
        if t=='电缆廊':
            pendant('电气廊',26.381,10.563,Q,'双梯前室',1.82)
        else:
            sign('装卸廊',(26.514,1.769,26.85),pi,1.671)


def exchange(d,r):
    # The physical chamber and the anomalous copies share this die script.
    # All four phones face outward. 01 faces north at the lift lobby.
    k=.89
    with at((r.x,.022,r.z),(0,pi,0),(k,1.,k)):
        d.flag('switchroom',O,scale_xz=k)
        put(d,'check_cordfloor',0,0,label='cord_floor')
        d.solid((0,1.431,0),(7.541,2.861,7.541),'telephone')
        for edge in range(4):
            with at(rot=(0,Q*edge,0)):
                put(d,'check_switchroom',0,3.6,label=f'cord_bay_{edge}')
                put(d,'check_jack'+str(edge+1),0,3.689,y=2.556,label=f'cord_jack_{edge}')
                put(d,'check_caller',0,3.6,label=f'cord_dial_{edge}')
                put(d,'check_receiver',-.248,3.829,y=1.042,label=f'cord_receiver_{edge}')
                put(d,'check_pilot',0,6.36,pi,label=f'cord_pilot_{edge}')
                if edge:
                    put(d,'check_relay',0,6.36,pi,label=f'cord_relay_{edge}')
                    d.solid((0,1.43,6.296),(2.669,2.826,.421),'telephone')
                else:
                    for side in BOTH:
                        x=side*1.292
                        box('Alloy','4e4651',(x,1.298,6.457),(.144,2.596,.323))
                        box('Brass',COPPER,(x,1.087,6.304),(.154,.069,.021))
                d.solid((0,.66,3.827),(1.977,1.331,.327),'telephone')
                for s in BOTH:
                    d.solid((s*3.857,1.427,6.363),(5.043,2.853,.39),'telephone')
                d.lamp((0,2.287,4.87),'ffebcc',1.327,3.614,'phone')
                d.lamp((0,2.276,2.211),'ffdda7',.851,2.494,'phone')
                d.lamp((4.921,2.282,4.847),'ffefa6',.841,3.121,'phone')
                d.flag(f'cord_{edge}',(0,0,3.6))


def line_station(d):
    with at((40.813,1.312,31.998),(0,Q,0)):
        # Red magneto handset, hook cradle, cast guard, status and pilot
        # glass. Fully isolated metals, no live strip below the splash line.
        press('Steel','717782',(0,0,-.113),(.642,.924,.168),.05,.014,4)
        press('Powder','34394b',(0,0,-.061),(.597,.873,.141),.032,.009,4)
        press('Steel','acabb0',(0,.021,.011),(.562,.794,.046),.016,.006,3)
        safety('接应专线',(0,-.29,.051),.464)
        for side in BOTH:
            for v in [-.209,.036,.292]:
                rod('Steel','626065',(.224*side,v,.039),(.224*side,v,.066),.014,8,True)
                panel('Rubber',NEAR,(.224*side,v,.067),(.017,.004))
            box('Alloy',NEAR,(.254*side,.098,.084),(.022,.494,.119))
        for v in [.281,-.072]:
            press('Alloy','323340',(-.119,v,.055),(.151,.135,.04),.026,.004,3)
            for u in BOTH:
                box('Steel',GREY,(-.119+u*.061,v-.041,.086),(.023,.044,.087))
        press('Powder',BLUE,(.104,.151,.047),(.201,.318,.042),.018,.003)
        for j in range(13):panel('Rubber',NEAR,(.104,.276-j*.021,.069),(.146,.011))
        press('Alloy',NEAR,(.107,-.101,.054),(.183,.065,.052),.014,.006)
        for x in [-.215,.215]:
            rod('Steel',GREY,(x,.459,-.109),(x,.933,-.109),.029,11)
            for y in [.488,.512,.875,.913]:
                rod('Steel',NEAR,(x,y,-.109),(x,y+.018,-.109),.033,12,True)
        put(d,'receiver',-.119,.127,y=-.077,label='hotline')
        cable('Rubber','1d1c2a',[(-.119,-.16,.179),(-.119,-.223,.179),
              (-.167,-.282,.16),(-.207,-.557,.118),(-.19,-.69,.092),
              (-.115,-.774,.107),(-.008,-.802,.096),(.084,-.734,.038),
              (.088,-.513,-.05),(.087,-.433,-.058)],.013,8,smooth=4)
        d.flag('fallback',O)
        d.solid((0,.006,-.002),(.612,.916,.398),'phone')


def dead_letters(d,r):
    # Every fault in the distant plaster corresponds to a door that should never
    # have been fitted here. Six salvage bays are visible from the passage glass.
    with at((r.x,0,r.b-.112),(0,pi,0)):
        for i in range(6):
            x=(i-2.5)*1.64
            with at((x,0,0)):
                box('Alloy','513936',(0,1.253,.069),(1.337,2.509,.181))
                box('Shuttered','6f655e',(0,1.198,.151),(1.135,2.357,.122))
                box('Veneer','684e3c',(0,1.139,.219),(1.001,2.249,.019))
                box('Alloy',NEAR,(0,1.569,.243),(.383,.229,.039))
                panel('Glass','bdb2a5',(0,1.578,.265),(.341,.178))
                for j in range(6):
                    rod('Steel',GREY,((j-2.5)*.059,1.482,.275),((j-2.5)*.059,1.666,.275),.007,6,True)
                rod('Brass',COPPER,(.419,1.012,.235),(.419,1.012,.298),.043,10,True)
                rod('Alloy',BRIGHT,(.419,1.012,.306),(.231,1.012,.302),.021,8)
                for side in BOTH:
                    with at((0,1.174,.342),(0,0,side*.881)):
                        box('Veneer','826749',O,(1.983,.117,.025))
                        for s in BOTH:rod('Steel',GREY,(s*.883,0,.009),(s*.883,0,.024),.016,6,True)
                d.solid((0,1.252,.144),(1.351,2.531,.286),'blank')
                d.flag('scar_'+str(i),(0,1.627,.291))
                d.lamp((0,1.239,.691),'f49d63',.174 if i==4 else .027,1.648,'void')
    with at((51.863,0,30.152),(0,pi,0)):
        for j in range(3):
            x=j*.65
            y=2.634+j*.221
            box('Alloy','5c5447',(x,y,0),(.472,.211,3.871))
            for v in (-1.886,-.33,1.721):
                box('Steel','968676',(x,y,v),(.569,.249,.081))
            for s in BOTH:
                rod('Alloy',OLD,(x,y,s*1.592),(x,H,s*1.592),.015,8)
        d.solid((.648,2.853,0),(1.819,.691,3.82),'duct')
    put(d,'drum',52.847,31.004,1.067)
    put(d,'toolbox',45.961,28.698,-.384)
    # Side stops, horizontal bus and sprung catches for the impossible office.
    for side in BOTH:
        x=48.88+side*2.963
        box('Alloy','292934',(x,1.394,27.142),(.148,2.854,.172))
        for j in range(4):
            box('Steel',GREY,(x,1.026+j*.521,27.171),(.181,.051,.213))
    box('Alloy','32353b',(48.88,2.916,27.14),(6.124,.236,.247))
    for x in (47.53,50.23):
        box('Alloy','323544',(x,2.713,27.137),(.542,.117,.156))
        panel('Dial','ffb372',(x,2.718,27.225),(.175,.024))
    d.flag('closet',(48.936,0,32.655))
    d.flag('sealed_view',(49.035,1.594,25.536))
    for i in range(5):
        folder(2+i%4,(45.247+rand(0,1.931),.011,30.067+rand(0,3.481)),rand(-2.,2.),.204,.002)


def centre(d,r):
    t=r.title
    if t=='维修更衣':
        filing(d,30.543,3.684,5,Q,'locker')
        filing(d,35.441,3.691,5,-Q,'locker')
        put(d,'double',33.086,4.43,-Q)
        put(d,'basin',32.715,.121)
        put(d,'bin',33.476,.546)
        put(d,'clock',34.42,.134,y=2.093)
        caution(2,(34.998,1.757,8.867),.599,pi)
    elif t=='卫生间':
        toilets(d,r)
    elif t=='双梯前室':
        pair('←电气间','水泵房→',42,10.585,w=1.749,back1='C 梯',back2='D 梯')
        sign('←电话交换',(41.51,1.867,9.136),0,1.824)
        sign('运行控制→',(43.246,1.867,9.136),0,1.57)
        put(d,'hydrant',31.213,11.858,pi)
        put(d,'camera',47.823,9.183,0,2.676)
        put(d,'bench',49.723,11.472,pi)
        clock_x=48.893
        put(d,'clock',clock_x,11.853,pi,2.119)
        ribbon([(30,10.913),(38.69,10.913),(38.69,9.123)],HOT,.052)
        ribbon([(45.269,9.123),(45.269,10.873),(54,10.873)],WATER,.071)
        d.flag('dispatch',(43.479,0,10.478))
    elif t=='电话交换室':
        exchange(d,r)
    elif t=='中廊':
        pendant('↑备用出口',43.59,16.854,pi,'双梯前室',1.539)
        put(d,'camera',42.206,22.432,Q,2.741)
        caution(8,(42.11,1.896,17.462),1.288,Q,h=.951)
        put(d,'extinguisher',44.676,19.413)
        d.flag('spine',(43.484,0,18.212))
    elif t=='运行控制室':
        dispatch(d,49.032,13.18,0,3)
        dispatch(d,52.837,17.451,-Q,2)
        alcove(d,49.402,22.964,0,4.263,.854,1.014,True)
        put(d,'channel_1',49.756,22.841,pi,.856)
        put(d,'channel_0',48.639,22.894,pi-.133,.856)
        put(d,'phone',51.093,22.851,pi,.856)
        put(d,'check_seat',49.128,21.879,.263)
        folder(6,(50.464,.858,22.711),pi+.112)
        pen((50.668,.877,22.723),1.176)
        put(d,'binders',47.734,23.148,pi,.856)
        put(d,'clock',53.867,17.437,-Q,2.494)
        put(d,'drawers',45.606,21.818,Q)
        put(d,'tray',45.654,21.736,Q,1.294)
        put(d,'rack',45.646,19.359,Q)
        put(d,'rack',45.646,20.412,Q)
        board((45.147,2.047,22.11),Q,6)
        caution(8,(48.878,2.363,12.158),1.458,h=.977)
        put(d,'print_1',53.861,14.299,-Q,2.069,.973)
        put(d,'toolbox',52.796,20.946,-Q)
        d.flag('control',(48.944,0,17.999))
        d.flag('mimic',(51.127,1.429,12.211))
    elif t=='维护廊':
        ribbon([(30,25.134),(43.5,25.134),(43.5,24)],HOT,.052)
        ribbon([(54,25.987),(41.991,25.987),(41.991,26.91)],WATER,.071)
        put(d,'hydrant',32.044,24.136)
        put(d,'camera',31.419,26.818,pi,2.596)
        pendant('↑备用出口',42,25.853,pi,'双梯前室',1.636)
        caution(2,(38.886,1.738,26.87),.521,pi)
        d.flag('eyes',(48.88,0,25.418))
    elif t=='通风机房':
        put(d,'exhaust',33.143,34.561,pi)
        put(d,'exhaust',37.474,34.561,pi)
        put(d,'exhaust',31.154,30.166,Q)
        for x in [33.143,37.47]:
            shelf_floor(d,x,34.582,3.589,2.151)
        put(d,'drum',39.259,33.071)
        conductor(d,(39.646,0,30.189),-Q,3,1)
        put(d,'toolbox',33.199,28.581,.243)
        caution(2,(32.738,1.874,27.163),.594)
        d.flag('air',(35.419,0,32.009))
    elif t=='备用出口':
        # Backup terminal is a separate, tactile control on the dry side.
        sign('备用联络器',(40.648,2.053,31.99),Q,1.124)
        line_station(d)
        for x in [41.274,42.718]:ribbon([(x,27.263),(x,35.891)],HOT,.074)
        for z in [28.369,29.018,33.494,34.064]:arrow(42,z,0,HOT)
        put(d,'camera',43.346,34.857,-Q,2.465)
        d.flag('dock',(42,0,34.728))
    elif t=='废弃风道':
        dead_letters(d,r)
    elif t in ('检修廊','机修廊'):
        z=10.873 if t=='检修廊' else 25.987
        ribbon([(54,z),(60,z)],WATER,.071)
        pendant('进水泵房',57.161,r.z,-Q,'双梯前室' if t=='检修廊' else '运行控制室',1.837)
        put(d,'extinguisher',59.089,r.t+.401)
        caution(2,(55.271,1.762,r.b-.148),.515,pi)


def spare():
    # Bolted reusable shipping skid. No clasps on this prop: the only boxes
    # with functioning clasps are the eight live tool cases and the fuse trays.
    for s in BOTH:
        box('Veneer','c89b61',(s*.562,.072,0),(.153,.139,1.089))
    box('Veneer','b99b75',(0,.152,0),(1.422,.082,1.147))
    for x in [-.415,.421]:
        with at((x,.662,0),(0,0,Q),.812):
            motor(.845)
        for t in BOTH:
            box('Veneer','a98252',(x,.26,t*.337),(.333,.179,.169))
        cable('Rubber','493c32',[(x-.196,.198,-.459),(x-.231,.933,-.181),(x-.231,.948,.167),
              (x-.207,.199,.467)],.029,6,smooth=2)
    warning((0,.155,.577),(1.126,.081),HOT,11)


def vessel():
    # Axial filter vessel. Legs are part of the same die as the cylinder.
    lathe('Powder',WATER,[(.331,.176,.176),(.407,.446,.446),(.556,.541,.541),(.663,.571,.571),
          (2.243,.571,.571),(2.376,.536,.536),(2.472,.446,.446),(2.548,.223,.223),
          (2.563,.113,.113)],19)
    for i in range(4):
        with at(rot=(0,Q*i+pi*.25,0)):
            box('Alloy',BASALT,(0,.338,.387),(.112,.657,.136))
            box('Steel',BRIGHT,(0,.039,.387),(.241,.063,.227))
            rod('Steel',BRIGHT,(0,.036,.493),(0,.119,.493),.025,6,True)
    for y in [.607,1.966,2.178]:
        rod('Steel',BRIGHT,(0,y,0),(0,y+.054,0),.594,19,True)
    rod('Powder',COLD,(0,2.452,0),(0,H,0),.102,13)
    with at((0,2.656,0),(-Q,0,0)):flange(O,.161)
    rod('Powder',WATER,(0,1.267,.471),(0,1.267,.654),.169,14)
    flange((0,1.267,.661),.244)
    pressure((0,1.297,.712),.151,.935)
    caution(7,(0,1.797,.583),.284,h=.183)
    rod('Powder',WATER,(0,.343,0),(0,0,0),.144,14)


def bypass():
    # A brass stop set, the small cast arrow and a sight gauge.
    rod('Oil',WATER,(0,.323,0),(0,2.812,0),.216,14)
    for y in [.746,1.891,2.611]:
        with at((0,y,0),(-Q,0,0)):flange(O,.288)
    with at((0,1.277,0)):
        ball('Powder','4577a7',O,(.337,.436,.32),16,8)
        rod('Powder',WATER,(0,0,.19),(0,0,.535),.151,14,True)
        flange((0,0,.428),.233)
        with at((0,0,.718),scale=.874):wheel('d35934','Powder')
    rod('Brass',COPPER,(0,2.071,.126),(0,2.071,.347),.052,9,True)
    with at((0,2.106,.359)):indication.instrument(0,.154)
    cable('Steel',BRIGHT,[(-.177,.441,0),(-.403,.441,0),(-.431,.537,0),(-.431,1.977,0),
          (-.34,2.011,0),(-.119,2.011,0)],.037,9,smooth=2)
    rod('Oil','d6c493',(-.431,.831,0),(-.431,1.811,0),.055,10,True)
    for i in range(11):
        panel('Powder',NEAR,(-.426,.852+.089*i,.058),(.038 if i%2 else .069,.024))


def drain(d,x,z,w,turn=0):
    with at((x,0,z),(0,turn,0)):
        strip('Rubber','16171a',0,0,w,.377,.011)
        for s in BOTH:
            strip('Steel',BRIGHT,0,s*.197,w,.038,.014)
        n=round(w/.084)
        for i in range(n):
            u=(i+.5)*w/n-w/2
            strip('Steel',GREY,u,0,.044,.36,.013)
        for j in range(1,int(w+1)):strip('Steel',BASALT,j-w/2,0,.074,.391,.015)


def pump_hall(d,r,end):
    # Two sets on each side. The hoist runs *along* the set, the datum pipe
    # comes out of the cast flange at +1.77. No isolated floating pipe ends.
    x=81.642 if end else 62.358
    side=-1 if end else 1
    turn=side*Q
    key='outlet' if end else 'inlet'
    with at((x,0,18),(0,turn,0)):
        put(d,'check_overhead',0,.944,scale=(.939,.973,1.))
        # A hoop clamp on the exposed riser, clear of the lifting hook.
        for dx in BOTH:
            rod('Steel',GREY,(1.646+dx*.346,2.568,-.797),(1.646+dx*.346,2.568,-.573),.041,9,True)
        indication.identity(6 if end else 5,(1.646,2.568,-.558),1.064)
        rod('Powder',WATER,(-5.912,2.568,-.797),(5.912,2.568,-.797),.207,16)
        rod('Powder',WATER,(-5.912,.744,-1.262),(5.912,.744,-1.262),.186,16)
        for i,u in enumerate([-2.584,2.584]):
            with at((u,0,0)):
                put(d,'check_pump',0,0,label=key+'_set_'+str(i))
                box('Shuttered','c4beb7',(0,.035,0),(2.676,.061,1.849))
                cable('Oil','426eb2',[(.0,1.622,.01),(0,2.243,.01),(0,2.537,-.119),(0,2.568,-.827)],
                        .152,15,smooth=3)
                rod('Oil','426eb2',(-.674,.737,-.683),(-.674,.738,-1.286),.153,13)
                flange((-.674,.74,-.982),.201)
                for u2 in BOTH:
                    with at((u2*.715,2.571,-.793),(0,Q,0)):flange(O,.249)
                sign('0%d %s'%(i+1 if end else 2-i,'回流泵' if end else '进水泵'),(.638,1.575,.901),width=1.071)
                rating = 2+i if end else 1-i
                press('Alloy',BASALT,(.689,1.354,.823),(.647,.128,.028),.011)
                press('AtrRatings',WHITE,(.689,1.354,.841),(.631,.107,.012),.009,.001,3,
                      (.002,.25*rating+.003,.998,.25*(rating+1)-.003))
                caution(4 if i else 5,(-.601,1.461,.926),.672,h=.465)
                grille((-.606,1.107,.91),.628,.153,3)
                studs((-.598,1.412,.93),(.866,.674),.018)
                shelf_floor(d,0,0,3.202,2.218)
        for j in range(5):
            xj=(j-2)*2.469
            rod('Steel',GREY,(xj,.148,-1.262),(xj,.791,-1.262),.083,9,True)
            rod('Alloy',BASALT,(xj,2.598,-.797),(xj,H,-.797),.033,9)
            for h,v in [(.735,-1.263),(2.571,-.797)]:
                rod('Steel',BRIGHT,(xj-.053,h,v),(xj+.053,h,v),.231,13)
        d.solid((0,.821,-1.289),(11.814,1.611,.398),'pipe')
        box('Alloy',BASALT,(0,1.165,.224),(1.197,2.315,.618))
        box('Steel',BRIGHT,(0,1.241,.53),(1.157,1.962,.038))
        caution(4,(0,2.032,.553),.492,h=.251)
        terminal(d,'facility_'+key,0,.454,0,h=1.343)
        d.solid((0,1.164,.231),(1.192,2.328,.677),'machine')
        for s in BOTH:
            u=s*.531
            cable('Powder',COLD,[(u,1.071,-.09),(u,1.062,-.811),(u,.938,-1.214),(u,.739,-1.224)],.062,9,smooth=3)
        drain(d,0,1.43,11.161)
        d.lamp((0,2.318,1.16),'c5deff',.736,3.126,'work')
        d.flag('water_'+key,(0,0,2.751))
        # Spare pressure and return taps, all on the far side of the central walk.
        for i in [-1,1]:
            u=i*3.636
            put(d,'tank',u,6.762,pi)
            put(d,'tank',u+i*1.437,6.762,pi)
            rod('Powder',COLD,(u,2.854,6.762),(u+i*1.928,2.854,6.762),.113,11,True)
            for v in [u, u+i*1.437]:
                for a in BOTH:rod('Steel',BRIGHT,(v+.331*a,2.852,6.762),(v+.407*a,2.852,6.762),.137,10,True)
            ribbon([(2.801*i,7.824),(2.801*i,5.844),(5.701*i,5.844)],HOT,.063)
    if end:
        terminal(d,'valve',76.268,24,pi)
        caution(5,(75.202,1.506,23.842),.619,pi,h=.49)
        inspection(d,0,76.238,12)
        put(d,'hydrant',73.649,15.692,Q)
    else:
        put(d,'camera',60.192,17.971,Q,2.697)
        put(d,'extinguisher',66.979,23.604)
        caution(2,(67.336,1.594,23.874),.469,pi)


def eastern(d,r):
    t=r.title
    if t=='净水机房':
        for j in range(5):put(d,'tank',62.928+j*1.602,1.776)
        rod('Powder',COLD,(60.131,2.928,1.774),(71.877,2.928,1.774),.162,14)
        rod('Powder',WATER,(61.18,2.771,.468),(61.18,2.771,8.863),.183,14)
        rod('Powder',WATER,(61.18,.412,.121),(61.18,.412,8.863),.219,13)
        for i in range(3):put(d,'bypass',61.18,3.111+i*1.719,Q)
        dispatch(d,70.845,5.572,-Q,1,False)
        put(d,'toolbox',69.061,7.82,pi-.218)
        drain(d,65.531,3.423,6.778)
        drain(d,62.598,6.051,4.919,Q)
        caution(2,(68.286,1.779,8.865),.549,pi)
        d.flag('treatment',(66.09,0,5.663))
    elif t=='水务内廊':
        ribbon([(60,10.873),(72,10.873),(72,12)],WATER,.071)
        ribbon([(72,10.873),(81,10.873),(81,9.163)],WATER,.071)
        sign('进水泵房',(68.532,1.93,9.142),0,1.226)
        sign('回流机组',(75.59,1.93,9.142),0,1.226)
        pendant('A 主梯',78.761,10.429,-Q,'双梯前室',1.826)
        put(d,'hydrant',83.853,10.514,-Q)
        put(d,'camera',83.754,10.557,-Q,2.503)
        caution(2,(64.098,1.697,9.133),.524)
        d.flag('return_poster',(71.553,1.746,9.135))
        d.flag('suction',(71.968,0,10.463))
    elif t in ('进水泵房','回流机组'):
        pump_hall(d,r,t=='回流机组')
    elif t=='巡检廊':
        pendant('进水泵房',72,15.211,pi,'回流机组',1.688)
        ribbon([(72,12),(72,24)],WATER,.071)
        put(d,'camera',73.322,19.687,-Q,2.577)
        caution(5,(70.633,1.666,20.491),.489,Q,h=.373)
        caution(6,(70.646,1.712,21.084),.369,Q,h=.494)
        d.flag('loop',(72,0,18.009))
    elif t=='泵房维护廊':
        ribbon([(60,25.987),(72,25.987),(72,24)],WATER,.071)
        ribbon([(72,25.987),(81,25.987),(81,27)],WATER,.071)
        put(d,'hydrant',83.848,25.464,-Q)
        put(d,'camera',83.746,25.483,-Q,2.48)
        put(d,'extinguisher',68.877,26.506)
        pendant('旁路泄压',67.384,25.411,Q,'E 检修梯',1.731)
        d.flag('pressure',(64.513,0,25.584))
    elif t=='旁路泄压':
        for s in BOTH:
            x=64.5+3.443*s
            for y in (.392,2.756):
                rod('Oil',WATER,(x,y,27.146),(x,y,38.877),.234,15)
                for j in range(6):
                    v=28.361+j*1.758
                    rod('Steel',BRIGHT,(x,y,v-.061),(x,y,v+.061),.268,15)
                    rod('Alloy',GREY,(x,y,v),(x+s*.85,y,v),.063,8)
            for i in range(4):
                with at((x,0,29.348+2.132*i),(0,-s*Q,0)):
                    put(d,'bypass',0,0,size=False)
                    put(d,'sweep',0,.359,y=2.106,scale=.154,label='riser_%d'%(i+(4 if s>0 else 0)),reach=15)
                    if i==0:
                        indication.identity(3 if s<0 else 4,(0,2.746,.252),1.124)
            d.solid((x,1.386,33),(1.187,2.784,11.709),'pipe')
            drain(d,64.5+2.328*s,33.434,9.652,Q)
            ribbon([(64.5+1.774*s,28.044),(64.5+1.774*s,38.119)],HOT,.097)
        terminal(d,'relay_pump',64.516,39,pi,1.477)
        sign('旁路泄压',(64.519,2.428,38.853),pi,width=1.765,deep=True)
        caution(6,(63.611,1.552,38.877),.38,pi,h=.511)
        for s in BOTH:
            u=64.5+s*1.579
            rod('Powder',WATER,(u,0,38.671),(u,H,38.671),.086,11)
            for h in [.213,.439,1.169,2.381,3.137]:
                rod('Steel',GREY,(u,h,38.674),(u,h+.081,38.674),.119,11,True)
            rod('Steel',BRIGHT,(u,1.994,38.668),(u,1.993,38.547),.068,9)
            i=int(s>0)
            with at((u,1.992,38.536),(0,pi,0)):
                indication.instrument(3 if i else 1,.173)
                put(d,'sweep',0,0,scale=.173,label='pilot_head_%d'%i,reach=14)
                if i:
                    with at((0,-.752,0)):
                        indication.glass_body()
                        put(d,'vane',0,.087,label='sight_wheel',reach=16)
                        indication.identity(7,(0,-.382,.027),.622)
            d.solid((u,1.459,38.649),(.257,2.94,.368),'pipe')
        caution(5,(65.418,1.582,38.874),.638,pi,h=.518)
        d.lamp((64.416,2.401,38.122),'ffd496',.786,3.02,'work')
        d.flag('relief',(64.498,0,35.174))
    elif t=='机修间':
        for s in BOTH:
            x=73.5+3.764*s
            alcove(d,x,32.591,-s*Q,3.93,.936,1.073,True)
            put(d,'tool_board',x+s*.612,32.613,-s*Q,1.882)
            put(d,'spare',x,32.059,-s*Q,.939,.617)
            put(d,'angle',x+s*.257,33.755,-s*Q,.938)
            for j in range(3):
                with at((x,s*.02+.978,32.79+j*.081),(Q,0,0)):
                    flange(O,.13)
            put(d,'toolbox',x-s*.878,35.688,-s*Q-.08)
        filing(d,74.824,38.33,2,pi,'check_bins',2.349)
        shelter(d,'pump',70.069,38.191,pi)
        issued(d,7,71.697,38.345,pi)
        desk(d,75.958,28.959,-Q,'brief')
        cassette(d,4,75.918,.889,29.682,-Q-.221)
        put(d,'drum',70.317,28.616,1.09)
        put(d,'check_bins',69.576,29.559,Q,scale=.579)
        put(d,'camera',77.731,30.224,-Q,2.474)
        board((75.997,1.934,27.146),0,6)
        d.flag('overhaul',(73.625,0,32.477))
    elif t=='检修前室':
        put(d,'camera',83.819,28.491,-Q,2.662)
        sign('↑机务通道',(78.148,1.889,28.534),Q,1.661)
        ribbon([(81,27),(81,29.873)],WATER,.071)


def dress(d,r):
    if r.l<30: western(d,r)
    elif r.l<60: centre(d,r)
    else:eastern(d,r)


SIZES.update(breaker=(.959,2.483,1.039),rack=(1.029,2.449,.918),incomer=(2.121,2.456,1.219),
             dispatch=(1.836,1.704,1.07),toolbox=(.976,1.002,.632),drum=(.786,1.076,1.098),
             spare=(1.421,1.291,1.12),tank=(1.151,2.647,1.134),bypass=(.883,2.786,.919))
DIES={'breaker':booth,'rack':ribbon_box,'dispatch':worktable,'tool_board':tool_board,
      'toolbox':work_cabinet,'drum':cable_drum,'spare':spare,'incomer':feeder,
      'tank':vessel,'bypass':bypass}
DIES.update({'cam'+str(k):lambda k=k:worktable(k) for k in (4,5,7)})

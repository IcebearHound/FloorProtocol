"""Common placement language. All dimensions are in metres, at the furnished face."""
from math import pi, sqrt, sin, cos, atan2, tau, hypot
from shop import (stock, at, O, BOTH, Q, WHITE, panel, paving, box, press, line, grid, cable, rod, ring,
                  ball, lathe, rand, pick, tint, V)
from plates import device, service, sign, benchmark, station, notice, note, datum, NAMES, screen, photo
from stationery import (NEAR, BONE, BLUE, RUSSET, COPPER, WAX, BRIGHT, GREY,
                        rounded, folder, pen, stamp)
from fittings import grille, pressure, warning, studs
from fabric import pane, etch, strip, halo, shade, floor_uv
from drawing import H, coords

# Compact collision envelopes follow feet and seats, not projecting trim or foliage.
SIZES={
    'bench':(2.345,.917,.591),'double':(1.165,.917,.591),
    'locker':(1.182,2.044,.624),'hide':(1.116,2.201,.924),'stacks':(1.215,2.222,.42),
    'drawers':(1.179,1.284,.561),'cart':(1.148,.974,.476),'deposit':(1.457,1.98,.638),
    'urn':(.426,.742,.426),'bin':(.331,.472,.331),'extinguisher':(.219,.638,.181),
    'drinks':(1.098,1.906,.846),'cooler':(.461,1.38,.43),
    'hydrant':((0,1.205,.121),(.961,1.328,.244)),'stall':(.412,.583,.723),
    'basin':((0,.709,.319),(.845,.383,.633)),
    'check_bureau':(1.912,.884,1.202),'check_seat':(.487,.936,.523),'check_bins':(2.183,1.981,.641),
    'check_carriage':(.698,1.894,2.127),'check_issuer':(.677,1.874,.553),
    'check_settee':(2.622,1.02,.926),'check_cold':(.838,1.89,.72),
    'check_meal':(1.578,.836,.985),'check_television':((.067,-.011,0),(1.265,1.744,.776)),
    'check_patient_bed':(1.067,.917,2.027),'check_teleprinter':((0,-.092,0),(1.572,1.397,1.147)),
    'check_pump':(2.473,1.722,1.643),'check_standby':(2.319,1.497,1.486),
}


def put(d,key,x,z,a=0,y=0,scale=1.,label='',size=True,reach=0):
    solid=SIZES.get(key) if size is True else size if size else None
    model=key if key.startswith('check_') else 'atrium_'+key
    d.piece(model,(x,y,z),a,scale,label,solid,reach or (15 if key in
        ('cup','folders','phone','tray','blotter','binders','bin','reel') else 0))
    # The middle cushion compresses; the left and right are part of the die.
    if key=='check_settee':
        with at((x,y,z),(0,a,0),scale):
            d.piece('check_cushion',(0,.306,.119),label='watch_pad' if label=='watch_sofa' else '')


def record_case(d,tag,x,z,turn=0,y=1.593):
    # Original castings in the three departments, with their witness copies
    # side by side in the unregistered room. The case pivots stay in the survey.
    with at((x,y,z),(0,turn,0)):
        d.flag(tag,(0,0,.087))
        box('Alloy','494550',(0,0,.011),(1.789,1.642,.062))
        for h in [-.812,.812]:
            box('Brass','ae8456',(0,h,.056),(1.757,.027,.085))
        for s in BOTH:
            box('Veneer','664434',(.872*s,0,.046),(.043,1.586,.098))
            for j in [-.716,-.48,.48,.716]:
                rod('Steel',BRIGHT,(.866*s,j,.093),(.866*s,j,.105),.013,8,True)
            box('Steel',GREY,(s*.563,.881,.052),(.141,.173,.1))
            rod('Steel',GREY,(s*.563,.93,.054),(s*.563,H-y,.054),.024,8)
            box('Brass',COPPER,(s*.563,1.226,.052),(.071,.053,.083))
        box('Alloy',NEAR,(0,.901,.183),(1.641,.113,.356))
        box('Dial','ffe0bb',(0,.842,.284),(1.51,.018,.104))
        d.solid((0,0,.129),(1.799,1.674,.298),'panel')


def placard(idx,p,w,turn=0,floating=False):
    with at(p,(0,turn,0)):
        h=w*4/3
        if floating:
            panel('AtrOrder','ffffff',(0,0,.001),(w,h),notice(idx))
            return
        box('Alloy','3d3841',(0,0,.017),(w+.064,h+.064,.034))
        box('Steel','b7ab96',(0,0,.037),(w+.041,h+.041,.019))
        panel('AtrOrder',WHITE,(0,0,.05),(w,h),notice(idx))


def form(idx,p,w=.273,turn=0,slope=0):
    with at(p,(0,turn,slope)):
        box('Paper',WAX,(0,0,.002),(w+.003,w*1.32+.004,.005))
        panel('AtrPaper','ffffff',(0,0,.006),(w,w*1.32),note(idx))
        rod('Powder',RUSSET,(0,w*.617,.005),(0,w*.617,.014),.009,8,True)


def board(p,turn=0,idx=4):
    with at(p,(0,turn,0)):
        box('Alloy','494148',(0,0,.031),(1.612,.934,.069))
        box('Veneer','ecd5ae',(0,0,.068),(1.558,.879,.021))
        panel('AtrPublic','ffffff',(-.301,.069,.084),(.798,.53),service(4))
        form(idx,(.341,.058,.083),.338,slope=-.067)
        form(6,(.563,-.067,.089),.264,slope=.023)
        form(3,(-.39,-.176,.091),.246,slope=-.132)
        box('Steel',BRIGHT,(0,-.451,.09),(1.628,.022,.085))


def pendant(text,x,z,turn=0,back=None,w=2.049,y=2.676):
    sign(text,(x,y,z),turn,w,H-y-w*.098,True,back)


def pair(text1,text2,x,z,turn=0,w=1.965,back1=None,back2=None):
    with at((x,0,z),(0,turn,0)):
        pendant(text1,-w/2-.021,0,w=w,back=back1)
        pendant(text2,w/2+.021,0,w=w,back=back2)


def ribbon(points,ink,w=.068,h=.009):
    for (x,z),(xx,zz) in zip(points,points[1:]):
        if abs(xx-x)<.001:strip('Powder',ink,x,(z+zz)*.5,w,abs(zz-z)+w,h)
        elif abs(zz-z)<.001:strip('Powder',ink,(x+xx)*.5,z,abs(xx-x)+w,w,h)
        else:raise ValueError(points)


def arrow(x,z,turn,ink,w=.535):
    with at((x,.011,z),(0,turn,0),w):
        for s in BOTH:
            with at((s*.179,0,0),(0,-s*pi*.25,0)):
                paving('Powder',ink,O,(.139,.638))


def strip_metal(d,x,z,w,yaw=0):
    """Bolt-down guide with a continuous grab tube."""
    with at((x,0,z),(0,yaw,0)):
        for s in BOTH:
            u=s*(w*.5-.04)
            rod('Steel',GREY,(u,.009,0),(u,.08,0),.119,10,True)
            rod('Steel',BRIGHT,(u,.069,0),(u,.919,0),.031,9)
            rod('Brass',COPPER,(u,.692,0),(u,.78,0),.043,9)
        for y in [.327,.756,.906]:
            rod('Steel',BRIGHT,(-w/2,y,0),(w/2,y,0),.029 if y>.8 else .014,9,True)
        box('Powder','6d2d2b',(0,.619,0),(w-.093,.108,.014))
        d.solid((0,.481,0),(w,.958,.144),'rail')


def queue(d,x,z,s,ink):
    with at((x,0,z),(0,0 if s>0 else pi,0)):
        for j in BOTH:
            strip('Powder',ink,j*.719,1.751,.049,2.286,.011)
            strip('Powder',ink,j*.594,.67,.299,.119,.011)
        strip('Powder',ink,0,2.885,1.473,.103,.012)
        for j in range(6):
            strip('Brass','dbad66',(j-2.5)*.237,3.001,.169,.032,.012)


def alcove(d,x,z,turn=0,w=1.776,h=.822,depth=.764,metal=False):
    """A freestanding staff worktable. The top is exactly at h."""
    with at((x,0,z),(0,turn,0)):
        for s in BOTH:
            for t in BOTH:
                u=s*(w/2-.117);v=t*(depth/2-.091)
                box('Powder',GREY if metal else NEAR,(u,h*.5,v),(.061,h,.061))
                box('Rubber','151414',(u,.061,v),(.071,.122,.071))
            box('Alloy','464950',(s*(w/2-.117),.171,0),(.044,.044,depth-.166))
        box('Alloy','43454e',(0,h-.131,0),(w-.132,.129,depth-.093))
        box('Steel' if metal else 'Veneer','c2c2bf' if metal else 'd8bb92',(0,h-.037,0),(w,.074,depth))
        for s in BOTH:panel('Steel',BRIGHT,(0,h-.056,s*depth/2+.001),(w,.006))
        d.solid((0,h/2,0),(w,h,depth),'table')


def filing(d,x,z,count,turn=0,kind='stacks',stride=None):
    pitch=stride if stride else SIZES[kind][0]+.051
    with at((x,0,z),(0,turn,0)):
        for j in range(count): put(d,kind,(j-(count-1)/2)*pitch,0)


def desk(d,x,z,turn=0,style='office',seat=True):
    """Visitor looking at +Z side sees the keys, display or file. Chair faces -Z."""
    with at((x,0,z),(0,turn,0)):
        put(d,'check_bureau',0,0)
        if seat:put(d,'check_seat',.064,1.022+rand(-.086,.153),pi+rand(-.318,.27))
        if style in ('office','camera','dispatch'):
            put(d,'monitor' if style=='camera' else 'type',-.137,-.143,-.046,.881)
            put(d,'phone',.664,.187,-.29,.881)
            put(d,'binders',.582,-.295,0,.883)
            folder(3,(-.637,.882,.188),-.211)
            if style=='dispatch':put(d,'tray',-.609,-.249,.14,.882)
            else: put(d,'cup',.275,.287,.087,.882)
        elif style=='records':
            put(d,'blotter',-.066,.234,-.138,.883)
            put(d,'lamp',-.649,-.287,.128,.883)
            put(d,'binders',.666,-.258,.084,.884)
            put(d,'tray',.658,.187,.024,.882)
            put(d,'phone',-.653,.226,0,.882)
            d.lamp((-.647,1.241,-.18),'ffbf70',.46,1.853,'work')
        elif style=='watch':
            put(d,'angle',-.676,-.22,.045,.883)
            put(d,'folders',.584,.189,-.2,.879)
            put(d,'cup',.043,-.326,.12,.883)
            folder(0,(-.156,.881,.234),-.129,w=.293)
            pen((.071,.886,.243),.16)
            d.lamp((-.431,1.465,-.109),'ffdc98',.517,1.973,'work')
        elif style=='clinical':
            put(d,'tray',.621,-.229,0,.883)
            put(d,'binders',-.656,-.287,0,.88)
            put(d,'phone',-.685,.22,.344,.883)
            folder(5,(-.042,.882,.163),.148,w=.262)
            pen((.136,.887,.191),-.1)
        elif style=='brief':
            folder(3,(-.431,.883,.216),-.205)
            put(d,'cup',-.579,-.145,0,.883)
            put(d,'tray',-.04,-.249,0,.883)
            put(d,'phone',.686,.202,.14,.883)


def shelter(d,zone,x,z,turn):
    with at((x,0,z),(0,turn,0)):
        k='hide_'+zone
        put(d,'hide',0,0,label=k+'_case',size=False)
        for leaf in ['left','right']:put(d,leaf,0,0,label=k+'_'+leaf)
        d.flag(k,(0,0,.452))
        d.solid((0,1.101,0),(1.113,2.204,.914),'locker')
        d.target(k,(0,1.17,.557),(.958,1.799,.318),'更衣柜 · 躲藏 / 离开')


def cassette(d,i,x,y,z,turn=0):
    key='tape_'+str(i)
    put(d,'reel',x,z,turn,y,label=key+'_cassette')
    d.target(key,(x,y+.071,z),(.357,.168,.276),'原始录音 · 按住 E 封存',turn)


def chest(d,i,x,y,z,turn=0):
    key='supply_'+str(i)
    fuse=i in [6,9]
    d.flag(key,(x,y,z),turn)
    d.target(key,(x,y+.225,z),(.783,.51,.61),'保险丝箱 · 按住 E 领取' if fuse else '物资箱 · 按住 E 搜索',turn)
    with at((x,y,z),(0,turn,0)):
        d.solid((0,.184,0),(.653,.368,.452),'case')


def issued(d,i,x,z,turn=0):
    alcove(d,x,z,turn,1.362,.673,.732,True)
    with at((x,.673,z),(0,turn,0)):
        chest(d,i,-.116,0,.003)
        folder(6 if d.depth==3 else 3,(.411,.002,.054),-.139,w=.193)


TITLES={'radio':'广播 · 延迟诱导','rescue':'身份复核 · 按住 E 解封','charge':'充电站 · 按住 E 充电',
        'relay_pump':'水务旁路 · 按住 E 重启','relay_office':'行政通信 · 按住 E 重启',
        'relay_ward':'隔离区负压 · 按住 E 重启','exit':'电梯 · 长按 E 核验',
        'valve':'冷却阀 · 按住 E 排障','medical_station':'急救站 · 按住 E 稳定身份',
        'coffee':'热饮机 · 恢复体力','emf':'领取感应仪','power':'配电盘 · 校准回路',
        'security':'安保终端 · 免费监控'}
CHANNELS=['旁路信号','安保频段','接待电锁','医疗冷链','物资通风','档案气压']


def terminal(d,key,x,z,turn=0,h=1.429):
    # Zero is the masonry centre line. A 25 cm deep metal housing mounts to
    # the back of the Area. Live screens and wheels are sized by their rig.
    with at((x,h,z),(0,turn,0)):
        if key.startswith('facility_'):
            d.flag(key,(0,0,.183))
        elif key=='power':
            press('Powder','28334a',(0,.045,.248),(1.192,1.472,.277),.044)
            for s in (-1.,1.):
                for j in range(6):
                    panel('Rubber','191e2e',(s*.56,.437-.166*j,.387),(.04,.072))
                box('Steel','8b8a88',(s*.552,.026,.243),(.038,1.488,.214))
            d.target(key,(0,.055,.493),(1.136,1.387,.432),TITLES[key])
        elif key=='security':
            put(d,'terminal',0,.126)
            d.target(key,(0,.055,.493),(.719,.765,.307),TITLES[key])
        else:
            d.target(key,(0,0,.297),(.856,.942,.341),TITLES[key])


def inspection(d,i,x,z,turn=0):
    # Sealed flip-cover, trip handle, telltales; log pinned immediately alongside.
    with at((x,1.638,z),(0,turn,0)):
        u=-.306
        box('Powder','787981',(u,-.071,.176),(.591,.699,.139))
        box('Powder',BONE,(u,-.041,.256),(.541,.561,.034))
        box('Alloy',NEAR,(u,-.013,.284),(.361,.27,.039))
        for j in range(-2,3):
            v=u+.064*j
            box('Alloy','393a43',(v,-.026,.323),(.047,.191,.046))
            box('Powder',RUSSET if j==1 else BRIGHT,(v,-.017,.35),(.042,.059,.047))
        for j in [-1,1]:
            rod('Dial','eb983d' if j<0 else '648bc1',(u+.071*j,.185,.279),(u+.071*j,.185,.299),.016,8)
        box('Alloy','363942',(.284,0,.136),(.414,.58,.062))
        form(6 if i!=5 else 0,(.291,-.006,.173),.355)
        box('Steel',BRIGHT,(.283,.239,.183),(.154,.062,.018))
        d.target('order_console_'+str(i),(u,-.053,.368),(.589,.781,.273),'检修端 / '+CHANNELS[i])
        d.target('order_note_'+str(i),(.279,0,.237),(.421,.588,.188),'检修记录 / '+CHANNELS[i])


def toilets(d,r):
    # Place the basins next to the entrance and the cubicles behind a separate
    # return screen. Mirror the layout on the two sides of the personnel corridor.
    if d.code=='P':
        with at((r.l,0,r.t)):
            put(d,'stall',1.113,.657)
            put(d,'basin',3.869,3.27,-Q)
            put(d,'shower',3.16,.146)
            box('Powder','b3b8c0',(1.976,1.119,1.283),(.068,2.129,2.447))
            d.solid((1.976,1.119,1.283),(.068,2.129,2.447))
        return
    reverse=r.title=='卫浴'
    turn=pi if reverse else 0
    with at((r.x,0,r.b if reverse else r.t),(0,turn,0)):
        for i in range(3):
            x=(i-1)*1.62
            put(d,'stall',x,.685)
            for j in (-1,1):
                if i and j==-1:continue
                xj=x+.81*j
                box('Powder','858ea0',(xj,1.121,1.239),(.071,1.951,2.195))
                d.solid((xj,1.121,1.239),(.076,1.951,2.195))
                box('Steel',BRIGHT,(xj,1.062,2.351),(.091,2.121,.103))
            a=.71*pi if i==1 else -.47*pi
            with at((x-.728,0,2.322),(0,a if i!=1 else -.06,0)):
                box('Powder','bdc2c9',(.697,1.136,0),(1.401,1.935,.041))
                box('Steel',GREY,(1.237,1.027,.044),(.116,.064,.052))
                d.solid((.697,1.136,0),(1.401,1.935,.056))
        for i in range(2):put(d,'basin',-r.w/2+.154,4.356+i*1.321,Q)
        put(d,'bin',-r.w/2+.478,6.834)
        if reverse:
            for j in range(2):
                v=4.743+1.54*j
                put(d,'shower',r.w/2-.156,v,-Q)
                with at((r.w/2-.82,0,v-.77)):
                    pane(1.459,.119,2.214,2,GREY)
                    d.solid((0,1.142,0),(1.477,2.157,.079))
        elif r.title!='卫生间' or d.code!='B1':
            put(d,'cart',r.w/2-.523,5.449,-Q)
        put(d,'grille',0,1.147,y=H-.076)


def caution(i,p,w,turn=0,depth=.02,h=0):
    with at(p,(0,turn,0)):
        h=h or w
        box('Alloy',NEAR,(0,0,depth*.5),(w+.011,h+.012,depth))
        panel('AtrSignal' if i in (4,5) else 'AtrNotice',WHITE,(0,0,depth+.002),(w,h),datum(i))


def rotate_fan(r=.481,h=.148,c='6f7782'):
    rod('Steel',GREY,(0,0,-.111),(0,0,-.071),r*1.06,26,True)
    rod('Oil','201f29',(0,0,-.074),(0,0,-.044),r,24,True)
    for i in range(8):
        with at(O,(0,0,i*pi*.25)):
            with at((r*.534,0,0),(.51,0,-.084)):
                press('Steel',c,O,(r*.677,r*.252,r*.027),r*.067,r*.006,2)
    rod('Alloy',BRIGHT,(0,0,-.04),(0,0,h*.361),r*.211,16,True)
    rod('Oil',NEAR,(0,0,h*.331),(0,0,h*.374),r*.138,12,True)
    for i in range(1,8):
        ring('Alloy',BRIGHT if i==7 else '585d60',(0,0,h*.46),r*i/7,r*.014 if i<7 else r*.037,22,5)
    for i in range(10):
        with at(O,(0,0,i*tau*.1)):
            rod('Steel',GREY,(0,r*.09,h*.422),(0,r,h*.431),.009,5)
    ring('Alloy',GREY,(0,0,h*.1),r*1.003,r*.041,24,5)

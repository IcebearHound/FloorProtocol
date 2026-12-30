"""B4 — 17, 18, 19.

The first two frames dry on a string in the development room; the third is
already filed in the return corridor. In frame 19 the figure is gone but its
shadow is still in front of the third aperture.
"""
from place import *
from darkroom import developer
from plant import conductor, drain

GILT='c3985f'
DULL='7e5d46'
CHROME='b8b2aa'
WOOD='6e4028'
SHELL='42383b'
COAL='222029'
BLOOD='712023'


def safe_lamp(red=False):
    rod('Alloy','50352b',O,(0,-.393,0),.018,8)
    rod('Alloy',COAL,O,(0,-.074,0),.112,14,True)
    rod('Brass',DULL,(0,-.309,0),(0,-.478,0),.067,12,True)
    lathe('Alloy','502722' if red else '413338',[(-.426,.088,.088),(-.464,.107,.107),(-.624,.29,.29),
          (-.651,.319,.319),(-.673,.309,.309),(-.67,.282,.282),(-.481,.053,.053)],21)
    with at((0,-.656,0),(Q,0,0)):
        ring('Brass',GILT,O,.311,.013,21,6)
        rod('Beacon' if red else 'Lamp','ef2913' if red else 'ffe1a9',(0,0,-.031),(0,0,.007),.272,18,True)
        ball('Beacon' if red else 'Lamp','ff2912' if red else 'ffe2b0',(0,0,.013),(.118,.117,.11),12,6)
        for i in range(4):
            with at(rot=(0,0,i*Q)):
                cable('Steel',CHROME,[(0,.288,0),(0,.207,.069),(0,.11,.138),(0,.077,.143)],.009,6)
        ring('Brass',GILT,(0,0,.141),.077,.009,14,5)


def lighting(d,r):
    red=r.title in ('底片暗室','回执库')
    # The apparent ceiling height of the public bay is lowered by 240 mm;
    # the suspended deflector gives an even brass rim in every repetition.
    forward=r.w>=r.d
    with at((r.x,0,r.z),(0,0 if forward else Q,0)):
        w,b=max(r.w,r.d),min(r.w,r.d)
        for s in BOTH:
            v=(b*.5-.278)*s
            rod('Alloy',DULL,(-w/2+.089,H-.128,v),(w/2-.089,H-.128,v),.053,9)
            for j in range(int(w*.57)):
                x=j*1.731+.784-w/2
                box('Steel',GREY,(x,H-.085,v),(.042,.172,.169))
        n=max(1,round(w/4.624))
        if r.title=='投影复核廊':n=5
        if r.title.startswith('复核 '):n=1
        for i in range(n):
            x=w*((i+.5)/n-.5)
            box('Alloy',SHELL,(x,H-.113,0),(.119,.153,b-.195))
            for v in [-b*.227,b*.227] if b>=7.6 else [0]:
                put(d,'ruby' if red else 'hood',x,v,y=H-.024)
                c='ff3f2e' if red else 'ffd19a'
                e=.844 if red else .731 if i%4!=2 else .413
                if r.title=='投影复核廊':
                    c='ffe2b0';e=1.097
                if r.title=='复核门' and i==1:e=.127
                d.lamp((x,2.338,v),c,e,4.496,'negative' if red else 'slide' if r.title=='投影复核廊' else 'vault')


def photograph(n,p,w,turn=0,lit=False,tilt=0.):
    with at(p,(0,turn,tilt)):
        h=w*.667
        box('Veneer',SHELL,(0,0,.041),(w+.16,h+.16,.082))
        box('Brass',GILT,(0,0,.084),(w+.103,h+.108,.022))
        box('Paper','ebe0cd',(0,0,.094),(w+.079,h+.079,.009))
        panel('AtrHistoric' if n>8 else 'AtrOptics' if lit else 'AtrExpose',WHITE,(0,0,.101),(w,h),service(n%9))
        for s in BOTH:
            box('Alloy','3b2a25',(0,(h*.5+.057)*s,.096),(w+.141,.009,.021))


def photogram(n,p,w,turn=0,tilt=0.):
    with at(p,(0,turn,tilt)):
        h=w*.667
        box('Paper','efe0c7',(0,0,.003),(w+.017,h+.019,.006))
        panel('AtrExpose',WHITE,(0,0,.007),(w,h),service(n))
        for i in BOTH:
            box('Veneer','e3c198',(w*.319*i,h*.499,.018),(.024,.076,.029))
            box('Steel',GREY,(w*.319*i,h*.499,.034),(.028,.013,.007))


def cord(steps):
    # The wet print at the centre hangs a little lower; the wire runs through
    # the clips. These are developed in review order, never a random collage.
    def height(x):return .065*(x*x-1.43)
    cable('Steel',DULL,[(i*.146,height(i*.146),0) for i in range(-9,10)],.006,6)
    for j,n in enumerate(steps):
        x=.838*(j-1)
        photogram(n,(x,height(x)-.224,0),.671,rand(-.131,.123),rand(-.063,.052))


def bath(n):
    rounded('Powder','dfd5ba',(0,.039,0),(.698,.07,.481),.052)
    rounded('Oil','56382a',(0,.074,0),(.653,.013,.438),.039)
    with at((-.004,.084,.006),(0,-.043-.087*(n-1),0)):
        paving('AtrExpose','ddc8aa',O,(.449,.299),service(n))
    for j in range(2):
        s=1 if not j else -1
        rod('Powder','d29d51',(.102,.087,.142),(.329,.136,.154+s*.057),.009,7)


def bottle(x,y,z,scale=1.):
    with at((x,y,z),scale=scale):
        lathe('Oil','563324',[(.277,.023,.023),(.243,.034,.034),(.218,.073,.073),
              (.201,.076,.076),(.024,.077,.077),(.006,.062,.062)],12)
        rod('Rubber',COAL,(0,.258,0),(0,.313,0),.041,10,True)
        rod('Paper','d9c295',(0,.063,0),(0,.193,0),.078,12)
        for j in range(3):
            panel('Powder',BLOOD if not j else COAL,(0,.107+.018*j,.08),(.073,.01))


def enlarger():
    with at((0,1.013,0),scale=.678):
        developer()
    rounded('Powder',COAL,(0,.036,0),(.786,.066,.663))
    rounded('Paper','b9aa8d',(0,.076,.048),(.604,.011,.436))
    paving('AtrOptics',WHITE,(0,.083,.056),(.56,.374),service(4))
    for side in BOTH:
        box('Steel',CHROME,(.353*side,.164,.021),(.018,.331,.437))
        box('Steel',CHROME,(.353*side,.774,-.221),(.049,1.413,.063))
        rod('Steel',GREY,(.353*side,1.368,-.251),(.353*side,1.368,.034),.021,8)
    box('Alloy',SHELL,(0,1.451,-.03),(.812,.141,.166))
    cable('Rubber',COAL,[(.199,1.489,.01),(.401,1.632,-.141),(.448,1.227,-.318),(.374,.469,-.332),
                         (.381,.051,-.339),(.41,0,-.529)],.013,7,smooth=3)


def cassette_wheel(p,r):
    with at(p,scale=r):
        rod('Oil','3c2922',(0,0,-.318),(0,0,-.041),.814,20,True)
        for z in [-.32,0]:
            rod('Alloy',GREY,(0,0,z-.025),(0,0,z+.013),.991,23,True)
            ring('Steel',CHROME,(0,0,z+.018),.949,.034,24,5)
            for i in range(7):
                with at(rot=(0,0,i*tau/7)):
                    rod('Rubber',COAL,(0,.652,z+.011),(0,.652,z+.025),.174,9,True)
                    box('Steel',BRIGHT,(0,.396,z+.024),(.061,.197,.02))
        rod('Brass',COPPER,(0,0,-.413),(0,0,.106),.174,9,True)
        rod('Oil',COAL,(0,0,.107),(0,0,.119),.104,7,True)


def reel_machine():
    box('Alloy',SHELL,(0,.097,0),(.839,.153,.539))
    for s in BOTH:
        box('Rubber',COAL,(s*.281,.044,0),(.148,.081,.481))
        rod('Steel',CHROME,(.119*s,.458,-.021),(.354*s,.817,-.046),.039,8)
        rod('Alloy',COAL,(.345*s,.817,-.046),(.345*s,.817,.181),.057,12,True)
        cassette_wheel((s*.345,.823,.193),.226)
    press('Powder','b5a98d',(0,.378,0),(.566,.482,.442),.078,.015)
    press('Alloy',SHELL,(0,.38,.209),(.419,.302,.061),.067)
    for u in [-1,1]:
        rod('Brass',GILT,(u*.141,.474,.188),(u*.141,.474,.262),.031,9,True)
        cable('Oil',DULL,[(u*.513,.839,.143),(u*.493,.722,.143),(u*.166,.447,.235),
                          (u*.152,.469,.251)],.008,6)
    for j in range(4):
        rod('Alloy',NEAR,(0,.361,.221+j*.046),(0,.361,.248+j*.046),.093-.007*j,13,True)
        ring('Steel',CHROME,(0,.361,.252+j*.046),.089-.007*j,.006,14,5)
    ball('Lamp','ffdfb8',(0,.361,.399),(.067,.067,.031),12,5)
    for side in BOTH:
        for k in range(5):
            box('Alloy',COAL,(side*.285,.311+.039*k,-.023),(.016,.015,.244))


def print_sorter():
    box('Veneer',WOOD,(0,1.068,0),(1.392,2.091,.623))
    for j in range(10):
        for i in range(3):
            x=(i-1)*.441
            y=.169+j*.198
            depth=.324+(.111 if i==2 and j==4 else .052 if j==8 and i==0 else 0)
            box('Veneer','8f6241',(x,y,(depth-.291)*.5),(.422,.183,depth+.313))
            box('Alloy',DULL,(x,y+.032,depth+.012),(.226,.071,.012))
            panel('Paper','e8dbbb',(x,y+.03,depth+.024),(.161,.048))
            for k in range(4):panel('Alloy',SHELL,(x-.053+k*.035,y+.031,depth+.025),(.014,.017))
            box('Brass',GILT,(x,y-.032,depth+.036),(.154,.019,.046))
            for s in BOTH:
                box('Brass',DULL,(x+s*.068,y-.041,depth+.03),(.019,.033,.043))
    box('Veneer',WOOD,(0,2.124,0),(1.451,.069,.708))
    box('Brass',DULL,(0,.049,0),(1.401,.068,.688))


def ruler():
    box('Veneer','996142',(0,1.437,.029),(.262,2.862,.067))
    box('Powder','e7ddc1',(0,1.437,.063),(.217,2.816,.019))
    for j in range(28):
        y=.084+j*.101
        for n in range(5):
            w=.079 if n else .154
            box('Powder',BLOOD if (j//5)%2 else COAL,(.094-w*.5,y+n*.02,.076),(w,.008,.007))
        if j%5==0:panel('Powder',BLOOD,(-.072,y+.04,.074),(.047,.066))
    for s in [0,1]:
        y=.157+s*2.592
        rod('Brass',GILT,(0,y,.078),(0,y,.103),.026,8,True)


def transit():
    top=1.32
    for j in range(3):
        with at(rot=(0,tau*j/3,0)):
            line('Veneer','c18c45',(0,top,.079),(0,.066,.626),.074,.042)
            line('Alloy',SHELL,(0,.676,.346),(0,.027,.65),.048,.074)
            box('Steel',CHROME,(0,.049,.634),(.074,.098,.117))
    rod('Alloy',COAL,(0,1.232,0),(0,1.389,0),.148,16,True)
    rod('Brass',GILT,(0,1.317,0),(0,1.363,0),.17,16,True)
    box('Powder','a66e25',(0,1.488,0),(.241,.21,.153))
    rod('Oil',SHELL,(0,1.574,-.221),(0,1.574,.244),.077,14,True)
    for z in [-.231,-.073,.211]:
        rod('Brass',GILT,(0,1.574,z),(0,1.574,z+.027),.09,12,True)
    ball('Oil','30364b',(0,1.574,.244),(.066,.066,.023),12,5)
    rod('Steel',CHROME,(-.121,1.482,0),(.194,1.482,0),.031,10,True)
    rod('Oil',NEAR,(.159,1.482,0),(.212,1.482,0),.066,12,True)


def lab(d):
    for s in BOTH:
        u=30+5.257*s
        with at((u,0,4.294),(0,-Q*s,0)):
            alcove(d,0,0,w=6.877,h=.939,depth=1.104,metal=True)
            for i in range(3):
                x=(i-1)*1.861
                put(d,'bath_'+str(i),x-.341,.169,y=.939)
                put(d,'bath_'+str((i+1)%3),x+.388,.169,y=.939)
                for j in range(3):
                    bottle(x+.364+j*.206,.943,-.303,rand(.681,.993))
                cable('Steel',CHROME,[(x-.673,.903,-.279),(x-.673,1.407,-.293),
                      (x-.673,1.426,.065),(x-.673,1.286,.124)],.019,9,smooth=3)
                photograph(([4,3,17] if s==1 else [10,4,1])[i],(x,2.036,-.592),1.23,lit=True)
                d.lamp((x,2.11,-.132),'b2bced',.227,1.67,'negative')
            drain(d,0,.956,6.94)
    for i in range(2):
        x=28.661+i*2.567
        alcove(d,x,3.976,w=1.933,h=.841,depth=1.185)
        put(d,'enlarger',x,3.917,y=.841)
        put(d,'stool',x-.219,5.123)
        put(d,'bath_'+str(i),x-.619,4.153,.023,.843,.63)
        put(d,'cup',x+.669,3.817,y=.842)
        d.lamp((x,1.36,4.056),'aba2e9',.323,1.137,'work')
        with at((x,2.166,1.538)):
            cord([0,1,2] if not i else [3,4,3])
            for s in BOTH:
                rod('Alloy',DULL,(s*1.313,.006,0),(s*1.313,1.227,0),.013,8)
    for i in range(3):
        u=27.548+i*2.444
        photograph([9,14,12][i],(u,1.625,.148),1.766)
    put(d,'print_box',33.591,8.413,pi)
    put(d,'cart',26.983,8.191,pi-.124)
    put(d,'clock',31.913,8.847,pi,2.07)
    d.flag('film_18',(30.002,1.646,.336))
    d.flag('darkroom',(29.836,0,5.926))
    d.flag('drying',(28.608,1.742,1.648))


def gallery(d):
    # Separate terminal every five apertures. The mirrored plates beneath the
    # catches belong to the copper release; the numbered plates belong to the room.
    for i in range(5):
        u=8.4+4.8*i
        with at((u,0,21.18)):
            put(d,'check_contact',0,0,label='press_'+str(i))
            put(d,'check_contact_key',0,.436,y=1.054,label='reed_'+str(i))
            d.target('proof_clear_'+str(i),(0,1.054,.444),(.579,.359,.346),'核对投影',reach=2.11)
            d.flag('film_'+str(i),(0,1.773,-.242),span=3.384)
            # The back of each aperture has a spring-loaded developing blind.
            d.piece('check_roll',(0,2.464,-.36),scale=(3.397,.118,1),label='film_blind_'+str(i))
            for s in BOTH:
                box('Steel',DULL,(s*1.718,1.772,-.359),(.041,1.511,.062))
            strip('Brass',GILT,0,1.716,1.023,.053,.016)
            for j in BOTH:
                strip('Brass',GILT,j*.486,1.511,.047,.461,.016)
                rod('Brass',GILT,(j*1.772,.002,1.722),(j*1.772,.026,1.722),.058,9,True)
            box('Steel',SHELL,(0,2.554,.04),(3.605,.148,.267))
            box('Brass',GILT,(0,2.523,.175),(3.591,.029,.013))
            d.lamp((0,2.377,.498),'ffcb77',.571,2.679,'slide')
        if i in (1,3):
            with at((u,0,26.832),(0,pi,0)):
                put(d,'check_cutout',0,0,label='cut_'+str(i))
                put(d,'check_throw',-.482,.299,y=1.421,label='knife_'+str(i))
                d.target('proof_light_'+str(i),(-.482,1.421,.433),(.654,.727,.358),'拉下照明总闸',reach=2.11)
                d.flag('leaflet_'+str(i),(.651,1.667,.118))
                d.solid((-.482,1.418,.159),(.842,1.376,.336),'panel')
                d.lamp((.606,2.298,.381),'ffdfb1',.639,2.43,'work')
                for j in range(3):
                    x=-.482+.133*(j-1)
                    rod('Alloy',CHROME,(x,2.811,.063),(x,H,.063),.036,9)
        else:
            # The three sequential frames are a hint, not a fixed solution.
            photograph(i//2,(u,1.876,26.882),1.571,pi)
            put(d,'double',u,26.441,pi,label='spectator_'+str(i))
        if i<4:
            u+=2.4
            for z in (21.207,26.797):
                box('Veneer',WOOD,(u,1.588,z),(.327,3.167,.201))
                for s in BOTH:
                    box('Brass',GILT,(u+s*.134,1.603,z),(.028,3.179,.218))
                for y in (.158,.433,2.416,2.879):
                    box('Brass',DULL,(u,y,z),(.354,.058,.266))
            box('Alloy',SHELL,(u,3.169,24),(.359,.423,5.713))
            box('Brass',DULL,(u,2.943,24),(.289,.038,5.739))
            strip('Terrazzo',DULL,u,24,.144,5.654,.017)
    for v in [22.966,25.56]:
        ribbon([(6.176,v),(29.837,v)],GILT,.053,.016)
    d.flag('gallery',(6,0,24),Q,pitch=4.8,rows=5)
    d.flag('threshold',(29.886,.008,24),Q)


def bench(d,r):
    i=r.index-9
    with at((r.x,0,21)):
        # The projectionist's side of a real counter. Five different states of
        # the same job. One of the clocks isn't where it used to be.
        alcove(d,0,-.747,pi,w=3.104,h=.974,depth=.647)
        put(d,'reels',-.883,-.756,y=.976,label='beamer_'+str(i))
        put(d,'phone',.883,-.715,pi-.092,y=.978)
        put(d,'check_seat',.194,-1.799,-.128+.075*i)
        if i in (0,3):
            put(d,'lamp',1.314,-.748,pi,.979,.741)
        if i%2:
            put(d,'print_box',-1.724,-3.511,Q)
            put(d,'clock',1.255,-5.846,0,2.087)
            put(d,'tray',-.164,-.803,pi,.976)
        else:
            put(d,'drawers',1.845,-3.406,-Q)
            put(d,'folders',1.812,-3.254,-Q+.138,1.299)
            put(d,'clock',-1.346,-5.842,0,2.021)
            with at((.108,.986,-.73),(0,pi+.286,0)):
                paving('AtrExpose',WHITE,O,(.39,.26),service(5))
        if i==2:photograph(4,(-2.249,1.864,-3.636),1.243,Q,True,-.084)
        else:photograph([10,3,4,12,17][i],(2.264,1.939,-2.361),1.023,-Q)
        d.flag('copy_'+str(i),(.144,0,-1.687))
        d.lamp((-.863,1.468,-.364),'f9db9b',.421,1.831,'slide')


def bridge(d,r):
    if r.title=='水准前廊':
        for x in [2.179,10.814,24.164,34.973]:
            put(d,'ruler',x,9.145)
            benchmark(8,(x+.412,1.486,9.129),.327)
        put(d,'initial',13.199,9.154,y=1.875,label='plate_start')
        photograph(6,(16.953,1.871,9.131),1.077)
        photograph(8,(28.474,1.914,9.131),1.031)
        sign('↑原路返回',(15.03,1.951,11.843),pi,1.423)
        sign('复核门',(.144,1.988,10.497),Q,1.42)
        put(d,'clock',41.873,10.476,-Q,1.932)
        put(d,'camera',41.788,10.857,-Q,2.55)
        for x in (6,15,21,30,39):
            for s in BOTH:
                strip('Brass',GILT,x+s*.452,10.224,.036,1.857,.008)
        for j in range(82):
            x=.675+j*.5
            strip('Powder','b5a195',x,11.424,.024,.191 if j%10 else .343,.009)
        d.flag('proof_lobby',(15,0,10.484))
        d.flag('grade',(13.199,1.875,9.196))
    elif r.title=='底片内廊':
        for j in range(6):
            u=8.4+4.8*j
            if j==4:continue
            if j==5:u=33.432
            with at((u,2.276,12.224)):cord([3,4,j%3])
            for x in [-1.307,1.307]:
                rod('Steel',DULL,(u+x,2.266,12.235),(u+x,2.492,12.134),.019,8,True)
        put(d,'cart',20.633,12.58,.03)
        put(d,'print_box',6.612,13.457,Q)
        put(d,'print_box',35.436,13.478,-Q)
        photograph(17,(27.433,1.686,12.14),1.346)
        d.flag('staff_negative',(28.779,0,13.531))
    elif r.title=='回程廊':
        for j,n in enumerate([0,1,2]):
            photograph(n,(41.87,1.816,22.96-j*3.412),2.153,-Q)
        put(d,'clock',39.224,26.858,pi,2.128)
        put(d,'urn',40.901,26.393)
        put(d,'print_box',36.628,16.241,Q)
        put(d,'cart',36.586,18.459,Q+.274)
        pendant('↑原路返回',38.978,19.347,w=1.718)
        for x in [38.813,39.058]:
            strip('Brass',DULL,x,18.114,.033,11.947,.01)
        d.flag('frame_19',(41.788,1.821,16.149),-Q)
        d.flag('post',(39,0,23.851))
    elif r.title=='复核门':
        for j in range(3):
            x=.113
            v=14.978+3.293*j
            photograph([9,16,11][j],(x,1.946,v),1.884,Q)
        put(d,'ruler',5.839,17.632,-Q)
        put(d,'print_box',5.423,13.719,-Q)
        put(d,'clock',4.075,26.857,pi,2.177)
        put(d,'double',.571,23.913,Q)
        pendant('投影复核廊',3.121,19.187,pi,'水准前廊',1.641)
        ribbon([(3,12.176),(3,24),(5.821,24)],GILT,.055)
        d.flag('first',(3.227,0,24),Q)


def shelf(d,r):
    if r.title=='原件留存':
        for x,a in [(36.627,Q),(41.393,-Q)]:
            filing(d,x,4.334,5,a,'print_box',1.486)
        desk(d,39.036,2.244,0,'records')
        photograph(13,(39,1.887,.152),1.729)
        photograph(5,(40.921,1.731,8.866),1.443,pi)
        put(d,'cart',37.833,5.611,Q-.084)
        d.flag('original',(39,0,5.459))
    elif r.title=='回执库':
        filing(d,30.588,17.728,3,Q,'print_box',1.481)
        filing(d,35.347,17.783,3,-Q,'print_box',1.481)
        desk(d,32.878,18.093,0,'watch')
        put(d,'angle',31.66,20.743,pi,1.053,.892)
        put(d,'clock',31.552,15.133,y=2.441)
        d.flag('clerk_2',(32.985,0,19.961))
        d.lamp((32.123,1.899,20.583),'ff7950',.443,2.23,'negative')
    elif r.title=='总闸间':
        conductor(d,(21.159,0,.873),0,4)
        put(d,'rack',23.338,3.727,-Q)
        put(d,'rack',23.338,4.855,-Q)
        desk(d,19.943,5.162,Q,'watch')
        put(d,'check_cutout',18.192,3.194,Q,label='master_switch')
        put(d,'check_throw',18.491,3.676,Q,1.421,label='master_throw')
        d.flag('master',(18.647,1.429,3.676),Q)
        d.target('proof_light_main',(18.614,1.429,3.676),(.562,.644,.314),'拉下照明总闸',Q,reach=2.11)
        photograph(7,(23.864,1.777,6.819),1.612,-Q)
        put(d,'toolbox',22.241,6.019,-.351)
        d.lamp((18.717,2.237,3.523),'ffd89e',.632,2.478,'work')
    elif r.title=='底联签收室':
        for i in range(3):
            record_case(d,'carbon_'+str(i),31.125+1.875*i,26.879,pi)
        d.flag('shears',(35.839,1.573,22.011),-Q)
        d.flag('meal',(30.161,1.517,22.011),Q)
        d.solid((30.324,1.312,22.011),(.363,.118,1.187),'shelf')
        # Mounts clear the sliding gate to the west and the hinged leaves to the east.
        for x in (30.131,35.869):
            for i in range(2):
                copper=(x,2.288,21.679+i*.139)
                rod('Brass',GILT,(x,1.953,copper[2]),(x,H,copper[2]),.018,9)
                for h in (2.291,2.693,3.107):
                    box('Steel',DULL,(x,h,copper[2]),(.08,.043,.072))
            box('Alloy',NEAR,(x,1.661,22.011),(.059,1.443,1.742))
            box('Brass',GILT,(x,2.213,22.011),(.096,.074,1.737))
            box('Dial','ffce87',(x,2.164,22.011),(.107,.021,1.693))
        sign('底联签收室',(33,3.081,21.162),width=1.857)
        for x in [31.471,34.522]:
            strip('Brass',GILT,x,22.568,.048,1.879,.011)
        strip('Brass',GILT,33.,23.524,3.093,.054,.011)
        d.flag('choice',(33.008,0,23.07))
    elif r.title=='沉降观测梯':
        for s in BOTH:
            x=6+4.159*s
            put(d,'transit',x,4.766,-s*Q+.067)
            put(d,'ruler',x,.113)
            photograph(16 if s==1 else 10,(x,1.943,8.867),1.271,pi)
            bench_x=6+5.157*s
            with at((bench_x,0,2.831),(0,-s*Q,0)):
                alcove(d,0,0,w=2.291)
                put(d,'lamp',.659,.06,y=.826)
                folder(4,(-.643,.825,-.016),.139)
                d.lamp((.562,1.337,.339),'ffbf89',.395,2.357,'work')
            d.lamp((x,2.109,5.258),'eca864',.678,3.741,'landing')
            put(d,'hood',x,5.249,y=3.314)
        d.flag('sounding',(6.,0,6.28),pi)
        d.flag('rim',(6.,0,7.864))
        benchmark(6,(6,1.887,.146),.604)


def dress(d,r):
    if r.title=='底片暗室':lab(d)
    elif r.title=='投影复核廊':gallery(d)
    elif r.symbol=='counter':bench(d,r)
    elif r.title in ('水准前廊','底片内廊','回程廊','复核门'):bridge(d,r)
    else:shelf(d,r)


SIZES.update(print_box=(1.419,2.168,.723),transit=(.829,1.713,.824))
DIES={'ruby':lambda:safe_lamp(True),'hood':safe_lamp,'reels':reel_machine,
      'ruler':ruler,'transit':transit,'print_box':print_sorter,'enlarger':enlarger}
DIES.update({'bath_'+str(i):lambda i=i:bath(i) for i in range(3)})

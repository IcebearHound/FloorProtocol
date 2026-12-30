"""Night reception, kitchen, sleepers. A last warm stop before the descent."""
from place import *
import medical
from fabric import lintel
from plates import rect as panel_crop

NUT='8e5134'
SOUP='af3b26'
BLUE_RIM='253b5b'
CROCK='f9ecd4'
FLINT='343037'
PARCHMENT='d6c698'
GOLD='d69943'


def card(i,x,y,z,w,turn=0,paper=False):
    with at((x,y,z),(0,turn,0)):
        if not paper:
            press('Veneer',NUT,(0,0,.026),(w+.081,w*.667+.082,.052),.02)
            press('Alloy','565057',(0,0,.054),(w+.027,w*.667+.023,.017),.017)
        panel('AtrCanteen',WHITE,(0,0,.003 if paper else .064),(w,w*.667),service(i))


def checkup(n,p,w,yaw=0):
    """Equal-square medical and custody prints, hung from the finished face."""
    with at(p,(0,yaw,0)):
        box('Veneer','554435',(0,0,.016),(w+.031,w+.031,.033))
        box('Alloy','b7b3af',(0,0,.034),(w+.012,w+.012,.008))
        panel('AtrCheckup',WHITE,(0,0,.039),(w,w),panel_crop(n,[0,512,1024,1536],[0,512,1024],6))


def wrap(i):
    x=.5*(i%2);y=.5*(i//2)
    return (x+.007,y+.007,x+.493,y+.493)


def washed(style):
    # Draped corners, separately turned cuff, a pressed seam along the short end.
    def edge(u):
        t=(u-.5)*1.69
        v=min(1.,max(0.,(abs(t)-.478)/.355))
        return (1 if t>0 else -1)*(min(abs(t),.478)+.083*sin(v*1.58)),v
    def cloth(u,v):
        x,e=edge(u)
        t=v*1.791
        z=t-.462+.013*cos(17*x)*cos(11*v)
        hem=max(0.,(z-.934)/.401)
        flutter=.012*cos(16*v+4*x)+.005*sin(42*x+4*v)+.007*sin(7*x+21*v)
        if hem:z=.934+.079*sin(hem*2.01)
        y=.713-.061*x*x+flutter-.264*max(e**1.56,hem**1.34)
        z+=.018*cos(38*x)*hem
        x+=.018*sin(32*v)*e
        return (x,y,z)
    grid('AtrBlanket',WHITE,(34,24),cloth,wrap(style))
    # Return lip on the hanging edges and the cream top sheet.
    for side in [-1,1]:
        cable('Fibre','876453' if style else '425876',
              [cloth(0 if side<0 else 1,i/24.) for i in range(25)],.009,5)
    cable('Fibre',BONE,[cloth(i/34.,1.) for i in range(35)],.006,5)
    grid('AtrBlanket','f9f1e9',(34,7),
         lambda u,v:(lambda x,y,z:(x,y+.012,z))( *cloth(u,v*.099) ),wrap(3))
    cable('Fibre','cabaad',[(x,y+.016,z) for x,y,z in [cloth(i/34.,.099) for i in range(35)]],.013,6)


def sleeper(style):
    # Painted tubular steel cot. The eye in the sleep shot is on the pillow side.
    rim='675d56' if style else BLUE_RIM
    for s in BOTH:
        x=.503*s
        box('Powder',rim,(x,.449,0),(.054,.117,2.076))
        box('Alloy',BRIGHT,(x,.463,0),(.057,.019,1.98))
        z=1.049*s
        y=1.121 if s<0 else .829
        cable('Oil',rim,[(-.517,.061,z),(-.517,y-.044,z),(-.503,y,z),(.506,y,z),
                         (.517,y-.044,z),(.517,.061,z)],.034,12,smooth=2,caps=True)
        for i in BOTH:
            rod('Rubber',FLINT,(i*.517,.005,z),(i*.517,.088,z),.041,10)
        for j in range(-3,4):
            rod('Powder',rim,(j*.134,.418,z),(j*.134,y-.023,z),.013,8)
        box('Powder',rim,(0,.42,z),(1.058,.086,.069))
    box('Veneer',NUT,(0,.425,0),(1,.034,2.01))
    with at((0,.539,0),(-Q,0,0)):
        press('AtrBlanket',WHITE,O,(1.047,2.013,.191),.077,.063,4,wrap(2))
    # Lumpy pillow with a pinched border rather than a box.
    def pillow(u,v):
        t=(u-.5)*2; b=(v-.5)*2
        curve=(1-t**4)*(1-b**4)
        return (t*(.378+.032*b*b),.655+.135*curve+.008*cos(t*14+b),b*(.188+.04*t*t)-.721)
    grid('AtrBlanket',WHITE,(17,14),pillow,wrap(3))
    for j in (0,1):
        cable('Fibre','c7bfb0',[pillow(i/16,j) for i in range(17)],.011,6)
    for side in BOTH:
        grid('AtrBlanket','d9d4cc',(13,3),
             lambda u,v:(lambda x,y,z:(x,.633+v*(y-.633),z))(*pillow(u,.5+side*.5)),wrap(3))
    washed(style)
    # Old fibreboard trunk beneath the bed, with nickel clasps.
    box('Veneer','845438',(0,.205,-.135),(.821,.279,.592))
    for s in BOTH:
        box('Alloy',GREY,(s*.274,.244,.165),(.079,.109,.014))
        box('Brass',COPPER,(s*.274,.229,.177),(.038,.038,.017))
    box('Veneer',FLINT,(0,.263,.165),(.817,.007,.004))


def heater():
    for j in range(12):
        with at(((j-5.5)*.107,.526,.139)):
            press('Powder','ded0b2',O,(.064,.747,.135),.019,.016)
            box('Alloy','bab3ac',(0,0,.073),(.018,.611,.018))
    for h in [.211,.808]:rod('Oil','d9b58d',(-.729,h,.142),(.689,h,.142),.047,12)
    cable('Steel','8f7b6d',[(-.816,.016,.14),(-.816,.808,.14),(-.668,.808,.14)],.035,10,smooth=2)
    rod('Alloy',GREY,(-.831,.724,.137),(-.831,.724,.242),.026)
    ring('Powder',SOUP,(-.831,.724,.249),.063,.015,12,6)
    for s in BOTH:box('Alloy',GREY,(s*.43,.124,.139),(.072,.232,.127))


def kettle():
    lathe('Steel','c9b8a3',[(.367,0,0),(.368,.103,.103),(.349,.117,.117),(.296,.118,.118),
                          (.264,.16,.16),(.076,.18,.18),(.026,.155,.155),(.024,0,0)],21)
    for y in [.052,.261]:
        with at((0,y,0),(Q,0,0)):ring('Alloy',GREY,O,.164,.009,20,6)
    rod('Rubber',NEAR,(0,.367,0),(0,.398,0),.037,9,True)
    cable('Steel',BRIGHT,[(-.127,.133,0),(-.215,.185,0),(-.251,.314,0),(-.299,.351,0)],.037,12,smooth=2)
    rod('Rubber',NEAR,(-.294,.348,0),(-.301,.354,0),.031,11,True)
    cable('Alloy',BRIGHT,[(0,.261,-.133),(0,.524,-.152),(0,.559,-.124),
                          (0,.559,.124),(0,.521,.152),(0,.26,.133)],.018,9,smooth=2)
    rod('Rubber',FLINT,(0,.559,-.104),(0,.559,.104),.031,10,True)


def trunk(kind):
    # Personal effects in transit. Tag tied through the handle.
    paint=['8b4a2d','303952','8a6338','89705a'][kind]
    depth=.229
    press('Powder' if kind==1 else 'Veneer',paint,(0,.266,0),(.759,.493,.428),.038,.02,4)
    box('Veneer',FLINT,(0,.391,0),(.759,.013,.43))
    for s in BOTH:
        x=s*.278
        for z in [-.212,.212]:
            box('Brass',COPPER,(x,.357,z),(.064,.151,.014))
            press('Alloy',GREY,(x,.323,z),(.047,.073,.027),.008)
        for y in [.052,.491]:box('Alloy',GREY,(s*.35,y,0),(.056,.043,.411))
        box('Veneer','553223',(s*.193,.272,.213),(.063,.438,.024))
        box('Veneer','6a4332',(s*.193,.512,0),(.063,.019,.389))
    cable('Rubber',NEAR,[(-.102,.289,.218),(-.102,.296,.311),(.102,.296,.311),(.102,.289,.218)],
          .018,9,smooth=2)
    with at((-.154,.192,.261),(0,-.326,.281)):
        box('Paper',BONE,(0,0,0),(.164,.109,.004))
        panel('AtrCanteen',WHITE,(0,0,.003),(.163,.107),service(0))
        rod('Fibre',BONE,(-.073,.014,.004),(-.005,.119,-.022),.003,5)
    if kind==2:card(1,.28,.17,depth,.134,0,True)


def consignment(produce=False):
    for y in [.116,.876,1.658,2.421]:
        box('Alloy','746d68',(0,y,0),(2.683,.071,.719))
        box('Powder','e3b77e',(0,y,.36),(2.611,.026,.006))
    for x in [-1.318,0.,1.318]:
        for z in [-.348,.348]:
            box('Steel','7b808e',(x,1.237,z),(.062,2.461,.06))
            for y in [.116,.872,1.66]:
                rod('Steel',BRIGHT,(x,y,z),(x,y,z+.046),.013,6,True)
    for j in range(3):
        for s in BOTH:
            with at((s*.621,.152+.771*j,-.048),(0,rand(-.13,.13),0)):
                if produce:
                    if j==2:
                        press('Steel',BRIGHT,(0,.247,0),(.901,.446,.512),.027)
                        box('Alloy',NEAR,(0,.426,.264),(.882,.017,.017))
                        box('Alloy',BRIGHT,(0,.456,0),(.954,.041,.553))
                        card(8,.035,.259,.264,.201,paper=True)
                    elif j==1:
                        for i in range(4):
                            with at(((i-1.5)*.255,.002,.041)):
                                enamel(6+i%2)
                    else:
                        tureen()
                elif j==2 or (s>0 and j==1):
                    box('Paper','b88854',(0,.287,0),(.84,.571,.532))
                    box('Powder','754f35',(0,.287,.269),(.077,.57,.006))
                    card(1,.187,.279,.27,.236,paper=True)
                else:trunk(1 if s<0 and j==0 else 0)


def enamel(depth=0):
    for i in range(depth+1):
        with at((0,.032*i,0)):
            lathe('Powder',CROCK,[(.021,0,0),(.025,.047,.047),(.107,.116,.116),
                                    (.109,.123,.123),(.054,.102,.102),(.015,.058,.058),
                                    (0,.047,.047)],17)
            with at((0,.106,0),(Q,0,0)):ring('Powder',BLUE_RIM,O,.121,.006,16,5)


def relish():
    box('Veneer',NUT,(0,.016,0),(.416,.031,.201))
    for i in BOTH:
        x=i*.126
        with at((x,0,0)):
            lathe('Oil','6c190d' if i==1 else '35252a',[(.257,.024,.024),(.219,.024,.024),
                  (.181,.051,.051),(.049,.051,.051),(.029,.047,.047)],14)
            rod('Powder',SOUP if i==1 else GOLD,(0,.246,0),(0,.282,0),.029,12,True)
            rod('Paper',BONE,(0,.067,0),(0,.164,0),.054,12)
            panel('Powder','ba3324',(0,.129,.056),(.052,.029))
    rod('Powder',SOUP,(0,.029,0),(0,.188,0),.055,12,True)
    for i in range(9):
        x=rand(-.038,.039);z=rand(-.021,.021)
        rod('Veneer',PARCHMENT,(x,.182,z),(1.37*x,rand(.267,.311),1.34*z),.006,6,True)


def tureen():
    lathe('Steel','bbb7b7',[(.543,0,0),(.531,.273,.273),(.495,.341,.341),
                             (.476,.351,.351),(.458,.328,.328),(.021,.313,.313)],24)
    for s in BOTH:
        x=s*.317
        cable('Alloy',GREY,[(x,.341,-.119),(s*.433,.376,-.119),(s*.433,.376,.119),(x,.341,.119)],.021,8,smooth=2)
        rod('Rubber',FLINT,(s*.428,.377,-.08),(s*.428,.377,.08),.024)
    with at((0,.461,0),(Q,0,0)):ring('Steel',BRIGHT,O,.338,.015,23,5)
    rod('Rubber',FLINT,(0,.54,0),(0,.585,0),.057,12,True)


def diner():
    for s in BOTH:
        for j in BOTH:
            x=s*.162;z=j*.147
            rod('Steel',GREY,(x,.433,z),(x*1.18,.023,z*1.16),.018,9)
            rod('Rubber',FLINT,(x*1.18,.013,z*1.16),(x*1.18,.072,z*1.16),.022,8,True)
        rod('Steel',GREY,(s*.179,.176,-.16),(s*.179,.176,.16),.011,7)
        rod('Steel',GREY,(s*.162,.383,-.147),(s*.162,.79,-.222),.017,8,True)
        box('Veneer','b7552e',(0,.434,s*.102),(.426,.045,.197))
    rod('Alloy',NEAR,(-.198,.146,-.005),(.198,.146,-.005),.016,8)
    with at((0,.743,-.206),(-.143,0,0)):
        press('Veneer','c66b3f',O,(.457,.187,.046),.034)
        for s in BOTH:rod('Brass',COPPER,(s*.162,0,.018),(s*.162,0,.026),.014,8,True)


DIES={'bunk':lambda:sleeper(0),'tartan':lambda:sleeper(1),'radiator':heater,'kettle':kettle,
      'diner':diner,'pantry':lambda:consignment(True),'consignment':consignment,'crockery':lambda:enamel(6),'sauces':relish,'soup':tureen}
DIES.update({'trunk_'+str(i):lambda k=i:trunk(k) for i in range(3)})
SIZES.update({'diner':(.443,.792,.438),'pantry':(2.695,2.466,.757),'radiator':((-.042,.467,.133),(1.473,.929,.281)),'bunk':(1.11,.823,2.165),
              'tartan':(1.11,.823,2.165),'consignment':(2.695,2.466,.757)})
SIZES.update({'trunk_'+str(i):(.771,.511,.533) for i in range(3)})


def sandal(side):
    # A curved canvas strap, a dark red insole and the laminated rubber edge.
    def shape(u,v):
        a=u*pi
        return (-.065*cos(a),.038+.065*sin(a)*(.864+.136*v),-.107+v*.1+.014*side*cos(a))
    with at(O,(-Q,0,0)):
        press('Rubber',FLINT,(0,0,.015),(.136,.301,.033),.057,.009,4)
        press('Oil','5d3938',(0,0,.033),(.132,.299,.008),.053,.007,4)
    grid('AtrBlanket',WHITE,(12,4),shape,wrap(1))
    for s in (0,1):
        cable('Fibre',BONE,[shape(j/12,s) for j in range(13)],.004,5)


def dorm(d,r):
    # Same clear aisle to either side and full rotation clearance at the door.
    left=r.l==0
    with at((r.x,0,r.t)):
        for row,z in enumerate([6.31,1.718]):
            for col,s in enumerate(BOTH):
                i=row*4+(0 if left else 2)+col
                key='sleep' if i==0 else 'safe_bed_'+str(i)
                x=1.983*s
                put(d,'tartan' if i in (2,5,7) else 'bunk',x,z,label='cot_'+str(i))
                d.flag('pillow_'+str(i),(x,.824,z))
                d.target(key,(x,.747,z),(1.336,.613,2.329),'铺位 %02d · 休息'%(i+1),slot=i)
                put(d,'bedside',x+s*.969,z-.704)
                put(d,'cup',x+s*.881,z-.541,y=.857)
                if i%3==0:folder(3,(x+s*.914,.845,z-.701),.238,w=.161)
                for j in BOTH:
                    with at((x+j*.091,.01,z+1.355+.037*j),(0,.113*j,0)):
                        sandal(j)
                with at((x,0,z-1.264)):
                    # Mid-room headboards are attached to a continuous power rail.
                    if not row:
                        box('Veneer','966847',(0,.765,0),(3.122,1.504,.111))
                        box('Alloy','b09876',(0,1.521,0),(3.151,.045,.139))
                        box('Powder',BONE,(0,1.314,.063),(3.081,.131,.027))
                        d.solid((0,.74,0),(3.133,1.504,.142),'bedhead')
                        for j in BOTH:
                            box('Alloy',NEAR,(j*1.466,1.013,0),(.044,2.018,.077))
                            box('Steel',GREY,(j*1.466,.04,0),(.116,.067,.53))
                        box('Alloy',NEAR,(0,2.019,0),(2.984,.043,.078))
                        box('Powder',BONE,(0,1.944,.053),(.876,.077,.158))
                    else:
                        box('Alloy',NEAR,(0,1.171,-.23),(1.673,.153,.152))
                        box('Powder',BONE,(0,1.182,-.13),(1.668,.11,.097))
                        # The working batten clips to the power chase at runtime.
                    for j in BOTH:
                        outlet=(.667*j,1.307,.09) if not row else (.667*j,1.189,-.078)
                        with at(outlet):
                            box('Powder','e5d9c3',O,(.105,.088,.016))
                            for t in BOTH:box('Rubber',FLINT,(.017*t,.014,.009),(.008,.016,.003))
        put(d,'radiator',0,.15)
        put(d,'radiator',3.849,3.779,-Q)
        checkup(5,(0,1.913,.114),.945)
        board((-3.866,1.66,3.742),Q)
        put(d,'clock',2.233,11.84,pi,y=2.139)
        filing(d,-1.961,11.475,2,pi,'locker')
        filing(d,2.026,11.475,2,pi,'locker')
        for j in BOTH:put(d,'trunk_'+str(2 if j<0 else int(left)),j*2.638,10.219,pi+rand(-.19,.167))
        put(d,'urn',3.418 if not left else -3.418,9.116)
        put(d,'bin',3.488 if not left else -3.488,8.424)
        for j in BOTH:
            v=7.716
            with at((j*3.837,0,6.651),(0,-Q*j,0)):
                box('Veneer',NUT,(0,1.617,0),(1.425,.111,.031))
                for k in range(5):
                    u=.276*(k-2)
                    cable('Brass',COPPER,[(u,1.617,.01),(u,1.53,.107),(u,1.662,.129)],.012,7,smooth=2)
                with at((-.303,1.273,.134),(0,.084,.023)):
                    press('AtrBlanket',WHITE,O,(.277,.691,.032),.017,.008,3,wrap(2 if j>0 else 3))


def chute(d,w):
    # x=51, facing the dining room. The 2012 mm heated slide drops BETWEEN
    # the worktops, leaving headroom for serving through the glass.
    with at((51,0,4.35),(0,-Q,0)):
        lintel(d,w,2.739,BLUE_RIM)
        box('Powder','dac19b',(0,.432,0),(w,.812,1.063))
        box('Steel',GREY,(0,.064,0),(w,.116,1.089))
        for i in range(15):
            box('Veneer','856041',((i-7)*.289,.487,.54),(.052,.66,.02))
        box('Alloy',FLINT,(0,.819,0),(w,.038,1.086))
        for s in BOTH:
            u=s*(w*.25+.508)
            box('Steel',BRIGHT,(u,.891,0),(w*.5-1.019,.116,1.156))
            with at((s*(w*.25+.569),0,0)):
                pane(w*.5-1.137,.963,2.734,-1,BLUE_RIM)
            box('Alloy',BLUE_RIM,(s*1.176,1.845,0),(.058,1.759,.084))
            put(d,'crockery',u,.345,y=.953)
            put(d,'cup',u-.212,-.249,y=.957)
        pane(2.269,2.014,2.733,-1,BLUE_RIM)
        box('Steel','a0a6ae',(0,2.023,0),(2.338,.081,.139))
        box('Powder','664433',(0,2.693,.345),(w,.083,.902))
        box('Lamp','fff1d6',(0,2.638,.66),(w*.87,.034,.091))
        d.solid((0,.479,0),(w,.946,1.161),'pass')
        d.solid((0,2.384,0),(w,.747,.106),'glass')
        for s in BOTH:d.solid((s*1.658,1.438,0),(.984,1.039,.096),'glass')
        d.target('meal',(0,1.135,.312),(1.947,.799,.752),'配餐台 · 领取夜饭')
        d.flag('service',(0,0,0))
        d.flag('actor_2',(0,0,-1.026))
        d.lamp((0,2.321,.682),'ffd394',.977,3.181,'work')


def supper(d):
    chute(d,d.windows[0].w)
    card(4,50.864,1.628,1.175,1.703,-Q)
    card(5,50.865,1.928,7.831,1.536,-Q)
    card(3,44.857,1.91,.133,2.747)
    card(6,36.138,1.968,9.736,1.727,Q)
    put(d,'basin',36.129,9.71,Q)
    put(d,'cooler',36.483,8.461,Q)
    put(d,'bin',36.502,10.709)
    put(d,'bin',50.431,7.451)
    alcove(d,50.268,8.349,-Q,1.14,.815,.93,True)
    for z in [8.118,8.576]:put(d,'crockery',50.293,z,-Q,.825)
    put(d,'radiator',37.807,.155)
    put(d,'radiator',40.181,.155)
    put(d,'drinks',48.863,.699,-.071)
    put(d,'extinguisher',49.965,.426)
    put(d,'clock',46.583,11.814,pi,2.13)
    for col,x in enumerate([38.604,42.332,46.097]):
        for row,z in enumerate(([2.077,5.835,9.105] if col!=1 else [2.077,6.153])):
            main=row==1 and col==1
            alcove(d,x,z,0,2.212,.799,1.36,False)
            with at((x,0,z)):
                put(d,'sauces',.735,-.052,rand(-.173,.17),.801)
                if main:
                    d.flag('setting',(0,.805,.341))
                    d.target('safe_meal_table',(0,.886,.06),(1.913,.417,1.327),'空座 · 坐下用餐')
                    d.lamp((0,2.176,.227),'ffcd8c',.627,2.497,'work')
                elif (col+row)%2==0:
                    with at((-.564,.801,-.312),(0,.116,0)):
                        enamel(0)
                        for j in BOTH:rod('Veneer',NUT,(j*.012-.18,.01,.147),(j*.012+.083,.01,.186),.005,6)
                for s in BOTH:
                    for j in BOTH:
                        if main and j<0: continue
                        put(d,'diner',(.742 if main else .578)*j,s*(1.035+rand(-.094,.117)),(0 if s<0 else pi)+rand(-.329,.174))
                if main:put(d,'diner',.051,-1.084,.029,label='unclaimed')
    ribbon([(43.072,10.992),(47.978,10.992),(47.978,4.35),(49.647,4.35)],'b35f2e',.044)
    arrow(49.218,4.354,-Q,'b06336')


def galley(d,r):
    if r.title=='配餐间':
        for n in range(3):put(d,'check_cold',58.979,8.667+n*.935,-Q)
        alcove(d,55.046,11.154,pi,4.846,.909,.937,True)
        for j in range(5):
            put(d,'crockery',53.113+j*.407,11.15,pi,.913)
        put(d,'kettle',56.276,11.096,pi-.267,.91)
        put(d,'cart',52.114,8.226)
        put(d,'bin',57.905,11.462)
        card(8,56.618,1.766,11.849,1.11,pi)
        return
    # Laundry sink, draining board and stock pots under a working extractor.
    # Stainless backsplash supporting the live ledger and the thirteen-cup
    # rail. Keep the kitchen pass open on both sides of the cook.
    with at((53.946,0,4.914),(0,-Q,0)):
        box('Powder','dfd8cb',(0,1.263,0),(3.951,2.521,.063))
        for s in BOTH:box('Steel',GREY,(s*1.997,1.319,0),(.055,2.649,.087))
        box('Steel',GREY,(0,2.609,0),(4.049,.124,.126))
        d.solid((0,1.316,0),(4.017,2.635,.088),'wall')
    for x in [52.076,53.024,53.966]:put(d,'basin',x,.135)
    card(6,53.053,2.239,.143,1.049)
    for j in range(2):put(d,'pantry',57.696,.611+j*1.155)
    alcove(d,59.237,4.716,-Q,4.537,.901,1.033,True)
    for i in range(4):
        with at((59.167,.915,3.038+i*1.101)):
            rod('Rubber',NEAR,(0,0,0),(0,.062,0),.378,16,True)
            put(d,'soup' if i<3 else 'kettle',0,0,-Q,.067)
    with at((59.162,0,4.741),(0,-Q,0)):
        box('Alloy',GREY,(0,2.849,0),(4.486,.839,1.066))
        box('Steel',BRIGHT,(0,2.446,.035),(4.583,.179,1.331))
        box('Lamp','fff5e2',(0,2.333,.384),(4.157,.041,.088))
        for j in range(3):
            u=(j-1)*1.484
            box('Rubber',NEAR,(u,2.316,-.11),(1.377,.096,.751))
            for k in range(18):
                box('Alloy',BRIGHT,(u+(k-8.5)*.073,2.25,-.112),(.047,.067,.699))
    alcove(d,55.675,4.39,0,2.627,.913,1.342,True)
    put(d,'soup',56.333,4.391,0,.916)
    put(d,'crockery',54.803,4.055,0,.915)
    put(d,'sauces',55.183,4.749,.146,.918)
    put(d,'cart',52.231,6.914,pi)
    put(d,'extinguisher',54.273,6.991)
    put(d,'bin',57.518,6.928)
    put(d,'hydrant',57.708,7.351,pi)
    d.lamp((58.532,2.196,4.823),'f6f5ee',.847,3.623,'work')


def luggage(d,r):
    t=r.title
    if t=='行李寄存':
        for x in [1.744,4.541,7.338,10.135]:
            for z,turn in [(.0,0),(4.267,0),(8.991,pi),(13.821,pi)]:
                if z in (4.267,8.991) and x in (1.744,7.338):continue
                put(d,'consignment',x,15.665+z,turn)
        for i in range(3):
            put(d,'trunk_'+str(i),1.491+i*.863,26.144,pi+rand(-.189,.16))
        put(d,'hydrant',.148,19.909,Q)
        put(d,'cart',10.794,21.073,-Q)
        pendant('行李寄存',6.623,22.478,0,'行李寄存')
        card(1,.132,1.687,25.376,1.227,Q)
    elif t=='01 行李登记':
        d.target('register',(18,1.217,22.764),(1.749,.738,.701),'行李登记 · 核对副联')
        d.flag('actor_0',(17.808,0,21.623))
        d.flag('register',(18,1.063,22.498))
        queue(d,18,22.597,1,NUT)
        put(d,'phone',16.184,22.227,pi,1.03)
        put(d,'binders',19.953,22.273,pi+.067,1.026)
        put(d,'lamp',15.544,22.723,.151,1.027)
        put(d,'tray',20.672,22.724,.009,1.026)
        d.lamp((15.618,1.397,22.81),'ffbb69',.43,2.178,'work')
        desk(d,21.714,17.008,0,'records')
        filing(d,15.514,15.548,3)
        filing(d,23.494,20.368,2,-Q,'deposit')
        put(d,'trunk_0',13.19,21.856,pi)
        put(d,'trunk_1',14.038,21.681,pi+.053)
        card(2,12.161,1.799,21.101,1.117,Q)
        put(d,'clock',21.031,15.178,0,2.194)
    elif t=='行李等候':
        for x in [14.099,17.11,20.082]:
            put(d,'bench',x,29.417,pi)
        put(d,'double',12.627,26.87,Q)
        put(d,'radiator',12.172,24.272,Q)
        put(d,'trunk_2',13.213,25.705,.349)
        put(d,'trunk_0',22.998,29.246,pi-.115)
        board((12.135,1.797,27.001),Q)
        sign('行李寄存',(16.948,1.945,29.856),pi,width=1.72)
        station(4,(22.775,1.633,22.653),.739)
        strip_metal(d,16.823,24.456,2.313,Q)
        strip_metal(d,19.233,24.456,2.313,Q)
        put(d,'bin',21.839,29.457)
        put(d,'cooler',23.565,23.367,-Q)


def consultation(d,r):
    if r.title=='候诊':
        for x in [38.921,42.081,45.174,48.261,51.317,54.542,57.613]:
            put(d,'bench',x,29.471,pi)
        for x in [46.201,49.176]:
            put(d,'bench',x,23.108)
        put(d,'bench',59.433,25.56,-Q)
        put(d,'bin',59.347,27.386)
        put(d,'cooler',38.261,23.126)
        for x in [39.601,48.196,56.932]:
            board((x,1.895,29.848),pi)
        pendant('02 医务检查',41.072,24.416,0,'↑安置区',1.836)
        checkup(0,(47.76,1.951,22.613),1.218)
        put(d,'hydrant',59.847,23.434,-Q)
        ribbon([(36.242,26.713),(41.211,26.713),(41.211,23.211)],BLUE_RIM)
        arrow(41.217,23.757,0,BLUE_RIM)
        return
    if r.title=='02 医务检查':
        d.target('medical',(42.295,1.147,19.432),(1.908,.82,.823),'陈医生 · 接受检查')
        d.flag('medical',(42.295,.956,19.124))
        d.flag('actor_1',(42.295,0,18.124))
        alcove(d,42.295,19.124,0,3.052,.953,1.137,True)
        put(d,'check_seat',43.128,18.149,.167)
        put(d,'stool',41.001,20.355,-.043)
        put(d,'angle',43.537,19.007,-.22,.955)
        put(d,'cup',41.058,18.79,-.06,.959)
        put(d,'medical_cart',39.944,18.818,.179)
        put(d,'pharmacy',37.253,15.562)
        put(d,'pharmacy',38.707,15.562)
        put(d,'basin',36.14,17.566,Q)
        put(d,'disposer',36.634,18.684,Q)
        put(d,'sanitizer',36.14,18.158,Q,1.489)
        put(d,'clock',41.025,15.212,0,2.922)
        desk(d,45.759,16.592,0,'clinical')
        checkup(2,(46.81,1.944,15.115),1.118)
        checkup(3,(44.873,1.948,15.116),1.117)
        checkup(4,(36.114,1.843,17.532),.697,Q)
        board((46.453,1.895,22.367),pi)
        checkup(1,(36.114,1.928,20.889),1.076,Q)
        put(d,'bench',47.436,21.055,-Q)
        put(d,'radiator',38.03,22.348,pi)
        d.lamp((42.204,2.364,19.185),'fff6e8',.742,3.219,'work')
        pendant('02 医务检查',42.278,19.413,0,'02 医务检查',2.026,2.681)
        return
    medical.bed(d,51.681,15.144,0,1)
    medical.bed(d,56.991,15.144,0,2)
    for x in [53.627,58.777]:
        put(d,'oxygen',x,15.71)
    put(d,'check_railtrack',54.413,16.751,Q)
    put(d,'check_curtain',54.413,16.751,Q,scale=(1.19,1.,1.))
    medical.medcart(d,56.612,19.52,.139)
    put(d,'stool',50.306,17.32,.073)
    put(d,'stool',55.738,17.777,.261)
    medical.towels(d,59.385,20.228,-Q,2,True)
    put(d,'basin',49.355,22.334,pi)
    checkup(4,(49.34,1.873,22.382),.642,pi)
    put(d,'disposer',50.48,21.931)
    medical.call((49.625,1.545,15.141),0)
    put(d,'cart',52.029,21.892,pi)


def dispatch(d,r):
    t=r.title
    if t=='机线室':
        filing(d,26.938,.681,4,0,'rack')
        filing(d,29.338,3.841,3,-Q,'rack')
        put(d,'toolbox',24.617,3.94,Q)
        put(d,'extinguisher',24.601,5.353)
        for j in BOTH:
            cable('Oil',BLUE_RIM,[(27+j*.379,1.956,.853),(27+j*.379,3.167,.83),
                    (27+j*.379,3.167,3.684),(29.325,3.167,3.684),(29.325,2.316,3.684)],.052,10,smooth=2)
    elif t=='值守直线':
        desk(d,27.996,9.012,-Q,'camera')
        put(d,'rack',29.294,7.056,-Q)
        put(d,'drawers',29.318,11.164,pi)
        put(d,'stacks',24.539,7.267,Q)
        put(d,'cooler',24.525,11.362,Q)
        put(d,'clock',26.892,11.839,pi,2.921)
        card(8,24.122,1.368,9.323,1.008,Q)
        sign('值班电话',(29.814,1.859,9.183),-Q,width=.913)
    elif t=='七号梯':
        d.flag('lift',(33,0,12.232))
        d.lamp((33,2.718,12.847),'fff6db',1.322,3.392,'lock')
    elif t=='更衣':
        with at((r.x,0,r.t)):
            filing(d,0,5.421,2,pi,'locker')
            put(d,'double',0,4.544,pi)
            put(d,'bin',1.483,5.27)
            put(d,'cooler',-1.468,5.449)
            s=1 if r.l<10 else -1
            put(d,'basin',s*1.869,2.962,-Q*s)
            put(d,'radiator',s*1.838,1.167,-Q*s)
            put(d,'sanitizer',s*1.864,3.492,-Q*s,1.337)
            put(d,'cart',-s*1.553,1.031,Q*s)
    elif t=='盥洗':toilets(d,r)


def waiting(d,r):
    t=r.title
    if t=='接驳候车':
        d.flag('arrival',(30,0,30.264))
        pair('←行李登记','医务检查→',30,27.241,0,2.129,'接驳候车','接驳候车')
        pendant('↑安置区',30,22.687,0,'接驳候车',1.881)
        for s in BOTH:
            x=30+s*4.145
            put(d,'bench',x,21.606)
            put(d,'bench',x,32.391,pi)
            put(d,'double',30+s*5.356,27.965,-Q*s)
            put(d,'bin',30+s*2.592,32.428)
            put(d,'urn',30+s*5.401,22.707)
            put(d,'radiator',30+s*5.819,30.967,-Q*s)
            arrow(30+s*4,25.49,-Q*s,SOUP if s<0 else BLUE_RIM)
            ribbon([(30+s*1.036,31.541),(30+s*1.036,25.486),(30+s*5.893,25.486)],SOUP if s<0 else BLUE_RIM)
        put(d,'trunk_2',25.671,28.339,-.179)
        put(d,'trunk_0',27.114,31.437,.226)
        put(d,'trunk_1',33.21,31.443,pi+.216)
        board((26.134,1.882,21.133))
        # Replaced by the measured landing sheet in waybook.py.
        put(d,'clock',30.023,32.825,pi,2.951)
        put(d,'camera',24.416,32.589,Q*.497,2.611)
        for v in [29.978,23.412]:arrow(30,v,0,GOLD)
    elif t=='入区门禁':
        pair('←住宿区','餐厅→',30,16.992,0,1.734,'01 行李登记','02 医务检查')
        with at((30,0,18)):
            for j in BOTH:
                x=j*1.609
                for sign_z in BOTH:
                    with at((x,0,1.842*sign_z),(0,0. if sign_z>0 else pi,0)):
                        box('Steel',GREY,(0,.561,0),(.356,1.06,.246))
                        box('Rubber',NEAR,(0,.066,0),(.403,.119,.356))
                        box('Powder',BLUE_RIM,(0,1.228,0),(.368,.326,.268))
                        station(7,(0,1.232,.139),.276)
                        box('Dial',GOLD,(0,1.408,0),(.333,.029,.219))
                        d.solid((0,.699,0),(.368,1.409,.268),'turnstile')
                strip_metal(d,x,0,3.306,Q)
                strip_metal(d,j*3.782,0,3.742,0)
                box('Steel',BRIGHT,(j*2.036,.017,0),(.078,.036,4.816))
                put(d,'hydrant',j*5.859,-1.016,-Q*j)
                put(d,'camera',j*5.106,2.781,-j*Q*1.481,2.716)
                for z in [-1.328,1.35]:
                    box('Powder',NUT,(j*1.386,1.366,z),(.148,2.724,.143))
                    box('Lamp','ffd381',(j*1.311,1.522,z),(.016,1.391,.061))
                    box('Powder',NEAR,(j*.72,2.676,z),(1.373,.111,.152))
            arrow(0,0,0,GOLD)
        put(d,'extinguisher',24.59,19.948)
        put(d,'cooler',35.473,16.017,-Q)
    elif t=='安置前厅':
        pair('←住宿区','餐厅→',30,13.709,0,1.72)
        put(d,'clock',30.184,12.172,0,2.188)
        d.target('alarm',(28.875,1.386,12.361),(1.772,1.357,.598),'直通电话 · 复听并报告')
        d.flag('alarm',(28.875,1.385,12.145))
        d.solid((28.875,1.342,12.292),(1.728,1.351,.295),'payphone')
        ribbon([(24.417,13.513),(35.814,13.513)],GOLD,.039)
    elif t=='住宿廊':
        pendant('西寝室',9.177,13.485,Q,'东寝室',1.719)
        card(7,12,1.787,14.852,1.392,pi)
        sign('↑原路返回',(22.113,1.983,14.856),pi,1.431)
        put(d,'cooler',.568,12.618)
        put(d,'extinguisher',.54,14.593)
        put(d,'clock',12,12.148,0,2.099)
        put(d,'hydrant',7.222,14.84,pi)
        put(d,'radiator',2.418,14.846,pi)
        put(d,'radiator',15.028,14.846,pi)
        d.flag('dorm_passage',(12,0,13.5))
        station(7,(5.798,1.451,12.139),.457)
    elif t=='用餐廊':
        pendant('餐厅',38.527,13.513,-Q,'↑安置区',1.551)
        d.target('morning_log',(39.07,1.431,14.691),(.875,.998,.519),'打卡机 · 末班值守',pi)
        d.flag('punch',(39.07,1.431,14.867),pi)
        d.lamp((39.044,2.275,14.361),'ffeacc',.514,2.396,'work')
        put(d,'drinks',59.312,13.451,-Q)
        put(d,'bin',58.434,14.565)
        put(d,'double',53.386,12.599)
        put(d,'cart',55.729,12.534)
        board((53.377,1.738,12.138))
        put(d,'hydrant',46.481,14.864,pi)
        sign('医务检查→',(42.409,1.96,14.844),pi,1.327)
        put(d,'clock',40.689,12.207,0,2.107)
        arrow(41.986,13.626,0,GOLD)
        ribbon([(36.08,13.513),(41.998,13.513),(41.998,12.057)],GOLD,.039)


def dress(d,r):
    if r.title in ('西寝室','东寝室'): dorm(d,r)
    elif r.title in ('机线室','值守直线','七号梯','更衣','盥洗'):dispatch(d,r)
    elif r.title=='餐厅':supper(d)
    elif r.title in ('后厨','配餐间'):galley(d,r)
    elif r.title in ('行李寄存','01 行李登记','行李等候'):luggage(d,r)
    elif r.title in ('候诊','02 医务检查','处置室'):consultation(d,r)
    else:waiting(d,r)

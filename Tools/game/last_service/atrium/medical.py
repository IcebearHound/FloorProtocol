"""B2. Three distinct routes at the same datum: shoes, beds and carts.

The two windows in each observation lock form one real sightline, right through
to the call display. Do not let a door pocket or a trolley occlude that line.
"""
from place import *
from plates import rect
import indication
from clinical import caster

IVORY='ece2cf'
AZURE='4e739d'
INDIGO='243d64'
BORDER='aab5c1'
SAFFRON='d38830'
PLASTIC='dadde1'


def chart(i):
    if i in (1,2):
        x=i*418
        return ((x+4)/1254,58/1254,(x+413)/1254,349/1254)
    return rect(i,[0,418,836,1254],[0,418,836,1254],4)


def plaque(n,p,width,yaw=0,glow=False,aspect=1.):
    with at(p,(0,yaw,0)):
        h=width*aspect
        box('Alloy','3e414b',(0,0,.016),(width+.029,h+.03,.032))
        box('Steel',BRIGHT,(0,0,.034),(width+.014,h+.014,.008))
        panel('AtrPulse' if glow else 'AtrChart',WHITE,(0,0,.039),(width,h),chart(n))


def medication(p,v=0):
    with at(p):
        rounded('Steel','cbd0d3',(0,.016,0),(.356,.033,.23),.029)
        rounded('Oil',GREY,(0,.028,0),(.338,.016,.213),.027)
        for j in range(2):
            for i in range(4 if j==0 else 2+int(v%2)):
                with at(((i-1.6)*.078,.031,(j-.5)*.096)):
                    h=rand(.123,.171)
                    # Amber glass, folded labels and the little aluminium neck crimp.
                    rod('Oil','79351a',O,(0,h-.021,0),.033,10,True)
                    rod('Paper','efe6d9',(0,.027,0),(0,h-.041,0),.034,10)
                    rod('Powder',pick([AZURE,RUSSET,INDIGO]),(0,.035,0),(0,.045,0),.0347,10)
                    rod('Brass','8e4a1c',(0,h-.027,0),(0,h,0),.02,9)
                    rod('Alloy',BORDER,(0,h-.015,0),(0,h+.007,0),.025,9,True)
                    panel('Paper',INDIGO,(0,.078,.035),(.041,.009))


def dressing_cart():
    for s in BOTH:
        for k in BOTH:
            x=.393*s;z=.239*k
            with at((x,0,z),scale=.756):caster(O,.2*s+.65*k)
            rod('Steel',BRIGHT,(x,.125,z),(x,.976,z),.019,9,True)
            ball('Powder',AZURE,(x,.97,z),.026,8,5)
        rod('Steel',BRIGHT,(x,.964,-.241),(x,.964,.241),.017,8)
        box('Steel',BRIGHT,(0,.694,.251*s),(.79,.021,.019))
    for y in [.192,.59,.86]:
        rounded('Steel',BORDER,(0,y,0),(.883,.043,.572),.042)
        for s in BOTH:
            box('Powder',IVORY,(s*.422,y+.043,0),(.017,.085,.493))
        box('Alloy',BRIGHT,(0,y+.039,-.273),(.784,.074,.016))
    rounded('Powder',IVORY,(0,.713,0),(.741,.197,.493))
    press('Powder',AZURE,(0,.719,.247),(.731,.168,.018),.016)
    rod('Steel',BRIGHT,(-.11,.732,.289),(.11,.732,.289),.013,9,True)
    for s in BOTH:rod('Steel',BRIGHT,(.09*s,.732,.244),(.09*s,.732,.289),.013,8,True)
    box('Paper',WAX,(.249,.715,.259),(.121,.059,.004))
    medication((-.176,.882,-.077))
    for i,w in enumerate([.127,.17]):
        x=.138+i*.142
        rod('Steel','d2cfc8',(x,.876,-.075),(x,.876+w,-.075),.062,12,True)
        rod('Steel',GREY,(x,.859+w,-.075),(x,.875+w,-.075),.066,12,True)
        rod('Powder',INDIGO,(x,.877+w,-.075),(x,.895+w,-.075),.019,10,True)
    with at((.192,.884,.142),(0,-.081,0)):
        paving('AtrChart',WHITE,O,(.292,.195),chart(6))
    pen((-.056,.884,.144),1.284)
    for i in range(3):
        p=(-.199,.262+.077*i,.011)
        rounded('Cotton','e9e8dd' if i<2 else '81a2cb',p,(.322,.081,.414),.028)
        panel('Cotton',INDIGO,(-.249,p[1],.219),(.025,.072))
    rod('Powder',SAFFRON,(.174,.212,.0),(.174,.467,0),.144,14,True)
    rod('Powder',RUSSET,(.174,.453,.0),(.174,.493,0),.149,14,True)


def storage(surgical=False):
    # Wired glass reveals the actual depth of the medicine shelves.
    w=1.357
    for s in BOTH:
        box('Powder',BORDER,(s*.645,1.069,0),(.058,2.131,.534))
        box('Powder',AZURE,(s*.312,.401,.257),(.616,.576,.038))
        rod('Steel',BRIGHT,(s*.071,.43,.306),(s*.071,.607,.306),.012,8)
        for h in [.43,.597]:
            rod('Alloy',BORDER,(s*.071,h,.267),(s*.071,h,.307),.014,8)
    box('Powder','616c7a',(0,1.104,-.232),(w,2.054,.07))
    box('Alloy',NEAR,(0,.057,0),(1.23,.106,.449))
    box('Alloy',BRIGHT,(0,.42,0),(1.24,.646,.487))
    box('Powder',IVORY,(0,2.11,0),(w,.072,.582))
    for j in range(4):
        y=.732+j*.341
        box('Powder',BORDER,(0,y,0),(w-.066,.027,.476))
        for i in range(4):
            x=(i-1.5)*.293
            if j==3 and i==0: continue
            if surgical and (j+i)%3!=0:
                for n in range(3 if i%2 else 2):
                    h=y+.061+.087*n
                    rounded('Cotton','b3c6df' if n==0 else IVORY,(x,h,.032),(.281,.085,.318),.024,n=1)
                    panel('Powder',AZURE,(x-.081,h,.194),(.018,.078))
            else:
                h=rand(.139,.29)
                col=pick(['cdc5ad','f7e8ca','d7d7d4'])
                for n in range(2):
                    u=x+(n-.5)*.127
                    box('Paper',col,(u,y+.014+h/2,.022),(.119,h,.267))
                    panel('Powder',pick([INDIGO,AZURE,RUSSET,SAFFRON]),(u,y+h*.33,.157),(.117,.024))
                    for f in range(2):panel('Rubber',GREY,(u,y+h*.7+f*.019,.157),(.075,.007))
        box('Powder',IVORY,(0,y,.237),(1.251,.039,.017))
        for s in BOTH:panel('Paper',INDIGO,(.324*s,y,.247),(.114,.021))
    for s in BOTH:
        v=.273+s*.017
        box('Glass','c3d8e8',(.311*s,1.404,v),(.607,1.371,.013))
        for j in BOTH:
            box('Steel',BRIGHT,(.311*s+j*.3,1.397,v),(.024,1.346,.041))
            box('Steel',BRIGHT,(.311*s,1.397+j*.669,v),(.615,.034,.042))
        box('Steel',BRIGHT,(.077*s,1.116,v+.036),(.027,.198,.032))


def disposer():
    for s in BOTH:
        for t in BOTH:
            with at((s*.241,0,t*.181),scale=.671):caster(O,.19*t)
    rounded('Powder','cc9e50',(0,.462,0),(.632,.664,.487),.049)
    rounded('Alloy',GREY,(0,.785,0),(.648,.048,.499),.032)
    rounded('Powder','8c3b32',(0,.817,-.031),(.617,.06,.443),.043)
    box('Alloy',NEAR,(0,.867,.027),(.218,.043,.04))
    with at((0,.535,.247)):
        warning(O,(.498,.068),'f6c049',6)
    box('Alloy',NEAR,(0,.187,.27),(.267,.045,.227))
    for n in range(6):box('Steel',GREY,(0,.214,.237+n*.025),(.257,.008,.009))


def oxygen():
    rod('Powder',INDIGO,(0,.032,0),(0,.108,0),.159,18,True)
    lathe('Powder','79a6da',[(.064,.151,.151),(1.319,.151,.151),(1.367,.135,.135),
             (1.41,.091,.091),(1.433,.043,.043),(1.447,.041,.041)],19)
    rod('Powder',IVORY,(0,1.166,0),(0,1.306,0),.153,18)
    rod('Brass',COPPER,(0,1.419,0),(0,1.544,0),.041,12,True)
    rod('Brass',COPPER,(-.068,1.506,0),(.091,1.506,0),.021,8,True)
    rod('Powder',INDIGO,(0,1.54,0),(0,1.575,0),.058,10,True)
    pressure((-.066,1.526,.021),.044,.228)
    panel('Paper',INDIGO,(0,1.237,.157),(.097,.028))
    for i in range(2):
        rod('Alloy',GREY,(0,.291+i*.657,0),(0,.326+i*.657,0),.157,18)


def sanitation():
    press('Powder',IVORY,(0,0,.092),(.19,.32,.147),.024)
    press('Powder',AZURE,(0,-.062,.171),(.168,.143,.054),.021)
    box('Oil',NEAR,(0,.05,.167),(.069,.081,.019))
    rod('Powder',IVORY,(0,-.196,.127),(0,-.128,.127),.015,10)


def stool():
    rod('Steel',BRIGHT,(0,.132,0),(0,.567,0),.031,9)
    rod('Powder',AZURE,(0,.488,0),(0,.556,0),.203,19,True)
    with at((0,.27,0),(Q,0,0)):
        ring('Steel',BRIGHT,O,.221,.019,18)
    for n in range(4):
        with at(rot=(0,Q*n,0)):
            rod('Steel',BRIGHT,(0,.152,0),(0,.121,.213),.019,7,True)
            rod('Steel',BRIGHT,(0,.129,.217),(0,.026,.233),.019,7)
            rod('Rubber',NEAR,(0,.006,.233),(0,.039,.23),.025,8,True)


def side_unit():
    for s in BOTH:
        for t in BOTH:rod('Steel',BRIGHT,(s*.191,.016,t*.171),(s*.191,.171,t*.171),.026,9,True)
    box('Powder',IVORY,(0,.45,0),(.521,.729,.477))
    for y,h in [(.355,.465),(.69,.181)]:
        box('Powder',AZURE,(0,y,.239),(.502,h,.037))
        box('Alloy',BORDER,(0,y+h/2-.053,.274),(.227,.032,.059))
    rounded('Powder',PLASTIC,(0,.818,0),(.578,.046,.512))
    # The little vacuum flask is a local landmark on the second bed.
    rod('Powder','a04630',(-.086,.844,-.081),(-.086,1.141,-.081),.076,13,True)
    rod('Steel',BRIGHT,(-.086,1.134,-.081),(-.086,1.193,-.081),.071,13,True)
    box('Powder',RUSSET,(-.17,1.013,-.082),(.095,.132,.034))


def bednum(i):
    box('Powder',IVORY,(0,0,0),(1.211,.288,.014))
    panel('AtrChart',WHITE,(0,0,.009),(.43,.284),chart(i))
    for s in BOTH:
        for j in [0,1]:panel('Powder',INDIGO,(s*.42,.047-j*.085,.009),(.284,.019))


def pulse(i):
    panel('AtrPulse',WHITE,O,(.411,.354),chart(4+i))


def bed(d,x,z,yaw,i,private=False,rest=False):
    with at((x,0,z),(0,yaw,0)):
        key='ward_'+str(i)
        def label(suffix):return key+'_'+suffix if private else ''
        put(d,'check_headwall',0,.011,label=label('head'))
        put(d,'bed_'+str(i),0,.116,y=2.173)
        with at((.739,1.781,.461),(0,-.153,0)):
            put(d,'pulse',-.046,.122,label=label('pulse'))
        put(d,'check_patient_bed',0,1.644,label=label('frame'))
        put(d,'check_quilt',0,1.644,label=label('linen'))
        put(d,'bedside',-.939,.621)
        if private:
            # These attachment points are in the native ward, not the old corridor.
            d.flag(key,(0,0,1.644))
            d.flag(key+'_view',(0,1.476,10.832),pi)
            put(d,'check_railtrack',0,3.137)
            put(d,'check_curtain',-1.656,3.137,scale=(.539 if i==1 else 1.148,1.,1.),
                label=label('curtain'))
            d.lamp((-.264,2.171,.519),'fff0dc' if i==1 else 'c5daff',.701,3.548,'bed')
        else:
            if rest:put(d,'cup',-.875,.71,.362,.841)
            if i==1:d.lamp((.068,2.21,.447),'fff4df',.597,2.89,'bed')
        with at((.046,.816,2.709),(.067,0,-.037)):
            box('Powder','816243',(0,0,0),(.291,.354,.015))
            panel('AtrChart',WHITE,(0,0,.009),(.274,.323),chart(6))
            box('Steel',BORDER,(0,.146,.016),(.141,.038,.024))


def medcart(d,x,z,a=0):
    put(d,'medical_cart',x,z,a,reach=21)


def towels(d,x,z,yaw,count=1,boxes=False):
    filing(d,x,z,count,yaw,'pharmacy' if boxes else 'lintel',1.386)


def dispense(d,x,z,turn=0):
    with at((x,1.491,z),(0,turn,0)):
        put(d,'sanitizer',0,.115)
        form(5,(0,.366,.128),.216)


def call(p,turn):
    plaque(7,p,.204,turn)


def clinical(d,r):
    title=r.title
    if title in ('留观一室','留观二室'):
        right=title=='留观二室'
        side=-1 if right else 1
        wall=r.r-.113 if right else r.l+.113
        for i,v in enumerate([14.169,18.704]):
            bed(d,wall,v,side*Q,i+1,rest=right)
        # Keep the central glass bay free for the staff's sight line.
        put(d,'check_railtrack',wall+1.823*side,16.46,-side*Q)
        put(d,'check_curtain',wall+.219*side,16.46,-side*Q,scale=(2.634 if right else .711,1,1))
        inner=r.l+.146 if right else r.r-.146
        towels(d,inner+side*(-.348),13.451,-side*Q)
        put(d,'double',inner-side*.433,19.673,-side*Q)
        put(d,'stool',wall+2.298*side,15.26)
        medcart(d,r.x+1.895*side,13.006,.147)
        put(d,'basin',r.x+2.398*side,20.86,pi)
        put(d,'bin',r.x+1.665*side,20.412)
        put(d,'clock',r.x-1.998*side,12.113,0,2.248)
        call((r.x-1.714*side,1.411,20.887),pi)
    elif title=='值班廊':
        pendant('医护后廊',42,12.798,back='留观前室',w=1.466)
        put(d,'camera',40.671,18.739,Q,2.713)
        call((40.621,1.482,13.30),Q)
        call((43.379,1.482,13.30),-Q)
        d.flag('outpost',(42,0,16.478))
    elif title=='治疗准备':
        towels(d,30.515,3.166,Q,3)
        alcove(d,35.358,3.364,-Q,3.84,.913,.82,True)
        put(d,'vials',35.245,3.587,-Q,.915)
        put(d,'vials',35.329,2.834,-Q-.206,.915)
        put(d,'tray',35.363,4.704,-Q,.915)
        put(d,'basin',33.22,.136)
        medcart(d,31.201,5.901,-.309)
        dispense(d,34.394,0)
        put(d,'bin',35.471,6.138)
        plaque(0,(35.869,1.776,3.312),1.103,-Q)
    elif title=='医护后廊':
        record_case(d,'oct_cancel',42,9.121)
        pair('←医护区','隔离病区→',42,10.518,0,1.74,back1='C 梯',back2='D 梯')
        put(d,'camera',30.933,11.809,pi,2.743)
        dispense(d,31.132,9)
        ribbon([(30,9.71),(39.21,9.71),(39.21,9.113)],AZURE)
        ribbon([(44.823,9.113),(44.823,9.71),(54,9.71)],AZURE)
        d.flag('twin',(42,0,10.48))
    elif title=='交接窗':
        plaque(7,(32.819,1.541,21.572),.197,-Q)
        put(d,'vials',32.719,22.194,-Q,1.027)
        put(d,'tray',32.704,22.955,-Q,1.028)
        sign('交接窗',(32.759,2.701,22.5),-Q,1.43)
    elif title=='留观前室':
        put(d,'clock',53.87,22.476,-Q,2.23)
        dispense(d,39.69,21)
        put(d,'camera',37.951,23.796,pi,2.729)
        medcart(d,45.808,23.493,pi-.052)
    elif title=='担架转运廊':
        pendant('担架转运',53.473,25.5,-Q,back='留观前室',w=1.886)
        ribbon([(35.25,24.149),(35.25,25.57),(54,25.57)],AZURE)
        ribbon([(48.75,24.149),(48.75,25.57)],AZURE)
        for x in (38.592,46.441,52.498):arrow(x,25.209,Q,AZURE)
        put(d,'camera',30.143,25.578,Q,2.732)
        for x,i in [(38.712,1),(45.595,2)]:
            plaque(i,(x,1.779,24.139),.595,0,False,.703)
            plaque(7,(x-.561,1.49,24.136),.193)
        disp=47.212
        plaque(8,(disp,1.824,26.864),.602,pi)
        put(d,'clock',32.164,26.855,pi,2.052)
        put(d,'camera',51.958,24.19,y=2.592)
        put(d,'extinguisher',39.623,26.636)
        put(d,'hydrant',30.141,25.485,Q)
    elif title=='转运廊':
        ribbon([(54,25.57),(60,25.57)],AZURE)
        plaque(8,(58.085,1.714,26.874),.706,pi)
    elif title=='分诊':
        desk(d,40.519,30.772,-Q,'clinical')
        put(d,'check_seat',41.791,30.581,-Q-.216)
        filing(d,44.446,31.153,2,-Q,'drawers')
        put(d,'tray',44.41,31.77,-Q,1.297)
        put(d,'clock',39.18,30.346,Q,2.133)
        plaque(0,(44.868,2.006,31.142),.958,-Q)
    elif title in ('诊疗室','处置室'):
        dx=r.l
        turn=Q if title=='诊疗室' else -Q
        s=1 if turn==Q else -1
        anchor=dx+.118 if s==1 else r.r-.118
        with at((anchor,0,30.767),(0,turn,0)):
            put(d,'check_patient_bed',.763,1.711)
            put(d,'check_headwall',.763,0)
            put(d,'bed_1' if s==1 else 'bed_2',.763,.108,y=2.173)
            put(d,'stool',-.231,2.306)
            medcart(d,1.953,1.219,-.267)
            put(d,'basin',-2.002,.014)
            put(d,'sanitizer',-1.278,.014,y=1.405)
            put(d,'bin',-2.697,.329)
            put(d,'check_railtrack',2.869,1.917,-Q)
            put(d,'check_curtain',2.869,.336,-Q,scale=(1.446,1.,1.))
            plaque(3,(-2.082,1.914,8.718),.764,pi,True,1.211)
            box('Lamp','f2f6ff',(-2.082,1.902,8.711),(.883,1.034,.074))
            d.lamp((-2.082,1.876,8.103),'c4daff',.395,2.181,'work')
            put(d,'drawers',-2.128,8.231,pi)
            put(d,'vials',-2.023,8.214,pi+.233,1.297)
            towels(d,-.518,8.257,pi,1,True)
        if s==1:
            terminal(d,'medical_station',39,28.806,-Q,1.334)
            issued(d,5,37.277,27.657)
            d.flag('clinic',(34.556,0,31.391))
        else:
            put(d,'oxygen',45.593,32.91)
            medcart(d,46.717,33.644,pi-.171)
            desk(d,47.075,29.313,-Q,'watch')
    elif title=='接诊前厅':
        for x in [32.253,35.024,38.177,45.942,48.563]:
            put(d,'bench',x,38.406,pi)
        put(d,'cooler',30.556,35.726,Q)
        put(d,'check_issuer',53.311,37.806,-Q)
        put(d,'bin',53.473,37.079)
        put(d,'urn',30.62,38.419)
        for x in [31.842,38.538,46.018,52.352]:
            placard(1 if x<41 else 2,(x,1.879,34.642),.754)
        put(d,'clock',30.149,36.917,Q,2.249)
        board((51.689,1.849,38.837),pi,5)
        pair('←诊疗室','处置室→',42,37.374,w=1.918,back1='接诊前厅',back2='分诊')
        d.flag('admission',(42,0,36.172))


def west(d,r):
    t=r.title
    if t=='换班前室':
        put(d,'double',.599,10.441,Q)
        put(d,'clock',1.327,9.153,0,2.137)
        dispense(d,5.992,10.549,-Q)
    elif t=='收货前室':
        put(d,'camera',6.207,10.311,Q,2.732)
        for u in (7.913,10.102):ribbon([(u,9.212),(u,11.724)],SAFFRON,.082)
        caution(1,(6.141,1.614,10.433),.423,Q)
    elif t=='物资接收':
        put(d,'check_bins',14.298,.738)
        put(d,'check_bins',12.598,3.568,Q)
        put(d,'check_bins',12.598,6.191,Q)
        alcove(d,15.698,3.02,-Q,2.839,.889,.921,True)
        put(d,'tray',15.676,3.896,-Q,.891)
        put(d,'phone',15.67,1.879,-Q,.891)
        put(d,'folders',15.66,2.496,-Q-.171,.89)
        board((16.367,1.964,2.921),-Q)
        put(d,'stool',14.711,2.842)
        medcart(d,14.976,8.481,-.921)
        put(d,'disposer',15.817,11.263,pi)
        ribbon([(12.123,10.503),(13.952,10.503),(13.952,6.462),(16.381,6.462)],SAFFRON)
    elif t=='洁净备货':
        towels(d,17.116,2.569,Q,3)
        towels(d,23.441,4.362,-Q,5)
        alcove(d,20.106,4.325,0,2.097,.92,1.126,True)
        for v in BOTH:
            put(d,'vials',20.621,4.31+v*.278,v*.167,.923)
        put(d,'tray',19.641,4.448,-.217,.922)
        put(d,'clock',20.238,.121,y=2.243)
        put(d,'basin',19.031,.121)
        dispense(d,19.857,0)
        medcart(d,22.389,7.319,.268)
        put(d,'bin',18.125,.64)
    elif t=='洁净廊':
        pendant('医护后廊',23.417,10.478,-Q,back='洁净库',w=1.714)
        ribbon([(18,12),(18,10.744),(24,10.744)],AZURE)
    elif t=='更衣室':
        filing(d,1.98,12.555,3,kind='locker')
        filing(d,6.988,12.555,3,kind='locker')
        filing(d,1.986,15.908,3,pi,'locker')
        filing(d,7.736,15.908,2,pi,'locker')
        put(d,'double',2.32,14.273)
        put(d,'double',6.71,14.263)
        put(d,'clock',.13,14.247,Q,2.132)
        shelter(d,'medical',5.863,15.798,pi)
    elif t=='洗手穿戴':
        for x in [1.327,2.713,4.099,5.485]:
            put(d,'basin',x,20.879,pi)
        for v in [17.917,19.288]:
            put(d,'basin',.139,v,Q)
        dispense(d,6.489,21,pi)
        put(d,'disposer',7.817,20.441,pi)
        put(d,'double',2.497,17.087)
        placard(2,(2.208,1.781,16.642),.831)
        towels(d,6.867,17.,0)
    elif t=='缓冲':
        put(d,'double',10.531,12.64)
        put(d,'clock',10.458,12.115,y=2.146)
        for v in [14.493,15.932]:put(d,'basin',11.861,v,-Q)
        dispense(d,12,17.079,-Q)
        put(d,'disposer',9.647,16.746,Q)
        for x in (9.391,11.597): ribbon([(x,17.923),(x,20.913)],AZURE)
    elif t=='洁净库':
        towels(d,12.595,16.344,Q,5)
        towels(d,15.931,14.593,-Q,3,True)
        medcart(d,14.517,20.099,pi-.174)
        put(d,'stool',15.552,17.332)
    elif t=='净廊':
        ribbon([(18,12),(18,21)],AZURE)
        pendant('医护后廊',18,14.462,w=1.589,back='医护值班')
        put(d,'camera',16.642,15.866,Q,2.682)
    elif t=='医务冷链':
        # A cabinet at the end, facing the measured calibration mount.
        put(d,'check_cold',21.694,12.453,label='refrigerator')
        terminal(d,'facility_cold',21.694,12.944,0,1.343)
        for v in [13.798,14.902,16.01]:
            put(d,'check_cold',23.49,v,-Q)
        inspection(d,3,19.501,14.698,Q)
        medcart(d,20.357,16.346,.619)
        towels(d,23.479,19.078,-Q)
        alcove(d,21.539,20.361,pi,2.239,metal=True)
        put(d,'vials',21.135,20.377,pi,.825)
        put(d,'lamp',22.315,20.441,pi,.825)
        folder(5,(21.597,.825,20.285),pi-.133)
        put(d,'clock',21.78,20.863,pi,2.143)
        put(d,'stool',21.594,19.435)
        d.flag('narcotics',(21.694,0,14.526))
        d.lamp((21.619,1.379,13.541),'7daaff',.514,2.401,'work')
    elif t=='医护内廊':
        put(d,'hydrant',.156,22.489,Q)
        put(d,'camera',.215,22.566,Q,2.669)
        board((3.733,1.913,21.131),0,5)
        pendant('医护值班',8.,22.448,Q,back='备药室',w=1.637)
        ribbon([(10.501,21),(10.501,22.489),(18,22.489),(18,21)],AZURE)
        dispense(d,16.478,24,pi)
        put(d,'double',1.976,23.483,pi)
        sign('交接窗',(23.133,2.123,23.858),pi,1.117)
    elif t=='医护值班':
        towels(d,9.916,26.721,-Q,2)
        desk(d,2.319,26.183,Q,'watch')
        put(d,'phone',2.094,26.392,Q,.884)
        desk(d,2.32,28.869,Q,'office')
        filing(d,4.812,32.538,3,pi,'drawers')
        plaque(0,(4.514,2.036,32.854),1.197,pi)
        board((.13,2.012,27.171),Q,5)
        put(d,'clock',2.834,24.132,y=2.196)
        put(d,'check_settee',9.384,30.789,-Q)
        put(d,'check_meal',6.981,30.787,-Q)
        put(d,'cooler',7.51,24.756)
        put(d,'check_seat',6.217,30.948,Q-.165)
        put(d,'bin',.595,29.86)
        put(d,'print_1',7.197,24.13,0,2.193,.936)
        put(d,'urn',.807,32.276)
    elif t=='备药室':
        towels(d,17.068,28.801,Q,5,True)
        towels(d,23.49,28.196,-Q,4,True)
        alcove(d,20.327,28.691,Q,3.902,.914,1.321,True)
        for s in BOTH:
            put(d,'vials',19.99,28.456+s*.689,Q+s*.186,.92)
            put(d,'vials',20.634,28.46+s*.324,Q+s*.026,.918)
        put(d,'stool',21.629,29.154)
        put(d,'stool',19.14,27.842)
        folder(5,(20.198,.921,29.96),-Q-.334)
        put(d,'basin',19.057,32.879,pi)
        dispense(d,20.177,33,pi)
        medcart(d,22.183,31.998,pi-.309)
        put(d,'clock',20.322,32.877,pi,2.327)
    elif t=='医护廊':
        ribbon([(24,10.744),(30,10.744)],AZURE)
        sign('←医护区',(27,2.134,9.156),0,1.553)
        put(d,'extinguisher',27.878,11.63)
    elif t=='供给廊':
        pendant('交接窗',25.568,22.491,-Q,back='备药室',w=1.845)
        medcart(d,27.123,21.649,.044)
    elif t in ('卫浴','卫生间'):
        toilets(d,r)


def exhaust():
    # Service side of a bag-filter cabinet, two doors lifted clear of their plinth.
    box('Alloy',NEAR,(0,.104,0),(2.62,.201,1.023))
    box('Powder','b9b5af',(0,1.191,0),(2.716,2.031,1.229))
    for s in BOTH:
        x=s*.661
        box('Alloy',GREY,(x,1.223,.626),(1.26,1.879,.069))
        box('Powder','989ead',(x,1.213,.671),(1.21,1.816,.049))
        with at((x,1.352,.774)):
            fan_guard(.419)
        grille((x,.593,.692),.923,.291,6)
        for side in BOTH:
            u=x+side*.555
            for j in [.51,1.797]:
                box('Alloy',NEAR,(u,j,.728),(.047,.217,.05))
                box('Steel',BORDER,(u,j+.04,.761),(.053,.093,.037))
        caution(7,(x,1.959,.701),.35,h=.211)
        box('Alloy','75757c',(x,2.778,0),(.731,1.244,.751))
        for y in [2.276,2.922,3.293]:
            box('Steel',BRIGHT,(x,y,0),(.776,.066,.791))
            box('Alloy',NEAR,(x,y,0),(.782,.019,.801))
    for i in (-1,1):
        box('Alloy',NEAR,(i*1.341,1.214,.59),(.063,2.053,.099))


def east(d,r):
    t=r.title
    if t=='护理廊':
        ribbon([(54,10.172),(60,10.172)],AZURE)
        sign('隔离病区→',(57.364,2.023,9.129),0,1.843)
        plaque(8,(56.929,1.839,11.869),.653,pi)
    elif t=='防护储备':
        towels(d,60.526,4.25,Q,5)
        towels(d,65.471,4.081,-Q,5)
        medcart(d,62.541,4.798,-.36)
        dispense(d,64.425,9,pi)
        put(d,'clock',62.96,.143,0,2.091)
        put(d,'disposer',61.636,.772)
    elif t=='穿戴间':
        filing(d,66.565,3.803,5,Q,'locker')
        towels(d,71.512,2.598,-Q,3)
        put(d,'double',68.99,4.291,Q)
        put(d,'basin',71.871,6.206,-Q)
        dispense(d,72,7.244,-Q)
        plaque(8,(69.188,1.858,.141),.721)
        ribbon([(67.421,8.82),(67.421,7.41),(70.49,7.41),(70.49,8.82)],INDIGO)
        arrow(69.014,7.829,Q,INDIGO)
    elif t=='清洁前室':
        put(d,'clock',61.16,11.875,pi,2.219)
        ribbon([(60,10.172),(64.506,10.172),(64.506,12)],AZURE)
        put(d,'camera',68.85,10.529,-Q,2.71)
        dispense(d,66.186,12,pi)
    elif t=='担架接收':
        ribbon([(75,9.196),(75,10.548),(70.5,10.548),(70.5,12)],RUSSET,.089)
        put(d,'camera',73.13,11.798,pi,2.747)
        call((76.845,1.504,9.126),0)
    elif t=='应急闸':
        for z in [9.394,11.662]:ribbon([(78.145,z),(80.859,z)],SAFFRON)
        station(4,(79.51,1.581,9.143),.716)
        caution(4,(79.5,1.712,11.867),.404,pi)
        d.flag('mantrap',(79.514,0,10.512))
    elif t=='设备廊':
        pendant('↑机务通道',82.494,16.783,pi,'A 主梯',1.781)
        put(d,'hydrant',83.869,19.461,-Q)
        put(d,'camera',83.761,24.663,-Q,2.387)
        for j in range(3):
            x=81.36+j*.263
            rod('Powder','948b83' if j!=2 else RUSSET,(x,2.83,10.462),(x,2.83,26.943),.081,11)
            for v in [12.6,16.15,19.859,23.884,26.443]:
                rod('Steel',BRIGHT,(x,2.83,v),(x,2.83,v+.155),.102,10)
                rod('Alloy',GREY,(x,2.83,v+.073),(x,3.371,v+.073),.018,7)
        d.flag('equipment',(82.482,0,17.873))
    elif t=='护理站':
        # A long straight bench is set back from the window, never through the glass.
        alcove(d,68.141,16.501,-Q,4.014,.897,1.008,True)
        for index,v in enumerate([15.316,17.684]):
            put(d,'monitor',68.227,v,-Q,.899,label='watch_%d'%index)
            put(d,'check_seat',67.126,v,Q+rand(-.226,.157))
            put(d,'binders',68.172,v+(.454 if index else -.454),-Q,.898)
        put(d,'angle',68.187,16.418,-Q,.897)
        put(d,'phone',68.061,16.884,-Q,.899)
        folder(5,(67.917,.9,15.928),-Q-.132)
        pen((67.914,.914,16.189),.941)
        d.lamp((67.828,1.424,16.408),'ffdfa3',.519,2.179,'work')
        call((68.873,1.416,13.572),-Q)
        call((68.873,1.416,19.544),-Q)
        plaque(0,(60.133,2.01,16.047),1.287,Q)
        filing(d,60.569,16.141,3,Q,'drawers')
        put(d,'tray',60.638,15.29,Q,1.308)
        put(d,'folders',60.543,16.632,Q,1.307)
        towels(d,61.988,12.519,0,2)
        desk(d,65.299,19.738,pi,'clinical')
        cassette(d,3,65.331,.887,19.997,pi-.179)
        put(d,'clock',66.757,12.143,0,2.317)
        put(d,'bin',66.921,19.933)
        medcart(d,62.397,14.184,-.657)
        put(d,'oxygen',60.541,19.456)
        d.flag('nursing',(66.312,0,16.277))
        d.flag('ward_watch',(68.115,1.635,16.555),Q)
    elif t=='洗消':
        for v in [21.882,23.071]:put(d,'basin',60.123,v,Q)
        put(d,'shower',62.862,23.879,pi)
        dispense(d,61.571,24,pi)
        put(d,'bin',63.734,23.527)
        ribbon([(64.43,22.52),(62,22.52),(62,21.173)],INDIGO)
    elif t=='脱卸':
        put(d,'disposer',65.811,21.5)
        put(d,'disposer',66.591,21.474)
        put(d,'double',67.531,23.447,pi)
        dispense(d,65.789,24,pi)
        ribbon([(64.547,22.52),(68.917,22.52)],RUSSET)
        arrow(66.73,22.86,-Q,RUSSET)
        plaque(8,(67.979,1.944,21.114),.611)
    elif t=='隔离廊':
        ribbon([(70.5,12),(70.5,23.86)],RUSSET,.089)
        pendant('隔离病区',70.494,12.926,pi,'担架接收',1.678,2.673)
        d.flag('ward',(70.5,0,17.706))
        put(d,'camera',69.167,20.118,Q,2.659)
        for v in (16.213,22.211):ribbon([(70.5,v),(71.868,v)],RUSSET)
    elif t in ('一室前室','二室前室'):
        plaque(8,(73.489,1.813,r.t+.148),.713)
        put(d,'grille',73.51,r.b-1.36,y=3.324)
        for v in [r.b-.578,r.b-3.048]:
            ribbon([(72.101,v),(74.898,v)],RUSSET,.066)
        station(4,(73.487,1.547,r.b-.113),.564,pi)
        for u in (-1,1):
            with at((73.5+u*1.341,0,r.t+1.715),(0,-u*Q,0)):
                # Set into the sill and transom of the two opposed windows.
                for y in [.838,2.387]:
                    for s in BOTH:
                        box('Steel',GREY,(s*.933,y,-.065),(.087,.054,.147))
                    box('Alloy',BORDER,(0,y,0),(2.473,.056,.114))
                    box('Lamp','accdff',(0,y-.024,.021),(2.36,.023,.089))
        d.flag('isolate_'+str(1 if r.t==12 else 2),(r.x,0,r.b-1.795))
    elif t in ('隔离一室','隔离二室'):
        v=r.t+1.749
        i=1 if r.t==12 else 2
        bed(d,80.837,v,-Q,i,True)
        put(d,'basin',76.82,r.b-.139,pi)
        dispense(d,77.701,r.b,pi)
        put(d,'oxygen',80.388,r.b-.765)
        put(d,'oxygen',79.987,r.b-.762)
        put(d,'bin',76.058,r.b-.546)
        medcart(d,79.191,r.b-1.542,pi*.532)
        put(d,'clock',78.728,r.b-.114,pi,2.364)
        put(d,'camera',76.407,r.t+.14,y=2.645)
        plaque(6,(80.873,1.792,r.b-1.788),.389,-Q,False,1.334)
        call((75.148,1.441,r.t+3.044),Q)
    elif t=='转运缓冲':
        ribbon([(60,25.57),(64.182,25.57)],AZURE)
        ribbon([(64.182,25.57),(69,25.57)],RUSSET)
        for u in [61.853,67.114]:
            ribbon([(u,24.238),(u,26.762)],SAFFRON,.134)
            station(4,(u,1.483,24.136),.546)
        put(d,'camera',64.458,26.817,pi,2.532)
        plaque(8,(64.5,1.881,26.874),.671,pi)
        d.flag('transfer',(64.52,0,25.477))
    elif t=='隔离前室':
        ribbon([(69,25.57),(70.5,25.57),(70.5,24.076)],RUSSET)
        put(d,'disposer',76.834,24.647)
        plaque(8,(75.129,1.868,26.87),.719,pi)
        call((73.022,1.492,24.131),0)
    elif t=='污物间':
        for z in [24.754,25.541,26.296]:put(d,'disposer',80.521,z,-Q)
        put(d,'basin',79.36,24.131)
        dispense(d,79.553,27,pi)
    elif t=='机务通道':
        pendant('E 检修梯',75.19,28.478,-Q,'机务通道',1.845)
        caution(1,(62.724,1.643,27.142),.648)
        caution(2,(72.194,1.574,27.146),.518)
        put(d,'hydrant',60.146,28.489,Q)
        put(d,'camera',60.207,28.521,Q,2.521)
        put(d,'extinguisher',77.651,29.593)
        d.flag('maintenance',(71.272,0,28.51))
    elif t=='医用供氧':
        for s in BOTH:
            with at((64.5+3.816*s,0,34.281),(0,-s*Q,0)):
                for j in range(8):
                    u=(j-3.5)*.604
                    put(d,'oxygen',u,0)
                    cable('Brass','c28553',[(u+.087,1.5,0),(u+.197,1.5,0),(u+.197,1.941,-.151),
                          (u+.183,1.981,-.207),(u,2.024,-.244)],.016,8,smooth=2)
                rod('Powder',AZURE,(-3.091,2.033,-.25),(3.095,2.033,-.25),.074,13,True)
                for x in [-2.061,0,2.061]:
                    pressure((x,2.061,-.102),.14,.622)
                    rod('Steel',BORDER,(x,2.018,-.243),(x,2.066,-.133),.064,9)
            strip_metal(d,64.5+3.132*s,34.241,5.228,-s*Q)
            ribbon([(64.5+2.814*s,31.661),(64.5+2.814*s,36.791)],SAFFRON,.103)
        for i in [-1,1]:caution(1,(64.51+2.026*i,1.652,38.847),.541,pi)
        desk(d,64.617,37.657,pi,'brief')
        board((64.669,1.916,38.831),pi,6)
    elif t=='负压机房':
        for i,(x,z,a) in enumerate(((71.109,37.371,pi),(75.031,37.371,pi),(76.719,33.324,-Q))):
            with at((x,0,z),(0,a,0)):
                put(d,'exhaust',0,0)
                indication.identity(i,(0,2.006,.728),.824)
                press('Powder',INDIGO,(0,.982,.748),(.383,.421,.119),.056)
                with at((0,.982,.863)):indication.instrument(2,.15)
                put(d,'sweep',0,.863,y=.982,scale=.15,label='vacuum_%d'%i,reach=13)
                for j,side in enumerate(BOTH):
                    put(d,'axle',side*.661,.774,y=1.352,label='extract_%d'%(i*2+j),reach=19)
        alcove(d,70.211,34.783,Q,1.897,metal=True)
        put(d,'monitor',70.119,34.526,Q,.824)
        put(d,'stool',71.09,34.812)
        put(d,'extinguisher',69.664,30.647)
        terminal(d,'relay_ward',69,32.161,Q,1.447)
        caution(4,(69.149,1.512,33.011),.366,Q)
        caution(2,(75.877,1.657,30.144),.523)
        d.flag('exhaust',(73.165,0,34.447))
        for x in (71.208,75.037):
            ribbon([(x-1.416,36.206),(x+1.371,36.206)],SAFFRON,.084)


def dress(d,r):
    if r.title in ('卫生间','卫浴') or r.l<30: west(d,r)
    elif r.l<54 or r.title=='转运廊': clinical(d,r)
    else: east(d,r)


SIZES.update(medical_cart=(.845,.961,.564),pharmacy=(1.353,2.122,.582),
             lintel=(1.353,2.122,.582),exhaust=(2.719,2.191,1.494),oxygen=(.306,1.564,.306),
             disposer=(.626,.841,.478),stool=(.423,.556,.432),bedside=(.568,.838,.521))
DIES={'medical_cart':dressing_cart,'vials':lambda:medication(O),'sanitizer':sanitation,
      'pharmacy':lambda:storage(False),'lintel':lambda:storage(True),
      'disposer':disposer,'oxygen':oxygen,'bedside':side_unit,'exhaust':exhaust,
      'bed_1':lambda:bednum(1),'bed_2':lambda:bednum(2),'stool':stool,
      'pulse':lambda:pulse(0)}

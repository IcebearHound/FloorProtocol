"""The joiner's bench. All furniture faces +Z. Metal, heat-sealed vinyl,
cotton and stamped sheet are intentionally distinct, even on small pieces.
"""
from shop import *
from plan import HERE
import json

M,S,F,G,L,T,D='Body','Chrome','Textile','Wood','Lamp','EnamelInk','Vdu'
cream='e2e2cd'
bone='ede9d6'
pool='568884'
deep='23494b'
teal='306961'
dark='253536'
rubber='273233'
gold='d29d4c'
gray='a8b0a3'
zinc='b4bfbb'
aqua='93bba9'
seam='667774'
sage='bdc9a4'
paper='ede7d3'
blue='39698c'
wine='982f27'
mahogany='78442a'
noir='152329'
atlas={}


def type_sheet(filename):
    atlas.update(json.loads(filename.read_text('utf8')))


# Photographed enamel is mapped into the actual metal frame, not pasted
# over a second legend or squeezed into the low-resolution type atlas.
# Six triple strips and two 2×2 sheets. Stay inside seams under mip filtering.
LEGENDS={}
for name,names in [('family',('visiting','internal','notice')),
                   ('lobby',('pharmacy','transfer','register')),
                   ('nurse',('nurse','care','infusion')),
                   ('clinic',('filewindow','sample','gp')),
                   ('floors',('level1','level2','level3')),
                   ('stairs',('up','down','exit'))]:
    for row,k in enumerate(names):
        LEGENDS[k]=('signs_'+name,(.0018,(row+.013)/3,.9982,(row+.987)/3))
for i,key in enumerate((11,13,16,'gym')):
    left,top=(i%2)*.5,(i//2)*.5
    crop=(left+.003,top+.003,left+.497,top+.497)
    LEGENDS['bay'+str(key)]=('signs_wards',crop)
    LEGENDS['card'+str(key)]=('signs_staff',crop)
LEGENDS['switch']=('signs_dial',FULL)
LEGENDS['hush']=('signs_quiet',FULL)


def plate(key,p,w,h,style=T,color=WHITE):
    if key in LEGENDS:
        field,uv=LEGENDS[key]
        art(field,p,w,h,uv)
    else:
        panel(style,color,p,(w,h),atlas[key])


def art(key,p,w,h,uv=FULL,steps=(1,1)):
    panel('Art_'+key,WHITE,p,(w,h),uv,steps)


def slab(c, p, size, r=.025, mat=M, bevel=.005):
    # Rounded in the horizontal plane, not like a stack of identical boxes.
    with at(p,(-Q,0,0)): press(mat,c,O,(size[0],size[2],size[1]),r,bevel,2)


def cylinder(c,p,r,h,mat=M,n=10):
    x,y,z=p
    rod(mat,c,(x,y-h*.5,z),(x,y+h*.5,z),r,n,True)


def casting(a,b,w=.033,c=zinc,mat=S):
    line(mat,c,a,b,w)


def pull(x,y,z,width=.158,vertical=False):
    with at((x,y,z),(0,0,Q if vertical else 0)):
        for s in BOTH: box(S,seam,(s*width*.436,0,.019),(.018,.021,.038))
        box(S,zinc,(0,0,.04),(width,.022,.018))
        box(S,cream,(0,.013,.041),(width,.005,.014))


def wheels(w,d,y=.097):
    for s in BOTH:
        for f in BOTH:
            with at((w*s,0,d*f),(0,rand(-.6,.6),0)):
                box(S,'829495',(0,y*.77,0),(.067,y*.69,.046))
                rod(M,rubber,(-.025,.043,.026),(.025,.043,.026),.043,10,True)
                box(M,gray,(0,.044,.026),(.054,.03,.035))


def booklet(x,y,z,yaw=.09,n=2):
    with at((x,y,z),(0,yaw,0)):
        box(M,paper,(0,n*.0025,0),(.153,n*.005,.212))
        paving('Art_booklet',WHITE,(0,n*.005+.0009,0),(.151,.213))
        box(M,teal,(-.075,.0025*n,0),(.003,.005*n+.001,.212))


def files(x,y,z,w,n=12):
    with at((x,y,z)):
        for i in range(n):
            h=rand(.247,.282)
            c=pick(('bf9864','b7b99e','c8976b','898777','42847c','3d687d'))
            p=w*(i/(n-1)-.5)
            box(M,c,(p,h/2,-.098),(w/n*.945,h,.193))
            box(M,paper,(p,h*.69,0),(w/n*.83,.077,.003))
            box(M,deep,(p,h*.726,.002),(w/n*.48,.012,.001))
            box(M,wine if i%4==0 else deep,(p,h*.271,.001),(w/n*.71,.016,.003))


def vial(x,y,z,c='754523',h=.11,r=.032,cap=bone):
    with at((x,y,z)):
        lathe(M,c,[(h*.84,r*.61,r*.61),(h*.73,r,r),(0,r,r)],9)
        lathe(M,cream,[(h*.6,r*1.01,r*1.01),(h*.16,r*1.01,r*1.01)],9)
        cylinder(cap,(0,h*.915,0),r*.81,h*.17,M,9)
        box(M,teal,(0,h*.45,r*1.027),(r*1.22,h*.112,.002))


def waiting():
    # Pressed blue steel airport seating. A continuous curved seat/back
    # and returned hems, held above a polished crossbar by two saddle feet.
    box(S,'5b6c70',(0,.28,.014),(1.813,.096,.094))
    for x in (-.596,.596):
        casting((x,.282,0),(x,.055,-.083),.079)
        with at((x,.046,0),(0,Q,0)):
            press(S,zinc,O,(.626,.06,.076),.024,.005,2)
        for s in BOTH: box(M,rubber,(x,.016,.256*s),(.093,.032,.09))
    for idx,x in enumerate((-.655,0,.655)):
        path=[(-.284,.927),(-.288,.876),(-.227,.594),(-.201,.457),
              (-.168,.408),(-.116,.392),(.033,.405),(.242,.431),(.29,.413),(.29,.376)]
        w=.582
        with at((x,0,0)):
            c=['36678a','3d7192','396c90'][idx]
            def make(u,v):
                z,y=path[round(v*(len(path)-1))]
                return ((u-.5)*w,y-.018*sin(pi*u),z)
            grid(M,c,(4,len(path)-1),make)
            grid(M,tint(c,.62),(4,len(path)-1),lambda u,v:tuple(V(make(u,v))+V((0,-.011,-.012))),reverse=True)
            for s in BOTH:
                cable(S,zinc,[(s*.296,y,z) for z,y in path],.019,6,caps=True)
            for z,y in [path[0],path[-1]]:
                box(S,'92aeb9',(0,y,z),(.601,.021,.019))
            for s in BOTH:
                casting((s*.172,.29,0),(s*.172,.386,-.061),.036)
            # Vent slots pressed into the lumbar rest.
            for j in range(4):
                y=.56+j*.076
                z=-.209-(y-.56)*.20
                for s in BOTH: box(M,'28465c',(.115*s,y,z),(.198,.009,.012))
    for x in (-.943,-.326,.326,.943):
        cable(S,zinc,[(x,.304,0),(x,.56,.166),(x,.642,.143),
                       (x,.666,-.054),(x,.631,-.207),(x,.503,-.196)],.019,7,smooth=2)
        box(M,deep,(x,.666,.002),(.055,.033,.151))


def chair(c='397a76'):
    for s in BOTH:
        cable(S,zinc,[(.204*s,.852,-.216),(.209*s,.44,-.165),
              (.218*s,.039,-.214),(.218*s,.018,-.162),(.218*s,.019,.194),
              (.218*s,.047,.212),(.209*s,.425,.175),(.189*s,.445,.126)],.015,7)
        for z in (-.157,.147):
            box(M,rubber,(s*.218,.015,z),(.042,.03,.071))
    slab(dark,(0,.411,.011),(.452,.043,.424),.038)
    slab(c,(0,.45,.016),(.479,.072,.446),.061)
    with at((0,.731,-.2),(-.135,0,0)):
        press(M,deep,O,(.455,.285,.059),.059,.009,3)
        press(M,c,(0,.004,.028),(.479,.294,.051),.061,.014,3)
        for s in BOTH: box(S,gray,(.166*s,0,-.033),(.019,.024,.009))


def redchair():
    # The one empty vinyl chair in the staff photograph.
    chair('a52c20')
    with at((0,.733,-.166),(-.135,0,0)):
        for x in (-.16,-.083,0,.083,.16):
            box(M,'83201c',(x,.009,.022),(.004,.207,.005))


def shortseat():
    for x in BOTH:
        for z in BOTH:
            casting((.124*x,.247,.102*z),(.146*x,.009,.135*z),.036,blue,M)
    slab('dda453',(0,.268,0),(.328,.059,.308),.051)
    press(M,'619889',(0,.402,-.115),(.315,.22,.055),.066,.01,3)
    press(M,cream,(0,.436,-.083),(.122,.043,.006),.019,.002)


def stool():
    cylinder(deep,(0,.282,0),.027,.343,S)
    cylinder(zinc,(0,.317,0),.019,.287,S)
    for i in range(4):
        with at(O,(0,Q*i,0)):
            casting((0,.226,0),(0,.038,.166),.021)
            cylinder(rubber,(0,.019,.166),.022,.038)
    cylinder(seam,(0,.433,0),.155,.034,S,18)
    lathe(M,'4d77a6',[(.492,.001,.001),(.485,.144,.144),(.473,.174,.174),(.452,.168,.168),
                      (.444,.152,.152)],18)


def recliner():
    c='558b9f'
    for s in BOTH:
        cable(S,zinc,[(s*.311,.07,-.482),(s*.311,.404,-.016),(s*.311,.401,.281),
                       (s*.311,.043,.477),(s*.311,.023,-.45),(s*.311,.07,-.482)],.025,7)
        cable(S,zinc,[(s*.347,.378,.244),(s*.347,.673,.248),
                       (s*.347,.688,-.202),(s*.347,.488,-.302)],.018,7)
        slab('4b5050',(s*.348,.695,.02),(.122,.058,.539),.049)
        box(M,rubber,(s*.311,.021,-.358),(.064,.042,.093))
    slab('33535c',(0,.406,0),(.626,.095,.566),.075)
    slab(c,(0,.473,.001),(.643,.131,.56),.077)
    with at((0,.838,-.387),(-.37,0,0)):
        press(M,deep,O,(.658,.876,.102),.091,.016,3)
        press(M,c,(0,.037,.055),(.631,.822,.116),.087,.029,4)
        press(F,'dfdecc',(0,.289,.118),(.454,.238,.041),.038,.012)
        for s in BOTH: box(M,'76a5b3',(.253*s,.071,.115),(.008,.651,.006))
    for s in BOTH:
        casting((s*.17,.391,.177),(s*.17,.27,.454),.039,seam)
    with at((0,.308,.442),(.766,0,0)):
        press(M,c,O,(.58,.449,.081),.051,.018,3)
    with at((-.373,.644,-.114)):
        for s in BOTH: box(S,gray,(s*.061,-.04,0),(.008,.082,.012))
        with at(O,(Q,0,0)): ring(S,zinc,O,.065,.009,12,5)


def cot():
    slab(cream,(0,.596,0),(.706,.097,1.216),.083)
    slab('ecc69d',(0,.666,0),(.611,.11,1.117),.089,F)
    slab(bone,(0,.721,-.372),(.511,.081,.251),.059,F)
    for s in BOTH:
        for z in BOTH: box(M,gray,(s*.284,.341,z*.501),(.05,.643,.059))
        cable(S,zinc,[(s*.322,.634,-.519),(s*.322,.869,-.519),(s*.322,.882,.515),(s*.322,.631,.515)],.016,7)
        for i in range(7): box(M,cream,(s*.32,.756,i*.133-.402),(.024,.228,.024))
    wheels(.283,.502)


def exam(emergency=False):
    cloth='8fa899' if not emergency else '39757a'
    for s in BOTH:
        for z in BOTH:
            box(S,zinc,(s*.274,.346,z*.773),(.046,.596,.043))
            if not emergency: cylinder(rubber,(s*.274,.037,z*.773),.036,.074)
        casting((.273*s,.202,-.793),(.273*s,.202,.793),.031)
        casting((-.274,.281,.776*s),(.274,.281,.776*s),.027)
    if emergency: wheels(.273,.773)
    slab(cream,(0,.58,0),(.701,.102,1.93),.056)
    slab(cloth,(0,.672,0),(.708,.149,1.917),.05)
    slab(bone,(0,.748,.278),(.69,.02,1.19),.024,F)
    with at((0,.771,-.625),(-.14,0,0)):
        slab('cbd3c4',O,(.635,.103,.509),.055,F)
        ball(F,'eae4d1',(0,.052,-.057),(.314,.069,.17),12,6)
    if emergency:
        for s in BOTH:
            cable(S,zinc,[(s*.383,.563,-.477),(s*.383,.901,-.477),(s*.383,.94,.46),(s*.383,.562,.469)],.021,8)
            for i in range(6): box(S,zinc,(s*.385,.762,-.398+i*.151),(.018,.34,.018))
        slab('467270',(0,.29,0),(.481,.031,1.338))
        with at((0,.394,.087),(Q,0,0)): cylinder('b2c0ab',O,.099,.979,M,12)
        with at((0,.399,.518),(Q,0,0)): cylinder(teal,O,.102,.094,M,12)


def screen():
    for s in BOTH:
        box(S,zinc,(s*.65,.933,0),(.029,1.765,.031))
        box(S,zinc,(s*.65,.057,0),(.038,.04,.39))
        for z in BOTH: box(M,rubber,(s*.65,.03,z*.174),(.052,.06,.052))
    for y in (.27,1.774): box(S,zinc,(0,y,0),(1.351,.03,.03))
    drape(1.255,1.462,1.758,10,'b6d2ed')


def drape(w,h,y,folds,c):
    def curtain(u,v):
        phase=u*folds*tau
        p=w*(u-.5)+v*.019*sin(u*9.8)+.006*sin(v*4.29+phase)
        depth=.031*sin(phase+.4*v)+.014*sin(phase*2+.4)+v*.011*sin(u*11.2)
        return (p,y-v*h+.008*cos(phase)*v,depth)
    for rev in (True,False):
        grid(F,lambda u,v:tint(c,.862+.123*sin(u*folds*tau)-.092*v),(folds*6,6),curtain,reverse=rev)
    for height in (.061,.868,.948):
        grid(F,'638ab0' if height==.868 else 'f1ebdf',(folds*6,1),lambda u,v:tuple(V(curtain(u,height+v*.014))+V((0,0,.0014))))


def basin():
    # Deep elliptical vitreous basin with a chrome P-trap.
    with at((0,.807,.003)):
        lathe(M,'e8e7d6',[
            (-.088,.014,.021),(-.087,.031,.031),(-.087,.128,.099),
            (.027,.257,.156),(.046,.274,.17),(.048,.329,.216),(.012,.334,.221),
            (-.073,.282,.161),(-.153,.106,.089),(-.153,.004,.005)],18)
        cylinder(rubber,(0,-.082,0),.033,.009,S,12)
        cable(S,zinc,[(0,-.106,0),(0,-.44,0),(0,-.477,-.046),(0,-.457,-.107),(0,-.262,-.126),(0,-.262,-.321)],.024,8,smooth=2)
        cable(S,zinc,[(0,.03,-.177),(0,.166,-.177),(0,.194,-.146),(0,.194,-.061),(0,.169,-.061)],.014,9,smooth=2)
        for s in BOTH:
            cylinder(zinc,(s*.093,.068,-.173),.021,.059,S)
            cylinder(blue if s==-1 else wine,(s*.093,.1,-.173),.016,.008,M)
    box(M,bone,(0,.802,-.202),(.634,.102,.133))
    press(S,'768882',(0,1.495,-.231),(.547,.653,.053),.031,.006)
    panel(S,'a2bfbd',(0,1.498,-.202),(.507,.617))
    box(M,pool,(0,1.145,-.193),(.581,.022,.097))
    vial(-.218,1.16,-.175,'92c3b2',.122,.032)
    box(M,cream,(0,1.958,-.245),(.433,.112,.02))
    plate('wash',(0,1.958,-.232),.413,.093)


def toilet():
    lathe(M,bone,[(.39,.002,.025),(.37,.13,.186),(.335,.192,.28),(.252,.17,.228),
                  (.129,.115,.169),(0,.167,.205)],18)
    with at((0,.385,.011),(Q,0,0)): ring(M,'e2ded0',O,(.164,.231),.034,18,7)
    slab(bone,(0,.424,.014),(.372,.031,.525),.153)
    press(M,cream,(0,.614,-.269),(.418,.435,.16),.056,.009)
    slab('ece9dd',(0,.84,-.268),(.43,.038,.18),.035)
    cylinder(zinc,(0,.864,-.27),.042,.013,S,14)


def pail():
    lathe(M,'cf993a',[(.462,.166,.167),(.396,.164,.166),(.037,.144,.143),(.012,.133,.127)],12)
    cylinder(noir,(0,.461,0),.17,.048,M,12)
    cylinder('e6ae3c',(0,.499,0),.175,.052,M,12)
    box(M,dark,(0,.045,.141),(.111,.039,.082))
    plate('samplebin',(0,.325,.172),.218,.062)


def mop():
    box(M,gray,(0,.317,0),(.534,.565,.431))
    box(M,dark,(0,.608,0),(.453,.037,.35))
    for i in BOTH:
        line(G,mahogany,(i*.1,.467,0),(i*.161,1.66,-.117),.032)
        ball(F,'9d9781',(i*.131,.625,0),(.106,.186,.112),8,6)
    box(S,zinc,(0,.842,-.189),(.526,.049,.051))


def drip():
    for i in range(4):
        with at(O,(0,Q*i+.43,0)):
            casting((0,.117,0),(.212,.041,0),.024)
            rod(M,rubber,(.191,.032,-.019),(.191,.032,.019),.031,7,True)
    cylinder(zinc,(0,.572,0),.017,1.063,S)
    cylinder(deep,(0,1.092,0),.026,.079)
    cylinder(zinc,(0,1.536,0),.011,.864,S)
    for s in BOTH:
        cable(S,zinc,[(0,1.951,0),(.169*s,1.951,0),(.184*s,1.967,0),(.184*s,1.991,0)],.007,6)
    with at((.122,1.929,0),(0,-.12,.046)):
        ring(M,'d4d8c9',(0,.005,0),.024,.004,9,5)
        press(M,'b9cdc7',(0,-.143,0),(.153,.246,.051),.032,.01,3)
        press(M,'e7e8da',(0,-.128,.027),(.122,.108,.004),.006,.001,1)
        box(M,teal,(0,-.093,.03),(.108,.017,.002))
        for j in range(4): box(M,'899788',(-.011,-.119-j*.014,.03),(.07,.002,.002))
        cylinder('b0beb6',(0,-.287,0),.013,.071)
        cylinder('d2dbbe',(0,-.369,0),.014,.091)
        cable(M,'c6d2bf',[(0,-.408,0),(-.063,-.719,0),(-.082,-1.247,.031),(-.127,-1.322,.042),
                             (-.164,-1.271,.026),(-.16,-1.031,-.013)],.0042,5,smooth=2)


def trolley(crash=False):
    for i in BOTH:
        for j in BOTH:
            casting((i*.347,.073,j*.183),(i*.347,1.04,j*.183),.025)
        box(S,zinc,(i*.347,1.048,0),(.036,.029,.396))
    wheels(.321,.18)
    for y in (.193,.541,.903):
        box(S,zinc,(0,y,0),(.759,.037,.451))
        for s in BOTH: box(S,'788585',(0,y+.034,s*.214),(.758,.051,.022))
    if crash:
        box(M,wine,(0,.532,0),(.715,.637,.443))
        for i in range(4):
            y=.313+i*.151
            box(M,'a63b31',(0,y,.229),(.655,.142,.026))
            pull(0,y,.244)
            box(M,paper,(-.22,y,.246),(.092,.034,.006))
        with at((.1,.946,-.028),(0,-.17,0)): vitals(.395)
        cylinder(teal,(-.261,1.007,0),.054,.163)
    else:
        box(M,cream,(0,.35,0),(.651,.259,.383))
        for s in BOTH:
            box(M,aqua,(s*.156,.372,.201),(.302,.188,.026))
            pull(s*.156,.368,.219,.137)
        for j in range(5): vial(-.232+j*.103,.57,.043,pick(('926638',cream)),rand(.128,.17))
        for j in range(3): vial(.129+j*.083,.925,-.08,cap=wine if j else blue)
        box(S,zinc,(-.153,.94,0),(.271,.039,.219))
        for j in range(3):
            with at((-.166,.974,-.066+j*.048),(0,.13,0)):
                rod(S,zinc,(-.086,0,0),(.091,0,0),.009,6)
                box(M,teal,(.051,0,0),(.038,.021,.029))


def vitals(w):
    h=w*.71
    press(M,cream,(0,h*.5,0),(w,h,.163),.027,.007)
    box(M,deep,(-.014,h*.54,.083),(w*.78,h*.767,.014))
    plate('pulse',(-.014,h*.54,.092),w*.738,h*.704,D)
    for j,c in enumerate((pool,'e5ad36','b94534')):
        box(M,c,(w*.428,.078+j*.043,.092),(.019,.023,.018))
    cable(M,dark,[(.17,.11,0),(.214,.097,.014),(.228,-.131,.031),(.094,-.202,0),(.114,.021,-.068)],.007,5,smooth=2)


def lcd():
    slab('283336',(0,.018,0),(.21,.026,.166))
    box(M,rubber,(0,.147,-.021),(.047,.271,.031))
    with at((0,.279,-.011),(-.076,0,0)):
        press(M,'1b2529',O,(.436,.323,.058),.016,.005,1)
        box(M,dark,(0,0,-.04),(.267,.214,.049))
        plate('records',(0,.005,.03),.405,.274,D)
        box(L,'9cfaa0',(.167,-.145,.031),(.01,.004,.002))
        for y in (-.04,.041):
            for j in range(5): box(M,noir,(0,y+j*.008,-.066),(.186,.004,.003))
    cable(M,noir,[(.018,.148,-.037),(.073,.031,-.097),(.141,.011,-.148),(.278,0,-.197)],.006,6,smooth=2)


def keyboard(x,y,z):
    with at((x,y,z),(.082,0,0)):
        box(M,dark,(0,.014,0),(.356,.022,.133))
        for j in range(5):
            for k in range(3):
                box(M,'596361',(-.093+k*.111,.029,-.043+j*.022),(.102,.012,.017))
        box(M,rubber,(-.044,.032,.046),(.12,.011,.018))
        for j in range(10): box(M,dark,(-.143+j*.022,.036,-.008),(.002,.004,.087))
        ball(M,dark,(.243,.022,0),(.031,.022,.056),9,5)
        cable(M,noir,[(.243,.016,-.04),(.218,.016,-.123),(.181,.022,-.153),(.037,.024,-.167)],.003,5)


def desk(w=1.34,d=.68):
    for s in BOTH:
        box(M,'cfc7ab',(s*(w*.5-.078),.401,0),(.049,.719,d-.08))
        box(M,deep,(s*(w*.5-.078),.038,0),(.054,.076,d-.072))
    box(M,'c6ceb9',(0,.48,d*.5-.109),(w-.156,.515,.047))
    box(G,mahogany,(0,.722,0),(w,.022,d))
    slab('ded2ac',(0,.752,0),(w,.046,d),.021)
    with at((-.41,0,0),(0,pi,0)):
        box(M,seam,(0,.452,0),(.309,.544,.52))
        for i in range(3):
            box(M,'b6bfaf',(0,.275+.179*i,.272),(.301,.172,.029))
            pull(0,.295+.179*i,.289,.137)


def workstation():
    desk(1.47,.699)
    with at((.29,.779,.111),(0,pi+.13,0)):
        lcd()
        keyboard(0,.003,.268)
    booklet(-.268,.777,.122,.11)
    with at((-.485,.78,-.16)):
        cylinder(blue,(0,.062,0),.049,.123)
        for i in range(5):
            rod(M,pick((dark,wine,zinc)),(0,.051,0),(rand(-.052,.055),rand(.148,.21),rand(-.064,.055)),.0055,5)
    # Stethoscope hung across an open corner.
    cable(M,deep,[(-.569,.795,.238),(-.408,.802,.281),(-.184,.783,.24),
                  (-.058,.794,.058),(-.15,.798,-.057),(-.328,.791,-.126)],.0063,6,smooth=2)
    cylinder(zinc,(-.315,.791,-.124),.023,.024,S)
    for i in BOTH: rod(S,zinc,(-.571,.794,.237),(-.587+i*.049,.799,.109),.005,6)


def locker():
    box(M,'738b80',(0,.356,0),(.462,.663,.422))
    slab(bone,(0,.716,0),(.507,.042,.464))
    for y,h in ((.256,.386),(.577,.209)):
        box(M,'a8cbbc',(0,y,.217),(.438,h,.031))
        pull(0,y+h*.259,.234)
    box(M,paper,(-.113,.522,.237),(.121,.047,.003))
    with at((-.113,.741,-.069)):
        lathe(M,pool,[(.289,.031,.031),(.266,.031,.031),(.227,.066,.066),
                      (.021,.068,.068),(0,.063,.063)],11)
        cylinder(cream,(0,.285,0),.039,.037)
        cable(M,deep,[(.049,.218,0),(.097,.208,0),(.092,.092,0),(.048,.076,0)],.012,6,smooth=2)
    cylinder(cream,(.088,.794,.074),.044,.109)
    cylinder('22473c',(.088,.846,.074),.039,.008)
    cylinder(teal,(.088,.828,.074),.045,.012)


def bench():
    box(M,dark,(0,.415,0),(1.351,.796,.541))
    for i in (-.51,-.17,.17,.51):
        for y,h in [(.657,.222),(.326,.432)]:
            box(M,'c1d0bf',(i,y,.271),(.331,h,.043))
            pull(i,y+h*.267,.295)
    box(M,teal,(0,.796,.018),(1.411,.052,.561))
    slab(bone,(0,.839,.005),(1.44,.044,.615))
    for i in range(4): vial(-.525+i*.113,.866,-.153,h=.166,cap=pool)
    box(S,'9baba4',(.281,.888,.019),(.417,.048,.302))
    box(M,'bdcbbf',(.281,.907,.019),(.398,.02,.277))


def carcase(w,d,h):
    box(M,'4f6865',(0,h*.5,-d*.455),(w-.038,h-.063,.039))
    box(M,seam,(0,.044,0),(w-.064,.088,d-.068))
    for s in BOTH: box(M,'c8d4c6',(s*(w*.5-.017),h*.5,0),(.034,h-.054,d))
    for y in (.109,h-.039): box(M,cream,(0,y,0),(w,.062,d))
    box(M,pool,(0,h-.008,0),(w+.013,.019,d+.012))


def storage(bottles=False):
    carcase(1.06,.45,1.88)
    for y in (.811,1.148,1.482): box(M,'b4bfae',(0,y,.012),(1.024,.032,.426))
    for s in BOTH:
        box(M,'b2c6b9',(s*.251,.467,.213),(.496,.642,.03))
        pull(s*.063,.594,.226,.148,True)
        box(M,zinc,(s*.027,1.317,.212),(.042,.983,.03))
        for y in (.862,1.762): box(M,gray,(s*.252,y,.213),(.487,.029,.025))
    if bottles:
        art('pharmacy',(0,1.317,.156),.979,.935,(.022,0,.619,.778))
    else:
        for k in range(3):
            for i in range(6):
                x=-.389+i*.154
                y=.828+k*.335
                h=rand(.122,.242)
                box(M,pick((paper,cream,gray,'9bbbc4')),(x,y+h*.5,.029),(.14,h,.253))
                box(M,pick((teal,wine,blue)),(x,y+h*.72,.157),(.134,.031,.004))
                box(M,deep,(x,y+h*.5,.157),(.095,.006,.003))


def bookcase():
    carcase(1.24,.45,1.89)
    for j in range(3):
        y=.413+j*.571
        art('files',(0,y,.131),1.174,.573)
        for s in BOTH: box(M,cream,(0,y+.285*s,0),(1.24,.034,.451))
        box(M,zinc,(0,y,.179),(1.201,.022,.109))
        for s in (-1,0,1):
            box(M,deep,(s*.385,y,.241),(.092,.019,.023))


def linen():
    carcase(1.31,.51,1.89)
    for j in range(4):
        y=.131+.422*j
        box(M,gray,(0,y,0),(1.29,.032,.501))
        for i in range(3):
            for k in range(3):
                x=(i-1)*.408+rand(-.017,.017)
                col=pick(('d7ddca','c5d5c9','7dada1','ebe4d1','bccac2'))
                box(F,col,(x,y+.076+k*.104,rand(-.02,.019)),(.376,.098,.417))
                box(F,tint(col,.72),(x,y+.065+k*.104,.214),(.327,.008,.026))


def herbs():
    box(G,'694327',(0,.981,0),(1.751,1.837,.464))
    for j in range(7):
        for i in range(7):
            x=(i-3)*.239
            y=.279+j*.233
            with at((x,y,rand(.231,.244))):
                box(G,pick(('905033','854629','9d6037','985c34')),O,(.228,.219,.047))
                box(S,gold,(0,.039,.025),(.119,.053,.005))
                plate('herb'+str(i+j*7),(0,.039,.029),.103,.039)
                rod(S,gold,(0,-.031,0),(0,-.031,.054),.018,6,True)
    for y in (.108,1.888): box(G,'512e20',(0,y,0),(1.836,.092,.568))
    for s in BOTH: box(G,'60341e',(s*.853,.975,.259),(.044,1.774,.039))


def trays():
    carcase(.61,.351,1.282)
    for j in range(4):
        files(0,.172+j*.259,.134,.449,7)
        box(M,gray,(0,.155+j*.259,0),(.577,.021,.332))
    plate('notes',(0,1.237,.185),.289,.062)


def fridge():
    box(M,gray,(0,.851,0),(.622,1.697,.542))
    for y,h in [(.55,1.022),(1.397,.622)]:
        press(M,cream,(0,y,.272),(.659,h,.081),.026,.007)
        pull(-.266,y,.315,.197,True)
    box(M,pool,(0,1.571,.317),(.607,.071,.01))
    box(L,'f09851',(.227,1.571,.324),(.028,.025,.008))
    box(M,paper,(.047,1.33,.324),(.193,.244,.006))
    for j in range(5): box(M,deep,(.035,1.418-j*.027,.328),(.143,.006,.003))
    box(M,wine,(.034,1.421,.331),(.151,.015,.003))


def icebox():
    with at(O,scale=(1.162,.869,1.02)): fridge()
    for i in range(6):
        box(M,deep,(.04,.837-i*.027,.324),(.341,.012,.009))


def plant():
    with at((0,0,0)):
        lathe(M,'9b6d50',[(.41,.209,.209),(.353,.201,.201),(.011,.136,.136)],13)
        cylinder('4f4733',(0,.399,0),.19,.022)
        cylinder('ca966b',(0,.361,0),.207,.024)
    for i in range(21):
        with at((0,.4,0),(0,i*2.399,0)):
            h,r=rand(.445,1.13),rand(.166,.435)
            def leaf(u,v):
                x=(u-.5)*.172*sin(v*pi)**.725
                return x,h*(1-v)-.164*(1-v)**5-.26*abs(x),.034+r*(1-v)**2
            for back in (False,True):
                grid(M,pick(('466d48','2d633d','7b994d','507a49')),(2,6),leaf,reverse=back)


def rack():
    for s in BOTH:
        casting((.286*s,.042,.147),(.286*s,1.411,-.18),.025)
        casting((.286*s,1.089,-.127),(.286*s,.04,-.181),.025)
        box(M,dark,(.287*s,.041,0),(.044,.058,.42))
    with at((0,.854,-.036),(-.229,0,0)):
        for j in range(3):
            y=-.421+j*.338
            box(M,blue,(0,y,0),(.61,.33,.038))
            for i in range(3):
                x=.195*(i-1)
                box(M,paper,(x,y,.038),(.177,.25,.026))
                art(('doctor','vaccination','booklet')[i],(x,y,.053),.176,.249)
            box(S,zinc,(0,y-.064,.07),(.617,.023,.042))
        box(M,cream,(0,.483,0),(.642,.164,.039))
        plate('rack',(0,.483,.023),.623,.137)


def sonar(ecg=False):
    # A 2007-style ultrasound cart: wheels, probe sockets, bundled leads,
    # the articulating display and trackball are readable from the doorway.
    wheels(.245,.242)
    slab(gray,(0,.137,0),(.622,.116,.624),.069)
    press(M,cream,(0,.496,-.086),(.478,.714,.397),.075,.014)
    for i in range(7):
        box(M,'667777',(0,.344+i*.028,.117),(.299,.013,.011))
    for s in BOTH:
        box(M,pool,(s*.225,.644,-.001),(.059,.407,.254))
    with at((0,.849,.049),(.178,0,0)):
        slab('7e958f',(0,-.035,0),(.691,.128,.52),.091)
        slab(bone,(0,.023,.009),(.704,.074,.537),.081)
        for j in range(3):
            for i in range(8):
                box(M,'57666b' if j==2 else gray,(-.231+i*.047,.068,-.104+j*.041),(.039,.019,.025))
        for i in range(4): cylinder(teal if i==3 else gray,(-.226+i*.054,.083,.116),.022,.049)
        ball(M,'517482',(.056,.068,.156),.041,9,5)
        for i in range(3):
            for j in range(4): box(M,blue if j==1 else zinc,(.167+i*.044,.074,-.031+j*.048),(.032,.03,.043))
        box(M,deep,(-.034,.068,.217),(.206,.002,.025))
    box(M,seam,(0,1.041,-.186),(.195,.366,.136))
    with at((0,1.335,-.162),(-.147,.122,0)):
        press(M,'acb1a0',O,(.612,.484,.186),.048,.012,2)
        press(M,'243633',(0,.018,.095),(.548,.416,.045),.034,.007,2)
        if ecg: plate('pulse',(0,.018,.119),.511,.381,D)
        else: art('sonogram',(0,.018,.119),.51,.382)
        for i in range(4): box(M,teal,(-.232+i*.038,-.212,.099),(.025,.019,.016))
    for j in range(3):
        with at((.336,.862,-.055+.122*j)):
            cable(M,'595d54',[(.026,.102,0),(.07,-.184,0),(.086,-.521+j*.056,.034),
                   (.02,-.67+j*.044,.076),(-.096,-.46,.073),(-.128,-.242,.096)],.008,6,smooth=3)
            with at((.016,.09,0),(0,0,-.21)):
                press(M,bone,O,(.041,.146,.043),.013,.006,1)
                press(M,teal,(0,.068,0),(.065,.052,.046),.017,.003,1)


def monitor():
    with at(O,scale=(.804,.806,.812)): sonar(True)
    box(M,paper,(-.279,.572,.024),(.162,.032,.178))
    with at((-.274,.426,.111),(-.083,0,-.046)):
        plate('trace',O,.16,.263)


def scale():
    slab('aaa998',(0,.062,0),(.447,.13,.562),.05)
    slab(deep,(0,.132,.029),(.39,.025,.418))
    casting((0,.137,-.217),(0,1.925,-.217),.051)
    box(M,cream,(0,1.163,-.187),(.064,1.484,.015))
    for i in range(60): box(M,dark,(-.012,1.865-i*.024,-.177),(.018 if i%5 else .038,.003,.003))
    box(M,pool,(0,1.76,-.103),(.11,.073,.246))
    press(M,cream,(0,.992,-.164),(.237,.168,.101),.018,.005)
    box(M,dark,(0,1.,-.105),(.189,.074,.01))


def lamp(clinical=False):
    cylinder(zinc,(0,.049,0),.241,.072,S,16)
    cylinder(cream,(0,.579,0),.026,1.106)
    for y in (.181,.938,1.105): cylinder(teal,(0,y,0),.044,.061)
    cable(S,zinc,[(0,1.064,0),(0,1.34,0),(.26,1.742,.047),(.572,1.608,.076)],.018,9)
    cable(M,dark,[(0,.607,-.043),(-.041,1.381,.011),(.258,1.68,.022),(.58,1.59,.003)],.005,5,smooth=2)
    for p in [(0,1.34,0),(.26,1.742,.047),(.572,1.608,.076)]: ball(M,teal,p,.043,9,5)
    with at((.594,1.521,.081),(-.561,0,.632)):
        lathe(M,cream,[(.073,.027,.027),(.015,.104,.104),(-.072,.182,.182),(-.093,.182,.182),(-.093,.152,.152)],16)
        cylinder('ecfeff' if clinical else 'ff8b53',(0,-.085,0),.152,.016,L,16)
        for i in range(-3,4):
            d=sqrt(.152**2-(i*.039)**2)
            casting((i*.039,-.101,-d),(i*.039,-.101,d),.004,seam)


MODULES=dict(waiting=waiting,chair=chair,shortseat=shortseat,redchair=redchair,stool=stool,
             recliner=recliner,exam=exam,cot=cot,rescue=lambda:exam(True),screen=screen,
             basin=basin,toilet=toilet,pail=pail,mop=mop,drip=drip,trolley=trolley,crash=lambda:trolley(True),
             desk=desk,workstation=workstation,locker=locker,bench=bench,storage=storage,
             bottles=lambda:storage(True),bookcase=bookcase,linen=linen,herbs=herbs,trays=trays,fridge=fridge,
             icebox=icebox,plant=plant,rack=rack,sonar=sonar,monitor=monitor,scale=scale,
             lamp=lamp,lampstand=lambda:lamp(True))
# Repeated steelwork shares the same buffers across floors, including the
# pumps on the 8 real hospital beds. Singletons stay in the storey batch.
SHARED=('switchback','waiting','chair','stool','drip','locker','workstation','trolley','basin','exam',
        'recliner','storage','bottles','bench','pail','toilet','plant','bookcase')

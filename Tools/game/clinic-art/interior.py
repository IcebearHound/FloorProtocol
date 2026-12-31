"""Fixed work by storey. The dry wall faces themselves remain a single
native WardWalls run; here we make their reveals, tracks and furniture.
"""
from fixtures import *
from stairwell import top_rail
from recovery import bars, wheel
from vinyl import lay
from ward import bed_linen, slider, privacy, cardigan, basin_under_bed

brass='ccac6a'
# Painted steel, separate from the old green enamel on the numbered signs.
milk='f5edda'
porcelain='bfd9ef'
cobalt='416c99'


def frame(width,height,d=.046,finish=S,c=zinc,rim=.021):
    box(M,dark,(0,0,-d/2),(width+.017,height+.017,d))
    for s in BOTH:
        box(finish,c,(s*(width+rim)*.5,0,-.005),(rim,height+.006,.024))
        box(finish,c,(0,s*(height+rim)*.5,-.005),(width+rim*2,rim,.024))


def sign(k,w,h,y,style):
    with at((0,y,0)):
        if style in ('hang','plinth','blade'):
            for s in BOTH:
                x=s*w*.359
                if style!='plinth':
                    rod(S,zinc,(x,0,-.019),(x,2.49-y,-.019),.011,6)
                    box(M,gray,(x,2.488-y,-.019),(.072,.023,.068))
                else:
                    box(S,gray,(x,-(y+h*.5)*.5,-.021),(.074,y-h*.5,.053))
                    box(S,seam,(x,.032-y,-.019),(.198,.064,.441))
        frame(w,h)
        plate(k,(0,0,.0015),w,h,D if k=='exit' else T)
        if style=='plinth':
            with at((0,0,-.047),(0,pi,0)): plate('wards',O,w,h)
        if style=='blade':
            with at((0,0,-.048),(0,pi,0)): plate(k,O,w,h)
        if style=='map':
            for s in BOTH:
                for j in BOTH:
                    ball(S,gray,((w*.5-.036)*s,(h*.5-.036)*j,.004),(.008,.008,.004),6,4)


def picture(key,w,h,y):
    with at((0,y,0)):
        if key=='pennant':
            # Velvet hangs on a gilded rod and a braided pair of ties.
            rod(G,'5f391d',(-w*.6,h*.508,0),(w*.6,h*.508,0),.013,9)
            for s in BOTH:
                ball(S,gold,(s*w*.603,h*.507,0),.021,9,5)
                cable(F,gold,[(s*w*.46,h*.51,0),(s*w*.221,h*.648,-.022),
                              (0,h*.707,-.045)],.005,5)
            def hang(u,v):
                return ((u-.5)*w,(.5-v)*h,.006+.004*sin(u*31+v*1.6)+.013*sin(pi*v))
            grid('Art_pennant',WHITE,(28,6),hang)
            for i in range(31):
                x=w*(i/30.-.5)
                line(F,pick((gold,brass,'d6b36a')),(x,-h*.498,.009),(x,-h*.543,.008),.009)
            return
        if key=='radiograph':
            frame(w,h,.081,M,bone,.037)
            for s in BOTH: box(L,'e2faff',(s*w*.481,0,.005),(.02,h,.012))
            box(M,deep,(0,h*.458,.013),(.263,.047,.02))
        elif key in ('lineup','shift'):
            frame(w,h,.047,G,'673e21',.041)
            for s in BOTH: box(S,brass,(0,s*h*.504,.005),(w+.022,.008,.013))
            if key=='shift':
                box(G,mahogany,(0,-h*.5-.013,.039),(w+.046,.033,.133))
                for j in range(4):
                    box(M,pick((bone,'f6ecd4','ccac8b')),(.368+.089*j,-h*.5+.01,.068),(.065,.013,.014))
        else:
            frame(w,h,.026,S,'9a9c82',.014)
        art(key,(0,0,.003),w,h)


def doorway(w,k,low,top):
    if low:
        # Deep pass-through; the lower part of both service windows remains
        # open over the counter. No transparent collision across the room.
        for s in BOTH:
            box(S,gray,(s*(w*.5-.022),(low+top)*.5,0),(.064,top-low,.182))
        box(M,pool,(0,top-.025,0),(w,.05,.191))
        box(S,zinc,(0,top-.051,0),(w,.016,.196))
        if k in ('labglass','supply'):
            box(S,zinc,(0,(top+low)*.5,0),(.043,top-low,.14))
            box(M,deep,(0,low,0),(w,.066,.294))
            box('Frost','adcdc5',(0,(top+low)*.5,0),(w-.066,top-low-.048,.007))
            return
        if k=='cash':
            # Short side lights leave two one-metre service apertures.
            # The central mullion belongs to the numbered counter unit.
            slab(bone,(0,low+.021,0),(w+.094,.042,.214))
            for s in BOTH:
                box('Frost','dfefe6',(s*w*.438,(low+top)*.5,0),(w*.104,top-low-.082,.008))
                box(S,zinc,(s*w*.386,(low+top)*.5,0),(.024,top-low,.047))
            return
        box(M,cobalt,(0,low-.043,0),(w+.083,.088,.638))
        slab(bone,(0,low,0),(w+.121,.049,.668))
        for s in (-1,0,1):
            box(S,gray,(s*w*.492,(low+top)*.5,0),(.042,top-low,.096))
        # Keep the 204 records hatch as drawn. Only 205 gets a short
        # transom clear of the seated technicians' sightline.
        lip=.207 if k=='draw' else .609
        height=lip-.047
        for s in BOTH:
            box('Frost','d9e1dd',(s*w*.245,top-.038-height*.5,-.011),(w*.482,height,.009))
            box(S,gray,(s*w*.245,top-lip,-.01),(w*.481,.032,.055))
            if k=='draw':
                slab('648bb6',(s*w*.234,low+.069,.083),(.382,.088,.213),.045)
                vial(-.349*s,low+.025,-.098,cap=wine)
            elif s>0: booklet(.566*s,low+.026,.066,.14*s)
        return
    c=wine if k=='104' else blue if k.startswith('2') else '6487ac'
    for s in BOTH:
        p=s*(w*.5-.019)
        box(M,c,(p,top*.5,0),(.092,top,.183))
        box(S,zinc,(p,.191,0),(.097,.382,.186))
        box(M,gray,(p-s*.031,1.057,0),(.021,2.087,.149))
        for j in BOTH:
            box(S,gray,(p+s*.026,1.072,.095*j),(.024,2.136,.011))
    box(M,c,(0,top-.012,0),(w+.094,.074,.191))
    box(S,zinc,(0,.004,0),(w-.11,.008,.16))
    for s in BOTH: box(M,seam,(0,.008,.052*s),(w-.111,.003,.009))
    # A parked sliding leaf on the room side with a narrow safety light.
    # Keep both door jambs and the full reach of the corridor clear.
    pocket={'wc':1,'101':1,'102':-1,'103':-1,'104':1,'105':1,'201':1,'202':-1,
            '203':-1,'204':-1,'205':-1,'206':1,'207':-1,'208':1}
    if k in pocket:
        side=pocket[k]
        ext=.43 if w>1.7 else .32
        x=side*(w*.5+ext*.5-.043)
        with at((x,0,-.131)):
            box(M,bone,(0,1.048,0),(ext,2.075,.065))
            for f in BOTH:
                box(M,c,(0,.164,.036*f),(ext,.26,.016))
                box(S,gray,(0,1.539,.036*f),(.142,.568,.019))
                box(M,'719391',(0,1.539,.049*f),(.111,.532,.012))
                pull(-side*.079,.993,.039*f,.264,True)
            for s in BOTH: box(M,c,(s*(ext/2-.014),1.048,0),(.029,2.077,.086))
        box(M,c,(side*.192,2.132,-.13),(w+.51,.076,.116))
    with at((0,0,.113)):
        sign(k,min(w-.122,1.336),.24,2.296,'lintel')


def fluorescent(mode):
    # Twin T8 tubes, folded reflectors, aged ballast and white sockets.
    box(M,seam,(0,2.474,0),(1.278,.041,.263))
    box(M,cream,(0,2.449,0),(1.251,.031,.236))
    box(S,'909c94',(0,2.426,0),(1.247,.033,.051))
    tone='fffad8' if mode=='warm' else 'e7f1ff' if mode=='cool' else 'd9efed'
    for s in BOTH:
        mat='Cold' if mode=='weak' and s==1 else L
        rod(mat,tone,(-.579,2.408,s*.074),(.579,2.408,s*.074),.017,7,True)
        for p in BOTH:
            box(M,'c8c9af',(p*.598,2.416,s*.073),(.044,.069,.049))
            box(S,seam,(p*.571,2.409,s*.074),(.023,.038,.036))
        with at((0,2.429,.132*s),(s*.36,0,0)):
            box(M,'d5d8c6',O,(1.271,.066,.013))


def lift(n):
    box(S,'595f5b',(0,1.144,.014),(2.197,2.295,.048))
    for s in BOTH:
        box(S,'738780',(s*.49,1.049,.049),(.965,2.098,.041))
        box(S,zinc,(s*.49,1.074,.075),(.914,2.026,.017))
        box(S,'80908b',(s*1.049,1.094,.089),(.134,2.198,.147))
        for t in (-.003,.003):
            box(S,'536360',(s*.049+t,1.059,.086),(.004,2.032,.005))
        box(S,gray,(s*.492,.089,.093),(.922,.147,.021))
    box(S,zinc,(0,2.197,.094),(2.232,.164,.142))
    box(M,noir,(0,2.21,.169),(.287,.112,.016))
    plate('b'+str(n),(0,2.214,.178),.118,.084,D)
    box(S,zinc,(-1.205,1.218,.077),(.161,.466,.069))
    for s in BOTH:
        with at((-1.20,1.217+s*.083,.122),(Q,0,0)):
            cylinder(noir,O,.046,.016,S)
            cylinder('69776d',(0,.013,0),.034,.012)
    # The note is fixed to both stopped leaves, not an interactable switch.
    with at((-.035,1.536,.102),(0,0,-.05)):
        box(M,paper,O,(1.101,.316,.011));plate('closed',(0,0,.01),1.063,.246)
        for s in BOTH:
            with at((s*.469,.143,.012),(0,0,s*.53)): box(M,'ccb883',O,(.14,.041,.005))
    for i in range(3): box(S,'82928e',(0,.012,.118+i*.033),(1.933,.024,.028))


def entrance():
    # Parked glazed leaves on the OUTSIDE. Original centre threshold, jambs,
    # operable upper glass, fascia and bus-road grade remain untouched.
    for s in BOTH:
        with at((s*2.924,0,.327)):
            for t in BOTH: box(S,zinc,(t*.917,1.162,0),(.061,2.324,.086))
            for y in (.077,2.277): box(S,'8f9c94',(0,y,0),(1.889,.113,.093))
            box('Frost','b6d2c7',(0,1.186,0),(1.779,2.134,.008))
            box(M,teal,(0,1.26,.026),(1.791,.148,.028))
            box(M,cream,(0,1.35,.026),(1.799,.015,.026))
            plate('automatic',(0,1.26,.046),.671,.14)
            pull(-.838*s,1.108,.056,.557,True)
        # Hospital badge integral to the enamel canopy, not a game marker.
        with at((s*5.49,2.864,.349)):
            ring(S,'babda4',O,.227,.014,24)
            box(L,'77c7a2',O,(.119,.367,.036));box(L,'84d3b1',(0,0,.003),(.371,.113,.037))
    box(S,'8a9b98',(0,2.416,.351),(7.817,.146,.162))
    box(M,noir,(0,2.398,.445),(.438,.124,.101))
    ball(M,'12433f',(0,2.376,.484),(.097,.059,.043),9,5)
    box(L,'7df5a6',(.094,2.373,.496),(.018,.011,.006))
    for i in (-4,-2,0,2,4): box(L,'fcf3d1',(i*1.107,3.167,1.25),(.906,.012,.166))
    # A lit projecting night-service box is legible from along the road.
    with at((4.031,0,1.014),(0,Q,0)):
        box(M,wine,(0,2.369,0),(1.501,.411,.148))
        for s in BOTH:
            with at((0,2.364,.076*s),(0,pi if s<0 else 0,0)):
                plate('silent',O,1.469,.36,D)
            casting((s*.541,2.52,0),(s*.541,3.207,0),.039)
    with at((-4.061,1.529,.224)):
        box(M,cream,O,(.631,.429,.183))
        plate('attendant',(0,.079,.096),.583,.148)
        with at((0,-.093,.114),(Q,0,0)):
            cylinder(zinc,O,.073,.038,S)
            cylinder(wine,(0,.037,0),.048,.041)


def skirt(which):
    # Only face and end returns below the measured 1.048 m top. The nurse,
    # supply case, jobs and medicine demonstration own the top.
    register=which=='register'
    color=milk if register else '845638'
    box(M,'7698bb' if register else 'a5bfb0',(0,.505,0),(2.385,.949,.063))
    box(S,gray,(0,.096,.01),(2.421,.166,.077))
    box(M,cobalt if register else deep,(0,.931,.019),(2.424,.093,.078))
    for s in BOTH:
        box(M,color,(s*1.156,.516,-.695),(.095,.939,1.397))
        box(S,gray,(s*1.164,.487,.026),(.091,.918,.04))
    for i in range(14):
        box(M,porcelain if register else '7e9ba2',((i-6.5)*.155,.391,.037),(.145,.394,.021))
    box(M,color,(0,.692,.043),(2.229,.367,.045))
    if which=='transfer':
        plate('receipt',(0,.684,.068),1.427,.299)
    else:
        for y in (.524,.832):
            box(S,zinc,(0,y,.071),(2.211,.013,.012))


def call_box():
    # Dedicated linoleum shelf. The real ivory exchange replaces the stock
    # phone on this precise plane, so hand contacts land on all four keys.
    for x in BOTH:
        box(M,porcelain,(x*.568,.54,.512),(.069,.951,.989))
        box(S,zinc,(x*.568,.64,1.01),(.069,.663,.021))
        box(M,cream,(x*.57,1.374,.19),(.066,.719,.312))
    box(M,'849cba',(0,.5,.11),(1.155,.981,.088))
    box(M,deep,(0,.096,.588),(1.165,.129,.677))
    slab(cream,(0,1.016,.512),(1.24,.064,1.106))
    box(S,zinc,(0,.983,1.05),(1.182,.026,.019))
    box(M,teal,(0,.856,.909),(1.12,.211,.073))
    plate('local',(0,.856,.951),.839,.174)
    box(M,'264945',(0,1.442,.046),(1.083,.851,.099))
    box(M,milk,(0,1.432,.101),(1.038,.718,.032))
    plate('directory',(0,1.459,.119),.774,.401)
    box(S,seam,(0,1.235,.148),(.064,.044,.072))
    box(M,cobalt,(0,1.862,.172),(1.21,.338,.354))
    plate('internal',(0,1.862,.355),1.159,.218)
    box(L,'ffe7bf',(0,1.69,.261),(.903,.017,.095))
    # There is a physical directory and pencil alongside the phone.
    for j in range(4):
        box(M,paper,(-.418,1.056+j*.009,.385),(.146,.01,.258))
    box(F,'8a432b',(-.417,1.09,.383),(.158,.006,.261))
    cable(M,noir,[(.19,1.058,.76),(.264,1.059,.604),(.278,1.057,.43),
                  (.144,1.058,.26),(0,1.056,.151),(0,1.235,.151)],.006,6,smooth=2)
    casting((.368,1.055,.717),(.476,1.056,.545),.01,wine,M)


def counter():
    # A separate right-angle window. A 96 cm clear staff entrance is
    # left at the end; nothing projects into the moving trolley lane.
    slab(bone,(0,1.015,0),(2.43,.066,.86))
    box(M,'799dc6',(0,.535,-.04),(2.357,.91,.69))
    box(M,seam,(0,.121,-.03),(2.337,.181,.761))
    for i in range(18):
        box(M,'a9cdee',((i-8.5)*.13,.576,.318),(.121,.76,.038))
    box(S,gray,(0,.459,.339),(2.379,.026,.036))
    box(M,'375a80',(0,.719,.354),(1.63,.358,.042))
    plate('order',(0,.719,.381),1.457,.301)
    for s in BOTH:
        box(M,milk,(s*1.172,1.242,0),(.072,2.48,.788))
        box(S,zinc,(s*1.174,1.25,.406),(.079,2.5,.045))
        box(S,zinc,(s*.466,1.643,.097),(.041,1.196,.061))
        box('Frost','cbddd8',(s*.804,1.632,.083),(.653,1.165,.006))
        box(S,zinc,(s*.812,1.579,.097),(.674,.053,.074))
        box(M,porcelain,(s*.817,1.261,.08),(.654,.428,.048))
    plate('pharmacist',(.818,1.287,.108),.566,.121)
    # One end wall closes at the return to the bank of drawers.
    box(M,'dce8f1',(-1.178,1.235,-1.136),(.092,2.47,1.46))
    box(M,'334c68',(0,2.346,.089),(2.41,.294,.155))
    box(L,'fff4e4',(0,2.178,.019),(1.776,.042,.047))
    box(S,zinc,(0,1.89,.097),(2.266,.041,.068))
    box('Frost','c4ddd2',(0,2.041,.083),(2.27,.284,.009))
    # The removable hatch tray and its issued contents are separate
    # finishes in pharmacy.py. They stand on this stone slab at y=1.048.


def folder():
    # An inclined tray: the visitor can see the pink carbon and photograph
    # over the brass lip from the standing mark, not just in close-up.
    for s in BOTH:
        box(M,'735338',(s*.198,1.033,-.106),(.052,.097,.036))
    with at((0,1.047,0),(.394,0,0)):
        slab('987858',O,(.495,.019,.269),.018)
        for i in range(4):
            box(M,'e5d9c2',(rand(-.008,.008),.012+.003*i,0),(.464,.003,.237))
        with at((-.069,.025,0),(-Q,.024,0)): art('carbon',O,.302,.201)
        with at((.101,.029,-.022),(-Q,-.131,0)):
            box(M,bone,O,(.217,.149,.002))
            art('window_seat',(0,0,.0014),.206,.137)
        for s in BOTH:
            box(M,'84614b',(s*.246,.016,0),(.012,.055,.257))
    box(M,'9c4837',(0,1.022,.132),(.502,.074,.018))
    plate('notice',(0,1.022,.142),.405,.067)


def receiver():
    # A dark moulded handset on a brass fork. Real twisted pair coils,
    # rubber strain relief and the thin parting line along the bakelite.
    ebon='243632'
    with at((.537,1.013,.058)):
        press(M,'68796f',(0,0,-.052),(.193,.437,.14),.049,.007,4)
        press(M,'d0c9a8',(0,0,.013),(.182,.425,.04),.036,.006,4)
        for s in BOTH:
            box(S,brass,(s*.042,.083,.089),(.014,.021,.109))
            rod(S,brass,(s*.042,.083,.142),(s*.042,.114,.142),.008,8,True)
            rod(S,seam,(0,.176*s,.025),(0,.176*s,.036),.011,10,True)
            y=.135*s
            with at((0,y,.087),(-Q-s*.209,0,0)):
                lathe(M,ebon,[(.072,.002,.002),(.068,.041,.042),(.057,.051,.057),
                               (.041,.056,.058),(.018,.06,.061),(.002,.06,.062),
                               (-.021,.063,.065),(-.029,.059,.062),(-.034,.013,.014)],24)
                for h in (-.013,-.006,.001):
                    with at((0,h,0),(Q,0,0)): ring(M,'162723',O,.061,.0024,24,5)
                with at((0,.037,0),(Q,0,0)): ring(M,'4c6055',O,.057,.0016,24,5)
        bend=[(0.,-.135,.121),(0.,-.083,.157),(0.,0.,.163),(0.,.083,.157),(0.,.135,.121)]
        cable(M,ebon,bend,[.046,.032,.028,.032,.046],14,smooth=4,oval=.847,caps=True)
        for s in BOTH:
            cable(M,'364740',[(s*.028,-.119,.144),(s*.029,-.071,.157),(s*.027,0,.163),
                              (s*.029,.071,.157),(s*.028,.119,.144)],.0018,6,smooth=3)
        rod(M,rubber,(0,-.18,.104),(0,-.229,.104),.012,10,True)
        for i in range(5): ring(M,ebon,(0,-.19-i*.008,.104),.012,.0024,10,5)
        flex=[(0,-.229,.104)]
        for i in range(211):
            f=i/210.
            phase=f*tau*26.
            flex.append((.098*cos(f*pi)-.094+.011*sin(phase),
                         -.242-.249*sin(pi*f)+f*.055,.104-.101*f+.011*cos(phase)))
        flex.append((-.214,-.167,-.018))
        cable(M,'24302e',flex,.0038,6)


def relay():
    # A wall phone, the handset and flex sit outside the live brass keys.
    # Both line lamps and all three contacts are fitted by the game.
    receiver()
    box(S,gray,(0,1.005,-.035),(.817,.444,.112))
    press(M,'30413e',(0,1.018,.037),(.834,.412,.128),.026,.008,4)
    press(M,'d5d0b8',(0,1.018,.103),(.803,.385,.022),.024,.004,3)
    plate('switch',(0,1.018,.116),.795,.384)
    for x in (-.264,.264):
        for y in (.077,.101):
            for i in range(7):
                u=x+(i-3)*.017
                rod(M,dark,(u,1.018+y,.116),(u,1.018+y,.1172),.0055,9,True)
        rod(S,'8d805f',(x,1.068,.117),(x,1.068,.124),.019,18,True)
        ball(M,'50251c',(x,1.068,.125),(.016,.016,.008))
    for x in (-.264,0,.264):
        rod(M,dark,(x,.989,.117),(x,.989,.129),.057,32,True)
        rod(S,zinc,(x,.989,.13),(x,.989,.135),.051,32,True)
        rod(M,'356461' if x else '9d412f',(x,.989,.135),(x,.989,.157),.044,32,True)
        rod(M,'548d80' if x else 'b94e33',(x,.989,.157),(x,.989,.159),.041,32,True)
    for x in BOTH:
        for y in BOTH:
            rod(S,seam,(x*.366,1.018+y*.159,.116),(x*.366,1.018+y*.159,.12),.008,8,True)
    cable(M,'8b8770',[(0,.916,.034),(.045,.729,.039),(.011,.46,-.031),
                       (.017,.192,-.031),(.062,.131,-.041),(.08,.123,-.087)],.013,8,smooth=3)


def dispensary():
    # Recessed, shallow upper store. Four glazed bays and printed cartons;
    # never back the till with a texture-only plywood picture.
    box(M,seam,(0,1.702,.031),(3.172,1.322,.041))
    art('pharmacy',(0,1.704,.061),3.109,1.264)
    for i in range(5):
        box(S,zinc,((i-2)*.783,1.71,.09),(.032,1.328,.145))
    for y in (1.047,2.372):
        box(M,cream,(0,y,.084),(3.187,.052,.169))
        box(S,gray,(0,y,.171),(3.199,.026,.017))
    for x in (-.803,.769): pull(x,1.632,.117,.174,True)


def queue():
    # The whole display is one emissive island, front and rear in sync.
    box(M,'244348',(0,2.243,0),(3.314,.418,.166))
    for s in BOTH:
        box(S,gray,(s*1.342,2.389,0),(.044,.222,.079))
        box(S,seam,(s*1.642,2.245,.088),(.041,.422,.019))
    plate('queue0',(0,2.245,.086),3.209,.349,'Amber')
    box(M,noir,(0,2.243,-.086),(3.243,.353,.016))
    with at((0,2.243,-.099),(0,pi,0)): plate('queue0',O,3.209,.349,'Amber')


def gas(number):
    with at(scale=(.868 if number else 1,1.,1.)):
        headrail(number)


def headrail(number):
    # Bedhead rail and medical outlets. Soft reading strip below the window
    # cross rail, with a real call cord and an individual bed number.
    box(M,'8d9994',(0,1.422,.008),(1.727,.249,.091))
    box(M,bone,(0,1.422,.043),(1.703,.211,.064))
    for y in (1.364,1.497): box(M,pool,(0,y,.081),(1.69,.019,.012))
    for i in (0,1):
        with at((-.548+i*.134,1.428,.094),(Q,0,0)):
            cylinder(zinc,O,.05,.035,S)
            cylinder(blue if i else teal,(0,.029,0),.035,.026)
            cylinder(rubber,(0,.044,0),.019,.022)
    for x in (.021,.121,.221):
        box(M,gray,(x,1.43,.084),(.091,.091,.019))
        for s in BOTH: box(M,dark,(x+s*.016,1.427,.096),(.008,.021,.004))
    box(M,teal,(.453,1.417,.095),(.108,.146,.031))
    box(M,wine,(.453,1.436,.116),(.042,.026,.013))
    cable(M,'776e5f',[(.452,1.367,.115),(.56,1.093,.128),(.644,.984,.141),
            (.72,1.096,.122),(.693,1.313,.117)],.007,6,smooth=2)
    press(M,cream,(.689,1.321,.126),(.056,.121,.026),.021,.005,1)
    box(M,wine,(.689,1.351,.142),(.026,.024,.008))
    if number:
        box(M,cream,(-.681,1.735,.041),(.281,.198,.064))
        plate('b'+str(number),(-.682,1.735,.075),.261,.177)
        box(M,gray,(0,1.978,.013),(.91,.069,.158))
        box(L,'f0d7a3',(0,1.941,.054),(.852,.019,.096))


def chair_number(i):
    box(M,cream,(0,1.664,0),(.261,.179,.044))
    plate('b'+str(i),(0,1.664,.026),.242,.152)
    for s in BOTH:
        casting((s*.096,1.691,0),(s*.096,2.47,0),.009)


def curtain(track,filled,side):
    box(S,zinc,(0,2.434,0),(track,.064,.046))
    box(M,deep,(0,2.397,0),(track,.014,.028))
    for s in BOTH: casting((s*track*.431,2.438,0),(s*track*.431,2.499,0),.024)
    with at(((track-filled)*.5*side,0,0)):
        for i in range(13):
            x=(i/12-.5)*filled
            box(S,gray,(x,2.33,0),(.015,.151,.013))
            ring(S,zinc,(x,2.236,0),.032,.004,7,4)
        drape(filled,1.955,2.237,14,'bfd9ee')


def shade():
    # A substantial division post between the shared sashes: no daylight
    # seam across the end of the partition, even from the outside.
    box(S,'84938c',(0,1.749,.01),(.169,1.086,.098))
    for s in BOTH: box(M,seam,(s*.082,1.749,-.027),(.013,1.06,.028))


def return_panel():
    # Laminate stall return with stainless shoes; stop short of the
    # ceiling and keep the whole bottom edge off the wet floor.
    box(M,'b2c8df',(0,1.051,0),(1.074,1.746,.032))
    for s in BOTH:
        box(S,zinc,(s*.537,1.047,0),(.026,1.807,.048))
        box(S,gray,(0,1.053+s*.88,0),(1.079,.025,.048))
        x=.451*s
        cylinder(zinc,(x,.087,0),.019,.174,S)
        cylinder(gray,(x,.013,0),.046,.026,S)
    box(S,gray,(0,1.939,0),(1.098,.038,.05))


def accessible():
    for s in BOTH:
        cable(S,zinc,[(s*.356,.757,-.479),(s*.356,.754,.266),(s*.356,.699,.328),(s*.356,.131,.328)],
              .022,8,smooth=2)
        rod(M,'cea855',(s*.356,.757,-.147),(s*.356,.757,.221),.024,8)


def station():
    # Stone-topped U, open on the duty side. A low work surface lets a
    # seated nurse keep sight of the entire gallery and both rear portals.
    box(M,'8a7661',(0,.507,.244),(2.84,.979,.268))
    for s in BOTH:
        box(M,'eadac0',(s*1.232,.532,-.4),(.485,.984,1.553))
        box(S,'82938a',(s*1.231,.083,-.426),(.49,.136,1.539))
        slab(bone,(s*1.229,1.025,-.394),(.538,.066,1.647),.067)
        box(M,'547597',(s*1.457,.951,-.392),(.043,.071,1.569))
    for i in range(-8,9): box(M,milk,(i*.167,.555,.382),(.159,.842,.051))
    box(S,gray,(0,.098,.382),(2.918,.167,.069))
    box(M,'395372',(0,.814,.39),(2.986,.334,.065))
    art('signs_counter',(0,.806,.424),1.463,.319,(0.,.181,1.,.835))
    slab(bone,(0,1.026,.242),(2.984,.069,.408),.069)
    slab('e3d5bc',(0,.782,-.178),(2.319,.055,.573),.041)
    with at((.204,.814,-.087),(0,pi+.212,0)):
        lcd();keyboard(.035,.001,.251)
    booklet(-.527,1.064,.261,-.113,3)
    files(-1.228,1.071,-.47,.352,8)
    # Period wired desk phone, ink pad and date stamp.
    with at((1.19,1.121,-.692),(0,.24,0)):
        press(M,bone,O,(.238,.091,.207),.017,.007)
        for i in range(3):
            for j in range(4): box(M,seam,(-.027+i*.031,.051,-.053+j*.033),(.023,.012,.022))
        cable(M,teal,[(-.084,.065,-.064),(-.094,.109,-.047),(-.092,.111,.069),(-.089,.067,.086)],
            [.031,.02,.02,.033],7,smooth=2,caps=True)
        cable(M,dark,[(-.091,.072,.084),(-.185,.009,.151),(-.183,.016,-.153),(.013,.019,-.093)],.006,5,smooth=3)
    cylinder(wine,(-1.146,1.091,.104),.029,.061)
    cylinder(rubber,(-1.146,1.154,.104),.017,.067)
    box(M,wine,(-1.276,1.08,.108),(.107,.032,.081))


def staff():
    booklet(-.263,.779,.122,.12,4)
    cylinder(teal,(.252,.856,.055),.073,.143)
    cylinder(cream,(.252,.924,.055),.068,.011)
    with at((.328,.869,.061)): ring(M,teal,O,.041,.009,10,5)
    # A cheap wall clock left at the end of second shift.
    with at((0,1.782,-.349)):
        ring(M,teal,O,.211,.022,28)
        with at(O,(Q,0,0)): cylinder(bone,O,.201,.026,M,28)
        for i in range(12):
            with at(O,(0,0,pi*i/6)): box(M,noir,(0,.173,.016),(.007,.025,.004))
        casting((0,0,.019),(-.087,.031,.019),.016,dark,M)
        casting((0,0,.02),(.109,-.082,.02),.011,dark,M)


def lab():
    # Bench-top centrifuge, rack of sample tubes and binocular scope.
    with at((-.481,.863,.033)):
        press(M,bone,(0,.161,0),(.574,.321,.432),.046,.009)
        box(M,blue,(0,.147,.218),(.462,.119,.022))
        box(M,noir,(-.059,.149,.231),(.228,.086,.012))
        for s in BOTH: box(M,'e4ac51',(.159,.154+s*.022,.233),(.06,.022,.016))
        cylinder('8d9f96',(0,.314,0),.206,.036,S,18)
        cylinder('b4cbc5',(0,.338,0),.179,.033,M,18)
    with at((.298,.863,.069)):
        for y in (.011,.088): box(M,blue,(0,y,0),(.354,.017,.14))
        for x in range(7):
            for j in BOTH:
                cylinder('d7e0d8',((x-3)*.043,.097,j*.036),.013,.169,M,7)
                cylinder(wine if j<0 else gold,((x-3)*.043,.173,j*.036),.015,.029,M,7)
    with at((.957,.969,.035),(0,-.47,0)):
        slab('899687',O,(.262,.039,.353))
        cable(M,cream,[(0,.002,-.096),(0,.287,-.132),(0,.367,-.045),(0,.343,.072)],.034,9,smooth=2)
        box(M,dark,(0,.144,.037),(.181,.022,.148))
        cylinder(dark,(0,.258,.065),.03,.118)
        cylinder(zinc,(0,.324,.065),.057,.061,S)
        for s in BOTH:
            rod(M,dark,(.013*s,.353,.056),(.032*s,.447,.171),.022,8,True)
            rod(M,noir,(.032*s,.447,.173),(.036*s,.468,.201),.026,8,True)


def heart_trace():
    with at((0,1.635,0)):
        frame(1.05,.636)
        plate('trace',(0,0,.003),1.05,.636)


def bay06():
    sign('bay06',1.144,.282,1.69,'wall')


def bend(index):
    # These plates point *to* each floor. A common backer and an explicit
    # direction line leave no doubt this is the turning landing.
    box(M,'475853',(0,3.174,-.071),(3.588,.742,.076))
    box(M,'ccd2bc',(0,3.174,-.026),(3.562,.724,.025))
    for s in BOTH:
        x=.871*s
        plate('level'+str(index+(2 if s>0 else 1)),(x,3.067,.005),1.67,.279)
        plate('ascending' if s>0 else 'descending',(x,3.375,.008),1.531,.205)
    box(M,'6e776c',(0,3.978,-.036),(1.238,.16,.136))
    press(L,'e0f7e8' if index==0 else 'd0e3e6',(0,3.967,.042),(1.123,.112,.087),.039,.007,3)
    for s in BOTH:
        box(S,zinc,(.506*s,3.967,.047),(.029,.141,.103))


def under():
    # Close off the low headroom below the descending run. An inset fire
    # cabinet on this face is not a door into the slab.
    # Fill the triangular end below the return soffit. The face only
    # rises to the underside of that flight; the upper posts stay open.
    grid(M,'b7bdaa',(1,1),lambda u,v:(-1.029,(3.007-1.60*u)*v,-.01-3.2*u))
    box(M,'cccdb9',(-.036,1.499,-.097),(1.989,3.005,.166))
    box(M,'89b1a2',(-.036,.591,-.005),(1.989,1.182,.021))
    box(M,deep,(-.036,1.197,-.002),(1.989,.037,.043))
    box(M,deep,(-.036,.067,.003),(1.989,.134,.032))
    with at((0,-.23,.078)): fire()
    for s in BOTH:
        box(S,gray,(s*.881,1.462,.003),(.037,2.915,.028))
    box(M,pool,(0,2.476,.001),(1.911,.038,.026))


def receiving():
    # Overhead valance over the real dispatch table. No new screens at
    # the operator, trolley or nurse's edge.
    box(M,'70452d',(0,2.27,-.087),(2.69,.428,.252))
    box(M,'dfd5b8',(0,2.47,-.104),(2.76,.059,.328))
    for s in BOTH:
        box(M,'75533f',(s*1.312,2.311,-1.456),(.081,.314,2.683))
        box(S,brass,(s*1.312,2.146,-1.456),(.079,.015,2.683))
        box(S,brass,(s*1.176,2.267,.045),(.019,.369,.006))
    box(L,'ffe5ac',(0,2.048,-.097),(1.156,.018,.071))


def play():
    # Rounded kindergarten table, worn wooden counting beads, a few blocks
    # put away in one short line by the last child before closing.
    cylinder('ad8b63',(0,.431,0),.471,.071,G,32)
    cylinder('e6ce97',(0,.468,0),.456,.008,G,32)
    colors=['ae3e32','4b8294','dea044','5e9861']
    for i,x in enumerate(BOTH):
        for j,z in enumerate(BOTH):
            cylinder(colors[i*2+j],(x*.242,.209,z*.242),.039,.412,M,9)
    for i in range(3):
        with at((-.181+i*.154,.515,-.209),(0,.32*i,0)):
            press(G,colors[i],O,(.083,.083,.083),.009,.004,2)
    rod(M,teal,(-.23,.543,.138),(.23,.543,.138),.009,7)
    for s in BOTH: box(G,mahogany,(s*.229,.526,.138),(.03,.108,.065))
    for i in range(6): ball(G,colors[i%4],(-.181+.059*i if i!=5 else .181,.543,.138),.027,10,6)


def emergency_monitor():
    box(S,gray,(0,1.314,.127),(.473,.029,.289))
    with at((0,1.332,.111)): vitals(.416)


def clipboard():
    with at((0,1.559,0),(0,0,-.038)):
        press(M,'445b52',O,(.336,.466,.023),.016,.003)
        box(M,paper,(0,-.006,.014),(.287,.416,.012))
        art('chart',(0,-.006,.021),.286,.414)
        press(S,zinc,(0,.207,.033),(.151,.037,.022),.007,.002)
        ring(S,zinc,(0,.242,0),.022,.005,12,5)
        rod(S,gray,(0,.24,.023),(0,.24,-.099),.008,6,True)


def fire():
    # Flush wall cabinet. It sits in the return, never in free door width.
    box(M,'823a30',(0,1.56,-.019),(.634,.899,.086))
    box(S,gray,(0,1.571,.021),(.61,.837,.016))
    box(M,'862c24',(0,1.57,.037),(.571,.797,.016))
    with at((0,1.459,.052)):
        for i in range(6): ring(M,'dbc8a2',O,.11+i*.022,.009,18,5)
        rod(S,zinc,(-.116,0,.023),(.119,0,.023),.026,8,True)
    plate('hydrant',(0,1.817,.057),.43,.234)
    pull(.249,1.49,.057,.13,True)


def plug():
    box(M,cream,(0,1.319,-.017),(.261,.109,.061))
    for x in (-.084,0,.084):
        box(M,'c6bfa9',(x,1.319,.015),(.076,.079,.009))
        for s in BOTH: box(M,dark,(x+s*.012,1.312,.021),(.006,.016,.003))


def sharps():
    with at((-.234,.866,.018)):
        cylinder('dba539',(0,.089,0),.082,.173)
        cylinder('a34a30',(0,.178,0),.086,.024)
        box(M,deep,(0,.194,0),(.066,.008,.018))
        plate('samplebin',(0,.094,.083),.113,.038)
    for i in range(3):
        vial(.052+i*.146,.866,.108,cream,.145,.048,blue)


def belongings(kind):
    # A pair of worn slippers, soft luggage or fruit. The last bed has
    # no visitor; leave its shoes both pointing towards the exit.
    with at((-.186,.041,.076)):
        for s in BOTH:
            with at((s*.084,0,.043*s),(0,.26*s if kind!='shoes' else .01,0)):
                slab(deep,(0,-.029,0),(.12,.023,.263),.059)
                press(M,blue if kind!='fruit' else wine,(0,.008,-.055),(.119,.068,.081),.031,.004)
    if kind=='shoes': return
    with at((.247,.132,0),(0,.161,0)):
        if kind=='fruit':
            cylinder(mahogany,(0,-.029,0),.207,.204,M,14)
            for i in range(8):
                ball(M,pick(('bb4430','d6923d','92a650')),(.124*cos(i*.81),.101,.124*sin(i*.81)),.058,8,5)
            ring(G,mahogany,O,.186,.012,18,5,(0,pi))
        else:
            press(F,'695641',O,(.51,.259,.285),.053,.009)
            for x in BOTH:
                box(F,deep,(.154*x,0,.138),(.034,.23,.019))
                cable(F,dark,[(.154*x,.028,.139),(.148*x,.208,.076),(0,.247,.015)],.014,6,smooth=2)
            box(M,paper,(0,.044,.151),(.09,.059,.008))


TRIM=dict(call_box=call_box,counter=counter,relay=relay,folder=folder,clipboard=clipboard,fire=fire,plug=plug,belongings=belongings,sharps=sharps,lift=lift,entrance=entrance,skirt=skirt,dispensary=dispensary,queue=queue,gas=gas,
          chair_number=chair_number,curtain=curtain,shade=shade,accessible=accessible,return_panel=return_panel,
          station=station,staff=staff,lab=lab,heart_trace=heart_trace,bay06=bay06,bed_linen=bed_linen,slider=slider,
          bars=bars,wheel=wheel,privacy=privacy,cardigan=cardigan,basin_under_bed=basin_under_bed,
          bend=bend,under=under,head=top_rail,receiving=receiving,play=play,vitals=emergency_monitor)


def fit(a):
    lay(a)
    for key,x,z,q,y in a.modules:
        if key not in SHARED:
            with at((x,y,z),(0,q*Q,0)): MODULES[key]()
    for x,z,q,width,key,sill,top in a.doors:
        with at((x,0,z),(0,q*Q,0)): doorway(width,key,sill,top)
    for key,x,z,q,w,h,y,style in a.signs:
        with at((x,0,z),(0,q*Q,0)): sign(key,w,h,y,style)
    for key,x,z,q,w,h,y in a.pictures:
        with at((x,0,z),(0,q*Q,0)): picture(key,w,h,y)
    for x,z,q,mode in a.tubes:
        with at((x,0,z),(0,q*Q,0)): fluorescent(mode)
    for key,x,z,q,*rest in a.trims:
        with at((x,0,z),(0,q*Q,0)): TRIM[key](*rest)

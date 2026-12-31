"""Neighbourhood small wares. Blender 4.5 LTS; run in the same tree as mill.
Each room is an opaque batch, including the prints. The two red closing plates
have independent visibility. No layout, light, navmesh or gameplay export.
"""
import sys
from math import cos, sin, pi
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent/'last_service')]
import mill
from shop import (BOTH, FINISH, GAME, IVORY, O, Q, STEEL, UVS, WHITE, at, ball,
                  box, cable, grid, lathe, panel, paving, press, ring, rod, stock, tint)
from plan import drawing

OUT = GAME/'assets/neighborhood_life'
PAINT, ALLOY, GLAZE, CLOTH = 'Grey', 'Steel', 'Enamel', 'Cotton'
JADE, OAK, BLUE, WINE = '286762', 'a67047', '344b63', '984633'
SEAM, ZINC, SHELL, MANILA = '2e3632', '8a9a99', 'ece5cc', 'd4af79'
RECORD, REPORT, INDIGO, PEONY, CHECKS, TEA, PAPER, RABBIT, WRAP = range(9)
# Negative U selects a solid finish; V carries its roughness. Positive
# tiles are prints, lobby/lab plates, counter sheet, keyboard and forms.
for finish, rough in [(PAINT,.58),(ALLOY,.32),(GLAZE,.27),(CLOTH,.88)]:
    u = -2 if finish == ALLOY else -1
    UVS[finish] = (u,rough,u,rough)


def print_uv(i):
    x, y = i%3, i//3
    return ((x+.019)/3,(y+.019)/3,(x+.981)/3,(y+.981)/3)


def desk_uv(i):
    x,y=i%2,i//2
    return (3+(x+.01)/2,(y+.01)/3,3+(x+.99)/2,(y+.99)/3)


def plate(i, x,y,z, w):
    h = w/4
    press(GLAZE,WINE if i==3 else BLUE if i in (2,5) else JADE,(x,y,z-.019),
          (w+.016,h+.016,.036),.022,.005)
    if i>=4:
        uv = (2.003,(i-4+.009)/2,2.997,(i-4+.991)/2)
    else:
        uv = (1.003,(i+.016)/4,1.997,(i+.984)/4)
    panel(PAINT,WHITE,(x,y,z),(w,h),uv)


def disc(p, r,h, color=STEEL, m=ALLOY, n=12):
    x,y,z = p
    rod(m,color,(x,y,z),(x,y+h,z),r,n,True)


def slab(p, size, color, m=PAINT, bevel=.004):
    with at(p,(-Q,0,0)):
        press(m,color,O,(size[0],size[2],size[1]),.014,bevel,1)


def booklet(i, w=.158, d=.219, h=.009):
    box(PAINT,IVORY,(0,h*.5,0),(w,h,d))
    for k in (.24,.68):
        box(PAINT,'c4bca7',(0,h*k,d*.5),(w,.0007,.001))
    paving(PAINT,WHITE,(0,h+.0007,0),(w,d),print_uv(i),(4,5))
    box(PAINT,BLUE if i==RECORD else WINE,(-w*.5,h*.5,0),(.004,h+.001,d))


def ledger(register=False):
    slab((0,.005,0),(.213,.01,.301),OAK)
    if register:
        box(PAINT,IVORY,(0,.0125,0),(.198,.005,.276))
        paving(PAINT,WHITE,(0,.0157,0),(.198,.276),(5.004,.444,5.496,.995))
    else:
        booklet(REPORT,.198,.276,.015)
    press(ALLOY,ZINC,(0,.022,-.13),(.097,.015,.036),.006,.002)
    cable(ALLOY,STEEL,[(-.033,.029,-.124),(-.03,.031,-.097),(.03,.031,-.097),
                       (.033,.029,-.124)],.0024,5)
    rod(PAINT,BLUE,(.064,.021,-.077),(.086,.021,.075),.005,7,True)
    rod(ALLOY,STEEL,(.065,.021,-.069),(.066,.021,-.061),.0055,7)


def folded(i=INDIGO,w=.31,d=.236,h=.054):
    slab((0,h*.47,0),(w,.93*h,d),'536587' if i==INDIGO else WINE,CLOTH,.011)
    def path(u,v):
        top = v<.75
        slope = max(0,v-.75)*4
        return ((u-.5)*w, h+.003*sin(21*u+v)-.76*h*slope,
                d*(min(v/.75,1)-.5)+.002+(.004*sin(pi*slope) if not top else 0))
    grid(CLOTH,WHITE,(14,8),path,print_uv(i))
    cable(CLOTH,IVORY,[path(j/14,.958) for j in range(15)],.0017,4)


def tote(i):
    # Pinched mouth, turned-out seams, lining, two stitched webbing handles.
    def cloth(u,v):
        a = (2*u-1)*pi
        return ((.191-.023*v)*sin(a),.32*(1-v)+.018*cos(2*a)*(1-v),
                (.087-.031*(1-v)+.009*sin(8*a+v*4))*cos(a))
    grid(CLOTH,WHITE,(32,7),cloth,print_uv(i),True)
    rim = [cloth(j/32,0) for j in range(33)]
    cable(CLOTH,OAK,rim,.007,6)
    lathe(CLOTH,SEAM,[(.314,.001,.001),(.316,.176,.046),(.299,.182,.063)],18)
    for side in BOTH:
        for x in BOTH:
            rod(CLOTH,OAK,(x*.092,.018,.069*side),(x*.092,.322,.044*side),.01,6)
        cable(CLOTH,OAK,[(-.092,.313,.045*side),(-.081,.425,.052*side),
                         (-.034,.49,.033*side),(.053,.47,.027*side),
                         (.087,.393,.041*side),(.092,.313,.045*side)],.011,6,smooth=2)


def tin():
    disc(O,.048,.145,JADE,GLAZE,16)
    for y in (.003,.13,.143): disc((0,y,0),.049,.004,'d5af69',ALLOY,16)
    for a in (0,pi):
        with at(rot=(0,a,0)):
            lathe(PAINT,WHITE,[(.13,.0486,.0486),(.007,.0486,.0486)],10,print_uv(TEA),(-1.53,1.53))


def bottle():
    lathe(GLAZE,SHELL,[(.341,.024,.024),(.321,.047,.047),(.302,.068,.068),
                       (.268,.077,.077),(.014,.077,.077),(.003,.058,.058)],18)
    lathe(GLAZE,WHITE,[(.261,.0778,.0778),(.044,.0778,.0778)],12,print_uv(PEONY),(-1.34,1.34))
    for y in (.006,.278): disc((0,y,0),.078,.011,WINE,GLAZE,18)
    disc((0,.324,0),.042,.044,JADE,GLAZE)
    disc((0,.366,0),.035,.012,STEEL)
    cable(GLAZE,JADE,[(.06,.29,0),(.112,.275,0),(.121,.247,0),(.115,.14,0),
                       (.104,.116,0),(.068,.122,0)],.013,7,smooth=2)


def terminal():
    # A shallow 4:3 LCD. The staff side gets the register, the public
    # side sees the moulded back, fan slots, swivel and cable grommet.
    slab((0,.012,0),(.226,.024,.161),SEAM)
    box(ALLOY,ZINC,(0,.097,.033),(.062,.159,.038))
    press(PAINT,'353f44',(0,.219,0),(.348,.263,.051),.013,.006)
    press(PAINT,'253137',(0,.222,.032),(.269,.189,.031),.012,.004)
    for j in range(9):
        box(PAINT,'131e20',((j-4)*.024,.285,.049),(.012,.04,.004))
    box(ALLOY,ZINC,(0,.189,.05),(.089,.104,.011))
    with at((0,.221,-.026),(0,pi,0)):
        panel(GLAZE,WHITE,O,(.316,.231),desk_uv(5))
    cable(PAINT,SEAM,[(.072,.142,.046),(.066,.058,.096),(.098,.01,.083),
                      (.141,.004,.052),(.173,.003,-.073)],.004,6,smooth=2)


def stool(top=.91):
    # The empty rear stool stays extended. Set the two occupied gas
    # lifts to the undersides of their actual seated uniform meshes.
    disc((0,.026,0),.242,.032,SEAM,PAINT,16)
    disc((0,.058,0),.048,top-.153)
    foot=.398*top/.91
    with at((0,foot,0),(Q,0,0)): ring(ALLOY,STEEL,O,.22,.014,18,6)
    for s in BOTH:
        rod(ALLOY,ZINC,(s*.219,foot,0),(0,foot-.006,0),.012,6)
        rod(ALLOY,ZINC,(s*.196,top-.095,-.151),(s*.196,top+.288,-.26),.016,7)
    slab((0,top-.091,0),(.46,.049,.414),SEAM)
    slab((0,top-.034,.007),(.47,.068,.441),JADE,CLOTH,.012)
    press(CLOTH,JADE,(0,top+.217,-.228),(.459,.306,.062),.059,.01)


def footboard(height):
    # Fixed below the shoes, not a crossbar through the shins.
    for s in BOTH:
        box(ALLOY,ZINC,(s*.187,(height-.018)*.5,.453),(.019,height-.018,.223))
    slab((0,height-.012,.453),(.438,.018,.262),SEAM)
    for z in (.352,.404,.456,.508,.56):
        box(PAINT,'495854',(0,height-.0015,z),(.412,.003,.013))


def input_tray(padded):
    # Pull-out support across the rear lip, then a cushioned heel rest
    # beneath both wrists. Heights above Formica: rest 57.5, keys 31.5 mm.
    if padded:
        slab((0,-.012,.099),(.365,.022,.264),'445150')
        slab((0,.015,.169),(.337,.034,.099),SEAM)
        slab((0,.044,.169),(.331,.027,.094),'4e696b',CLOTH,.01)
        for s in BOTH:
            box(ALLOY,ZINC,(s*.158,-.035,.113),(.017,.025,.229))
    slab((0,.01,0),(.343,.02,.127),'1c2428')
    # Crop each die directly from the flat printed sheet. Keep the
    # irregular function row, modifiers, Enter and the long space bar.
    rows=[
        [22,223,411,586,764,930,1095,1248,1400,1553,1702,1833,1930,2031,2154],
        [22,194,358,523,681,842,997,1148,1297,1447,1597,1746,1844,1945,2154],
        [22,273,436,599,759,917,1065,1216,1367,1514,1661,1805,1909,2015,2154],
        [22,312,472,631,788,943,1097,1250,1401,1552,1702,1851,2154],
        [22,383,545,701,856,1011,1165,1317,1467,1615,1759,1888,2154],
        [22,218,406,600,1496,1702,1930,2154]]
    ys=[15,115,236,353,466,584,705]
    for j,row in enumerate(rows):
        t,b=ys[j:j+2]
        for l,r in zip(row,row[1:]):
            x=((l+r)/4344-.5)*.3375
            z=((t+b)/1448-.5)*.122
            w,d=(r-l)*.3375/2172-.0017,(b-t)*.122/724-.0018
            box(PAINT,'303438',(x,.0257,z),(w,.0114,d))
            uv=(4+(l+7)/2172,(t+4)/724,4+(r-7)/2172,(b-7)/724)
            paving(PAINT,WHITE,(x,.0315,z),(w,d),uv)


def registration():
    # The beam and numbered enamel share a single height. Only the slim
    # divider descends between the two clerks, all the way to the sill.
    box(ALLOY,ZINC,(-6.94,1.594,5.857),(.037,1.006,.115))
    box(GLAZE,JADE,(-6.94,1.594,5.918),(.016,.996,.009))
    box(GLAZE,JADE,(-6.94,2.255,5.903),(2.531,.317,.098))
    box(ALLOY,STEEL,(-6.94,2.096,5.848),(2.53,.024,.349))
    box(GLAZE,IVORY,(-6.94,2.065,5.717),(1.987,.038,.085))
    # Keep the 1.048 m top and civic parcel position. Space under the
    # working edge is now open for the two seated avatars' knees.
    slab((-7,1.018,5.563),(2.46,.06,.49),'a3bcb0')
    box(ALLOY,ZINC,(-7,.968,5.339),(2.42,.044,.039))
    for x in (-8.112,-6.94,-5.826):
        box(PAINT,'728e84',(x,.494,5.539),(.092,.988,.404))
    for i,x in enumerate((-7.44,-6.44)):
        plate(i,x,2.25,5.991,.966)
        paving(PAINT,WHITE,(x,.005,7.396),(.393,.393),desk_uv(i))
        with at((x,0,5.025)):
            stool((.734,.6055)[i])
            footboard((.2415,.184)[i])
        with at((x+.355,1.048,5.552),(0,.533,0)): terminal()
        with at((x+.036,1.048,5.434),(0,pi,0)): input_tray(i==1)
        slab((x,1.102,5.824),(.536,.022,.165),JADE if i==0 else BLUE)
        slab((x,1.113,5.823),(.487,.006,.141),ZINC,ALLOY)
    with at((-7.512,1.118,5.828),(0,.041,0)):
        booklet(RECORD,.122,.158,.005)
    with at((-7.104,1.091,5.818)): tin()
    with at((-6.72,1.048,5.498),(0,pi-.065,0)): ledger()
    # Photo ID in a folded acrylic counter stand. The work surface, not
    # the moving skeleton, owns the badge and the individual paper items.
    with at((-6.066,1.091,5.842)):
        slab((0,.006,0),(.166,.012,.09),BLUE)
        with at((0,.084,.009),(-.131,0,0)):
            press(ALLOY,ZINC,O,(.152,.152,.011),.01,.002)
            panel(GLAZE,WHITE,(0,0,.006),(.142,.142),desk_uv(4))
    # Two way counter microphone and coiled lead. No glowing dummy controls.
    disc((-6.799,1.093,5.841),.046,.018,SEAM,PAINT)
    cable(ALLOY,ZINC,[(-6.799,1.102,5.841),(-6.799,1.236,5.844),(-6.781,1.28,5.881)],.006)
    ball(PAINT,SEAM,(-6.781,1.28,5.882),(.018,.019,.029),9,5)
    # Receipting machine, red tear blade and a curled strip of thermal paper.
    with at((-6.579,1.116,5.817)):
        press(PAINT,SHELL,(0,.053,0),(.193,.105,.122),.012,.006)
        box(PAINT,SEAM,(0,.106,0),(.131,.006,.023))
        box(GLAZE,WINE,(0,.11,.014),(.134,.008,.003))
        grid(PAINT,WHITE,(2,8),lambda u,v:((u-.5)*.104,.11+.063*sin(pi*v),.12*v),reverse=True)
    # Files, stamp, clipboard and medicines occupy this rear counter.
    with at((-7,0,3.76),(0,pi,0),.815): stool()
    box(PAINT,JADE,(-7,.504,2.544),(2.349,.992,.969))
    slab((-7,1.018,2.545),(2.42,.06,1.03),'a3bcb0')
    for j in range(5):
        x=-7.93+j*.466
        box(PAINT,'7c9c90',(x,.549,3.04),(.456,.871,.029))
        box(ALLOY,ZINC,(x,.826,3.074),(.157,.019,.046))
    # A shaded ventilation return on the back office wall, above staff.
    for x in (-7.303,-6.106):
        press(PAINT,SHELL,(x,2.199,2.108),(.91,.339,.178),.034,.009)
        box(PAINT,SEAM,(x,2.147,2.198),(.833,.107,.006))
        for j in range(4): box(ALLOY,ZINC,(x,2.109+.025*j,2.206),(.821,.008,.023))


def dispensary():
    row, place = seat(lobby,2)
    with row, place: folded(CHECKS,.399,.272)
    with at((10.009,0,7.15),(0,-Q,0)):
        # Seat 03 in the hanging channel itself. The original wide silver
        # extrusion stays; the unnumbered paper insert is withdrawn on fit.
        plate(2,0,2.285,.355,1.338)
        for s in BOTH:
            x=s*.864
            box(GLAZE,BLUE,(x,2.285,.327),(.374,.35,.022))
            for j in range(5):
                box(PAINT,'526779',(x,2.211+.037*j,.339),(.235,.011,.009))
            box(ALLOY,STEEL,(s*.682,2.285,.338),(.011,.351,.03))
            for y in (2.149,2.421):
                rod(ALLOY,ZINC,(s*1.012,y,.338),(s*1.012,y,.345),.012,8,True)
        # Cartons, paperwork and the central medicine tray stay in place.
        with at((-.806,1.05,.281)):
            for j in range(5):
                with at((.006*j,.011*j,0),(0,.076*sin(j),0)):
                    box(PAINT,MANILA,O,(.264,.011,.163))
                    paving(PAINT,WHITE,(0,.006,0),(.261,.16),print_uv(WRAP))
            for x in BOTH: box(CLOTH,JADE,(x*.068,.026,0),(.007,.069,.167))


def shutter(position, yaw, width, height=.658):
    with at(position,(0,yaw,0),(1,height/.658,1)):
        box(PAINT,'728b81',O,(width,.658,.016))
        for i in range(11):
            box(ALLOY,ZINC,(0,.284-.057*i,.011),(width,.017,.015))
        box(ALLOY,STEEL,(0,-.323,.017),(width+.014,.023,.033))
    with at(position,(0,yaw,0)):
        plate(3,0,.027,.057,min(.84,width*.918))


def cuff():
    # Manual dial, rubber bulb, hose and the partly unrolled blue cuff.
    with at((.608,.776,.199),(0,-.164,0),.78):
        slab((0,.017,0),(.239,.033,.223),BLUE,CLOTH)
        for j in range(3):
            box(CLOTH,'7b939b',(.076-.015*j,.035,0),(.008,.004,.215))
        cable(PAINT,SEAM,[(-.09,.03,.01),(-.161,.023,.047),(-.157,.022,.114),
                          (-.076,.051,.108),(.016,.062,.072)],.005,6,smooth=2)
        ball(PAINT,'24302f',(.031,.062,.064),(.049,.025,.026),10,6)
        with at((-.036,.086,-.046),(-.247,0,0)):
            rod(ALLOY,ZINC,(0,0,-.018),(0,0,.018),.052,16,True)
            rod(PAINT,SHELL,(0,0,.018),(0,0,.02),.045,16,True)
            for j in range(15):
                with at(rot=(0,0,2.22-j*.316)):
                    box(PAINT,WINE if j<4 else SEAM,(0,.036,.021),(.002,.009,.001))
            rod(GLAZE,WINE,(0,0,.023),(.027,.01,.023),.002,5)
            ring(ALLOY,STEEL,(0,0,.019),.047,.004,16,5)


def seat_insert(lab):
    # The original chair in fixtures.py already reaches 486 mm.
    # Compressed vinyl rises gently at the rear, not through the lap.
    # Each section: forward from hip anchor, half-width, top at 04/05.
    sections=[
        (-.187,.201,.553,.539), (-.168,.219,.573,.557),
        (-.115,.219,.565,.545), (-.06,.219,.551,.534),
        (0,.219,.539,.525), (.04,.219,.532,.520),
        (.083,.219,.528,.5195), (.126,.219,.525,.5195),
        (.147,.216,.525,.5195), (.161,.201,.511,.505)]
    def point(u,v):
        z,w,draw,result=sections[round(v*(len(sections)-1))]
        h=result if lab else draw
        r=.009
        outline=[(-w,.486),(-w,h-r),(-w+r,h),(w-r,h),(w,h-r),(w,.486),(-w,.486)]
        x,y=outline[round(u*6)]
        return (x,y,z)
    grid(CLOTH,JADE,(6,len(sections)-1),point,closed=True)
    for end in (0,1):
        def cap(u,v):
            x,h,z=point((1+round(u*3))/6,end)
            return x,.486 if v else h,z
        grid(CLOTH,JADE,(3,1),cap,reverse=end==0)


def samples():
    row, place = seat(labs,0,1)
    with row, place: booklet(RECORD)
    # Keep the original two chairs, fascia and apertures.
    box(PAINT,BLUE,(-5.931,2.253,-6.023),(2.789,.345,.071))
    box(ALLOY,ZINC,(-5.931,2.056,-6.14),(2.749,.042,.22))
    box(GLAZE,IVORY,(-5.931,2.016,-6.196),(2.362,.039,.088))
    for k,x in enumerate((-6.596,-5.25)):
        plate(k+4,x,2.249,-5.948,1.184)
        paving(PAINT,WHITE,(x,.005,-4.256),(.392,.392),desk_uv(k+2))
        with at((x,0,-6.776)):
            seat_insert(k==1)
            footboard((.0365,.056)[k])
    with at((-4.824,.905,-6.321),(0,.437,0),.82): terminal()
    with at((-7.034,.905,-6.295),(0,pi-.044,0),.83): ledger(True)
    # The right-hand draw window has a stopped rack, the left a gauze tray.
    with at((-4.88,.905,-6.058)):
        for y in (.012,.069): box(PAINT,JADE,(0,y,0),(.246,.017,.163))
        for i in range(6):
            for j in range(2):
                if j==1 and i>2: continue
                x,z = .035*i-.087,.061*j-.03
                disc((x,.021,z),.011,.105,SHELL,GLAZE,7)
                disc((x,.123,z),.013,.021,(WINE,'775583','c8953e')[i%3],PAINT,8)
    with at((-6.949,.905,-6.05)):
        slab((0,.012,0),(.257,.024,.171),STEEL,ALLOY)
        for j in range(3):
            disc((-.08+j*.078,.025,0),.033,.052,IVORY,CLOTH)
            disc((-.08+j*.078,.077,0),.014,.002,'948875',CLOTH)


def rounds():
    # Narrow U-shaped soffit follows the nursing station. The sign,
    # twin tubes, duty board and view along the centre stay clear.
    with at((0,0,3.337),(0,pi,0)):
        for s in BOTH:
            x=s*1.316
            slab((x,2.393,-.462),(.406,.203,1.76),JADE)
            for j in range(7):
                box(PAINT,OAK,(x,2.269,.294-.247*j),(.399,.042,.11))
            for side in BOTH:
                box(ALLOY,STEEL,(x+side*.195,2.244,-.459),(.016,.013,1.74))
            box(GLAZE,JADE,(x,2.24,.433),(.401,.326,.052))
            for j in range(5):
                box(PAINT,OAK,(x-.143+.071*j,2.24,.461),(.033,.312,.021))
        # The nurse reads the report from inside. Distinct from the
        # visiting phone, where the caller has to see all four live keys.
        with at((.671,1.061,.243),(0,pi-.094,0)): ledger()
        with at((1.226,1.062,.061)): tin()
        with at((1.285,1.062,-.24),(0,-.05,0)): bottle()
        # Angled steel inbound chart rack and the clipped corner of a file.
        with at((-.961,1.062,.242)):
            slab((0,.012,0),(.292,.024,.21),JADE)
            for k in range(3):
                with at((0,.013,-.061+k*.059),(-.122,0,0)):
                    press(ALLOY,ZINC,(0,.085,0),(.268,.17,.008),.012,.003,1)
                    box(PAINT,MANILA,(.011*k,.133,.011),(.207,.244,.011))
                    panel(PAINT,WHITE,(.011*k,.133,.017),(.207,.244),print_uv(WRAP))
                    box(GLAZE,[BLUE,JADE,WINE][k],(-.073+k*.082,.255,.011),(.049,.018,.01))
            box(PAINT,JADE,(0,.055,.102),(.282,.113,.014))


def wing(level, name, i):
    # Keep attachments relative to the exact surveyed object.
    x,z,q,y = [(x,z,q,y) for key,x,z,q,y in level.modules if key==name][i]
    return at((x,y,z),(0,q*Q,0))


def seat(level,index,side=0):
    return wing(level,'waiting',index), at((side*.655,.388,.019),(-.11,0,0))


def bed(number):
    # Coordinates are the position of the locker, not the steel bed mesh.
    return wing(wards,'locker',number-11)


def waiting_room():
    row, place = seat(lobby,0,-1)
    with row, place: tote(INDIGO)
    row, place = seat(lobby,1,1)
    with row, place, at(rot=(0,-.102,0)):
        booklet(PAPER,.286,.321)
        with at((.049,.01,.017),(0,.243,0)): booklet(RECORD)


def consultation():
    with wing(lobby,'workstation',0): cuff()
    with wing(lobby,'workstation',1), at((.559,.776,.16),(0,.091,0)): booklet(RECORD)
    # Task lighting is supplied by the actual ceiling fittings. Recessed
    # rails behind the medical desks catch that light above the backsplash.
    for x in (-3.537,-10.45):
        with at((x,1.522,-5.034)):
            press(PAINT,JADE,O,(1.444,.212,.036),.022,.004)
            box(ALLOY,STEEL,(0,-.016,.027),(1.423,.031,.021))
            for i in range(3):
                with at((i*.295-.425,-.168,.059),(-.059,0,.028*cos(i))):
                    press(PAINT,[BLUE,OAK,JADE][i],O,(.238,.331,.016),.012,.004,1)
                    panel(PAINT,WHITE,(0,0,.009),(.219,.296),print_uv(REPORT if i==0 else WRAP))
                    press(ALLOY,ZINC,(0,.143,.012),(.098,.043,.017),.004,.003,1)


def infusion():
    with wing(lobby,'recliner',0), at((.048,.539,.089)): folded()
    with wing(lobby,'recliner',2), at((0,.54,.067),(0,.06,0)): booklet(PAPER,.282,.309)
    with wing(lobby,'recliner',4), at((0,.54,.01)): tote(CHECKS)
    # Two short privacy returns between the seat numbers, hemmed high
    # over the backrests; do not cut the lane or hang in front of a drip.
    for x in (8.116,9.54):
        with at((x,0,-9.379),(0,Q,0)):
            box(ALLOY,STEEL,(0,2.458,0),(.991,.061,.035))
            for i in range(6):
                rod(ALLOY,STEEL,(i*.115-.202,2.457,0),(i*.115-.202,2.301,0),.005,5)
            def cloth(u,v):
                return (.715*u-.264,2.323-1.355*v+.012*sin(25*u),.041*sin(38*u+v*.211))
            for back in (True,False):
                grid(CLOTH,lambda u,v:tint('8ab6ad' if .11<v<.89 else '477877',.86+.14*sin(38*u)),
                     (32,10),cloth,reverse=back)


def paediatrics():
    with at((9.31,.473,2.496),(0,-Q+.202,0)): booklet(RABBIT,.177,.167)
    row, place = seat(labs,3,-1)
    with row, place: tote(CHECKS)
    # Origami swallows strung on thread above the counting table.
    for i in range(5):
        a = i*2.4
        with at((9.31+.47*cos(a),0,2.496+.483*sin(a)),(0,a,0)):
            h = 2.097+.109*sin(5*i)
            rod(PAINT,OAK,(0,h,0),(0,2.495,0),.002,4)
            for s in BOTH:
                with at(scale=(s,1,1)):
                    for back in (True,False):
                        grid(PAINT,[WINE,JADE,'d4af59'][i%3],(2,2),
                             lambda u,v:(u*.153,h+.063*u,.048-.172*v+.082*u*v+.079*u),reverse=back)
            ball(PAINT,SHELL,(0,h,-.023),(.023,.018,.102),8,4)


def records():
    with wing(labs,'workstation',3), at((.581,.776,.097)): tin()
    with wing(labs,'waiting',2), at((0,.39,.047),(-.11,0,.012)): folded()
    # No duplicate of the 204 photograph or carbon. A bound bundle on
    # the back desk is visible through the unoccupied side of the window.
    with wing(labs,'workstation',4), at((.562,.776,.164)):
        for i in range(3):
            with at((0,.038*i,0),(0,.061*i,0)): booklet(WRAP,.202,.263,.038)


def family():
    row, place = seat(wards,0,1)
    with row, place: tote(CHECKS)
    row, place = seat(wards,2,1)
    with row, place: booklet(PAPER,.297,.334)
    with bed(11), at((.13,.738,-.097)): tin()
    with bed(12), at((-.077,.738,.118)): folded(INDIGO,.231,.154,.047)


def bedside():
    with bed(13), at((.12,.738,-.094)):
        # A latched aluminium lunch stack, one handle folded down.
        for j in range(2):
            disc((0,.061*j,0),.083,.06,ZINC,ALLOY,16)
            disc((0,.061*j+.051,0),.085,.01,STEEL,ALLOY,16)
        disc((0,.122,0),.086,.013,JADE,GLAZE,16)
        cable(ALLOY,STEEL,[(-.036,.133,0),(-.031,.161,0),(.031,.161,0),(.036,.133,0)],.006,6)
        for s in BOTH: box(ALLOY,STEEL,(s*.083,.071,0),(.013,.128,.022))
    with bed(14), at((-.095,.738,.117),(0,.138,0)): booklet(RABBIT,.185,.155,.017)
    with bed(15), at((.127,.738,-.107)): tin()


def night():
    row, place = seat(wards,1,-1)
    with row, place: tote(INDIGO)
    with bed(16), at((-.09,.738,.118),(0,.095,0)): booklet(PAPER,.185,.151,.015)
    with bed(17), at((-.089,.738,.114)): folded(CHECKS,.221,.159,.049)


def bedroom():
    # Wall basket under the day page, above the chair rail. A short letter,
    # a newspaper and a red pencil. The calendar itself remains animated.
    with at((-5.392,4.894,-1.827)):
        for s in BOTH:
            rod(ALLOY,'b9925f',(s*.139,.198,0),(s*.139,.198,.035),.009,7,True)
            ring(CLOTH,OAK,(s*.139,.184,.024),.018,.004,10,5)
        box(CLOTH,BLUE,(0,-.017,.016),(.352,.364,.025))
        panel(CLOTH,WHITE,(0,-.017,.031),(.345,.362),print_uv(INDIGO))
        with at((-.034,.021,.045),(-.092,0,.039)):
            box(PAINT,IVORY,O,(.229,.253,.012))
            panel(PAINT,WHITE,(0,0,.007),(.229,.253),print_uv(PAPER))
        with at((.081,-.021,.067),(-.05,0,-.169)):
            box(PAINT,MANILA,O,(.142,.235,.011))
            panel(PAINT,WHITE,(0,0,.007),(.142,.235),print_uv(WRAP))
        rod(PAINT,WINE,(.093,-.136,.079),(.153,.113,.071),.006,6,True)
        def pocket(u,v):
            return ((u-.5)*.361,-.024-.166*v-.018*sin(pi*u),
                    .101-.056*v**4+.008*cos(u*21)*v)
        grid(CLOTH,WHITE,(20,6),pocket,print_uv(INDIGO))
        for side in (0,1):
            grid(CLOTH,BLUE,(1,6),lambda u,v:((side-.5)*.361,-.024-.166*v,
                 .02+u*(pocket(side,v)[2]-.02)),reverse=not side)
        for v in (0,.935):
            cable(CLOTH,MANILA,[pocket(j/20,v) for j in range(21)],.003,5)
        box(CLOTH,BLUE,(0,-.199,.031),(.352,.013,.042))


def living():
    # Drape only over the wooden end cap, outside both sitting centres.
    with at((4.95,1.179,2.737),(0,Q,0)):
        def drape(u,v):
            t=max(0,(v-.333)*1.5)
            return ((u-.5)*.373,.007-.409*t+.006*sin(17*u+v*3),
                    -.063+min(.166,v*.5)+.013*sin(18*u+v)*t)
        for back in (True,False):
            grid(CLOTH,WHITE,(18,12),drape,print_uv(CHECKS),reverse=back)
        for j in range(13):
            x,y,z = drape(j/12,1)
            rod(CLOTH,MANILA,(x,y,z),(x+.004,y-.047,z+.009),.0027,4)
    # Ceramic lid and the first cup on the breakfast table, between the
    # flower vase and the serving bowl. Keep the charging pad free.
    with at((3.304,1.36,.077),(0,-.411,0)): bottle()


def mail():
    # On top of the bank of mail slots. No flat stuck over the room numbers.
    with at((.26,.45,-.107),(0,-.048,0)):
        for i in range(3):
            with at((0,.012*i,0),(0,.034*i,0)):
                booklet(PAPER,.33,.257,.012)
        box(CLOTH,OAK,(-.038,.019,0),(.011,.042,.265))


def diner():
    for i in range(2):
        with at((-96.311-5.008*i,1.333,-78.54),(0,Q,0)):
            with at((-.365,0,.018)):
                if i==0: bottle()
                else: tin()
            with at((-.179,0,.022)):
                disc(O,.052,.109,WINE,GLAZE)
                for j in range(8):
                    a = j*2.4
                    rod(PAINT,OAK,(0,.049,0),(.056*cos(a),.235+.012*cos(2*a),.05*sin(a)),.005,5,True)


def grocer():
    # Same tea bought by the families. Along the counter beyond the bread,
    # never on the receipt slot, payment reader or delivery surface.
    with at((4.54,1.889,-75.961),(0,Q,0)):
        slab((0,.01,0),(.459,.021,.305),OAK)
        for j in range(2):
            for i in range(4-j):
                with at((-.16+.108*i+.052*j,.021,-.063+.122*j),(0,.154*cos(j*2+i),0)): tin()
        for x in (-.109,-.001):
            with at((x,.168,-.063)): tin()


def laundry():
    with at((-45.84,1.409,-73.12),(0,pi,0)):
        with at((-1.64,.234,-.14)): folded(INDIGO,.465,.329,.076)
        with at((-1.608,.312,-.143),(0,.096,0)): folded(CHECKS,.389,.241,.057)


def bake():
    from gallery import concourse, collection
    mill.FOLDER=OUT
    for name in ('effects.png','windows.png','labs.png','desk.png','keybed.png','clinic_forms.png'):
        mill.import_card(OUT/name)
        if name in ('keybed.png','clinic_forms.png'):
            card=OUT/(name+'.import')
            limit=1280 if name=='keybed.png' else 768
            text=card.read_text('utf8').replace('process/size_limit=0',f'process/size_limit={limit}')
            card.write_text(text,encoding='utf8',newline='\n')
    batches={}
    for key,draw in [
        ('Reception',registration), ('Dispensary',dispensary),
        ('ClosedFee',lambda: shutter((-6.44,1.576,5.707),0,.964,.954)),
        ('ClosedRx',lambda: shutter((9.813,1.527,7.15),-Q,.88)),
        ('ClosedDraw',lambda: shutter((-6.596,1.38,-6.16),0,1.303,.934)),
        ('ClosedLab',lambda: shutter((-5.25,1.38,-6.16),0,1.303,.934)),
        ('Waiting',waiting_room), ('Consultation',consultation), ('Infusion',infusion),
        ('Samples',samples), ('Paediatrics',paediatrics), ('Records',records),
        ('Station',rounds), ('Family',family), ('Bedside',bedside), ('Night',night),
        ('Bedroom',bedroom), ('Living',living), ('Mail',mail), ('Diner',diner),
        ('Grocer',grocer), ('Laundry',laundry),
        ('PublicGallery',concourse), ('SampleReturn',collection)]:
        stock.reset('rounds/'+key)
        draw()
        # All finishes of a batch share UV and colour channels. Weld only
        # inside the original patch; leave sharp edges and UV seams split.
        parts = list(stock.parts.values())
        batch = parts[0]
        for part in parts[1:]:
            base = len(batch.vertices)
            batch.vertices.extend(part.vertices)
            batch.weld.extend((a+base,b+base) for a,b in part.weld)
            batch.faces.extend((a+base,b+base,c+base) for a,b,c in part.faces)
        batches[key]=batch
        FINISH[key]=FINISH[PAINT]
    stock.parts=batches
    stock.normals()
    # These spaces overlap in local coordinates. Bake each in isolation.
    for key,batch in batches.items():
        stock.parts={key:batch}
        stock.occlude()
    stock.parts=batches
    mill.glb('rounds')


if __name__=='__main__':
    lobby, labs, wards = drawing()
    bake()

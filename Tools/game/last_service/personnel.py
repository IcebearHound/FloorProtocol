"""HY-07 | Folded-steel bureaux, switchboard, punched paper path hardware.
The 880 mm worktops, working viewport, scanner, folder box and desk
drawers are separate assemblies so the instruments keep their live faces.
"""
from nightstaff import *

BEECH='996544'
VARNISH='975c3d'
MICA='fbf3de'
TAN='c99d69'
CLOTH='394764'
COCOA='633d2d'
SPINDLE='29242a'
DARKWOOD='5e3825'
CASE='a7aeb8'
HOOD='343847'
CHARCOAL='33343a'
PLASTIC='cdc0ac'
SWAN='c4b59f'
METER='a94423'


def bureau():
    for sign in BOTH:
        x=.677*sign
        box('Grey',HOOD,(x,.045,0),(.461,.089,1.007))
        press('Grey',CASE,(x,.459,0),(.513,.764,1.1),.021,.007)
        box('Rubber',CHARCOAL,(x,.451,.554),(.475,.716,.018))
        for i in range(3):
            y=.217+i*.236
            press('Grey',SWAN if sign==1 else PLASTIC,(x,y,.566),(.458,.219,.034),.012)
            press('Steel',ALLOY,(x,y+.023,.586),(.171,.058,.009),.011)
            panel('Folio',WHITE,(x,y+.023,.592),(.14,.043),face_uv(13 if i==0 else 12))
            cable('Steel',CHROME,[(x+dx,y-.05,z) for dx,z in
                [(-.089,.579),(-.086,.622),(.086,.622),(.089,.579)]],.009,7)
            if i==2:
                rod('Steel',CHROME,(x+.163,y+.039,.58),(x+.163,y+.039,.595),.021,12,True)
                box('Rubber',FLEX,(x+.163,y+.039,.597),(.004,.025,.004))
        for j in range(8):
            box('Steel',IRON,(x+sign*.258,.677-.027*j,.28),(.007,.013,.304))
    box('Grey',HOOD,(0,.569,-.486),(.898,.417,.084))
    box('Grey',SWAN,(0,.764,.015),(.857,.102,1.076))
    press('Steel',CHROME,(0,.768,.559),(.232,.026,.021),.008)
    flat('Grey',DARKWOOD,(0,.834,0),(1.922,.061,1.191),.043,.006)
    flat('Oil',VARNISH,(0,.869,0),(1.929,.022,1.197),.044,.006)
    flat('Steel',ALLOY,(0,.85,0),(1.931,.009,1.198),.044,.002)


def stool():
    for i in range(5):
        with at(rot=(0,i*tau/5.,0)):
            rod('Rubber',FLEX,(-.029,.043,.231),(.029,.043,.231),.039,11,True)
            rod('Steel',CHROME,(0,.046,.23),(0,.102,.23),.019,8)
            line('Steel',ALLOY,(0,.152,.018),(0,.09,.236),.043,.034)
    rod('Steel',ALLOY,(0,.132,0),(0,.432,0),.032,12)
    rod('Rubber',HOOD,(0,.099,0),(0,.314,0),.061,14,True)
    flat('Grey',COCOA,(0,.418,.004),(.501,.056,.463),.087)
    pillow(CLOTH,(0,.476,.006),.517,.456,.126)
    for s in BOTH:
        cable('Steel',ALLOY,[(s*.136,.395,-.085),(s*.157,.406,-.196),
               (s*.172,.515,-.247),(s*.178,.973,-.297)],.021,7)
    with at((0,.82,-.27),(-.131,0,0)):
        press('Grey',COCOA,(0,0,-.011),(.473,.336,.047),.062)
        with at((0,0,.021),(Q,0,0)):
            pillow(CLOTH,O,.466,.354,.08)
        for i in BOTH:
            for j in BOTH:
                ball('Steel',CHROME,(i*.176,j*.083,-.036),(.015,.015,.008),8,5)
    cable('Rubber',SPINDLE,[(.01,.364,.012),(.267,.342,.095),(.282,.353,.18)],.013,7)
    ball('Rubber',HOOD,(.282,.353,.18),(.028,.018,.049))


def phone(p,cord=True):
    with at(p):
        flat('Oil',FLEX,(0,.013,0),(.253,.026,.267),.041)
        flat('Oil',BELT,(0,.047,0),(.243,.057,.259),.041,.016)
        with at((0,.083,.008),(-1.209,0,0)):
            press('Oil',CHARCOAL,O,(.228,.216,.061),.033,.012)
            rod('Steel',CHROME,(0,-.023,.032),(0,-.023,.044),.078,20,True)
            for i in range(10):
                a=-.12+i*.532
                rod('Rubber',SPINDLE,(.058*cos(a),-.023+.058*sin(a),.044),
                    (.058*cos(a),-.023+.058*sin(a),.048),.011,9,True)
            rod('Paper',APRON,(0,-.023,.044),(0,-.023,.05),.038,16,True)
            box('Rubber',CHARCOAL,(.049,-.062,.052),(.027,.006,.004))
        for s in BOTH:
            box('Oil',SPINDLE,(.063*s,.121,-.082),(.023,.098,.091))
            ball('Oil',FLEX,(s*.121,.163,-.082),(.048,.043,.052),14,8)
            rod('Oil',CHARCOAL,(s*.119,.128,-.082),(s*.119,.145,-.082),.051,14,True)
        cable('Oil',SPINDLE,[(-.142,.153,-.082),(-.11,.205,-.082),
            (0,.218,-.082),(.109,.205,-.082),(.138,.156,-.082)],.025,9,smooth=3)
        if cord:
            pts=[(-.147,.168,-.076),(-.178,.117,.0)]
            for i in range(44):
                pts.append((-.181+.011*cos(i*1.95),.044+.011*sin(i*1.95),.064-.005*i))
            cable('Rubber',FLEX,pts+[(-.089,.066,-.146)],.004,5)


def guard():
    # The viewport remains at local Z=.334. Its dress ring never covers
    # the 1.220 x .800 screen or the original detector cradle to the right.
    for s in BOTH:
        x=.695*s
        press('Grey',HOOD,(x,0,-.005),(.067,.989,.667),.021,.006)
        box('Steel',CHROME,(x,0,.326),(.036,.974,.011))
        for k in range(4):
            rod('Steel',ALLOY,(x,.414-.272*k,.33),(x,.414-.272*k,.342),.012,8,True)
        box('Grey',CHARCOAL,(s*.62,0,.331),(.019,.828,.024))
        for i in range(9):
            box('Rubber',FLEX,(.73*s,.337-.037*i,-.137),(.008,.021,.259))
        box('Grey',HOOD,(0,.447*s,.324),(1.372,.087,.056))
        box('Steel',ALLOY,(0,.407*s,.342),(1.231,.016,.022))
    # A folded upper visor with a real physical lip and clipped inner hood.
    flat('Grey',BELT,(0,.518,.135),(1.45,.066,.88),.028)
    flat('Grey',HOOD,(0,.555,.131),(1.467,.018,.879),.023)
    for s in BOTH:
        box('Steel',IRON,(.647*s,.618,.472),(.03,.194,.064))
    legend('guard',(0,.711,.541),1.393)
    for i in range(9):
        box('Oil',ALLOY if i%4 else METER,(.162+i*.043,-.451,.366),(.033,.026,.03))
    for x in (-.514,-.326):
        rod('Oil',IRON,(x,-.449,.35),(x,-.449,.382),.032,12,True)
        box('Grey',ALMOND,(x,-.442,.383),(.004,.029,.004))
    for i in range(6):
        box('Dial',ALMOND if i!=2 else ORANGE,(-.164+.043*i,-.45,.356),(.024,.013,.011))
    for i in (-1,1):
        cable('Rubber',CHARCOAL,[(i*.387,-.289,-.321),(i*.459,-.323,-.534),
                              (i*.498,-1.246,-.544),(i*.755,-1.304,-.464)],.016,7)
    with at((-1.119,-.459,.314),(0,.267,0)):
        phone(O)


def board():
    # The 194 mm service slot next to the keyboard is kept clear of plugs.
    flat('Oil',FLEX,(0,.026,.009),(.485,.053,.792),.031)
    press('Grey',SWAN,(0,.312,-.268),(.481,.583,.25),.032,.011)
    press('Steel',SILVER,(0,.383,-.142),(.455,.401,.02),.023)
    press('Oil',BELT,(0,.39,-.129),(.426,.362,.014),.019)
    legend('phone',(0,.665,-.161),.49)
    box('Grey',BENT,(0,.6,-.206),(.43,.078,.064))
    for j in range(5):
        y=.291+j*.059
        for i in range(8):
            x=(i-3.5)*.049
            rod('Brass',PATINA,(x,y,-.128),(x,y,-.114),.015,8,True)
            rod('Rubber',FLEX,(x,y,-.115),(x,y,-.112),.009,8,True)
    for j in range(7):
        x=.052*(j-3)
        box('Paper',MICA,(x,.234,-.12),(.043,.013,.004))
        box('Oil',CHERRY if j==1 else IRON,(x,.169,-.13),(.023,.041,.025))
    for row in range(3):
        x=.049*(row+1.5)
        y=.291+.059*(4-row)
        rod('Rubber',IRON,(x,y,-.118),(x,y,-.05),.012,9,True)
        cable('Rubber',[TEA,CHERRY,FLEX][row],[(x,y,-.05),(x+.028,y,.029),
                (x+.037,.137,-.07),(.175-.014*row,.095,.165),(.184,.071,.249)],.006,6,smooth=2)
    with at((-.024,.053,.174),(0,.077,0)):
        phone(O)
    # Light belongs to the live signal, not the punched hole.
    rod('Grey',FLEX,(-.153,.169,-.118),(-.153,.169,-.096),.021,12,True)
    ball('Oil',CHERRY,(-.153,.169,-.095),(.015,.015,.011),12,6)


def lamp():
    rod('Grey',BELT,(0,.002,0),(0,.034,0),.121,20,True)
    rod('Steel',SILVER,(0,.034,0),(0,.052,0),.089,18,True)
    for sign in BOTH:
        line('Steel',ALLOY,(.016*sign,.044,0),(-.112+.016*sign,.433,0),.017,.014)
        line('Steel',ALLOY,(-.117,.417,.021*sign),(.173,.705,.021*sign),.019,.014)
    for x,y in [(0,.058),(-.117,.422),(.17,.702)]:
        rod('Oil',HOOD,(x,y,-.043),(x,y,.043),.031,10,True)
        rod('Steel',ALLOY,(x,y,.043),(x,y,.048),.017,10,True)
    with at((.198,.656,0),(0,0,.442)):
        lathe('Oil',METER,[(.051,.034,.034),(.023,.061,.061),
                                (-.036,.087,.087),(-.118,.142,.142)],20)
        rod('Lamp','ffe0a7',(0,-.12,0),(0,-.114,0),.139,22,True)
        ball('Lamp',APRON,(0,-.11,0),(.044,.033,.044),14,6)
    cable('Rubber',FLEX,[(0,.094,-.018),(-.126,.414,-.033),(.144,.764,-.058),
          (.203,.712,-.018)],.006,6,smooth=2)
    cable('Rubber',FLEX,[(-.078,.021,0),(-.183,.018,-.248),(.013,.021,-.429),
             (.022,-.277,-.499),(-.024,-.802,-.503)],.007,6,smooth=2)


def papers(p):
    with at(p,(0,.19,0)):
        for j in range(4):
            with at((0,.013+j*.025,0),(0,rand(-.16,.11),0)):
                box('Paper',WAX,O,(.294,.022,.393))
                box('Paper',TAN,(0,.012,0),(.308,.004,.415))
        paving('Gazette',WHITE,(0,.108,0),(.301,.407),TR)
        with at((.096,.11,.105),(0,.14,0)):
            paving('Supper',WHITE,O,(.193,.092),USED)


def teleprinter():
    # Floor ribbon is swallowed at Z=.256 / Y=.062, in front of a
    # spring bronze card stop. The independent roller is a seekable part.
    flat('Oil',SPINDLE,(0,.02,-.052),(.681,.041,.62),.027)
    press('Grey',SWAN,(0,.141,-.138),(.655,.224,.377),.039,.017)
    for sign in BOTH:
        x=.269*sign
        press('Grey',CASE,(x,.132,.15),(.117,.197,.222),.037,.011)
        for j in range(6):
            box('Grey',HOOD,(x,.13+j*.012,.265),(.085,.006,.011))
        box('Steel',SILVER,(sign*.218,.082,.106),(.02,.06,.276))
        rod('Steel',ALLOY,(x,.247,-.162),(x,.305,-.162),.016,10,True)
    flat('Grey',FLEX,(0,.112,.111),(.501,.098,.252),.023,.011)
    for i in range(12):
        for j in range(4):
            x=(i-5.5)*.0366
            y=.176-j*.005
            z=.026+j*.052
            if j==3 and i in range(2,10): continue
            rod('Steel',ALLOY,(x,.14,z),(x,y,z),.007,7)
            rod('Oil',METER if j==0 and i==0 else IRON,(x,y,z),(x,y+.011,z),.014,9,True)
            box('Paper',OAT,(x,y+.012,z),(.008,.002,.006))
    flat('Oil',IRON,(0,.167,.182),(.272,.031,.034),.01)
    box('Steel',SILVER,(0,.097,.259),(.409,.017,.017))
    box('Grey',CHARCOAL,(0,.046,.251),(.425,.012,.017))
    for s in BOTH:
        box('Grey',SWAN,(s*.308,.287,-.187),(.037,.154,.129))
        box('Steel',SILVER,(s*.274,.254,-.228),(.017,.105,.024))
    for j in range(22):
        a=(j-10.5)*.109
        line('Brass',TAN,(.163*sin(a),.266,-.204+.134*cos(a)),(0,.291,-.143),.006,.003)
    cable('Steel',CHROME,[(-.28,.311,-.206),(-.339,.381,-.195),(-.401,.381,-.092)],.009,7)
    rod('Oil',CHARCOAL,(-.405,.381,-.097),(-.405,.381,-.021),.019,9,True)
    with at((.018,.317,-.22),(-.327,0,0)):
        box('Paper',TAN,(0,.127,0),(.331,.292,.005))
        panel('Gazette',WHITE,(0,.128,.004),(.329,.284),section(TR,0.,0.,1.,.658))
    # Reading copy under the lamp. One too many meal slips.
    with at((-.61,.0,-.192),(0,-.139,0)):
        lamp()
    papers((-.594,0,.281))
    with at((.586,.001,.019),(0,-.247,0)):
        flat('Grey',ALMOND,(0,.034,-.104),(.411,.067,.408),.019)
        for j in range(5):
            box('Paper',BINDER,(0,.069+.042*j,-.106),(.393,.036,.39))
            paving('Gazette',WHITE,(0,.088+.042*j,-.104),(.385,.384),TR)
        mug_position=(.06,.0,.279)
        with at(mug_position):
            mug(APRON)
        rod('Oil',CHERRY,(-.13,.008,.242),(-.092,.008,.438),.007,8,True)


def platen():
    rod('Rubber',SPINDLE,(-.277,0,0),(.277,0,0),.045,18,True)
    rod('Steel',SILVER,(-.363,0,0),(.363,0,0),.012)
    for side in BOTH:
        x=.339*side
        rod('Oil',HOOD,(x,0,0),(x+.032*side,0,0),.043,14,True)
        for j in range(12):
            a=j*tau/12
            box('Steel',CASE,(x+.016*side,.043*cos(a),.043*sin(a)),(.035,.007,.007))
    rod('Steel',CHROME,(-.19,.034,.039),(.19,.034,.039),.005,6)


def directory():
    for s,uv in [(-1,BL),(1,BR)]:
        x=s*.338
        press('Steel',DARKWOOD,(x,0,-.032),(.657,.886,.068),.019)
        panel('Gazette',WHITE,(x,0,.006),(.623,.85),uv)
        for i in BOTH:
            for j in BOTH:
                ball('Steel',ALLOY,(x+i*.294,j*.408,.009),.009,7,4)
    strip((0,.537,.039),1.387,True,APRON)


def brass_id(p,k,w):
    y=[627,787,942,1094,1254]
    rect=(631/1254,(y[k]+3)/1254,1250/1254,(y[k+1]-3)/1254)
    press('Steel',ALLOY,V(p)-Z*.018,(w+.018,w*.25+.018,.023),.01)
    panel('Rota',WHITE,p,(w,w*.25),rect)


def tractor():
    # Pin-feed printer has its own blank feed leader. A red copper
    # carry line behind the mouth puts the paper above the grey cover.
    flat('Rubber',FLEX,(0,.026,-.159),(.713,.052,.573),.026)
    flat('Grey',SWAN,(0,.151,-.148),(.738,.233,.637),.037,.011)
    flat('Steel',CASE,(0,.261,-.147),(.747,.028,.647),.034)
    for s in BOTH:
        x=s*.303
        press('Grey',ALMOND,(x,.269,-.151),(.134,.157,.599),.026)
        for i in range(15):
            box('Rubber',BELT,(s*.37,.193,.038-.024*i),(.005,.091,.012))
        for j in range(6):
            box('Grey',FLEX,(x,.348,-.31+j*.019),(.099,.006,.011))
        for k in range(3):
            flat('Oil',METER if k==0 and s==1 else CASE,(x,.351,-.03+.048*k),
                 (.074,.023,.029),.005,.002)
        rod('Rubber',FLEX,(x,.211,-.338),(x+s*.092,.211,-.338),.074,15,True)
    press('Grey',HOOD,(0,.299,-.142),(.493,.095,.601),.024)
    box('Rubber',FLEX,(0,.341,-.074),(.437,.028,.075))
    box('Steel',ALLOY,(0,.349,.066),(.472,.012,.151))
    for s in BOTH:
        x=s*.197
        box('Oil',CHARCOAL,(x,.356,.011),(.035,.017,.264))
        for j in range(13):
            box('Grey',CASE,(x,.364,.12-.018*j),(.017,.006,.007))
    # The tractor exit is Z=-.09. Fold over Z=.213 at Y=.326.
    rod('Rubber',FLEX,(-.243,.35,-.133),(.243,.35,-.133),.033,15,True)
    paving('Paper',APRON,(0,.357,.019),(.343,.237))
    for i in range(5):
        box('Rubber',IRON,(.277,.144+i*.014,.172),(.129,.007,.004))
    brass_id((-.276,.132,.18),3,.163)
    box('Grey',BELT,(.267,.094,.179),(.139,.042,.015))
    for j in range(5):
        box('Dial',CADMIUM if j==0 else ALMOND,(.221+j*.024,.093,.19),(.011,.009,.006))


def stock_card(k=3,h=.33,w=.107,turned=False):
    xs=(628,787,942,1096,1254)
    box('Paper',OAT,(0,h*.5,-.002),(w,h,.004))
    rect=((xs[k]+2)/1254,.003,(xs[k+1]-2)/1254,.497)
    if turned:
        rect=section(rect,.024,.305,.976,.934)
    panel('Rota',WHITE,(0,h*.5,.001),(w,h),rect)


def timeclock():
    # One glazed mechanical clock, two colours of attendance pockets.
    press('Grey',BENT,(0,0,-.018),(2.862,1.618,.081),.034)
    press('Grey',SWAN,(0,0,.027),(2.807,1.57,.029),.019)
    for s in BOTH:
        x=s*.841
        press('Grey',HOOD,(x,.007,.054),(1.036,1.454,.042),.012)
        for j in range(5):
            y=.343-j*.232
            for col in range(6):
                xx=x+(col-2.5)*.157
                # Leave gaps between the pasted and clipped originals.
                if (col*4+j*3+s)%7 not in (0,3) and (col+j)%5:
                    with at((xx,y-.028,.095),(-.033,0,rand(-.043,.043))):
                        stock_card((j+col)%3,.161+rand(.0,.051),.115,(s,j,col) not in [(-1,1,2),(-1,3,3),(1,0,1)])
                box('Grey',SWAN,(xx,y,.119),(.152,.079,.016))
                box('Steel',ALLOY,(xx,y+.041,.121),(.154,.011,.018))
            box('Steel',ALLOY,(x,y-.048,.095),(.981,.031,.071))
        brass_id((x,.595,.127),1 if s<0 else 2,.69)
    press('Steel',HOOD,(0,.25,.156),(.592,.763,.232),.048)
    press('Grey',ALLOY,(0,.25,.27),(.553,.715,.043),.021)
    panel('Rota',WHITE,(0,.334,.294),(.509,.509),TL)
    for angle,color,d,length in [(2.08,SPINDLE,0.,.139),(-tau/3,CHERRY,.007,.203)]:
        with at((0,.334,.311+d),(0,0,angle)):
            press('Oil',color,(0,length*.5,0),(.017,length,.007),.006,.003)
    ball('Oil',SPINDLE,(0,.334,.327),(.024,.024,.012),12,7)
    press('Oil',CHARCOAL,(0,-.039,.295),(.418,.082,.021),.012)
    box('Rubber',BLACK,(0,-.034,.315),(.271,.034,.018))
    for s in BOTH:
        box('Grey',ALLOY,(s*.129,-.084,.316),(.018,.129,.042))
    brass_id((0,.721,.295),0,.633)
    # Illustrated shift order below the time slot.
    press('Grey',DARKWOOD,(0,-.476,.079),(.572,.572,.068),.023)
    panel('Rota',WHITE,(0,-.476,.117),(.551,.551),BL)
    strip((0,.936,.191),2.522,True,'ffe8bb')
    cable('Steel',ALLOY,[(.166,.72,.082),(.166,.868,.061),(.266,.972,.022),(.266,1.619,.022)],.017,6)


MODELS={'check_bureau':bureau,'check_seat':stool,'check_guard':guard,
        'check_switchboard':board,'check_teleprinter':teleprinter,
        'check_platen':platen,'check_directory':directory,'check_tractor':tractor,
        'check_timeclock':timeclock,'check_absent':stock_card}

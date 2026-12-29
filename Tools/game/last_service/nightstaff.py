"""HY-07 | A night meal put aside behind a desk on B1.
Local +Z toward the break-room door. The centre cushion, newspaper and
clockwork have independent pivots. No stage, wall or collider in the GLBs.
"""
from filestore import *

BENT='532e1e'
CASING='875436'
BANDEAU='b37d4a'
CHERRY='a3221d'
LIP='242f63'
PATINA='c88d53'
LOAM='663d2d'
OAT='e8d3aa'
SKIN='b17246'
FELT='293454'
SEAM='f6d49f'
CARPET='773422'
TEA='7f3313'
NIGHT='241931'
APRON='f9eee1'
DEEPRED='721916'
ALMOND='eadfc8'
VOUCHER=(.503,.502,.997,.657)
USED=(.503,.824,.997,.997)


def flat(m,c,p,size,r=.02,e=.006,n=2):
    with at(p,(-Q,0,0)):
        press(m,c,O,(size[0],size[2],size[1]),r,e,n)


def pillow(c,p,w,d,h,material='Cotton'):
    # Upholstered envelope; a bowed top and lower panel meet at a rolled
    # cord. A superellipse rather than layered bevels keeps the corners soft.
    def signed(x):
        return (1 if x>0 else -1)*abs(x)**.366
    def perimeter(u,t):
        a=2*pi*u
        x,z=signed(sin(a)),signed(cos(a))
        a=t*pi
        b=.004+.996*sin(a)**.34
        return (x*b*w*.5,h*.5*signed(cos(a)),z*b*d*.5)
    with at(p):
        grid(material,c,(24,10),perimeter,closed=True)
        cable(material,tint(c,.66),[perimeter(i/24,.46) for i in range(25)],.0042,5)
        cable(material,tint(c,1.28),[perimeter(i/24,.434) for i in range(25)],.0022,4)


def cushion():
    pillow(SKIN,(0,.112,0),.733,.688,.224)


def settee():
    for x in (-1.151,1.151):
        for z in (-.327,.327):
            rod('Oil',BENT,(x,.019,z),(x,.219,z),.047,9,True)
            rod('Brass',BANDEAU,(x,.001,z),(x,.055,z),.049,9)
    flat('Grey',LOAM,(0,.177,0),(2.541,.169,.841),.068,.031)
    flat('Grey',BENT,(0,.224,0),(2.587,.042,.867),.06)
    flat('Cotton',CASING,(0,.261,0),(2.44,.101,.881),.06,.018)
    for s in BOTH:
        with at((s*1.219,0,0)):
            box('Grey',BENT,(0,.392,0),(.201,.468,.871))
            for i in range(9):
                box('Grey',CASING,(s*.104,.423,-.345+i*.086),(.021,.337,.061))
            flat('Grey',BANDEAU,(0,.627,0),(.245,.047,.91),.069)
            pillow(SKIN,(0,.671,.007),.211,.872,.123)
            with at((0,.747,.121),(-Q,0,0)):
                press('Cotton',ALMOND,O,(.19,.448,.016),.034,.006)
                for q in BOTH:
                    box('Cotton',CARPET,(0,q*.177,.01),(.183,.014,.003))
        with at((s*.741,.306,.119)):
            cushion()
    press('Cotton',BENT,(0,.571,-.376),(2.447,.841,.181),.095,.039)
    for x in (-.741,0.,.741):
        with at((x,.732,-.24),(-.12,0,0)):
            with at(rot=(Q,0,0)):
                pillow(SKIN,O,.731,.693,.257)
            for sign in BOTH:
                ball('Cotton',CASING,(sign*.152,.055,.124),(.021,.023,.01),9,5)
            # Hand-crocheted antimacassars. Cloth rolls over the back rail;
            # a hem and diamond eyelets keep the cushions from reading as vinyl.
            def lace(u,v):
                a=v*pi
                lift=.018*sin(13*u+1.8*v)*sin(pi*u)
                return ((u-.5)*.454,.235+.142*sin(a)+.003*cos(34*u),
                        .161*cos(a)+.008+lift)
            grid('Cotton',APRON,(12,12),lace)
            for j in range(9):
                u=(j+.5)/9
                a=V(lace(u,0))
                cable('Cotton',OAT,[a+V((-.025,0,0)),a+V((0,-.052,.002)),a+V((.025,0,0))],.006,5)
                ball('Cotton',OAT,a-V((0,.034,.0)),(.007,.013,.006),6,4)
            cable('Cotton',OAT,[lace(i/16.,.046) for i in range(17)],.005,5)


def evening():
    # The newspaper folds along the binding; the verso is a separate sheet
    # and faces inward. Rest flat by rotating about local X.
    for half in BOTH:
        def leaf(u,v):
            f=u if half>0 else u-1.
            w=.309*f
            curl=.065*sin(2.41*abs(f))+.018*sin(4.5*f+v*2.)*abs(f)
            return (w,.415*(.5-v)+.014*f-.018*f*f,.013*v-curl)
        for i in (0,1):
            def spread(u,v):
                x,y,z=leaf(u,v)
                return (x,y+.004*i,z-.005*i)
            side=half>0
            uv=BL if side else TL
            trim=uv if i==0 else (uv[2],uv[1],uv[0],uv[3])
            grid('Supper' if side else 'Gazette',WHITE if i==0 else 'd1ccc1',
                 (8,9),spread,trim,reverse=i==1)
        for edge in (0.,1.):
            cable('Paper',OAT,[leaf(i/8.,edge) for i in range(9)],.002,4)


def calendar():
    # Two pinned local prints flank a schoolroom clock. The reverse motion
    # is visible to a player following the television's line of sight.
    for sign,uvs in ((-1,TL),(1,TR)):
        x=sign*1.016
        press('Grey',BENT,(x,0,-.027),(.884,1.158,.054),.024)
        press('Steel',WAX,(x,0,.002),(.835,1.105,.021),.014)
        panel('Supper',WHITE,(x,0,.018),(.819,1.084),uvs)
        for j in BOTH:
            for k in BOTH:
                ball('Steel',CHROME,(x+j*.389,k*.522,.019),.011,7,5)
    rod('Oil',LOAM,(0,.138,-.037),(0,.138,.123),.32,40,True)
    rod('Paper',APRON,(0,.138,.121),(0,.138,.129),.292,48,True)
    ring('Brass',PATINA,(0,.138,.139),.304,.013,40,7)
    for j in range(60):
        hour=j%5==0
        with at((0,.138,.132),(0,0,j*pi/30)):
            box('Rubber',LIP,(0,.24 if hour else .256,0),
                (.027,.067,.004) if hour else (.006,.027,.004))
    with at((0,.138,.14),(0,0,2.08)):
        box('Rubber',LIP,(0,.067,0),(.027,.201,.008))
    legend('kitchen',(0,-.362,.038),.883)


def pointer():
    press('Oil',CHERRY,(0,.076,0),(.015,.314,.008),.006,.003)
    rod('Steel',SILVER,(0,0,-.016),(0,0,.014),.027,16,True)
    ball('Oil',CHERRY,(0,0,.018),(.018,.018,.01),11,6)


def mug(col,tea=True):
    lathe('Oil',col,[(.102,.052,.052),(.016,.05,.05),(.002,.045,.045)],18)
    rod('Oil',col,(0,.001,0),(0,.005,0),.045,18,True)
    lathe('Oil',APRON,[(.085,.048,.048),(.102,.05,.05)],18)
    rod('Oil',TEA if tea else ALMOND,(0,.081,0),(0,.085,0),.048,18,True)
    with at((0,.101,0),(Q,0,0)):
        ring('Oil',LIP,O,.051,.004,20,5)
    cable('Oil',col,[(.047,.084,0),(.096,.084,0),(.103,.03,0),(.046,.024,0)],.007,6,smooth=3)


def meal():
    # Stamped pressed-tin lunch carrier, bent wire retainers, peony and bun.
    flat('Oil',CHERRY,(0,.055,0),(.224,.109,.149),.026,.011,3)
    flat('Steel',CHROME,(0,.106,0),(.228,.012,.154),.027)
    flat('Oil',CHERRY,(0,.124,0),(.234,.03,.161),.028,.009,3)
    for side in BOTH:
        x=.116*side
        box('Steel',CHROME,(x,.081,0),(.009,.029,.038))
        cable('Steel',SILVER,[(x,.074,-.024),(x+side*.009,.152,-.026),
                              (x+side*.009,.152,.026),(x,.074,.024)],.003,5)
    cable('Steel',SILVER,[(-.041,.139,0),(-.041,.184,0),(.041,.184,0),(.041,.139,0)],.004,6)
    rod('Rubber',FLEX,(-.035,.184,0),(.035,.184,0),.009,8,True)
    for k in range(6):
        with at((0,.054,.075),(0,0,k*pi/3)):
            ball('Oil',SEAM,(0,.015,.001),(.009,.014,.003),7,4)
    ball('Oil',DIESEL,(0,.054,.078),(.008,.008,.003),8,4)
    with at((.216,0,.039)):
        lathe('Oil',APRON,[(.039,.087,.087),(.008,.043,.043),(.002,.04,.04)],22)
        rod('Oil',APRON,(0,.031,0),(0,.038,0),.083,20,True)
        with at((0,.04,0),(Q,0,0)):
            ring('Oil',LIP,O,.087,.004,22,5)
        ball('Paper',APRON,(0,.065,0),(.063,.043,.063),16,8)
        for k in range(10):
            with at(rot=(0,k*.628,0)):
                cable('Paper',APRON,[(0,.067,.06),(-.012,.092,.05),
                                     (.012,.107,.024),(.006,.106,.005)],.0075,5)
    for q in BOTH:
        z=.157+.013*q
        rod('Oil',BANDEAU,(-.096,.008,z),(.154,.008,z+.02*q),.0047,7,True)
        rod('Oil',DEEPRED,(-.096,.008,z),(-.042,.008,z+.004*q),.0051,7)


def thermos():
    # Two collars, a folded handle, cork and spun metal cap.
    lathe('Oil',CHERRY,[(.344,.053,.053),(.326,.074,.074),
        (.277,.082,.082),(.039,.082,.082),(.013,.079,.079)],24)
    rod('Oil',DEEPRED,(0,.001,0),(0,.028,0),.085,24,True)
    rod('Steel',SILVER,(0,.337,0),(0,.361,0),.061,22,True)
    rod('Steel',ALLOY,(0,.36,0),(0,.429,0),.057,22,True)
    for h in [.038,.059,.266,.282]:
        rod('Brass',DIESEL,(0,h,0),(0,h+.006,0),.0828,24)
    for side in BOTH:
        with at(rot=(0,0 if side>0 else pi,0)):
            for j in range(7):
                with at((0,.168,.082),(0,0,j*tau/7.)):
                    ball('Oil',OAT,(0,.023,.0),(.013,.021,.003),8,5)
                    ball('Oil','df5a37',(0,.011,.003),(.007,.014,.003),7,4)
            ball('Oil',BRASS,(0,.168,.088),(.009,.009,.002),7,4)
    cable('Oil',CHERRY,[(.066,.274,0),(.143,.284,0),(.155,.115,0),(.081,.097,0)],
          .015,7,smooth=3)


def coffee_table():
    for x in (-.652,.652):
        for z in (-.361,.361):
            rod('Steel',SILVER,(x,.019,z),(x,.703,z),.028,10)
            rod('Rubber',FLEX,(x,.001,z),(x,.067,z),.036,9)
            rod('Brass',PATINA,(x,.059,z),(x,.084,z),.036,10)
        box('Grey',BENT,(x,.626,0),(.085,.12,.785))
    for s in BOTH:
        box('Grey',CASING,(0,.62,.376*s),(1.321,.113,.049))
        rod('Steel',CHROME,(-.65,.219,s*.35),(.65,.219,s*.35),.016)
    flat('Grey',BENT,(0,.244,0),(1.408,.034,.745),.038)
    for i in range(4):
        with at((.362+.026*i,.264+.015*i,-.034),(0,rand(-.18,.18),0)):
            box('Paper',OAT,O,(.291,.014,.36))
            paving('Supper',WHITE,(0,.0075,0),(.29,.359),BL)
    flat('Grey',BENT,(0,.706,0),(1.593,.058,.986),.074,.009,4)
    flat('Steel',SILVER,(0,.712,0),(1.596,.019,.99),.074,.003,4)
    flat('Oil',BANDEAU,(0,.733,0),(1.577,.007,.967),.068,.003,4)
    flat('Cotton',ALMOND,(-.38,.74,0),(.549,.005,.962),.016)
    for x in [-.585,-.572,-.188,-.175]:
        box('Cotton',CARPET,(x,.743,0),(.006,.002,.959))
    with at((-.352,.744,.181),(0,pi-.076,0)):
        meal()
    with at((-.253,.744,-.233),(0,.145,0)):
        mug(APRON)
    with at((-.487,.744,-.27),(0,-.179,0)):
        paving('Supper',WHITE,(0,0,0),(.213,.092),VOUCHER)
    flat('Oil',BELT,(.257,.751,.098),(.657,.026,.423),.028)
    flat('Steel',CHROME,(.257,.766,.098),(.623,.007,.394),.019)
    with at((.154,.771,.131),(0,.237,0)):
        thermos()
    with at((.435,.771,.121),(0,.675,0)):
        mug(APRON)
    with at((.624,.755,-.292),(0,.25,0)):
        flat('Rubber',FLEX,O,(.056,.035,.171),.009)
        for j in range(5):
            for i in range(3):
                box('Oil',CHERRY if i==j==0 else ALMOND,((i-1)*.016,.02,.016*j-.063),(.011,.006,.009))


def television():
    # Domestic wood-effect shell, push-button tuner and telescopic aerials.
    for x in [-.352,.352]:
        box('Rubber',FLEX,(x,.03,0),(.081,.06,.426))
    press('Grey',BENT,(0,.36,0),(.958,.64,.532),.054,.014,4)
    press('Grey',CASING,(0,.362,.137),(.966,.647,.192),.058,.014,4)
    press('Steel',ALLOY,(0,.36,.274),(.927,.608,.03),.043,.009,4)
    press('Oil',BELT,(-.084,.368,.294),(.746,.561,.037),.069,.01,4)
    press('Grey',FLEX,(-.084,.368,.311),(.699,.535,.03),.055,.01,5)
    press('Oil',NIGHT,(-.084,.368,.323),(.664,.493,.016),.04,.006,5)
    box('Grey',BELT,(.375,.362,.295),(.132,.576,.023))
    for j in range(16):
        box('Rubber',FLEX,(.375,.122+j*.011,.309),(.117,.006,.011))
    for j in range(2):
        x,y=.373,.415+j*.14
        rod('Steel',ALLOY,(x,y,.299),(x,y,.32),.055,22,True)
        rod('Oil',FLEX,(x,y,.317),(x,y,.338),.046,20,True)
        with at((x,y,.34),(0,0,.65-1.7*j)):
            press('Oil',IRON,O,(.022,.091,.02),.006)
            box('Paper',WHITE,(0,.027,.011),(.007,.023,.003))
        for i in range(7):
            with at((x,y,.309),(0,0,(i-3)*.46)):
                box('Grey',ALLOY,(0,.062,0),(.004,.009,.005))
    for i in range(5):
        box('Oil',CHERRY if i==0 else ALLOY,(.328+.023*i,.318,.318),(.019,.031,.031))
    ball('Lamp','ff4516',(.412,.096,.308),(.013,.007,.004),9,6)
    for k in BOTH:
        x=.478*k
        for j in range(17):
            box('Rubber',FLEX,(x,.535,.034-.012*j),(.006,.126,.008))
        a=(k*.052,.709,-.103)
        b=(k*.391,.997,-.196)
        rod('Steel',SILVER,a,b,.008,8)
        rod('Steel',CHROME,b,(k*.587,1.166,-.245),.0045,7,True)
    ball('Oil',BELT,(0,.683,-.102),(.139,.056,.089))
    cable('Rubber',FLEX,[(.345,.127,-.256),(.583,.022,-.192),(.764,.017,-.308),
                          (.781,-.037,-.36),(.81,-.839,-.364),(.644,-.883,-.34)],.009,6)


def recordings():
    # Wall cassette library, hand-numbered shelf dividers and unpaired
    # headset. Worn tapes sit at slightly different depths in their sleeves.
    w=1.487
    box('Grey',LOAM,(0,.011,0),(w,1.044,.056))
    for y in (-.391,-.096,.197,.499):
        box('Grey',CASING,(0,y,.134),(w,.034,.244))
        box('Steel',ALLOY,(0,y,.259),(w,.022,.014))
    for s in BOTH:
        box('Grey',BENT,(s*.718,.012,.115),(.047,1.044,.279))
    for j in range(3):
        for k in range(4):
            with at((-.508+.34*k,-.374+j*.294,.103)):
                box('Grey',BENT,(-.165,.141,.039),(.016,.271,.199))
                for i in range(7 if k!=3 or j!=1 else 3):
                    x=(i-3)*.043
                    h=.246 if i%5 else .197
                    z=rand(.012,.038)
                    box('Rubber',pick([FLEX,IRON,BELT]),(x,h*.5,z),(.039,h,.139))
                    box('Paper',pick([OAT,ALMOND,WAX]),(x,h*.601,z+.07),(.031,h*.646,.003))
                    box('Grey',CHERRY if i%4 else BLUE_INK,(x,h*.801,z+.073),(.031,.017,.003))
                    for q in range(3):
                        box('Grey',INK,(x,h*.32+.009*q,z+.073),(.021,.002,.001))
                    if i%3==1:
                        panel('Folio',WHITE,(x,h*.6,z+.074),(.029,.035),face_uv((i+j+k)%8))
    for j in range(4):
        x=-.53+.349*j
        box('Steel',CHROME,(x,-.457,.134),(.184,.038,.226))
        panel('Folio',WHITE,(x,-.452,.248),(.123,.089),face_uv([2,3,4,6][j]))
    # A headset drapes off the return hook.
    with at((.502,.037,.315)):
        rod('Steel',ALLOY,(0,.029,-.133),(0,.029,.019),.017,9,True)
        ring('Rubber',FLEX,(0,-.119,0),.141,.022,20,6,(-.247,3.389))
        for s in BOTH:
            ball('Rubber',FLEX,(s*.128,-.186,0),(.044,.092,.071))
            ball('Steel',ALLOY,(s*.162,-.186,0),(.02,.064,.047))
        cable('Rubber',FLEX,[(-.143,-.267,0),(-.159,-.891,.052),(-.326,-.777,0),
              (-.38,-.287,.038),(-.312,-.717,.006),(-.035,-1.177,-.109)],.007,6,smooth=2)


MODELS={'check_settee':settee,'check_cushion':cushion,'check_newspaper':evening,
        'check_calendar':calendar,'check_hand':pointer,'check_meal':coffee_table,
        'check_television':television,'check_recordings':recordings}

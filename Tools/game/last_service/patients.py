"""Sculpted life masks, wet hands, the orderlies and the overhead riders."""
from shop import *

ASH = 'c9b296'
VEIN = '654135'
CLOT = '460e0b'
STITCH = '342524'


def bump(x, width):
    return exp(-(x/width)**2)


def mask(kind, width=.3, height=.424):
    # The transfer is wrapped on a mould with a brow, folded cheeks, tear
    # ducts, lips and an actual recessed throat. No flat face towards camera.
    porcelain = kind=='bride'
    scream = kind in ('patient','mourner')
    pigment = 'Face' if kind in ('bride','patient') else 'Mask'
    card = LEFT if kind in ('bride','passenger') else RIGHT
    cx = .533 if kind=='passenger' else .503
    mouth = .746 if scream else .762
    nose = .475 if scream else .582
    radii = {
        'bride': (.206,.353,.409,.423,.411,.385,.342,.288,.224,.148,.035),
        'passenger': (.197,.282,.328,.338,.342,.320,.294,.26,.226,.173,.098),
        'patient': (.221,.31,.362,.389,.402,.374,.35,.304,.263,.196,.054),
        'mourner': (.246,.303,.341,.37,.376,.351,.31,.259,.226,.165,.075),
    }[kind]

    def mul(t, v):
        j = min(int(v*10),9)
        return t*mix(radii[j],radii[j+1],v*10-j)

    def projected(u, v):
        xx = mul(sin((u-.5)*2.69),v)
        return (mix(card[0],card[2],cx+xx),mix(card[1],card[3],.013+.972*v))

    def sculpt(u, v):
        a = (u-.5)*2.69
        x = mul(sin(a),v)
        cheek = abs(x)
        # Eye sockets are deeper on the bride; the upper lip recedes below
        # the nostrils, the jaw is pulled down and in towards the straps.
        z = .43*(cos(a)*.945-.39)
        z -= .107*bump(v, .155)+.135*bump(v-1,.22)
        z += .048*bump(v-.245,.146)*bump(cheek-.16,.145)
        z -= (.096 if porcelain else .062)*bump(v-.351,.085)*bump(cheek-.189,.097)
        z += .051*bump(v-.51,.092)*bump(cheek-.223,.133)
        z -= .049*bump(v-.695,.082)*bump(cheek-.226,.093)
        z += .133*bump(v-nose,.083)*bump(x,.085)
        z += .087*bump(v-(nose-.112),.135)*bump(x,.052)
        z += .047*bump(v-(nose+.012),.03)*bump(cheek-.073,.028)
        z += .033*bump(v-.878,.076)*bump(x,.117)
        if scream:
            radius = sqrt((x/.116)**2+((v-mouth)/.14)**2)
            z += .074*bump(radius-1,.29)-.17*bump(radius,.744)
        else:
            z += .044*bump(abs(v-mouth)-.038,.024)*bump(x,.103)
            z -= .028*bump(v-mouth,.015)*bump(x,.103)
        return (width*x/.795, height*(.5-v), width*z)

    ball('Hair' if porcelain else 'Shirt', '191517' if porcelain else '817565',
         (0,.017,-width*.257),(width*.473,height*.492,width*.47),20,14)
    grid(pigment, WHITE, (36,36), sculpt, projected)
    # Turn the edge of the mask back into the mass of the skull.
    for side in BOTH:
        edge = (side+1)/2
        def seam(u,v):
            x,y,z = sculpt(edge,v)
            return (x*(1.-.287*u),y,z-width*.343*u)
        grid('Hair' if porcelain else 'Skin', '161215' if porcelain else '8b7a64',
             (3,20),seam,reverse=side<0)
        if not porcelain:
            ball('Skin', '746354',(side*width*.438,0,-width*.17),
                 (width*.076,height*.103,width*.066),9,6)
    if porcelain:
        for side in BOTH:
            x,y,z = sculpt(.5+side*.178,.35)
            ball('Dial','f1d7a9',(x,y,z+.00097),.00194,8,5)
    if kind=='patient':
        for side in BOTH:
            for i in range(4):
                u = .5+side*rand(.205,.373)
                start = V(sculpt(u,.32))
                cable('Hair', pick(['c0ad82','5d4938','854734']),
                      [start,start+V((.017*side,-.068,.008)),start+V((.029*side,-.161,.004)),
                       start+V((.06*side,rand(-.39,-.216),-.013))],[.0034,.0031,.0021,.0004],5,smooth=2)


def hand(side, pose='reach', color=ASH):
    """Wrist at origin, fingers hanging towards -Y then turning into a hook."""
    dead = pose in ('hang','grip')
    turn = 1 if pose=='reach' else -.44 if pose=='hang' else -1
    with at(scale=(side,1.,1.)):
        lathe('Skin',color,[(.052,.04,.035),(.008,.047,.04),(-.05,.074,.037),
                           (-.127,.079,.03),(-.154,.068,.019),(-.165,.032,.006)],13)
        for i in range(4):
            x = -.057+i*.038
            l = (.189,.211,.186,.147)[i]*(1.14 if dead else 1.36)
            # Separate distal joints, tendon ridges and black split nails.
            splay = (i-1.26)*(.022 if pose=='grip' else .041)
            bend = turn*(.035+rand(.007,.047))
            lift = rand(-.048,.013)
            p0 = (x,-.127,.0)
            p1 = (x+splay*.62,-.127-l*.38,.011+lift)
            p2 = (x+splay,-.127-l*.708,bend+lift)
            p3 = (x+splay*.93,-.127-l*.83,bend*1.94+lift)
            cable('Skin',lambda u,v: tint(color,1.-.782*v*v),
                  [p0,p1,p2,p3],[.022,.0157,.0129,.0114],8,smooth=2)
            ball('Skin',color,p0,(.021,.024,.024),8,5)
            ball('Skin',tint(color,.55),p2,(.0143,.017,.016),7,5)
            end = (x+.82*splay,-.083-l*.83,bend*2.35+lift)
            cable('Oil',STITCH if dead else CLOT,[p3,end],[.012,.001],7,oval=.48)
            cable('Skin',tint(color,.77),[(x*.18,.04,.028),(x*.53,-.057,.034),
                            (x,-.116,.025)],.0062,5)
        cable('Skin',color,[(-.04,-.04,0),(-.09,-.07,.009),(-.134,-.124,.056),
                             (-.14,-.157,.091)],[.028,.024,.02,.009],8,smooth=2)


def drape(a,v):
    w = (.014+.008*v)*sin(a*14+.8*sin(v*4))+.009*sin(a*9-2*v)
    return (w,.008*sin(a*6+v*4)+v**5*.047*sin(11*a+1),w)


def belts(p, w, h, d, color=VEIN):
    with at(p):
        lathe('Oil',color,[(h*.5,w,d),(0,w+.006,d+.007),(-h*.5,w,d)],28)
        for sign in BOTH:
            lathe('Rubber',tint(color,1.74),[(sign*h*.44+.004,w+.004,d+.006),
                  (sign*h*.44-.004,w+.004,d+.006)],28)
        press('Steel',STEEL,(w*.27,0,d),(.078,h*.92,.021),.01)
        box('Oil',INK,(w*.27,0,d+.011),(.052,h*.5,.006))
        rod('Brass',WHITE,(w*.255,.004,d+.015),(w*.41,.004,d+.021),.007,6)


def wheels(x,y,z,r=.082):
    with at((x,y,z),(0,Q+.24,0)):
        ring('Rubber',INK,O,r,.024,14)
        ring('Steel',STEEL,O,r-.023,.009,14)
        rod('Steel',STEEL,(0,0,-.061),(0,0,.061),r*.32,8,True)
        for s in BOTH:
            line('Steel',STEEL,(0,0,s*.042),(-.041,r*1.27,s*.042),.021,.013)


def gurney(occupied=False):
    # Front-left caster turned out. Linen hangs from the rails in the aisle.
    for s in BOTH:
        for a in BOTH:
            wheels(.378*s,.108,.754*a)
            rod('Steel',STEEL,(s*.414,.202,a*.73),(s*.414,.756,a*.73),.023)
            cable('Steel',STEEL,[(s*.414,.73,a*.766),(s*.414,.901,a*.837),
                                (s*.374,.94,a*.862),(s*.117,.94,a*.862)],.021,8,smooth=2)
            rod('Oil',INK,(s*.11,.94,a*.862),(s*.286,.94,a*.862),.028)
        for y in (.227,.735):
            rod('Steel',STEEL,(s*.414,y,-.857),(s*.414,y,.857),.023)
            rod('Steel',STEEL,(-.42,y,s*.738),(.42,y,s*.738),.023)
        rod('Enamel',WHITE,(s*.41,.224,-.671),(s*.41,.718,.695),.018)
        rod('Enamel',WHITE,(s*.409,.718,-.671),(s*.409,.224,.695),.018)
        for z in (-.553,.43):
            rod('Steel',WHITE,(s*.436,.65,z),(s*.436,1.059,z),.015,7)
        rod('Steel',WHITE,(s*.436,1.048,-.564),(s*.436,1.048,.438),.017)
    with at((0,.759,0),(-Q,0,0)):
        press('Enamel',WHITE,O,(.817,1.712,.075),.052)
        press('Shirt','baa581',(0,0,.084),(.779,1.639,.123),.085,.027,4)
    def shroud(u,v):
        x = (u-.5)*.986
        d = max(0.,abs(x)-.337)
        z = mix(-.74,.85,v)
        ridge = (.236+.066*cos(v*12))*bump(x,.272) if occupied else 0.
        return (x-d*.354*(1 if x>0 else -1)+.024*sin(v*23),
                .906+.016*cos(u*42+v*4)+ridge-d*(1.86+.31*cos(v*18)),z+.018*sin(19*u))
    grid('Shirt','c1b28e',(23,23),shroud)
    if occupied:
        for i in range(3):
            z = -.366+i*.37
            pts = [shroud(j/10,(z+.74)/1.59) for j in range(11)]
            cable('Oil',VEIN,pts,.02,6)


def saline(s, h, z, x=.53):
    at_x = x*s
    rod('Steel',WHITE,(at_x,.738,z),(at_x,h,z),.011)
    cable('Steel',WHITE,[(at_x-s*.109,h-.043,z),(at_x-s*.094,h,z),
                         (at_x+s*.089,h,z),(at_x+s*.103,h-.062,z)],.009,7,smooth=2)
    with at((at_x+s*.099,h-.059,z),(0,s*.328,-s*.074)):
        ring('Steel',STEEL,O,.036,.004,11)
        press('Oil','6e7169',(0,-.164,0),(.163,.292,.076),.045,.018,4)
        press('Oil','290e0c',(0,-.203,.01),(.157,.199,.067),.037,.018,3)
        panel('Paper',IVORY,(0,-.15,.049),(.132,.085))
        for i in range(5):
            panel('Paper',VEIN if i==0 else INK,(-.017,-.125-i*.012,.051),(.072 if i!=2 else .03,.005))
        rod('Rubber',IVORY,(0,-.292,0),(0,-.367,0),.016)
        rod('Oil',INK,(0,-.365,0),(0,-.41,0),.009)
        return stock.frame @ V((0,-.407,0))


def patient():
    # The gurney under the patient is travelling in the wrong direction.
    with at((0,0,-.171), (0,-.065,0), .916):
        gurney()
    tips = {s:saline(s,2.478 if s==1 else 2.322,-.29,.448) for s in BOTH}
    with at((-.016,.809,-.157),(.111,.083,-.116)):
        lathe('Shirt','ece1ca',[(.774,.122,.132,.018,.144),(.718,.263,.191,0,.127),
              (.658,.334,.219,0,.084),(.573,.288,.199,0,.063),(.519,.251,.204,-.03,.036),
              (.391,.214,.174,-.06,0),(.318,.181,.159,-.044,0),(.287,.229,.169,-.03,0),
              (.24,.231,.177,0,0),(.124,.25,.206,0,.04),(.066,.298,.251,0,.123),
              (.04,.341,.438,0,.137),(-.062,.36,.605,0,.163)],52,pleat=drape)
        belts((-.044,.356,0),.226,.064,.188)
        belts((-.008,.284,0),.26,.043,.195)
        belts((.002,.557,.065),.306,.057,.215)
        # Pinned admission slip and a safety clip.
        with at((.165,.535,.256),(.153,.46,-.281)):
            panel('Paper','a89c76',O,(.126,.178))
            box('Steel',WHITE,(0,.087,0),(.06,.017,.008))
            for i in range(8):
                panel('Paper',CLOT if i==1 else INK,(-.012,.063-.016*i,.003),(.069 if i%3 else .043,.005))
        cable('Skin',ASH,[(.027,.712,.122),(.044,.843,.097),(.036,1.011,.146),(-.069,1.113,.258)],
              [.152,.093,.08,.116],14,smooth=3)
        for i in range(4):
            with at((.04,.82+i*.049,.097+i*.016),(.377,-.197,.26*sin(i))):
                belts(O,.106,.033,.108,'988067' if i<3 else VEIN)
        with at((-.068,1.247,.434),(.181,-.169,.217)):
            mask('patient',.422,.583)
            for side in BOTH:
                cable('Oil',CLOT,[(side*.139,-.087,-.035),(side*.151,-.254,.042),
                      (side*.117,-.407,.066),(side*.219,-.54,-.025)],.0056,6,smooth=4)
        # Stray body restraint, pulled upwards from behind the shoulder.
        for s in BOTH:
            cable('Shirt','ccbfa8',[(s*.191,.712,.171),(s*.163,.638,.277),
                    (s*.111,.553,.297),(s*.085,.479,.214),(s*.15,.337,.139)],
                    [.028,.04,.036,.031,.016],9,smooth=3,oval=.48)
            cable('Oil',VEIN,[(s*.264,.654,.048),(s*.303,.589,.152),
                  (s*.215,.413,.204),(s*.081,.279,.191)],.016,7,smooth=3)
            for i in range(3):
                cable('Hair','796854',[(s*.139,.274,.173),(s*.17,.218,.197),
                       (s*rand(.11,.21),rand(-.04,.13),.377)],.003,5,smooth=3)
        # One arm probes ahead. The other hand doubles back on the side rail.
        for s in BOTH:
            shoulder = V((s*.269,.652,.069))
            elbow = V((s*.748,.879 if s==1 else .551,-.042))
            wrist = V((s*.42,.322 if s==1 else .08,.641 if s==1 else .521))
            joint = shoulder.lerp(elbow,.59)
            cable('Shirt',IVORY,[shoulder-V((.066*s,0,0)),shoulder,joint],
                  [.094,.16,.137],16,smooth=3,oval=1.05)
            cable('Shirt','958972',[joint,joint+(elbow-shoulder)*.077],[.151,.146],18)
            cable('Skin',ASH,[joint,elbow,elbow.lerp(wrist,.171)+V((s*.081,.042,0)),
                  elbow.lerp(wrist,.57)+V((s*.042,0,0)),wrist],[.087,.061,.075,.05,.039],12,smooth=3)
            ball('Skin','987661',elbow,(.061,.076,.073))
            for i in (-1,1):
                cable('Skin','907758',[elbow,elbow.lerp(wrist,.44)+V((s*.106,i*.025,.047)),wrist],
                      [.016,.013,.006],6,smooth=3)
            for j in range(3):
                t=.35+j*.07
                q=elbow.lerp(wrist,t)+V((s*.074,.019,0))
                with at(q,Y.rotation_difference((wrist-elbow).normalized()).to_matrix()):
                    lathe('Shirt','baac8a',[(.024,.071,.071),(-.025,.07,.07)],14)
                    if j==1:
                        lathe('Oil',CLOT,[(.009,.074,.074),(-.009,.073,.073)],14)
            with at(wrist,(-.707 if s==1 else -.114,s*.239,.548*s),1.17):
                hand(s,'reach' if s==1 else 'grip')
                belts((0,.033,0),.057,.032,.057,IVORY)
            cable('Oil',CLOT,[stock.frame.inverted() @ tips[s],
                 (s*.611,.745,-.137),(s*.69,-.389,.193),(s*.385,-.421,.592),wrist],
                 .0075,6,smooth=6)
    for s in BOTH:
        cable('Rubber','484341',[(s*.462,1.644,-.279),(s*.354,1.373,.049),
              (s*.283,.694,.214),(s*.305,.37,-.74),(s*.375,.048,-1.187)],
              .009,6,smooth=4)

def passenger():
    # A coat is hanging by the seat of its trousers. A pair of hands is
    # still reaching down into the carriage long after the face stops.
    for s in BOTH:
        cable('Rubber','23252a',[(s*.098,.1,-.211),(s*.138,-.195,-.164),
                               (s*.076,-.477,-.056)],[.067,.101,.097],10,smooth=3)
        ring('Steel',STEEL,(s*.111,-.114,-.059),(.094,.137),.019)
        rod('Rubber',INK,(s*.11,.131,-.067),(s*.11,-.109,-.067),.033,7)
    with at((0,-.796,.003),(.165,-.077,.131)):
        lathe('Veil','ddd6bd',[(.539,.124,.116),(.38,.201,.161),(.267,.145,.144),
             (.178,.137,.123),(.084,.196,.157),(.03,.288,.16),(-.062,.224,.159),
             (-.109,.118,.139)],34,pleat=drape)
        belts((0,.316,0),.197,.076,.172,STITCH)
        for sign in BOTH:
            cable('Shirt','98806b',[(sign*.143,.233,.001),(sign*.102,.069,.144),
                  (0,-.018,.149),(sign*.072,-.144,.052)],[.027,.036,.041,.021],7,smooth=2)
        rod('Skin',ASH,(0,-.036,.027),(.031,-.246,.117),.071)
        with at((.013,-.314,.173),(-.124,-.173,pi+.18)):
            mask('passenger',.338,.411)
            # Single tied cord across the plaster and along the nape.
            for s in BOTH:
                cable('Oil',RED,[(s*.14,-.011,-.06),(s*.131,.05,-.02),
                      (.014,.071,.089),(-.045,.108,.064),(-s*.142,.162,-.047)],.005,6,smooth=2)
        for s in BOTH:
            for i in range(8):
                x = s*rand(.074,.14)
                z = rand(-.116,.075)
                cable('Hair',pick(['0e0b0b','1c1210','251c1a']),
                     [(x,-.247,z),(x*1.33,-.427,z+.014),(x,-.706,z-.011),(x*1.1,rand(-1.23,-.789),z-.034)],
                     [.023,.021,.011,.0018],5,smooth=2)
    for s in BOTH:
        elbow = (s*.348,-1.119,-.184)
        wrist = (s*.214,-1.703+s*.067,.304)
        cable('Veil','c4b9ab',[(s*.194,-.739,.036),(s*.292,-.866,.046),
                              elbow,(s*.369,-1.29,-.026)],[.109,.096,.084,.106],12,smooth=3)
        cable('Shirt','948372',[(s*.376,-1.259,-.06),(s*.385,-1.367,.07)],[.079,.071],9)
        cable('Skin',ASH,[(s*.385,-1.31,.013),(s*.341,-1.461,.172),wrist],[.064,.056,.032],10,smooth=3)
        with at(wrist,(-.417,s*.31,-s*.34),1.127):
            hand(s,'hang')
        # Clothes pegs and railway seals, not another glowing pair of eyes.
        cable('Oil',RED,[(s*.172,-.336,.056),(s*.294,-.473,.014),
                         (s*.393,-1.164,-.104),wrist],.006,6,smooth=4)
        cable('Oil',RED,[(s*.239,-.477,.014),(s*.255,-.507,.055),(s*.27,-.556,.06)],
              .004,5)
        with at((s*.268,-.608,.06),(.14,.281,.2*s)):
            box('Paper','b9a17a',O,(.072,.163,.006))
            panel('Rubber',CLOT,(0,.039,.004),(.043,.037))
            for i in range(4):
                panel('Paper',STITCH,(0,.004-i*.014,.005),(.052,.005))


MODELS = {'ward':patient, 'hooks':passenger}

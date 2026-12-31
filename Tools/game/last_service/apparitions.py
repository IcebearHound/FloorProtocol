"""Five visible machines. Each moving part has its own mechanical pivot.

Ordinary fittings are deliberately left at patient scale. The same forms
become architecture when the train doors open onto the deep gallery.
"""
from fittings import *
import patients as ward
import stockroom as cases
import darkroom

BONE = 'e4d4bf'
WINE = '76190d'
THREAD = '361923'
PHOSPHOR = '8fd8ff'


def surgeon():
    # Six-band anaesthetic manifold clamped around a plaster life cast.
    # Halo is behind the sockets; the pupil and bound jaw still read.
    ward.mask('patient',.378,.498)
    for z,rad,gauge,c in ((-.172,.352,.027,STEEL),(-.157,.404,.009,IVORY),
                          (-.171,.429,.016,'727383'),(-.149,.321,.004,IVORY)):
        ring('Steel',c,(0,.023,z),rad,gauge,56,7)
    for j in range(17):
        a=(j-8)*.289
        with at((sin(a)*.365,.023+cos(a)*.365,-.135),(-.14,.0,-a)):
            box('Steel','8a8281',(0,.017,-.01),(.034,.115,.033))
            rod('Steel',INK,(0,0,.006),(0,0,.052),.047,13,True)
            ring('Steel',IVORY,(0,0,.057),.042,.004,16,6)
            ball('Lamp' if j%3!=1 else 'Dial',PHOSPHOR if j%3!=1 else RUBY,
                 (0,0,.057),(.034,.034,.023),12,6)
            for i in BOTH:
                rod('Steel','8f7179',(i*.017,-.043,-.017),(i*.025,.197,-.14),.003,5)
    for side in BOTH:
        x=side*.191
        with at((x,.014,-.022),(0,side*.21,.0)):
            press('Chipped',WHITE,O,(.081,.252,.101),.022)
            flange((0,0,.052),.036)
            for i in BOTH:
                rod('Steel',STEEL,(0,i*.047,.059),(0,i*.102,.059),.013,7,True)
                cable('Rubber',THREAD,[(0,i*.076,.052),(.093*side,.097*i,.058),
                      (.112*side,.253*i,.056),(.212*side,.388*i,-.301)],.007,6,smooth=3)
        # A pair of operating forceps levers the lip away from the teeth.
        cable('Steel',STEEL,[(x,-.096,.019),(x*.73,-.149,.082),(x*.23,-.144,.084),
                              (x*.204,-.095,.071)],.006,8,smooth=3)
        for i in range(4):
            p=V((x*(.72+.08*i),-.106+i*.039,.008))
            q=V((x*(1.21+.076*i),-.336-.041*i,.106))
            u=V((x*(.83+.08*i),-.662,-.121))
            v=V((x*(2.18+.24*i),-1.22,-.032))
            cable('Rubber',INK if i%2 else WINE,[p,q,u,v],[.008,.016,.014,.009],9,smooth=4)
            for j in range(6):
                f=.067+.14*j
                rod('Steel',STEEL,p.lerp(q,f),p.lerp(q,f+.017),.014,7)
        for i in range(5):
            cable('Steel',THREAD,[(x*.37+i*.02*side,.13,-.111),
                 (x*.34+i*.04*side,.373,-.211),(x*(1.1+i*.41),1.36,-.486)],.005,6)
        wrist=(side*.368,-.154,.067)
        cable('Shirt','9e9798',[(.34*side,.219,-.32),(.492*side,.014,-.074),wrist],
              [.084,.069,.058],12,smooth=4)
        with at(wrist,(-.853,side*-.412,side*-.26),.843):
            ward.hand(side,'grip','baac98')
            ball('Oil',THREAD,(side*-.14,-.157,.091),.01,7,4)
            for j in range(4):
                with at((0,.011*j,0),(Q,0,0)):
                    ring('Oil',THREAD,O,(.068,.063),.008,14,6)


def crash_cart():
    ward.gurney(True)
    # The arms reach towards the passenger BEFORE the footboard arrives.
    with at((0,1.227,.525),(-.264,0,.054),.82):
        ward.mask('patient')
    for s in BOTH:
        path=[(s*.114,1.052,.141),(s*.371,1.039,.452),(s*.511,1.573,.717)]
        cable('Shirt',IVORY,path,[.111,.086,.058],10,smooth=3)
        with at(path[-1],(-1.69,s*.211,s*.214),.993):
            ward.hand(s)
        rod('Steel',STEEL,(s*.409,.615,.72),(s*.409,1.451,.72),.024,7)
        ball('Beacon','ff3219',(s*.409,1.461,.72),(.068,.081,.068),12,6)
    press('Enamel',WHITE,(0,.564,.859),(.789,.305,.094),.036)
    warning((0,.565,.91),(.727,.186),'ee3921',7)


def bell():
    # Lip at Y=-1.46; an open throat with a visible inner wall.
    ring('Brass',WHITE,(0,.145,0),.129,.056,18,8)
    with at(rot=(0,Q,0)):
        ring('Steel',STEEL,(0,.354,0),.13,.046,16,7)
    body=[(.114,.043),(.086,.239),(.032,.242),(-.024,.332),(-.081,.378),
          (-.189,.418),(-.641,.462),(-.945,.528),(-1.132,.609),(-1.214,.669),
          (-1.328,.712),(-1.402,.784),(-1.456,.807),(-1.479,.801),
          (-1.483,.741),(-1.419,.69),(-1.358,.674),(-1.291,.629),(-1.13,.538),
          (-.931,.451),(-.611,.384),(-.24,.341),(-.143,.311),(-.131,.02)]
    lathe('Brass',lambda u,v: IVORY if v<.49 else 'b96545',[(y,r,r) for y,r in body],48)
    for y,r in ((-.09,.376),(-.237,.419),(-.274,.423),(-.875,.514),
                (-.945,.534),(-1.212,.665),(-1.391,.781),(-1.437,.801)):
        with at((0,y,0),(Q,0,0)):
            ring('Brass',WHITE,O,r,.018,48,6)
    for j in range(18):
        if j<4 or j>14: continue
        with at(rot=(0,j*tau/18,0)):
            cable('Brass',IVORY,[(-.072,-.321,.421),(-.074,-.59,.448),(0,-.839,.504),
                                 (.074,-.59,.448),(.072,-.321,.421)],.011,6)
            for y,r in ((-.408,.435),(-.512,.442),(-.62,.461),(-1.076,.582)):
                ball('Brass',WHITE,(0,y,r),.033,7,4)
            cable('Brass',IVORY,[(-.111,-1.377,.758),(0,-1.239,.696),(.111,-1.377,.758)],.013,6)
    with at((0,-1.407,0),(Q,0,0)):
        ring('Furnace','ff6d29',O,.689,.027,44,7)
    rod('Steel',COAL,(0,.015,0),(0,-1.586,0),.037,9)
    ball('Oil',WINE,(0,-1.502,0),(.192,.209,.192))
    def crest(u,v):
        alpha=(u-.5)*2.33
        radial=.461+.132*v+.184*v**3
        relief=.082+.053*cos(alpha*3.)+.108*ward.bump(v-.324,.074)*ward.bump(alpha,.19)
        radius=radial+relief
        return (sin(alpha)*radius,-.043-v*1.393,cos(alpha)*radius)
    grid('Oracle',WHITE,(39,37),crest,section(TR,.108,.022,.892,.888))
    with at((0,-1.407,0),(-Q,0,0)):
        # Riders looking up from the floor see the same eye as the shutter.
        grid('Pupil',WHITE,(32,8),lambda u,v:(cos(tau*u)*v*.663,sin(tau*u)*v*.663,-.069),
             lambda u,v:(.249+.242*v*cos(tau*u),.25-.242*v*sin(tau*u)),True)


def valise():
    cases.suitcase(O,.784,.533,.263,'c1986d')
    for s in BOTH:
        with at((s*.293,-.246,.029),(.157,.123,s*.067)):
            # Clawed shadow below each case, seen from the deck.
            for j in range(4):
                x=(j-1.5)*.031
                cable('Oil',THREAD,[(x,0,.032),(x*1.31,-.193,.059),
                                    (x*1.49,-.222+abs(x),.121)],[.022,.013,.003],5)


def jaws():
    # Bottom of the teeth at Y=0. The descending punch is not the
    # background conveyor: its diameter is the red floor footprint.
    rod('Steel',STEEL,(0,.389,0),(0,9.25,0),.363,17)
    for j in range(4):
        rod('Steel',COAL,(0,1.646+j*.43,0),(0,1.864+j*.43,0),.413,17,True)
    for i in range(3):
        with at((0,.477+i*.25,0),(-Q,.091-.106*i,0)):
            press('Suitcase','ab6d52' if i!=1 else '734239',O,(2.12-i*.091,2.059-i*.16,.261),.219,.046,5)
            press('Oil',THREAD,(0,0,-.013),(2.137-i*.091,2.068-i*.16,.036),.211)
    for j in range(4):
        with at(rot=(0,j*Q,0)):
            x=.693
            for s in BOTH:
                cable('Oil',THREAD,[(s*x,.36,1.046),(s*x,1.051,1.),(s*.528,1.342,.627),
                     (s*.231,1.329,.629)],.082,7)
                press('Brass',WHITE,(s*x,.665,1.065),(.208,.271,.089),.021)
                box('Oil',INK,(s*x,.665,1.114),(.097,.128,.03))
                with at((s*.497,.671,1.026),(-.264,0,s*-.134),1.348):
                    ward.hand(s,'hang')
                lead((.051*s,3.469,0),(.758*s,1.13,.67),.523,.036)
            with at((0,.811,1.064),(.163,0,.041),.966):
                def cheek(u,v):
                    a=(u-.5)*2.74
                    return (.391*sin(a)*(1.-.36*v**5),.849*(.5-v),
                            .244*cos(a)+.119*ward.bump(a,.214)*ward.bump(v-.39,.073)
                            -.122*ward.bump(a,.677)*ward.bump(v-.64,.114)-.097*v**2)
                grid('Oracle',WHITE,(32,29),cheek,
                     lambda u,v:(.25+.189*sin((u-.5)*2.72)*(1.-.423*v**5),.51+.479*v))
                # A hardware zip-pull hangs out from the black mouth.
                ring('Brass',IVORY,(0,-.367,.196),(.043,.073),.012,12,5)
            warning((0,.373,1.044),(.799,.076),'ee591a',8)
    rod('Steel','513a38',(0,.283,0),(0,.401,0),1.119,36,True)
    for z,r in ((.271,1.087),(.258,.918),(.291,.735)):
        with at((0,z,0),(Q,0,0)):
            ring('Beacon',RUBY,O,r,.021,42,6)
    for j in range(33):
        with at(rot=(0,j*tau/33,0)):
            cable('Skin',BONE,[(0,.317,.987),(0,.147,.956),(.02,.011,.831)],
                  [.077,rand(.023,.064),.006],7,smooth=2)
            cable('Skin','ffe9be',[(0,.312,.646),(0,.119,.611),(0,.052,.692)],
                  [.052,.036,.005],6)


def camera():
    # A bellows camera the size of the station. The aperture has a real
    # bore, moving blades and a curved portrait in place of the sensor.
    for i in range(6):
        z=-.84-i*.236
        for s in BOTH:
            press('Oil','351a21' if s>0 else '180d19',(0,0,z+s*.058),(4.18+.26*s,3.539+.26*s,.123),.211,.06,4)
    press('Suitcase','905942',(0,0,-.61),(5.869,4.14,.472),.291,.082,4)
    for s in BOTH:
        for h in BOTH:
            x=2.556*s
            flange((x,h*1.643,-.31),.214)
            rod('Steel',COAL,(x,h*1.643,-.421),(x,h*12.,-1.11),.061,8)
        for j in range(4):
            box('Steel','938376',(s*2.284,1.016-.677*j,-.393),(.532,.411,.173))
            box('Beacon',RUBY,(s*2.284,1.016-.677*j,-.281),(.407,.055,.057))
    for r,d,g,finish,c in ((1.826,-.283,.181,'Steel',STEEL),(1.73,-.082,.144,'Oil',INK),
            (1.687,.052,.084,'Brass',WHITE),(1.523,.171,.142,'Oil','272029'),
            (1.443,.274,.064,'Brass',IVORY),(1.327,.231,.057,'Furnace','f73f27'),
            (1.263,.14,.046,'Steel','727688')):
        ring(finish,c,(0,0,d),r,g,56,8)
    for j in range(58):
        with at(rot=(0,0,j*tau/58)):
            box('Brass',STEEL,(0,1.68,.111),(.023,.102 if j%3 else .177,.066))
            if j%3==0:
                rod('Steel',INK,(0,1.529,.31),(0,1.522,.342),.037,6,True)
    # Project a cropped face into the polished circular negative.
    def disc(u,v):
        a=tau*u
        return (v*1.494*cos(a),v*1.494*sin(a),-.023-v*v*.19)
    grid('Pupil','d6e7ff',(49,20),disc,
         lambda u,v:(.249+v*.247*cos(tau*u),.25-v*.247*sin(tau*u)),True)


def blade():
    # Each petal pivots at its outer end. The tip passes the optical
    # centre at closure. A short corrugation along the leading edge.
    def fan(u,v):
        return (.661*u*(.348+.935*sin(v*pi))-.53*v,-v*1.412,.056*u+.096*v)
    grid('Steel','494058',(7,14),fan)
    for u,c in ((0.,'b19979'),(.97,'514856')):
        cable('Steel',c,[fan(u,j/14) for j in range(15)],.011,5)
    ball('Brass',WHITE,(.093,-.158,.065),(.039,.039,.017),8,4)


def ribbon():
    # One travelling strip. Actual sprocket holes curve with the frames.
    for j in range(4):
        with at((.172*sin(j*1.5),-j*1.32,.214*cos(j*1.5)),(.02,-.334*j,.056)):
            darkroom.negative(j,1.22,1.319)
            if j==2:
                with at((-.39,-1.197,.12),(-.434,.174,.298),1.52):
                    ward.hand(1,'hang')


def manifest():
    # The old conductor's wipers still scrape the outside of the pair.
    # A bowed pane flexes out of each frame, as if under pressure.
    for side in BOTH:
        with at((.572*side,2.031,-.119)):
            def pane(u,v):
                return ((u-.5)*.979,(.5-v)*1.064,.078*sin(pi*u)*sin(pi*v))
            grid('Manifest',WHITE,(14,12),pane,TL if side<0 else TR)
            line('Oil',INK,(.387*side,-.527,.027),(-.189*side,.029,.097),.022)
            line('Steel','516279',(-.136*side,-.237,.094),(-.258*side,.357,.093),.029)
        for i in range(3):
            with at((1.384*side,1.957,-1.415-1.798*i),(0,side*Q,0)):
                panel('Manifest','d3e4ff',(0,0,.057),(1.486,1.147),[BL,BR,TR][i])
                for j in range(3):
                    a, b = rand(-.633,.592), rand(.12,.52)
                    line('Steel','826b69',(a,b,.067),(a+.087,b-.271,.069),.006,.005)


def gantlet():
    # An articulated rail coupling. The two pieces of the guard turn
    # into gums, the deformed buffers disappear up the bellows.
    # Local Y = 0 passes through the old grille at Y = .917.
    for j in range(5):
        r=.90-j*.077
        ring('Rubber',tint(THREAD,1.12-j*.155),(0,0,.048-j*.021),(r,.519-j*.051),.076,40,7)
    # No flat, specular plug across the centre. Ribbed funnel with a tiny
    # second, clenched bite at the plane of the old radiator grille.
    grid('Shade','05040a',(31,6),
         lambda u,v: (.881*v*cos(u*tau),.436*v*sin(u*tau),.012+.073*v*v),closed=True)
    for j in range(3):
        r=.59-.117*j
        ring('Shade','35232d',(0,0,.077-.014*j),(r,r*.411),.023,31,6)
    for j in range(26):
        a=j*tau/26
        x,y=cos(a),sin(a)
        cable('Shade',pick([BONE,'ab7e51','8e879a']),[(.36*x,.156*y,.056),
              (.27*x,.113*y,.074),(.22*x,.046*y,.069)],[.027,.016,.001],5)
    ring('Brass','ba8977',(0,0,.109),(.921,.556),.025,46,6)
    for s in BOTH:
        # A second rank of short inner teeth, then bent track spikes.
        for j in range(-11,12):
            x=j*.073
            h=s*sqrt(1.-(x/.901)**2)
            length=rand(.198,.386)*h
            cable('Skin','a98c77',[(x*.95,.402*h,.103),(x*.94,.309*h,.115),
                   (x*.87,.262*h,.116)],[.042,.023,.002],5)
            p=(x,.503*h,.116)
            q=(x+.018*s,.513*h-length*.41,.234+rand(-.02,.02))
            tip=(x*.951,.501*h-length,.281+rand(-.04,.051))
            cable('Enamel',pick([BONE,IVORY,'9b8b77']),[p,q,tip],[.041,.028,.003],6,smooth=2)
            if j%3==1:
                rod('Brass',IVORY,p,q,.039,7)
                ball('Dial',RUBY,(x,.531*h,.174),.012,6,4)
        # Clamped passenger wrists dominate each side of the coupling.
        for a in BOTH:
            wrist=(a*.666,s*.399,.177)
            cable('Shirt','b85443',[(a*.364,s*.725,-.269),(a*.725,s*.628,.109),
                   wrist],[.104,.091,.074],10,smooth=3)
            with at(wrist,(-.12*s,.01,-a*s*.472),(.879,.879*s,.79)):
                ward.hand(a,'reach','d9c4ae')
                with at((0,.017,0),(Q,0,0)):
                    ring('Brass',WHITE,O,.087,.019,15,6)
        for j in range(6):
            x=(j-2.5)*.162
            y=s*sqrt(1.-(x/.912)**2)
            p=(x,y*.564,.052)
            q=(x*1.24,y*.713,-.183)
            cable('Steel','7c6271',[p,(x*1.085,y*.677,.024),q],[.029,.037,.047],7,smooth=2)


MODELS = {'surgeon':surgeon,'crash_cart':crash_cart,'requiem':bell,
          'manifest':manifest,'gantlet':gantlet,
          'valise':valise,'claim_jaws':jaws,'optical':camera,'petal':blade,'reel':ribbon}

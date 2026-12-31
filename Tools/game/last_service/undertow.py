"""The three relief sidings: sky hooks, the headless procession and the sea."""
from fittings import *
from patients import hand, mask, drape
from procession import blossom, fringe

LACQUER = '771720'
EMBER = 'ff8739'
PEARL = 'afe5ff'
COLD = '343051'


def chain():
    # Vertical repeating section. Alternating links deliberately have
    # negative space -- the lengths can be seen hanging through each other.
    for j in range(12):
        with at((0,-j*.32,0),(0,Q*(j%2),0)):
            ring('Steel','8d8899',O,(.144,.221),.037,10,5)


def crane():
    # An entire hand suspended by the wrist. Passenger handles have grown
    # through the fingers. Each one is a different distance from the deck.
    hand(1,'reach','d2c1b6')
    ball('Oil',INK,(-.14,-.157,.091),.009,7,4)
    for y in (.036,.117,.214):
        with at((0,y,0),(Q,0,0)):
            ring('Steel',STEEL,O,(.083,.079),.009,16,6)
    cable('Shirt','9e9fb5',[(0,.006,0),(.006,.273,.023),(.067,.793,0),
          (.028,1.343,-.27)],[.055,.072,.078,.006],11,smooth=2)
    for s in BOTH:
        x=s*.051
        cable('Rubber',INK,[(x,-.021,0),(x,.338,.033),(x*4.,1.67,-.086)],.008,6)
    for i in range(4):
        x=(i-1.5)*.056
        y=-.258-.036*cos(i*1.475)
        with at((x,y,.037),(.491,.316,x*.81)):
            h=.145+.059*i
            rod('Rubber',INK,O,(0,-h,0),.004,5)
            rod('Steel',STEEL,(0,-h*.247,0),(0,-h*.543,0),.008,6)
            ring('Enamel',IVORY,(0,-h-.023,0),(.026,.034),.005,12,5)
            ball('Dial',EMBER,(0,-h-.056,0),.005,7,4)


def sedan():
    # The crossed wooden shafts are the hit volume, not the cloth.
    # Origin at the lowest point of the sill, 1.31 m above the aisle.
    for s in BOTH:
        z=1.533*s
        rod('Oil',LACQUER,(-1.914,.107,z),(1.914,.107,z),.067,12,True)
        rod('Brass',WHITE,(-1.748,.116,z),(1.748,.116,z),.071,12)
        rod('Oil','571319',(.556*s,.091,-1.787),(.556*s,.091,1.787),.068,9,True)
        for a in BOTH:
            x=.553*a
            for j in range(4):
                ring('Brass',WHITE,(x,.094,z+s*(.072+j*.041)),.071,.012,12,5)
            with at((a*1.354,.138,z),(-.11,.17*a,0),.87):
                # Pale bearers expire at the waist. Their faces are looking
                # forward even at the rear of the palanquin.
                lathe('Shirt',LACQUER,[(.388,.071,.103),(.349,.208,.143),
                      (.197,.244,.149),(.051,.139,.126),(-.097,.023,.028)],16,pleat=drape)
                with at((0,.492,.077),(.121,-.241*a,.094*a),.83):
                    mask('passenger')
                for side in BOTH:
                    sleeve=side*.229
                    cable('Silk','b95434',[(sleeve*.741,.304,0),(sleeve*1.26,.177,.044),
                          (sleeve,.083,.118)],[.086,.083,.039],8,smooth=2)
                    with at((sleeve,.081,.123),(-.463,.093,.348*side),.674):
                        hand(side,'grip')
                fringe((0,.294,.167),.149,7,.032)
    with at((0,.172,0),(-Q,0,0)):
        press('Oil',LACQUER,O,(1.493,1.619,.184),.101,.032,3)
        press('Brass',IVORY,(0,0,-.062),(1.552,1.685,.058),.071)
    for s in BOTH:
        for a in BOTH:
            x,z=.619*s,.71*a
            rod('Oil',LACQUER,(x,.12,z),(x,1.262,z),.043,10)
            for y in (.284,.369,1.,1.086):
                rod('Brass',WHITE,(x,y,z),(x,y+.029,z),.057,9,True)
            fringe((s*.764,1.287,a*.824),.352,9,.059)
            if a>0: blossom((x,1.072,z+.048),.102)
        with at((s*.612,.682,0),(0,s*Q,0)):
            grid('Silk',WHITE,(26,12),lambda u,v: ((u-.5)*1.416,.584-v*.973,
                 .039*cos(64*u+v)+.026*sin(u*27)+.043*v*v))
            for y in (-.31,.376):
                cable('Brass',IVORY,[(-.693,y,.098),(0,y-.194,.123),(.693,y,.098)],.015,6,smooth=2)
        grid('Silk',WHITE,(16,15),lambda u,v: (s*(.682*u*(1.-.59*sin(v*pi))+.327*v),
             1.247-v*1.023+.025*sin(u*33),.742+.032*cos(u*61)+v*.041))
    # Hollow silk robe and the tiny bride that rides above the real one.
    lathe('Silk',WHITE,[(.809,.118,.093),(.733,.279,.164),(.418,.293,.231),(.24,.429,.383)],25,pleat=drape)
    with at((0,.836,.267),(.082,-.046,-.128),1.137):
        mask('bride')
        blossom((0,.176,.067),.087)
    # Roof curves up at four gilded corners. A pressed chrysanthemum
    # above the forehead catches the lanterns as the coach rushes past.
    def roof(u,v):
        x,z=u*2-1,v*2-1
        return (.816*x,1.183+.211*(1.-abs(x*z))*(1.-.683*(x*x+z*z))+.192*(x*z)**4,.857*z)
    grid('Silk',WHITE,(20,20),roof)
    for s in (0.,1.):
        cable('Brass',WHITE,[roof(s,j/20) for j in range(21)],.019,7)
        cable('Brass',WHITE,[roof(j/20,s) for j in range(21)],.019,7)
    blossom((0,1.18,.837),.121)
    ball('Brass',WHITE,(0,1.417,0),.075,9,6)


def congregation():
    # One bank of guests, as seen from across the well. No flat cutouts.
    # All bend around the same rail when the bride passes underneath.
    for j in range(6):
        x=(j-2.5)*.611
        with at((x,0,rand(-.047,.072)),(.047,rand(-.237,.157),rand(-.191,.171)),rand(.81,1.14)):
            lathe('Silk',pick(['572a36','b63d23','762e37']),[(1.324,.086,.064),
                  (1.268,.251,.152),(.828,.216,.133),(.107,.283,.231),(0,.247,.283)],9)
            for s in BOTH:
                line('Silk',LACQUER,(s*.168,1.174,0),(s*.247,.437,.13),.122,.127)
                ball('Dial','ffc58e',(s*.177,1.53,.006),.04,6,4)
            ball('Steel',INK,(0,1.498,-.062),(.193,.242,.168),8,5)
            grid('Face','d7bdac',(6,6),lambda u,v: ((u-.5)*.294,.445*(.5-v)+1.472,
                 .067+.104*sin(u*pi)*sin(v*pi)),LEFT)
            if j in (1,4):
                rod('Brass',IVORY,(-.243,1.619,0),(.239,1.626,0),.024,6)
            ball('Dial',EMBER,(0,1.198,.147),.043,6,4)


def leviathan():
    # Outside the windows the lamprey is only a fry. The adult, with a
    # station light for each eye, wraps both decks in the same rib cage.
    profile=[(1.438,.139,.444),(1.121,.872,.738),(.686,1.357,.992),
             (.091,1.607,1.317),(-.834,1.474,1.473),(-1.267,1.232,1.497),
             (-1.542,.514,1.375),(-1.596,.01,.712)]
    lathe('Scale','637a97',[(y,w,d,0,-1.081) for y,w,d in profile],41)
    for r,depth,thickness in ((1.254,.241,.214),(1.104,.363,.161),(.872,.123,.144),(.72,-.029,.191)):
        ring('Scale','5d4b68',(0,-.128,depth),(r*1.082,r),thickness,48,9)
    ball('Oil','110924',(0,-.155,.178),(1.223,1.207,.174),26,11)
    ring('Dial','4689c3',(0,-.128,.381),.691,.029,34,6)
    for j in range(41):
        with at((0,-.128,.39),(0,0,j*tau/41)):
            tip=rand(.237,.519)
            cable('Skin','bbdcf3',[(0,1.113,.127),(.064,.902,.216),(.127,tip,.113)],
                  [.078,.044,.004],6,smooth=2)
            cable('Skin','8297bd',[(.047,.751,0),(.083,.573,.09),(.102,.364,.049)],[.042,.019,.003],5)
    for s in BOTH:
        for j in range(3):
            p=V((s*(1.452-.12*j),.487+.261*j,-.297))
            w=.348-j*.08
            ball('Oil',INK,p,(w*1.227,w*1.337,w),14,7)
            with at(p,(0,.137*s,.047*s),w):
                grid('Pupil',WHITE,(21,8),lambda u,v:(.877*v*cos(tau*u),
                     .919*v*sin(tau*u),1.266-.641*v*v),
                     lambda u,v:(.75+.243*v*cos(tau*u),.75-.244*v*sin(tau*u)),True)
                ring('Scale','9887ab',(0,0,.61),(.868,.918),.053,19,6)
        for j in range(8):
            start=(s*1.479,.141-.146*j,-.527)
            cable('Scale','475176',[start,(s*2.881,.62-j*.262,-1.281),
                    (s*3.174,.19-j*.181,-2.261),(s*3.462,-.617,-4.721)],
                  [.21,.126,.076,.007],7,smooth=3)
        for j in range(5):
            tip=V((s*rand(1.2,2.781),rand(-1.86,-.441),rand(1.723,2.715)))
            cable('Scale','9fb1b5',[(s*(.773+.141*j),-.971,.477),(s*1.474,-1.791,1.22),tip],
                    [.038,.023,.004],6,smooth=4)
            ball('Dial',PEARL,tip,.073,7,5)
    cable('Scale','8397b6',[(0,1.132,-1.014),(.129,2.391,-.166),
           (.111,2.606,1.432),(0,1.44,1.783)],[.139,.066,.051,.022],9,smooth=5)
    ball('Lamp','97e1ff',(0,1.426,1.783),(.137,.227,.141),16,9)
    for j in range(8):
        z=-1.831-j*.626
        r=1.313-.117*j
        ring('Scale','8295b6',(0,-.157,z),r,.182,19,6)
        for s in BOTH:
            ball('Dial',PEARL,(s*r,.481,z),.104,7,4)


def shoal():
    # Axis +X. The tail and dorsal fins cut across the reflected lights.
    for i in range(9):
        with at((rand(-1.68,1.78),rand(-.721,.818),rand(-.881,.633)),(0,rand(-.45,.4),rand(-.154,.145)),rand(.54,1.18)):
            ball('Steel','7299b3',O,(.363,.121,.074),7,4)
            grid('Steel','d4c5cf',(2,2),lambda u,v: (-.238-.237*u,(v-.5)*u*.324,.041*u*u))
            for s in BOTH:
                ball('Dial',PEARL,(.236,.031,s*.051),.02,5,3)


MODELS = {'sling':chain, 'crane_hand':crane, 'palanquin':sedan, 'guests':congregation,
          'leviathan':leviathan, 'shoal':shoal}

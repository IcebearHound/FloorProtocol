"""The conductor who takes passengers in place of their tickets."""
from fittings import *
from patients import bump

SERGE, TRIM, CUFF = '32605a', 'f5bb5f', '173035'
SICK = 'b6af8c'


def cap():
    # The visor is the only uninterrupted glossy plane on the figure.
    with at((0,.196,-.055),(.047,.051,-.039)):
        lathe('Shirt',SERGE,[(.163,.008,.008),(.162,.139,.157),(.147,.184,.194),
                             (.124,.197,.215),(.093,.173,.169),(.06,.143,.14),
                             (-.014,.149,.152),(-.021,.038,.031)],38,
              pleat=lambda a,v:(.004*sin(a*13)*v,.024*cos(a)*sin(v*pi),.003*sin(a*17)))
        lathe('Oil',CUFF,[(.055,.152,.158),(.014,.151,.16),(-.006,.153,.161)],34)
        for y in (.051,-.004):
            with at((0,y,0),(Q,0,0)):
                ring('Brass',TRIM,O,(.152,.16),.0036,34)
        def peak(u,v):
            a=(u-.5)*2.82
            return (.157*sin(a),.017-.047*v*cos(a)-.038*sin(a)**2,(.143+v*.107)*cos(a))
        grid('Oil',INK,(28,6),peak)
        cable('Brass',WHITE,[peak(i/28,1.) for i in range(29)],.004,5)
        cable('Brass',TRIM,[(.152*sin(i*.18),.018+.025*abs(i/8),.166*cos(i*.18))
                             for i in range(-8,9)],.0052,7)
        for s in BOTH:
            ball('Brass',WHITE,(s*.152,.043,.032),.009,8,5)
            for i in range(3):
                with at((s*.051,.114+.011*i,.208),(.18,s*.237,s*.27)):
                    press('Brass',TRIM,O,(.063-.009*i,.006,.007),.002)
        with at((0,.126,.216),(-.183,0,0)):
            flange(O,.036,TRIM,7,'Brass')
            rod('Oil',RED,(0,0,.004),(0,0,.007),.023,14,True)
            for i in range(4):
                with at(rot=(0,0,i*Q)):
                    box('Brass',IVORY,(0,.009,.009),(.003,.016,.003))
            ball('Lamp','f2763f',(0,0,.011),.004,8,4)


def inspector_head():
    # Eyes, cheeks, lip and pinpricks match the transfer's actual landmarks.
    # The lower half is nearly cylindrical: it rotates under the visor.
    def form(u,v):
        a=(u-.5)*2.957
        b=abs(sin(a))
        w=.133+.012*bump(v-.326,.14)-.019*bump(v-.725,.21)-.078*bump(v-1.024,.121)
        z=.141*cos(a)-.048-.031*bump(v-1.,.096)
        z+=.022*bump(v-.134,.05)*bump(b-.56,.402)
        z-=.023*bump(v-.236,.066)*bump(b-.494,.224)
        z+=.038*bump(v-.536,.086)*bump(b,.171)+.028*bump(b,.096)*bump(v-.369,.214)
        z+=.024*bump(b-.688,.17)*bump(v-.367,.14)-.019*bump(b-.68,.19)*bump(v-.632,.151)
        z-=.018*bump(v-.744,.023)*(1.-b**5)
        z+=.011*bump(abs(v-.744)-.043,.021)*bump(b,.64)
        return (w*sin(a),.192-.398*v,z)
    def transfer(u,v):
        return (.251+.245*sin((u-.5)*2.957),.004+.992*v)
    grid('Stamp',WHITE,(48,51),form,transfer)
    ball('Skin','6c6358',(0,.038,-.103),(.137,.204,.112),21,16)
    for s in BOTH:
        edge=(s+1)*.5
        def turn(u,v):
            x,y,z=form(edge,v)
            return (x*(1.-.76*u),y+.043*u,z-.111*u)
        grid('Skin','8c8067',(5,21),turn,reverse=s<0)
        ball('Skin',SICK,(s*.135,-.012,-.047),(.019,.061,.029))
        eye=V(form(.5+s*.177,.233))
        ball('Lamp','d7faff',eye+Z*.002,.0043,9,6)
        ring('Oil','141119',eye+Z*.001,.008,.0017,11)
        # Ends of the punched ticket stick out of the tear in the cheek.
        with at(form(.5+s*.304,.741),(.031,s*.964,s*-.311)):
            with at((.008*s,-.019,.006),(.219,0,0)):
                panel('Paper','b79063',O,(.042,.036))
                for i in range(4):
                    ball('Oil',INK,(s*.017,-.014+i*.009,.001),.0023,6,4)
        for i in range(7):
            x=s*rand(.127,.148)
            cable('Hair','211d1a',[(x,.171,-.053),(x+s*.011,.092,rand(-.122,-.073)),
                          (x+s*.008,-.068,-.102),(x-s*.018,rand(-.306,-.181),rand(-.123,-.06))],
                  [.008,.007,.004,.0004],5,smooth=2)
    cap()


def stub(p,angle,length):
    with at(p,(.189,-.128,angle)):
        grid('Paper',pick([IVORY,'bc976a','d5b885']),(5,10),
             lambda u,v:(.066*(u-.5),-length*v,.026*sin(v*4.3)+.01*cos(7*u)*v))
        for i in range(5):
            box('Oil',INK,(-.028,-i*length*.172-.011,.026*sin((i*.172+.07)*4.3)+.004),(.006,.008,.003))
        for i in range(3):
            panel('Paper',RED if i==0 else INK,(0,-.026-.012*i,.031),(.042-.005*i,.006 if not i else .002))


def inspector():
    # Boots move underneath a long, ragged bell coat. Tailored panels,
    # buttons, a ticket-punch chain and dangling counterfoils break the hem.
    for s in BOTH:
        x=.123*s
        with at((x,0,s*.155),(0,s*.23,0)):
            cable('Shirt',CUFF,[(0,.894,0),(-.011*s,.692,-.054),(.03*s,.424,.074),
                                (0,.241,0),(0,.189,.012)],[.122,.108,.079,.062,.076],12,smooth=2)
            lathe('Oil',INK,[(.337,.069,.081),(.316,.078,.084),(.282,.069,.073),(.082,.072,.089)],13)
            ball('Oil','272428',(0,.092,.073),(.081,.069,.171),14,8)
            ball('Rubber',INK,(0,.046,.074),(.088,.042,.175),14,7)
    def crease(a,v):
        fold=(.003+.023*v**3)*sin(12*a-1.45*v)+.005*sin(7*a+v)
        return (fold,.118*v**6*sin(a*4+.426)+.038*v**7*sin(a*12),fold)
    lathe('Shirt',SERGE,[(1.549,.122,.122,0,.145),(1.512,.252,.156,0,.091),
              (1.446,.279,.151,0,.072),(1.336,.226,.151,0,.049),
              (1.18,.179,.129,0,.018),(1.107,.164,.115),(1.02,.157,.143),
              (.921,.208,.141),(.776,.226,.161),(.5,.241,.18),(.364,.311,.19)],58,pleat=crease)
    lathe('Oil',CUFF,[(1.158,.179,.144),(1.07,.178,.141)],26)
    press('Brass',WHITE,(0,1.103,.144),(.114,.077,.02),.009)
    box('Oil',INK,(0,1.103,.155),(.086,.052,.012))
    cable('Skin','978571',[(0,1.409,.076),(0,1.49,.154),(0,1.62,.173)],[.112,.088,.071],14)
    with at((0,1.542,.116),(.423,0,0)):
        lathe('Shirt',CUFF,[(.029,.121,.104),(-.016,.137,.12),(-.107,.158,.113)],24)
    for s in BOTH:
        for i in range(4):
            x=s*(.096-.014*i)
            y=1.418-i*.072
            z=.217-.019*i
            ball('Brass',TRIM,(x,y,z),(.013,.013,.009),10,6)
            ball('Oil',INK,(x,y,z+.009),.0031,7,4)
        with at((s*.121,1.418,.205),(.243,.297*s,-s*.6)):
            press('Shirt',CUFF,O,(.072,.241,.032),.012)
            box('Brass',TRIM,(s*.029,0,.021),(.006,.209,.006))
        with at((s*.237,1.521,.092),(-.073,s*.266,-s*.16)):
            press('Oil',CUFF,O,(.174,.037,.181),.017)
            for i in range(3):
                box('Brass',TRIM,(s*(.012+.019*i),.021,0),(.011,.009,.174))
    cable('Brass',TRIM,[(.174,1.405,.168),(.257,1.272,.149),(.199,1.187,.172),
                         (.034,1.226,.227)],[.006,.004,.005,.004],6,smooth=5)
    with at((-.189,.957,.156),(.004,-.319,.077)):
        press('Suitcase','503c2a',O,(.267,.246,.138),.031)
        press('Oil','32251f',(0,.053,.076),(.269,.134,.027),.026)
        studs((0,.052,.091),(.224,.072))
        flange((0,.011,.093),.033,TRIM,5,'Brass')
    for i in range(7):
        stub((.028+i*.019,.924-rand(0,.043),.164),rand(-.63,.84),rand(.131,.286))
    for s in BOTH:
        for i in range(8):
            x=rand(.07,.26)*s
            cable('Hair',pick(['393d29','201a15']),[(x,.657,.058),(x,.443,.101),
                    (x+.047,.227,.149),(x+.074,.034,.113+rand(-.16,.111))],[.013,.008,.007,.001],5,smooth=2)


def grasp():
    # Anatomical ridges run over the wrist into five separately hooked
    # digits. Black nail plates sit on the knuckles, not in open tubes.
    shade='a9957d'
    lathe('Skin',SICK,[(.067,.039,.031),(.022,.042,.036),(-.026,.063,.041),
          (-.081,.079,.036),(-.112,.08,.033),(-.143,.067,.023),(-.152,.011,.006)],24)
    for i in range(4):
        x=(i-1.5)*.038
        splay=(i-1.373)*.046
        reach=(.237,.273,.239,.179)[i]
        bend=(.07,.084,.054,.047)[i]
        q=rand(-.032,.01)
        a=V((x,-.109,.008))
        b=V((x+splay*.643,-.124-reach*.375,.016+q))
        c=V((x+splay,-.124-reach*.654,bend*.896+q))
        d=V((x+splay*.853,-.124-reach*.772,bend*1.87+q))
        bones=[a,a.lerp(b,.41),b,b.lerp(c,.42),c,d]
        cable('Skin',lambda u,v:tint(shade,1.-.812*v*v),bones,
              [.024,.016,.018,.013,.014,.009],12,smooth=3,caps=True)
        for k,pt in enumerate([a,b,c,d]):
            size=[.021,.018,.014,.011][k]
            ball('Skin',tint(shade,1-.235*k),pt,(size,size*1.13,size*.969),11,7)
        cable('Skin','93836a',[(x*.34,.039,.032),(x*.49,-.032,.038),
                 (x*.88,-.073,.024),a+Z*.019],[.004,.006,.0037,.004],6,smooth=2)
        # Recessed, hooked nail and the half-moon where the enamel lifts.
        nail=d+V((-.003,.024,.022))
        tip=d+V((-.007,.059,.026))
        cable('Oil','3d201b',[c.lerp(d,.769)-Y*.009,d-Y*.006,nail,tip],
                [.011,.011,.007,.0008],11,smooth=3,oval=.61,caps=True)
        cable('Brass','856443',[d-Y*.014,nail,tip],[.0016,.0017,.0006],5,smooth=2)
        for shift in (-.006,.002,.009):
            cable('Skin','54493c',[b+V((.012,shift,.011)),b+V((0,shift-.002,.019)),
                                   b+V((-.012,shift,.011))],.0015,5)
    thumb=[(-.031,-.034,.007),(-.079,-.063,.009),(-.132,-.116,.06),(-.134,-.157,.103)]
    cable('Skin',shade,thumb,[.037,.024,.021,.011],11,smooth=3,caps=True)
    ball('Skin',shade,thumb[1],(.026,.032,.027),12,8)
    cable('Oil','3d201b',[(-.139,-.131,.079),(-.141,-.161,.106),(-.12,-.17,.138)],
          [.009,.011,.001],10,smooth=3,caps=True)
    for s in BOTH:
        cable('Skin','73645b',[(.013*s,.026,.034),(.023*s,-.028,.04),
                      (.036*s,-.061,.032),(.057*s,-.071,.027)],[.003,.002,.003,.0001],5,smooth=2)


def inspector_arm():
    cable('Shirt',SERGE,[(0,.002,0),(.067,.0,.062),(.141,-.142,.22),
           (.164,-.146,.368),(.152,-.133,.39),(.153,-.147,.413),
           (.115,-.086,.494),(.092,-.028,.591),(.081,.063,.702)],
          [.093,.107,.087,.067,.076,.071,.085,.069,.059],16,smooth=2,caps=True)
    with at((.081,.061,.694),(-.678,0,0)):
        rod('Oil',CUFF,(0,0,-.071),(0,0,.033),.071,15,True)
        for z in (-.053,-.022):
            rod('Brass',TRIM,(0,0,z),(0,0,z+.009),.073,16)
        rod('Linen',IVORY,(0,0,.026),(0,0,.079),.058,15,True)
    with at((.075,.106,.747),(-1.73,.052,1.47),1.061):
        grasp()


MODELS={'collector':inspector,'visor':inspector_head,'collector_arm':inspector_arm}

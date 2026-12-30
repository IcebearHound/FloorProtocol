"""Interior section: finished planes are built on each side of the SAME structural wall."""
from math import pi, ceil, sqrt, exp, floor, sin, cos
from shop import at, box, grid, line, panel, paving, press, rod, ring, lathe, tint, dye, stock, Q, BOTH, O
from drawing import H, RISE, SPIRALS, LIFTS, portions, merged, wall_frame, PNEUMATIC
from plates import sign, NAMES

# Skirt, base course, upper plaster, rail, floor transfer, floor base.
FACES = {
    'court': ('37272a','b68370','fffdf5','ba8747','Terrazzo','fffdf8'),
    'records': ('302932','a4a2a2','f5e6d0','683339','Linoleum','c4a78c'),
    'office': ('2d3241','b2bdc9','fff9f0','34415c','Linoleum','b2bdc8'),
    'guard': ('2d3037','9096a6','ebded8','702d2e','Terrazzo','cbc8c0'),
    'lock': ('151e2d','aab4bc','eceef4','475461','Steel','878e9b'),
    'stair': ('353742','bab3a8','ede4d1','8e3724','Terrazzo','cac5bc'),
    'tile': ('384860','e5ecf2','ffffff','43649b','Linoleum','c2ccd4'),
    'clinic': ('334f76','dddde6','fcfbff','537cac','Linoleum','eef5ff'),
    'scrub': ('263958','bdcddf','eff4ff','3a6694','Linoleum','c0d3eb'),
    'isolation': ('55302d','e2dbd1','f4f2e6','994534','Linoleum','ddc9b5'),
    'iron': ('2c3038','6b7580','f5ece2','e69416','Shuttered','b3b5be'),
    'water': ('1f2f41','7992ad','e4e9ec','233f67','Shuttered','b8c6d4'),
    'board': ('272831','848b98','f5dfc7','aa6422','Linoleum','c9beac'),
    'vault': ('302422','885a47','d5b9a0','996235','Terrazzo','ada49b'),
    'inn': ('503733','eadfc6','f8efd9','37516f','Veneer','c9c0b6'),
    'station': ('373744','cacedb','fff9e8','c46124','Terrazzo','f5efe8'),
}
INDUSTRIAL = ('iron','water')
MEDICAL = ('clinic','scrub','isolation')


def floor_uv(kind,w,d,x=0.,z=0.):
    scale={'Terrazzo':1.48,'Veneer':1.72,'Linoleum':1.52,'Shuttered':3.4,'Fibre':1.6}.get(kind,2.4)
    return (x/scale,z/scale,(x+w)/scale,(z+d)/scale)


def shade(color,w,d,shadow=.39,density=2.6):
    c=dye(color)
    def fn(u,v):
        edge=min(min(u,1-u)*w,min(v,1-v)*d)
        scale=1.-shadow*exp(-edge*density)
        return tuple(k*scale for k in c)
    return fn


def strip(m,c,x,z,w,d,h=.003):
    if min(w,d) > .0005:
        paving(m,c,(x,h,z),(w,d))


def halo(m,col,w,d,inset,width,h):
    for s in BOTH:
        strip(m,col,0,s*(d/2-inset),w-2*inset+width,width,h)
        strip(m,col,s*(w/2-inset),0,width,d-2*inset-width,h)


def planar(u,v,w,d,y):
    return ((u-.5)*w,y,(v-.5)*d)


def plane(dwg,r,kind):
    skirt,base,upper,trim,m,c=FACES[kind]
    w,d=r.w,r.d
    steps=ceil(w*1.67),ceil(d*1.67)
    paving(m,shade(c,w,d,.47),O,(w,d),floor_uv(m,w,d,r.l,r.t),steps)
    dwg.solid((0,-.139,0),(w,.278,d),'slab')
    industrial=kind in INDUSTRIAL
    ck='Shuttered' if industrial or kind=='vault' else 'Fibre'
    top='929498' if industrial else ('bbaea1' if kind=='vault' else 'fff9f1')
    grid(ck,shade(top,w,d,.52),steps,lambda u,v:planar(u,v,w,d,H),floor_uv(ck,w,d,r.l,r.t),reverse=True)
    dwg.solid((0,H+.085,0),(w,.17,d),'soffit')
    if not industrial and kind!='vault':
        for axis,length,width in ((0,w,d),(Q,d,w)):
            with at(O,(0,axis,0)):
                n=round(length/(1.2 if kind not in MEDICAL else .9))
                for j in range(1,n):
                    x=length*(j/n-.5)
                    grid('Alloy','73767c',(1,1),lambda u,v:(x+(u-.5)*.018,H-.007,(v-.5)*width),reverse=True)
    if kind=='court':
        # Inlaid brass and dark stone follow the waiting area, not a decal across door tracks.
        if min(w,d)>=5:
            halo('Terrazzo','5a433d',w,d,.432,.199,.003)
            halo('Brass','bd9d65',w,d,.541,.014,.004)
            halo('Brass','cbb58e',w,d,.655,.009,.004)
        for rot,length,width in ((0,w,d),(Q,d,w)):
            with at(O,(0,rot,0)):
                for i in range(1,round(length/1.5)):
                    strip('Alloy','94897c',i*1.5-length/2,0,.007,width,.0018)
    elif kind=='vault':
        halo('Terrazzo','54291d',w,d,.37,.156,.003)
        halo('Brass','6b4533',w,d,.473,.019,.004)
        for i in range(1,ceil(w/1.5)):
            strip('Rubber','544540',i*1.5-w/2,0,.008,d,.0018)
    elif kind in MEDICAL or kind in ('inn','station','office','guard'):
        halo(m,tint(trim,1.17),w,d,.213,.142,.0025)
        if min(w,d)>4: halo(m,tint(trim,1.28),w,d,.347,.019,.0026)
    elif industrial:
        halo('Alloy','27282c',w,d,.263,.156,.003)
        if r.w>6 or r.d>6:
            halo('Powder',trim if kind!='water' else 'f0bc52',w,d,.388,.045,.004)
    elif kind=='tile':
        for yaw,length,width in ((0,w,d),(Q,d,w)):
            with at(O,(0,yaw,0)):
                for j in range(1,ceil(length/.456)):
                    strip('Alloy','787c82',length*(j/ceil(length/.456)-.5),0,.007,width)


def band(m,c,w,y,h,z=.117):
    panel(m,c,(0,y,z),(w,h))


def dado(dwg,kind,w,height=H,y0=0):
    """Finished face, origin on the structural centreline, +Z inward."""
    sk,b,c,t,_,_=FACES[kind]
    def stripe(m,col,lo,hi,z=.105):
        a=max(y0,lo); e=min(height,hi)
        if e-a<=.001:return
        steps=(max(2,ceil(w*1.27)),max(2,ceil((e-a)*1.68)))
        scale=1.59 if m=='Veneer' else 3.32 if m=='Shuttered' else 2.78
        uv=(0.,0.,w/scale,(e-a)/scale)
        panel(m,shade(col,w,e-a,.29,4.1),(0,(e+a)*.5,z),(w,e-a),uv,steps)
    if kind in INDUSTRIAL or kind=='vault':
        stripe('Shuttered',c,1.25,H)
        stripe('Emulsion',b,0,1.25)
    else:
        stripe('Emulsion',c,1.17,H)
        mat='Veneer' if kind=='court' else 'Powder' if kind in ('lock','tile') else 'Emulsion'
        stripe(mat,b,0,1.17)
    if y0>1.4:
        band('Alloy',sk,w,y0+.03,.06,.111)
        return
    band('Alloy',sk,w,.088,.176)
    band('Steel','969397',w,.174,.014,.122)
    if kind in MEDICAL or kind=='station':
        # Rubber cart rail and the rounded wall return below the grip.
        band('Alloy','79818b',w,.829,.194)
        box('Powder',t,(0,.852,.151),(w,.125,.086))
        band('Alloy','e1e1db',w,.883,.015,.197)
        band('Powder',t,w,1.172,.028)
    elif kind in INDUSTRIAL:
        band('Powder',t,w,1.255,.126)
        band('Alloy','414249',w,1.344,.022)
    elif kind=='tile':
        for i in range(1,6):band('Alloy','a9a9a9',w,.211*i,.006)
        for i in range(1,ceil(w/.315)):
            panel('Alloy','a9a9a9',(-w*.5+i*.315,.679,.108),(.006,.977))
        band('Powder',t,w,1.154,.073)
    else:
        box('Alloy',sk,(0,1.15,.134),(w,.112,.061))
        band('Brass' if kind in ('court','vault','inn') else 'Powder',t,w,1.155,.031,.169)
        if kind in ('court','vault','inn','lock'):
            for j in range(1,round(w/1.18)):
                panel('Alloy',sk,(-w/2+j*1.18,.641,.113),(.012,.917))
    if kind in ('court','vault','inn','office'):
        box('Veneer' if kind!='office' else 'Alloy',sk,(0,H-.064,.138),(w,.139,.069))
        band('Brass',t,w,H-.126,.013,.175)


def structural(dwg,key,lo,hi):
    # Single closed volume for both sides. Side panels seal all wall ends and service gaps.
    width=hi-lo
    with wall_frame(key,lo,hi,0 if key[0]=='h' else Q):
        box('Alloy','4d4e55',(0,H/2,0),(width,H,.195))
        dwg.solid((0,H/2,0),(width,H,.214),'wall')


def fronts(dwg,r,kind):
    for key,lo,hi,yaw in r.sides():
        for a,b in portions(lo,hi,dwg.breaks[key]):
            with wall_frame(key,a,b,yaw): dado(dwg,kind,b-a)
    if r.title in LIFTS or r.title in SPIRALS or r.title=='沉降观测梯': return
    with at((r.x,0,r.z)): plane(dwg,r,kind)


def lintel(dwg,w,cut,tone='435363'):
    box('Alloy',tone,(0,(H+cut)/2,0),(w,H-cut,.207))
    dwg.solid((0,(H+cut)/2,0),(w,H-cut,.217),'beam')


def etch(level,x,y,z,width,height):
    pieces=[(.012,.246),(.267,.486),(.507,.742),(.753,.996)]
    a,b=pieces[level]
    panel('Etch','ffffff',(x,y,z),(width,height),(.005,a,.995,b))


def pane(width,lo,top,style,frame='333c49',divisions=1,finish='Glass'):
    mid=(lo+top)*.5
    if top<=lo: return
    for i in range(divisions):
        w=width/divisions; x=-width/2+w*(i+.5)
        panel(finish,'fffefe',(x,mid,0),(w,top-lo))
        if style>=0:
            h=min(w*.24,.285)
            etch(style,x,min(top-.18,lo+.235),.005,w-.046,h)
        if i:
            box('Alloy',frame,(x-w*.5,mid,0),(.048,top-lo,.083))
            for s in BOTH:panel('Steel','798894',(x-w*.5,mid,s*.045),(.014,top-lo))
    for y in (lo,top):box('Alloy',frame,(0,y,0),(width,.054,.156))
    for s in BOTH:box('Alloy',frame,(s*(width/2-.027),mid,0),(.058,top-lo,.161))


def window(dwg,g):
    w=g.w
    pair=dwg.names(g)
    frame={'B1':'1b2d47','B2':'546781','B3':'3f4447','B4':'442521','P':'514645'}[dwg.code]
    lo=.91; top=2.69
    with at(g.pos,(0,g.yaw,0)):
        if set(pair)=={'C 梯','D 梯'}:
            # One continuous fire screen through the slab. The spandrel in a
            # conventional pair of storey windows hides the ENTIRE half-landing.
            if dwg.depth==3:return
            assert dwg.depth==2
            lintel(dwg,w,2.977,frame)
            box('Alloy',frame,(0,-RISE+.21,0),(w,.42,.216))
            for lo,hi in [(-RISE+.42,-1.611),(-1.59,.687),(.705,2.977)]:
                pane(w,lo,hi,1,frame,3)
            dwg.solid((0,(2.977-RISE)*.5,0),(w,2.977+RISE,.211),'glass')
            return
        if '后厨' in pair: return  # Independent pass with recess for the soup rail.
        if g.kind=='wicket':
            wicket(dwg,g,frame)
            return
        if '入闸' in pair or '出闸' in pair:
            lo=.399; top=2.979
        elif set(pair)&SPIRALS: lo=.18;top=3.06
        elif '护理站' in pair:lo=.94
        elif '废弃风道' in pair:lo=1.215;top=2.83
        lintel(dwg,w,top,frame)
        box('Alloy',frame,(0,lo*.5,0),(w,lo,.184))
        for s in BOTH:
            with at(O,(0,pi if s<0 else 0,0)):
                panel('Powder','a7acb1' if dwg.code!='B4' else '6b4731',(0,lo*.55,.095),(w-.114,lo*.65))
                for x in range(1,round(w/1.5)):
                    panel('Alloy',frame,(-w/2+x*1.5,lo*.5,.099),(.042,lo))
                box('Steel','a2a5ad',(0,lo-.014,.108),(w,.07,.147))
        count=max(1,round(w/1.82))
        pane(w,lo,top,1 if dwg.code=='B2' else 2,frame,count,
             'AtrBreath' if dwg.code=='B1' and '入闸' in pair and g.x==40 else 'Glass')
        box('Alloy',frame,(0,top-.292,0),(w,.05,.09))
        dwg.solid((0,top*.5,0),(w,top,.211),'glass')


def wicket(dwg,g,frame):
    """A pierced security fascia, brass speaking grille and steel transfer slot.
    The camera can see through the glazing; character collision never stops at a half wall.
    """
    w=g.w
    old=dwg.code=='B4'
    mid=g.axis=='v'
    top=2.49 if old else 2.565
    _,front=dwg.names(g)
    inside=dwg.rooms[g.a].title
    brass='b98b53' if dwg.code in ('B1','B4') else 'a5aab1'
    shell='Veneer' if dwg.code in ('B1','B4','P') else 'Powder'
    steel='604839' if old else '838a92'
    if inside=='回执库':
        lintel(dwg,w,2.853,frame)
        dwg.piece('check_return',O,scale=(w/4.578,1.,1.),label='counterfoil')
        dwg.solid((0,.524,.079),(w,1.048,1.052),'desk')
        dwg.solid((0,1.954,-.093),(w,1.833,.21),'glass')
        dwg.flag('receipts',O,scale_xz=w/4.578)
        for i,side in enumerate(BOTH):
            x=.724*side*w/4.578
            dwg.piece('check_button',(x,1.279,.36),scale=(w/4.578,1.,1.),label='button_'+str(i))
            dwg.piece('check_receipt',(x,1.299,.238),scale=(w/4.578,1.48,1.),label='bottom_'+str(i))
            key=['stub_withdraw','stub_sign'][i]
            text=['抽回底联 · 注销重号','替他签收 · 留下两份登记'][i]
            dwg.target(key,(x,1.322,.467),(.749,.546,.369),text+' · 按住 E',reach=2.18)
        dwg.lamp((0,2.113,.473),'ffd38e',.812,2.849,'work')
        return
    lintel(dwg,w,top,frame)
    box('Alloy',frame,(0,.494,0),(w,.988,.57))
    panel(shell,'97766b' if old else 'd0b4a4' if shell=='Veneer' else 'abb7c9',(0,.478,.29),(w-.13,.733))
    for y in [.143,.855]:band('Brass',brass,w-.17,y,.015,.299)
    for side in BOTH:
        x=side*(w/2-.135)
        box('Alloy',frame,(x,.489,.303),(.131,.96,.06))
        panel('Brass',brass,(x,.499,.337),(.023,.87))
    box('Terrazzo','82776b' if not mid else 'f8feff',(0,.982,0),(w+.018,.083,.906))
    band('Steel',brass,w,1.,.013,.455)
    # Aluminium sash with a handover opening and two continuous side lights.
    gap=min(.93,w*.49)
    side_w=(w-gap)*.5
    for s in BOTH:
        with at((s*(gap+side_w)/2,0,0)):
            pane(side_w,1.048,top,3 if old else 0,frame)
    pane(gap,1.33,top,-1,frame)
    box('Alloy',frame,(0,2.188,0),(w,.072,.155))
    for s in BOTH:box('Alloy',frame,(s*(gap/2+.018),1.177,0),(.063,.316,.096))
    box('Steel',steel,(0,1.037,.029),(gap,.025,.709))
    box('Rubber','181c24',(0,1.054,.016),(gap-.065,.011,.39))
    rod('Brass',brass,(0,1.64,-.024),(0,1.64,.065),.141,24,True)
    rod('Alloy','282329',(0,1.64,.063),(0,1.64,.072),.119,24,True)
    for i in range(-3,4):
        length=2*sqrt(.012-.000676*i*i)
        panel('Brass',brass,(0,1.64+i*.026,.074),(length,.011))
    if inside in NAMES:
        sign(inside,(0,2.949 if old else 2.837,.112),width=min(w-.16,2.24 if not old else 1.86),deep=True)
    for s in BOTH:
        panel('Steel','aeaeb0',(s*(w/2-.095),2.815,.109),(.022,.458))
    # The single collision layer and the interactive trays are on different sides.
    dwg.solid((0,.502,0),(w,1.004,.894),'desk')
    dwg.solid((0,(1.33+top)*.5,0),(w,top-1.33,.092),'glass')
    dwg.lamp((0,2.382,.376),'ffd69b' if old else 'ffebcc',.56,2.3,'work')

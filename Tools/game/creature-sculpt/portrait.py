"""Portraits cast from a single adult animation mesh. Socket stitches and
the lip aperture follow the actual sculpt, not a flat projection of a face.
"""
import numpy as np
from math import sin,cos,pi
from mathutils.bvhtree import BVHTree
from clay import (Clay, X,Y,Z, SKIN,LIP,HORN,PITH,THREAD,HAIR,EYE,GLINT,SACK,GOLD,TAPE,CORD,
                  unit,step,mix,shade,tint,blot,occlusion,compact,grid,spline)

# Closed lids and a borrowed eye; unlocked maxilla; the wedding procession.
# The socket is in millimetres in the space of the skull, not a separate decal.
MOUTH_EYE=np.array([0.,-79.,80.])
MUSSEL=[32,21,24]
WINE=[73,29,36]
PITCH=[23,20,25]


def spread(p,f,lip):
    # A hard planar threshold through the mouth also catches the folded upper
    # lip. Diffuse across adjacent faces instead; never through the gap.
    x,y,z=p.T
    weight=1.-step(225,236,y+.085*np.maximum(abs(x)-25,0.))
    rim=np.clip((230.93-y[lip])*.43+.5,0.,1.)
    weight[lip]=rim
    anchor=step(39.,22.,abs(x))*step(14.,8.,abs(y-231.))*step(98.,119.,z)
    src=f.ravel()
    dst=np.roll(f,-1,axis=1).ravel()
    count=np.maximum(1,np.bincount(src,minlength=len(p)))
    field=weight.copy()
    for _ in range(85):
        field=np.bincount(src,weights=field[dst],minlength=len(p))/count
        field=weight*(1.-.998*anchor)+.998*anchor*field
        field[lip]=rim
    field=mix(field[:,None],step(.21,.79,field)[:,None],anchor).ravel()
    return field*step(6.,85.,z)*step(85.,38.,abs(x))


def contour(faces,rim):
    # Follow the exposed edges in order, including the turns in the two
    # corners. Sorting by angle alone crosses the interior of the lip.
    sides=np.concatenate([faces[:,[i,(i+1)%3]] for i in range(3)])
    edges=sides[np.isin(sides,rim).all(1)]
    nxt={a:b for a,b in edges if [b,a] not in edges.tolist()}
    loop=[rim[0]]
    for _ in range(len(rim)-1): loop.append(nxt[loop[-1]])
    return np.asarray(loop[::-1])


def surface(p,f):
    tree=BVHTree.FromPolygons(p.tolist(),f.tolist(),all_triangles=True)
    def sample(x,y,offset=0.):
        point=tree.ray_cast((float(x),float(y),200.),(0.,0.,-1.),290.)[0]
        return [x,y,(point.z if point else 70.)+offset]
    return sample


def socket(q,at,r,blind=False,roll=0.,tone=(112,92,67),lacquer=False):
    # The cornea has its own dome. A second, deeply inset limbal ring keeps
    # the eye legible in the gap between the teeth. No image planes.
    m=92 if r>25 else 52
    angle=np.arange(m)*2*pi/m
    sections=np.r_[np.linspace(.002,.52,15),[.6,.74,.82,.94,1.21,1.51,1.89,2.35,2.91,3.139]]
    u,a=np.meshgrid(angle,sections)
    d=np.sin(a)
    spin=np.sin(17*u+3*np.sin(6*u))+np.sin(41*u+7*a)+np.cos(33*u-37*a)
    radius=.436 if r>25 else .379
    vein=np.maximum(0,np.cos(17*u-7*np.sin(a*6.+np.cos(u*9.))))**24
    red=np.array([114.,52.,49.])
    ivory=np.array([166.,158.,122.]) if r>25 else np.array([140.,142.,125.])
    c=mix(ivory,red,np.clip(.51*step(.41,.97,d)+.35*vein,0.,.9))
    colour=shade(tone,(.7+.19*spin+.32*np.cos(a*25.))*(.43+.57*step(.44,.321,d)))
    if blind:
        colour=mix(colour,[143.,155.,144.],.82)
    if lacquer:
        c=shade([26.,19.,23.],1.+.48*vein)
        colour=shade(tone,1.04+.24*spin+.41*np.cos(a*25.))
    c=mix(c,colour,step(radius+.017,radius-.027,d))
    c=mix(c,[16.,15.,19.],step(.28,.214,d)*(.54 if blind else 1.))
    c=shade(c,1.-.41*np.exp(-np.square((d-radius+.022)*43.)))
    g=np.stack([np.cos(u)*d,np.sin(u)*d,np.cos(a)+.055*step(.59,.04,d)],axis=2)
    h=np.array([[cos(roll),0,sin(roll)],[0,1,0],[-sin(roll),0,cos(roll)]])
    pos=g.reshape(-1,3)@h.T*r+at
    q.add(pos,grid(len(sections),m)[:,::-1],c.reshape(-1,3),EYE)
    for x,y,size in [(-.164,.186,.057),(-.087,.263,.018)]:
        q.oval(at+h@np.array([x,y,1.009])*r,r*np.array([size,size*.79,.021]),[240,229,206],GLINT,10,6)
    if r>25:
        for i in range(29):
            t=np.linspace(0.,1.,11)
            s=2.4*i+t*.14+.032*np.sin(t*7.+i*3.)+.019*np.cos(t*28.+i)
            b=.63+.19*np.cos(6.7*i)+.86*t
            path=np.column_stack([np.cos(s)*np.sin(b),np.sin(s)*np.sin(b),np.cos(b)])
            q.cord(path*(r+.02),.09+t*.63,[114,50,39],LIP,4)


def marble():
    q=Clay()
    socket(q,np.zeros(3),34.,tone=(154.,111.,58.))
    return q


def comb(q,sampler,skull,mode,seed):
    # Tapered hair clumps, three fine flyaways in every other bundle.
    # Roots spread out from one part over the crown. Loose ends trail in
    # the direction of gravity, including on the upside-down passenger.
    rng=np.random.default_rng(seed)
    inside=np.array([0.,74.,-12.])
    def scalp(x,y,z,offset):
        d=unit(np.array([x,y,z])-inside)
        hit=skull.ray_cast(inside,d,260.)[0]
        return np.asarray(hit)+d*offset
    for side in [-1.,1.]:
        # Slicked waves breaking up the parting and temple. Follow the
        # frontal bone, not an ellipsoid, even on the lowered brow.
        for i in range(24 if mode!='gasp' else 18):
            t=np.linspace(0.,1.,25)
            u=i/23.
            start=12.*side+8.+15.*np.sin(3.*u)
            end=rng.uniform(75.,97.)*side
            theta=t*2.08+rng.uniform(-.14,.08)
            x=start*np.cos(theta)+end*np.sin(theta)
            y=76.+(55.+38.*u)*np.cos(theta)+7.*np.sin(t*9.+i*.6)
            z=89.-u*200.-37.*t+5.*np.sin(t*11.+i*.5)
            lift=(6.+9.*u)*np.maximum(.0,np.sin(pi*t))**.57
            loc=np.array([scalp(a,b,c,d) for a,b,c,d in zip(x,y,z,lift)])
            size=np.maximum(.06,np.sin(t*3.14)**.38)*rng.uniform(3.18,6.28)
            q.cord(loc,size,[25.+i%7,21.+i%6,22.+i%7],HAIR,6,.69)
        for i in range(34):
            strand=i/33.
            fall=rng.uniform(65.,167.) if mode!='veil' else rng.uniform(186.,335.)
            if mode=='gasp': fall*=2.13
            end=-fall
            z=86.-199.*strand+rng.uniform(-6.,6.)
            w=rng.uniform(3.3,8.1)
            f=rng.uniform(-.3,.4)
            k=side*(.96-.24*strand)
            s=side*rng.uniform(79.,88.)*(1.-.34*strand)
            path=np.array([[side*7+8,167.-.0035*z*z,z*.61-15.],
                           [k*49.+6.,156.-17.*strand,z*.87-16.],
                           [s,117.,z-8.],[k*101.,65.,z+3.],[k*113.,5.+f*22.,z-6.],
                           [k*119.,end*.48-8.,z+rng.uniform(-12,10)],
                           [k*128.,end*.78,z+rng.uniform(-9,22)],
                           [k*(132.+f*77.),end,z+f*85.]])
            if i<4:
                path[-4:,0]*=rng.uniform(.74,.99)
                path[-4:,2]+=rng.uniform(8.,20.)
                path[1:4,2]+=10.
            if mode=="votive":
                # Plastered flat around the ear, then caught in a knot at
                # the nape. The loose tails have a second gravity pose for
                # the upside-down passenger and can fall over its forehead.
                path[4:]=np.array([[side*(100.-20.*strand),34.,-51.+z*.19],
                                   [side*79.,27.,-118.+z*.13],
                                   [side*39.,47.,-136.+z*.27],
                                   [side*6.+3.,10.+fall*.51,-124.+z*.24]])
            for j in range(1+(i%3==0)):
                t=np.linspace(0,1,19 if not j else 15)
                loc=spline(path,t)
                loc[:,2]+=j*(w+1.)+np.sin(t*28.+f*6.)*(1.+2.*t)
                loc[:,0]+=np.sin(t*19.+i*2.3)*(.5+1.6*t)
                size=(.79 if j else w)*np.maximum(.023,np.sin(.27+t*2.86)**.64)*(1.-.4*t)
                colour=np.array([37.,30.,32.])*rng.uniform(.61,1.33)
                q.cord(loc,size,shade(colour,1.-.29*t),HAIR,4 if j else 6,.53)
        if mode=="votive":
            for i in range(23):
                t=np.linspace(0.,1.,22)
                a=side*(93.+rng.uniform(-14.,9.))
                z=rng.uniform(25.,97.)
                turn=14.+.28*z
                end=rng.uniform(67.,137.)
                seed=np.array([a*.81,91.,z-21.])
                lock=[seed,[a,turn,z],[a*1.16,-19.,z-4.],[a*1.2,-end*.61,z-12.],
                      [a*1.28,-end,z+21.]]
                rev=[seed,[a,turn,z],[a*1.19,72.,z+14.],[a*1.28,end*.76,z+23.],
                     [a*1.3-42.,end+54.,z+37.]]
                p=spline(lock,t)
                d=spline(rev,t)-p
                d[:,1]=np.minimum(d[:,1],251.)
                p[:,0]+=rng.uniform(2.,6.)*np.sin(i+t*11.)
                p[:,2]+=3.*np.sin(i+t*17.)
                r=rng.uniform(.32,2.8)*(1.-.95*t**2)
                q.cord(p,r,[28+i%6,22,24],HAIR,5,.59,offset=d)
        # Several strands are stuck *to* the cheek, then leave the skin.
        for i in range(12 if mode=="gasp" else 7):
            x0=side*rng.uniform(17.,69.)
            y0=rng.uniform(105,130)
            drift=side*rng.uniform(-20,20)
            t=np.linspace(0,1,26)
            x=x0+drift*t+3.*np.cos(11.*t+i)
            y=y0-(152.+i*6)*t
            path=np.array([sampler(a,b,1.3) for a,b in zip(x,y)])
            path[-4:,2]=path[-5,2]+np.arange(4)*2.
            if i%2: path[:,2]+=1.9
            q.cord(path,(.55+.24*(i%3))*(1.-.76*t),[33,26,29],HAIR,4)


def sewing(q,sampler,side,rng):
    line=lambda x: 24.+(x-37.)*.084+2.1*np.sin((x-15.)*.077)
    count=6 if side<0 else 5
    for i in range(count):
        x=21.+i*34./(count-1)+rng.uniform(-1.4,1.4)
        a=x+rng.uniform(-2,3)
        b=x+rng.uniform(-4,6)
        y0=line(x)+rng.uniform(3.8,10.7)
        y1=line(x)-rng.uniform(4.3,10.1)
        t=np.linspace(0.,1.,12)
        pts=[]
        for u in t:
            pt=sampler(side*(a+(b-a)*u),y0+(y1-y0)*u,1.5)
            pt[2]+=2.9*np.sin(u*pi)-4.4*(2.*u-1.)**8
            pts.append(pt)
        q.cord(pts,1.15+.24*np.cos(19.*t),[38,20,24],THREAD,6)
        for xi,yi in [(a,y0),(b,y1)]:
            at=np.array(sampler(xi*side,yi))
            q.oval(at,[2.14,2.34,1.86],[82.,31.,34.],LIP,8,6)
        if i==1 or i==count-2:
            top=np.array(pts[1])
            q.cord(spline([top,top+[3.,5.,3.4],top+[2.,-3.,5.],top+[0.,-6.,9.],top+[3.,-14.,4.]],t),
                   .78*(1.-.4*t),[39.,27.,26.],THREAD,5)


def dentition(q,data,wide,feral=False):
    # Actual incisors, cuspids and molars. The roots and gingiva follow the
    # lower hinges; saliva bridges extend with both rows, never fixed to air.
    points,tri,groups=data['teeth']
    for part in np.unique(groups):
        if part in [31,157]: continue
        p,f,_=compact(points,tri[groups==part])
        lower=p[:,1].mean()<0.
        x,y,z=p.T
        d=abs(x)
        if wide:
            y*=1.14 if part in [93,155] else 1.+.17*sin(part*214.)
            base=np.array([0.,-71. if not lower else -68.,61. if not lower else 53.])
            if part not in [93,155]:
                if not lower: y-=2.1+2.4*np.sin(4.731*part)
                if feral:
                    pull=step(7.,y.min(),y) if not lower else step(-8.,y.max(),y)
                    tip=(y.max()-y)/(y.max()-y.min()) if not lower else (y-y.min())/(y.max()-y.min())
                    x[:]=x.mean()+(x-x.mean())*(1.-.97*tip**4)+2.1*pull*sin(part*5.)
                    y+=pull*(7.+4.*sin(part*7.2)+9.*(part in [160,174,166,180]))*(.68 if lower else -1.)
                    z+=pull*1.03
            p=p*np.array([1.218,1.037,1.09])+base
            move=np.array([3.,-57.,-14.]) if lower else np.array([0.,1.8,0.])
        else:
            p=p*[1.24,1.13,1.085]+[0.,-99. if lower else -56.,58.]
            move=np.zeros(3)
        if part>=158:
            fade=step(20.,-24.,z)
            c=shade([187.,172.,131.],(.76+.102*np.cos(part*1.56))*(1.-.62*fade))
            c=mix(c,[65.,34.,34.],step(3.,14.,-y if lower else y)*.78)
            c=shade(c,1.+tint(p,.123))
            mat=HORN
        else:
            c=shade([81.,30.,36.],.71+tint(p,.25))
            mat=LIP
        q.add(p,f,c,mat,move)
    if not wide: return
    for n in range(11):
        x=32.4*np.sin(8.13*n)
        t=np.linspace(0.,1.,12)
        at=np.column_stack([x+1.93*np.sin(n+t*3.),-68.-10.*t,87.-.017*x*x+1.6*np.sin(n*23.+t*2.)-8.*t])
        delta=mix([0.,1.8,0.],[3.,-57.,-14.],t)
        q.cord(at,.18+.59*(2.*t-1.)**4,[99.,67.,62.],CORD,5,offset=delta)
    q.oval([0.,-80.,51.],[23.,9.,18.],[68.,22.,27.],LIP,23,12,[3.,-48.,-16.])
    q.oval([-3.,-70.,35.],[4.,12.,5.],[58.,16.,21.],LIP,12,9)


def eyelid(q,s,at,bride,sampler):
    x,y,z=at
    for top in [1.,-1.]:
        t=np.linspace(-1.,1.,41)
        width=17.55
        xx=s*width*t
        yy=1.8*t+(10.03 if top>0 else -8.06)*np.maximum(0.,1.-t*t)**.72
        if bride: yy+=1.83*np.sin(t*2.3)+1.
        zz=np.sqrt(np.maximum(0.,18.88**2-xx*xx-yy*yy))
        edge=at+np.column_stack([xx,yy,zz])
        outside=np.array([sampler(a,b+top*9.,-.52) for a,b,c in edge])
        h=np.linspace(0.,1.,9)
        skin=mix(edge[None],outside[None],h[:,None])
        skin[:,:,2]+=np.sin(h[:,None]*pi)*2.84
        col=mix([133,65,59],[43.,27.,35.],step(.01,.43,h))
        q.add(skin,grid(len(h),len(t),False)[:,::int(s*top)],col.repeat(len(t),axis=0),SKIN)
        q.cord(edge,.56+np.maximum(0.,1.-t*t)**.45*.72,[85,36,37] if top<0 else [48,23,26],LIP,6)
        if top>0:
            for i in range(8,39,2):
                a=edge[i]
                k=np.linspace(0,1,5)
                q.cord(spline([a,a+[1.66*s,.6,1.9],a+[(3.+sin(i))*s,3.+cos(i*4),3.]],k),
                       .42-.37*k,[27,24,24],HAIR,4)


def phoenix(q):
    # Pearl drops, hammered wire and two sprays of kingfisher feathers.
    # Low enough to stay under the cloth until it is pulled away.
    brass=[158.,109.,47.]
    red=[138.,35.,26.]
    bone=[165.,152.,131.]
    for s in [-1.,1.]:
        t=np.linspace(0.,1.,28)
        a=np.array([s*88.,106.,48.])
        for i in range(6):
            d=np.array([s*cos(i*.42-.35),sin(i*.42-.35),0.])
            f=np.array([-s*d[1],s*d[0],.19])
            height=37.+15.*sin(i*.75)
            path=a+height*t[:,None]*d+np.sin(t[:,None]*pi)*f*5.3
            r=(.5+4.1*np.sin(t*pi)**.74)
            q.cord(path,r,[47,84,75] if i%3 else red,SACK,7,.56)
            q.cord(path+Z*1.72,.55,brass,GOLD,4)
            q.cord(path+r[:,None]*f,.72,brass,GOLD,4)
            q.cord(path-r[:,None]*f,.72,brass,GOLD,4)
            q.oval(path[-1],[2.44]*3,bone,HORN,9,6)
        for i in range(12):
            d=np.array([s*cos(i*pi/6.),sin(i*pi/6.),0.])
            q.oval(a+d*10.+Z*3.2,[4.9,5.1,4.],red if i%2 else brass,GOLD,10,7)
        q.oval(a+Z*6.2,[8.]*3,bone,HORN,12,9)
        for i in range(4):
            start=a+[s*(8.*i+4.),0.,6.4]
            path=spline([start,start+[s*20.,-41.,3.],start+[s*18.,-77.,11.],
                         start+[s*24.,-121.-i*18.,14.]],t)
            q.cord(path,.63,brass,GOLD,5)
            for n in range(1,28,2):
                q.oval(path[n],[1.94,2.06,2.27],red if n%3 else brass,GOLD,7,5)
            q.oval(path[-1],[3.27,4.73,3.43],bone,HORN,9,6)
        arc=np.linspace(0.,1.,43)
        trail=np.column_stack((s*92.*arc,90.-14.*np.sin(arc*3.27)+11.*arc**2,99.-44.*arc**2))
        q.cord(trail,1.2,brass,GOLD)
        for i in range(1,43,3):
            q.oval(trail[i],[2.66]*3,brass if i%2 else red,GOLD,8,6)
    q.oval([0.,86.,101.],[4.1,8.4,3.2],red,LIP)


def head(data,mode):
    q=Clay()
    commuter=mode=="commuter"
    switch=mode=="caller"
    p,faces,sets=data["crowd" if commuter else "bust"]
    inner=np.intersect1d(faces[sets==7],faces[sets!=7])
    # Stop at the collar seam; retain the whole jaw, including its underside.
    keep=(sets!=7)&(sets!=36)&(sets!=35)
    p,f,take=compact(p,faces[keep])
    rim=np.where(np.isin(take,inner))[0]
    w=spread(p,f,rim)
    x,y,z=p.T
    a=abs(x)
    signed=np.sign(x)
    sealed=mode=='votive'
    bride=mode=='veil'
    feral=mode=='gasp'
    ward=mode=='ward'
    porter=mode=='claim'
    rider=mode=='hooks'
    wide=not sealed
    rng=np.random.default_rng(411 if sealed else 173 if bride else 951)
    forward=step(56.,117.,z)
    eye=(y-308.7-.086*(a-33.))
    socket_mask=blot(a-34.,eye,26.,16.)*forward
    a_lip=blot(x,y-230.,34.,11.)*forward
    cheek=blot(a-49,y-265.,21.,22.)*forward
    hollow=blot(a-54.,y-234.,16.,24.)*forward
    crease=a-24.-np.clip((259.-y)*.42,0,33)
    fold=blot(crease,y-236.,3.41,24.)*forward
    frown=blot(a-31.,eye-24.+2.*signed,27.,6.)*forward
    mask=blot(a-28.,eye+11.,16.,6.)*forward
    nose=blot(x,y-268.,20.,11.)*forward
    nostril=blot(a-10.6,y-261.,5.9,4.6)*forward
    # Unequal cheekbones, torn smile, skin gathered into the sewn eye.
    u=x*(1.092 if bride else 1.192 if sealed else 1.17)
    u+=signed*(2.8*cheek-6.4*hollow)+x*(.22 if wide else .08)*a_lip
    u+=1.4*np.sin(.051*y)*forward+.17*tint(p)
    v=(y-286.)*(1.093 if bride else 1.13)
    v+=2.7*signed*cheek+(3.8 if bride else 1.7)*frown
    v+=(a/41.)**2*blot(a,y-230.,50,19.)*forward*(14. if wide else 5.)
    if sealed: v-=.856*eye*blot(a-33.,eye,26,13)*forward
    else: v+=.39*eye*blot(a-34.,eye,19,10)*forward
    depth=(z-45.)*(1.02 if bride else 1.05)
    depth+=6.4*cheek-12.6*hollow-3.8*fold+3.*frown+3.1*mask
    depth-=socket_mask*(9.7 if not bride else 6.3)+2.5*nostril+1.07*nose
    depth+=tint(p,.94)+1.01*np.sin(y*.281+x*.116)*hollow
    # Free the lip, then pull the lower jaw in an arc. Store the second
    # extreme as a vector, so eyelids and upper cheeks never scale with it.
    high=blot(x,y-231.,32.,15.)*forward*(1.-w)
    hinge=(.69+.31*step(61.,2.,a))*w
    delta=np.zeros_like(p)
    if sealed:
        v+=high*7.5-hinge*36.
        depth+=2.7*high-hinge*7.
        u+=x*.209*blot(x,y-230.,24.,21.)*forward
        delta[:,1]=-2.3*hinge
    else:
        v+=high*3.5-hinge*5.6
        depth+=high*2.6
        delta[:,0]=3.84*hinge+.29*x*blot(x,y-230.,37.,23.)*forward
        delta[:,1]=9.*high-71.*hinge
        delta[:,2]=-18.1*hinge+1.8*high
    # Lift the corners of the lower lip and drop the upper outer turns:
    # two moving arcs instead of a rectangular hole between parallel rows.
    corners=blot(a-24.7,y-231.,10.,19.)*forward
    centre=blot(x,y-230.,15.,14.)*forward
    rim_sign=w*2.-1.
    v+=(corners*(9.8 if sealed else 3.2)-2.3*centre)*rim_sign
    if not sealed:
        delta[:,1]+=(18.3*corners-4.*centre)*rim_sign
    if feral:
        thin=blot(a-42.,y-216.,24.,51.)*forward
        u-=10.*thin*signed
        depth-=hollow*7.
        depth+=2.8*blot(x,y-260.,11.,25.)*forward
        v-=6.*thin
    if bride:
        v+=4.5*corners+3.1*signed*cheek
        u*=.95
        depth-=4.*nose
    if ward:
        v-=13.*hinge+2.8*cheek
        depth-=8.2*hollow+3.6*socket_mask
        u-=5.8*hollow*signed
        delta[:,1]*=1.14
    if porter:
        u+=signed*(6.8*cheek+8.3*corners)
        v-=6.*nose
        depth+=5.3*frown-5.2*mask
        delta[:,0]+=5.*signed*corners
    if rider:
        v+=6.*frown*signed+9.*corners-8.*hinge
        depth+=3.*crease*fold
        u-=4.*signed*mask
    if switch:
        depth+=4.2*frown-6.*hollow-5.*nose
        v+=4.*cheek-7.6*hinge
        u-=signed*(5.1*mask+6.3*hollow+3.*corners)
        delta[:,0]*=.6
    skin=np.column_stack([u,v,depth])
    hairline=y-(383.-37.*(a/82.)**2+3.*np.sin(x*.13)+.18*x)-np.minimum(z-92.,0.)*.93
    complexion=[182,174,153] if sealed else [187,171,145] if bride else [139,154,143]
    if ward: complexion=[150,143,116]
    if porter: complexion=[103,85,65]
    if rider: complexion=[145,136,117]
    if switch: complexion=[185,174,149]
    if commuter: complexion=[146,146,123]
    c=shade(complexion,1.+tint(p,.083)+.035*np.cos(z*.1+y*.37))
    c=mix(c,[75,72,78],np.clip(.65*hollow+.39*fold+.33*frown+.15*mask,0.,.96))
    c=mix(c,[97,48,45],np.clip(.23*nose+.29*cheek+.58*mask+.74*nostril,0.,1.))
    c=mix(c,[30,20,27],np.minimum(1.,1.28*socket_mask+.48*mask))
    c=mix(c,[25,18,19],step(1.,0.,abs(eye)*.23)*socket_mask)
    c=mix(c,[107,21,25] if bride else [63,24,29],np.minimum(1.,1.36*a_lip+.14*fold))
    c=mix(c,[45,21,28],.68*corners)
    c=mix(c,[68,41,45],.18*forward*step(.34,.79,tint(p*1.38)))
    c=mix(c,[28,24,27],step(-8.,3.,hairline)*.99)
    # Dried tracks curve into the folds instead of cutting straight down.
    for n in range(4):
        line=abs(a-23.-n*7.5-2.1*np.sin(y*(.068+.009*n)+n)-.051*(y-302.))
        c=mix(c,[49,24,28] if n%2 else [45,39,41],.79*blot(line,y-288.,1.7+n*.41,24.+n*6.)*forward)
    if bride:
        c=mix(c,[134,36,29],.9*blot(x,y-354.,3.3,7.)*forward)
        c=mix(c,[92,29,36],.7*blot(a-42.,eye-10.,20.,6.6)*forward)
    if ward:
        c=mix(c,[62,50,51],np.clip(.71*a_lip+1.35*mask+.8*fold,0.,1.))
        cap=shade([131.,116.,89.],.93+.12*np.sin(.38*y+x*.11)+tint(p,.15))
        c=mix(c,cap,step(312.,333.,y))
    if porter: c=mix(c,[26,24,28],np.clip(.91*hollow+.65*mask+.84*a_lip,0.,1.))
    if switch:
        bruised=step(58.,121.,z)*step(89.,9.,a)
        dent=blot(x,eye,71.,15.)+blot(x,eye+6.,9.,62.)
        c=mix(c,[50,25,22],np.minimum(1.,bruised*dent*3.))
        c=mix(c,[45,29,27],np.minimum(1.,.88*hollow+.54*mask+.81*fold+.57*a_lip))
    # A contact shadow follows every fold and nostril even in flashlight.
    c=shade(c,occlusion(skin+.35*delta,f,29.))
    q.add(skin,f,c,SKIN,delta)
    sampler=surface(skin,f)
    # Seal the back and walls of the aperture in both poses.
    loop=contour(f,rim)
    mouth=skin[loop]; d=delta[loop]
    rings=np.linspace(0.,1.,4 if commuter else 11)
    dest=np.array([0.,-74.,29.])
    wall=(mouth[None]-dest)*(1.-rings[:,None,None]**3)+dest
    wall[:,:,2]-=14.*np.sin(rings[:,None]*pi)
    extension=mix(d[None,:,:],[0.,-27.,-9.] if wide else [0.,0.,0.],rings[:,None]**3)
    colour=shade([67.,22.,28.],.11+.8*(1.-rings)**4)
    q.add(wall,grid(len(rings),len(loop)),colour.repeat(len(loop),axis=0),PITH,extension.reshape(-1,3))
    if commuter:
        # The front rank needs its own identities, at a fraction of the
        # cost of the close-ups. windows.py fits the eyes, teeth and dress.
        return q
    dentition(q,data,wide,feral or porter)
    for s in [-1.,1.]:
        if sealed:
            sewing(q,sampler,s,rng)
            q.oval([s*40.,24.,69.],[23.,8.,10.],PITCH,PITH)
        else:
            # Whites are clouded, the catchlight is a physical meniscus.
            centre=[38.*s if not bride else 36.*s,25.2,65.9 if not bride else 66.]
            socket(q,np.array(centre),18.72,blind=ward or rider and s<0.,roll=-s*.094,
                   tone=(127,64,38) if bride else (151,89,48) if feral else (77,86,72),lacquer=feral or porter)
            eyelid(q,s,np.array(centre),bride,sampler)
        for i in range(13):
            a=np.linspace(0.,1.,6)
            x0=19.+i*2.68
            y0=46.-.023*(x0-34.)**2+1.64*cos(i*4.)
            path=[sampler(s*(x0+6.*k),y0+3.7*sin(2.16*k),.56) for k in a]
            q.cord(path,.47*(1.-.82*a),[47.,31.,27.],HAIR,4)
    if not ward and not porter:
        comb(q,sampler,BVHTree.FromPolygons(skin.tolist(),f.tolist(),all_triangles=True),
             "votive" if rider else mode,432)
    if bride: phoenix(q)
    return q

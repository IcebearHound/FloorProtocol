"""The faces behind the four transfers on the last train. Plates are
actual shells with a rough fracture and exposed edges. UV/UV2 pack their
registration on the existing art and the side of the moving hinge.
"""
import numpy as np
from math import sin,cos,pi
from clay import (Clay,X,Y,Z,LIP,THREAD,SACK,GOLD,TAPE,CORD,INK,
                  step,mix,shade,unit,spline,grid)
from portrait import head,surface
from tailor import Bolt,HEMP,TEA,BLACK,BRASS

DARK=[33,21,25]
RED=[128,29,25]
OXIDE=[92,72,53]
BLOOD=[78,25,29]
BONE=[172,158,119]
# Centre of each face expressed within its own half of the texture.
CENTRE={"veil":.506,"ward":.496,"hooks":.535,"claim":.501}
DIE={
    "veil": ([152,125,89,48,12,-11,-32,-51,-79,-110,-142],
             [53,72,87,94,97,99,92,83,66,49,14]),
    "ward": ([154,122,82,39,4,-26,-47,-72,-104,-140,-181],
             [58,81,91,99,104,106,96,82,71,49,15]),
    "hooks":([148,120,89,52,19,-10,-31,-56,-85,-118,-150],
             [40,71,88,91,94,96,91,79,66,47,12]),
    "claim":([157,124,82,45,5,-25,-44,-71,-99,-131,-163],
             [71,88,100,105,111,112,104,90,80,58,17]),
}
SHELL,EDGE,STAPLE,LACING=16,18,19,20


def wrapped(q,mode):
    # The band continues behind the ears where the flat art ends.
    hood=Bolt([[-18,96,96,-19],[25,111,112,-17],[85,107,126,-13],
               [143,82,96,-18],[166,47,62,-23],[172,4,5,-18]],17.,4.1,1.1,1.4)
    hemp=HEMP if mode=="ward" else [98,76,51]
    hood.cut(q,hemp,76,39,kind=TAPE)
    for i in range(6):
        hood.trim(q,.25+i*.061,1.7,hemp if i%3 else TEA,THREAD,lift=1.6,tilt=.092,slope=i*.73)
    # An eyelid of actual gauze: the lower overlap frays into the tube.
    for n in range(3):
        m=81
        a,t=np.meshgrid(np.linspace(-1.82,1.82,m),np.linspace(0.,1.,12))
        shape=21.*np.cos(a*1.67)+n*9.4+1.49*np.sin(17.*a)+2.4*np.cos(41.*t+a*9.)+n*4.7*np.sin(a*2.)
        r=104.+2.2*n+1.8*np.sin(23.*t+3.*a)
        p=np.stack([r*np.sin(a),shape-9.+23.*t,(r+12.)*np.cos(a)-5.],axis=2)
        cloth=shade(hemp,.84+.13*np.cos(17.*a+t)+.11*np.sin(34.*t))
        cloth=mix(cloth,[69,32,28],.84*np.exp(-((abs(a)-.39)*5.7)**2-((t-.64)*1.29)**2))
        q.add(p,grid(len(t),m,False),cloth.reshape(-1,3),TAPE)
        for j in [0,1,-2,-1]:
            q.cord(p[j]+Z*.78,.6,hemp,THREAD,5)
    for j in range(34):
        t=np.linspace(0.,1.,10)
        a=1.3*sin(j*4.2)
        start=np.array([105.*sin(a),21.*cos(a*1.67)-8.,117.*cos(a)-5.])
        q.cord(start+np.column_stack([3.*np.sin(j+5.*t),-t*(9.+22.*sin(j)**2),7.*t]),
               .38*(1.-.68*t),hemp,THREAD,4)


def patient(q):
    wrapped(q,"ward")
    # Fasteners set in three layers of dressing. A loose strand continues
    # into the lower strap rather than terminating at the jaw hinge.
    for x in [-73.,-59.,8.,78.]:
        z=116.*np.sqrt(1.-(x/111.)**2)-1.
        y=22.-.0033*x*x
        t=np.linspace(0.,1.,15)
        q.cord(spline([[x,y+11.,z-11.],[x-2.,y+15.,z+6.],[x,y+2.,z+9.],
                       [x+1.,y-11.,z+7.],[x+1.,y-9.,z-9.]],t),1.78,OXIDE,GOLD,8)
    for s in [-1.,1.]:
        # Cannula bridge and a wet metal jaw spreader.
        top=np.array([s*53.,-49.,92.])
        t=np.linspace(0.,1.,29)
        path=spline([top,[s*42.,-55.,109.],[s*40.,-68.,111.],[s*46.,-83.,104.],
                     [s*56.,-91.,89.]],t)
        d=step(.24,.89,t)[:,None]*[s*6.,-57.,-12.]
        q.cord(path,2.8,[86,82,77],GOLD,8,offset=d)
        for a in [0,1]:
            q.oval(path[-a],[5.8,5.8,5.3],[94,78,57],GOLD,10,7,d[-a])
        for i in range(2):
            path=spline([top+X*s*4.*i,[s*(81.+6.*i),-101.,112.],[s*(99.-6.*i),-189.,76.],
                         [s*140.,-277.,32.+i*29.],[s*131.,-396.,12.]],t)
            q.cord(path,2.8 if i else 4.1,BLOOD if i else [97,104,88],CORD,8)
            q.cord(path+Z*2.7,.52,[144,121,91],CORD,5)
            pos=path[9+i*3]
            q.oval(pos,[5.4,13.,5.4],[96,91,77],GOLD,9,7)
    for i in range(5):
        t=np.linspace(0.,1.,15)
        a=np.array([i*9.-19.,-68.,90.])
        loc=a+np.column_stack([1.22*np.sin(14.*t),-12.*t,1.2*np.sin(3.*t)-8.*t])
        q.cord(loc,.72,[82,38,32],LIP,6,offset=t[:,None]*[0.,-67.,-22.])
    # A corrugated breathing hose. The mouth opens first; only then can
    # the loose end buckle out from under the retaining bar.
    t=np.linspace(0.,1.,76)
    tube=spline([[0.,-83.,43.],[2.,-85.,58.],[7.,-83.,73.],[14.,-78.,75.],
                 [14.,-78.,61.]],t)
    free=spline([[0.,-92.,37.],[-6.,-112.,91.],[-8.,-109.,141.],[5.,-119.,157.],
                 [17.,-107.,183.]],t)
    r=10.6+1.61*np.sin(102.*t)+2.28*step(.87,.94,t)
    def pipe(loc,size):
        a=np.arange(19)*2*pi/19.
        tangent=unit(np.gradient(loc,axis=0))
        right=unit(np.cross(Y,tangent))
        up=np.cross(tangent,right)
        return loc[:,None]+size[:,None,None]*(right[:,None]*np.cos(a)[None,:,None]+up[:,None]*np.sin(a)[None,:,None])
    for wall in [0,1]:
        warm=pipe(tube,r-3.9*wall)
        hot=pipe(free,r-3.9*wall)
        col=mix([59,59,51],[164,147,108],step(.86,.926,t))
        col=shade(col,(.89+.23*np.sin(102.*t))*(1.-wall*.87))
        q.add(warm,grid(len(t),19)[:,::1-2*wall],col.repeat(19,axis=0),CORD,(hot-warm).reshape(-1,3))
    v=np.stack([pipe(tube,r)[-1],pipe(tube,r-3.9)[-1]])
    b=np.stack([pipe(free,r)[-1],pipe(free,r-3.9)[-1]])
    q.add(v,grid(2,19),[149,127,88],GOLD,(b-v).reshape(-1,3))


def check_tag(q,at,width,length,angle,index):
    t=np.linspace(0.,1.,9)
    v=np.array([cos(angle),sin(angle),0.])
    d=np.array([sin(angle),-cos(angle),0.])
    def mark(x,y,z):
        return at+x*v+y*d+(z+1.8*cos(y*.15))*Z
    points=np.array([[mark(s*width*.5,j*length,0.) for s in [-1.,1.]] for j in t])
    q.add(points,grid(len(t),2,False)[:,::-1],shade(BONE,np.repeat(1.-.26*t,2)),TAPE)
    for i in range(8):
        h=length*(.16+.061*i)
        glyph=[mark(k*width*.3,h,1.) for k in [-1.,0.,.45+sin(3.*i+index)*.42]]
        q.cord(glyph,.43 if i%2 else .68,DARK if i>1 else RED,INK,4)
    for i in range(9):
        x=(i-4)*width*.086
        q.cord([mark(x,j*length,.47) for j in [.704,.791,.896]],.54 if i%3 else .89,DARK,INK,4)
    q.oval(at+d*4.+Z*2.4,[1.93]*3,OXIDE,GOLD,9,5)


def conductor(q):
    cap=Bolt([[87,98,111,-16],[108,115,127,-14],[128,138,142,-7],[166,139,156,-7],
              [177,118,134,-7],[179,11,15,-7]],12.,3.7,2.,1.12)
    cap.cut(q,[48,43,39],84,41)
    q.oval([0.,179.,-7.],[18.6,3.4,20.],[52,46,41],SACK,18,7)
    q.oval([0.,181.,-7.],[6.7,2.4,6.7],OXIDE,GOLD,13,6)
    cap.trim(q,.21,4.4,TEA,SACK,1.)
    cap.trim(q,.28,1.9,BRASS,GOLD,1.4)
    cap.trim(q,.746,2.4,TEA,SACK)
    a,t=np.meshgrid(np.linspace(-1.58,1.58,66),np.linspace(0.,1.,8))
    visor=np.stack([(106.+15.*t)*np.sin(a),89.-34.*t*np.cos(a)**2,
                    (119.+75.*t)*np.cos(a)-17.],axis=2)
    q.add(visor,grid(8,66,False),[41,28,23],INK)
    q.cord(visor[-1],3.66,DARK,THREAD,9)
    q.oval([0.,132.,137.],[25.,24.,9.],BRASS,GOLD,24,14)
    for i in range(7):
        a=i*.8976
        q.oval([13.*cos(a),132.+13.*sin(a),144.],[3.81]*3,OXIDE,GOLD,9,6)
    for s in [-1.,1.]:
        for i in range(3):
            at=np.array([s*(81.+i*23.),113.-6.*i,96.-i*39.])
            b=at+[s*19.,-172.-i*25.,-15.]
            t=np.linspace(0.,1.,23)
            q.cord(spline([at,at+[s*23.,-67.,6.],b],t),1.56,RED,THREAD,6)
            check_tag(q,b,24.+3.*i,77.+6.*i,s*(.43*cos(i*4.)),i)
        for j in range(4):
            x=s*(59.+7.*j)
            y=-46.-15.*j
            a=np.array([x,y,91.-6.*j])
            top=np.array([s*105.,63.-15.*j,35.])
            q.oval(a,[4.4]*3,OXIDE,GOLD,10,7)
            q.cord(spline([a,a+[s*17.,19.,2.],top],np.linspace(0.,1.,12)),1.06,BLOOD,THREAD,6)


def straps(q):
    # The strap the rider was hanging from is still behind the teeth.
    a=np.linspace(.0,2*pi,73)
    strip=np.column_stack([31.*np.cos(a),-90.+34.*np.sin(a),71.+np.cos(a)*1.9])
    motion=np.column_stack([5.*np.cos(a),-39.+10.*np.sin(a),51.-23.*np.sin(a)])
    q.cord(strip,3.95,[113,96,75],GOLD,11,offset=motion)
    # The handle tears off at the buckle. The leather is still doubled
    # around the brass ring; only the narrow end unfolds with the jaw.
    w,h=15,41
    u,t=np.meshgrid(np.linspace(-1.,1.,w),np.linspace(0.,1.,h))
    rip=(3.4*np.cos(15.*u)+1.9*np.sin(7.*u)+1.5*np.cos(29.*u))*step(.84,1.,t)
    edge=step(.66,1.,abs(u))
    x=u*(12.+1.5*np.cos(9.*t))+.619*np.sin(6.*t)
    y=-116.-36.*t+12.*t*u*t+rip
    z=78.-34.*t+2.6*np.sin(t*6.12)-1.91*u*u
    flap=np.stack((x,y,z),axis=2)
    out=np.stack((x+1.7*u+14.*t*t,-167.-78.*t+2.1*rip+6.*u*t,
                  153.-6.*np.sin(8.*t)-16.*t-3.2*u*u+11.*t*u),axis=2)
    stretch=out-flap
    leather=mix([67,37,26],[148,92,56],edge*.74+step(.91,.998,t)*.56)
    leather=shade(leather,.93+.12*np.sin(22.*t+3.*u)+.14*np.cos(61.*t+u))
    q.add(flap,grid(h,w,False)[:,::-1],leather.reshape(-1,3),SACK,stretch.reshape(-1,3))
    for k in [0,w-1]:
        q.cord(flap[:,k],1.4,TEA,SACK,7,offset=stretch[:,k])
    for k in [2,w-3]:
        for j in range(1,h-4,4):
            sel=slice(j,j+3)
            q.cord(flap[sel,k]+Z*.66,.56,[184,139,83],THREAD,5,offset=stretch[sel,k])
    for j in [7,18,29]:
        base=flap[j,7]
        delta=stretch[j,7]
        q.oval(base+Z*1.1,[3.1,2.6,1.9],BRASS,GOLD,14,8,delta)
        q.oval(base+Z*2.77,[1.37,1.15,.6],DARK,INK,9,6,delta)
    for j in range(0,w,2):
        t=np.linspace(0.,1.,7)
        tip=flap[-1,j]
        thread=np.column_stack((.9*np.sin(6.*t+j),-t*(4.+4.*sin(j)),3.7*t))
        q.cord(tip+thread,.61-.42*t,TEA if j%4 else HEMP,THREAD,5,offset=stretch[-1,j]+thread)
    for j in [-1.,1.]:
        t=np.linspace(0.,1.,13)
        at=np.array([j*9.,-120.,72.])
        path=at+np.column_stack([j*4.*t,-16.*t,-12.*t])
        q.cord(path,4.2,OXIDE,GOLD,8,offset=np.column_stack([t,-48.+6.*t,72.-4.*t]))
    for s in [-1.,1.]:
        for j in range(2):
            t=np.linspace(0.,1.,22)
            path=spline([[s*51.,-44.-j*9.,98.],[s*85.,-13.-j*8.,76.],
                         [s*99.,47.-j*6.,16.],[s*77.,61.-j*5.,-74.],
                         [s*32.,57.,-139.]],t)
            q.cord(path,2.4,RED if j else BLOOD,THREAD,7)
        # Commuter seal punched through a thick wax pad.
        q.oval([s*51.,-49.,95.],[9.,8.,4.],OXIDE,GOLD,16,8)
        q.oval([s*51.,-49.,99.],[3.4,3.4,2.6],DARK,INK,10,6)
        for j in range(9):
            loc=np.array([s*57.,-28.+j*4.2,85.+j*.47])
            q.cord([loc-X*5.,loc+Z*3.,loc+X*4.],.84,RED,THREAD,6)


def plate(face,mode):
    q=Clay()
    q.transfer=True
    p,f,c,kind,d=face.parts[0]
    sample=surface(p,f)
    if mode=="ward":
        fabric,tri,_,_,_=face.layers()
        band=surface(fabric,tri)
    porcelain=mode=="veil"
    right=mode in ["claim","ward"]
    w,h=52,90
    # Maintain registration across the split. The two die halves are
    # closed at rest, even where the fracture crosses the vermilion.
    field_y,field_x=DIE[mode]
    centre=CENTRE[mode]
    v=np.linspace(.013,.985,h)
    height=np.interp(v,np.arange(11)*.1,field_y)
    radius=np.interp(v,np.arange(11)*.1,field_x)
    edge=(4.*np.sin(v*16.+.42)+2.1*np.cos(v*47.)+1.27*np.sin(v*183.)-.77*np.cos(v*211.))*step(.99,.87,v)
    rng=np.random.default_rng(701)
    for side in [-1.,1.]:
        def uvmap(u,v):
            return np.stack(((u+float(right))*.5,v),axis=-1)
        def put(points,tri,uv,colour,material):
            xyz=np.array(points).reshape(-1,3)
            if uv is None: uv=np.zeros((len(xyz),2))
            transfer=np.column_stack([uv.reshape(-1,2)-.5,np.full(len(xyz),side*.25)])*512.
            q.add(xyz,tri,colour,material,transfer)
        t,r=np.meshgrid(np.linspace(0.,1.,w),radius)
        x=edge[:,None]*(1.-t)+side*r*t
        y=np.broadcast_to(height[:,None],x.shape)
        u=centre+x/(221. if porcelain else 252. if mode=="hooks" else 267.)
        atlas=uvmap(u,np.broadcast_to(v[:,None],x.shape))
        z=np.array([sample(a,b)[2] for a,b in zip(x.ravel(),y.ravel())]).reshape(x.shape)
        # Fill the eye and mouth openings and build up the edge of the cast.
        centreline=101.+11.*np.exp(-((y+69.)/31.)**2)-.0047*x*x
        centreline-=step(-84.,-184.,y)*32.+step(88.,157.,y)*31.
        z=np.maximum(centreline,z)+7.4
        for _ in range(6):
            z0=np.pad(z,1,mode="edge")
            z=.39*z+.1525*(z0[1:-1,2:]+z0[1:-1,:-2]+z0[:-2,1:-1]+z0[2:,1:-1])
        if mode=="ward":
            z+=18.*np.exp(-((y-21.)/37.)**2)+12.*np.exp(-((y+68.)/22.)**2)
        z+=step(.79,1.,t)*(-23.)
        if mode=="ward":
            z+=10.*np.exp(-((y-98.)/35.)**2)
            z=np.maximum(z,121.*np.sqrt(np.maximum(.0,1.-(x/115.)**2))-1.5-20.*step(51.,122.,y)
                          -44.*step(-10.,-39.,y)-29.*step(104.,149.,y))
            bandage=np.array([band(a,b,4.)[2] for a,b in zip(x.ravel(),y.ravel())]).reshape(x.shape)
            z=np.where(y>10.,np.maximum(z,bandage),z)
        outer=np.stack((x,y,z),axis=2)
        # One rim, no coplanar surfaces. Two-sided shading on the broken
        # material is intentionally duller on the unpainted back.
        faces=grid(h,w,False)[:,::-int(side)]
        ink=shade([235.,235.,235.],(.88+.1*step(1.,.61,t)+.016*np.sin(9.*x+17.*y)).ravel())
        put(outer,faces,atlas,ink,SHELL)
        thickness=4.7 if porcelain else 2.95
        section=np.stack([outer[:,0],outer[:,0]-Z*thickness],axis=1)
        edgecol=[124,95,73] if porcelain else [75,54,42]
        put(section,grid(h,2,False)[:,::int(side)],None,edgecol,EDGE)
        for j in range(1,h-1,2):
            a=outer[j,0]
            rad=rng.uniform(.36,1.72)
            loc=np.array([a+Z*.14,a+[side*rad,rad*1.68,0.],a+[-side*.2,.52*rad,-thickness]])
            put(loc,[[0,1,2]],None,edgecol,EDGE)
        # Wrapped cords, wire pins and loose cloth follow the SAME hinge.
        extra=Clay()
        if not porcelain:
            # A silk thread or a little metal staple catches the light
            # even when the transfer has vanished edge-on.
            n=7 if mode=="ward" else 3
            for j in range(n):
                index=10+round(12.*(j+1)/n) if mode=="ward" else 7+17*j
                at=outer[index,9+j*5]
                if mode=="ward":
                    t0=np.linspace(0.,1.,10)
                    path=spline([at-Y*6.-Z*1.,at-Y*4.+Z*2.4,at+Y*6.+Z*3.,at+Y*8.-Z*4.],t0)
                    extra.cord(path,1.21,OXIDE,GOLD,7)
                else:
                    k=np.arange(w-3)
                    offset=(49 if mode=="claim" else 16)+j*8
                    bias=np.clip(offset+k*side*(.14 if mode=="claim" else .51),2,h-2)
                    row=bias.astype(int)
                    loc=mix(outer[row,k],outer[row+1,k],bias-row)+Z*1.61
                    extra.cord(loc,1.4 if mode=="claim" else 2.2,RED if j else BLOOD,THREAD,6)
                    extra.oval(loc[-1],[3.6]*3,BRASS,GOLD,10,6)
            for j in range(28):
                a=outer[rng.integers(16,h-4),0]
                t0=np.linspace(0.,1.,8)
                path=a+np.column_stack([side*2.3*np.sin(j+3.*t0),-t0*rng.uniform(4.,25.),4.*t0])
                extra.cord(path,.37*(1.-.73*t0),HEMP if mode!="claim" else BLACK,THREAD,4)
        else:
            for j in range(17):
                i=rng.integers(16,h-4)
                n=rng.integers(4,17)
                k=np.arange(n)
                path=outer[i+np.clip(np.cumsum(rng.integers(-1,2,n)),-5,3),k]+Z*.18
                extra.cord(path,np.linspace(.47,.05,n),OXIDE,INK,4)
        b,tri,col,ids,_=extra.layers()
        put(b,tri,None,col,np.where(ids==GOLD,STAPLE,LACING))
    return q


def visitor(data,mode):
    face=head(data,mode)
    if mode=="ward": patient(face)
    if mode=="claim": conductor(face)
    if mode=="hooks": straps(face)
    return face,plate(face,mode)

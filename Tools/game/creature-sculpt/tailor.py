"""Pattern-cut outer layers and bindings for the portraits.
A profile is given from bottom to top: height, width/2, depth/2, centre z.
The same cutting surface registers piping, seams and lifted embroidery.
"""
import numpy as np
from math import pi
from clay import (Clay,X,Y,Z,SKIN,HORN,THREAD,SACK,GOLD,TAPE,CORD,INK,
                  step,mix,shade,grid,unit,occlusion,tint,spline)

HEMP=[140,125,96]
TEA=[88,68,46]
INK_BLUE=[42,48,48]
BLACK=[28,28,30]
RUST=[114,38,29]
BRASS=[161,111,52]


class Bolt:
    def __init__(self,profile,pleats=17.,wrinkle=1.,hem=0.,sag=0.,offset=0.):
        self.profile=np.asarray(profile)
        self.pleats=pleats
        self.wrinkle=wrinkle
        self.hem=hem
        self.sag=sag
        self.offset=offset

    def surface(self,a,t,raise_by=0.,values=False):
        a,t=np.broadcast_arrays(a,t)
        p=spline(self.profile,np.clip(t.ravel(),0.,1.)).reshape(t.shape+(4,))
        y,rx,rz,z=p[...,0],p[...,1],p[...,2],p[...,3]
        k=self.pleats*a+.5*np.cos(3.*a+2.*t)+self.offset
        phase=k+.9*np.sin(3.1*t+2.*a)+.47*np.cos(12.*a+5.*t)
        crease=np.sin(phase)+.37*np.cos(phase*2.+.34)+.19*np.sin(phase*3.+.31)
        stress=1.3*np.cos(22.*t+np.sin(5.*a))+.77*np.sin(49.*t+2.*np.cos(a*3.))
        ridge=(crease*(.41+.59*(1.-t)**2)+.13*stress)*self.wrinkle
        falloff=step(0.,.43,np.minimum(rx,rz)*.01)
        width=raise_by+ridge*falloff
        ripple=np.cos(3.4*k)+.73*np.sin(7.*a+2.)+1.27*np.sin(k+1.9)
        # The pattern is periodic: damp the two off-grain terms at the seam.
        safe=np.minimum(1.,np.abs(np.sin(a*.5))*8.)
        y=y+self.hem*(1.-t)**5*ripple*safe+self.sag*np.sin(2.*a+3.*t)
        v=np.stack([(rx+width)*np.sin(a),y,(rz+width)*np.cos(a)+z],axis=-1)
        if values: return v,crease,stress
        return v

    def cut(self,q,colour,m=88,n=67,dye=None,kind=SACK,delta=None):
        a,t=np.meshgrid(np.arange(m)*2*pi/m,np.linspace(0.,1.,n))
        p,fold,stress=self.surface(a,t,values=True)
        c=np.broadcast_to(np.asarray(colour),p.shape)
        if dye: c=dye(c,a,t,p)
        c=shade(c,.87+.116*fold+.066*stress)
        v=p.reshape(-1,3)
        tri=grid(n,m)
        c=shade(c.reshape(-1,3),1.+tint(v,.173))
        move=delta(a,t,p).reshape(-1,3) if delta else None
        q.add(v,tri,c,kind,move)

    def trim(self,q,t,width,color,kind=THREAD,lift=.8,tilt=0.,slope=0.,count=96):
        a=np.linspace(0.,2*pi,count)
        at=t+tilt*np.sin(a+slope)
        path=self.surface(a,at,lift+.36*width)
        q.cord(path,width,shade(color,.87+.15*np.cos(a*19.)),kind,6)

    def lap(self,q,track,t0,t1,width,c,kind=SACK,depth=4.,marks=False,count=56):
        # A placket in pattern space, just off the draped surface.
        m=7
        v=np.linspace(t0,t1,count)
        a=track(v)
        swatch=self.surface(a[:,None]+np.linspace(-width,width,m),v[:,None],
                            depth+3.*np.sin(np.linspace(0.,pi,m))[None])
        q.add(swatch,grid(count,m,False),shade(c,np.broadcast_to(
              .78+.17*np.sin(np.linspace(0.,pi,m)),(count,m)).ravel()),kind)
        for s in [-1.,1.]:
            edge=self.surface(a+width*s,v,depth+2.7)
            q.cord(edge,1.6,TEA if not marks else BRASS,THREAD,5)
            if marks:
                for i in range(0,len(edge)-1,2):
                    q.cord(edge[i:i+2]+Z*.79,1.13,HEMP,THREAD,5)


def binding(q,profile,turns):
    band=Bolt(profile,13.,2.43,2.5,2.7)
    def stained(c,a,t,p):
        lash=np.exp(-((a-1.+t*.8)*6.)**2)
        return mix(c,[83,36,29],.63*lash+.23*step(.66,1.,t))
    band.cut(q,HEMP,68,28,stained,TAPE)
    for i in range(turns):
        t=(i+.5)/turns
        band.trim(q,t,2.91,TEA if i%4 else RUST,THREAD,lift=.8,tilt=.065,slope=.63*i,count=64)
        if i%3==1:
            band.trim(q,t+.024,.94,HEMP,THREAD,lift=3.,tilt=.065,slope=.63*i,count=64)
    for j in range(6):
        t=np.linspace(0.,1.,13)
        a=j*.124-.46
        loc=band.surface(a+.041*np.sin(t*pi),.22+.49*t,3.+4.7*np.sin(t*pi))
        q.cord(loc,1.6,RUST,THREAD,6)


def shroud():
    q=Clay()
    rng=np.random.default_rng(27)
    robe=Bolt([[-927,222,173,0],[-742,211,178,0],[-539,183,152,-5],[-285,167,137,-4],
               [12,158,134,9],[158,172,157,14],[295,189,177,21],[434,216,166,20],
               [523,254,145,8],[578,247,136,8],[621,182,116,11],[655,104,95,24],[673,79,83,39]],
              21.,18.6,28.,5.4)
    def dye(c,a,t,p):
        c=mix(c,[82.,75.,66.],.72*step(.61,1.,t))
        stain=.39+.39*np.sin(11.*a+np.sin(18.*a))+.13*np.cos(6.*a+11.*t)
        return mix(c,[65.,27.,28.],step(.24,0.,t)*stain)
    robe.cut(q,INK_BLUE,141,91,dye)
    # Crossed lapels. Only the front overlap continues to the floor.
    robe.lap(q,lambda t:-.54+(t-.65)*3.84,.766,.975,.103,BLACK,marks=True)
    robe.lap(q,lambda t:-.46+.67*np.sin((t-.02)*2.9)-2.49*step(.61,1.,t)*.47,.013,.99,
             .121,[59,47,43],depth=8.,marks=True,count=102)
    # Worn sash with cords crossing it at different tensions.
    m=128
    a,t=np.meshgrid(np.arange(m)*2.*pi/m,np.linspace(0.,1.,23))
    at=.408+t*.089+.038*np.sin(a+1.29)+.009*np.sin(3.*a+t*5.)
    band=robe.surface(a,at,10.+2.4*np.cos(27.*t-3.*np.sin(a)))
    c=shade([74,32,29],.83+.17*np.sin(27.*t-3.*np.sin(a))+.13*np.cos(a*23.))
    q.add(band,grid(len(t),m),c.reshape(-1,3),SACK)
    for i in [0,1,3,15,16,19,22]:
        q.cord(np.vstack([band[i],band[i,0]]),2.9,RUST if i%2 else TEA,THREAD,6)
    for i in range(3):
        robe.trim(q,.446+.01*i,5.1,[100,37,31] if i%2 else [52,31,27],SACK,13.,.048,.67+1.29*i,128)
    clasp=robe.surface(-.34,.486,21.)
    t=np.linspace(0.,1.,21)
    for i in range(8):
        joint=clasp+np.array([i*2.8,0.,0.])
        q.cord(spline([joint,joint+[-8.,-42.,11.],joint+[-31.,-91.-i*5.,11.],
                       joint+[-19.-i*3.,-96.-i*21.,-8.]],t),
               (2.7-.98*t)*(1.-t**24),TEA if i%2 else RUST,THREAD,6)
    q.oval(clasp,[23.,18.,9.],TEA,GOLD,23,12)
    for i in range(4):
        q.oval(clasp+[i*7.-9.,0.,6.],[1.8,11.-i,3.],BLACK,INK,8,5)
    for i in range(5):
        t=.56+.056*i
        a=-.46+.67*np.sin((t-.02)*2.9)-2.49*step(.61,1.,t)*.47
        centre=robe.surface(a,t,15.)
        q.oval(centre,[9.,10.,4.],TEA,GOLD,12,7)
        path=robe.surface(np.linspace(a-.17,a+.18,13),t,15.)
        q.cord(path,3.1,BLACK,THREAD,7)
    # Sweat-darkened, genuinely uneven hem and unravelled weft.
    for j in range(98):
        t=np.linspace(0.,1.,13)
        a=j*2.4
        where=robe.surface(a,.008,1.)
        hanging=where+np.column_stack([7.*np.sin(j+12.*t),-t*rng.uniform(11.,182.),
                                       11.*np.sin(4.*t+j)+56.*t*np.cos(a)])
        q.cord(hanging,rng.uniform(.7,4.7)*(1.-.94*t),BLACK if j%5 else TEA,SACK,5,.43)
    binding(q,[[627,105,96,42],[666,99,91,43],[707,81,77,52],[774,86,94,53]],9)
    return q


def sleeve():
    q=Clay()
    cut=Bolt([[-452,73,71,0],[-419,69,67,0],[-396,62,66,2],[-368,74,76,4],
              [-307,71,69,0],[-240,65,61,-4],[-170,76,77,0],[-95,91,95,0],
              [-25,97,96,0],[27,80,78,0],[59,54,51,0],[77,5,5,0]],13.,10.,6.,4.)
    cut.cut(q,INK_BLUE,56,66)
    for i in range(5):
        cut.trim(q,.114+i*.013,4.1,RUST if i%2 else TEA,SACK,tilt=.016,slope=.67)
    cut.lap(q,lambda t:-.9+t*.77,.053,.92,.09,BLACK)
    return q


def forearm():
    q=Clay()
    body=Bolt([[-437,30,28,0],[-393,33,29,2],[-353,31,31,3],[-288,41,36,1],[-218,49,43,0],
               [-133,62,51,0],[-76,63,56,0],[-26,47,45,0],[27,41,34,0]],9.,4.,0.,1.)
    body.cut(q,[135,121,104],54,59,lambda c,a,t,p:mix(c,[58,42,43],.79*step(.72,.06,t)),SKIN)
    for i in range(16):
        t=np.linspace(.11,.91,34)
        a=i*2.4+.37*np.sin(3.*t+i)+.028*np.sin(22.*t)
        path=body.surface(a,t,.29)
        q.cord(path,(1.-(2.*t-1.)**2)*1.9,[103,69,59] if i%3 else [71,61,52],CORD,6,.81)
    binding(q,[[-449,39,38,0],[-387,44,41,0],[-345,39,37,0],[-322,42,42,0]],6)
    return q

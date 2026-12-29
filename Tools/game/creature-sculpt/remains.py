"""An inside-out shoulder girdle. The stretched throat is separate: it has
to meet the underside of the skull as the rider turns to look at the lamp.
"""
import numpy as np
from math import sin,cos,pi
from clay import (Clay,X,Y,Z,SKIN,LIP,HORN,PITH,THREAD,HAIR,SACK,GOLD,TAPE,CORD,
                  tint,mix,step,shade,blot,compact,occlusion,grid,spline)
from tailor import Bolt

TAR=[32,26,31]
WINE=[74,29,32]
LIGAMENT=[111,64,53]
BONE=[154.,125.,92.]
FLAX=[144,128,101]


def carapace(data):
    q=Clay()
    rng=np.random.default_rng(3874)
    raw,tri,_=data['ribs']
    p=raw*[1.18,1.27,.95]+[0.,-55.,-53.]
    x,y,z=p.T
    x+=9.*np.sin(y*.024)
    y+=7.*np.sin(x*.019)
    z+=6.*np.sin(x*.031)+tint(p,1.37)
    dye=mix([74.,42.,38.],[171.,141.,102.],step(-51.,95.,z))
    dye=mix(dye,[88.,35.,36.],.67*step(-41.,-266.,y))
    dye=mix(dye,[97.,43.,32.],blot(x,y+132.,26.,162.)*.85)
    dye=shade(dye,(.86+tint(p,.224))*occlusion(p,tri,41.,17))
    q.add(p,tri,dye,HORN)
    # A jacket without shoulders would read as a cage floating above the
    # shirt. Use the shoulder line of the adult study as its yoke.
    cloth,faces,sets=data['coat']
    v,f,_=compact(cloth,faces[(sets==1)&(cloth[faces,1].max(1)<1440.)])
    v=(v-[0.,1307.,22.])*[.985,1.12,.615]+[0.,-5.,-42.]
    x,y,z=v.T
    z+=3.7*np.sin(.074*y+.063*x)
    x+=2.5*np.cos(y*.11+x*.03)
    shade_yoke=mix([35.,33.,36.],[72.,47.,42.],step(-102.,68.,y))
    q.add(v,f,shade(shade_yoke,(.92+tint(v,.25))*occlusion(v,f,39.,11)),SACK)
    # Contracted abdomen with a ridge for each exposed rib.
    profile=[[-448,8,7,-4],[-398,72,56,0],[-302,89,68,-13],[-211,128,87,-4],
             [-150,139,87,0],[-41,117,79,-6],[38,91,58,-13],[74,55,54,-18],[101,39,35,-26]]
    n,m=91,94
    t=np.linspace(0.,1.,n)
    v=spline(profile,t)
    a,y=np.meshgrid(np.arange(m)*2*pi/m,v[:,0])
    lift=4.*np.sin(19.*a+.042*y)+3.7*np.sin(7.*a+y*.017)+3.5*np.sin(.142*y+6.*np.cos(a))
    front=np.maximum(0.,np.cos(a))
    x=(v[:,None,1]+lift)*np.sin(a)+6.*np.cos(.025*y)
    z=v[:,None,3]+(v[:,None,2]+lift)*np.cos(a)+3.7*np.cos(x*.137)*front
    bulk=np.stack([x,y,z],axis=2).reshape(-1,3)
    wet=mix(TAR,[89.,34.,39.],.65*front.ravel()+.19)
    wet=shade(wet,(.83+.28*np.sin(23.*a+.014*y)).ravel()+tint(bulk,.26))
    q.add(bulk,grid(n,m),wet,SKIN)
    # A pulled, collapsed collar follows the real trapezius. Leave the
    # clavicle break on the right where the neck should have ended.
    hood=Bolt([[-45,175,102,-25],[11,182,98,-28],[57,164,79,-37],
               [92,147,72,-32],[116,109,69,-33],[137,51,43,-21],[123,14,14,-12]],
              15.,14.,6.,8.)
    hood.cut(q,[53,43,41],96,37,lambda c,a,t,p:mix(c,[24,22,26],.76*step(.6,.92,t)))
    for i in range(7):
        hood.trim(q,.39+.043*i,2.7,FLAX if i==3 else [87,58,47],THREAD,tilt=.091,slope=.44)
    for k in range(3):
        hood.lap(q,lambda t:-.78+.37*k-.58*t,.018,.816,.079,[71,49,44] if k==1 else TAR,
                 depth=3.+k*1.1,marks=k==0,count=26)
    # The old harness is part of the skin. Its ends vanish under the
    # shoulder blades; the little holes have notches instead of studs.
    for s in [-1.,1.]:
        # Ragged cuffs bend around the wearer's own shoulders. The hand
        # slides into the open sleeve from the far side.
        m=42
        a,t=np.meshgrid(np.arange(m)*pi*2./m,np.linspace(0.,1.,27))
        size=50.+21.*np.sin(t*pi)+4.*np.cos(9.*a+2.*t)+3.7*np.sin(t*48.+np.cos(a*3.))
        v=np.stack([s*(178.-53.*t*t)+np.cos(a)*size,2.+size*np.sin(a)+t*21.,
                    -162.+197.*t+4.2*np.sin(4.*a+6.*t)],axis=2)
        col=mix([102.,76.,56.],[42.,31.,31.],step(.21,.46,t))
        col=shade(col,.74+.22*np.sin(9.*a+2.*t)+.14*np.cos(t*48.+np.cos(a*3.)))
        q.add(v,grid(len(a),m),col.reshape(-1,3),SACK)
        for i in [2,4,6,7,9]:
            q.cord(np.vstack((v[i],v[i,0])),2.7,WINE if i%2 else FLAX,THREAD,6)
        t=np.linspace(0,1,58)
        path=spline([[s*67.,72.,-46.],[s*115.,80.,-13.],[s*147.,48.,24.],[s*150.,-12.,59.],
                     [s*158.,-89.,72.],[s*157.,-161.,68.],[s*141.,-247.,64.],[s*85.,-294.,60.],
                     [s*53.,-369.,23.],[s*18.,-442.,5.]],t)
        rr=7.2+7.1*np.sin(.3+t*2.7)**.61+1.8*np.sin(t*37.7)
        q.cord(path,rr,shade([56,39,35],.92+.25*np.cos(t*58.)),SACK,17,.68)
        q.cord(path+Z*6.,3.8,[102.,59.,47.],THREAD,8,.39)
        for j in range(7,54,2):
            a=path[j]+Z*9.
            q.cord([a-X*4.3-Z*2.,a+Z*1.6+Y*1.,a+X*4.2+Y*1.1-Z*1.8],1.,FLAX,THREAD,5)
        for j in range(6):
            t=np.linspace(0.,1.,16)
            run=[[-s*13.+7*sin(j),-j*35.-47.,88.+4*j],
                 [s*48.,-75.-j*32.,112.-2.*j],[s*119.,-69.-j*32.,94.-2*j],
                 [s*159.,-36.-j*28.,70.],[s*166.,-54.-j*35.,-9.]]
            strand=spline(run,t)
            q.cord(strand,1.72+.94*np.sin(21.*t+j),WINE,THREAD,6)
            q.cord(strand+Y*3.33,1.,[103.,68.,48.],CORD,5)
        # Torn, pointed fabric tails under the cavity.
        for j in range(21):
            u=rng.random()
            t=np.linspace(0.,1.,22)
            top=np.array([s*(19.+142.*u),-157.-112.*u,32.+rng.uniform(-55.,53.)])
            length=rng.uniform(231.,530.)*(1.-.21*u)
            path=top+np.column_stack((s*16.*np.sin(8.*t+j)-s*t*42.,-length*t,
                                       17.*np.sin(9.*t+j)+6.*np.cos(18.*t+u)))
            size=rng.uniform(1.5,8.4)*(1.-.969*t*t)
            fall=shade(WINE if j%3 else TAR,(.66+.37*np.cos(28.*t+3.*j))*(1.-.68*t))
            q.cord(path,size,fall,SACK if j%2 else HAIR,5,.43)
    return q


def throat(data):
    q=Clay()
    rng=np.random.default_rng(2812)
    # A curved axis. End sections flare into the shoulder and skull so
    # the neck stays continuous over the whole range of head rotation.
    def line(t):
        return np.stack((-48.*np.sin(pi*t),t*270.,-37.*np.sin(1.39*pi*t)*np.sin(pi*t)),axis=-1)
    m,n=60,85
    a,t=np.meshgrid(np.arange(m)*2*pi/m,np.linspace(-.07,1.08,n))
    r=34.+15.*(2.*t-1.)**4+2.66*np.sin(t*55.+3.*np.cos(a))+.95*np.sin(19.*a+2.*t)
    r*=1.-.77*step(.9,1.08,t)
    shell=line(t)+np.stack((np.sin(a)*r,np.zeros_like(a),np.cos(a)*r),axis=-1)
    tone=mix([57,33,33],[134.,86.,70.],step(.32,.94,t))
    tone=shade(tone,.9+.21*np.sin(t*55.+3.*np.cos(a)))
    q.add(shell,grid(n,m),tone.reshape(-1,3),SKIN)
    column,f,_=data['spine']
    pigment=shade([151.,131.,97.],occlusion(column,f,14.,10)*(.92+tint(column,.16)))
    for i in range(7):
        v=column*[-1.11,1.03,-.81]+[0.,0.,27.]
        v+=line(.12+i*.124)
        q.add(v,f,pigment,HORN)
    for i in range(33):
        t=np.linspace(-.06,1.05,32)
        a=i*2.4+.35*np.sin(5.*t+.47*i)+.03*np.cos(t*38.+i)
        size=rng.uniform(.91,5.4)
        r=(37.+12.*(2.*t-1.)**4+rng.uniform(-4.,3.))*(1.-.73*step(.9,1.05,t))
        path=line(t)+np.column_stack([r*np.sin(a),t*0.,r*np.cos(a)])
        q.cord(path,size*(.77+.18*np.sin(t*32.+i)),[WINE,LIGAMENT,TAR][i%3],CORD,7,.81)
    for i in range(3):
        a=np.linspace(0.,2.*pi,51)
        t=.78+.036*i+.03*np.cos(a-.32*i)
        path=line(t)+np.column_stack([47.*np.sin(a),0.*a,55.*np.cos(a)])
        q.cord(path,3.2,WINE if i==1 else FLAX,THREAD,7)
    return q

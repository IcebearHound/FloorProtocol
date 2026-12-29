"""One skin for every place a visitor can get a hand in.
UV stores the knuckle, UV2 stores the digit and nail bed. The three bends
are articulated in the shader so a pointing index can still hold its pose.
"""
import numpy as np
from math import pi
from clay import Clay,SKIN,NAIL,step,mix,shade,unit,tint,grid,occlusion,blot

# thumb, index, long, ring, little
DIGITS=[(23,22,21),(19,16,3),(18,15,4),(17,14,5),(13,12,11)]
BASE=np.array([[0.,0.],[-40.,43.],[-34.,105.],[-10.,107.],[12.,104.],[34.,96.]])
TIP=np.array([[-89.,101.,-22.4],[-53.2,183.4,-7.7],[-18.,198.,-8.6],
              [12.7,187.4,-15.],[51.7,159.9,-16.]])
AXIS=np.array([[-.53,.84,-.13],[-.14,.96,-.23],[-.04,.95,-.29],[-.03,.96,-.22],[.14,.98,-.17]])


def joints(digit):
    return np.concatenate([BASE[digit],np.array(digit)[...,None]*32.],axis=-1)


def nails(q):
    # Taper on both sides, a chipped free edge and a black crescent.
    for j,(a,axis) in enumerate(zip(TIP,AXIS)):
        n=unit(np.cross([1.,0.,0.] if j else [0.,0.,-1.],axis))
        if not j: n=unit([-.85,-.54,.23])
        u=unit(np.cross(axis,n))
        length=[25.,29.,34.,26.,24.][j]
        m=14
        phi,t=np.meshgrid(np.arange(m)*2*pi/m,np.linspace(0.,1.,15))
        v,w=np.cos(phi),np.sin(phi)
        raw=length*t-5.-(1.8*np.cos(phi-.57*j)+1.7*np.sin(2.*phi+4.*j))*t**5
        size=[5.6,4.74,4.89,4.76,3.97][j]
        cross=v*(size*(1.-.62*t**2.5))
        height=.04+1.43*w-1.46*v*v-9.5*t**3
        pos=a+raw[...,None]*axis+cross[...,None]*u+height[...,None]*n
        pos[:,:,2]+=.119*(pos[:,:,1]-BASE[j+1,1])
        col=mix([75,55,47],[23,20,23],step(.04,.79,t))
        col=mix(col,[128.,107.,80.],step(.9,.991,t)*.54)
        col=shade(col,1.+.086*np.cos(phi*5.)-.32*np.cos(8.7*t))
        q.add(pos,grid(len(t),m)[:,::-1],col.reshape(-1,3),NAIL,joints(j+1))


def wrist(data):
    q=Clay()
    p,f,g=data["hand"]
    p=p*[-1.,-1.,1.]
    x,y,z=p.T
    digit=np.zeros(len(p),int)
    for i,ids in enumerate(DIGITS):
        digit[np.unique(f[np.isin(g,ids)])]=i+1
    nail=np.unique(f[g==10])
    digit[nail]=np.argmin(np.linalg.norm(p[nail,None]-TIP[None,:],axis=2),axis=1)+1
    # The web tapers toward the base. Do not bind the entire palm to one
    # finger or the knuckles will shear apart when the others are folded.
    web=(digit==0)&(y>88.)
    digit[web]=np.argmin(abs(x[web,None]-BASE[None,2:,0]),axis=1)+2
    digit[(x<-43.)&(y<89.)]=1
    knuckle=BASE[digit]
    z+=np.maximum(0,y-knuckle[:,1])*.119*(digit!=0)
    x+=np.clip(y-54.,0.,39.)*.055*step(0.,-59.,x)*step(90.,75.,y)
    # Extend only the forearm loops. Veins and scars continue across
    # the wrist; the animation rig starts above this area.
    sweep=step(-18.,-87.,y)
    x[:]=x*(1.+.42*sweep)+5.*sweep
    z[:]=z*(1.+.56*sweep)-sweep*9.
    y+=np.minimum(0.,y+21.)*3.86
    r=y-knuckle[:,1]
    bone=(1.-step(1.,2.,np.abs(digit-3)))*4.
    ends=step(11.,67.,r)
    shaft=step(0.,18.,r)
    hinge=np.maximum.reduce([blot(r-2,z-10,8.,14.),blot(r-37.,z,6.,13.),blot(r-62.,z+5.,6.,13.)])*(digit!=0)
    sunken=blot(x+6.,y-60.,26.,31.)*step(3.,15.,z)
    vein=abs(2.6*np.sin(.087*y+1.67*np.sin(.15*x))+.62*x+.154*y-4.)
    stain=np.exp(-vein*vein*.31)*step(-11.,12.,z)
    dry=step(61.,86.-bone,r)*(digit>0)
    tone=shade([158.,153.,130.],.92+tint(p,.13))
    tone=mix(tone,[66.,75.,72.],stain*.74+sunken*.24)
    tone=mix(tone,[96.,43.,39.],.63*hinge)
    tone=mix(tone,[85.,42.,45.],ends*shaft*(digit>0)*.49)
    tone=mix(tone,[38.,30.,33.],dry*.88)
    tone=mix(tone,[62.,34.,32.],.82*step(-16.,-181.,y))
    tone[nail]=[69.,52.,45.]
    colour=shade(tone,occlusion(p,f,19.,20))
    q.add(p,f,colour,SKIN,joints(digit))
    nails(q)
    return q

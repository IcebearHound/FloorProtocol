"""One skin for every place a visitor can get a hand in.
UV stores the knuckle, UV2 stores the digit, web weight and nail bed. The
three bends are articulated in the shader so a pointing index can hold.
"""
import numpy as np
from math import pi
from clay import Clay,SKIN,NAIL,step,mix,shade,unit,tint,grid,occlusion,blot

# thumb, index, long, ring, little
DIGITS=[(23,22,21),(19,16,3),(18,15,4),(17,14,5),(13,12,11)]
BASE=np.array([[0.,0.],[-40.,43.],[-34.,105.],[-10.,107.],[12.,104.],[34.,96.]])
TIP=np.array([[-89.,101.,-22.4],[-53.2,183.4,-7.7],[-18.,198.,-8.6],
              [12.7,187.4,-15.],[51.7,159.9,-16.]])
AXIS=np.array([[-.558,.78,-.18],[-.14,.96,-.23],[-.04,.95,-.29],[-.03,.96,-.22],[.14,.98,-.17]])


def joints(digit,weight=1.):
    # One quarter of the gap between successive digit IDs holds the
    # transition from the immobile palm to the mobile phalanx.
    tag=digit*32.-(1.-weight)*8.*(np.asarray(digit)>0)
    return np.concatenate([BASE[digit],np.asarray(tag)[...,None]],axis=-1)


def web_weights(p,f,digit):
    # The saddle between the thumb and index stays nearly still on top,
    # but the ball underneath folds inwards. Diffuse through *neighbours*
    # of the first metacarpal instead of cutting the web along a plane.
    x,y,z=p.T
    field=step(21.,57.,y)*step(18.,62.,-x-.28*z)
    field*=np.maximum(step(87.,56.,y),step(46.,65.,-x))
    field[(digit==1)&(y>77.)]=1.
    src=f.ravel()
    dst=np.roll(f,-1,axis=1).ravel()
    degree=np.maximum(1,np.bincount(src,minlength=len(p)))
    for _ in range(12):
        field=.3*field+.7*np.bincount(src,weights=field[dst],minlength=len(p))/degree
    thumb=step(.028,.97,field)
    digit[(digit==0)&(thumb>0.)]=1
    weight=step(-10.,21.,y-BASE[digit,1])
    weight[digit==1]=thumb[digit==1]
    weight[digit==0]=0.
    return weight


def dorsum(p):
    # Four tendons fan out from the radius. A short branch of each vein
    # crosses them just before the knuckle. This is relief in the skin,
    # not a stack of tubes intersecting the hand.
    x,y,z=p.T
    top=step(-4.,11.,z+.153*x)
    sinew=np.zeros(len(p))
    vein=np.zeros(len(p))
    pressure=np.zeros(len(p))
    for i,(u,v) in enumerate(BASE[2:]):
        d=y-v
        along=step(-69.,102.,y)
        ridge=x-u*(.395+.625*along)-(2.-i)*.612*np.sin(.041*y)
        strength=step(-94.,-4.,y)*step(26.,6.,d)
        sinew+=strength*(2.37*blot(ridge,d+41.,3.6,92.)-1.11*blot(ridge+5.,d+40.,3.9,75.))
        sinew+=blot(x-u,d+4.,6.74,9.)*2.68
        track=ridge+3.53*np.sin(.061*y+2.68*i)+1.86*np.cos(.14*y-.7*i)
        side=track+.53*(y-38.+7.*i)+1.36*np.sin(y*.24)
        vein+=strength*(blot(track,d+58.,1.93,69.)+.63*blot(side,y-45.,1.81,21.))
        pressure+=.71*blot(x-u,d+4.,9.,9.)
    z+=top*(sinew+.89*vein)
    return np.clip(top*vein,.0,1.),top*pressure


def palm(p):
    # Map the three long creases on the side seen by the victim. The
    # upper two turn towards the index, the lower one cups the thumb.
    x,y,z=p.T
    palm=step(-2.,-12.,z)*step(48.,37.,abs(x))
    upper=y-81.+.29*x-.008*x*x+1.31*np.cos(.16*x)
    middle=y-66.+.45*x+.006*x*x+1.3*np.sin(.23*x)
    lower=x+3.+.016*(y-33.)**2-1.16*np.cos(.21*y)
    cuts=(blot(upper,x-9.,2.19,36.)+.87*blot(middle,x+8.,2.1,37.)+
          .97*blot(lower,y-51.,2.26,31.)*step(9.,24.,y)*step(85.,70.,y))
    cuts+=.61*blot(x-13.+.13*y+2.*np.sin(y*.12),y-42.,1.83,33.)
    cuts+=.56*blot(y-5.+.008*x*x,x,2.04,25.)+.67*blot(y+4.+.12*x,x,2.13,27.)
    cuts+=.66*blot(y-34.+x*.24,x-24.,1.73,14.)
    cuts=np.minimum(cuts,1.23)*palm
    z+=1.73*cuts-2.1*palm*(blot(x+21.,y-34.,13.,27.)+blot(x-26.,y-48.,11.,26.))
    return cuts


def nails(q):
    # Taper on both sides, a chipped free edge and a black crescent.
    for j,(a,axis) in enumerate(zip(TIP,AXIS)):
        n=unit(np.cross([1.,0.,0.] if j else [0.,0.,-1.],axis))
        if not j: n=unit([-.77,-.45,.46])
        u=unit(np.cross(axis,n))
        length=[25.,29.,34.,26.,24.][j]
        m=19
        phi,t=np.meshgrid(np.arange(m)*2*pi/m,np.linspace(0.,1.,17))
        v,w=np.cos(phi),np.sin(phi)
        raw=length*t-5.-(1.8*np.cos(phi-.57*j)+1.7*np.sin(2.*phi+4.*j))*t**5
        size=[5.6,4.74,4.89,4.76,3.97][j]
        cross=v*(size*(1.-.62*t**2.5))
        height=.51+1.55*w-1.72*v*v-(5.6 if not j else 9.5)*t**3
        height+=.21*np.cos(phi*7.)*step(.1,.7,t)
        pos=a+raw[...,None]*axis+cross[...,None]*u+height[...,None]*n
        pos[:,:,2]+=.119*(pos[:,:,1]-BASE[j+1,1])
        col=mix([87,58,47],[23,20,23],step(.04,.79,t))
        col=mix(col,[141.,119.,89.],step(.84,.991,t+.071*np.sin(phi*3.))*.75)
        col=mix(col,[72,22,17],step(.14,.0,t)*.8)
        col=shade(col,1.+.18*np.cos(phi*7.)-.31*np.cos(8.7*t))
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
    weight=web_weights(p,f,digit)
    knuckle=BASE[digit]
    z+=np.maximum(0,y-knuckle[:,1])*.119*weight
    x+=np.clip(y-54.,0.,39.)*.055*step(0.,-59.,x)*step(90.,75.,y)
    # Extend only the forearm loops. Veins and scars continue across
    # the wrist; the animation rig starts above this area.
    sweep=step(-18.,-87.,y)
    x[:]=x*(1.+.42*sweep)+5.*sweep
    z[:]=z*(1.+.56*sweep)-sweep*9.
    y+=np.minimum(0.,y+21.)*3.86
    vein,pressure=dorsum(p)
    folds=palm(p)
    r=y-knuckle[:,1]
    bone=(1.-step(1.,2.,np.abs(digit-3)))*4.
    ends=step(11.,67.,r)
    shaft=step(0.,18.,r)
    hinge=np.maximum.reduce([blot(r-2,z-10,8.,14.),blot(r-37.,z,6.,13.),blot(r-62.,z+5.,6.,13.)])*weight
    sunken=blot(x+6.,y-60.,26.,31.)*step(3.,15.,z)
    dry=step(55.,82.-bone,r)*weight
    tone=shade([148.,143.,127.],.91+tint(p,.22)+tint(p*.36,.14))
    tone=mix(tone,[45.,64.,69.],.75*vein+sunken*.19)
    tone=mix(tone,[97.,48.,39.],np.maximum(.73*hinge,pressure))
    tone=mix(tone,[68.,38.,33.],.69*folds)
    tone=mix(tone,[85.,42.,45.],ends*shaft*weight*.55)
    tone=mix(tone,[38.,30.,33.],dry*.88)
    crease=step(.61,1.,np.cos(.83*r+.41*np.sin(x+.34*z)))*hinge
    tone=shade(tone,1.-.35*crease)
    tone=mix(tone,[62.,34.,32.],.88*step(-5.,-119.,y))
    tone[nail]=[69.,52.,45.]
    colour=shade(tone,occlusion(p,f,19.,20))
    q.add(p,f,colour,SKIN,joints(digit,weight))
    nails(q)
    return q

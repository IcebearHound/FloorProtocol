"""The front rank of the drowned car, at the density of a window.
Three silhouettes, lower subdivision of the same adult skull, separate
corneas, enamel, open mouths and a shared layer of soaked wool.
"""
from math import pi,sin,cos
import numpy as np
from clay import (Clay,Z,SKIN,HORN,LIP,EYE,GLINT,SACK,GOLD,THREAD,HAIR,
                  INK,CORD,grid,step,shade,mix,spline,blot,tint)
from portrait import head,surface
from tailor import Bolt,TEA,BRASS

PETROL=[35,52,51]
KELP=[54,72,61]
SEA=[92,107,86]
TAR=[26,25,23]
BLOOD=[63,30,32]


def cataract(q,s,variant):
    # The two catchlights blink on the drum of the car. A low-diameter
    # limbus and a wet inner corner survive the layer of condensation.
    r=18.8
    centre=np.array([s*38.,25.2,65.9])
    cuts=np.array([.002,.132,.215,.249,.377,.413,.589,.854,1.393,2.51])
    a,b=np.meshgrid(np.arange(16)*pi/8.,cuts)
    d=np.sin(b)
    pos=centre+r*np.stack((np.cos(a)*d,np.sin(a)*d,np.cos(b)+.038*step(.52,.0,b)),axis=2)
    pupil=[13,16,19] if not (variant==2 and s>0) else [92,94,88]
    colour=mix(pupil,[95,95,74],step(.21,.255,b))
    colour=mix(colour,[192,186,146],step(.39,.42,b))
    colour=mix(colour,[73,39,31],step(.45,1.31,b))
    colour=shade(colour,(.9+.088*np.cos(a*13.))*(1.-.66*step(26.,34.,pos[:,:,1])))
    q.add(pos,grid(len(cuts),16)[:,::-1],colour.reshape(-1,3),EYE)
    q.oval(centre+[-2.8,3.,19.3],[1.67,1.46,.69],[222,207,150],GLINT,6,4)
    t=np.linspace(-1.,1.,14)
    x=17.6*t
    for sign in [-1,1]:
        y=1.62*t+sign*(8.+variant*.92)*(1.-t*t)**.71
        z=np.sqrt(np.maximum(0.,r*r-x*x-y*y))
        edge=centre+np.column_stack((s*x,y,z))
        skin=np.stack([edge,edge+[0.,sign*9.,-6.],edge+[0.,sign*14.,-14.]])
        q.add(skin,grid(3,len(t),False)[:,::sign*int(s)],
              np.repeat([[97,53,43],[48,42,44],[37,32,29]],len(t),axis=0),SKIN)


def enamel(q,variant):
    rng=np.random.default_rng(8054+variant*9)
    for i in range(16):
        if i in [[2,13,14],[9],[4,5,8,10]][variant]: continue
        s=i%8-3.5
        x=s*9.1
        y=-64. if i<8 else -81.
        z=89.-.022*x*x
        length=rng.uniform(7.,14.)*(1. if i<8 else -.79)
        path=[[x,y+length*1.33,z-3.],[x,y+length*.24,z],[x,y-length*.7,z+1.],
              [x+rng.uniform(-2.,2.),y-length,z-.82]]
        tooth=shade([168,155,118],np.array([.22,.54,.98,.78])*rng.uniform(.83,1.12))
        q.cord(path,[5.2,5.36,4.86,3.64],tooth,HORN,6,.82,
               [0.,1.8,0.] if i<8 else [3.,-57.,-14.])
    for jaw in [0,1]:
        a=np.linspace(-31.,31.,16)
        gum=np.column_stack((a,a*a*.006-55.-32.*jaw,78.-.034*a*a))
        q.cord(gum,7.4,BLOOD,LIP,6,.66,[3.,-57.,-14.] if jaw else [0.,1.8,0.])
    if variant==1:
        for i in range(7):
            t=np.linspace(0.,1.,8)
            x=(i-3.)*6.
            y=-59.+i%3*3.6
            path=np.column_stack((x+sin(i*6.7)*t*12.,y-t*35.,96.-.012*x*x+np.sin(t*pi)*8.))
            q.cord(path,.89,TEA if i%2 else BLOOD,THREAD,4,offset=t[:,None]*[1.,-57.,-14.])


def worn(q,variant,sample):
    # Open in back below the crop: the crowd continues below the sill.
    coat=[PETROL,[52,47,46],[48,50,44]][variant]
    throat=Bolt([[-312,83,93,-37],[-225,69,74,-38],[-154,55,71,-36],
                 [-117,58,64,-46],[-42,72,61,-31]],7.,4.4)
    throat.cut(q,[86,76,63],18,9,kind=SKIN)
    if variant!=1:
        for j in range(1+variant):
            throat.trim(q,.341+j*.085,1.84,BLOOD if j else TEA,THREAD,1.9,tilt=.043,count=24)
    skirt=[-181,-217,-176][variant]
    jacket=Bolt([[-1177,153,136,-71],[-597,147,143,-69],[-402,213,167,-64],[-328,198,157,-57],
                 [-275,145,131,-49],[-242,91,97,-43],[skirt,84,87,-47]],17.,7.4,15.,4.3)
    def damp(c,a,t,v):
        colour=mix(c,TAR,.68*step(.67,.32,t))
        return mix(colour,SEA,.52*step(.909,.987,t))
    jacket.cut(q,coat,32,23,damp)
    jacket.trim(q,.966,3.1,SEA,THREAD,3.6,tilt=.022,count=41)
    for side in [-1.,1.]:
        h=np.linspace(.11,.917,24)
        angle=side*(.19+[.43,.22,.62][variant]*step(.31,.91,h)+.089*np.cos(h*16.+variant))
        if variant==1: angle+=.57*step(.33,.95,h)-.22
        facing=jacket.surface(angle[None]+side*np.linspace(-.067,.138,4)[:,None],h[None],7.3)
        dye=KELP if variant!=1 else [74,61,49]
        q.add(facing,grid(4,len(h),False)[:,::-int(side)],dye,SACK)
        q.cord(facing[0]+Z*2.,2.76,TEA if variant else SEA,THREAD,4)
        q.cord(facing[-1],1.96,TAR,THREAD,4)
    for j in range(4):
        at=jacket.surface(.016 if variant!=1 else .57*step(.33,.95,.688-j*.13)-.22,.688-j*.13,4.)
        q.oval(at,[7.6,7.6,6.1],BRASS if variant!=1 else KELP,GOLD,7,4)
        q.oval(at+Z*5.4,[3.1,3.1,1.1],TAR,INK,5,3)
    if variant==0:
        # A sunken sailor's cap, peak forced up by the glass.
        bill=Bolt([[61,104,122,-25],[88,113,135,-22],[124,144,153,-9],
                   [154,133,141,-14],[171,92,111,-17],[178,2,3,-18]],11.,6.7,11.,8.)
        bill.cut(q,KELP,32,14)
        q.oval([0.,177.,-18.],[12.,7.,12.],PETROL,SACK,9,5)
        bill.trim(q,.13,4.7,[116,95,52],GOLD,4.6,count=43)
        bill.trim(q,.178,2.6,TAR,SACK,4.2,count=43)
        bill.trim(q,.538,2.7,PETROL,SACK,2.9,count=43)
        a,t=np.meshgrid(np.linspace(-1.4,1.4,17),np.linspace(0.,1.,4))
        visor=np.stack(((92.+29.*t)*np.sin(a),72.-22.*np.cos(a)**2*t+9.*np.sin(a),
                        (119.+49.*t)*np.cos(a)-16.),axis=2)
        q.add(visor,grid(4,17,False),TAR,INK)
        q.cord(visor[-1],2.37,TEA,THREAD,4)
        q.oval([-11.,103.,132.],[19.,17.,7.],BRASS,GOLD,13,7)
        q.oval([-11.,103.,138.],[14.,13.,3.1],TEA,GOLD,12,6)
        for j in range(4):
            h=5.+(j%3)*1.74
            x=j*4.4-18.
            q.cord([[x-3.,103.-h,140.],[x,103.,142.],[x+2.,103.+h,140.]],1.26,TAR,INK,5)
    elif variant==1:
        # The thin points cling to the cheeks; the rest of the bob is
        # still suspended as if the doors had not drained.
        rng=np.random.default_rng(191)
        for side in [-1.,1.]:
            for i in range(10):
                z=82.-21.*i
                s=side*rng.uniform(.85,1.15)
                path=[[7.*s,155.-.0011*z*z,z*.57],[67.*s,132.,z*.91],[95.*s,81.,z],
                      [101.*s,-19.,z+1.],[116.*s,-123.,z-11.],[129.*s,-232.+56.*cos(i),z+3.]]
                t=np.linspace(.0,1.,12)
                line=spline(path,t)
                line[:,0]+=3.4*np.sin(16.*t+i)
                q.cord(line,16.-15.62*t**3,[35-4*(i%3),24,23],HAIR,5,.53)
                if i<6:
                    line[:,0]+=9.81*side+3.14*np.sin(t*14.+i)
                    line[:,2]+=8.43
                    line[:,1]-=33.*t
                    q.cord(line,2.44-2.23*t,TAR,HAIR,4)
                if i<4:
                    st=spline([[18.*side,149.,56.],[59.*side,109.,87.],[71.*side,33.,82.],
                               [73.*side,-59.,101.],[62.*side,-151.,122.]],t)
                    st[:,0]+=6.*np.sin(t*12.+i*3.14)+6.*side*i
                    q.cord(st,1.11-.96*t,[35,28,29],HAIR,4)
            for i in range(8):
                t=np.linspace(0.,1.,12)
                x=side*(6.+6.*i+18.*t+2.5*np.sin(11.*t+i))
                y=143.-t*(91.+i*14.+19.*cos(i*8.))
                st=np.array([sample(x0,y0,2.3) for x0,y0 in zip(x,y)])
                q.cord(st,(5.-4.7*t)*(.98 if i%2 else .47),TAR,HAIR,4)
    else:
        # One mangled spectacle; the second lens has been punched out.
        for s in [-1.,1.]:
            a=np.linspace(0.,pi*2.,27)
            z=101.+3.4*np.sin(a)
            y=13. if s>0. else 26.
            frame=np.column_stack((s*43.+34.*np.cos(a),y+28.*np.sin(a),z-11.*s*np.cos(a)))
            q.cord(frame,2.13,[98,73,48],GOLD,5)
            q.cord([[76.*s,y,89.],[95.*s,y+1.,51.],[103.*s,32.,-24.]],2.,TEA,GOLD,4)
        q.cord([[-11.,26.,112.],[0.,28.,117.],[10.,12.,112.]],2.3,TEA,GOLD,6)
        for i in range(4):
            a=i*1.57+.432
            q.cord([[-27.,29.,111.],[-31.+9.*cos(a),30.+7.*sin(a),111.],
                    [-38.+21.*cos(a),26.+22.*sin(a),106.]],.76,SEA,CORD,4)


def commuter(data,variant):
    q=head(data,"commuter")
    skin,f,c,kind,d=q.parts[0]
    x,y,z=skin.T
    jowl=step(18.,73.,z)*blot(abs(x)-47.,y+73.,38.,58.)
    socket=step(12.,66.,z)*blot(abs(x)-37.,y-22.,39.,26.)
    # Keep the eyes in their sockets even on the heavier skull.
    skin[:,0]+=np.sign(x)*jowl*[-4.,-8.,14.][variant]
    skin[:,1]+=jowl*[-9.,5.,-16.][variant]
    skin[:,2]+=jowl*[-5.,-7.,4.][variant]
    c=c*[.91,1.03,.964]
    c=mix(c,[34,33,32],np.minimum(1.,.49*socket+.25*jowl))
    if variant==2:
        a=step(75.,138.,y)
        c=mix(c,[89,99,85],a*.89)
        c=shade(c,1.-.32*a*np.cos(.27*y+np.sin(.116*x))**4)
    else:
        c=mix(c,TAR,step(64.,88.,y+.0043*x*x))
    c=shade(c,.91+tint(skin,.161))
    for s in [-1.,1.]:
        lid=step(32.,76.,z)*blot(x-35.*s+3.*np.sin(.12*y),y+6.,4.+variant,62.)
        c=mix(c,[33,31,25],.81*lid)
        cataract(q,s,variant)
    q.parts[0]=(skin,f,c,kind,d)
    enamel(q,variant)
    worn(q,variant,surface(skin,f))
    return q


def cuff(number):
    q=Clay()
    # A passenger's sleeve disappears into the dark between the shoulders.
    # The short dry variant is the packing sleeve of the returned parcel.
    packing=number==0
    cloth=[112,66,43] if packing else PETROL
    if packing:
        profile=[[-334,21,17,-7],[-306,65,64,0],[-264,84,72,0],[-225,81,77,1],
                 [-168,67,64,0],[-131,64,62,-3],[-87,52,44,-6],[-58,45,39,-4]]
    else:
        profile=[[-426,82,81,-14],[-313,77,71,-8],[-268,67,64,-21],[-222,74,71,-8],
                 [-204,79,72,-9],[-163,65,63,-11],[-138,49,45,-7],[-116,38,34,-5]]
    coat=Bolt(profile,11.,6.4,9.,4.7,.3*number)
    coat.cut(q,cloth,36,38)
    coat.lap(q,lambda t: .72+.63*t,.068,.94,.079,cloth,kind=SACK,depth=4.,marks=True,count=29)
    if packing:
        # Overlapping strips of receipts, cinched down under a wax seal.
        for j in range(8):
            start=.112+.099*j
            a,t=np.meshgrid(np.linspace(-2.27,4.1,37),np.linspace(start,start+.081,7))
            roll=coat.surface(a,t+.036*np.cos(a+j*.73),3.21+.81*np.sin(65.*t))
            colour=[126,38,27] if j in (1,6) else [192,160,111]
            q.add(roll,grid(7,37,False),shade(colour,1.+tint(roll.reshape(-1,3),.233)),SACK)
            q.cord(roll[-1],.92,TEA,THREAD,5)
        at=coat.surface(.19,.57,6.)
        q.oval(at,[16.,17.,7.],[128,33,23],LIP,15,9)
        q.oval(at+Z*5.,[11.,12.,4.],[79,28,21],LIP,14,7)
        return q
    # Pull the gathered wool under a turned leather facing. Even the
    # fourth tally has a bare strip of leather on either side of it.
    band=Bolt([[-151,58,55,-8],[-145,68,65,-7],[-96,57,52,-5],
               [-78,49,45,-5],[-73,35,32,-4]],10.,2.21,1.5,2.4)
    rings=[.64,.50,.43,.365][:number]
    def wear(c,a,t,p):
        distance=np.min([abs(t-mark-.016*np.sin(a)) for mark in rings],axis=0)
        return shade(c,.62+.34*step(.015,.06,distance)+.137*np.sin(a*17.+t*5.))
    band.cut(q,[59,48,39],58,41,wear)
    for mark in rings:
        band.trim(q,mark,2.36,[178,129,62],GOLD,lift=1.14,tilt=.016,count=54)
    band.trim(q,.212,2.35,KELP,THREAD,count=54)
    band.trim(q,.784,1.63,TAR,THREAD,count=54)
    for i in range(37):
        a=i*2.*pi/37.
        q.cord(band.surface(a+np.linspace(-.045,.045,4),.266,1.45),.75,[105,85,63],THREAD,4)
    at=band.surface(1.04,.605,3.)
    q.oval(at,[8.,9.,7.],BRASS,GOLD,10,6)
    for j in [-1.,1.]:
        q.oval(at+[6.,j*2.4,4.],[1.3]*3,TAR,INK,5,4)
    return q

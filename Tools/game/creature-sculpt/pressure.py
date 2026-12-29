"""Moving inner mechanisms seated inside last_service's flood and kiln.
The base eel's lip is at +333 mm. The metalwork lives in the local frame
of the moving inspection iris, not the boiler wall.
"""
from math import pi,cos,sin
import numpy as np
from clay import (Clay,Z,HORN,LIP,GOLD,INK,GLINT,CORD,PITH,
                  step,mix,shade,spline,grid,tint)

SCAR=[89,32,31]
MOUTH=[41,19,24]
GUM=[118,56,49]
BONE=[173,159,124]
BLACK=[39,31,28]
IRON=[76,71,62]
BRASS=[144,93,57]
EMBER=[235,94,31]


def papilla():
    # The tooth roots of the adult lamprey are *fixed*. The secondary
    # pharynx can rotate inside them without dragging the lips along.
    q=Clay()
    rng=np.random.default_rng(1345)
    n,m=31,248
    a,u=np.meshgrid(np.arange(m)*2.*pi/m,np.linspace(0.,1.,n))
    fold=np.sin(a*31.+u*1.4+.71*np.sin(5.*a))
    veins=np.cos(a*103.+5.*u+np.sin(6.*a)*1.7)
    pleat=np.sin(33.*u+.79*np.sin(a*25.)+1.8*fold)
    knots=(fold*5.3+1.66*pleat+1.11*veins+2.44*np.cos(14.*a-u))
    # Curl around the brass-coloured ridge below the old teeth. A thin
    # transition to the scaly hide leaves no smooth tyre outside the gums.
    rim=step(.52,1.,u)
    r=228.+77.*u+knots*.47+9.*np.sin(rim*2.29)
    z=345.+36.*np.sin(u*3.58)+knots+3.8*np.sin(u*21.3)+16.*np.sin(rim*3.94)-58.*rim**5
    skin=np.stack((np.cos(a)*r,np.sin(a)*r*.932,z),axis=2)
    retract=step(.871,.19,u)
    motion=np.stack((retract*9.1*np.cos(a),retract*11.3*np.sin(a),
                     retract*(13.+3.4*fold+2.*pleat)),axis=2)
    c=mix([68,21,29],[163,81,69],step(.11,.69,u))
    c=mix(c,[53,51,37],step(.63,.99,u))
    grain=tint(skin.reshape(-1,3),.131).reshape(n,m)
    c=shade(c,.79+.037*knots+.11*veins+.05*pleat+grain)
    q.add(skin,grid(n,m)[:,::-1],c.reshape(-1,3),LIP,motion.reshape(-1,3))
    # Capillaries terminate in pits, never in an even necklace of beads.
    for j in range(53):
        index=rng.integers(0,m)
        row=np.arange(rng.integers(6,16),rng.integers(21,28))
        col=(index+np.rint(1.29*np.sin(.46*row+j)+.12*row).astype(int))%m
        t=np.linspace(0.,1.,len(row))
        q.cord(skin[row,col]+Z*.77,rng.uniform(.78,1.71)*(.66+.31*np.sin(pi*t)),
               [66,18,33] if j%3 else [132,68,61],LIP,5,offset=motion[row,col])
        if j%4==3:
            root=skin[row[0],index]
            delta=motion[row[0],index]
            q.oval(root,[4.,4.9,6.5],[146,77,57],LIP,10,6,delta)
            q.oval(root+Z*5.8,[1.78,1.79,1.4],MOUTH,PITH,7,5,delta)
    # Threads caught on the rim go taut as the throat jumps out.
    for j in range(14):
        i=rng.integers(0,m)
        v=(i+rng.integers(16,33))%m
        t=np.linspace(0.,1.,15)
        fall=np.sin(t*pi)[:,None]*[0.,-rng.uniform(3.,24.),rng.uniform(15.,29.)]
        snag=mix(skin[8,i],skin[9,v],t)+fall
        slack=mix(motion[8,i],motion[9,v],t)+fall*.54
        q.cord(snag,1.86-1.29*np.sin(pi*t),[147,105,87],CORD,6,offset=slack)
    return q


def grinder():
    q=Clay()
    rng=np.random.default_rng(15691)
    # Inside-out second pharynx. The little teeth slide past each other
    # on alternating folds as the throat pushes out and shuts.
    m,n=142,58
    t=np.linspace(0.,1.,n)
    a,b=np.meshgrid(np.arange(m)*2*pi/m,t)
    profile=spline([[7.,145.],[67.,165.],[92.,218.],[127.,267.],[143.,305.],
                    [157.,326.],[174.,298.],[185.,276.]],t)
    relief=(7.*np.sin(a*17.+b*4.)+2.6*np.cos(a*51.+b*12.)+2.7*np.cos(a*42.-b*6.))
    r=profile[:,0,None]+relief*step(.08,.31,b)
    z=profile[:,1,None]+1.62*relief+4.*np.sin(22.*a+11.*b)
    ring=np.stack([r*np.cos(a),r*np.sin(a)*.931,z],axis=2)
    gain=step(.12,.72,b)*step(.99,.72,b)
    d=np.stack([-23.*np.cos(a)*gain,-36.*np.sin(a)*gain,143.*gain+40.*step(1.,.31,b)],axis=2)
    c=mix(MOUTH,GUM,step(.13,.72,b))
    c=shade(c,.83+relief*.024+.103*np.sin(49.*a-6.*b))
    q.add(ring,grid(n,m)[:,::-1],c.reshape(-1,3),LIP,d.reshape(-1,3))
    q.oval([0.,0.,139.],[56.,48.,21.],MOUTH,PITH,26,18,[0.,0.,46.])
    for row in range(3):
        n=27-5*row
        for j in range(n):
            a=(j+.47*row+rng.uniform(-.24,.23))*2*pi/n
            u=np.array([cos(a),.93*sin(a),0.])
            v=np.array([-sin(a),cos(a),0.])
            size=rng.uniform(6.6,13.2)
            length=rng.uniform(34.,77.)*(1.-row*.17)
            start=(160.-28.*row)*u+(316.-57.*row)*Z
            delta=np.array([-22.*cos(a),-33.*sin(a),162.-46.*row])
            t=np.linspace(0.,1.,13)
            path=spline([start-Z*11.,start+Z*19.,start-u*length*.32+Z*34.,
                         start-u*length*.87+Z*47.+v*7.,start-u*length+Z*39.+v*11.],t)
            r=size*(.89+.23*np.sin(5.*t))*(1.-.974*t**1.8)
            c=mix(SCAR,BONE,step(.09,.79,t))
            c=shade(c,.81+.155*np.sin(26.*t+j)+.092*np.cos(j*3.))
            hook=delta+(t[:,None]**1.55)*(-.54*length*u+Z*12.+v*11.)
            q.cord(path,r,c,HORN,8,.76,hook)
            if not row:
                q.oval(start,[size*1.42,size*1.37,18.],GUM,LIP,9,6,delta)
                if j%3==0:
                    free=start-u*67.-Z*58.
                    d=mix(delta,delta*.51,t)
                    q.cord(mix(start+Z*23.,free,t),2.3-1.44*np.sin(pi*t),[134,87,71],CORD,5,offset=d)
    return q


def damper():
    q=Clay()
    # An asymmetric set of scorched diaphragm leaves. Individual blades
    # rotate around actual rivets; the orange slit stays behind the steel.
    n=19
    for j in range(n):
        phase=2.*pi*j/n
        h=18.+2.3*cos(j*2.47)
        u,v=np.meshgrid(np.linspace(-1.,1.,9),np.linspace(0.,1.,25))
        theta=phase-.28*v-.28*v*v+.221*u*(1.-.48*v)
        r=418.-v*216.+np.cos(pi*u)*v*17.
        z=261.+118.*v+9.*np.sin(pi*v)+h*u+7.*np.cos(2.*u)
        points=np.stack([np.sin(theta)*r,np.cos(theta)*r,z],axis=2)
        folded=theta-.61*v
        distance=r-v*(131.+12.*sin(j*.91))
        hot=np.stack([distance*np.sin(folded),distance*np.cos(folded),z+125.*v],axis=2)
        tinting=mix([112.,83.,62.],[39.,27.,25.],step(.0,.91,v))
        col=shade(tinting,.91+.18*np.cos(13.*u+v*19.)+.12*np.cos(v*32.))
        d=hot-points
        q.add(points,grid(25,9,False)[:,::-1],col.reshape(-1,3),GOLD,d.reshape(-1,3))
        for lane in [0,2,7,8]:
            c=[BRASS,BLACK,EMBER,IRON][[0,2,7,8].index(lane)]
            q.cord(points[:,lane]+Z*4.,3.1 if lane!=8 else 5.5,c,GLINT if lane==7 else GOLD,6,
                   offset=d[:,lane])
        q.cord(points[-1],5.5,BRASS,GOLD,7,offset=d[-1])
        for i in [4,9]:
            pin=points[i,4]+Z*7.
            q.oval(pin,[12.,12.,9.],IRON,GOLD,10,7,d[i,4])
            q.oval(pin+Z*6.2,[5.7,5.7,4.],BLACK,INK,7,5,d[i,4])
    for i in range(4):
        a=np.linspace(0.,2.*pi,114)
        r=391.+i*8.
        loc=np.column_stack([r*np.cos(a),r*np.sin(a),np.full_like(a,278.-5.*i)])
        q.cord(loc,6.9 if i%2 else 4.3,EMBER if i==1 else IRON,GLINT if i==1 else GOLD,8)
    return q

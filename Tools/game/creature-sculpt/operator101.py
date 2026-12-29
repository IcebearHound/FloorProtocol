"""The caller behind the series of apartment doors.

An old switchboard contact holds the face at an angle. The mouthpiece,
wire, brass sockets and cuffs are geometry, even at the last landing.
Coordinates are measured up from the tile, not the middle of the door.
"""
import numpy as np
from math import pi,cos,sin
from clay import (Clay,X,Y,Z,SKIN,LIP,SACK,TAPE,CORD,THREAD,INK,GOLD,
                  step,mix,shade,unit,tint,spline,grid)
from portrait import head,surface
from tailor import Bolt,BRASS,TEA

WAX=[39,28,25]
OAK=[64,44,33]
CLOTH=[35,34,34]
EDGE=[61,54,46]
CARMINE=[119,33,23]
OXIDE=[80,58,36]
PULP=[162,135,89]
TAR=[18,15,19]
TILT=.504
ORIGIN=np.array([94.,1657.,0.])
NECK=np.array([[cos(TILT),-sin(TILT),0],[sin(TILT),cos(TILT),0],[0.,0.,1.]])*1.093
CAP=np.array([0.,-89.,107.])
PULL=np.array([0.,-15.,5.])


def arc(x,y,z,r,h=None,m=53):
    a=np.linspace(0.,pi*2.,m)
    return np.stack((x+r*np.cos(a),y+(r if h is None else h)*np.sin(a),np.full_like(a,z)),axis=1)


def blind(q):
    p,f,_,_,_=q.parts[0]
    sample=surface(p,f)
    # The horizontal black mark breaks into three taut wet tapes. Both
    # eyes can be seen through the tears. The upright cut crosses the nose.
    def press(x,y):
        z=sample(x,y,1.6)[2]
        eye=max(.0,1.-((abs(x)-38.)/26.)**2-((y-25.)/18.)**2)
        return np.array([x,y,max(z,59.+28.*np.sqrt(eye))])
    for part in [0,1]:
        a,t=np.meshgrid(np.linspace(-1.,1.,13),np.linspace(-1.,1.,86))
        if part==0:
            x=t*85.
            y=28.+a*(8.-np.sin(11.*t))+t*6.+1.41*np.sin(t*18.)
            # Each side pulls away to expose a sliver of cornea.
            flare=np.exp(-((abs(x)-38.)/13.)**2)*5.8
            y+=np.sign(a)*flare
        else:
            y=t*94.+45.
            x=6.2*a-.043*y-.022*t+1.71*np.sin(t*6.)
        v=np.array([press(i,j) for i,j in zip(x.ravel(),y.ravel())]).reshape(x.shape+(3,))
        v[:,:,2]+=1.1*np.sin(9.*a)+.35*np.cos(72.*t+a)+3.1+part*5.
        folds=.74+.26*np.cos(a*12.-t*4.)+.21*np.sin(84.*t+4.*a)
        col=shade(WAX,folds)
        # Cut two slits right through the horizontal band, including its
        # weave. No alpha, flat eyeball or drawn-on pupil behind it.
        f=grid(len(t),13,False)[:,::2*part-1]
        if part==0:
            xx=x.ravel()[f].mean(1)
            aa=a.ravel()[f].mean(1)
            f=f[(np.abs(aa)>.22)|(np.abs(np.abs(xx)-38.)>15.)]
        q.add(v,f,col.reshape(-1,3),SACK)
        for k in [0,-1]:
            q.cord(v[:,k]+Z*1.2,.79,CARMINE if k==0 else TEA,THREAD,5)
        for j in range(4,83,6):
            centre=v[j,6]
            if not part and abs(abs(centre[0])-39.)<21.: continue
            seam=v[j].copy()
            seam[:,2]+=2.36
            seam[0,2]-=4.; seam[-1,2]-=4.
            q.cord(seam,1.07,OXIDE,GOLD,6)
    for s in [-1.,1.]:
        points=[]
        for j in range(21):
            a=np.array(sample(s*(62.+j*.99),34.-j*1.01,4.7))
            points.append(a+[.8*sin(j),.5*cos(j),0.])
        q.cord(points,1.54,CARMINE,THREAD,6)
        at=points[15]
        q.oval(at,[7.1,6.2,4.9],BRASS,GOLD,12,9)
        q.oval(at+Z*3.7,[3.7,3.7,3.4],TAR,INK,10,7)
        for i in range(7):
            t=np.linspace(0.,1.,14)
            path=spline([at,[s*(81.+i),26.-i*4.,81.],[s*(95.-i),-14.,67.],
                         [s*(81.+8.*cos(i*2.)),-65.-i*4.,63.]],t)
            q.cord(path,1.24-.73*t,TEA if i%2 else WAX,THREAD,5)
    # A flared brass speaker retained behind the lower incisors.
    q.oval(CAP-Z*21.,[21.,25.,21.],TAR,INK,26,15,PULL)
    for j in range(4):
        line=arc(CAP[0],CAP[1],CAP[2]-j*5.,24.-j*3.1,26.-j*3.1)
        q.cord(line,2.3 if j else 3.18,BRASS if j%2==0 else OXIDE,GOLD,7,offset=PULL)
    for j in range(-2,3):
        l=18.-j*j*2.27
        a=CAP+X*6.95*j
        q.cord([a-Y*l-Z*2.,a+Z*2.,a+Y*l-Z*2.],1.66,TEA,GOLD,7,offset=PULL)
    for j in range(10):
        a=CAP+X*cos(.628*j)*24.+Y*sin(.628*j)*26.+Z*3.4
        q.oval(a,[1.65]*3,WAX,INK,7,4,PULL)
    for i in range(4):
        centre=CAP+[0.,-18.-i*1.6,1.+i*4.]
        q.cord(arc(*centre,6.-.31*i,m=21),1.73,BRASS if i%2==0 else WAX,GOLD,6,offset=PULL)


def coil(q):
    inside=(CAP+[0.,-24.,16.])@NECK.T+ORIGIN
    pocket=np.array([-121.,1234.,138.])
    t=np.linspace(0.,1.,518)
    cable=spline([inside,inside+[18.,-66.,25.],[174.,1349.,177.],
                  [143.,1197.,181.],[21.,1159.,173.],[-109.,1176.,152.],pocket],t)
    a=pi*84.*t
    size=11.3*step(.08,.24,t)*step(.982,.86,t)
    radial=unit(np.cross(Z,np.gradient(cable,axis=0)))
    path=cable+size[:,None]*(np.cos(a)[:,None]*Z+np.sin(a)[:,None]*radial)
    delta=mix(.766*PULL@NECK.T,[0.,0.,0.],step(.0,.91,t))
    delta[:,0]-=23.*np.sin(pi*t)
    delta[:,1]-=12.1*np.sin(pi*t)
    q.cord(path,3.2,WAX,INK,7,offset=delta)
    q.cord(path+Z*2.27,.89,[87,41,26],THREAD,4,offset=delta)
    q.oval(pocket-Z*18.,[26.,29.,24.],OAK,INK)
    q.oval(pocket,[16.,19.,6.],TEA,GOLD)
    q.cord(arc(*pocket,14.,17.),2.4,BRASS,GOLD,7)
    q.oval(pocket+Z*5.,[8.,11.,6.4],TAR,INK)
    for s in [-1.,1.]:
        start=np.array([s*51.,12.,-71.])@NECK.T+ORIGIN
        t=np.linspace(0.,1.,43)
        line=spline([start,[s*73.+33.,1536.,-88.],[s*76.,1451.,-26.],
                     [s*85.,1373.,78.],[s*79.,1354.,130.]],t)
        q.cord(line,4.6,CARMINE,CORD,8)
        q.cord(line+X*5.2,2.19,OXIDE,CORD,6)
        q.oval(line[-1]-Z*18.,[12.,12.,20.],OAK,SACK)
        q.oval(line[-1],[7.,7.,4.],OXIDE,GOLD,11,7)
        q.oval(line[-1]+Z*4.1,[3.2,3.2,1.8],CARMINE,LIP,9,6)


def ticket(q):
    # Perforations, punch slots and the same three figures as the door.
    a,t=np.meshgrid(np.linspace(-1.,1.,15),np.linspace(0.,1.,34))
    def plane(x,y):
        return np.stack((-121.+x+4.*np.sin(.071*y),1417.-y,
                         147.+.028*y+6.4*np.sin(y*.112)+1.7*np.sin(.077*x+y*.01)),axis=-1)
    p=plane(a*34.,161.*t+step(.93,1.,t)*np.cos(a*35.)*1.8)
    c=shade(PULP,.86+.11*np.sin(t*43.)+.07*np.cos(13.*a))
    q.add(p,grid(34,15,False)[:,::-1],c.reshape(-1,3),TAPE)
    for j in range(12):
        y=28.+6.*j
        x=np.linspace(-21.,15.+7.*sin(j*9.),19)
        q.cord(plane(x,np.full_like(x,y))+Z*1.3,.82 if j%3 else 1.54,CARMINE if j==0 else TEA,INK,4)
    a=np.linspace(.0,pi*2.,28)
    q.cord(plane(9.*np.cos(a),126.+15.*np.sin(a))+Z*1.84,2.75,WAX,INK,6)
    for s in [-1.,1.]:
        t=np.linspace(0.,1.,18)
        q.cord(plane(np.full_like(t,s*21.),112.+29.*t)+Z*1.53,2.8,WAX,INK,6)
        for i in range(12):
            y=14.+i*11.
            q.oval(plane(s*31.,y)+Z*1.7,[1.4,2.1,.92],OAK,INK,6,4)
    q.oval(plane(0.,11.)+Z*3.,[7.8,6.7,4.3],BRASS,GOLD,10,8)
    q.cord([[-121.,1411.,126.],[-121.,1434.,137.],[-120.,1431.,161.],[-120.,1407.,158.]],
           2.4,TEA,GOLD,7)


def telephone(q):
    # An actual bend in the neck leads to the left ear, with bakelite
    # separators in the overlapping bandage below the clamp.
    neck=Bolt([[1362,81,94,-18],[1447,72,79,-22],[1509,66,69,-24],
               [1571,67,68,-17],[1621,61,61,-14],[1667,54,53,-19]],
              19.,5.7,0.,2.1)
    lower=Clay()
    neck.cut(lower,[98,76,57],42,34,kind=SKIN)
    for j in range(9):
        neck.trim(lower,.413+.048*j,4.2,WAX if j%3 else TEA,THREAD,tilt=.057,slope=j*.72)
    for j in range(4):
        a,t=np.meshgrid(np.linspace(-pi,pi,56),np.linspace(.0,1.,9))
        b=.487+j*.087+.075*t+.043*np.sin(a+j*.97)
        line=neck.surface(a,b,6.+1.4*np.sin(t*22.))
        dye=shade([112,85,59],.73+.18*np.cos(31.*t)+.26*np.sin(23.*a+6.*t))
        lower.add(line,grid(9,56,False),dye.reshape(-1,3),TAPE)
        lower.cord(line[0],1.07,TEA,THREAD,5)
    p,f,c,k,d=lower.layers()
    p[:,0]+=84.*step(1486.,1676.,p[:,1])
    q.add(p,f,c,k)
    # A line runs all the way from the jaw to the insulated plugs.
    for j in range(3):
        t=np.linspace(0.,1.,36)
        line=spline([[23.,1652.,14.],[-21.-j*4.,1590.,42.],[-68.-j*6.,1554.,64.],
                     [-125.-j*8.,1523.,14.],[-151.-j*4.,1487.,-14.]],t)
        q.cord(line,3.4,CARMINE if j==0 else WAX,CORD,6)


def sleeves(q,s):
    upper=Bolt([[789,51,52,17],[848,58,59,14],[947,55,58,-5],[1021,59,52,-12],
                [1057,51,59,-17],[1087,68,68,-14],[1157,58,71,-11],[1253,61,79,-13],
                [1352,72,87,-16],[1413,75,81,-17],[1454,53,67,-26],[1476,8,13,-24]],
               13.,7.6,6.,5.,.4*s)
    sleeve=Clay()
    upper.cut(sleeve,CLOTH,36,56)
    upper.lap(sleeve,lambda t: .28*s+.29*np.sin(7.*t),.023,.89,.089,EDGE,SACK,5.,True,39)
    for j in range(5):
        upper.trim(sleeve,.019+.021*j,4.6,TEA if not j else EDGE,THREAD,3.8,count=42)
    for j in range(3):
        loc=upper.surface(-.36*s,.094-j*.027,9.)
        sleeve.oval(loc,[5.4,5.4,6.7],TEA,GOLD,9,5)
    p,f,c,k,d=sleeve.layers()
    p[:,0]+=s*(275.-(p[:,1]-789.)*.079-45.*step(1290.,1484.,p[:,1]))
    q.add(p,f,c,k)


def suit(q):
    telephone(q)
    coat=Bolt([[345,211,177,-42],[447,214,172,-39],[613,201,147,-36],
               [924,176,131,-15],[1049,167,134,-13],[1152,173,129,-13],
               [1291,196,139,-15],[1372,216,138,-17],[1439,224,121,-15],
               [1483,177,106,-11],[1516,86,106,0],[1556,78,93,-11]],
              18.,10.73,46.,6.7)
    def dye(c,a,t,p):
        side=np.cos(a)
        c=shade(c,.79+.32*side+.326*np.cos(17.*a+t*5.)**3+.096*np.cos(58.*t+5.*a))
        return mix(c,[67,52,37],step(.08,.0,t)*.84)
    coat.cut(q,CLOTH,88,81,dye)
    for i in range(2):
        coat.trim(q,.904+i*.08,3.51 if i else 4.6,EDGE if i else TEA,THREAD,3.1,count=61)
    coat.lap(q,lambda t:-.182+.542*step(.54,.773,t)-.478*step(.779,.94,t),.08,.96,
             .082,EDGE,SACK,6.,True)
    for j in range(6):
        t=.838-j*.068
        a=-.182+.542*step(.54,.773,t)-.478*step(.779,.94,t)
        loc=coat.surface(a,t,11.)
        q.oval(loc,[9.8,9.8,5.7],TEA,GOLD,11,6)
        q.oval(loc+Z*4.4,[4.7,4.7,3.2],WAX,INK,9,5)
    for s in [-1.,1.]:
        # The weights at the bottom of the strips graze the hem.
        coat.lap(q,lambda t:s*(.762+.235*np.sin(t*7.+1.3)),.054,.729,.036,EDGE,THREAD,5.2)
        a=np.linspace(0.,1.,38)
        sleeves(q,s)
        for j in range(11):
            t=np.linspace(0.,1.,33)
            k=s*(j-5.)
            z=34.+32.*sin(4.27*j)
            line=spline([[s*268.+k*7.,825.,z],[s*283.+k*5.,722.,z+13.],
                         [s*303.+k*3.,488.,z+34.],[s*341.+k*5.,293.+89.*sin(j*4.5),z+57.]],t)
            line[:,0]+=7.*np.sin(9.*t+j)
            pull=step(.0,.94,t)[:,None]*[s*19.*cos(j),24.,33.*sin(j+2.)]
            q.cord(line,(7.6-6.3*t)*(1.+.12*np.sin(t*21.)),EDGE if j%3 else WAX,TAPE,5,.3,pull)
            if j%3==1:
                q.cord(line+Z*2.6,1.11,TEA,THREAD,4,offset=pull)
        # A pair of worn shoes underneath the coat, not an open tube.
        shin=spline([[s*92.,479.,-28.],[s*104.,311.,-44.],[s*119.,113.,-31.],
                     [s*126.,71.,-8.]],a)
        q.cord(shin,44.+10.*a+4.71*np.sin(a*51.),WAX,SACK,17,.91)
        boot=Bolt([[2.,58.,122.,29.],[14.,61.,125.,31.],[29.,59.,118.,30.],
                   [57.,54.,104.,24.],[84.,54.,71.,-14.],[114.,51.,58.,-33.],[127.,52.,58.,-33.]],9.,3.,0.,.72)
        unit=Clay()
        boot.cut(unit,WAX,36,24,kind=INK)
        boot.trim(unit,.14,4.1,TAR,INK,2.)
        p,f,c,k,d=unit.layers()
        q.add(p+X*126.*s,f,c,k,d)
    for j in range(42):
        a=j*.1496
        at=coat.surface(a,.012)
        t=np.linspace(.0,1.,12)
        line=at+np.column_stack((np.sin(t*7.+j)*4.,-t*(11.+62.*sin(j*2.)**2),12.*t))
        q.cord(line,1.64-1.21*t,EDGE,THREAD,4)
    ticket(q)


def caller(data):
    skull=head(data,'caller')
    blind(skull)
    p,f,c,k,d=skull.layers()
    q=Clay()
    # A little space at rest lets the telephone membrane show in the O.
    q.add((p+.234*d)@NECK.T+ORIGIN,f,c,k,d@NECK.T*.766)
    suit(q)
    coil(q)
    return q

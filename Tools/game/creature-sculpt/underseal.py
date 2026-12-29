"""The moving second mouths under the operators' uniforms.
Dimensions match the seams of the receiver, the camera and the seven tags.
"""
import numpy as np
from math import pi,sin,cos
from clay import (Clay,X,Y,Z,HORN,SKIN,PITH,LIP,CORD,THREAD,GOLD,step,mix,shade,
                  compact,spline,unit,grid,tint,occlusion)

TISSUE=[91.,31.,37.]
CAVITY=[22.,13.,20.]
ENAMEL=[173.,145.,101.]


def aperture():
    q=Clay()
    m=112
    profile=np.array([[.2,-10.],[24.,-9.],[31.,-.1],[35.,11.],[36.,18.],[38.,21.],
                      [39.,19.],[41.,21.],[43.,16.],[47.,13.],[49.,9.],[53.,-1.],[57.,-6.]])
    v=spline(profile,np.linspace(0.,1.,34))
    a,r=np.meshgrid(np.arange(m)*2*pi/m,v[:,0])
    wrinkle=.53*np.sin(31.*a+.27*r)+1.11*np.sin(14.*a+.21*r)+1.9*np.sin(7.*a)
    rr=r+step(8.,29.,r)*wrinkle
    z=v[:,1,None]+step(25.,43.,r)*(1.29*wrinkle+1.7*np.cos(54.*a))
    p=np.stack([rr*np.cos(a),rr*np.sin(a)*.814,z],axis=2)
    col=mix(CAVITY,TISSUE,step(31.,37.,r))
    col=mix(col,[35.,24.,27.],step(40.,52.,r))
    col=shade(col,.86+.087*wrinkle+.15*np.sin(43.*a))
    q.add(p,grid(len(v),m)[:,::-1],col.reshape(-1,3),LIP)
    for i in range(36):
        a=i*2.4
        rad=53.+21.*(.5+.5*sin(i*.717))
        def pos(s,offset,h):
            return [s*cos(a+offset),s*sin(a+offset)*.81,h]
        t=np.linspace(0.,1.,13)
        loc=spline([pos(37.,0.,14.),pos(46.,.04,17.),pos(56.,-.049,8.),pos(rad,.12,-5.)],t)
        q.cord(loc,(1.-.94*t)*(1.92+.87*sin(i)),[101,52,44] if i%4 else [57,26,31],CORD,5)
    return q


def rack(data):
    q=Clay()
    # One uneven row on a ridged gum. Distort different incisors, canines
    # and molars from the study rather than repeating a cone.
    p,f,fs=data['teeth']
    roots=[163,162,161,160,159,171,185,173,174,175,176,177]
    for i in range(17):
        a=(i-8)/8.
        sample=roots[round((1.-a)*5.5)]
        v,tri,_=compact(p,f[fs==sample])
        v-=(v.max(0)+v.min(0))*.5
        v/=np.ptp(v,axis=0)
        h=.5-v[:,1]
        pull=1.-.914*h**2.4
        length=33.+11.*cos(7.48*i)+(16. if i in [3,12] else 0.)
        v[:,0]=v[:,0]*15.*pull-.097*a*length*h+3.7*sin(i)*h
        v[:,2]=v[:,2]*13.*(.23+pull)+8.*np.sin(pi*h)-h*5.
        v[:,1]=9.-h*length
        v+=[a*96.,4.-23.*a*a+1.9*cos(6.*i),19.-23.*a*a+3.*sin(5.8*i)]
        c=mix([75.,33.,28.],ENAMEL,step(.21,.75,h))
        c=shade(c,(.87+.12*cos(5.14*i)+tint(v,.147)))
        q.add(v,tri,c,HORN)
    t,a=np.meshgrid(np.linspace(-1.,1.,110),np.arange(29)*2*pi/29)
    swell=np.cos(t*49.)*1.93+np.cos(t*115.)*.94
    r=12.8+swell+1.3*np.sin(7.*a+t*11.)
    patch=np.stack([103.*t,11.-22.*t*t+r*np.sin(a),14.-22.*t*t+r*np.cos(a)],axis=2)
    col=mix(TISSUE,CAVITY,.57*step(.45,.94,np.sin(a)))
    col=shade(col,.79+.049*swell+.108*np.sin(3.*a))
    q.add(patch,grid(29,110,False),col.reshape(-1,3),LIP)
    for i in range(14):
        x0=90.*cos(i*.65)
        t=np.linspace(0.,1.,15)
        p=np.column_stack([x0-3.71*np.sin(4.*t+i),4.-24.*(x0/100.)**2-(7.+17.*sin(i)**2)*t,27.-(x0/100.)**2*23.+t])
        q.cord(p,1.2*(1.-.92*t**.3),[116,72,64],CORD,5)
    return q


def feeler():
    q=Clay()
    t=np.linspace(0.,1.,36)
    knots=[[0.,0.,0.],[3.,-8.,19.],[9.,-21.,48.],[17.,-19.,81.],[7.,9.,109.],[-7.,32.,126.],[-16.,41.,139.]]
    path=spline(knots,t)
    r=spline([[4.2],[9.1],[6.7],[4.7],[3.8],[3.1],[.23]],t)[:,0]
    c=mix([118,41,41],[37,17,22],step(.32,.84,t))
    q.cord(path,r,shade(c,.86+.18*np.cos(t*93.)),LIP,16,.71)
    for i in range(6):
        a=2.*pi*i/6.+t*9.4
        fringe=path+r[:,None]*np.column_stack([np.cos(a),.71*np.sin(a),t*0.])
        q.cord(fringe,r*.13,[139.,73.,58.] if i%2 else [64.,23.,33.],CORD,5)
    for j in range(6,27,2):
        v=path[j]
        q.cord(spline([v,v+Y*r[j],v+[5.,r[j]*1.9,-.7]],np.linspace(0.,1.,6)),
               np.linspace(1.84,.17,6),[126,92,60],HORN,5)
    return q


def corners():
    q=Clay()
    for s in [-1.,1.]:
        for i in range(16):
            x=s*(62.+2.85*i)
            z=11.+12.*sin(4.7*i)
            t=np.linspace(-1.,1.,25)
            path=np.column_stack([x-11.*s*(1.-t*t)+4.1*np.sin(t*3.+i),
                                  57.*t,z+4.*np.cos(t*4.+i)])
            c=shade([97,32,31],.84+.21*np.cos(15.*t+i))
            q.cord(path,1.2+.86*cos(i)+2.63*(t**4),c,CORD,6)
    return q

"""Knit hoods worn by the two masked officers; a real opening for the eyes."""
import numpy as np
from geometry import Surface, ease, quads


def hood(fit, skin):
    # Compress the ear under the fabric. The nose and jaw need more room
    # than the temples, particularly below the rolled edge of the opening.
    x,y,z = skin.p.T
    x *= 1. - .14 * ease(67.,88.,abs(x))*ease(60.,20.,abs(z-fit.head_z))
    a = np.linspace(-np.pi,np.pi,97)[None]
    height = np.array([-207,-190,-178,-163,-151,-139,-126,-116,-106,-94,-81,
                       -66,-51,-39,-28,-22,-19,-16,-13,-9,0,9,13,16,19,22,
                       29,39,52,64,78,91,102,111,117,120,121])[:,None].astype(float)
    levels = [-207,-157,-132,-110,-90,-66,-35,-13,0,25,52,64,78,91,102,111,117,120,121]
    rx = np.interp(height,levels,[37,75,69,68,72,76,86,88,88,86,84,80,72,62,50,36,24,13,.01])
    front = np.interp(height,levels,[38,49,58,84,108,112,111,102,99,100,95,89,78,69,54,43,27,14,0])
    back = np.interp(height,levels,[49,89,87,87,90,96,100,106,108,109,105,97,89,77,64,47,30,14,0])
    width = 11.*(np.cos(a)**2)*ease(-64.,-38.,height)*ease(7.,-17.,height)*np.exp(-(a/.29)**2)
    opening = ease(.83,.43,abs(a))
    hem = (1.-ease(14.,21.,abs(height)))*ease(.83,.64,abs(a))
    y = height + (np.sign(height)*4.+2.5)*opening*hem
    y += 8.*np.exp(-(a/.19)**2)*ease(-36.,-12.,height)*ease(1.,-12.,height)
    # Soften the corners by curving the columns that bound the opening.
    low = ease(-70.,-158.,height)
    y -= 11.*np.cos(a)*low
    delta = 1.55*np.sin(3.*a+height*.19)*ease(-100.,-140.,height)
    xp = (rx*fit.scale_x+delta)*np.sin(a)
    width += 15.*np.exp(-((height+94.)/23.)**2 - (a/.55)**2)
    # Tuck the knit behind the shirt rim, covering the throat.
    base = ease(-125.,-159.,height)
    radius = fit.aperture(a)+4.-19.*ease(-165.,-193.,height)
    xp += base*(radius*np.sin(a)-xp)
    depth = (front-back)*.5 + ((front+back)*.5+delta)*np.cos(a)
    depth += base*(radius*np.cos(a)-depth)
    y -= 15.*base*np.cos(a)
    p = np.stack([xp,y,depth+width+(fit.neck_z-fit.head_z)*low],axis=-1)
    uv = np.stack([np.broadcast_to(a*80.,xp.shape),y],axis=-1)
    dist = np.maximum(abs(a)*80.-np.pi*80.*10/48,abs(height)-16.)
    a_rim = ease(.41,.66,abs(a))*ease(.80,.65,abs(a))
    y_rim = ease(5.,16.,abs(height))*ease(28.,16.,abs(height))
    p[:,:,0] *= 1.-a_rim*y_rim*.046
    p[:,:,1] -= np.sign(height)*a_rim*y_rim*4.2
    p[:,:,2] += 1.8*ease(6.,0.,abs(dist))
    color = np.stack([ease(1.,6.,abs(dist)),.66+.3*ease(-112.,-33.,y),.45+0.*xp,.0*xp],axis=-1)
    tri = quads(*xp.shape)
    # Preserve the edge loops at +/- 16 mm and 10 angular segments.
    tri = tri[dist.ravel()[tri].max(1)>0.0001]
    p = p.reshape(-1,3)
    weight = fit.rigid(len(p))
    base = ease(-95.,-145.,p[:,1])
    weight[:,fit.head] = 1.-base
    weight[:,fit.chest] = base
    return Surface(fit.position(p),tri,weight,uv.reshape(-1,2),np.zeros((len(p),2)),color.reshape(-1,4))

"""Cut vinyl for the three reception areas. Routes on the maps and on the
terrazzo use the same centre lines. No per-arrow scene objects or bodies.
"""
from fixtures import *

HEIGHT=.005
WIDTH=.108
SHEETS={
    'outpatient': [('vinyl_hall',4),('vinyl_outpatient',2)],
    'diagnostics':[('vinyl_lab',4)],
    'inpatient':  [('vinyl_inpatient',4)],
}


def ribbon(tint, a, b, width=WIDTH, end=None):
    axis=(b-a).normalized()
    across=V((-axis.z,0,axis.x))
    grid(M,tint,(1,1),lambda u,v: a.lerp(b,u)+across*(v-.5)*mix(width,end or width,u))


def dart(tint,mid,f):
    across=V((-f.z,0,f.x))
    # Keep the two vinyl colours on one plane, meeting on the V cut.
    cuts=[(-.104,0),(-.084,.091),(-.007,.091),(.104,0)]
    for (a,x),(b,y),colour in zip(cuts,cuts[1:],(tint,bone,tint)):
        def point(u,v):
            t=1-abs(2*v-1)
            return mid+f*mix(a+t*x,b+t*y,u)+across*(v-.5)*WIDTH
        grid(M,colour,(1,2),point)


def turn(tint,at,enter,leave,r):
    # Sweep both edges about one centre. No overlapped strips or holes at
    # the tangent. Leave enough straight line to read the next arrow.
    centre=at-enter*r+leave*r
    def point(u,v):
        c,s=cos(u*Q),sin(u*Q)
        forward=enter*c+leave*s
        return centre+(enter*s-leave*c)*r+V((-forward.z,0,forward.x))*(v-.5)*WIDTH
    grid(M,tint,(8,1),point)


def trail(tint,path,branch):
    start,*points=[V((x,HEIGHT,z)) for x,z in path]
    # The first run leaves the printed panel; each spur butts up to the
    # side of a straight run. Neither sits on top of other vinyl.
    if branch: start+=(points[0]-start).normalized()*(WIDTH/2)
    else: start=points.pop(0)
    for i,p in enumerate(points):
        f=(p-start).normalized()
        last=i==len(points)-1
        if last:
            tip=min(.289,(p-start).length*.69)
            end=p-f*tip
        else:
            nxt=points[i+1]-p
            r=min(.32,(p-start).length*.47,nxt.length*.37)
            end=p-f*r
        # A short white dart on the longer runs repeats the direction for
        # people joining from a side passage. Butt joints rather than layers.
        if (end-start).length>2.15:
            mid=start.lerp(end,.56)
            ribbon(tint,start,mid-f*.104)
            dart(tint,mid,f)
            start=mid+f*.104
        ribbon(tint,start,end)
        if last:
            ribbon(tint,end,p,.293,.002)
        else:
            g=nxt.normalized()
            turn(tint,p,f,g,r)
            start=p+g*r


def lay(level):
    for x,z,q in level.lines:
        with at((x,HEIGHT,z),(0,q*Q,0)):
            paving('Art_vinyl_wait',WHITE,O,(1.583,.242))
    sheets=SHEETS[level.name]
    assert sum(n for key,n in sheets)==len(level.routes)
    strips=iter(level.routes)
    for key,n in sheets:
        for row in range(n):
            route=next(strips)
            x,z,w,h=route['stamp']
            with at((x,HEIGHT,z),(0,pi if level.index else 0,0)):
                paving('Art_'+key,WHITE,O,(w,h),(.004,(row+.018)/n,.996,(row+.982)/n))
            for i,path in enumerate(route['paths']):
                trail(route['tint'],path,i>0)

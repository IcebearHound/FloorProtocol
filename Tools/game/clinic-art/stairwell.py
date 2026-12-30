"""Concrete half-turn, one storey. All stations are measured from the
landing, not from the face of the first riser. Y up, rear is -Z.
"""
from fixtures import *
from plan import CORE

stone='CastStone'
porcelain='a0bdaf'
plaster='d7d7c2'
nosings='ebcd7b'
paint='325956'
grip='854931'
shoe='456d6a'
run=CORE['front']-CORE['turn']
step=run/CORE['count']
rise=CORE['rise']
half=rise*CORE['count']
outside=CORE['half']-.061
inside=.071
centre=(outside+inside)*.5
full=outside-inside
wall_rail=outside-.116
post=inside+.041
slope=half/run


def surface(t,h,color,back,high,finish=stone):
    # Walk towards -Z. A section edge swept across the run. A single
    # anticlockwise upper face per band; never stack a decal on a tread.
    grid(finish,color,(1,1),lambda u,v:((u-.5)*full,mix(high,h,v),-mix(back,t,v)))


def flight():
    # Half goings against flat floors balance the difference between
    # the smooth walking surface and the steps (+/- 80 mm at an edge).
    def landing(t,k,y):
        surface(t,y,'b9c1b6',k,y)
        for s in BOTH:
            grid(stone,'98aa9e',(1,1),lambda u,v:
                 (s*full*.5,mix(slope*mix(k,t,u)-.201,y,v),-mix(k,t,u)),reverse=s<0)
    landing(0.,step*.5,0.)
    for i in range(CORE['count']):
        t=(i+.5)*step
        k=min(t+step,run)
        top=(i+1)*rise
        # Square, flush brass edge, twin reeded rubber bars. One full dark
        # riser before the half landing is visible from the opposite run.
        surface(t,top-rise,'849b93',t,top-.012)
        surface(t,top-.012,'667472',t+.012,top,S)
        surface(t+.012,top,nosings if i in (0,9) else 'e5d6a5',t+.056,top)
        surface(t+.056,top,'4a5955',t+.062,top)
        surface(t+.062,top,'a6aea1',t+.069,top)
        surface(t+.069,top,'515b55',t+.075,top)
        surface(t+.075,top,'bac4b9',k,top)
        for s in BOTH:
            grid(stone,'87978f',(1,1),lambda u,v:
                 (s*full*.5,mix(slope*mix(k,t,u)-.201,top,v),-mix(k,t,u)),reverse=s<0)
    surface(run,half-.201,'d4d1bc',0.,-.201)
    # Clear the exposed light well, including the visible low end of
    # the return and the top edge beside the gallery.
    surface(0.,-.201,shoe,0.,0.)
    surface(run,half,'b0b2a8',run,half-.201)

    # The outer side is always -X in walking order. The dado follows the
    # slope and turns horizontally exactly at the half-storey.
    for low,high,tone in [(-.065,.143,shoe),(.143,1.102,porcelain),
                          (1.102,1.121,paint),(1.121,1.134,cream),(1.134,1.163,paint)]:
        grid(M,tone,(1,1),lambda u,v:(centre-outside,slope*run*u+mix(high,low,v),-run*u))
    rail=centre-wall_rail
    for f in (.094,.368,.632,.906):
        z=-run*f
        h=.956+half*f
        rod(S,zinc,(centre-outside,h-.123,z),(rail,h-.123,z),.016,8)
        rod(S,gray,(centre-outside-.008,h-.123,z),(centre-outside+.009,h-.123,z),.047,12,True)
        rod(S,zinc,(rail,h-.123,z),(rail,h,z),.016,8)
    rod(G,grip,(rail,.956,0),(rail,half+.956,-run),.041,12,True)

    # Inboard posts are anchored through individual treads. Nothing stands
    # on the slant in the void. Closely spaced pickets under a wooden cap.
    x=centre-post
    for i in range(2*CORE['count']):
        dist=step*(i*.5+.707)
        if dist>run: break
        bottom=(i//2+1)*rise
        h=dist*slope+1.035
        thick=i%4==0 or i==2*CORE['count']-2
        width=.046 if thick else .017
        box(M,paint,(x,(bottom+h)/2,-dist),(width,h-bottom,width))
        if thick:
            box(S,seam,(x,bottom+.022,-dist),(.077,.044,.085))
            box(M,'cbb788',(x,h-.129,-dist),(.049,.028,.049))
    for h in (.159,.897,1.012):
        line(M,paint,(x,h,0),(x,half+h,-run),.031,.029)
    rod(G,grip,(x,1.046,0),(x,half+1.046,-run),.046,12,True)
    for h in (0.,half):
        z=0. if not h else -run
        box(M,paint,(x,h+.52,z),(.049,1.04,.049))
        box(S,gray,(x,h+.029,z),(.089,.057,.094))
        ball(G,grip,(x,h+1.046,z),.046,10,6)


def landing():
    # Continuous, wall-to-wall turning floor, not another riser.
    front=CORE['turn']
    rear=CORE['rear']+.061
    depth=front-rear
    box(stone,'b7c2b4',(0,half-.1005,(front+rear)/2),(outside*2,.201,depth))
    for low,high,tone in [(0.,.143,shoe),(.143,1.102,porcelain),(1.102,1.121,paint),
                          (1.121,1.134,cream),(1.134,1.163,paint)]:
        h=half+(high+low)/2
        panel(M,tone,(0,h,rear),(2*outside,high-low))
        for s in BOTH:
            with at((outside*s,h,(front+rear)/2),(0,-s*Q,0)):
                panel(M,tone,O,(depth,high-low))
    # Continuous rail at the nosing and a broad radiused return on the
    # painted side. Avoid projecting a sharp end over either circulation path.
    h=half+1.046
    cable(G,grip,[(-post,h,front),(-post,h,front-.094),(0,h,front-.167),
                   (post,h,front-.094),(post,h,front)],.046,12,smooth=4)
    h=half+.956
    for s in BOTH:
        x=s*wall_rail
        rod(G,grip,(x,h,front),(x,h,rear+.273),.041,12)
        cable(G,grip,[(x,h,rear+.273),(x,h,rear+.119),(x-.157*s,h,rear+.119)],.041,12,smooth=4)
        for z in (rear+.391,front-.306):
            rod(S,zinc,(x,h,z),(x,h-.12,z),.016)
            rod(S,zinc,(x,h-.12,z),(outside*s,h-.12,z),.016)
    rod(G,grip,(-wall_rail+.157,h,rear+.119),(wall_rail-.157,h,rear+.119),.041,12)
    for x in (-1.47,-.515,.515,1.47):
        rod(S,zinc,(x,h,rear+.119),(x,h-.12,rear+.119),.016)
        rod(S,zinc,(x,h-.12,rear+.119),(x,h-.12,rear),.016)
    # Inset dividing strip around the vulnerable leading edge.
    for s in BOTH:
        for t in (0.,.042):
            box(M,paint,(s*centre,half+.0019,front-.197-t),(full-.113,.004,.02))


def switchback():
    with at((-centre,0,CORE['front'])): flight()
    with at((centre,half,CORE['turn']),(0,pi,0)): flight()
    landing()


def top_rail():
    # At 3F the slot above the outgoing flight ends with a real guard.
    # The adjacent slot stays open for descent.
    for i in range(14):
        x=(i/13-.5)*1.798
        w=.055 if i in (0,6,13) else .021
        box(M,paint,(x,.536,0),(w,1.073,w))
        if i in (0,6,13): box(S,zinc,(x,.032,0),(.097,.064,.097))
    for y in (.136,.871,1.031):
        box(M,paint,(0,y,0),(1.824,.039,.039))
    rod(G,grip,(-.927,1.079,0),(.945,1.079,0),.048,12,True)
    for s in BOTH: ball(G,grip,(.929*s,1.079,0),.047,12,6)

"""Half-metre circulation survey written with the set, not sampled per client.

Opening a door cannot open a hole in another storey. Local addresses are
(2*x,2*z) on the physical floor, offset by 256 columns per slab. The only
cross-floor links are the toe of each returning flight. All distances, turns
and A* heuristics still use three-dimensional positions, never these IDs.
"""
from collections import defaultdict
from math import sin, cos, floor, ceil

STEP = ((1,0),(0,1),(1,1),(-1,1))
RADIUS = .301
WITHHELD = {'F1','F2','F2 井道','F2 底坑','07-乙','电话交换室','废弃风道','身份待核验室'}
LIMITS = {'A 主梯':(1,3),'W 西梯':(1,3),'C 梯':(2,3),'D 梯':(2,3),'E 检修梯':(2,3),'07-乙':(3,4)}


def intersects(b,x,z,r):
    u,v,a,h,c,s=b
    dx,dz=x-u,z-v
    gap=max(0.,abs(dx*c-dz*s)-a)
    if gap>=r:return False
    return gap**2 + max(0.,abs(dx*s+dz*c)-h)**2 < r*r


def clearance(d):
    blocks=defaultdict(list)
    def reserve(x,z,w,h,yaw):
        c,s=cos(yaw),sin(yaw)
        dx=(abs(c)*w+abs(s)*h)*.5+RADIUS
        dz=(abs(s)*w+abs(c)*h)*.5+RADIUS
        for i in range(floor((x-dx)*2),ceil((x+dx)*2)+1):
            for j in range(floor((z-dz)*2),ceil((z+dz)*2)+1):
                blocks[i,j].append((x,z,w*.5,h*.5,c,s))

    for role,(x,y,z),(w,h,size),rot in d.solids:
        if role in ('slab','beam','landing','soffit','flight','rail','divider'):continue
        if y+h/2<.04 or y-h/2>1.77:continue
        reserve(x,z,w,size,rot[1])
    # Hinges present a wing wall at their stop, not at their closed position.
    # Keep feet off its arc-end plane even when the door is open.
    for door in d.motions.values():
        x,_,z=door['pos']
        a=door['rotation']
        if door['kind']=='fold':
            for side in (-1,1):
                u=side*(door['width']*.5-.085)
                zoff=door['fold']*door['width']*.125
                reserve(x+u*cos(a)+zoff*sin(a),z-u*sin(a)+zoff*cos(a),.18,door['width']*.25,a)
        for _,u,_,_,width,_,_,turn in door['leaves']:
            if not turn:continue
            side=-1 if turn<0 else 1
            pivot=u+(-1 if u<=0 else 1)*width/2
            along=(1 if u>0 else -1)*side*width/2
            reserve(x+pivot*cos(a)+along*sin(a),z-pivot*sin(a)+along*cos(a),.112,width,a)
    return blocks


def survey(d):
    if d.depth not in (1,2,3):return [],[]
    blocks=clearance(d)
    cells=set()
    rims={}
    bridges=[]
    for bay in d.rooms:
        if bay.title in WITHHELD:continue
        stair=LIMITS.get(bay.title)
        sign=-1 if bay.title=='E 检修梯' else 1
        for i in range(round(bay.l*2),round(bay.r*2)):
            for j in range(round(bay.t*2),round(bay.b*2)):
                x,z=i*.5,j*.5
                if stair:
                    u=(x-bay.x)*sign
                    v=z-bay.t if sign==1 else bay.b-z
                    # The rail ends before the turn but continues a short
                    # distance into the top and bottom landings.
                    if v<6.28:
                        if d.depth==stair[1] or abs(u)>2 or v<1.:continue
                        if v>=2.5 and abs(u)<1.:continue
                        if v==6. and u<0.:
                            rims[i,j]=sign
                            bridges.append((i,j,sign))
                    elif v<7.:
                        if abs(u)<1. or abs(u)>2:continue
                        if u<0. and stair[0]==d.depth:continue
                        if u>0. and stair[1]==d.depth:continue
                if any(intersects(ob,x,z,RADIUS) for ob in blocks.get((i,j),())):continue
                cells.add((i,j))
    def serial(x,z,deck=d.depth):
        return ((x-2*d.ox+128+(deck-1)*256)<<8)+(z-2*d.oz+96)

    graph=defaultdict(set)
    area=[]
    for u,v in sorted(cells):
        mask=0
        for n,(dx,dz) in enumerate(STEP):
            b=u+dx,v+dz
            if b not in cells:continue
            # On the descending lane this edge belongs to the NEXT slab.
            if dz and (rims.get((u,v))==1 or rims.get(b)==-1):continue
            if dx and dz and ((u+dx,v) not in cells or (u,v+dz) not in cells):continue
            obstacles=blocks.get((u,v),())
            if any(intersects(ob,(u+dx*q)*.5,(v+dz*q)*.5,.29)
                   for q in (.25,.5,.75) for ob in obstacles):continue
            mask |= 1<<n
            graph[u,v].add(b)
            graph[b].add((u,v))
        area.append((serial(u,v)<<4)|mask)
    # Suppress inaccessible slivers behind fixed cabinetry (also prevents
    # an AI nearest-cell query snapping an actor through a closed cabinet).
    queue=[(84,21) if d.depth!=1 else (84,88)]
    seen=set(queue)
    for pt in queue:
        for neighbor in graph[pt]-seen:
            queue.append(neighbor)
            seen.add(neighbor)
    available={serial(*p) for p in seen}
    for bay in d.rooms:
        if bay.title in WITHHELD:continue
        if not any(bay.l*2<u<bay.r*2 and bay.t*2<v<bay.b*2 for u,v in seen):
            raise ValueError((d.code,bay.title,"door schedule breaks circulation"))
    area=[word for word in area if word>>4 in available]
    pairs=[]
    for i,j,sign in bridges:
        assert (i,j) in seen
        pairs.extend([serial(i,j),serial(i,j+sign,d.depth+1)])
    return area,pairs

"""Static drawing → walkable faces. All coordinates in 5 cm ticks except Y.
Cut rectangles into maximal runs before triangulation; split both sides of a
shared edge at identical stations so the region never contains a T vertex.
"""
from collections import defaultdict
from math import floor,ceil
from plan import CORE

# Integer edges common to both gallery cuts and the 3D runs. A 50 cm
# setback keeps a capsule off the ends of the centre handrails at each turn.
MOUTH=round(CORE['front']*20)
BEND=round(CORE['turn']*20)
END=round(CORE['rear']*20)
HALF=round(CORE['half']*20)
SILL=MOUTH+10
UP=(-HALF+11,-11)
DOWN=(11,HALF-11)
MID_RISE=CORE['rise']*CORE['count']
PITCH=MID_RISE*2


def clear_areas(level):
    # The source actor moves on a 30 cm radius; leave additional room at rails.
    extents=(-231,-189,231,189)
    blocks=[]
    for x,z,w,d,h,y,label in level.solids+level.retained:
        if y>=1.98: continue
        pad=.346 if label=='wall' else .33
        blocks.append((floor(20*(x-w/2-pad)),floor(20*(z-d/2-pad)),
                       ceil(20*(x+w/2+pad)),ceil(20*(z+d/2+pad))))
    # Remove both runs even at the terminal floors. Their triangular
    # winding, collars and mid-landing are supplied below, not a straight
    # shortcut between the two galleries or a path under the return.
    blocks.append((-HALF-9,END-9,HALF+9,SILL))
    if not level.index:
        for s in (-1,1): blocks.append((s*220-20,-190,s*220+20,-180))
    left,top,right,bottom=extents
    stations=sorted({v for box in blocks+[extents] for v in box[1::2] if top<=v<=bottom})
    past={}
    spans=[]
    for low,high in zip(stations,stations[1:]):
        stop=left
        runs=[]
        for start,a,end,b in sorted(blocks+[(right,top,right,bottom)]):
            if a>=high or b<=low: continue
            if min(right,start)-stop>=2: runs.append((stop,min(right,start)))
            stop=max(stop,end)
        joined={}
        for l,r in runs:
            if (l,r) in past: row=past[l,r]; row[3]=high
            else: row=[l,low,r,high]; spans.append(row)
            joined[l,r]=row
        past=joined
    # A chair against a wall can leave a sliver. Keep only the network
    # reached from the front gallery, never artificial islands behind stock.
    seen={i for i,(l,a,r,b) in enumerate(spans) if l<=0<=r and a<=0<b}
    todo=list(seen)
    while todo:
        l,a,r,b=spans[todo.pop()]
        for i,(x,u,y,v) in enumerate(spans):
            if i in seen or not (a==v or b==u): continue
            if min(r,y)>max(l,x): seen.add(i);todo.append(i)
    return [row for i,row in enumerate(spans) if i in seen]


class Nav:
    def __init__(self):
        self.vertices={}
        self.triangles=[]
        self.visits=[]

    def point(self,x,z,y):
        key=(x/20.,round(y,4),z/20.)
        return self.vertices.setdefault(key,len(self.vertices))

    def strip(self,top,bottom):
        """Triangles face the same way as the indexed district polygons."""
        i=j=0
        while i<len(top)-1 or j<len(bottom)-1:
            if j==len(bottom)-1 or (i<len(top)-1 and top[i+1][0]<=bottom[j+1][0]):
                tri=(top[i],top[i+1],bottom[j]); i+=1
            else:
                tri=(top[i],bottom[j+1],bottom[j]); j+=1
            self.triangles.append(tuple(self.point(*p) for p in tri))

    def stair(self,y):
        # Climb on the left, make the whole turn on a level landing,
        # return on the right. The two mouths have exactly the same Z.
        def flight(xs,profile):
            for (z,h),(k,g) in zip(profile,profile[1:]):
                self.strip([(x,z,h) for x in xs],[(x,k,g) for x in xs])
        half=y+MID_RISE
        for route,height in [(UP,y),(DOWN,y+PITCH)]:
            flight(route,[(BEND-10,half),(BEND,half),(MOUTH,height),(SILL,height)])
        flight(UP+DOWN,[(END+10,half),(BEND-10,half)])

    def level(self,a):
        deck=a.index
        y=deck*PITCH+.08
        joins=defaultdict(set)
        spans=clear_areas(a)
        if deck: joins[SILL].update(DOWN)
        if deck<2: joins[SILL].update(UP)
        if not deck: joins[189].update((-31,29))
        for x,z,u,v in spans:
            joins[z].update((x,u))
            joins[v].update((x,u))
        def row(z): return [(x,z,y) for x in sorted(joins[z]) if l<=x<=r]
        for l,t,r,b in spans: self.strip(row(t),row(b))
        doors=[(x,z,k) for x,z,q,w,k,low,_ in a.doors if not low]
        doors.extend((x,z,caption) for x,z,q,caption in a.gates)
        if not deck: doors.extend([(-9.45,1.97,'outpatient'),(8.7,1.97,'emergency')])
        def reaches(x,z): return any(l<=20*x<=r and u<=20*z<=v for l,u,r,v in spans)
        # A printed arrow must describe a walkable trip, even halfway
        # around a counter. Sample every 5 cm against the same inset as the
        # visitor capsule. Endpoints remain just outside the door tracks.
        def check_path(path,label):
            for (x,z),(u,v) in zip(path,path[1:]):
                n=ceil(20*max(abs(u-x),abs(v-z)))
                for j in range(n+1):
                    assert reaches(x+(u-x)*j/n,z+(v-z)*j/n),(a.name,label,x,z,u,v)
        for route in a.routes:
            for path in route['paths']: check_path(path,route['label'])
        for kind,x,z,q,*_ in a.trims:
            if kind=='bars': check_path([(x-2.25,z),(x+2.25,z)],kind)
        for x,z,number,q in a.beds:
            dx,dz=((-1,0),(0,1),(1,0))[q]
            assert reaches(x+dx*1.72,z+dz*1.72),('bed foot',number)
        for x,z,name in doors:
            assert reaches(x,z),(deck+1,name,'no clear route',x,z)
            self.visits.append((x,y,z))
        for key,(_,stand,_) in a.stations.items():
            assert reaches(stand[0],stand[2]),(deck+1,key,'cannot stand')
        if not deck:
            # First two points belong to the existing street ramp. Resolve
            # their actual surveyed positions at attachment, not by ID.
            self.strip([(-31,189,y),(29,189,y)],[(-31,200.77,y),(29,200.77,y)])
        if deck<2: self.stair(y)

    def surface(self,levels):
        self.point(-31,200.77,.08)
        self.point(29,200.77,.08)
        for level in levels: self.level(level)
        p=list(self.vertices)
        owners=defaultdict(list)
        for n,(i,j,k) in enumerate(self.triangles):
            assert (p[j][0]-p[i][0])*(p[k][2]-p[i][2])>(p[j][2]-p[i][2])*(p[k][0]-p[i][0])
            for u,v in [(i,j),(j,k),(k,i)]: owners[min(u,v),max(u,v)].append(n)
        adj=defaultdict(set)
        for ids in owners.values():
            assert len(ids)<=2
            for i in ids: adj[i].update(ids)
        todo=owners[0,1].copy()
        seen=set(todo)
        while todo:
            new=adj[todo.pop()]-seen
            seen.update(new);todo.extend(new)
        assert len(seen)==len(self.triangles),(len(seen),len(self.triangles))
        return p,self.triangles


def numbers(values):
    return ', '.join(format(float(x),'.6f').rstrip('0').rstrip('.') for x in values)


def packed(name,rows):
    return name+'('+numbers(x for row in rows for x in row)+')'


def emit(levels, destination, shared, atlas=None):
    lines=['[gd_resource type="Resource" format=3]','','[resource]',
           'resource_name = "槐荫社区医院 · 2013 竣工图"']
    if atlas:
        shifts=[(atlas['queue'+str(n)][0]-atlas['queue0'][0],atlas['queue'+str(n)][1]-atlas['queue0'][1]) for n in range(5)]
        lines.append('metadata/calls = '+packed('PackedVector2Array',shifts))
    lines.append('metadata/core = {'+', '.join('"%s": %s'%(k,numbers([v])) for k,v in CORE.items())+'}')
    stations=[]
    for a in levels:
        for key,points in a.stations.items():
            stations.append('"'+key+'": ['+', '.join('Vector3('+numbers(v)+')' for v in points)+']')
        prefix='metadata/'+a.name+'_'
        if a.index:
            # Match each original lintel and label by its old quadrant.
            gates=[]
            for x,z,q,caption in a.gates:
                slot=(2 if z>0 else 0)+(1 if x>0 else 0)
                # Bed and therapy labels head the small duty card on the
                # jamb; diagnostic signs retain a full-width lintel.
                extra=', Vector3('+numbers(a.rosters[caption])+')' if a.rosters else ''
                gates.append('"%d": [Vector3(%s), "%s"%s]'%(slot,numbers((x,z,q)),caption,extra))
            assert len({(x>0,z>0) for x,z,q,c in a.gates})==4
            lines.append(prefix+'gates = {'+', '.join(gates)+'}')
        walls=[]
        for axis,c,low,high,cuts,retained in a.walls:
            if retained: continue
            openings=', '.join('Vector4('+numbers(cut)+')' for cut in cuts)
            walls.append('[%s, [%s]]'%('Vector4('+numbers([int(axis=='x'),c,low,high])+')',openings))
        lines.append(prefix+'runs = ['+',\n'.join(walls)+']')
        boxes=[]
        for x,z,w,d,h,y,name in a.solids:
            boxes.append('AABB('+numbers((x-w/2,y,z-d/2,w,h,d))+')')
        lines.append(prefix+'bodies = ['+',\n'.join(boxes)+']')
        lights=[]
        for x,y,z,r,e,c in a.lights:
            lights.append('[Vector3('+numbers([x,y,z])+'), '+numbers([r,e])+', "'+c+'"]')
        lines.append(prefix+'lights = ['+',\n'.join(lights)+']')
        poses=defaultdict(list)
        for key,x,z,q,y in a.modules:
            if key in shared: poses[key].append('Vector4('+numbers((x,y,z,q))+')')
        lines.append(prefix+'instances = {'+',\n'.join('"'+key+'": ['+', '.join(p)+']' for key,p in poses.items())+'}')
    lines.append('metadata/stations = {'+',\n'.join(stations)+'}')
    assert sorted(n for x,z,n,q in levels[-1].beds)==list(range(11,19))
    assert any(q==0 for x,z,n,q in levels[-1].beds),'06 needs one unrotated source bed'
    lines.append('metadata/beds = '+packed('PackedVector4Array',sorted(levels[-1].beds,key=lambda p:(p[3]!=0,p[2]))))
    nav=Nav()
    vertices,triangles=nav.surface(levels)
    lines.append('metadata/vertices = '+packed('PackedVector3Array',vertices))
    lines.append('metadata/triangles = '+packed('PackedInt32Array',triangles))
    lines.append('metadata/thresholds = '+packed('PackedVector3Array',nav.visits))
    destination.write_text('\n'.join(lines)+'\n',encoding='utf8',newline='\n')
    print(len(vertices),'stations;',len(triangles),'walk faces;',len(nav.visits),'interior doors')

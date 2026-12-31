"""Write editable Godot scene nodes; no imported IDs or .godot cache dependencies."""
from collections import defaultdict
from math import pi
from pathlib import Path
import json
from shop import GAME, FOLDER, dye
from drawing import coords, pencil
from egress import survey
from plates import NAMES

SECTION = GAME/'scenes/section'
ZERO=(0.,0.,0.)


def raw(v):
    return json.dumps(v,ensure_ascii=False,separators=(', ',': '))


def vec(v):
    return 'Vector3('+', '.join(str(pencil(x)) for x in v)+')'


def ident(v):
    return ''.join(c if c.isalnum() or c in '-_' else '_' for c in v)


def cols(v):
    return 'Color('+', '.join(str(pencil(c/255)) for c in bytes.fromhex(v))+', 1)'


class Scene:
    def __init__(self,dwg):
        self.dwg=dwg
        self.shapes={}
        self.draw={}
        self.immediate=set()
        self.ext=[]
        self.sub=[]
        self.nodes=[]
        self.taken=set()

    def source(self,value,stream):
        where='assets/last_service/'+value+'.glb'
        if value not in self.draw:
            if not (GAME/where).is_file(): raise FileNotFoundError(where)
            self.draw[value]='p%d'%len(self.draw)
        # Only fittings and fabric wait for the floor finish pass. The
        # residential registry needs the real door leaves at first bind.
        if stream:
            return f' instance_placeholder="res://{where}"'
        key=self.draw[value]
        if key not in self.immediate:
            self.ext.append(f'[ext_resource type="PackedScene" path="res://{where}" id="{key}"]')
            self.immediate.add(key)
        return f' instance=ExtResource("{key}")'

    def shape(self,size,hull):
        key=hull or coords(size)
        if key not in self.shapes:
            id='s%d'%len(self.shapes)
            self.shapes[key]='SubResource("'+id+'")'
            if hull:
                points=', '.join(str(n) for point in hull for n in point)
                self.sub.extend([f'[sub_resource type="ConvexPolygonShape3D" id="{id}"]',
                                 f'points = PackedVector3Array({points})',''])
            else:
                self.sub.extend([f'[sub_resource type="BoxShape3D" id="{id}"]','size = '+vec(size),''])
        return self.shapes[key]

    def put(self,k,v):
        self.nodes.append(k+' = '+str(v))

    def meta(self,**row):
        for k,v in row.items(): self.put('metadata/'+k,raw(v))

    def make(self,name,parent='.',at=ZERO,rot=ZERO,kind='Node3D',model=None,scale=(1.,1.,1.)):
        path=name if parent in ('', '.') else parent+'/'+name
        if path in self.taken: raise KeyError(path)
        self.taken.add(path)
        stream=self.dwg.code in ('B1','B2','B3','B4') and parent in ('Fabric','Details')
        source=self.source(model,stream) if model else ""
        t='' if model else f' type="{kind}"'
        base='' if not parent else f' parent="{parent}"'
        self.nodes.extend(['',f'[node name="{name}"{t}{base}{source}]'])
        if tuple(at)!=ZERO: self.put('position',vec(at))
        if tuple(rot)!=ZERO: self.put('rotation',vec(rot))
        if tuple(scale)!=(1,1,1): self.put('scale',vec(scale))
        return path

    def solid(self,name,parent,p,size,rot=ZERO,hull=None):
        self.make(name,parent,p,rot,'CollisionShape3D')
        self.put('shape',self.shape(size,hull))
        if parent.startswith('Bodies/'):
            role=parent.split('/')[1].rsplit('_',2)[0]
            if role in ['wall','glass','pocket','blank','bedhead']: self.meta(safe07_plan='wall')
            if role in ['table','pass','desk','machine','rack','payphone']: self.meta(safe07_plan='counter')
            if role in ['diner','bench','double','check_seat']:self.meta(safe07_plan='seat')

    def area(self,key,parent,pos,size,title,yaw,other=None):
        host=self.make('Interaction' if parent!='Targets' else key,parent,pos,(0,yaw,0),'Area3D')
        self.put('collision_layer',4); self.put('collision_mask',0)
        self.put('monitoring','false')
        self.meta(interaction=key,caption=title)
        if self.dwg.code=='P':self.meta(campaign_target=key,title=title)
        if other: self.meta(**other)
        self.solid('Bounds',host,ZERO,size)

    def door(self,key,dr):
        root=self.make(key,'Doors',dr['pos'],(0,dr['rotation'],0))
        self.meta(mechanism=dr['kind'],gate=dr['gate'],rooms=dr['rooms'],clear_width=dr['width'],
                  title=dr['label'],schedule=dr['schedule'])
        h=2.56 if dr['kind']=='pneumatic' else 2.39
        # Opposed leaves need a compressible lip. Coplanar box ends can
        # round apart in world space, leaking a ray down the closed seam.
        # Only the contact extends 1 mm per edge; keep the hinges and rails.
        split=len(dr['leaves'])>1 and self.dwg.code!='P' and dr['kind']!='dispatch'
        # The moving transform lives on each rigid leaf; the ray target stays at the sill.
        for i,(model,x,y,z,w,slide,yaw,swing) in enumerate(dr['leaves']):
            offset=w*.5*(1 if i==0 else -1) if swing else 0.
            # For a hinged leaf the pivot is at its own jamb; for a runner at its centre.
            node=self.make('Leaf_%d'%i,root,(x-offset,y,z),kind='StaticBody3D')
            self.put('collision_layer',8); self.put('collision_mask',2)
            self.meta(slide=slide,swing=swing,airlock=dr['kind']=='pneumatic')
            if dr['kind']=='fold':self.meta(fold=dr['fold'])
            if key.startswith('safe_room_'):
                self.meta(hinge=True,door_key=key,open_angle=swing,campaign_target=key)
                self.make('Leaf',node,(offset,1.225,0))
            span=(1.05 if model=='check_leaf' else w)+(.002 if split else 0.)
            self.solid('Contact',node,(offset,h*.5-y,0),(span,h,.152 if y else .111))
            self.make('Panel',node,(offset,0.,0.),(0,yaw,0),model=model,scale=(w,1.,1.))
        if self.dwg.code=='P' and not key.startswith('safe_room_'):return
        self.area(key,root,(0,1.217,0),(dr['width']+.115,2.422,.961 if dr['kind']=='pneumatic' else .573),dr['label'],0)

    def write(self,loop=False):
        d=self.dwg
        self.ext.append('[ext_resource type="Script" path="res://scripts/campaign/section_sheet.gd" id="sheet"]')
        self.make(d.code,'')
        self.put('script','ExtResource("sheet")')
        self.meta(sheet=d.code)
        self.put('metadata/survey_offset',vec((-d.ox,d.y,-d.oz)))
        cells,crossings=([],[]) if loop else survey(d)
        if cells:
            for name,items in [('steps',cells),('crossings',crossings)]:
                self.put('metadata/'+name,'PackedInt32Array('+','.join(map(str,items))+')')
        self.make('Index')
        for r in d.rooms:
            self.make('%02d_%s'%(r.index,ident(r.title)),'Index',(r.x,0,r.z),kind='Marker3D')
            self.meta(caption=r.title,plan_id=r.index,use=r.use,category=r.cat,skin=d.skin(r))
            self.put('metadata/extent',vec((r.w,3.38,r.d)))
            if not loop:
                handle,(x,y,x1,y1)=NAMES[r.title]
                self.meta(legend=handle)
                self.put('metadata/die','Rect2i(%d, %d, %d, %d)'%(
                    round(x*1448),round(y*1086),round((x1-x)*1448),round((y1-y)*1086)))
        self.make('Fabric')
        for name in d.bays:
            self.make(name,'Fabric',model=name)
        self.make('Details')
        for i,(model,p,rot,scale,label,reach) in enumerate(d.pieces):
            self.make(label or '%s_%04d'%(model,i),'Details',p,rot,model=model,scale=scale)
            if reach: self.meta(reach=reach)
        if loop:
            host=self.make('Structure',kind='StaticBody3D')
            self.put('collision_layer',0); self.put('collision_mask',0)
            for i,(kind,p,size,rot) in enumerate(d.solids):
                self.solid(f'{kind}_{i}',host,p,size,rot,d.hulls.get(i))
        else:
            self.make('Bodies')
            tags=defaultdict(list)
            for i,(kind,p,size,rot) in enumerate(d.solids): tags[kind].append((i,p,size,rot))
            for kind,rows in tags.items():
                # Break long runs into regional bodies. Keeps physics queries local and
                # prevents whole-floor broadphase tests on every moving foot.
                buckets=defaultdict(list)
                for i,p,size,rot in rows: buckets[(int(p[0]//18),int(p[2]//15))].append((i,p,size,rot))
                for (u,v),subset in sorted(buckets.items()):
                    host=self.make(f'{kind}_{u}_{v}','Bodies',kind='StaticBody3D')
                    self.put('collision_layer',1); self.put('collision_mask',2)
                    self.meta(fabric=kind)
                    for i,p,size,rot in subset:self.solid('Box_%04d'%i,host,p,size,rot,d.hulls.get(i))
        self.make('Doors')
        for key,row in d.motions.items(): self.door(key,row)
        self.make('Targets')
        for key,(pos,size,title,yaw,meta) in d.targets.items():self.area(key,'Targets',pos,size,title,yaw,meta)
        self.make('Mounts')
        for key,(pos,turn,row) in d.fittings.items():
            self.make(key,'Mounts',pos,(0,turn,0),'Marker3D')
            self.meta(**row)
        self.make('Circuit')
        for i,(p,c,energy,reach,kind,direction) in enumerate(d.lamps):
            self.make('%s_%03d'%(kind,i),'Circuit',p,kind='OmniLight3D')
            self.put('light_color',cols(c))
            self.put('light_energy',pencil(energy))
            self.put('omni_range',pencil(reach))
            self.put('omni_attenuation',1.12 if kind=='tube' else 1.37)
            self.put('light_volumetric_fog_energy',.4)
            self.put('distance_fade_enabled','true')
            self.put('distance_fade_begin',18 if kind=='work' else 25)
            self.put('distance_fade_length',5)
            self.meta(circuit=kind)
        folder=SECTION/'loop' if loop else SECTION
        folder.mkdir(parents=True,exist_ok=True)
        file=folder/(d.code.lower()+'.tscn')
        rows=['[gd_scene format=3]','']+self.ext+['']+self.sub+self.nodes
        file.write_text('\n'.join(rows)+'\n',encoding='utf8',newline='\n')
        print(file.name,len(self.taken),'nodes',len(d.doors),'portals',len(d.motions),'operable',
              len(d.windows),'windows',len(d.lamps),'luminaires',len(d.solids),'solids',len(d.pieces),'objects')

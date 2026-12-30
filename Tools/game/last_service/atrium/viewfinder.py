"""Bake empty plates for the eight security receivers with Blender 4.5 LTS.
Pass the directory used for carve --views followed by B1, B2 or B3.
No state-dependent layer (figures, contact labels, return pulses, roll)
is burned into a plate. Use the production mesh and light transforms.
"""
from pathlib import Path
import bpy,sys,numpy as np,struct,math,json,os
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from mill import import_card
from shop import FINISH,dye,GAME,FOLDER
from mathutils import Vector,Matrix,Euler
from bpy import context as C, data as D
bpy.ops.wm.read_factory_settings(use_empty=True)
s=C.scene
s.render.engine='CYCLES'
s.cycles.samples=int(os.getenv("GLASS_SPP","18"))
s.cycles.max_bounces=5
s.cycles.transparent_max_bounces=12
s.cycles.use_denoising=True
s.cycles.diffuse_bounces=2
s.cycles.use_adaptive_sampling=True
s.cycles.use_light_tree=True
s.render.resolution_x=1264
s.render.resolution_y=616
s.render.resolution_percentage=100
s.render.image_settings.file_format='JPEG'
s.render.image_settings.quality=96
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.world=D.worlds.new("Space")
s.world.color=(.16,.16,.18)
s.render.use_persistent_data=True
s.cycles.sample_clamp_indirect=4.5
if os.getenv('GLASS_GPU','1')=='1':
    pref=C.preferences.addons['cycles'].preferences
    try:
        pref.compute_device_type='OPTIX'
        pref.get_devices()
        for d in pref.devices:
            d.use=d.type=='OPTIX'
            if d.use:s.cycles.device='GPU'
    except Exception as e:print(e)
def pt(p):return Vector((p[0],-p[2],p[1]))
def lamp(p,energy,col,tag):
    d=D.lights.new('Light','POINT')
    d.shadow_soft_size=.22 if tag!='tube' else .32
    o=D.objects.new('Fixture',d)
    C.collection.objects.link(o);o.location=pt(p)
    d.energy=energy*(121. if tag=='tube' else 83.); d.color=dye(col)
def surface(key):
    if D.materials.get(key):return D.materials[key]
    m=D.materials.new(key)
    m.use_nodes=True
    n=m.node_tree.nodes;l=m.node_tree.links;bs=n.get("Principled BSDF")
    if key=='Glass':
        bs.inputs['Base Color'].default_value=(.63,.70,.76,1)
        bs.inputs['Roughness'].default_value=.12
        bs.inputs['Metallic'].default_value=.67
        q=n.new("ShaderNodeLayerWeight")
        a=n.new("ShaderNodeMath");a.operation='MULTIPLY_ADD'
        a.inputs[1].default_value=.74;a.inputs[2].default_value=.095
        l.new(q.outputs['Fresnel'],a.inputs[0]);l.new(a.outputs[0],bs.inputs['Alpha'])
        return m
    tx,r,metal,e,*_=FINISH[key]
    v=n.new('ShaderNodeVertexColor')
    o=v.outputs['Color']
    if tx:
        f=FOLDER/(tx+'.png')
        if not f.exists(): f=GAME/'assets/fieldwork'/(tx+'.png')
        i=n.new('ShaderNodeTexImage')
        i.image=D.images.load(str(f),check_existing=True)
        if key in ('Emulsion','Fibre','Shuttered','Linoleum'):
            # V is inverted on import.
            a=n.new("ShaderNodeTexCoord").outputs["UV"]
            for sym,value in [('FRACTION',0),('MULTIPLY',(.487,.487,1.)),('ADD',
                (.006+(.5 if key in ('Linoleum','Fibre') else 0),.006+(.5 if key in ('Linoleum','Emulsion') else 0),0))]:
                b=n.new('ShaderNodeVectorMath');b.operation=sym;l.new(a,b.inputs[0])
                if value:b.inputs[1].default_value=value
                a=b.outputs[0]
            l.new(a,i.inputs[0])
        if key=='Etch':
            bs.inputs['Base Color'].default_value=(.82,.88,.92,1)
            l.new(i.outputs[0],bs.inputs['Alpha'])
            return m
        z=n.new('ShaderNodeMixRGB')
        z.blend_type='MULTIPLY';z.inputs[0].default_value=1
        l.new(o,z.inputs[1]);l.new(i.outputs[0],z.inputs[2]);o=z.outputs[0]
        bump=n.new("ShaderNodeBump")
        bump.inputs['Strength'].default_value=.29;bump.inputs['Distance'].default_value=.002
        l.new(i.outputs[0],bump.inputs['Height']);l.new(bump.outputs[0],bs.inputs['Normal'])
    if key=='Beacon':
        v=n.new('ShaderNodeRGB');v.outputs[0].default_value=(*dye('fe9c48'),1);o=v.outputs[0]
    l.new(o,bs.inputs['Base Color']);l.new(o,bs.inputs['Emission Color'])
    bs.inputs['Roughness'].default_value=r;bs.inputs['Metallic'].default_value=metal
    bs.inputs['Emission Strength'].default_value=e*(1.34 if key in ['Lamp','AtrGlow'] else 1)
    return m

dies={}
def glb(key):
    if key in dies:return dies[key]
    blob=(FOLDER/(key+'.glb')).read_bytes()
    base=struct.unpack_from('<I',blob,12)[0]
    file=json.loads(blob[20:20+base])
    def data(ix):
        desc=file['accessors'][ix]
        b=file['bufferViews'][desc['bufferView']]
        typ={5126:'f',5123:'H',5125:'I'}[desc['componentType']]
        x=np.frombuffer(blob,dtype='<'+typ,count=b['byteLength']//(4 if typ!='H' else 2),offset=b.get('byteOffset',0)+base+28)
        return x.reshape(desc['count'],-1)
    shapes=[]
    for entry in file['meshes']:
        keym=entry['name'][3:]
        pr=entry['primitives'][0]
        a=pr['attributes'];pos=data(a['POSITION']);nor=data(a['NORMAL']);uv=data(a['TEXCOORD_0'])
        col=data(a['COLOR_0']).astype(np.float32)/65535.
        t=data(pr['indices']).flatten().astype(np.int32)
        mesh=D.meshes.new(key+'_'+keym)
        mesh.vertices.add(len(pos));mesh.vertices.foreach_set('co',pos.flatten())
        mesh.loops.add(len(t));mesh.loops.foreach_set('vertex_index',t)
        count=len(t)//3
        mesh.polygons.add(count);mesh.polygons.foreach_set('loop_start',np.arange(count,dtype=np.int32)*3)
        mesh.update();mesh.shade_smooth()
        if len(nor)>0:mesh.normals_split_custom_set_from_vertices(nor.tolist())
        v=mesh.uv_layers.new();coords=uv[t].copy();coords[:,1]=1-coords[:,1];v.data.foreach_set('uv',coords.flatten())
        attr=mesh.color_attributes.new('Print','FLOAT_COLOR','POINT');attr.data.foreach_set('color',col.flatten())
        mesh.materials.append(surface(keym));shapes.append((mesh,keym))
    dies[key]=shapes
    return shapes

def m(p=(0,0,0),a=(0,0,0),z=(1,1,1)):
    return Matrix.Translation(p)@Euler(a,'ZXY').to_matrix().to_4x4()@Matrix.Diagonal((*z,1))
B=Matrix.Rotation(math.pi*.5,4,'X')
def add(key,tr):
    for shape,k in glb(key):
        o=D.objects.new(key,shape)
        o.matrix_world=B@tr
        C.collection.objects.link(o)
        if k in ['Glass','Etch']:o.visible_shadow=False


source,deck=sys.argv[sys.argv.index('--')+1:]
views=[
    ["B1",[31.2,2.855,28.99],[39.73,0.377,22.73],18.5,-0.52],
    ["B1",[49.76,2.82,47.34],[41.36,0.873,41.178],19.85,-0.22],
    ["B3",[16.23,2.652,22.574],[21.826,0.48,21.652],15.87,-0.14],
    ["B1",[0.837,2.78,31.554],[10.589,0.851,28.917],18,-0.18],
    ["B1",[71.677,2.782,13.434],[71.883,0.545,20.239],16.9,-0.21],
    ["B2",[70.971,2.782,23.579],[70.268,0.544,16.994],16.3,-0.25],
    ["B2",[39.74,2.727,16.63],[33.43,0.735,16.69],17.8,-0.2],
    ["B3",[67.577,2.627,23.32],[63.39,0.87,16.033],16,0.1]
]
jobs={i+1:v for i,v in enumerate(views) if v[0]==deck}
assert jobs,deck
meta=json.loads((Path(source)/('atrium-'+deck+'.json')).read_text('utf8'))

def near(p):
    return min(math.hypot(p[0]-eye[0],p[2]-eye[2]) for _,eye,*_ in jobs.values())<24.

for key in meta['bays']:add(key,m())
for key,p,a,scale,_,reach in meta['pieces']:
    if near(p):add(key,m(p,a,scale))
for door in meta['motions'].values():
    if not near(door['pos']):continue
    tr=m(door['pos'],(0,door['rotation'],0))
    for model,x,y,z,w,slide,yaw,swing in door['leaves']:
        add(model,tr@m((x,y,z),(0,yaw,0),(w,1,1)))
for p,col,energy,reach,tag,direction in meta['lamps']:
    if near(p):lamp(p,energy,col,tag)

d=D.cameras.new('Receiver')
cam=D.objects.new("Plate",d)
C.collection.objects.link(cam)
s.camera=cam
for i,(_,p,target,lens,exposure) in jobs.items():
    d.lens=lens
    d.clip_start=.072
    cam.location=pt(p)
    cam.rotation_euler=(pt(target)-pt(p)).to_track_quat('-Z','Y').to_euler()
    s.view_settings.exposure=exposure
    file=FOLDER/f'atrium_ch{i:02d}.jpg'
    s.render.filepath=str(file)
    bpy.ops.render.render(write_still=True)
    import_card(file)
    print("PLATE",file.name)

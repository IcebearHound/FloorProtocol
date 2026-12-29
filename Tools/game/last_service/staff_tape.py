"""A two-field domestic CRT recording, looking out from the set on B1.
Run in Blender with the same flags as mill.py, after the nightstaff pass.
Rebuilds the stage in the three-seater's coordinate frame. No second live
game camera, shared viewport, recorded player or imported footage.
"""
import sys
from pathlib import Path

import bpy
from bpy import context as C, data as D
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

from nightstaff import *
from mill import import_card


def house():
    box('Plaster',APRON,(0,2,-1.576),(9,4,.24))
    box('Plaster','90633e',(0,.544,-1.43),(9,1.088,.065))
    box('Grey',BANDEAU,(0,1.089,-1.391),(9,.045,.034))
    box('Plaster',ALMOND,(0,-.051,0),(8,.1,6))
    box('Grey',BENT,(0,.058,-1.396),(8,.116,.045))
    for i in range(17):
        box('Rubber',OAT,(i*.5-4,.001,0),(.004,.001,6))
        box('Rubber',OAT,(0,.001,i*.5-3),(8,.001,.004))
    # West end wall, the blind between the tea service and seats and
    # the enamel return. Keep the same sightline as the in-game set.
    box('Plaster',APRON,(4.867,1.636,-1.46),(3.112,3.23,.16))
    box('Grey',BENT,(3.05,.456,1.22),(.123,.912,3.203))
    box('Grey',APRON,(3.05,1.961,1.22),(.094,2.093,3.203))
    for z in [-.376,.687,1.75,2.813]:
        box('Grey',FELT,(2.991,1.5,z),(.078,2.995,.084))
    for j in range(28):
        box('Grey',ALMOND,(2.983,.961+j*.058,1.22),(.045,.037,3.21))
    box('Grey',FELT,(3.05,2.827,1.22),(.169,.512,3.203))
    box('Grey',BENT,(4.99,.411,-.978),(3.26,.824,.77))
    box('Grey',CASING,(4.99,1.57,-1.189),(3.26,1.471,.282))
    box('Grey',APRON,(4.99,2.32,-.92),(3.26,.101,.79))
    with at((0,1.862,-1.348)):
        calendar()
        with at((0,.138,.162),(0,0,-2*pi/3)):
            pointer()
    settee()
    with at((1,0,2.4),(0,pi,0)):
        coffee_table()


def reader():
    coat='152537'
    hair='110e0f'
    with at((0,.464,.113),(0,-.273,0)):
        lathe('Cotton',coat,[(.558,.074,.105),(.492,.233,.153),(.245,.18,.171),(.021,.19,.143)])
        ball('Linen',hair,(0,.639,.053),(.122,.153,.125))
        for j in range(21):
            a=j*pi/10.5
            cable('Linen',pick(['1d1513','1f1214','0c0b0e']),
                  [(0,.785,.052),(.099*sin(a),.746,.097*cos(a)+.042),
                   (.132*sin(a+.27),.628,.13*cos(a+.27)+.019)],.012,6,smooth=2)
        lathe('Oil',FELT,[(.502,.128,.125),(.47,.177,.158)],15)
        for s in BOTH:
            pts=[(s*.177,.426,.036),(s*.218,.411,.054),
                 (s*.248,.148,.178),(s*.253,.317,.337)]
            cable('Linen',coat,pts,.082,11,smooth=2)
            cable('Linen','262d39',[(s*.253,.277,.299),(s*.253,.311,.344)],.078,10)
            ball('Paper','906953',(s*.268,.335,.369),(.039,.048,.053))
            for i in range(4):
                x,z=(.233+.027*i)*s,.363
                y=.317+i*.008
                cable('Paper','967458',[(x,y,.391),(x-.019*s,y+.037,.422),
                     (x-.016*s,y+.066,z+.044)],.011,6,smooth=2,caps=True)
            cable('Linen',coat,[(s*.11,.047,.014),(s*.166,.064,.467),
                                (s*.153,-.038,.525),(s*.162,-.395,.556)],.106,10,smooth=2)
            ball('Oil','231916',(s*.162,-.402,.609),(.082,.059,.158))
        with at((-.046,.536,.428),(-.132,-.221,0)):
            evening()


def vertex(p):
    return (p[0],-p[2],p[1])


def dress(name):
    if D.materials.get(name):
        return D.materials[name]
    m=D.materials.new(name)
    m.use_nodes=True
    n,l=m.node_tree.nodes,m.node_tree.links
    b=n['Principled BSDF']
    ink,rough,metal,*_=FINISH[name]
    b.inputs['Roughness'].default_value=rough
    b.inputs['Metallic'].default_value=metal
    rgb=n.new('ShaderNodeVertexColor').outputs[0]
    if name in ('Supper','Gazette','Municipal'):
        tx=n.new('ShaderNodeTexImage')
        tx.image=D.images.load(str(FOLDER/(ink+'.png')))
        rgb=tx.outputs[0]
    l.new(rgb,b.inputs['Base Color'])
    return m


def develop(full):
    stock.reset('check_settee')
    house()
    with at((0,.306,.119),scale=(1,.643 if full else 1,1)):
        cushion()
    if full:
        reader()
    stock.normals()
    batches=[]
    for k,part in stock.parts.items():
        mesh=D.meshes.new(k)
        mesh.from_pydata([vertex(p) for p in part.p],[],part.tri.tolist())
        mesh.update()
        mesh.normals_split_custom_set_from_vertices([vertex(n) for n in part.n])
        layer=mesh.uv_layers.new()
        col=mesh.color_attributes.new(name='Dye',type='FLOAT_COLOR',domain='POINT')
        for i,loop in enumerate(mesh.loops):
            u,v=part.uv[loop.vertex_index]
            layer.data[i].uv=(u,1.-v)
        for j,rgb in enumerate(part.rgb):
            col.data[j].color=(*rgb,1.)
        mesh.materials.append(dress(k))
        obj=D.objects.new(k,mesh)
        C.collection.objects.link(obj)
        batches.append(obj)
    out=FOLDER/('check_viewer.png' if full else 'check_vacant.png')
    scene.render.filepath=str(out)
    bpy.ops.render.render(write_still=True)
    import_card(out)
    for obj in batches:
        D.objects.remove(obj,do_unlink=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
scene=C.scene
scene.render.engine='CYCLES'
scene.cycles.samples=18
scene.cycles.max_bounces=4
scene.cycles.use_denoising=True
scene.render.resolution_x=640
scene.render.resolution_y=480
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGB'
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.world=D.worlds.new('Staff break')
scene.world.color=(.106,.111,.17)
for at_light,energy,tint in [((.72,2.8,1.46),136.,'ffdfaa'),((-2.5,1.86,2.1),48.,'bad8ff')]:
    lamp=D.lights.new('Fluorescent','AREA')
    lamp.color,lamp.energy=dye(tint),energy
    lamp.shape='RECTANGLE'
    lamp.size,lamp.size_y=.254,1.471
    obj=D.objects.new(lamp.name,lamp)
    C.collection.objects.link(obj)
    obj.location=vertex(at_light)

camera=D.cameras.new('Internal 04')
eye=D.objects.new('Eye',camera)
C.collection.objects.link(eye)
scene.camera=eye
camera.lens=42
eye.location=vertex((-3.197,1.61,2.584))
eye.rotation_euler=(V(vertex((0,1.092,.04)))-eye.location).to_track_quat('-Z','Y').to_euler()
develop(False)
develop(True)

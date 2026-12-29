"""Bake the ceiling pool's virtual image from the actual B1 queue assembly.
Blender 4.5.9, same invocation as mill.py. No live viewport or back-buffer.
"""
from pathlib import Path
import sys
import bpy
from mathutils import Vector
from bpy import context as C, data as D

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from mill import import_card
from shop import FOLDER, FINISH

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = C.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 12
scene.cycles.max_bounces = 4
scene.cycles.use_denoising = True
scene.cycles.diffuse_bounces = 2
scene.render.resolution_x = scene.render.resolution_y = 1024
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGB'
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.world = D.worlds.new('Inspection room')
scene.world.color = (.088, .099, .141)

bpy.ops.import_scene.gltf(filepath=str(FOLDER/'check_upper.glb'), import_shading='NORMALS')
for obj in C.selected_objects:
    if obj.type != 'MESH':
        continue
    finish = obj.name.split('.')[0][3:]
    m = D.materials.new(finish)
    obj.data.materials.clear()
    obj.data.materials.append(m)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    surface = nodes['Principled BSDF']
    color = nodes.new('ShaderNodeVertexColor').outputs['Color']
    if finish in ('Civic','Municipal'):
        img = nodes.new('ShaderNodeTexImage')
        img.image = D.images.load(str(FOLDER/(FINISH[finish][0]+'.png')))
        color = img.outputs[0]
    links.new(color, surface.inputs['Base Color'])
    surface.inputs['Roughness'].default_value = FINISH[finish][1]
    surface.inputs['Metallic'].default_value = FINISH[finish][2]

for x,y,z,w,energy,tint in [(-2.,1.,2.43,1.429,104.,(.925,.844,.719)),
                             (1.81,-.41,2.78,1.733,151.,(.729,.853,1.))]:
    lamp = D.lights.new('Tube','AREA')
    lamp.color, lamp.energy = tint, energy
    lamp.shape = 'RECTANGLE'
    lamp.size, lamp.size_y = .218, w
    tube = D.objects.new(lamp.name, lamp)
    C.collection.objects.link(tube)
    tube.location = (x,y,z)

camera = D.cameras.new('Slope')
eye = D.objects.new('Eye', camera)
C.collection.objects.link(eye)
scene.camera = eye
camera.type, camera.ortho_scale = 'ORTHO', 6.718
eye.location = (0.,-1.33,5.95)
eye.rotation_euler = Vector((0.,1.33,-5.95)).to_track_quat('-Z','Y').to_euler()
out = FOLDER/'check_reflection.png'
scene.render.filepath = str(out)
bpy.ops.render.render(write_still=True)
import_card(out)

"""Read the CC0 Blender Studio 1.4.1 anatomy studies into Y-up millimetres.
Only the named meshes are necessary. No linked assets, rigs or drivers ship.
"""
from pathlib import Path
import bpy
import numpy as np

PARTS = {
    "bust": ("GEO-head_animation_realistic", 1),
    "crowd": ("GEO-head_animation_realistic", 0),
    "hand": ("Hand  - Realistic", 1),
    "teeth": ("Jaw - Realistic", 0),
    "ribs": ("GEO-skeletion.ripcage", 1),
    "spine": ("GEO-skeletion.spine_cervical_c5", 0),
    "coat": ("GEO-body_male_realistic", 1),
}

def topology(source):
    data = {}
    with bpy.data.libraries.load(str(source), link=False) as (library, out):
        out.objects = list(dict.fromkeys(key for key, level in PARTS.values()))
        out.objects += ["GEO-head_animation_realistic.sclera.L", "GEO-head_animation_realistic.iris.L"]
    for obj in out.objects:
        if obj is None:
            raise ValueError("Expected the Blender Studio Human Base Meshes 1.4.1 bundle")
        bpy.context.scene.collection.objects.link(obj)
        obj.hide_viewport = False
        obj.hide_set(False)
    for name, (key, level) in PARTS.items():
        o = bpy.data.objects[key]
        for mod in o.modifiers:
            if mod.type in {"MULTIRES","SUBSURF"}: mod.levels = level
        if name=="hand":
            # The stored hand has only one multires level. Subdivide the
            # sculpt once more for continuous skin at the moving webs.
            o.modifiers.new("Knuckles","SUBSURF").levels=1
        bpy.context.view_layer.update()
        deps = bpy.context.evaluated_depsgraph_get()
        ev = o.evaluated_get(deps)
        mesh = ev.to_mesh(preserve_all_data_layers=True,depsgraph=deps)
        points = np.empty(3*len(mesh.vertices),np.float32)
        mesh.vertices.foreach_get("co",points)
        mesh.calc_loop_triangles()
        tri = np.empty(3*len(mesh.loop_triangles),np.int32)
        mesh.loop_triangles.foreach_get("vertices",tri)
        rows = np.empty(len(mesh.loop_triangles),np.int32)
        mesh.loop_triangles.foreach_get("polygon_index",rows)
        attr = mesh.attributes.get(".sculpt_face_set")
        groups = np.array([abs(r.value) for r in attr.data]) if attr else np.zeros(len(mesh.polygons),int)
        p = points.reshape(-1,3).astype(float)[:,[0,2,1]]*[1000.,1000.,-1000.]
        data[name] = (p,tri.reshape(-1,3),groups[rows])
        ev.to_mesh_clear()
    return data

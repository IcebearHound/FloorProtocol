"""Optional: extract CC0 head, neck and hand geometry from the Blender Studio bundle.

Blender 4.5.9 -b --factory-startup --disable-autoexec -P extract.py -- path/to/human_base_meshes_bundle.blend
The cropped, neutral head and wrist-local hand meshes in anatomy.npz are the bake inputs.
"""
import sys
from pathlib import Path
from math import cos, sin, sqrt, tau
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from geometry import normals
from portrait import eyes


def occlusion(verts, faces, eye_shadow=True):
    # Bake a soft cavity term into the neutral sculpt once. Looking up this
    # one channel keeps ear folds and nostrils legible in shadowless rooms.
    points, polygons = verts, faces
    if eye_shadow:
        globes, globe_faces = eyes()
        polygons = np.vstack([faces, globe_faces + len(verts)])
        points = np.vstack([verts, globes])
    tree = BVHTree.FromPolygons(points.tolist(),polygons.tolist(),all_triangles=True)
    rays = []
    for i in range(192):
        y = (i + .5) / 96. - 1.
        a = i * tau * .618033989
        r = sqrt(1. - y*y)
        rays.append(Vector((cos(a)*r, y, sin(a)*r)))
    result = []
    for pos, n in zip(verts, normals(verts, faces)):
        n = Vector(n)
        start = Vector(pos) + n*.18
        total = blocked = 0.
        for ray in rays:
            weight = n.dot(ray)
            if weight <= 0.: continue
            weight *= 1. + .5*ray.y
            total += weight
            dist = tree.ray_cast(start, ray, 72.)[-1]
            if dist is not None:
                blocked += weight * (1. - dist / 72.)
        result.append(round(255. * (1. - blocked/max(1., total))))
    return np.array(result, dtype=np.uint8)


def contours(mesh, ids, sex):
    # Two lid margins and one lip seam. The seed is an oriented edge on
    # the 1.4.1 sculpt; walk the opposite edge through each quad fan.
    seeds = ([(14758, 10119), (12842, 10158), (11213, 14558)] if sex == 'F'
             else [(14608, 10002), (12707, 10039), (11081, 14408)])
    index = {v: i for i,v in enumerate(ids)}
    adj = [set() for _ in ids]
    for e in mesh.edges:
        x, y = e.vertices
        if x in index and y in index:
            adj[index[x]].add(index[y])
            adj[index[y]].add(index[x])
    for (a, b), count in zip(seeds, [48, 48, 80]):
        ring = [a]
        while b != ring[0]:
            assert len(ring) < count and len(adj[b]) == 4
            ring.append(b)
            c, = (c for c in adj[b] if c != a and not (adj[a] & adj[c] - {b}))
            a, b = b, c
        assert len(ring) == count
        yield ring


def palm(obj, centre, sex, out):
    # The base subdivision is sufficient for a relaxed, articulated hand.
    obj.modifiers[0].levels = 0
    bpy.context.view_layer.update()
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    mesh.calc_loop_triangles()
    p = np.array([tuple(obj.matrix_world @ v.co - centre) for v in mesh.vertices])
    p = p[:, [0, 2, 1]] * [1000, 1000, -1000] + [0, 0, 121.7]
    tri = np.array([tuple(t.vertices) for t in mesh.loop_triangles])
    mark = [340,-650,21] if sex=='F' else [370,-670,52]
    depth = (p-mark) @ np.array([.32,-.88,.34])
    cut = (depth > (-5 if sex=='F' else -11)) & (p[:,0]>300) & (p[:,1]>-950)
    kept = cut[tri].all(1)
    ring = np.intersect1d(tri[kept],tri[~kept])
    assert len(ring)==20
    ids, remap = np.unique(tri[kept],return_inverse=True)
    base = p[ring].mean(0)
    span, _, axis = np.linalg.svd(p[ring]-base)[2]
    axis *= np.sign(-axis[1])
    span *= np.sign(span[2])
    local = (p[ids]-base) @ np.stack([np.cross(span,axis),axis,span]).T
    faces = remap.reshape(-1,3)
    out[sex + '_palm'] = local.astype('<f4')
    out[sex + '_wrist'] = np.searchsorted(ids,ring).astype('<u2')
    out[sex + '_fingers'] = faces.astype('<u2')
    out[sex + '_shade'] = occlusion(p[ids],faces,False)
    evaluated.to_mesh_clear()


source = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
with bpy.data.libraries.load(str(source)) as (_, dst):
    dst.collections = ["Body Female - Realistic", "Body Male - Realistic"]
out = {}
for collection in dst.collections:
    assert collection.asset_data.license == "CC0"
    bpy.context.scene.collection.children.link(collection)
    body = max((o for o in collection.all_objects if o.type == "MESH"),
               key=lambda o: len(o.data.vertices))
    body.modifiers[0].levels = 1
    body.modifiers[0].show_viewport = True
    body.hide_viewport = False
    bpy.context.view_layer.update()
    origins = [o.matrix_world.translation for o in collection.all_objects if ".eye." in o.name]
    assert len(origins) == 2
    centre = (origins[0] + origins[1]) * .5
    obj = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = obj.to_mesh()
    mesh.calc_loop_triangles()
    p = np.array([tuple(body.matrix_world @ v.co - centre) for v in mesh.vertices])
    # +Y up, +Z towards the viewer. Eye centre is at (±33,0,121.7) in mm.
    p = p[:, [0, 2, 1]] * [1000, 1000, -1000] + [0, 0, 121.7]
    f = np.array([tuple(t.vertices) for t in mesh.loop_triangles])
    f = f[p[f, 1].min(axis=1) > -213]
    ids, remap = np.unique(f, return_inverse=True)
    sex = "F" if "Female" in collection.name else "M"
    out[sex] = p[ids].astype("<f4")
    out[sex + "_tri"] = remap.reshape(-1, 3).astype("<u2")
    out[sex + '_cavity'] = occlusion(p[ids], remap.reshape(-1,3))
    right, left, lips = contours(mesh, ids, sex)
    out[sex + '_lids'] = np.array([right,left], dtype='<u2')
    out[sex + '_lips'] = np.array(lips, dtype='<u2')
    print(collection.name, len(ids), "vertices", len(f), "triangles")
    obj.to_mesh_clear()
    palm(body,centre,sex,out)
np.savez_compressed(Path(__file__).with_name("anatomy.npz"), **out)

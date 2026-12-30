"""Blender 4.5.9: -b --factory-startup -P dev/fit_patrol.py -- Policecar_Finished [font.otf].

Bake grounded, stationary street props, one primitive per GLB. +X is forward.
The first UV component carries a *face* finish, not a shared material name:
the rear bulbs and the roof beacon use the same red in the source.
"""
import sys
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/rides/patrol"
ARGS = sys.argv[sys.argv.index("--") + 1:]
FONT = Path(ARGS[1]) if len(ARGS) > 1 else ROOT / "assets/fonts/NotoSansCJKsc-Regular.otf"
# UV codes 0..8 in patrol_finish.gdshader. GLB also has a plain vertex-colour preview.
NAVY, IVORY, GLASS, TYRE, STEEL, HEAD, TAIL, RED, BLUE, STRIPE, GOLD = range(11)
PALETTE = ("203246", "e1e5de", "314452", "24272a", "93999c", "ffe3a6",
           "902324", "df342a", "2965cf", "1c477b", "e8ae46")


def finish(name, material, centre, van):
    x, y, z = centre
    if name.startswith("Wheel"):
        return TYRE if material == "Black" else STEEL
    if material == "Red":
        return RED if z > (1.68 if van else 1.5) else TAIL
    if material == "Black":
        if van and 1.035 < z < 1.51 and x > .55:
            return GLASS
        if not van and 1.005 < z < 1.44 and -1.45 < x < 1.01:
            return GLASS
        return NAVY if z > .405 else TYRE
    if material == "Silver" and van and z > 1.28 and abs(y) > 1:
        return GLASS
    return {"White": IVORY, "Blue": BLUE, "Yellow": HEAD, "Silver": STEEL}[material]


def lettering(font, words, width):
    curve = bpy.data.curves.new("Stencil", "FONT")
    curve.font = font
    curve.body = words
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.resolution_u = 2
    obj = bpy.data.objects.new("Stencil", curve)
    bpy.context.collection.objects.link(obj)
    graph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
    coords = [v.co for v in mesh.vertices]
    lo = Vector(tuple(min(p[i] for p in coords) for i in range(3)))
    hi = Vector(tuple(max(p[i] for p in coords) for i in range(3)))
    points = [(p - (lo + hi) / 2) * (width / (hi.x - lo.x)) for p in coords]
    faces = [[points[i].xy[:] for i in poly.vertices] for poly in mesh.polygons]
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh)
    bpy.data.curves.remove(curve)
    return faces


def fit(index, key, number):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(Path(ARGS[0]) / f"Policecar_{index}_Finished.fbx"))
    donors = list(bpy.context.scene.objects)
    assert {o.name for o in donors} == {"Wheel_FL", "Wheel_RL", "Wheel_FR", "Wheel_RR", "Body"}
    floor = min((obj.matrix_world @ v.co).z for obj in donors for v in obj.data.vertices)
    van = index == 3
    verts, faces, tags = [], [], []
    for obj in donors:
        base = len(verts)
        verts.extend(obj.matrix_world @ v.co for v in obj.data.vertices)
        for poly in obj.data.polygons:
            material = obj.data.materials[poly.material_index].name.removeprefix("M_Car_")
            tags.append(finish(obj.name, material, obj.matrix_world @ poly.center, van))
            faces.append([base + i for i in poly.vertices])
        bpy.data.objects.remove(obj, do_unlink=True)

    # Press the two stencils onto the flat door panels. Mirror the placement,
    # never the type. Front wheels and the rear arch stay outside the stripe.
    font = bpy.data.fonts.load(str(FONT))
    title = lettering(font, "警  察", .69 if van else .54)
    serial = lettering(font, "槐荫 " + number, .53 if van else .42)
    for side in (-1, 1):
        width = .998 if van else .9

        def panel(points, tag):
            base = len(verts)
            verts.extend(Vector((x, side * (width + .004), z)) for x, z in points)
            ids = list(range(base, len(verts)))
            a, b, c = verts[base:base + 3]
            if (b - a).cross(c - a).y * side < 0:
                ids.reverse()
            faces.append(ids)
            tags.append(tag)

        for glyphs, x, z in [(title, -.015 if van else .258, .879 if van else .698),
                              (serial, -.733 if van else -.456, .91 if van else .731)]:
            for glyph in glyphs:
                panel([(x - side * u, z + v) for u, v in glyph], IVORY if van else NAVY)
        rear, front = (-1.019, .536) if van else (-.763, .694)
        bottom = .55 if van else .47
        for offset, thickness, tag in [(0, .068, IVORY if van else STRIPE), (.083, .016, GOLD)]:
            y = bottom + offset
            panel([(rear, y), (front, y), (front, y + thickness), (rear, y + thickness)], tag)

    mesh = bpy.data.meshes.new(key)
    mesh.from_pydata([(p.x, p.y, p.z - floor) for p in verts], [], faces)
    mesh.update()
    mesh.uv_layers.new(name="Finish")
    mesh.color_attributes.new("Paint", "BYTE_COLOR", "CORNER")
    # Adding the second corner layer can reallocate the first.
    uv = mesh.uv_layers["Finish"]
    color = mesh.color_attributes["Paint"]
    for face, tag in zip(mesh.polygons, tags, strict=True):
        rgb = tuple(v / 255 for v in bytes.fromhex(PALETTE[tag]))
        for loop in face.loop_indices:
            uv.data[loop].uv = ((tag + .5) / 16., .5)
            color.data[loop].color_srgb = (*rgb, 1.)
    obj = bpy.data.objects.new(key, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(filepath=str(OUT / (key + ".glb")), export_format="GLB",
                              export_materials="NONE", export_vertex_color="ACTIVE",
                              export_active_vertex_color_when_no_material=True, export_animations=False)


OUT.mkdir(parents=True, exist_ok=True)
for variant in [(1, "street", "12"), (2, "aid", "16"), (3, "watch", "03")]:
    fit(*variant)

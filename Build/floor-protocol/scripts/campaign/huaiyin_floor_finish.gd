extends RefCounted
## Select floor surfaces, never a whole building. Leave fascias, hardware
## and the metal threshold at the laundry in their own material slots.
const ROOM=preload("res://shaders/district_rooms.gdshader")
const TOOTH=preload("res://assets/fieldwork/old_zinc.png")
const SPECKLED=Vector2(39.5,9.)/256.
# Material, surveyed sill, pitch in metres, faces per atlas row (0 for
# boards), amount of honing, roughness, optional offset of the first joint.
const FLOORS={
	"B02/Tiles":["Tiles",Vector2(-112.80,15.694),.58,4,.65,.54,SPECKLED],
	"B02/Tiles_01":["Tiles_01",Vector2(-98.119,9.344),.38,6,.18,.49],
	"B03/Tiles":["Tiles",Vector2(-92.19,-77.143),.56,5,.24,.59],
	"B03/Tiles_01":["Tiles_01",Vector2(-92.19,-89.088),.4,7,.20,.52],
	"B04/TilesPlain":["TilesPlain",Vector2(-47.2448,-68.91146),.56,4,.65,.57,SPECKLED],
	"B05/Tiles":["Tiles",Vector2(11.785,-73.65334),.55,4,.28,.51],
	"B06/building_01_001":["Tiles_0",Vector2(59.969,-61.833),.41,4,.36,.58],
	"A04/Piso_Baño_001":["Piso2",Vector2(4.248,20.707),.3,6,.16,.63],
	"A04/Piso_Baño_002":["Piso2",Vector2(17.378,13.49),.3,6,.16,.63],
	"A04/Piso_001":["Madera4.001",Vector2(23.794,33.694),.164,0,.14,.62],
	"A04/Piso_005":["Madera4",Vector2(23.794,33.694),.164,0,.14,.62]
}
const RETAIN_UV={"Piso_cocina":.58,"Piso":.81,"Carpet":.9,"Carpet_01":.9,"Carpet_02":.9,
	"TilesSmall_01":.52,"WoodPlanksClean":.67}

static func lay(node: MeshInstance3D,spec: Array):
	for i in node.mesh.get_surface_count():
		var base=node.get_active_material(i) as StandardMaterial3D
		if not base or base.resource_name!=spec[0] or not base.albedo_texture: continue
		var m=ShaderMaterial.new()
		m.shader=ROOM; m.resource_name=base.resource_name
		m.set_shader_parameter("source_texture",base.albedo_texture)
		m.set_shader_parameter("tint",base.albedo_color)
		m.set_shader_parameter("tooth",TOOTH)
		m.set_shader_parameter("sill",spec[1])
		m.set_shader_parameter("pitch",Vector2(1.84,spec[2]) if spec[3]==0 else Vector2.ONE*spec[2])
		m.set_shader_parameter("boards",spec[3]==0)
		m.set_shader_parameter("count",maxf(1.,spec[3]))
		m.set_shader_parameter("hone",spec[4]); m.set_shader_parameter("satin",spec[5])
		if spec.size()>6: m.set_shader_parameter("atlas_edge",spec[6])
		node.set_surface_override_material(i,m)

static func finish(node: MeshInstance3D,shared: Dictionary):
	# The kitchen rosettes, mosaics, rugs and treads wrap real UV islands.
	for i in node.mesh.get_surface_count():
		var base=node.get_active_material(i) as StandardMaterial3D
		if not base or not base.albedo_texture or not RETAIN_UV.has(base.resource_name): continue
		if not shared.has(base):
			var mat=base.duplicate()
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mat.roughness=RETAIN_UV[base.resource_name]
			mat.metallic_specular=.15 if base.resource_name.begins_with("Carpet") else .29
			shared[base]=mat
		node.set_surface_override_material(i,shared[base])

static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var buildings=map.get_node("Buildings")
	for path in FLOORS: lay(buildings.get_node(path),FLOORS[path])
	var shared={}
	for path in ["B02/Carpet","B02/Carpet_001","A04/Piso_Cocina","A04/Piso_Sotano","A04/Casa_005"]:
		finish(buildings.get_node(path),shared)
	for node in buildings.get_node("A04").find_children("Alfonbra*","MeshInstance3D",false,false):
		finish(node,shared)
	for node in buildings.get_node("B09").find_children("Home*","MeshInstance3D",false,false):
		finish(node,shared)

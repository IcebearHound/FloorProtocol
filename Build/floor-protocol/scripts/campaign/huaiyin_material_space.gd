extends RefCounted
## Resolve the source sheets once, after the render cells have been built.
## The ramp and the pad on either side of a mesh boundary share one finish.
const SHADERS=["backdrop_haze.gdshader","tunnel_fade.gdshader","ground_surface.gdshader","downtown_paving.gdshader",
	"district_asphalt.gdshader","courtyard_slab.gdshader","district_rooms.gdshader"]
const GROUND=preload("res://huaiyin_v6/map/ground_surface.gdshader")
# Matches the branches in ground_surface. Both plantings use 0.
const FINISH={"ResidentialBrick":1,"CivicStone":2,"ServiceConcrete":3,"CommercialAsphalt":4,"Parking_lot":5}

static func forecourt(node: MeshInstance3D,painted: bool) -> Material:
	var source=node.get_active_material(0) as StandardMaterial3D
	if not source or not source.albedo_texture: return node.get_active_material(0)
	var coat=ShaderMaterial.new()
	coat.shader=GROUND
	coat.resource_name="Parking_lot" if painted else "CommercialAsphalt"
	coat.set_shader_parameter("source_texture",source.albedo_texture)
	if not painted: coat.set_shader_parameter("meters_per_repeat",4.42)
	node.set_surface_override_material(0,coat)
	return coat

static func bind(map: Node3D) -> Array:
	# Do this after the pizza building's opaque triangle deduplication.
	preload("res://scripts/campaign/huaiyin_floor_finish.gd").apply(map)
	var seen={}
	var bound=[]
	for node in map.find_children("*","GeometryInstance3D",true,false):
		visit(node.material_override,map.global_position,seen,bound)
		visit(node.material_overlay,map.global_position,seen,bound)
		if node is MeshInstance3D and node.mesh:
			for surface in node.mesh.get_surface_count(): visit(node.get_active_material(surface),map.global_position,seen,bound)
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			for surface in node.multimesh.mesh.get_surface_count(): visit(node.multimesh.mesh.surface_get_material(surface),map.global_position,seen,bound)
	# Both the cell batches and the entrance strips have a copy of
	# this atlas. Keep the material handles, never rescan the city at dusk.
	var paving=[]; var hardscape=[]
	for material in bound:
		if material.shader.resource_path.get_file()=="downtown_paving.gdshader": paving.append(material)
		elif material.shader==GROUND:
			var finish=FINISH.get(material.resource_name,0)
			material.set_shader_parameter("finish",finish)
			if finish: hardscape.append(material)
	map.set_meta("paving_materials",paving)
	map.set_meta("hardscape_materials",hardscape)
	return bound
static func visit(material: Material,origin: Vector3,seen: Dictionary,bound: Array):
	if not material or seen.has(material): return
	seen[material]=true
	if material is ShaderMaterial and material.shader and material.shader.resource_path.get_file() in SHADERS:
		material.set_shader_parameter("map_origin",origin)
		bound.append(material)
	visit(material.next_pass,origin,seen,bound)

extends RefCounted
## Source v6 shaders were authored with the map at world zero. Bind the map's
## placement once when it loads; do not change the source distances or textures.
const SHADERS=["backdrop_haze.gdshader","tunnel_fade.gdshader","ground_surface.gdshader","downtown_paving.gdshader","district_asphalt.gdshader"]
static func bind(map: Node3D) -> Array:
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
	var paving=[]
	for material in bound:
		if material.shader.resource_path.get_file()=="downtown_paving.gdshader": paving.append(material)
	map.set_meta("paving_materials",paving)
	return bound
static func visit(material: Material,origin: Vector3,seen: Dictionary,bound: Array):
	if not material or seen.has(material): return
	seen[material]=true
	if material is ShaderMaterial and material.shader and material.shader.resource_path.get_file() in SHADERS:
		material.set_shader_parameter("map_origin",origin)
		bound.append(material)
	visit(material.next_pass,origin,seen,bound)

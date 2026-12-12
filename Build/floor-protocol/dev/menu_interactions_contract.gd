extends RefCounted
const Cache=preload("res://scripts/prepared_interactions.gd")
const Face=preload("res://scripts/campaign/face_geometry.gd")
const EXPRESSIONS=["smile","silent"]

static func build_scene(owner: Node) -> Array:
	var stage=preload("res://scripts/menu_stage.gd").new()
	owner.add_child(stage)
	stage.set_process(false)
	stage.scene=load("res://scenes/night_registry_menu.tscn").instantiate()
	stage.add_child(stage.scene)
	var props=preload("res://scripts/menu_props.gd").new()
	stage.add_child(props)
	props.build(stage)
	return [stage,props]

static func same_expression(a: ArrayMesh,b: ArrayMesh) -> bool:
	if a==null or a.get_surface_count()!=1 or a.get_blend_shape_count()!=1 or a.get_blend_shape_name(0)!=b.get_blend_shape_name(0) or a.blend_shape_mode!=b.blend_shape_mode:
		return false
	# Compare actual stored position/normal buffers. The dummy renderer keeps
	# these surfaces but cannot decode blend shapes through the rendering API.
	var actual: Dictionary=a.get("_surfaces")[0]
	var expected: Dictionary=b.get("_surfaces")[0]
	for key in ["format","primitive","vertex_count","aabb","vertex_data","blend_shapes"]:
		if not actual.has(key) or not expected.has(key) or actual[key]!=expected[key]: return false
	return not actual.vertex_data.is_empty() and not actual.blend_shapes.is_empty()

static func inspect(product: Resource,stage: Node,props: Node) -> String:
	if product==null or product.version!=Cache.VERSION or product.inputs!=Cache.inventory():
		return "Menu interaction inputs are stale or incomplete"
	var expected={}
	# The real menu supplies both action colliders and architectural pick
	# blockers. Procedural label boxes are not recorded mesh intersections.
	for collider in props.colliders:
		var mesh=collider.get_parent()
		if mesh is MeshInstance3D and mesh.mesh:
			expected[str(stage.scene.get_path_to(mesh))]=mesh.mesh
	if expected.is_empty() or expected.size()!=product.collisions.size():
		return "Menu collider set differs from the live registration"
	for key in expected:
		var row=product.collisions.get(key,{})
		var mesh: Mesh=expected[key]
		if not row is Dictionary or row.get("source")!=mesh.resource_path or row.get("bounds")!=mesh.get_aabb() or not row.get("shape") is ConcavePolygonShape3D:
			return "Menu collider kind, path or source differs: "+key
		var exact: ConcavePolygonShape3D=mesh.create_trimesh_shape()
		if exact==null or row.shape.get_faces()!=exact.get_faces():
			return "Menu collider triangles differ: "+key
	if product.expressions.size()!=EXPRESSIONS.size():
		return "Menu expression set differs"
	for key in EXPRESSIONS:
		var actual=product.expressions.get(key)
		if not actual is ArrayMesh or not same_expression(actual,Face.build(key)):
			return "Menu expression geometry differs: "+key
	return ""

static func inspect_disk(owner: Node) -> String:
	var prior=Cache.disabled
	Cache.disabled=true
	var graph=build_scene(owner)
	Cache.disabled=prior
	var product=ResourceLoader.load(Cache.PATH,"",ResourceLoader.CACHE_MODE_IGNORE)
	var error=inspect(product,graph[0],graph[1])
	graph[0].free()
	return error

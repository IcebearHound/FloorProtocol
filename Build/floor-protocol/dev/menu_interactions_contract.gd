extends RefCounted
const Cache=preload("res://scripts/prepared_interactions.gd")
const Face=preload("res://scripts/campaign/face_geometry.gd")
const EXPRESSIONS=["smile","silent"]

# In this Godot revision get_dependencies() returns an empty list for
# GDScript. Follow only literal preloads while the source is available,
# in the order the boot compiler encounters them. These are read-ahead
# hints, never a replacement for a preload or an export dependency.
static func boot_media() -> PackedStringArray:
	var boot=preload("res://scripts/startup.gd")
	var literal=RegEx.create_from_string(r'\b(?:preload\s*\(\s*|type="Script"\s+path=)"(res://[^"]+)"')
	var seen={}
	var media=PackedStringArray()
	# Preserve the desk's entire order. Only spare reader time reaches
	# textures and shaders needed by the next, shared player scripts.
	var runtime=preload("res://scripts/campaign/startup_runtime.gd")
	for path in boot.SCRIPTS+boot.SERVICES+runtime.SHARED:
		collect_media(path,literal,seen,media)
	return media

static func collect_media(path: String,literal: RegEx,seen: Dictionary,media: PackedStringArray):
	if seen.has(path): return
	seen[path]=true
	if path.ends_with(".gd") or path=="res://scenes/main.tscn":
		if not FileAccess.file_exists(path): return
		for hit in literal.search_all(FileAccess.get_file_as_string(path)):
			collect_media(hit.get_string(1),literal,seen,media)
	elif path.get_extension() in ["jpg","png","svg","webp","ttf","otf","wav","ogg","gdshader"] and ResourceLoader.exists(path):
		media.append(path)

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
	if product.boot_media.is_empty() or product.boot_media!=boot_media():
		return "Boot media hints differ from the script inputs"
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

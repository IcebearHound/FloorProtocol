extends RefCounted
## Mesh-local picking shapes and exact linear facial deformation endpoints.
const VERSION=1
const PATH="res://assets/prepared/interactions.res"
static var recording=false
static var disabled=false
static var checked=false
static var data: Resource
static var hits=0
static var misses=0
static func inventory() -> Dictionary:
	var inputs={}
	for file in ["res://scenes/night_registry_menu.tscn","res://scripts/menu_props.gd","res://scripts/prepared_interactions.gd","res://scripts/prepared_interactions_data.gd","res://scripts/campaign/face_geometry.gd"]:
		inputs[file]=FileAccess.get_sha256(file)
	collect_inputs("res://assets/menu_registry",inputs)
	return inputs
static func collect_inputs(folder: String,inputs: Dictionary):
	var directory=DirAccess.open(folder)
	if not directory: return
	for file in directory.get_files():
		if file.ends_with(".uid"): continue
		var full=folder.path_join(file)
		# A first editor import can rewrite the same sidecar. Its existing
		# content signature, not the save time, identifies the import settings.
		if file.ends_with(".import"):
			inputs[full]=[0,FileAccess.get_sha256(full)]
		else:
			inputs[full]=[FileAccess.get_modified_time(full),""]
	for child in directory.get_directories(): collect_inputs(folder.path_join(child),inputs)
static func available() -> bool:
	if disabled: return false
	if recording: return true
	if not checked:
		checked=true
		if ResourceLoader.exists(PATH): data=load(PATH)
		if data and (data.version!=VERSION or (OS.has_feature("editor") and data.inputs!=inventory())): data=null
	return data!=null
static func collision(scene: Node3D,mesh: MeshInstance3D) -> Shape3D:
	var key=str(scene.get_path_to(mesh))
	if available():
		if recording:
			var shape=mesh.mesh.create_trimesh_shape()
			data.collisions[key]={"shape":shape,"source":mesh.mesh.resource_path,"bounds":mesh.mesh.get_aabb()}
			return shape
		if data.collisions.has(key):
			var entry=data.collisions[key]
			if entry.source==mesh.mesh.resource_path and entry.bounds==mesh.mesh.get_aabb():
				hits+=1; return entry.shape
	misses+=1
	return mesh.mesh.create_trimesh_shape()
static func expression(kind: String) -> ArrayMesh:
	var key="smile" if kind=="smile" else "silent"
	if available() and data.expressions.has(key): return data.expressions[key]
	return preload("res://scripts/campaign/face_geometry.gd").build(key)

extends RefCounted
## Bake the thermal appearance and spatial index, not another copy of the
## map's meshes. Occluders retain their triangle data for strict verification.
const VERSION=3
const Registry=preload("res://scripts/campaign/phone_thermal_scene.gd")
const CHUNK_SIZE=96
const MAPS=["res://scenes/neighborhood/huaiyin_v6.scn","res://scenes/safe07_intake.tscn"]
static var recording=false
static var checked=false
static var data: Resource

static func path() -> String:
	return "res://assets/prepared/thermal_"+RenderingServer.get_current_rendering_method()+".res"

# A direct chapter transition can precede the asynchronous startup check.
# An editor bake may still refer to a discarded generation of external
# geometry. Reject it before uploading any of the obsolete chunks.
static func pages_present() -> bool:
	if not OS.has_feature("editor"): return true
	for dependency in ResourceLoader.get_dependencies(path()):
		var resource=str(dependency).split("::")
		var fallback=resource[-1]
		if not fallback.begins_with("res://assets/prepared/startup_"): continue
		if FileAccess.file_exists(fallback): continue
		if str(resource[0]).begins_with("uid://") and ResourceLoader.exists(resource[0]): continue
		return false
	return true

static func available() -> bool:
	if recording: return true
	if not checked:
		checked=true
		if ResourceLoader.exists(path()) and pages_present(): data=load(path())
		if data and (data.version!=VERSION or data.renderer!=RenderingServer.get_current_rendering_method()): data=null
		if data and OS.has_feature("editor"):
			var offline=preload("res://scripts/campaign/offline_preparation.gd")
			if not offline.inputs_match(data.inputs,offline.current_inputs()): data=null
	return data!=null

static func entry(scene_path: String) -> Dictionary:
	if not available() or recording: return {}
	return data.maps.get(scene_path,{})

static func bake(map: Node3D,scene_path: String):
	assert(DisplayServer.get_name()!="headless","Thermal MultiMesh baking requires a real renderer")
	var manager=Registry.new()
	manager.reset([map])
	while not manager.pending.is_empty(): manager.pump_registry()
	var holder=Node3D.new(); map.get_parent().add_child(holder); manager.bind(holder)
	# Include the warm material even if this chapter starts without residents.
	manager.material(34.0)
	var chunks=[]; var rows=[]; var chunk=Node3D.new(); holder.add_child(chunk)
	for id in manager.registry_order:
		manager.create_proxy(id,true)
		var row=manager.entries[id]; var source=row.source.get_ref(); var proxy: Node3D=row.proxy
		proxy.reparent(chunk,true); proxy.owner=chunk; proxy.name="Proxy"+str(rows.size())
		proxy.hide()
		var address=[]; var ancestor=source
		while ancestor!=map:
			address.push_front(ancestor.get_index()); ancestor=ancestor.get_parent()
		var record={"path":map.get_path_to(source),"address":address,"name":str(source.name),"class":source.get_class(),"bounds":row.bounds,"cells":row.cells,"dynamic":row.dynamic,"temperature":row.temperature}
		if proxy is GeometryInstance3D: record.layout=Registry.mesh_layout(source)
		rows.append(record)
		if rows.size()==CHUNK_SIZE:
			chunks.append(pack_chunk(chunk,rows)); rows=[]; chunk=Node3D.new(); holder.add_child(chunk)
	if not rows.is_empty(): chunks.append(pack_chunk(chunk,rows))
	data.maps[scene_path]={"origin":map.global_transform,"chunks":chunks,"count":manager.entries.size(),"materials":manager.materials.duplicate()}
	print("THERMAL_MAP_BUILT ",scene_path," objects=",manager.entries.size()," chunks=",chunks.size())
	manager.clear(true); holder.free()

static func pack_chunk(chunk: Node3D,rows: Array) -> Dictionary:
	var scene=PackedScene.new(); var error=scene.pack(chunk)
	assert(error==OK)
	return {"scene":scene,"rows":rows}

extends SceneTree
## Repair fully expanded imported scenes before instantiation. Godot 4.5 loses
## inherited children if a serialized node specifies both a type and an instance.
var failures=[]
var repaired=0
var temporary=""

func _initialize(): call_deferred("run")

func repair(scene: PackedScene,label: String) -> PackedScene:
	var state=scene.get_state(); var mixed=0
	for i in state.get_node_count():
		if state.get_node_instance(i)!=null and not str(state.get_node_type(i)).is_empty(): mixed+=1
	if mixed==0: return scene
	var path=temporary.path_join("expanded.tscn")
	if ResourceSaver.save(scene,path)!=OK: failures.append("Cannot inspect "+label); return scene
	var text=FileAccess.get_file_as_string(path)
	var expression=RegEx.new()
	expression.compile('(?m)^(\\[node [^\\n]* type="[^\\n]*?) instance=(?:ExtResource|SubResource)\\("[^"\\n]+"\\)([^\\n]*\\])$')
	if expression.search_all(text).size()!=mixed: failures.append("Unexpected scene syntax "+label); return scene
	FileAccess.open(path,FileAccess.WRITE).store_string(expression.sub(text,"$1$2",true))
	var result=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not result: failures.append("Cannot flatten "+label); return scene
	var next=result.get_state()
	if next.get_node_count()!=state.get_node_count(): failures.append("Node count changed "+label); return scene
	for i in state.get_node_count():
		if next.get_node_name(i)!=state.get_node_name(i) or next.get_node_type(i)!=state.get_node_type(i) or next.get_node_path(i)!=state.get_node_path(i):
			failures.append("Node address changed "+label); return scene
		if next.get_node_property_count(i)!=state.get_node_property_count(i): failures.append("Properties changed "+label); return scene
	result.resource_path=""
	repaired+=mixed
	print("SCENE_OWNERSHIP_REPAIRED ",label," expanded_instances=",mixed)
	return result

func save(resource: Resource,path: String,output: String):
	var target=path if output.is_empty() else output.path_join(path.trim_prefix("res://"))
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	if ResourceSaver.save(resource,target,ResourceSaver.FLAG_COMPRESS)!=OK: failures.append("Cannot save "+target)

func run():
	var output=OS.get_environment("FLOOR_SCENE_REPAIR_OUTPUT")
	temporary="user://qa-scene-ownership/"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(temporary)
	var garden_path="res://scenes/neighborhood/courtyard_garden.scn"
	var garden=load(garden_path); var fixed=repair(garden,garden_path)
	if fixed!=garden: save(fixed,garden_path,output)
	for renderer in ["forward_plus","gl_compatibility"]:
		var path="res://assets/prepared/world_"+renderer+".res"
		if not ResourceLoader.exists(path): continue
		var cache=load(path); var changed=false
		for key in cache.steps:
			for addition in cache.steps[key].added:
				var scene=repair(addition.scene,renderer+"/"+key)
				if scene!=addition.scene: changed=true; addition.scene=scene
		if changed: save(cache,path,output)
	DirAccess.remove_absolute(temporary.path_join("expanded.tscn")); DirAccess.remove_absolute(temporary)
	for failure in failures: push_error(failure)
	print("SCENE_OWNERSHIP_COMPLETE repaired=",repaired," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

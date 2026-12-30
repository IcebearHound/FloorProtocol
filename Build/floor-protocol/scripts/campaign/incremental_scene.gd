extends RefCounted
## Cooperatively instantiate flattened static package pieces. Scripted scenes,
## inherited scenes, local resources and signal connections retain native Godot
## instantiation semantics. No active SceneTree is ever touched by a worker.
const STATIC_TYPES=["Node","Node3D","MeshInstance3D","MultiMeshInstance3D","StaticBody3D","CollisionShape3D","CollisionPolygon3D","OmniLight3D","SpotLight3D","DirectionalLight3D","Label3D","Marker3D","OccluderInstance3D"]
const NATIVE_LIMIT=48
var streamed_nodes=0
var native_scenes=0
func instantiate(packed: PackedScene,parent: Node,loading,ticket: int) -> Node:
	var state=packed.get_state()
	# Authored packages already split static branches into <=48 nodes. Native
	# instantiation of these bounded chunks preserves all engine semantics and
	# avoids scanning/setting every property twice in GDScript.
	if state.get_node_count()<=NATIVE_LIMIT:
		if ticket!=loading.generation or not is_instance_valid(parent): return null
		var native=packed.instantiate(); parent.add_child(native); native_scenes+=1
		return native
	var compatible=state.get_base_scene_state()==null and state.get_connection_count()==0
	var clock=Time.get_ticks_usec()
	for i in state.get_node_count():
		if not compatible: break
		if state.get_node_instance(i)!=null or str(state.get_node_type(i)) not in STATIC_TYPES:
			compatible=false; break
		var authored_name=str(state.get_node_name(i))
		if authored_name.validate_node_name()!=authored_name:
			compatible=false; break
		for property in state.get_node_property_count(i):
			var value=state.get_node_property_value(i,property)
			if state.get_node_property_name(i,property)==&"script" and value!=null or value is Resource and value.resource_local_to_scene:
				compatible=false; break
		if Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(parent): return null
			clock=Time.get_ticks_usec()
	if ticket!=loading.generation or not is_instance_valid(parent): return null
	if not compatible:
		var native=packed.instantiate(); parent.add_child(native); native_scenes+=1
		return native
	var nodes={}
	var result: Node
	for i in state.get_node_count():
		var node=ClassDB.instantiate(state.get_node_type(i)) as Node
		node.name=state.get_node_name(i)
		for property in state.get_node_property_count(i):
			node.set(state.get_node_property_name(i,property),state.get_node_property_value(i,property))
		for group in state.get_node_groups(i): node.add_to_group(group,true)
		var path=str(state.get_node_path(i))
		if i==0:
			result=node; parent.add_child(node)
		else:
			var parent_path=path.get_base_dir()
			if parent_path.is_empty(): parent_path="."
			nodes[parent_path].add_child(node); node.owner=result
			var sibling=state.get_node_index(i)
			if sibling>=0 and sibling<nodes[parent_path].get_child_count(): nodes[parent_path].move_child(node,sibling)
		nodes[path]=node; streamed_nodes+=1
		if Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(parent):
				if is_instance_valid(result): result.queue_free()
				return null
			clock=Time.get_ticks_usec()
	return result

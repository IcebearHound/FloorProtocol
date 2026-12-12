extends "res://huaiyin_v6/map/validate_map.gd"
var results: Array = []
func _initialize() -> void: call_deferred("run")
func traverse(p: Node3D, path: Array, label: String) -> void:
	p.walker.position = path[0]+Vector3(0,0.15,0)
	p.walker.velocity = Vector3.ZERO
	for i: int in 20:
		await physics_frame
		p.advance_walker(Vector3.ZERO,1.0/60)
	for target: Vector3 in path.slice(1):
		var reached := false
		for frame: int in 1500:
			var delta: Vector3 = target-p.walker.position
			delta.y = 0
			if delta.length()<0.16:
				reached = true
				break
			await physics_frame
			p.advance_walker(delta.normalized()*4,1.0/60)
			if p.walker.position.y < -13: break
		results.append({"route":label,"target":str(target),"actual":str(p.walker.position),"reached":reached})
		print(label," ",target," -> ",p.walker.position," ",reached)
		if not reached or absf(p.walker.position.y-target.y)>0.5:
			issues.append(label+" failed at "+str(target))
			break
func run() -> void:
	var p := (load("res://huaiyin_v6/preview/preview.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(p)
	p.set_physics_process(false)
	Engine.physics_ticks_per_second = 300
	Engine.time_scale = 5
	await physics_frame
	await physics_frame
	var station := p.world.get_node("Underground/B10") as Node3D
	var offsets = station.get_meta("assembled_segment_offsets")
	var platform: Vector3 = p.world.get_meta("metro_platform_port")
	var route: Array = Array(p.world.get_meta("metro_connector_path"))
	route.append_array(Array(p.world.get_meta("metro_maintenance_route")))
	for z: float in [-19,10,26,36.0]:
		route.append(station.global_transform*Vector3(11.35-12,1.39689,z))
	# Turn before the stair-mouth wall; retrace the same clear corner on return.
	route.append(station.global_transform*Vector3(15-12,1.39689,36.0))
	for xyz: Vector3 in [Vector3(15,1.39689,54),Vector3(15.5,5.58693,63),Vector3(15.5,5.58693,76),Vector3(29.5,11.31328,76)]:
		route.append(station.global_transform*Vector3(xyz.x-12,xyz.y,xyz.z+offsets[3]))
	var surface_exit: Vector3 = route.back()
	route.append(Vector3(surface_exit.x,0.15,62.0))
	await traverse(p,route,"sewer_platform_surface")
	if issues.is_empty():
		route.reverse()
		await traverse(p,route,"surface_platform_sewer")
	await traverse(p,[Vector3(-65,platform.y,-6.75),Vector3(-55,platform.y,-6.75),Vector3(-55,platform.y,6)],"mine_branch")
	var branch_z: float = p.world.get_meta("bathroom_branch_z")
	for id: String in ["A02","A03"]:
		var entry := p.world.get_node("Entrances/"+id+"_Bathroom") as Node3D
		var target: Vector3 = entry.get_meta("tunnel_position")
		await traverse(p,[Vector3(0,platform.y,branch_z+6),Vector3(0,platform.y,branch_z),Vector3(target.x,platform.y,branch_z),target],id+"_bathroom_branch")
	write_report("res://huaiyin_v6/qa/walk_validation.json",{"issues":issues,"results":results})
	print("WALK_VALIDATED ",issues)
	p.free()
	quit(0 if issues.is_empty() else 1)

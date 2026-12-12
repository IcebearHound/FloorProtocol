extends "res://scripts/campaign/home_upgrade_qa.gd"
func run():
	output="res://qa/v088-lift"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-access-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true
	await settle()
	check(c.map.has_node("BasementGarage"),"Shockface basement exists in actual residential scene")
	for z in [-20.0,-17.0,-14.0,-11.0,-8.0]:
		var hit=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c.ORIGIN+Vector3(8,-5,z),c.ORIGIN+Vector3(8,-10,z),1))
		print("RAMP_SAMPLE ",z," ",hit.position-c.ORIGIN if hit else "NONE"," ",hit.collider.get_path() if hit else "")
	p.position=c.ORIGIN+Vector3(12.4,-6.4,8.7); await settle()
	for at in [Vector3(12.4,-8,15.35),Vector3(9.6,-8,15.35),Vector3(9.6,-9.6,8.7),Vector3(8,-9.6,8),Vector3(8,-9.6,2),Vector3(8,-9.6,-7.7),Vector3(8,-6.4,-20.2)]: await walk(at,"basement access "+str(at))
	check(c.residential_space.contains(c,p.position),"ramp endpoint remains in authoritative world bounds")
	for at in [Vector3(8,-9.6,-7.7),Vector3(8,-9.6,8),Vector3(9.6,-9.6,8.7),Vector3(9.6,-8,15.35),Vector3(12.4,-8,15.35),Vector3(12.4,-6.4,8.7)]: await walk(at,"basement return "+str(at))
	await shot("garage",Vector3(8,-9.6,6),Vector3(0,-8.2,-2))
	await shot("garage-ramp",Vector3(8,-6.4,-22),Vector3(8,-8.5,-9))
	await shot("garage-stairs",Vector3(11,-6.4,8.7),Vector3(11,-7.5,14))
	var report={"checks":checks.size(),"failed":failures,"passed":failures.is_empty(),"details":checks}
	FileAccess.open(output.path_join("access-report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  ")); print("ACCESS_QA_RESULT ",JSON.stringify({"checks":checks.size(),"failed":failures}))
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)

extends "res://scripts/campaign/home_upgrade_qa.gd"
func sample(at: Vector3) -> Dictionary:
	return game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c.ORIGIN+at+Vector3(0,1,0),c.ORIGIN+at-Vector3(0,1,0),1))
func run():
	output="res://qa/v088-street"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-street-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true
	await settle()
	check(not c.map.has_node("NeighborhoodGrass"),"no generated grass after live environment initialization")
	check(c.map.has_node("BasementGarage"),"street repair preserves garage")
	check(c.map.get_meta("neighbor_apartments",0)==30,"street repair preserves thirty neighbor apartments")
	# Sweep both carriageways and module seams: all samples must hit asphalt,
	# never a raised sidewalk or floating collision on painted markings.
	for axis in [0,1]:
		var clear=true
		for step in range(81):
			var d=-15+step*.375
			for offset in [-2.3,0,2.3]:
				var at=Vector3(30+d,-6.55,28+offset) if axis==0 else Vector3(30+offset,-6.55,28+d)
				var hit=sample(at)
				if hit.is_empty() or absf(hit.position.y-c.ORIGIN.y+6.55)>.012: clear=false; print("ROAD_SAMPLE_BAD ",at," ",hit.get("position"))
		check(clear,"continuous unobstructed carriageway axis "+str(axis))
	var routes=[
		[Vector3(21,-6.4,23.5),Vector3(21,-6.4,32.5),Vector3(24.5,-6.4,32.5),Vector3(25.5,-6.4,33.5),Vector3(25.5,-6.4,37),Vector3(34.5,-6.4,37),Vector3(34.5,-6.4,33.5),Vector3(35.5,-6.4,32.5),Vector3(39,-6.4,32.5),Vector3(39,-6.4,23.5),Vector3(35.5,-6.4,23.5),Vector3(34.5,-6.4,22.5),Vector3(34.5,-6.4,19),Vector3(25.5,-6.4,19),Vector3(25.5,-6.4,22.5),Vector3(24.5,-6.4,23.5),Vector3(21,-6.4,23.5)],
		[Vector3(-18,-6.4,23.5),Vector3(-18,-6.4,32.5),Vector3(10,-6.4,32.5),Vector3(10,-6.4,40),Vector3(13,-6.4,41)]
	]
	for route in routes:
		p.position=c.ORIGIN+route[0]; await settle()
		for at in route.slice(1): await walk(at,"pedestrian route "+str(at))
	p.camera.cull_mask=1048571; p.avatar.hide()
	await shot("game-junction",Vector3(20,-6.4,22.3),Vector3(32,-6.2,25))
	await shot("game-crossing",Vector3(-22,-6.4,23),Vector3(-18,-6.4,29))
	var report={"checks":checks.size(),"failed":failures,"passed":failures.is_empty(),"details":checks}
	FileAccess.open(output.path_join("street-report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  ")); print("STREET_QA_RESULT ",JSON.stringify({"checks":checks.size(),"failed":failures}))
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)

extends "res://scripts/campaign/home_upgrade_qa.gd"
func run():
	output="res://qa/v088-lobby"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-lobby-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true
	await settle()
	check(c.targets.size()==95,"existing gameplay targets retained after service relocation")
	check(c.map.has_node("EntranceLobby") and c.map.has_node("LobbySecurityGuard"),"real lobby and security actor exist")
	check(not c.map.has_node("haunted_blackboard"),"old third-floor access-paper prop removed")
	check(c.targets.records.global_position.y< -5 and c.targets.power_home.global_position.y< -4,"records and distribution box on ground floor")
	p.position=c.ORIGIN+Vector3(13,-6.4,7.65); await settle(); await walk(Vector3(15,-6.4,7.65),"widened entrance north half")
	await walk(Vector3(15,-6.4,8.45),"entry turning space"); await walk(Vector3(13,-6.4,8.45),"widened entrance south half")
	for at in [Vector3(17,-6.4,8.55),Vector3(17,-6.4,15),Vector3(17,-6.4,19.2),Vector3(17,-6.4,22.4),Vector3(17,-6.4,23.5),Vector3(17,-6.4,8.55)]: await walk(at,"level entrance route "+str(at))
	var flat=true
	for x in [16.3,17.0,17.7]:
		for z in [8.6,11.19,11.21,15,18.99,19.01,21.99,22.01,22.49]:
			var at=c.ORIGIN+Vector3(x,-5.9,z); var ray=PhysicsRayQueryParameters3D.create(at,at-Vector3(0,1,0),1); var hit=game.get_world_3d().direct_space_state.intersect_ray(ray)
			flat=flat and not hit.is_empty() and absf(hit.position.y+6.4)<.012
	check(flat,"27 paving and threshold samples share a continuous ground elevation")
	c.perform(1,"observe","record","records"); check(c.public.evidence.has("d1_record"),"nearby security counter accepts in-person record query")
	c.model.data.evidence.erase("d1_record"); c.public=c.model.public_view()
	p.position=c.ORIGIN+Vector3(6.9,0,8); c.perform(1,"observe","record","records")
	check(not c.public.evidence.has("d1_record"),"obsolete third-floor query position rejected")
	p.position=c.ORIGIN+Vector3(17.5,-6.4,8.5); p.camera.position=Vector3(0,1.64,0); p.camera.look_at(c.targets.records.global_position); await settle()
	check(c.aim()=="records","first-person ray selects physical ledger")
	var click=InputEventMouseButton.new(); click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true
	check(c.actions.input(click),"left click on ledger consumed as an interaction")
	check(c.actions.talking=="records" and not c.panel.visible and is_instance_valid(c.actions.camera),"ledger click starts face-to-face security conversation")
	if is_instance_valid(c.actions.camera):
		var face=c.household_view.security_guard.global_position+Vector3(0,1.55,0)
		check((-c.actions.camera.global_basis.z).dot((face-c.actions.camera.global_position).normalized())>.99,"conversation camera faces real security actor")
	check(c.public.evidence.has("d1_record") and c.public.dialogue_log.back().speaker=="一楼保安 / 出入登记册","signed record and dialogue saved together")
	await shot("game-security",Vector3(17.5,-6.4,8.5),Vector3(20,-4.85,8.45)); c.actions.finish()
	for station in ["power_home","diagram_home"]:
		var target=c.targets[station]; p.position=Vector3(target.global_position.x,-6.4,8.0); p.camera.look_at(target.global_position); await settle()
		check(c.Reach.accessible(p,target) and c.aim()==station,"actual view reaches relocated "+station)
	p.position=c.ORIGIN+Vector3(16.15,-6.4,8); c.perform(1,"home_diagram","","diagram_home")
	check(c.public.get("home_tasks",{}).get("diagram",false),"relocated circuit diagram still records task information")
	c.model.save_game(); var loaded=c.State.new(); check(loaded.load_game(c.model.save_path) and loaded.data.evidence.has("d1_record"),"security evidence and dialogue survive save/load")
	var report={"checks":checks.size(),"failures":failures,"details":checks}; FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")); print("LOBBY_QA ",report)
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)

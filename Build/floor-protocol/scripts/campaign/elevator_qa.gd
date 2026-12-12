extends "res://scripts/campaign/home_upgrade_qa.gd"
func run():
	output="res://qa/v088-elevator"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-elevator-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true
	await settle(); c.elevator.tick(0); await settle()
	var e=c.elevator; var rig=c.map.get_node("ResidentialElevator")
	check(c.targets.size()==95,"five landing calls and a moving cabin control added")
	check(rig.get_meta("asset_source","")=="AssetPack/elevator/elevator.fbx","provided elevator asset used in real scene")
	check(c.actions.collect("lift_control",true).size()==5,"five distinct destination keys without modal menu")
	c.perform(1,"lift","0","lift_control"); check(c.model.data.elevator.queue.is_empty(),"remote cabin command rejected")
	p.position=c.ORIGIN+e.CENTER; p.camera.look_at(c.targets.lift_control.global_position); await settle()
	check(c.aim()=="lift_control" and c.Reach.accessible(p,c.targets.lift_control),"physical cabin controls can be aimed at and reached")
	for floor_index in [0,4,1,2,3]:
		p.position=c.ORIGIN+e.CENTER+Vector3(0,c.model.data.elevator.y,0); await settle()
		c.perform(1,"lift",str(floor_index),"lift_control")
		var previous=p.position; var max_step=0.0; var rode=false; var other_gates=true
		for frame in range(240):
			e.advance(.05); e.tick(0); await get_tree().physics_frame
			max_step=maxf(max_step,p.position.distance_to(previous)); previous=p.position; rode=rode or p.lift_riding
			if c.model.data.elevator.phase=="moving":
				for i in range(5): other_gates=other_gates and rig.get_node("Landing"+str(i)+"/ClosedGate").collision_layer==1
			if c.model.data.elevator.phase=="idle" and int(c.model.data.elevator.floor)==floor_index: break
		check(rode and not p.lift_riding,"passenger captured and released at floor "+str(floor_index))
		check(absf(p.position.y-e.HEIGHTS[floor_index])<.01,"passenger reaches actual elevation "+str(floor_index))
		check(max_step<.11,"continuous cabin motion without teleport "+str(floor_index))
		check(other_gates,"all landing doors closed while traveling "+str(floor_index))
		check(rig.get_node("Landing"+str(floor_index)+"/ClosedGate").collision_layer==0,"only arrived landing gate opens "+str(floor_index))
		await settle()
		check(not p.test_move(p.global_transform,Vector3(0,0,2.7)),"real capsule can leave cabin to hall "+str(floor_index))
		p.position=c.ORIGIN+Vector3(11,e.HEIGHTS[floor_index],7.1); await settle()
		check(not p.test_move(p.global_transform,Vector3(0,0,-2.4)),"real capsule can enter cabin from hall "+str(floor_index))
		check(c.residential_space.clear_position(c,p.position),"safe supported landing position "+str(floor_index))
	# Calls must be submitted from their corresponding physical floor button.
	p.position=c.ORIGIN+Vector3(12,0,7.0); c.perform(1,"lift","0","lift_call_0"); check(c.model.data.elevator.queue.is_empty(),"wrong-floor remote call cannot operate lift")
	p.position=c.ORIGIN+Vector3(12,-6.4,7); await settle(); c.perform(1,"lift","1","lift_call_1")
	check(c.model.data.elevator.queue==[1],"physical landing button queues its own floor")
	c.perform(1,"lift","1","lift_call_1"); check(c.model.data.elevator.queue==[1],"repeated call does not duplicate queue")
	c.model.data.elevator.queue=[]; c.model.data.elevator.dwell=0; p.position=c.ORIGIN+e.CENTER; c.perform(1,"lift","0","lift_control"); e.advance(.1); e.tick(0)
	c.remember_member(1); var saved=c.model.data.members[c.member_tokens[1]].position
	print("LIFT_SAVE_DIAGNOSTIC ",saved," riding=",p.lift_riding," state=",c.model.data.elevator)
	check(Vector3(saved[0],saved[1],saved[2]).is_equal_approx(c.ORIGIN+Vector3(11,0,7.1)),"mid-ride save restores to departure landing rather than shaft")
	check(c.model.valid(c.model.data),"moving elevator state is a valid save")
	for invalid in [{"floor":99},{"floor":"3"},{"floor":3,"queue":[9]},{"floor":3,"y":INF}]:
		var corrupt=c.model.data.duplicate(true); corrupt.elevator.merge(invalid,true)
		check(not c.model.valid(corrupt),"invalid elevator save rejected "+str(invalid))
	var at=p.position; e.tick(.5); check(p.position.is_equal_approx(at),"paused lift remains stopped")
	c.model.data.stage="breach"; c.public=c.model.public_view(); var queue=c.model.data.elevator.queue.duplicate(); c.perform(1,"lift","4","lift_control"); check(c.model.data.elevator.queue==queue,"breach emergency prevents new trips")
	var report={"checks":checks.size(),"failures":failures}; FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")); print("ELEVATOR_QA ",report)
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)

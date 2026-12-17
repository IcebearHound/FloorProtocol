extends "res://dev/qa_five_day_night.gd"
func run():
	root.unfocusable=true
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): out="res://qa"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-five-day-boarding.json"; await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	c.model.begin_five_day(26140929); c.State.FiveDay.enter(c.model,"D4-02"); c.public=c.model.public_view(); c.Layout.assign(c); c.public=c.model.public_view(); c.update_stage(); c.five_day.initialize_structure(); c.paused=false; c.failure=false
	var f=c.model.data.five_day; var module=c.five_day.preparation.boarding; var s=f.world.preparation
	check(c.targets.five_board_east.collision_layer==0,"unavailable boarding anchors do not intercept earlier window interactions")
	for step_id in ["route","food","water","order","pickup"]: f.done[step_id]=true
	module.grant(); c.public=c.model.public_view()
	module.visuals(); check(c.targets.five_board_east.collision_layer==4,"delivered material enables physical boarding interaction")
	check(s.board_kits==10,"community allocation exactly covers eight windows and two lock protections")
	module.grant(); check(s.board_kits==10,"supplement pickup cannot duplicate boarding materials")
	check(not module.guard("windows").is_empty(),"cannot declare full protection before work")
	var strokes=0
	for key in module.TASKS:
		await approach("five_board_"+key)
		var overlap=KinematicCollision3D.new()
		check(not game.local_player.test_move(game.local_player.global_transform,Vector3.ZERO,overlap,.001,true),"player work stance does not overlap solid furniture "+key)
		if overlap.get_collision_count()>0:
			print("BOARD_WORK_OVERLAP ",key," ",overlap.get_collider().get_path())
			var original=game.local_player.position; var candidates=[]
			for dx in range(-5,6):
				for dz in range(-5,6):
					game.local_player.position=original+Vector3(dx*.35,0,dz*.35)
					if not game.local_player.test_move(game.local_player.global_transform,Vector3.ZERO,null,.001,true) and c.Reach.accessible(game.local_player,c.targets["five_board_"+key]): candidates.append(game.local_player.position-c.ORIGIN)
			game.local_player.position=original
			candidates.sort_custom(func(a,b): return a.distance_to(original-c.ORIGIN)<b.distance_to(original-c.ORIGIN))
			print("BOARD_WORK_CANDIDATES ",key," ",candidates.slice(0,8))
		var task="board_"+key
		if not f.done.has(task):
			var count=module.remaining(s,task).size()
			var kits=s.board_kits
			await perform(task)
			c.public=c.model.public_view(); module.visuals()
			strokes+=1
			check(kits-s.board_kits==count,"one kit per previously bare pane or lock at "+key)
		else:
			check(not c.State.FiveDay.available(c.model.data,c.State.FiveDay.find_task(c.model.data,task)) and c.targets["five_"+task].collision_layer==0,"no second prompt on a triggered peer: "+key)
		check(s.boarding.get(key,false),"physical protection recorded "+key)
	check(s.board_kits==0 and strokes==6,"six strokes consume exactly ten material groups at ten places")
	await perform("windows")
	for key in module.boards:
		for plank in module.boards[key].rows:
			check(plank.visible and plank.get_child(1).collision_layer==1,"timber and physical collision enabled "+key)
	c.door_action(1,"bath_window"); check(not c.model.flag("bath_window_open"),"boarded upstairs exterior window cannot be opened through native shortcut")
	check(c.model.valid(c.model.data),"boarding state validates for saves")
	var saved=JSON.parse_string(JSON.stringify(s)); check(saved.boarding.size()==10 and saved.board_kits==0,"all physical sites survive JSON reconstruction")
	c.five_day.set_door("bath_door",true)
	for i in 150: await step()
	game.local_player.position=c.ORIGIN+module.Space.point(c,"A02",Vector3(-11.9,.57,-25.5))
	for at in [Vector3(-11.9,.57,-26.1),Vector3(-11.9,.57,-27.1),Vector3(-11.95,.57,-28.5)]: await walk_to(at)
	if DisplayServer.get_name()!="headless":
		var viewport=SubViewport.new(); viewport.size=Vector2i(1280,800); viewport.world_3d=c.map.get_world_3d(); root.add_child(viewport)
		var camera=Camera3D.new(); camera.cull_mask=1048571; viewport.add_child(camera); camera.current=true; viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		for key in module.WINDOWS:
			var row=module.WINDOWS[key]; camera.global_position=c.ORIGIN+module.Space.point(c,"A02",row[2])+Vector3.UP*1.4; camera.look_at(c.targets["five_board_"+key].global_position); await frames(10); await RenderingServer.frame_post_draw
			viewport.get_texture().get_image().save_png(out+"/five-day-boarding-"+key+".png")
		camera.global_position=c.ORIGIN+module.Space.point(c,"A02",Vector3(-6.3,5.25,-23.35)); camera.look_at(c.targets.five_board_bath.global_position); await frames(10); await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png(out+"/five-day-boarding-bath.png")
		viewport.queue_free()
	FileAccess.open(out+"/five-day-boarding.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FIVE_DAY_BOARDING ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

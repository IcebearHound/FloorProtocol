extends "res://dev/qa_phone_task_navigation.gd"
## Actual world geometry and host observation. Later-day states are explicit
## fixtures; this does not claim to replay shopping or the whole night chase.
var observations=0
func frames(count: int):
	for i in count: await physics_frame
func observe(count: int):
	for i in count:
		c.model.data.total_time+=1.0/60.0
		c.update_doors(1.0/60.0)
		c.public=c.model.public_view()
		c.five_day.interaction.tick(1.0/60.0)
		c.five_day.reinforcement.visuals()
		observations+=1
		await physics_frame
func approach(station: String):
	game.local_player.global_position=c.five_day.approach(station)
	game.local_player.velocity=Vector3.ZERO
	await frames(3)
	var target=c.five_day.station_target(station)
	check(c.Reach.accessible(game.local_player,target),"real work surface is reachable: "+station)
func look(station: String):
	var target=c.five_day.station_target(station); var p=game.local_player
	var direction=(target.global_position-p.global_position-Vector3.UP*1.64).normalized()
	p.yaw=atan2(-direction.x,-direction.z); p.pitch=asin(direction.y)
	p.rotation.y=p.yaw; p.camera.rotation=Vector3(p.pitch,0,0)
func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output=OS.get_user_data_dir().path_join("qa-task-workflow")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-output="): output=arg.trim_prefix("--qa-output=")
	DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true
	game=IsolatedGame.new(); root.add_child(game)
	await process_frame; await process_frame
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c=game.campaign; c.model.save_path="user://qa-task-workflow.json"
	var deadline=Time.get_ticks_msec()+30000
	while (not is_instance_valid(game.menu_stage) or not game.menu_stage.room_interactive()) and Time.get_ticks_msec()<deadline: await process_frame
	check(game.phase=="menu" and game.menu_stage.room_interactive(),"production menu is ready")
	game.menu_stage.choose("chair",game.hud)
	deadline=Time.get_ticks_msec()+180000
	while (not c.active or game.campaign_loading.busy) and Time.get_ticks_msec()<deadline: await process_frame
	check(c.active and not game.campaign_loading.busy,"actual menu Start finishes world preparation")
	if not c.active or game.campaign_loading.busy: finish_workflow(); return
	# CollisionObject3D removes itself from physics when the whole game tree
	# is PROCESS_MODE_DISABLED. Freeze scripts while keeping real colliders.
	game.set_process(false); game.set_physics_process(false)
	for node in game.find_children("*","Node",true,false):
		if node.get_script()!=null: node.set_process(false); node.set_physics_process(false)
	c.handbook.phone.lock.load_profile(); c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true
	c.model.begin_five_day(261025); c.State.FiveDay.enter(c.model,"D3-05")
	c.model.data.five_day.history.append("D3-01")
	c.public=c.model.public_view(); c.Layout.assign(c); c.public=c.model.public_view(); c.update_stage()
	c.five_day.initialize_structure()
	c.five_day.reinforcement.visuals()
	c.close_panel(); c.paused=false; c.failure=false; game.ui_block=false
	var w=c.five_day; var f=c.model.data.five_day
	check(w.reinforcement.crate.is_visible_in_tree(),"actual repair crate is visible in staged work scene")
	await approach("repair_crate"); look("repair_crate")
	w.transact(1,"five_act","D3-05/materials","repair_crate")
	check(f.done.has("materials"),"materials are actually collected before inspections unlock")
	if not f.done.has("materials"):
		print("MATERIAL_CONTEXT ",w.request_context(1,"repair_crate")," notice=",c.notice.text)
		finish_workflow(); return
	var before=int(f.items.repair_stock)
	await approach("front_frame"); look("front_frame")
	game.local_player.yaw+=PI; game.local_player.rotation.y=game.local_player.yaw
	await observe(70)
	check(not f.done.has("front_check"),"nearby frame cannot complete while looking away")
	look("front_frame"); await observe(18)
	check(not f.done.has("front_check"),"brief glance cannot finish the inspection")
	game.ui_block=true; await observe(60)
	check(not f.done.has("front_check"),"phone or menu blocks automatic inspection")
	game.ui_block=false; look("front_frame"); await observe(18)
	check(not f.done.has("front_check"),"interrupted observation restarts its duration")
	game.local_player.local=false; game.local_player.focus_blocked=true
	await observe(60)
	check(not f.done.has("front_check"),"replicated remote-menu busy flag prevents inspection")
	game.local_player.local=true; game.local_player.focus_blocked=false
	# Put a real opaque collider between eye and work surface.
	var target=w.station_target("front_frame"); var eye=game.local_player.global_position+Vector3.UP*1.5
	var blocker=StaticBody3D.new(); w.root.add_child(blocker); blocker.collision_layer=1
	blocker.global_position=(eye+target.global_position)*.5
	var shape=CollisionShape3D.new(); var box=BoxShape3D.new(); box.size=Vector3(.6,.6,.15); shape.shape=box; blocker.add_child(shape)
	await frames(3); await observe(65)
	check(not f.done.has("front_check"),"real wall occlusion prevents inspection")
	blocker.free(); await frames(3); look("front_frame"); await observe(65)
	check(f.done.has("front_check"),"clear sustained gaze completes front inspection without E or a menu")
	for row in [["back_check","back_door"],["shutter_check","garage_shutter"],["inner_check","garage_inner"]]:
		await approach(row[1]); look(row[1]); await observe(65)
		check(f.done.has(row[0]),"actual gaze completes physical inspection: "+row[0])
	check(int(f.items.repair_stock)==before,"inspection cannot spend reinforcement materials")
	check(not f.done.has("front_fit") and not f.done.has("front_test") and not f.done.has("front"),"automatic inspection does not bypass installation, actual door closure or latch")
	await approach("back_door"); c.task_focus.reset(); c.public=c.model.public_view()
	check(c.handbook.destination()=="five_frame_back" and c.goal_text()=="打开后门，露出锁座","world marker and HUD recommend the nearby remaining work")
	var nav=c.handbook.navigation
	nav.waypoint(c,c.handbook.destination(),game.local_player.global_position-c.ORIGIN,w.station_target("back_door").global_position-c.ORIGIN)
	check(nav.native_reachable,"recommended work approach has a real navigation path")
	# Stage a completed lure with actual bodies outside the house/alarm radius.
	w.preparation.initialize("D4-02"); c.State.FiveDay.enter(c.model,"D4-04"); w.initialize_event()
	f=c.model.data.five_day
	f.done={"signal":true,"close":true}
	f.world["night"]={"broken":false,"glass_fixed":false}
	f.world["window"]={"broken":false,"boarded":false}
	c.model.data.spiderbot.destroyed=true; c.model.data.spiderbot.signal_lost_at=0.0
	w.spawn_actor("intruder_0",0,w.preparation.ALARM+Vector3(80,0,0),"wreck_wait")
	for key in w.intrusion.members()+w.lure.loss.members():
		var state=f.world.actors[key]; var at=w.preparation.ALARM+Vector3(80,0,0)
		state.position=[at.x,at.y,at.z]; state.chasing=false; w.actor_node(key,state)
	for key in w.reinforcement.DOORS.values(): w.set_door(key,false)
	await observe(100)
	check(w.lure.recovery.safe(),"staged recovery still proves actual threatening bodies are distant")
	var stock=int(c.model.data.supplies.parts)
	for row in [["patch_back","back_door"],["patch_side","side_window"]]:
		await approach(row[1]); look(row[1]); await observe(75)
		check(f.done.has(row[0]),"intact original panel completes by real inspection: "+row[0])
	check(int(c.model.data.supplies.parts)==stock,"intact panels do not create a material charge")
	# A newly damaged panel must return to actual held work.
	f.done.erase("patch_side"); f.world.window.broken=true; f.world.window.boarded=false
	w.interaction.reset(); c.public=c.model.public_view()
	await approach("side_window"); look("side_window"); await observe(90)
	check(not f.done.has("patch_side") and w.Rules.find_task(c.model.data,"patch_side").mode=="hold","gaze cannot silently repair a damaged panel")
	c.public=c.model.public_view(); c.refresh_objective_hud()
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join("recovery-workflow.png"))
	finish_workflow()
func finish_workflow():
	var report={"checks":checks.size(),"failures":failures,"details":checks,"observationFrames":observations,"scope":"Real menu Start, current house geometry/LOS/reach, four automatic frame inspections, navigation, explicit post-lure physical-body fixture and intact/damaged panel behavior. No continuous D3/D4 route, no multiplayer, no performance claim."}
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("TASK_WORKFLOW_NATIVE_RESULT ",checks.size()," checks; ",failures.size()," failures")
	game.process_mode=Node.PROCESS_MODE_INHERIT; c.public=c.model.public_view(); game.request_quit()

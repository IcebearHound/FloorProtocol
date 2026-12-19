extends "res://dev/qa_five_day_world.gd"
# Isolate window activation, not the phone hit test. A background
# window intentionally consumes mouse input before GUI dispatch.
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false

func run():
	root.unfocusable=true
	game=preload("res://dev/qa_isolated_game.gd").new(); root.add_child(game); await frames(); c=game.campaign
	var source=OS.get_environment("FLOOR_PROTOCOL_LOSS_SAVE")
	if source.is_empty(): source="user://qa-five-day-robot-loss-complete.json"
	var fixture=c.State.new()
	if not fixture.load_game(source) or fixture.data.five_day.event!="D4-04" or not fixture.data.spiderbot.get("destroyed",false):
		push_error("Expected a D4-04 save after physical robot loss"); quit(1); return
	c.model.save_path="user://qa-five-day-loss-presentation.json"
	if not fixture.save_game(c.model.save_path): quit(1); return
	await game.campaign_loading.begin(true); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	check(c.public.five_day.event=="D4-04" and c.public.spiderbot.destroyed,"load completed physical lure fixture")
	c.handbook.phone.lock.load_profile(); c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true
	c.paused=false; c.failure=false
	var loss=c.five_day.lure.loss; var s=c.model.data.spiderbot
	for i in 3: await step()
	var space=c.map.get_world_3d().direct_space_state
	for i in loss.FLANKS.size():
		var at=c.ORIGIN+loss.FLANKS[i]; var shape=CapsuleShape3D.new(); shape.radius=.26; shape.height=1.68
		var query=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.87); query.collision_mask=9
		check(space.intersect_shape(query,1).is_empty(),"flank spawn capsule clear "+str(i))
		var ground=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.1,at-Vector3.UP*.4,9))
		check(not ground.is_empty() and ground.normal.y>.9,"flank spawn has real walkable support "+str(i))
	c.model.data.total_time=float(s.destroyed_at)+.7; c.public=c.model.public_view()
	var previous=loss.reduced; loss.reduced=false; c.handbook.open("spiderbot",false); c.spiderbot.tick(1.0/60)
	await capture("roll-clean")
	check(c.spiderbot.camera.rotation.z>.9 and c.spiderbot.camera.rotation.z<1.42,"single physical impact, not a spinning horizon")
	var box=c.panel_body.find_child("ReducedRobotRoll",true,false) as CheckBox
	check(is_instance_valid(box),"reduced-motion option is reachable on robot page")
	if box: box.button_pressed=true
	c.spiderbot.tick(1.0/60)
	check(loss.reduced and absf(c.spiderbot.camera.rotation.z-.28)<.01,"actual UI checkbox selects static tilt")
	var config=ConfigFile.new(); config.load(loss.PREFS)
	check(config.get_value("camera","reduced_robot_roll",false),"rotation preference saved locally")
	await capture("reduced-clean")
	var reduced_pose=c.spiderbot.camera.global_transform
	c.model.data.total_time+=1.5; c.public=c.model.public_view(); c.spiderbot.tick(1./60)
	check(c.spiderbot.camera.global_transform.is_equal_approx(reduced_pose),"static preference also stops bouncing")
	if box: box.button_pressed=previous
	c.model.data.total_time=float(s.destroyed_at)+2.8; c.public=c.model.public_view(); c.spiderbot.tick(1.0/60)
	await capture("fault-clean")
	var landed=c.spiderbot.camera.global_transform
	c.model.data.total_time+=.5; c.public=c.model.public_view(); c.spiderbot.tick(1./60)
	check(c.spiderbot.camera.global_transform.is_equal_approx(landed),"only the transmission degrades once the lens is on the ground")
	c.model.data.total_time=float(s.signal_lost_at)+1; c.public=c.model.public_view(); c.spiderbot.tick(1.0/60)
	await capture("no-signal-clean")
	check(is_instance_valid(loss.loss_label) and loss.loss_label.is_visible_in_tree(),"post-cutoff no-signal overlay remains visible")
	c.model.data.total_time=float(s.signal_lost_at)+1.8; c.public=c.model.public_view(); c.spiderbot.tick(1.0/60)
	check(is_instance_valid(c.spiderbot.console) and not is_instance_valid(c.spiderbot.console.echo),"a restored wreck never plays the witness-only signal")
	var track=loss.loss_label
	var last=s.last_record
	check(track.path[-1].distance_to(Vector2(last.position[0],last.position[2]))<.001 and track.charge==int(last.battery),"broken endpoint and final battery come from the saved unit")
	if DisplayServer.get_name()!="headless" and last.route.size()>=2:
		check(track.strip_key.is_visible_in_tree() and track.total>0 and not box.visible,"after the cut, travel record replaces roll toggle")
		if track.needle.size.x<=0: await capture("wait")
		game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
		var prior=last.duplicate(true)
		await process_frame; await process_frame
		var bar=track.needle
		var t=track.get_global_transform_with_canvas()
		var a=t*(bar.position+bar.size*Vector2(.84,.5))
		var b=t*(bar.position+bar.size*Vector2(.25,.5))
		var motion=InputEventMouseMotion.new(); motion.position=a; motion.global_position=a
		root.push_input(motion,true)
		check(root.gui_get_hovered_control()==track,"pointer hits the active recorded timeline")
		for down in [true,false]:
			var mouse=InputEventMouseButton.new()
			mouse.button_index=MOUSE_BUTTON_LEFT; mouse.position=a if down else b; mouse.global_position=mouse.position; mouse.pressed=down
			root.push_input(mouse,true); await process_frame
			if down:
				var move=InputEventMouseMotion.new(); move.position=b; move.global_position=b; move.relative=b-a; move.button_mask=MOUSE_BUTTON_MASK_LEFT; root.push_input(move,true)
				await process_frame
				check(track.dragging and absf(track.cursor-.25)<.01,"real pointer scrubs the travelled line")
		await capture("trace")
		check(not track.dragging and absf(track.cursor-.25)<.01 and not track.replaying and s.last_record==prior,"release is stationary and leaves last telemetry intact")
		check(c.spiderbot.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"the recorder never asks the destroyed lens to render")
	var notices=c.services.notifications
	check(not notices.robot_online,"destroyed device never reports live readiness")
	check(notices.entries.any(func(entry): return str(entry.key).begins_with("robot:destroyed:")),"device-loss notice is stored for all local observers")
	var enemy=c.five_day.actors.lure_flank_0; var state=c.model.data.five_day.world.actors.lure_flank_0
	var at=enemy.position; var player=game.local_player; var home=player.global_position
	player.global_position=enemy.global_position+Vector3(0,0,2.5)
	for i in 25: await step()
	check(state.phase=="lure_chase" and enemy.position.distance_to(at)>.2,"additional flank threat physically pursues exposed human")
	player.global_position=home
	for i in 170: await step()
	check(state.phase=="wreck_wait","flank chase expires to wreck duty without bedroom route indexing")
	print("FIVE_DAY_LOSS_PRESENTATION ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

func capture(label: String):
	if DisplayServer.get_name()=="headless": return
	await process_frame; await RenderingServer.frame_post_draw
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output="res://qa"
	root.get_texture().get_image().save_png(output.path_join("five-day-robot-loss-"+label+".png"))

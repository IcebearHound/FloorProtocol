extends "res://dev/qa_five_day_lure.gd"
func _initialize():
	OS.set_environment("FIVE_DAY_SURVEY_LURE","1")
	call_deferred("run")

func verify_robot_loss():
	var loss=c.five_day.lure.loss; var f=c.model.data.five_day
	var initial={}; var largest=0.0; var previous={}
	for key in loss.members(): initial[key]=c.five_day.actors[key].position
	var player_camera=game.local_player.camera.global_transform
	for i in 2400:
		game.pointer.focused=true; c.spiderbot.send_clock=999
		c.spiderbot.submit(1,Vector3.ZERO); c.spiderbot.tick(1.0/60); await step()
		for key in loss.members():
			var at=c.five_day.actors[key].position
			if previous.has(key): largest=maxf(largest,at.distance_to(previous[key]))
			previous[key]=at
		if c.model.data.spiderbot.get("destroyed",false): break
	check(c.model.data.spiderbot.get("destroyed",false),"all real flank and original bodies surround the robot before loss")
	check(largest<.12,"flanking motion uses continuous collision movement")
	for key in loss.members()+c.five_day.intrusion.members():
		var body=c.five_day.actors[key]
		print("LOSS_BODY ",key," ",body.position," phase=",f.world.actors[key].phase," route=",body.navigator.route)
		for i in body.get_slide_collision_count(): print("LOSS_BLOCKER ",body.get_slide_collision(i).get_collider().get_path())
	if c.model.data.spiderbot.get("destroyed",false):
		var s=c.model.data.spiderbot; var at=bot.position; var charge=s.battery; var inventory=c.model.data.supplies.duplicate(true)
		check(c.spiderbot.sessions.is_empty() and not c.spiderbot.controls(1),"loss releases all authenticated controllers")
		check(not f.world.preparation.bot_alarm and f.world.lure.source=="wreck","destroyed alarm turns off without recalling enemies")
		check(not loss.ended(),"loss has real transmission interval before no signal")
		c.five_day.lure.request(1,"signal"); check(not f.done.has("signal"),"premature no-signal confirmation rejected")
		loss.reduced=false
		for i in 65: c.spiderbot.tick(1.0/60); await step()
		check(is_instance_valid(c.spiderbot.console) and c.spiderbot.console.dead,"already open live page switches to saved record after loss")
		check(game.local_player.camera.global_transform.is_equal_approx(player_camera),"robot roll leaves human first-person camera untouched")
		check(absf(c.spiderbot.camera.rotation.z)>.2,"viewing robot channel receives rotation")
		await capture("roll")
		loss.reduced=true; c.spiderbot.tick(1.0/60)
		check(absf(c.spiderbot.camera.rotation.z-.28)<.01,"reduced rotation uses fixed tilt")
		await capture("reduced")
		c.close_panel(); var camera=c.spiderbot.camera.global_transform
		for i in 20: c.spiderbot.tick(1.0/60); await step()
		check(camera.is_equal_approx(c.spiderbot.camera.global_transform),"non-viewer receives no camera motion")
		for value in ["connect","dock","pack","battery","jump","lamp","inspect","alarm","window_out"]: c.spiderbot.transact(1,value,"spider_dock")
		check(s.get("destroyed",false) and not s.packed and s.battery==charge and c.model.data.supplies==inventory and bot.position.distance_to(at)<.01,"all native transaction paths preserve destroyed device and resources")
		for i in 160: c.spiderbot.tick(1.0/60); await step()
		c.handbook.open("spiderbot",false); c.spiderbot.tick(1.0/60)
		check(loss.ended() and loss.loss_label.visible and c.spiderbot.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"late viewer sees no signal without replay")
		await capture("no-signal")
		c.five_day.lure.request(1,"signal"); check(f.done.has("signal") and f.branches.bot_destroyed,"actual no-signal state unlocks narrative confirmation")
		check(c.model.valid(c.model.data),"destroyed device and full encounter remain save-valid")
		c.model.save_game(); var reloaded=c.State.new()
		var loaded=reloaded.load_game(c.model.save_path)
		check(loaded,"destroyed encounter loads through production save validator")
		check(loaded and equivalent(reloaded.data.spiderbot.last_record,s.last_record),"saved last coordinates, route and actions round-trip within JSON precision")
		c.model.save_game("user://qa-five-day-robot-loss-complete.json")
		var invalid=s.duplicate(true); invalid.last_record.position=["bad",0,0]
		check(not c.spiderbot.Rules.valid(invalid),"malformed wreck coordinates rejected")
		c.spiderbot.reset(); c.spiderbot.setup(c); bot=c.spiderbot.actor; c.spiderbot.tick(1.0/60)
		check(bot.position.distance_to(at)<.01 and s.battery==charge and s.destroyed,"map reconstruction preserves wreck rather than docking or charging")
		var enemy=c.five_day.actors.intruder_0
		c.five_day.lure.resume_actor(enemy,f.world.actors.intruder_0)
		check(f.world.actors.intruder_0.phase=="lure_wreck","ended human pursuit returns to wreck rather than bedroom")
		await overview()
	print("FIVE_DAY_ROBOT_LOSS ",checks," checks ",failures.size()," failures")
	FileAccess.open("res://qa/five-day-robot-loss.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

func capture(title: String):
	if DisplayServer.get_name()=="headless": return
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/five-day-robot-loss-"+title+".png")

func equivalent(a: Variant,b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int): return absf(float(a)-float(b))<1e-8
	if a is Array and b is Array:
		if a.size()!=b.size(): return false
		for i in a.size():
			if not equivalent(a[i],b[i]): return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size()!=b.size(): return false
		for key in a:
			if not b.has(key) or not equivalent(a[key],b[key]): return false
		return true
	return a==b

func overview():
	if DisplayServer.get_name()=="headless": return
	var viewport=SubViewport.new(); viewport.size=Vector2i(1280,800); viewport.world_3d=c.map.get_world_3d(); root.add_child(viewport)
	var camera=Camera3D.new(); viewport.add_child(camera); camera.cull_mask=1048571
	camera.global_position=bot.global_position+Vector3(4,3,5); camera.look_at(bot.global_position+Vector3.UP*.4); camera.current=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await process_frame; await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png("res://qa/five-day-robot-loss-wreck.png"); viewport.queue_free()

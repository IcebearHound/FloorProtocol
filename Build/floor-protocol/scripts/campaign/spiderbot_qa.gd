extends "res://scripts/campaign/neighbor_jobs_qa.gd"
var bot
func run():
	output="res://qa/v088-spiderbot"; game.campaign.model.save_path="user://qa-spiderbot-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true; p.camera.cull_mask=1048571
	bot=c.spiderbot.actor
	await settle()
	check(c.map.has_node("SpiderbotDuct"),"physical maintenance duct exists")
	check(c.game.clear_line(c.ORIGIN+Vector3(7,.3,-5.6),c.ORIGIN+Vector3(8.65,.3,-5.6)),"true aperture through bathroom wall and tile")
	check(not c.game.clear_line(c.ORIGIN+Vector3(7,1,-5.6),c.ORIGIN+Vector3(8.65,1,-5.6)),"wall retained above robot aperture")
	check(not c.residential_space.clear_position(c,c.ORIGIN+Vector3(8,.05,-5.6)),"human capsule cannot fit vent")
	c.model.data.flags.home_door_open=true; c.model.data.flags.bath_door_open=true; c.public=c.model.public_view(); c.update_doors(2); await settle()
	p.position=c.ORIGIN+Vector3(0,0,5)
	for at in [Vector3(3,0,3),Vector3(3,0,-1),Vector3(5,0,-1),Vector3(5,0,-3),Vector3(5.2,0,-5.6)]: await walk(at,"phone task route through real bathroom door")
	check(c.Reach.accessible(p,c.targets.spider_dock),"walking task route ends at usable charging button")
	for at in [Vector3(7.5,.05,-5.6),Vector3(8.65,.05,-5.6),Vector3(8.65,.05,-1.7),Vector3(8.65,.05,4.8),Vector3(8.65,.05,6.65),Vector3(9.6,0,8.7)]: await drive_to(at,"outbound duct")
	for at in [Vector3(8.65,0,6.65),Vector3(8.65,.05,4.8),Vector3(8.65,.05,-1.7),Vector3(8.65,.05,-5.6),Vector3(7.5,.05,-5.6),Vector3(6.5,.05,-5.6)]: await drive_to(at,"return to charger")
	await shot("bathroom-dock",Vector3(5.9,0,-4.8),Vector3(7.6,.35,-5.6))
	await shot("exterior-duct",Vector3(13,1,-7),Vector3(8.65,.5,-1))
	if DisplayServer.get_name()!="headless":
		var camera=Camera3D.new(); c.map.add_child(camera); camera.environment=c.environment; camera.near=.02; camera.position=Vector3(8.65,.32,-4.3); camera.look_at(c.ORIGIN+Vector3(8.65,.3,5)); camera.current=true
		await capture_view("inside-duct"); camera.queue_free(); p.camera.current=true
	finish_qa()
func drive_to(at: Vector3,label: String):
	for frame in 900:
		await get_tree().physics_frame
		var toward=at-bot.position; toward.y=0
		if toward.length()<.075: break
		bot.rotation.y=atan2(-toward.x,-toward.z)
		bot.drive(Vector2(0,-minf(1,toward.length()/.026)),0,1.0/60)
	check(Vector2(bot.position.x,bot.position.z).distance_to(Vector2(at.x,at.z))<.12 and absf(bot.position.y-at.y)<.22,label+" "+str(bot.position))
	if Vector2(bot.position.x,bot.position.z).distance_to(Vector2(at.x,at.z))>.12 and bot.get_slide_collision_count()>0: print("ROBOT_BLOCKER ",bot.get_slide_collision(0).get_collider().get_path())
func finish_qa():
	FileAccess.open(output.path_join("geometry-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failures":failures,"details":checks},"\t")); print("SPIDERBOT_GEOMETRY ",JSON.stringify({"checks":checks.size(),"failures":failures})); get_tree().quit(0 if failures.is_empty() else 1)

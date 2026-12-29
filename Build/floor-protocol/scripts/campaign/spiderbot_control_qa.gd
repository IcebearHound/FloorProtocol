extends "res://scripts/campaign/spiderbot_qa.gd"
func capture_view(label: String):
	c.handbook.tick(); c.campaign_inventory.tick(); c.survival.tick(.016)
	await super.capture_view(label)
func run():
	output="res://qa/v088-spiderbot/control"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-spiderbot-control-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); game.set_physics_process(false); c.paused=false; game.pointer.focused=true; p.camera.cull_mask=1048571; bot=c.spiderbot.actor
	await settle(); c.public=c.model.public_view(); var s=c.model.data.spiderbot
	check(c.targets.size()==95,"95 authored and dynamic anchors")
	c.perform(1,"spider","dock","spider_dock"); check(not s.paired,"remote physical pairing denied")
	var dock_at=approach(c.targets.spider_dock,0); check(dock_at.is_finite(),"dock control has separate clear aim")
	if not dock_at.is_finite(): finish_qa(); return
	p.position=c.ORIGIN+dock_at; c.perform(1,"spider","dock","spider_dock")
	check(s.paired and c.public.flags.terminal_unlocked,"physical pairing unlocks phone optics")
	var near=approach(c.targets.spiderbot,0); check(near.is_finite(),"actual robot remains separately aimable on charging dock")
	if near.is_finite(): p.position=c.ORIGIN+near
	c.perform(1,"spider","connect","spiderbot")
	check(s.operator==1 and c.handbook.page=="spiderbot" and game.ui_block,"connect opens phone and assigns authenticated operator")
	check(not c.public.spiderbot.has("token"),"private operator token excluded from public snapshot")
	var yaw=bot.rotation.y; c.spiderbot.submit(1,Vector3(0,0,1)); c.spiderbot.tick(.04); check(absf(angle_difference(yaw,bot.rotation.y))>.06,"server applies bounded steering input"); c.spiderbot.submit(1,Vector3.ZERO)
	c.spiderbot.submit(999,Vector3.ONE); check(c.spiderbot.input_vector==Vector3.ZERO,"unknown peer cannot inject input")
	c.spiderbot.submit(1,Vector3(NAN,0,0)); c.spiderbot.submit(1,Vector3(5,0,0)); check(c.spiderbot.input_vector==Vector3.ZERO,"invalid and oversized control input rejected")
	var original_funds=c.model.data.funds; var parts=c.model.data.supplies.parts
	c.perform(1,"spider","inspect",""); check(s.checked.is_empty(),"cannot inspect relay remotely from dock")
	c.perform(1,"spider","report","spider_dock"); check(c.model.data.funds==original_funds,"incomplete report cannot reward")
	for at in [Vector3(7.5,.05,-5.6),Vector3(8.65,.05,-5.6),Vector3(8.65,.05,-1.7)]: await drive_to(at,"authoritative outward route")
	c.perform(1,"spider","inspect",""); c.perform(1,"spider","inspect",""); check(s.checked==["duct_relay"],"first physical relay recorded once")
	check(c.public.evidence.has("spiderbot_duct_relay"),"inspection evidence stored in phone")
	c.spiderbot.tick(.016); await capture_view("live-duct-camera")
	check(is_instance_valid(c.spiderbot.viewport) and c.spiderbot.viewport.world_3d==game.get_world_3d() and c.spiderbot.camera.global_position.distance_to(bot.to_global(Vector3(0,.28,-.245)))<.01,"real optical viewport follows chassis")
	var power=s.battery; c.perform(1,"spider","lamp",""); check(not s.lamp,"remote light toggle authenticated")
	for at in [Vector3(8.65,.05,4.8),Vector3(8.65,0,6.6)]: await drive_to(at,"authoritative public exit")
	c.perform(1,"spider","inspect",""); check(s.checked.size()==2,"second relay reachable at public landing")
	check(s.battery<power,"driving consumes actual battery")
	for at in [Vector3(9.6,0,8.7)]+c.residential_life.stair_route(0,-3.2)+[Vector3(11,-3.2,8.7)]: await drive_to(at,"robot descending public stairs")
	for at in c.residential_life.stair_route(-3.2,0)+[Vector3(8.65,0,6.6),Vector3(8.65,.05,4.8),Vector3(8.65,.05,-1.7),Vector3(8.65,.05,-5.6),Vector3(7.5,.05,-5.6),Vector3(6.5,.05,-5.6)]: await drive_to(at,"robot returning via stairs and duct")
	p.position=c.ORIGIN+dock_at; c.perform(1,"spider","report","spider_dock"); c.perform(1,"spider","report","spider_dock")
	check(s.paid and c.model.data.funds==original_funds+160 and c.model.data.supplies.parts==parts+1,"report pays money and item exactly once")
	c.close_panel(); check(s.operator==0,"closing phone releases controls")
	var position=bot.position; c.spiderbot.submit(1,Vector3(0,-1,0)); c.spiderbot.tick(.2); check(bot.position.distance_to(position)<.05,"released input cannot move robot")
	c.perform(1,"spider","connect",""); c.model.data.total_time+=1; c.spiderbot.tick(.016); check(s.operator==0,"missing heartbeat releases control")
	c.perform(1,"spider","connect",""); c.paused=true; c.spiderbot.tick(.016); c.paused=false; check(s.operator==0,"pause releases operator")
	c.perform(1,"spider","connect",""); game.pointer.focused=false; c.spiderbot.tick(.016); game.pointer.focused=true; check(s.operator==0,"focus loss stops remote control")
	p.position=c.ORIGIN+near; c.perform(1,"spider","pack","spiderbot"); c.spiderbot.tick(.016)
	check(s.packed and not bot.visible and c.campaign_inventory.contents().get("spiderbot",0)==1,"physical packing adds real inventory item")
	p.position=c.ORIGIN+dock_at; c.perform(1,"spider","dock","spider_dock"); c.spiderbot.tick(.016)
	check(not s.packed and bot.position.distance_to(c.spiderbot.Rules.DOCK)<.15 and not c.campaign_inventory.contents().has("spiderbot"),"dock deploy removes inventory item")
	s.battery=20; var count=c.model.data.supplies.battery; c.perform(1,"spider","battery","spiderbot"); check(s.battery==80 and c.model.data.supplies.battery==count-1,"nearby replacement consumes one battery")
	c.spiderbot.tick(1); check(s.battery>80,"stationary dock recharges robot")
	check(c.model.save_game(),"robot state saves")
	var restored=c.State.new(); check(restored.load_game(c.model.save_path) and restored.data.spiderbot.paid and restored.data.spiderbot.checked.size()==2,"robot inspection and battery survive reload")
	var bad=c.model.data.duplicate(true); bad.spiderbot.position=[0,NAN,0]; check(not c.model.valid(bad),"malformed robot position rejected")
	bad=c.model.data.duplicate(true); bad.spiderbot.checked=["duct_relay","duct_relay"]; check(not c.model.valid(bad),"duplicate saved relay rejected")
	c.handbook.open("spiderbot",false); c.spiderbot.tick(.016); await capture_view("phone-robot-dock")
	c.handbook.open("tasks",false); await capture_view("phone-robot-task")
	game.return_menu(); await settle(); check(not is_instance_valid(bot) and not is_instance_valid(c.spiderbot.viewport),"map exit disposes chassis and optics")
	finish_qa()
func drive_to(at: Vector3,label: String):
	for frame in 1000:
		await get_tree().physics_frame
		var toward=at-bot.position; toward.y=0
		if toward.length()<.075: break
		bot.rotation.y=atan2(-toward.x,-toward.z)
		c.model.data.spiderbot.yaw=bot.rotation.y
		c.spiderbot.submit(1,Vector3(0,-minf(1,toward.length()/.026),0)); c.spiderbot.tick(1.0/60); c.model.data.total_time+=1.0/60; c.public=c.model.public_view()
	check(Vector2(bot.position.x,bot.position.z).distance_to(Vector2(at.x,at.z))<.12 and absf(bot.position.y-at.y)<.22,label+" "+str(bot.position))
	if Vector2(bot.position.x,bot.position.z).distance_to(Vector2(at.x,at.z))>.12:
		print("CONTROL_BLOCKED operator=",c.model.data.spiderbot.operator," input=",c.spiderbot.input_vector)
		if bot.get_slide_collision_count()>0: print("ROBOT_BLOCKER ",bot.get_slide_collision(0).get_collider().get_path())
func finish_qa():
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failures":failures,"details":checks},"\t")); print("SPIDERBOT_CONTROL ",JSON.stringify({"checks":checks.size(),"failures":failures})); get_tree().quit(0 if failures.is_empty() else 1)

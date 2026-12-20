extends "res://dev/qa_five_day_world.gd"
var bot
func drive_to(at: Vector3):
	game.pointer.focused=true
	if not c.spiderbot.controls(1): c.spiderbot.transact(1,"connect","")
	for i in 650:
		var toward=at-bot.position; toward.y=0
		if toward.length()<.12: break
		bot.rotation.y=atan2(-toward.x,-toward.z)
		game.pointer.focused=true; c.spiderbot.send_clock=999
		c.spiderbot.submit(1,Vector3(0,-minf(1,toward.length()/.026),0)); c.spiderbot.tick(1.0/60)
		await step()
	check(Vector2(bot.position.x,bot.position.z).distance_to(Vector2(at.x,at.z))<.16,"native controlled robot reaches "+str(at)+" actual "+str(bot.position))
	if Vector2(bot.position.x,bot.position.z).distance_to(Vector2(at.x,at.z))>=.16:
		for i in bot.get_slide_collision_count(): print("ROBOT_BLOCKER ",bot.get_slide_collision(i).get_collider().get_path())
	c.spiderbot.submit(1,Vector3.ZERO)

func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-five-day-lure.json"; await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	c.model.begin_five_day(26140929)
	for id in [2,3]: game.roster[id]=game.roster[1].duplicate(true); game._spawn_player(id); game.players[id].set_physics_process(false)
	c.public=c.model.public_view(); c.Layout.assign(c); c.State.FiveDay.enter(c.model,"D4-03"); c.public=c.model.public_view(); c.update_stage(); c.paused=false; c.failure=false
	var f=c.model.data.five_day; var module=c.five_day.lure
	f.world["preparation"]={"backup_connected":true,"backup_seconds":1200.0,"alarm_energy":100.0,"alarm_on":false}; f.items.fixed_alarm=true; c.model.data.flags.terminal_unlocked=true
	for key in c.five_day.preparation.surveillance.required(): c.model.data.cameras[key]={"battery":120.0,"online":key!="garage"}
	for key in ["garage_front","hall_door"]: c.five_day.set_door(key,true)
	for key in c.five_day.intrusion.DOORS: c.five_day.set_door(key,false)
	# Fixture starts at the previously verified end of D4-03. All subsequent
	# downward movement is real capsule motion, never approach() teleportation.
	for key in c.five_day.intrusion.members():
		var actor=f.world.actors[key]; var at=c.five_day.intrusion.POSTS[int(actor.room)]
		actor.phase="pounding"; actor.position=[at.x,at.y,at.z]
		c.five_day.actor_node(key,actor).position=at
	for id in game.players:
		var bed=c.five_day.preparation.sleep.target(id)
		game.players[id].global_position=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
	c.State.FiveDay.enter(c.model,"D4-04"); c.five_day.initialize_event(); c.public=c.model.public_view(); c.update_cameras()
	c.model.data.sleep_scene.duration=0
	for i in 5: await step()
	check(c.five_day.intrusion.members().all(func(key): return f.world.actors[key].get("human_target",0)==0),"closed bedroom walls prevent acquiring hidden occupants")
	var p=game.local_player; var health=p.health; var before=c.five_day.actors.intruder_0.position
	p.global_position=c.ORIGIN+preload("res://scripts/campaign/campaign_space.gd").point(c,"A02",Vector3(-10.0,3.85,-25.4))
	for i in 20: await step()
	check(f.world.actors.intruder_0.phase=="lure_chase","premature exit triggers visible-human chase")
	check(c.five_day.actors.intruder_0.position.distance_to(before)>.2,"human chase physically moves toward the exposed player")
	check(p.health<health,"exposed nearby player takes actual contact damage")
	var refuge=c.five_day.preparation.sleep.target(1)
	p.global_position=refuge.get_parent().to_global(refuge.get_meta("approach",refuge.position)); var covered_health=p.health
	for i in 180: await step()
	check(p.health==covered_health,"closed bedroom blocks further attack damage")
	check(c.five_day.intrusion.members().all(func(key): return f.world.actors[key].phase!="lure_chase"),"lost sight expires pursuit and restores physical task")
	p.health=health; p.downed=false; p.hurt_until=0; c.vitals.remember(p)
	# Reset only the isolated early-exit fixture before the full lure route.
	for key in c.five_day.intrusion.members():
		var state=f.world.actors[key]; var at=c.five_day.intrusion.POSTS[int(state.room)]
		state.phase="pounding"; state.human_target=0; state.position=[at.x,at.y,at.z]; c.five_day.actors[key].position=at
	check(not module.downstairs(),"bedroom fixture does not count as downstairs")
	for id in game.players: check(module.bedroom(id),"allocated room remains valid "+str(id))
	check(module.bedroom(1),"allocated bed is valid remote alarm location")
	module.viewed(1,"confirm","listen"); check(not f.world.lure.heard_lower,"cannot hear downstairs before descent")
	c.five_day.transact(1,"five_phone","D4-04/fixed","bedroom_monitor")
	check(f.done.has("fixed") and f.world.preparation.alarm_on,"phone remote alarm powers actual lure")
	check(not module.guard("D4-04","clear",{"id":1}).is_empty(),"old door observations cannot bypass clearance")
	var biggest=0.0; var positions={}; var last=""; var elapsed=0; var stale={}; var prior={}
	for i in 3600:
		await step(); elapsed=i
		for key in c.five_day.intrusion.members():
			var body=c.five_day.actors[key]
			if positions.has(key): biggest=maxf(biggest,Vector2(body.position.x-positions[key].x,body.position.z-positions[key].z).length())
			positions[key]=body.position
		var phases=str(c.five_day.intrusion.members().map(func(key): return f.world.actors[key].phase))
		if phases!=last: print("LURE_PHASE ",i," ",phases); last=phases
		if i%180==0:
			for key in positions:
				stale[key]=int(stale.get(key,0))+1 if prior.has(key) and positions[key].distance_to(prior[key])<.06 and f.world.actors[key].phase=="lure_down" else 0
				prior[key]=positions[key]
			if stale.values().any(func(n): return n>=3): break
		if module.downstairs(): break
	check(module.downstairs(),"all three threats physically descend actual stairs to independent alarm positions")
	check(biggest<.12,"downstairs lure uses continuous physical movement")
	check(float(f.world.preparation.alarm_energy)<100,"fixed alarm drains its independent battery")
	for key in c.five_day.intrusion.members():
		var body=c.five_day.actors[key]
		print("LURE_FINAL ",key," ",body.position," route=",body.navigator.route)
		for i in body.get_slide_collision_count(): print("LURE_COLLISION ",body.get_slide_collision(i).get_collider().get_path()," ",body.get_slide_collision(i).get_normal())
	if module.downstairs():
		c.channel="room0"; c.handbook.open("terminal",false); module.viewed(1,"start","room0"); c.close_panel()
		for i in 125: await step()
		module.viewed(1,"confirm","room0")
		check("room0" not in f.world.lure.clear_views,"closed monitoring page cannot accumulate observation evidence")
		for room in f.world.intrusion.rooms:
			var key="room"+str(room)
			module.viewed(1,"confirm",key); check(key not in f.world.lure.clear_views,"old or absent view session rejected "+key)
			c.channel=key; c.handbook.open("terminal",false)
			module.viewed(1,"start",key)
			for i in 125: await step()
			module.viewed(1,"confirm",key); check(key in f.world.lure.clear_views,"fresh clear-room observation registered "+key)
		check(not module.guard("D4-04","clear",{"id":1}).is_empty(),"all empty room images alone do not prove downstairs")
		module.viewed(1,"start","listen"); module.viewed(1,"confirm","listen")
		check(not f.world.lure.heard_lower,"listening requires real interval")
		for i in 125: await step()
		module.viewed(1,"confirm","listen")
		check(f.world.lure.heard_lower,"actual downstairs actors and audible interval establish second evidence")
		c.five_day.transact(1,"five_phone","D4-04/clear","bedroom_monitor")
		check(f.done.has("clear"),"physical descent and independent observations unlock exit window")
		check(c.model.valid(c.model.data),"lure state is save-valid")
		c.model.save_game(); var reloaded=c.State.new()
		check(reloaded.load_game(c.model.save_path) and reloaded.data.five_day.world.lure.heard_lower,"save reload retains independent evidence and positions")
	if module.downstairs() and f.done.has("clear"):
		c.model.data.spiderbot.owned=true
		await approach("spider_dock"); c.spiderbot.transact(1,"dock","spider_dock"); bot=c.spiderbot.actor
		c.five_day.lure.request(1,"bot"); check(not f.done.has("bot"),"cannot confirm robot lure from dock")
		var operator_bed=c.five_day.preparation.sleep.target(1)
		game.local_player.global_position=operator_bed.get_parent().to_global(operator_bed.get_meta("approach",operator_bed.position))
		c.spiderbot.transact(1,"connect",""); c.handbook.open("spiderbot",false)
		for at in c.five_day.preparation.robot.ROUTE: await drive_to(at)
		c.spiderbot.transact(1,"alarm","")
		check(f.world.preparation.bot_alarm,"D4-04 native R activates onboard alarm")
		module.request(1,"bot"); check(f.done.has("bot"),"actual rehearsed route and powered alarm establish robot position")
		module.request(1,"handoff"); check(f.done.has("handoff") and not f.world.preparation.alarm_on,"handoff actually turns fixed alarm off")
		module.request(1,"outside"); check(not f.done.has("outside"),"handoff does not fabricate house clearance")
		for i in 1800:
			await step()
			if module.outside(): break
		check(module.outside(),"all three actual bodies physically cross garage exit")
		for key in c.five_day.intrusion.members():
			var body=c.five_day.actors[key]; print("LURE_EXIT ",key," ",body.position," ",f.world.actors[key].phase)
			for i in body.get_slide_collision_count(): print("LURE_EXIT_COLLISION ",body.get_slide_collision(i).get_collider().get_path())
		check(not module.guard("D4-04","outside",{"id":1}).is_empty(),"unobserved departure remains unconfirmed")
		if DisplayServer.get_name()!="headless" and module.outside():
			c.channel="yard"; c.handbook.open("terminal",false)
			for i in 125: await step()
			await RenderingServer.frame_post_draw
			c.optical_views.yard.get_texture().get_image().save_png("res://qa/five-day-lure-yard.png")
			module.request(1,"outside"); check(f.done.has("outside"),"real frustum and clear ray observe every exited body")
	if OS.get_environment("FIVE_DAY_SURVEY_LURE")=="1" and module.outside():
		# Headless route fixture cannot supply optical evidence. Rendered mode
		# must have completed actual observation above.
		if DisplayServer.get_name()=="headless": f.done.outside=true
		check(not module.guard("D4-04","distance",{"id":1}).is_empty(),"side yard is below required lure distance")
		c.spiderbot.transact(1,"connect",""); c.handbook.open("spiderbot",false)
		for at in module.AWAY:
			await drive_to(at)
			print("LURE_SURVEY ",bot.position)
			for key in c.five_day.intrusion.members(): print("LURE_SURVEY_THREAT ",key," ",c.five_day.actors[key].position)
		module.request(1,"distance")
		check(f.done.has("distance") and f.world.lure.get("minimum_lure_complete",false),"marked route and every original threat beyond fixed-alarm radius establish minimum distance")
		check(not f.branches.get("bot_destroyed",false),"distance completion alone does not fabricate robot destruction")
		if has_method("verify_robot_loss"):
			await call("verify_robot_loss"); return
		# Drive back physically so subsequent nearby-alarm recovery still has
		# the same scope. This loop is survey-only, never product teleportation.
		for at in [Vector3(-36,.15,-5),Vector3(-28,.15,-5),Vector3(-28,.15,-9),Vector3(-28,.15,-17),c.five_day.preparation.robot.ROUTE[-1]]: await drive_to(at)
	if module.outside():
		for i in 1500:
			if module.fixed_audible(): break
			game.pointer.focused=true; c.spiderbot.send_clock=999
			c.spiderbot.submit(1,Vector3.ZERO); c.spiderbot.tick(1.0/60); await step()
		var old_token=c.member_tokens.get(1,""); var robot_at=bot.position; var battery=c.model.data.spiderbot.battery
		c.spiderbot.release(0); f.world.lure.pilot=1; f.world.lure.pilot_token=old_token; f.world.lure.uncontrolled=0.0
		c.member_tokens[1]="qa-new-identity"
		for i in 190: await step()
		check(f.world.lure.source=="fixed" and not f.done.has("handoff"),"lost controller identity automatically hands off to powered fixed alarm")
		check(bot.position.distance_to(robot_at)<.01 and c.model.data.spiderbot.battery<=battery and c.model.data.spiderbot.owned,"recovery preserves real robot position without granting battery or destroying tool")
		c.member_tokens[1]=old_token
		for i in 2100:
			await step()
			if module.downstairs(): break
		check(module.downstairs(),"all external threats physically return through garage to the fixed alarm")
		for key in c.five_day.intrusion.members():
			var body=c.five_day.actors[key]; print("LURE_RECOVERY ",key," ",body.position," ",f.world.actors[key].phase)
			for i in body.get_slide_collision_count(): print("LURE_RECOVERY_COLLISION ",body.get_slide_collision(i).get_collider().get_path())
	# Resource/interruption checks use physical station fixtures, not a claimed
	# player walking route. They run after recording the successful optical exit.
	var s=f.world.lure; var prep=f.world.preparation
	var bed=c.five_day.preparation.sleep.target(1)
	game.local_player.global_position=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
	c.close_panel(); module.request(1,"restart")
	check(s.source=="fixed" and not f.done.has("handoff") and not f.done.has("clear"),"fixed source recovery reopens dependent confirmations")
	check(s.clear_views.is_empty() and not s.heard_lower,"restarting alarm discards observations from previous attempt")
	prep.alarm_energy=.001; await step()
	check(not prep.alarm_on and not f.done.has("clear"),"empty fixed battery removes powered lure and safe exit window")
	check(c.five_day.intrusion.members().all(func(key): return f.world.actors[key].phase=="lure_return"),"energy loss tells actual actors to return instead of remaining safely frozen")
	c.model.data.supplies.battery=2
	module.request(1,"battery"); check(c.model.data.supplies.battery==2 and prep.alarm_energy==0,"remote battery replacement rejected")
	await approach("fixed_alarm"); module.request(1,"battery")
	check(c.model.data.supplies.battery==1 and prep.alarm_energy==100,"physical replacement consumes one actual battery")
	module.request(1,"battery"); check(c.model.data.supplies.battery==1,"full battery does not waste another spare")
	game.local_player.global_position=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
	module.request(1,"restart"); check(prep.alarm_on,"recharged alarm can restart the same encounter")
	print("FIVE_DAY_LURE ",checks," checks ",failures.size()," failures elapsed=",elapsed)
	FileAccess.open("res://qa/five-day-lure.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

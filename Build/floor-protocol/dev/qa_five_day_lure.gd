extends "res://dev/qa_five_day_world.gd"
const Gear=preload("res://scripts/campaign/physical_items.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
var bot

class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func owns_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false

func output_path(name: String) -> String:
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if path.is_empty(): path="user://qa"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	return path.path_join(name)

func watch(key: String,frames_left: int):
	c.channel=key; c.handbook.open("monitor",false)
	c.update_cameras()
	# This fixture owns fixed ticks. Use the real viewport and normal local
	# heartbeat sender; never submit time spent on the home or terminal page.
	for i in frames_left:
		c.five_day.lure.observe_monitor()
		await step()
		if i==10: check(c.five_day.lure.live_monitor_channel()==key,"selected live lens "+key)
	c.close_panel()
	c.five_day.lure.observe_monitor()
	c.update_cameras()

func idle_robot():
	game.pointer.focused=true; c.spiderbot.send_clock=999
	c.spiderbot.submit(1,Vector3.ZERO); c.spiderbot.tick(1.0/60)
	await step()

func drive_to(at: Vector3):
	game.pointer.focused=true
	if not c.spiderbot.controls(1): c.spiderbot.transact(1,"connect","")
	for i in 1200:
		var f=c.model.data.five_day
		if c.model.data.spiderbot.get("destroyed",false): break
		var route=c.five_day.preparation.robot
		if f.done.has("outside") and route.tail_gap(f,bot.position)>=route.ALARM_RADIUS-2.:
			await idle_robot()
			continue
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
	game=preload("res://dev/qa_isolated_game.gd").new(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-five-day-lure.json"
	c.model.begin_five_day(26140929)
	if not c.model.save_game(): check(false,"create isolated fixture"); quit(1); return
	await game.campaign_loading.begin(true); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.model.begin_five_day(26140929)
	for id in [2,3]:
		game.roster[id]=game.roster[1].duplicate(true); game._spawn_player(id)
		c.member_tokens[id]=str(id).repeat(64)
		game.players[id].set_physics_process(false)
	c.public=c.model.public_view(); c.Layout.assign(c)
	var f=c.model.data.five_day; var module=c.five_day.lure
	# Formerly solo household, joined by two sleepers after daytime setup.
	# The simultaneous watch itself has a separate two-machine entry.
	f.history.append_array(["D4-01","D4-02"]); f.branches.network_repaired=true
	f.world["preparation"]={"backup_connected":true,"backup_seconds":1200.0,"alarm_energy":100.0,"alarm_on":false,"alarm_tested":true,"lure_tested":true}
	f.items.fixed_alarm=true; f.items.spiderbot=true; c.model.data.flags.terminal_unlocked=true
	c.State.FiveDay.enter(c.model,"D4-03"); c.public=c.model.public_view(); c.update_stage(); c.paused=false; c.failure=false
	c.five_day.initialize_event()
	c.handbook.phone.lock.load_profile(); c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true
	var phone=c.phone_power.ensure(1)
	phone.source=""; phone.level=100.; phone.settings.airplane=false; phone.settings.wifi=true
	c.model.data.spiderbot.owned=true; c.model.data.spiderbot.packed=true
	c.spiderbot.deploy(c.model.data.spiderbot,"spider_dock")
	bot=c.spiderbot.actor
	c.public=c.model.public_view()
	for i in 18:
		c.spiderbot.tick(1./60.); await physics_frame
	check(f.world.intrusion.rooms==[0,1,2] and c.spiderbot.dock_contact(c.model.data.spiderbot),"three occupied rooms and a deployed robot at the charger")
	f.world.intrusion.merge({"phase":"bedrooms","shutter_broken":true,"inner_broken":true,"wake_ready":true},true)
	for key in c.five_day.preparation.surveillance.required(): c.model.data.cameras[key]={"battery":120.0,"online":key!="garage"}
	for frame in ["shutter","inner"]: c.five_day.intrusion.break_door(frame)
	for key in c.five_day.intrusion.DOORS: c.five_day.set_door(key,false)
	# Fixture starts at the end of D4-03. All subsequent
	# downward movement is real capsule motion, never approach() teleportation.
	for key in c.five_day.intrusion.members():
		var actor=f.world.actors[key]; var at=c.five_day.intrusion.POSTS[int(actor.room)]
		actor.phase="pounding"; actor.position=[at.x,at.y,at.z]
		c.five_day.actor_node(key,actor).position=at
	for id in game.players:
		var bed=c.five_day.preparation.sleep.target(id)
		game.players[id].global_position=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
	f.history.append("D4-03")
	c.State.FiveDay.enter(c.model,"D4-04"); c.five_day.initialize_event(); c.public=c.model.public_view(); c.update_cameras()
	c.model.data.sleep_scene.duration=0
	for i in 5: await step()
	check(c.five_day.intrusion.members().all(func(key): return f.world.actors[key].get("human_target",0)==0),"closed bedroom walls prevent acquiring hidden occupants")
	var p=game.local_player; var health=p.health; var before=c.five_day.actors.intruder_0.position
	p.global_position=c.ORIGIN+Space.point(c,"A02",Vector3(-10.0,3.85,-25.4))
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
	c.request("five_lure","alarm_on")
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
		module.viewed(1,"start","listen"); module.viewed(1,"confirm","listen")
		check(not f.world.lure.heard_lower,"a listening command cannot replace the audible interval")
		c.channel="room0"; c.handbook.open("terminal",false); module.viewed(1,"start","room0")
		check(not module.sessions.has(1),"the installation screen cannot start a live observation")
		c.close_panel()
		await watch("room0",65)
		for i in 70: await step()
		module.viewed(1,"confirm","room0")
		check("room0" not in f.world.lure.clear_views,"closing the feed halfway stops the observation")
		for room in f.world.intrusion.rooms:
			var key="room"+str(room)
			module.viewed(1,"confirm",key); check(key not in f.world.lure.clear_views,"old or absent view session rejected "+key)
			await watch(key,155)
			check(key in f.world.lure.clear_views,"fresh clear-room observation registered "+key)
		# This must use real time as well as physics time, even on fast hosts.
		var deadline=Time.get_ticks_msec()+5000
		while not f.done.has("clear") and Time.get_ticks_msec()<deadline: await step()
		check(f.world.lure.heard_lower,"actual downstairs actors and audible interval establish second evidence")
		check(f.done.has("clear"),"physical descent and independent observations unlock exit window")
		check(c.model.valid(c.model.data),"lure state is save-valid")
		check(c.model.save_game(),"save the actual lure fixture")
		var reloaded=c.State.new()
		check(reloaded.load_game(c.model.save_path) and reloaded.data.five_day.world.lure.heard_lower,"save reload retains independent evidence and positions")
	if module.downstairs() and f.done.has("clear"):
		check(c.spiderbot.dock_contact(c.model.data.spiderbot),"the robot is still on its original charger")
		c.five_day.lure.request(1,"bot"); check(not f.done.has("bot"),"cannot confirm robot lure from dock")
		check(module.bedroom(1),"no walk to the garage is needed to drive the deployed robot")
		c.spiderbot.transact(1,"connect",""); c.handbook.open("spiderbot",false)
		for at in c.five_day.preparation.robot.ROUTE: await drive_to(at)
		c.spiderbot.transact(1,"alarm","")
		check(f.world.preparation.bot_alarm,"D4-04 native R activates onboard alarm")
		module.request(1,"bot"); check(not f.done.has("bot"),"a single horn frame is too short")
		for i in 108: await idle_robot()
		check(f.done.has("bot"),"the rehearsed route and sustained horn automatically establish the robot position")
		c.request("five_lure","handoff_view")
		check(f.done.has("handoff") and not f.world.preparation.alarm_on,"handoff turns fixed alarm off")
		var handoff_epoch=f.world.lure.epoch
		c.request("five_lure","handoff_view")
		check(f.world.lure.epoch==handoff_epoch and f.world.lure.source=="bot","a late second switch cannot recall the visitors")
		module.request(1,"outside"); check(not f.done.has("outside"),"handoff does not fabricate house clearance")
		for i in 1800:
			await idle_robot()
			if module.outside(): break
		check(module.outside(),"all three actual bodies physically cross garage exit")
		for key in c.five_day.intrusion.members():
			var body=c.five_day.actors[key]; print("LURE_EXIT ",key," ",body.position," ",f.world.actors[key].phase)
			for i in body.get_slide_collision_count(): print("LURE_EXIT_COLLISION ",body.get_slide_collision(i).get_collider().get_path())
		check(not module.guard("D4-04","outside",{"id":1}).is_empty(),"unobserved departure remains unconfirmed")
		if DisplayServer.get_name()!="headless" and module.outside():
			await watch("yard",155)
			check(f.done.has("outside"),"real frustum and clear ray observe every exited body")
			await RenderingServer.frame_post_draw
			c.optical_views.yard.get_texture().get_image().save_png(output_path("five-day-lure-yard.png"))
	if OS.get_environment("FIVE_DAY_SURVEY_LURE")=="1" and module.outside():
		# Headless route fixture cannot supply optical evidence. Rendered mode
		# must have completed actual observation above.
		if DisplayServer.get_name()=="headless":
			print("LURE_ROUTE_ONLY: headless fixture supplies the exit receipt, not an optical pass")
			f.done.outside=true
		elif not f.done.has("outside"):
			await finish_lure(elapsed)
			return
		check(not module.guard("D4-04","distance",{"id":1}).is_empty(),"side yard is below required lure distance")
		c.spiderbot.transact(1,"connect",""); c.handbook.open("spiderbot",false)
		for at in module.AWAY:
			await drive_to(at)
			print("LURE_SURVEY ",bot.position)
			for key in c.five_day.intrusion.members(): print("LURE_SURVEY_THREAT ",key," ",c.five_day.actors[key].position)
		for i in 1800:
			if f.done.has("distance"): break
			await idle_robot()
		check(f.done.has("distance") and f.world.lure.get("minimum_lure_complete",false),"marked route and every original threat beyond fixed-alarm radius establish minimum distance")
		check(not f.branches.get("bot_destroyed",false),"distance completion alone does not fabricate robot destruction")
		if has_method("verify_robot_loss"):
			await call("verify_robot_loss"); return
		# At the end of the lane the real loss may already be imminent.
		# Exercise nearby recovery on the non-survey fixture, never by
		# commanding a wreck to drive back through the pursuers.
		await finish_lure(elapsed)
		return
	if has_method("verify_robot_loss"):
		check(false,"the loss fixture must reach the observed exit")
		await finish_lure(elapsed)
		return
	if module.outside():
		for i in 1500:
			if module.fixed_audible(): break
			await idle_robot()
		var old_token=c.member_tokens.get(1,""); var robot_at=bot.position; var battery=c.model.data.spiderbot.battery
		c.spiderbot.release(0); f.world.lure.pilot=1; f.world.lure.pilot_token=old_token; f.world.lure.uncontrolled=0.0
		c.member_tokens[1]="e".repeat(64)
		for i in 190: await step()
		check(f.world.lure.source=="fixed" and not f.done.has("handoff"),"lost controller identity automatically hands off to powered fixed alarm")
		check(f.world.lure.clear_views.is_empty() and not f.world.lure.heard_lower,"automatic recall discards old observations")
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
	c.close_panel()
	var recovered=s.epoch
	module.request(1,"restart")
	check(s.source=="fixed" and not f.done.has("handoff") and not f.done.has("clear"),"fixed source recovery reopens dependent confirmations")
	check(s.epoch==recovered,"retrying an active speaker cannot discard a fresh attempt")
	prep.alarm_energy=.001; await step()
	check(not prep.alarm_on and not f.done.has("clear"),"empty fixed battery removes powered lure and safe exit window")
	check(c.five_day.intrusion.members().all(func(key): return f.world.actors[key].phase=="lure_return"),"energy loss tells actual actors to return instead of remaining safely frozen")
	Gear.reconcile(c,1)
	var own=Gear.bag(c.model.data,c.member_tokens[1])
	c.model.data.supplies.battery=2; own.battery=2
	c.request("five_lure","battery")
	check(c.model.data.supplies.battery==2 and own.battery==2 and prep.alarm_energy==0,"remote battery replacement rejected")
	p.position=c.ORIGIN+Space.point(c,"A02",Vector3(-11.86,.46,-25.17)); p.velocity=Vector3.ZERO
	await frames()
	check(c.Reach.accessible(p,c.five_day.station_target("fixed_alarm")),"the speaker's service side is reachable")
	c.request("five_lure","battery")
	check(c.model.data.supplies.battery==1 and own.battery==1 and prep.alarm_energy==100,"physical replacement consumes one actual personal battery")
	c.request("five_lure","battery")
	check(c.model.data.supplies.battery==1 and own.battery==1,"full battery does not waste another spare")
	p.global_position=bed.get_parent().to_global(bed.get_meta("approach",bed.position))
	c.request("five_lure","alarm_on"); check(prep.alarm_on,"recharged alarm can restart the same encounter")
	await finish_lure(elapsed)

func finish_lure(elapsed: int):
	print("FIVE_DAY_LURE ",checks," checks ",failures.size()," failures elapsed=",elapsed)
	FileAccess.open(output_path("five-day-lure.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

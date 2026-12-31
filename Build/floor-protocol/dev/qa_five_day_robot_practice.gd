extends "res://dev/qa_five_day_world.gd"
var bot
func walk_to(at: Vector3):
	var p=game.local_player; var goal=c.ORIGIN+preload("res://scripts/campaign/campaign_space.gd").point(c,"A02",at)
	for i in 450:
		var direction=goal-p.global_position; direction.y=0
		if direction.length()<.15: break
		p.velocity=direction.normalized()*minf(2.85,direction.length()*60)+Vector3.DOWN*(.5 if p.is_on_floor() else 6)
		p.move_with_steps(1.0/60); await step()
	check(Vector2(p.position.x-goal.x,p.position.z-goal.z).length()<.18,"player physically walks downstairs route "+str(at))
	if Vector2(p.position.x-goal.x,p.position.z-goal.z).length()>=.18:
		print("PLAYER_STUCK ",p.position-c.ORIGIN)
		for i in p.get_slide_collision_count(): print("PLAYER_HIT ",p.get_slide_collision(i).get_collider().get_path())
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

func approach(station: String) -> bool:
	if station!="fixed_alarm": return await super.approach(station)
	# Service side of the beacon, as reached on the continuous walking route.
	var p=game.local_player
	p.position=c.ORIGIN+preload("res://scripts/campaign/campaign_space.gd").point(c,"A02",Vector3(-11.86,.46,-25.17))
	p.velocity=Vector3.ZERO
	await frames()
	check(c.Reach.accessible(p,c.five_day.station_target(station)),"reachable physical station "+station)
	return true

func hold_fixture(key: String,station: String):
	# This test begins after collection. Give custody to the host and aim
	# the real player at the device so the normal possession/ray guards run.
	var p=game.local_player
	var token=c.member_tokens[1]
	preload("res://scripts/campaign/physical_items.gd").reconcile(c,1)
	if key=="spiderbot": c.model.data.spiderbot.inventory_holder=token
	else: preload("res://scripts/campaign/physical_items.gd").bag(c.model.data,token)[key]=1
	p.inventory.equipped=key
	var delta=c.five_day.station_target(station).global_position-p.global_position-Vector3.UP*1.64
	p.yaw=atan2(-delta.x,-delta.z); p.pitch=asin(delta.normalized().y); p.rotation.y=p.yaw; p.camera.rotation=Vector3(p.pitch,0,0)
	c.public=c.model.public_view()
	await frames()
	check(preload("res://scripts/campaign/physical_items.gd").held(c,1,key),"host has the collected device in hand: "+key)

func check_dock_power(prep: Dictionary):
	var data=c.model.data
	var device=data.spiderbot
	var before=prep.backup_seconds
	device.battery=0.; prep.backup_connected=false; c.public=c.model.public_view()
	for i in 15:
		c.spiderbot.tick(1./60.)
		await physics_frame
	check(c.spiderbot.dock_contact(device) and device.battery==0. and prep.backup_seconds==before,"a parked robot cannot draw from a disconnected reserve")
	check(c.five_day.preparation.robot.flat() and c.five_day.preparation.robot.dock_hint()=="[ R ] 接入机器狗","a flat robot cannot connect; the pad makes no charging promise")
	prep.backup_connected=true; prep.backup_seconds=.01
	c.spiderbot.tick(.1)
	check(is_equal_approx(device.battery,.15) and prep.backup_seconds==0.,"last fraction of backup supplies only the charge it pays for")
	c.spiderbot.tick(.1)
	check(is_equal_approx(device.battery,.15),"an exhausted reserve stops charging even before the next public snapshot")
	device.battery=0.
	data.supplies.battery+=1
	preload("res://scripts/campaign/physical_items.gd").reconcile(c,1)
	c.public=c.model.public_view()
	var supply=c.five_day.preparation
	var count=supply.cells()
	check(supply.replace_cell("spiderbot") and device.battery==60. and supply.cells()==count-1,"nearby battery swap revives a flat robot at the cost of one personal cell")
	prep.backup_seconds=before
	device.battery=99.7
	c.spiderbot.tick(.2)
	check(is_equal_approx(device.battery,100.) and is_equal_approx(before-prep.backup_seconds,.02),"only the missing fraction is billed at full charge")
	var remaining=prep.backup_seconds
	c.spiderbot.tick(.2)
	check(prep.backup_seconds==remaining,"a full robot puts no load on the reserve")
	data.power=80.; device.battery=99.7
	c.spiderbot.tick(.2)
	check(device.battery==100. and prep.backup_seconds==remaining,"daytime mains restores charge without spending backup")
	data.power=0; c.public=c.model.public_view()

func check_bedside():
	# Keep the returned robot and the solo host. Supply the unrelated
	# shutter/stock prerequisites, then use the real bed transaction.
	c.close_panel(); c.spiderbot.release(1)
	var data=c.model.data; var f=data.five_day; var s=f.world.preparation
	s.boarding={}
	for site in c.five_day.preparation.boarding.TASKS: s.boarding[site]=true
	for task in ["board_west_front","board_south","board_west","board_north_room","windows","cache"]: f.done[task]=true
	f.items.medical_kit=true; f.items.portable_power=true
	data.flags.radio_location="bathroom"
	f.world.reserve={"gear":{"medical_kit":true,"portable_power":true},"goods":{"bread":2,"water":2,"parts":6},"radio_cell":true}
	s.backup_connected=true; s.backup_seconds=1200.
	c.public=c.model.public_view()
	await approach("bed")
	data.spiderbot.battery=0.; data.spiderbot.speed=0.; c.public=c.model.public_view()
	var key=c.furniture.assigned(1)
	c.handbook.tracked_place="bed"; c.handbook.tracked_event=f.event
	c.handbook.map_route_mode="task"
	var list=preload("res://scripts/campaign/daylight_list.gd")
	var dock=c.spiderbot.dock()
	bot.position=dock+Vector3(.3,0,0)
	check("没接上电" in c.direct_goal() and c.handbook.destination()=="spider_dock","a bed pin follows the misaligned robot instead of offering an idle wait")
	check("对准" in list.live_status(c).robot.get("short",""),"the open checklist distinguishes near from charging")
	var hint=c.furniture.bed_hint(key)
	check(hint=="[ E ] 上床休息" and c.furniture.bed_blocked(key),"the bed is dimmed for a flat robot off the contacts")
	c.furniture.transact(1,"rest",key)
	check(c.notice_time>0 and "机器狗没接上电" in c.notice.text,"the solo host is told to reseat the robot, not wait for charge")
	check(c.furniture.session(1).is_empty() and c.five_day.preparation.sleep.pending().is_empty(),"a refused attempt leaves no bed vote")
	bot.position=dock
	check(list.live_status(c).robot.is_empty() and c.handbook.destination()!="spider_dock" and data.spiderbot.battery==0.,"a docked flat robot is ready immediately without a preview top-up")
	data.spiderbot.battery=59.9; s.bot_alarm=true; c.public=c.model.public_view()
	check("按 R" in c.direct_goal() and c.five_day.phone.entry_page(c.handbook.phone)=="spiderbot" and not list.live_status(c).robot.is_empty(),"a docked robot still needs its siren switched off")
	var phone=c.phone_power.ensure(1)
	phone.source="charger_3"
	check(c.handbook.destination()==phone.source and "取回手机" in c.direct_goal(),"even a pinned bed first points back to the local handset for remote control")
	s.bot_alarm=false; s.backup_seconds=1.; c.public=c.model.public_view()
	check(c.phone_power.needed_dock().is_empty(),"an unrelated trip for reserve power does not force phone retrieval")
	phone.source=""
	check(c.handbook.destination()=="pantry" and c.furniture.bed_blocked(key) and "补电" in c.five_day.preparation.bedtime_blocker(c.public,1),"monitor reserve can run low after sealing the box")
	s.backup_seconds=1200.; s.priority="store"; f.world.reserve.goods.parts=89; c.public=c.model.public_view()
	check(c.handbook.destination()=="five_lower_stock" and list.live_status(c).full,"a full reinforced box needs four free spaces before sleep")
	f.world.reserve.goods.parts=6; s.priority=""; c.public=c.model.public_view()
	for entrance in c.five_day.reinforcement.DOORS.values():
		c.five_day.set_door(entrance,false)
		var pivot=c.door_pivot(entrance)
		pivot.rotation.y=0.
		if pivot.has_meta("opening"): pivot.set_meta("opening",0.)
	var west=c.door_pivot("bedroom_door")
	c.five_day.set_door("bedroom_door",false)
	c.five_day.set_door(c.five_day.intrusion.DOORS[0],false)
	c.public=c.model.public_view()
	c.door_pivot(c.five_day.intrusion.DOORS[0]).rotation.y=0.
	west.rotation.y=.6
	check(c.furniture.bed_blocked(key) and c.handbook.destination()=="bedroom_door" and c.handbook.navigation_destination().key=="bedroom_door","the second entrance gets its own handle marker, not the pillow")
	c.furniture.transact(1,"rest",key)
	check("西卧室" in c.notice.text and "一扇" in c.notice.text and data.spiderbot.battery==59.9,"a retry reports the door without granting the overnight charge")
	var first_west=c.five_day.intrusion.DOORS[0]
	c.public.flags[first_west+"_open"]=true
	check(c.handbook.destination()==first_west and "两扇" in c.direct_goal(),"two actual west leaves share one bed task")
	c.public.flags[first_west+"_open"]=false
	check(c.handbook.destination()=="bedroom_door" and c.handbook.tracked_place=="bed","closing the first door transfers the pin to the remaining handle")
	west.rotation.y=0.
	var shutter=c.door_pivot("garage_front")
	shutter.set_meta("opening",1.)
	check(c.furniture.bed_blocked(key) and "车库卷帘" in c.five_day.preparation.bedtime_blocker(c.public,1),"identify the actual open entrance")
	var before=list.live_status(c)
	check(c.handbook.destination()=="five_frame_shutter" and "车库卷帘" in c.direct_goal(),"bed navigation identifies the actual downstairs leaf")
	shutter.set_meta("opening",0.)
	var inner=c.door_pivot("hall_door")
	inner.rotation.y=.6
	check(c.handbook.destination()=="five_frame_inner" and before.pending!=list.live_status(c).pending,"different doors with the same open count invalidate the checklist")
	inner.rotation.y=0.
	check(not c.furniture.bed_blocked(key) and "上床休息" in c.furniture.bed_hint(key) and c.handbook.destination()==key and c.handbook.tracked_place=="bed","clearing the last blocker restores the original bedroom pin")
	# Later that night only house closure remains. Keep the daytime route
	# and model intact while testing a post-chase public snapshot.
	var daytime=c.public
	c.public=daytime.duplicate(true)
	var later=c.public.five_day
	later.event="D4-04"; later.done={"repair":true,"cache":true,"seventh":true,"close":true,"signal":true}
	c.handbook.tracked_event=later.event
	c.public.spiderbot.destroyed=true; c.public.spiderbot.battery=0.
	c.public.flags.garage_front_open=true
	check(c.furniture.bed_blocked(key) and "车库卷帘" in c.five_day.preparation.bedtime_blocker(c.public,1) and c.handbook.destination()=="five_frame_shutter","a reopening shutter blocks bedtime before the first visible frame")
	c.public.flags.garage_front_open=false; c.public.flags.bedroom_door_open=true
	check(c.furniture.bed_blocked(key) and "西卧室" in c.five_day.preparation.bedtime_blocker(c.public,1) and c.handbook.destination()=="bedroom_door","a bedroom opening command also precedes leaf motion after the chase")
	c.public.flags.bedroom_door_open=false
	check(not c.furniture.bed_blocked(key) and c.handbook.destination()==key and "上床休息" in c.furniture.bed_hint(key),"the post-chase bed never sends a survivor to recharge a lost robot")
	later.done.erase("cache"); later.world.reserve.goods.parts=0
	var missing=c.furniture.hint(key)
	check(missing=="[ E ] 上床休息" and c.furniture.bed_blocked(key) and "储备箱" in c.furniture.reserve_hint(),"reopened stock blocks overnight rest, not a false nap")
	c.public=daytime; c.handbook.tracked_event=f.event

func run():
	root.unfocusable=true
	game=preload("res://dev/qa_isolated_game.gd").new(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-five-day-robot-practice.json"; c.model.begin_five_day(26140929); c.model.save_game(); await game.campaign_loading.begin(true); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	Engine.physics_ticks_per_second=300; Engine.time_scale=5
	c.model.begin_five_day(26140929); c.State.FiveDay.enter(c.model,"D4-02"); c.public=c.model.public_view(); c.Layout.assign(c); c.public=c.model.public_view(); c.update_stage(); c.paused=false; c.failure=false
	c.five_day.reset(); await frames(); c.five_day.setup(c); c.public=c.model.public_view()
	var f=c.model.data.five_day; var practice=c.five_day.preparation.robot; var s=f.world.preparation
	# Isolated route test: purchases/cameras/power are prerequisite fixtures.
	for key in ["route","food","water","order","pickup","cameras","power"]: f.done[key]=true
	f.history.append("D4-01") # Morning visitor already resolved before errands.
	f.branches.network_repaired=true
	f.local_order={"status":"received","fulfillment":"community_stock","camera_count":3}
	for key in c.five_day.preparation.surveillance.required(): c.model.data.cameras[key]={"battery":120.0,"online":true}
	s.stock_received=true; c.model.data.spiderbot.owned=true; c.model.data.spiderbot.packed=true; c.public=c.model.public_view()
	# Phone enrollment belongs to day one; this isolated day-four fixture uses
	# that prerequisite while retaining the native device connection checks.
	c.handbook.phone.lock.load_profile(); c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true
	c.phone_power.ensure(1)["cellular_seconds"]=0.0
	s["backup_connected"]=true; s["backup_seconds"]=1200.0
	# Exercise fixed alarm first: its timer must not satisfy the later bot test.
	c.model.data.power=0; await approach("fixed_alarm"); await hold_fixture("fixed_alarm","fixed_alarm")
	for i in 40: c.five_day.transact(1,"five_hold","D4-02/alarm","fixed_alarm"); await step()
	check(s.alarm_on and s.alarm_energy<100,"fixed alarm actually draws independent energy without mains")
	for i in 25: await step()
	var energy=s.alarm_energy
	for i in 30: await step()
	check(not s.alarm_on and is_equal_approx(s.alarm_energy,energy),"input release stops sound and battery drain")
	await perform("alarm"); check(s.alarm_tested and not s.alarm_on,"fixed alarm requires three seconds of actual test")
	await approach("spider_dock"); await hold_fixture("spiderbot","spider_dock"); c.spiderbot.transact(1,"dock","spider_dock"); bot=c.spiderbot.actor
	check(not c.model.data.spiderbot.packed,"held unit is deployed through the charger interaction")
	check(game.local_player.inventory.equipped=="none" and c.model.data.members[c.member_tokens[1]].personal_inventory.equipped=="none","deploying the robot releases the carrier's live and saved hand")
	if c.model.data.spiderbot.packed: print("DOCK_DIAG ",c.notice.text); quit(1); return
	check(bot.position.distance_to(practice.DOCK)<.1 and c.spiderbot.dock().distance_to(practice.DOCK)<.1,"marker and real deployed chassis use downstairs garage")
	check(c.map.get_node("Buildings/HouseA/Gameplay/Dock").global_position.distance_to(c.ORIGIN+practice.DOCK)<.1,"rendered native charging cradle moved with marker")
	await check_dock_power(s)
	game.pointer.focused=true; c.spiderbot.transact(1,"connect",""); c.handbook.open("spiderbot",false)
	check(c.spiderbot.controls(1),"native authenticated controller connects")
	var lens=c.spiderbot.console
	var option=c.panel_body.find_child("ReducedRobotRoll",true,false) as CheckBox
	check(is_instance_valid(option) and option.is_visible_in_tree(),"motion preference is reachable before the crash")
	if is_instance_valid(option):
		var start=option.button_pressed; option.button_pressed=not start
		check(c.five_day.lure.loss.reduced!=start,"roll preference propagates to the active camera")
		option.button_pressed=start
	check(not c.spiderbot.console.buttons.has("handoff"),"practice has no night alarm handoff")
	check(c.model.data.power==0 and not c.phone_power.online(1) and c.spiderbot.controls(1),"local backup-powered robot connects without mains or a mobile internet package")
	c.spiderbot.update_controls()
	check(not lens.buttons.inspect.visible and not lens.buttons.alarm.visible,"empty carrier at dock offers neither load nor alarm")
	check(practice.navigation().mode=="shutter","daytime drive does not target the battery")
	c.spiderbot.transact(1,"inspect",""); check(not s.get("cargo",false),"cannot collect practice battery from charger remotely")
	check(not is_instance_valid(c.five_day.air.other.stage),"no battery creature in the garage")
	c.spiderbot.transact(1,"door_open","garage_front")
	check(not c.model.flag("garage_front_open"),"the controller cannot operate a door from across the garage")
	print("ROBOT_FIXTURE_MAP ",c.home_scene," active=",preload("res://scripts/campaign/campaign_space.gd").active(c)," local=",bot.position," global=",bot.global_position," ground=",bot.grounded()," safe=",bot.safe)
	await drive_to(practice.FETCH+practice.FETCH.direction_to(practice.DOCK)*.51)
	var batteries=c.model.data.supplies.battery
	c.spiderbot.transact(999,"inspect",""); check(not s.get("cargo",false),"unconnected peer cannot pick up")
	var pickup=InputEventKey.new(); pickup.physical_keycode=KEY_E; pickup.pressed=true
	game.pointer.focused=true
	check(c.spiderbot.input(pickup) and s.get("cargo",false),"native E collects battery at physical item")
	check(s.get("fetch_pilot","")==c.member_tokens[1] and not c.public.five_day.world.preparation.has("fetch_pilot"),"lift stamps the real operator privately")
	c.spiderbot.update_controls()
	check(lens.buttons.inspect.caption=="自动回充" and practice.navigation().target==practice.DOCK,"loaded carrier offers rollback to dock")
	c.spiderbot.transact(1,"inspect","")
	check(practice.returning(c.model.data.spiderbot),"loaded return cannot skip the physical ride")
	# Model a blocked automatic return while still at the battery. The driver
	# must get the same stop notice even without a second network peer.
	var stalled={"pilot":{"next":0,"best":0.,"stall":1.26}}
	var stop=practice.assist(1./60.,stalled,1,bot)
	check(stop.is_zero_approx() and not stalled.has("pilot") and c.notice_time>0 and "回充路线受阻" in c.notice.text,"the solo driver sees why the robot stopped")
	c.spiderbot.submit(1,Vector3.RIGHT)
	check(not practice.returning(c.model.data.spiderbot) and s.cargo,"steering cancels return without dropping the cell")
	c.spiderbot.submit(1,Vector3.ZERO)
	check(c.model.data.supplies.battery==batteries,"pickup is cargo rather than remote inventory grant")
	practice.packed(); check(not s.cargo and not s.get("bot_alarm",false),"packing recovery immediately returns cargo instead of teleporting delivery")
	c.spiderbot.transact(1,"inspect",""); check(s.cargo,"reset practice item can be picked up again without losing unique progression")
	await drive_to(practice.DOCK)
	for i in 12: game.pointer.focused=true; c.spiderbot.send_clock=999; c.spiderbot.submit(1,Vector3.ZERO); c.spiderbot.tick(1.0/60); await step()
	check(s.fetch_returned and c.model.data.supplies.battery==batteries+1,"physical return unloads exactly one real battery")
	c.spiderbot.update_controls()
	check(not lens.buttons.alarm.visible and not lens.buttons.inspect.visible,"charger hides both completed pickup and premature siren")
	check(not f.done.has("fetch"),"optional cargo never writes a story receipt")
	c.spiderbot.transact(1,"connect",""); c.handbook.open("spiderbot",false)
	await drive_to(practice.ROUTE[0])
	await drive_to(practice.ROUTE[0].lerp(practice.ROUTE[1],.18))
	bot.rotation.y=PI
	c.spiderbot.update_controls()
	check(c.spiderbot.console.leaf=="garage_front" and c.spiderbot.console.buttons.inspect.caption=="升起卷帘","E on the real shutter")
	c.spiderbot.transact(999,"door_open","garage_front")
	c.spiderbot.transact(1,"door_open","garage_rear")
	check(not c.model.flag("garage_front_open") and not c.model.flag("garage_rear_open"),"spectator and remote door substitution rejected")
	check(c.spiderbot.input(pickup) and c.model.flag("garage_front_open"),"live E lifts the shutter")
	c.spiderbot.transact(1,"door_open","garage_front")
	check(c.model.flag("garage_front_open"),"second operator cannot undo the lift")
	for i in 150: await step()
	for at in practice.ROUTE: await drive_to(at)
	check(practice.navigation().mode=="test" and practice.navigation().duration==3.0,"arrival switches the lens to a three-second alarm dial")
	check(s.get("route_index",0)==3,"actual garage exit and side yard waypoints reached in order")
	var power=c.model.data.spiderbot.battery
	var siren=InputEventKey.new(); siren.physical_keycode=KEY_R; siren.pressed=true
	game.pointer.focused=true
	check(c.spiderbot.input(siren),"real R binding starts the side yard alarm")
	for i in 60: game.pointer.focused=true; c.spiderbot.send_clock=999; c.spiderbot.submit(1,Vector3.ZERO); c.spiderbot.tick(1.0/60); await step()
	check(practice.navigation().elapsed>0 and practice.navigation().elapsed<3,"dial follows only the on-site robot alarm")
	practice.visuals()
	check(practice.monitor.playing and not practice.sound.playing,"live feed carries the siren without double playback")
	check(not s.lure_tested and s.bot_alarm,"earlier fixed alarm time cannot complete a one-second bot test")
	for i in 130: game.pointer.focused=true; c.spiderbot.send_clock=999; c.spiderbot.submit(1,Vector3.ZERO); c.spiderbot.tick(1.0/60); await step()
	c.spiderbot.update_controls()
	check(not c.spiderbot.console.buttons.alarm.visible,"successful test retires siren until the night handoff")
	check(practice.navigation().target==c.five_day.lure.AWAY[0],"finished alarm points to north instead of stale test directions")
	practice.visuals()
	check(not practice.monitor.playing and not practice.sound.playing,"test cutoff silences both paths")
	check(s.lure_tested and not s.bot_alarm,"three-second side yard alarm test ends safely")
	check(c.model.data.spiderbot.battery<power-1,"alarm consumes native robot battery")
	check(not practice.guard("lure").is_empty(),"cannot finish while bot remains outside")
	for at in c.five_day.lure.AWAY: await drive_to(at)
	check(s.get("escape_practiced",false),"full north-side escape route is physically rehearsed")
	if DisplayServer.get_name()!="headless":
		var viewport=SubViewport.new(); viewport.size=Vector2i(1280,800); viewport.world_3d=c.map.get_world_3d(); root.add_child(viewport)
		var camera=Camera3D.new(); viewport.add_child(camera); camera.cull_mask=1048571
		camera.global_position=c.ORIGIN+c.five_day.lure.AWAY[-1]+Vector3(5,5,6); camera.look_at(bot.global_position); camera.current=true
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS; await frames(8); await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png("res://qa/five-day-lure-north-end.png"); viewport.queue_free()
	if "--assist" in OS.get_cmdline_user_args():
		c.spiderbot.transact(1,"inspect","")
		check(practice.returning(c.model.data.spiderbot),"operator can opt in after reaching the north end")
		c.spiderbot.submit(1,Vector3.RIGHT)
		check(not practice.returning(c.model.data.spiderbot),"manual input immediately cancels assistance")
		c.spiderbot.submit(1,Vector3.ZERO); c.spiderbot.transact(1,"inspect","")
		c.spiderbot.release(1)
		check(not practice.returning(c.model.data.spiderbot),"lost operator cannot leave the motor running")
		c.spiderbot.transact(1,"connect",""); c.spiderbot.transact(1,"inspect","")
		for i in 3600:
			game.pointer.focused=true; c.spiderbot.send_clock=999; c.spiderbot.submit(1,Vector3.ZERO); c.spiderbot.tick(1.0/60); await step()
			if not practice.returning(c.model.data.spiderbot): break
		print("PARKED ",bot.position," crossings=",s.get("return_index",0))
		check(bot.position.distance_to(practice.DOCK)<.3 and s.get("return_index",0)==practice.return_route().size(),"assistance physically passes every return marker and docks")
	else:
		for at in practice.return_route(): await drive_to(at)
	check(f.done.has("lure"),"full physical return completes rehearsal without a separate task confirmation")
	var stock_guard=c.five_day.preparation
	var bread=c.model.data.supplies.get("bread",0); c.model.data.supplies["bread"]=0
	check(not stock_guard.guard("D4-02","rest",{}).is_empty(),"consumed reserves cannot be bypassed by an earlier completed cache")
	c.model.data.supplies.bread=bread
	check(c.model.valid(c.model.data),"practice state and robot inventory validate for saves")
	var copy=JSON.parse_string(JSON.stringify(s)); check(copy.fetch_returned and copy.lure_tested,"finished practices survive JSON reconstruction")
	await approach("bath_storage")
	var lower=c.five_day.station_target("bath_storage")
	var reserve=c.five_day.preparation.reserve
	var shell=reserve.locker.get_node("EnamelShell")
	var case_bounds: AABB=shell.global_transform*shell.mesh.get_aabb()
	var lid=c.map.get_node("Buildings/A02/Washing_machine_d_02")
	var washer: AABB=lid.global_transform*lid.mesh.get_aabb()
	var gap=case_bounds.position.x-washer.end.x
	check(lower.global_position.y<2 and case_bounds.grow(.01).has_point(lower.global_position),"ground-floor storage prompt stays on the case")
	check(gap>.04 and gap<.24 and absf(case_bounds.position.y-c.five_day.refuge_radio.washroom.global_position.y)<.01 and case_bounds.end.z<washer.get_center().z,"case stands on the floor beside the washer, clear of the doorway")
	c.close_panel(); c.five_day.set_door("bath_door",true)
	for i in 150: await step()
	game.local_player.position=c.ORIGIN+preload("res://scripts/campaign/campaign_space.gd").point(c,"A02",Vector3(-11.9,.57,-25.5))
	for at in [Vector3(-11.9,.57,-26.1),Vector3(-11.9,.57,-27.1),Vector3(-11.95,.57,-28.5),reserve.AISLE]: await walk_to(at)
	check(c.Reach.accessible(game.local_player,lower) and c.Reach.accessible(game.local_player,c.targets.pipe),"walked player reaches both reserve and washer from the aisle")
	if DisplayServer.get_name()!="headless":
		c.close_panel(); c.five_day.set_door("bath_door",true)
		for i in 150: await step()
		var viewport=SubViewport.new(); viewport.size=Vector2i(1280,800); viewport.world_3d=c.map.get_world_3d(); root.add_child(viewport)
		var camera=Camera3D.new(); camera.cull_mask=1048571; viewport.add_child(camera); camera.current=true; viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		for shot in [["garage-dock",Vector3(-16,1.8,-20.8),Vector3(-15.7,.6,-25)],["lower-stock",lower.global_position-c.ORIGIN+Vector3(.08,1.06,2.34),lower.global_position-c.ORIGIN]]:
			camera.global_position=c.ORIGIN+shot[1]; camera.look_at(c.ORIGIN+shot[2]); await frames(10); await RenderingServer.frame_post_draw; viewport.get_texture().get_image().save_png("res://qa/five-day-"+shot[0]+".png")
		viewport.queue_free()
	await check_bedside()
	FileAccess.open("user://qa-practice-result.json" if "--assist" in OS.get_cmdline_user_args() else "res://qa/five-day-robot-practice.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FIVE_DAY_ROBOT_PRACTICE ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

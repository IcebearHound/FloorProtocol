extends "res://dev/qa_five_day_continuous.gd"
## Geometry and movement coverage complement the story run. This takes
## the two outside routes the scripted dinner does not normally need.
const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
const Paths=preload("res://scripts/campaign/safe07_route.gd")
const Plan=preload("res://scripts/campaign/safe07_footprint.gd")

func survey():
	var space=c.residential_space
	var nav=c.handbook.navigation
	nav.build(c)
	var deck=c.map.get_node("GroundPlan")
	check(Plan.scan(deck).size()>=25 and Plan.scan(c.map.get_node("TransferHall")).size()>=40,"floor plan reads the installed structure")
	var cabin=c.map.to_local(c.targets.transfer_lift.global_position)
	cabin.y=0.
	nav.plan(c,Paths.APPROACH.alarm,cabin)
	check(not nav.route.is_empty() and Hall.LOBBY in nav.route and nav.route.back().distance_to(cabin)<.04,"the route ends INSIDE the car via its own landing")
	check(not space.valid_motion(c,c.map.to_global(Hall.LOBBY),c.map.to_global(cabin)),"shut lift blocks the approach")
	var arrival=c.map.to_global(Hall.SPAWN)
	var locked=space.restore_position(c,c.map.to_global(cabin),arrival)
	check(locked.distance_to(c.map.to_global(Hall.LOBBY))<.01,"an old arrival is not stranded behind the shutter")
	var inside_wall=c.map.to_global(Vector3(-10.93,0,.86))
	var recovered=c.map.to_local(space.restore_position(c,inside_wall,arrival))
	check(recovered.x< -11. and Hall.safe_return(recovered)==recovered,"a wall retry stays on the public side of the baggage office")
	var claim=c.map.to_local(c.targets.register.global_position)
	check(nav.waypoint(c,"register",Vector3(-7,0,4.18),claim)==claim,"the handoff does not point back to the waiting line")
	check(not space.contains(c,c.map.to_global(Vector3(0,0,-9))) and not space.contains(c,c.map.to_global(Vector3(-15,0,-1))),"controller rejects both cut-outs of the apron")
	var blocked=[]
	var count=0
	for i in nav.points.size():
		var a=nav.points[i]
		for j in nav.links[i]:
			if i>j: continue
			var b=nav.points[j]
			if a.distance_to(cabin)<.04 or b.distance_to(cabin)<.04: continue
			count+=1
			if not space.valid_motion(c,c.map.to_global(a),c.map.to_global(b)) or not space.valid_motion(c,c.map.to_global(b),c.map.to_global(a)):
				blocked.append([a,b])
	check(blocked.is_empty(),"both directions of %d open edges pass the host capsule sweep: %s"%[count,blocked])
	for i in 8:
		var berth=c.targets[c.safe07.BED_KEYS[i]]
		var foot=berth.global_position
		foot.y=c.ORIGIN.y
		var bed=c.safe07.BED_POINTS[i]
		check(absf(c.map.to_local(foot).z-bed.z)<.01 and space.clear_position(c,foot),"clear physical approach to assigned bed "+str(i+1))
		var landing=Hall.SPAWN+Vector3((i%4)*.65,0,floorf(i/4.)*.85)
		check(space.clear_position(c,c.map.to_global(landing)),"arrival clear for peer "+str(i+1))
	for protected in [Vector3(-7,0,1.4),Vector3(9,0,2.3),Vector3(0,0,-6),Vector3(0,0,8.2),Vector3(2.5,0,8.74),Vector3(4.42,0,11.3),Vector3(-16,0,4)]:
		var safe=Hall.safe_return(protected)
		check(safe!=protected and space.clear_position(c,c.map.to_global(safe)),"restore a legacy position outside staff rooms "+str(protected))
	for valid in [Hall.SPAWN,Hall.LOBBY,cabin,Vector3(-11.45,0,-6.68),Vector3(12.15,0,5.21),Vector3(0,0,-3.15)]:
		check(Hall.safe_return(valid)==valid,"no displacement of a valid return "+str(valid))
	for side in [-1.,1.]:
		var front=Vector3(7*side,0,5.25)
		check(not space.valid_motion(c,c.map.to_global(front),c.map.to_global(Vector3(front.x,0,-1))),"cannot cut through service island")
		var mid=Vector3(side*12.19,0,-6.68)
		var plan=preload("res://scripts/campaign/residential_navigation.gd").new()
		plan.build(c)
		var aim=plan.waypoint(c,"register",mid,c.map.to_local(c.targets.register.global_position))
		check(aim!=mid and Paths.clear(c,mid,aim),"bearing from washroom clears the return")

func detour():
	for point in [
		Vector3(-7,0,7.29),Vector3(-7,0,5.25),Vector3(-12.19,0,5.25),
		Vector3(-12.19,0,-1),Vector3(-8,0,-1),Vector3(-8,0,-3.15),
		Vector3(-6.8,0,-3.15),Vector3(-6.8,0,-6.68),Vector3(-12.18,0,-6.68),
		Vector3(-12.18,0,-8.55),Vector3(-12.18,0,-3.92),Vector3(-12.18,0,-6.68),
		Vector3(-6.8,0,-6.68),Vector3(-6.8,0,-3.15),Vector3(-8,0,-3.15),
		Vector3(-8,0,-1),Vector3(8,0,-1),Vector3(8,0,-3.15),
		Vector3(9.8,0,-3.15),Vector3(9.8,0,-6.68),Vector3(12.18,0,-6.68),
		Vector3(12.574,0,-7.774),Vector3(14.21,0,-7.774),Vector3(12.574,0,-7.774),
		Vector3(12.574,0,-8.832),Vector3(14.21,0,-8.832),Vector3(12.574,0,-8.832),
		Vector3(12.18,0,-6.68),Vector3(9.8,0,-6.68),Vector3(9.8,0,-3.15),
		Vector3(8,0,-3.15),Vector3(8,0,-1),Vector3(12.19,0,-1),
		Vector3(12.19,0,5.25),Vector3(14.15,0,5.25),Hall.LOBBY
	]:
		if not await walk_line("SAFE-07 outside circuit",c.map.to_global(point),false,.087): return

func run():
	root.unfocusable=true
	game=create_game(); game.name="FloorProtocol"
	game.qa_settings_path="user://concourse-preferences.cfg"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign
	game.reconnect_token="07".repeat(32)
	game.display_name="转运核验"
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.model.save_path="user://qa-safe07-concourse.json"
	c.model.begin_five_day(26141001); c.model.transition("intake")
	c.model.save_game()
	await game.campaign_loading.begin(true)
	if not check(c.active and c.map_kind=="intake" and is_instance_valid(game.local_player),"entered SAFE-07"): quit(1); return
	game.set_process(false); game.set_physics_process(false)
	game.set_process_input(false); game.set_process_unhandled_input(false)
	p=game.local_player
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.paused=false
	Engine.physics_ticks_per_second=240; Engine.time_scale=4.
	await step(44)
	if c.panel.visible and c.handbook.page in ["setup","lock"]:
		if not await ready_phone(): quit(1); return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	survey()
	await detour()
	Engine.time_scale=1.; Engine.physics_ticks_per_second=60
	print("SAFE07_CONCOURSE checks=",checks," walks=",journeys.size()," failures=",failures)
	game.return_menu(); game.queue_free()
	for i in 10: await process_frame
	quit(0 if failures.is_empty() else 1)

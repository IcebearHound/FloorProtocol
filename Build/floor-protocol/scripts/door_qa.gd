extends "res://scripts/floor_qa.gd"

func leaf_state(d, opened: bool) -> bool:
	for leaf in d.leaves:
		var expected=leaf.get_meta("closed_position")+(leaf.get_meta("slide_offset") if opened else Vector3.ZERO)
		if leaf.position.distance_to(expected)>.006 or not leaf.visible: return false
		if not leaf.basis.is_equal_approx(Basis.IDENTITY): return false
	return true

func door_rays(d, opened: bool) -> bool:
	for fraction in [-.40,-.18,0,.18,.40]:
		var a=d.root.to_global(Vector3(.8,1.25,d.opening_width*fraction))
		var b=d.root.to_global(Vector3(-.8,1.25,d.opening_width*fraction))
		if game.clear_line(a,b)!=opened: return false
	return true

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.4)
	if game.boot_args.has("--door-net-host") or game.boot_args.has("--door-net-client"):
		await network(); return
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player; p.set_physics_process(false); game.hud.notice_until=0
	await wait(.7)
	check(game.world.has_node("Floor07/Areas/reception"),"actual_editable_map_loaded")
	check(game.world.doors.door_entry.leaves.size()==2 and game.world.doors.door_entry.opening_width>3.6,"wide_main_gate_has_two_rigid_leaves")
	var originals={}
	for key in game.world.doors:
		var d=game.world.doors[key]
		check(leaf_state(d,false) and door_rays(d,false),"closed_rigid_blocking_"+key)
		originals[key]=d.leaves.map(func(leaf): return leaf.mesh.size)
		d.opened=true
	await wait(.28)
	for key in game.world.doors:
		var d=game.world.doors[key]; var rigid=true
		for i in range(d.leaves.size()):
			var leaf=d.leaves[i]; var closed=leaf.get_meta("closed_position")
			rigid=rigid and leaf.visible and leaf.basis.is_equal_approx(Basis.IDENTITY) and leaf.mesh.size==originals[key][i]
			rigid=rigid and is_equal_approx(leaf.position.x,closed.x) and is_equal_approx(leaf.position.y,closed.y) and absf(leaf.position.z-closed.z)>.10
		check(rigid and d.amount>0 and d.amount<1,"translation_only_mid_animation_"+key)
	await wait(.5)
	for key in game.world.doors:
		var d=game.world.doors[key]
		check(leaf_state(d,true) and door_rays(d,true),"open_visible_and_clear_"+key)
		d.opened=false
	await wait(.19)
	for d in game.world.doors.values(): d.opened=true
	await wait(.10)
	for d in game.world.doors.values(): d.opened=false
	await wait(.7)
	for key in game.world.doors: check(leaf_state(game.world.doors[key],false),"reverse_returns_to_closed_"+key)
	var overlaps=0; var segments=game.world.layout.wall_segments
	for i in range(segments.size()):
		var a=segments[i]; var axis=(a.b-a.a).normalized(); var length=a.a.distance_to(a.b)
		for j in range(i+1,segments.size()):
			var b=segments[j]
			if absf(axis.cross(b.b-b.a))>.002 or absf(axis.cross(b.a-a.a))>.005: continue
			var low=axis.dot(b.a-a.a); var high=axis.dot(b.b-a.a)
			if minf(length,maxf(low,high))-maxf(0,minf(low,high))>.01: overlaps+=1
	check(overlaps==0,"map_still_has_no_overlapping_walls",overlaps)
	for key in ["door_entry","door_reception","door_screening","door_security"]:
		var d=game.world.doors[key]
		for side in [-1,1]:
			var pos=d.root.to_global(Vector3(side*1.8,0,0)); pose(pos,game.world.targets[key].position)
			check(p.aim_target()==key,"interaction_from_both_sides_"+key+str(side),p.aim_target())
	for d in game.world.doors.values(): d.opened=true
	await wait(.7); game._build_navigation()
	var previous=game.world.layout.SPAWN
	for waypoint in [Vector3(0,0,9),Vector3(-3,0,8),Vector3(2,0,5),Vector3(6,0,5),Vector3(0,0,3.5),Vector3(0,0,-2),Vector3(-13.5,0,12.5)]:
		check(not game.nav.get_id_path(game.reachable_cell(previous),game.reachable_cell(waypoint)).is_empty(),"entrance_route_"+str(waypoint))
		previous=waypoint
	pose(Vector3(0,0,13.5),Vector3(0,1.64,7)); game.pointer.engaged=true; game.pointer.focused=true; p.set_physics_process(true)
	Input.action_press("forward"); await wait(2.3); Input.action_release("forward"); p.set_physics_process(false); game.pointer.release()
	check(p.position.z<9 and absf(p.position.x)<.2 and absf(p.position.y)<.1,"walk_through_main_gate_into_reception",p.position)
	pose(Vector3(-3,0,8),game.world.targets.reception.position)
	check(p.aim_target()=="reception","new_desk_is_usable_from_queue")
	await visual_entrance()
	finish("door-report")

func visual_entrance():
	var d=game.world.doors.door_entry
	d.opened=false; await wait(.7)
	pose(Vector3(.25,0,15),Vector3(0,1.65,11)); await wait(.3)
	await shot("01-main-entrance-closed")
	game.world.set_physics_process(false); d.opened=true; d.amount=.5
	load("res://scripts/sliding_door.gd").tick(d,0)
	await wait(.15); await shot("02-main-entrance-half-open")
	game.world.set_physics_process(true); await wait(.7); await shot("03-main-entrance-open")
	pose(Vector3(1.1,0,9.7),Vector3(-4,1.4,6)); await wait(.3); await shot("04-reception-desk")
	pose(Vector3(-9,0,8.5),Vector3(1,1.6,9.5)); await wait(.3); await shot("05-reception-circulation")
	var security=game.world.doors.door_security; security.opened=false; await wait(.7)
	pose(Vector3(2.63,0,6),Vector3(4,1.45,5)); await wait(.3); await shot("06-security-sliding-door")
	security.opened=true; await wait(.7); await shot("07-security-door-open")
	game.world.doors.door_reception.opened=false
	pose(Vector3(-4.85,0,10.52),Vector3(-2.48,1.47,6.58)); await wait(.79); await shot("08-both-windows")
	pose(Vector3(.37,0,6.05),Vector3(-.32,1.53,2.11)); await wait(.31); await shot("09-sealed-chamber")

func network():
	if game.boot_args.has("--door-net-client"):
		game.join_game("127.0.0.1"); var deadline=Time.get_ticks_msec()+35000; var stage=0
		while not net_done and Time.get_ticks_msec()<deadline:
			await wait(.05)
			if not is_instance_valid(game.local_player) or not game.state.get("door_test",false): continue
			game.local_player.set_physics_process(false)
			pose(Vector3(0,0,12.8),game.world.targets.door_entry.position)
			var d=game.world.doors.door_entry
			if stage==0:
				await wait(.3); game.request_action("door","door_entry"); stage=1
			elif stage==1 and game.state.doors.get("door_entry",false) and d.amount==1:
				check(leaf_state(d,true) and door_rays(d,true),"client_opens_synchronized_double_gate")
				acknowledge.rpc_id(1,"open"); stage=2
			elif stage==2 and not game.state.doors.door_entry and d.amount==0:
				check(leaf_state(d,false) and door_rays(d,false),"host_close_replicates_mesh_and_collision")
				acknowledge.rpc_id(1,"closed"); stage=3
		if not net_done: check(false,"door_network_timeout")
		check(stage==3,"client_completed_door_cycle",stage)
		finish("door-client-report"); return
	game.host_game(); var deadline=Time.get_ticks_msec()+25000
	while game.roster.size()<2 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==2,"two_door_peers_connected")
	if game.roster.size()!=2: finish("door-host-report"); return
	game.start_round(7474); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	await wait(.6); var other
	for id in game.players:
		if id!=1: other=game.players[id]
	game.local_player.set_physics_process(false); pose(Vector3(0,0,9.2),game.world.targets.door_entry.position)
	other.position=Vector3(0,0,12.8); other.last_safe=other.position; other.target_pos=other.position
	game.state.door_test=true; deadline=Time.get_ticks_msec()+15000
	while not net_acks.has("open") and Time.get_ticks_msec()<deadline: await wait(.05)
	var d=game.world.doors.door_entry
	check(net_acks.has("open") and leaf_state(d,true) and door_rays(d,true),"host_validates_remote_open")
	game.request_action("door","door_entry")
	while not net_acks.has("closed") and Time.get_ticks_msec()<deadline: await wait(.05)
	check(net_acks.has("closed") and leaf_state(d,false) and door_rays(d,false),"both_peers_close_gate")
	stop_client.rpc_id(other.peer_id); await wait(.3); finish("door-host-report")

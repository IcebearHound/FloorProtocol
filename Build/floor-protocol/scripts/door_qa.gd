extends "res://scripts/floor_qa.gd"
## Mechanical bench for actual HY-07 jambs. No permission bypass in the
## command and network cases; the isolated stroke test also moves sealed leaves.
const GateSafety=preload("res://scripts/campaign/safe07_airlock.gd")
const Drive=preload("res://scripts/sliding_door.gd")
const WireDoors=["door_b1_42","door_b2_29",GateSafety.A]
var fittings={}

# Keep the solo input fixture off the desktop even with --unfocusable.
class WalkPointer extends "res://scripts/pointer_policy.gd":
	func _window_has_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false

func phase_pose(d,stroke: float) -> bool:
	if not is_equal_approx(d.amount,stroke): return false
	var eased=stroke*stroke*(3.-2.*stroke)
	for i in d.leaves.size():
		var leaf=d.leaves[i]
		var panel=leaf.get_node("Panel")
		var contact=leaf.get_node("Contact")
		if not leaf.visible or not panel.visible or contact.disabled or leaf.collision_layer!=8: return false
		if not leaf.basis.get_scale().is_equal_approx(Vector3.ONE): return false
		if fittings.has(leaf) and fittings[leaf]!=[panel.transform,contact.transform,contact.shape.size]: return false
		var rest=leaf.get_meta("closed_position")
		match d.mechanism:
			"swing":
				if not leaf.position.is_equal_approx(rest): return false
				var turn=leaf.get_meta("swing")*(-1. if d.reversed else 1.)
				if absf(absf(turn)-PI*.5)>.001 or not leaf.basis.is_equal_approx(Basis(Vector3.UP,turn*eased)): return false
				# A trolley may not occupy the path of a rigid leaf, even if
				# a body can still pass through the centre of the opening.
				var reach=contact.position.x*2.
				if not game.clear_line(leaf.to_global(Vector3(reach*.05,.57,0)),leaf.to_global(Vector3(reach*.98,.57,0)),1): return false
			"fold":
				# Check joint continuity independently of the centre/angle
				# formula in the driver. The free roller stays on the rail.
				var side=signf(rest.x)
				var arm=leaf.basis.x*(side*d.opening_width*.125)
				var edge=leaf.position+arm
				if i%2==0:
					if edge.distance_to(Vector3.RIGHT*(side*d.opening_width*.5))>.002: return false
				else:
					var outer=d.leaves[i-1]
					var joint=outer.position-outer.basis.x*(side*d.opening_width*.125)
					if joint.distance_to(edge)>.002 or absf((leaf.position-arm).z)>.002: return false
					var reach=d.opening_width*.5
					var expected=reach*(1.-cos(eased*acos(.158/reach)))
					if absf((leaf.position-arm).x-side*expected)>.002: return false
				if stroke>0. and leaf.position.z*d.fold*(-1. if d.reversed else 1.)<=.001: return false
			"slide","pneumatic":
				if not leaf.basis.is_equal_approx(Basis.IDENTITY): return false
				var offset=leaf.get_meta("slide_offset")
				if absf(offset.x)<.1 or leaf.position.distance_to(rest+offset*eased)>.002: return false
			_: return false
	return true

func door_rays(d,opened: bool) -> bool:
	# The last .158 m plus panel thickness belongs to the folded stack.
	var edge=d.opening_width*.40
	if d.mechanism=="fold": edge=minf(edge,d.opening_width*.5-.222)
	for u in [-edge,-edge*.45,0.,edge*.45,edge]:
		var a=d.root.to_global(Vector3(u,1.25,-.56))
		var b=d.root.to_global(Vector3(u,1.25,.56))
		if game.clear_line(a,b)!=opened: return false
		if not opened and game.clear_line(a,b,8): return false
	return true

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.4)
	if game.boot_args.has("--door-net-host") or game.boot_args.has("--door-net-client"):
		await network(); return
	game.pointer=WalkPointer.new(); game.pointer.game=game; game.pointer.focused=true
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	var p=game.local_player
	p.set_physics_process(false); game.hud.notice_until=0; game.hud.rules_visible=false
	await wait(.7)
	var layout=game.world.layout
	check(layout.floors.size()==4 and game.world.has_node("Floor07/Areas/B4/Doors"),"editable_stacked_map_loaded")
	check(layout.booths.door_b1_39.get_meta("clear_width")>3.2 and game.world.doors[GateSafety.A].leaves.size()==2,"dispatch_and_pressure_gates_are_distinct")
	for deck in layout.floors: wall_planes(deck)
	var banks=[[],[]]
	for key in game.world.doors:
		var d=game.world.doors[key]
		for leaf in d.leaves:
			var contact=leaf.get_node("Contact")
			fittings[leaf]=[leaf.get_node("Panel").transform,contact.transform,contact.shape.size]
		check(phase_pose(d,0.) and door_rays(d,false),"closed_rigid_blocking_"+key)
		for side in [-1,1]:
			pose(d.root.to_global(Vector3(0,0,side*.90)),game.world.targets[key].position)
			check(p.aim_target()==key and game._near(p,key),"handle_"+key+"_"+str(side),p.aim_target())
		var bank=0
		if key in GateSafety.RAIL: bank=GateSafety.PAIRS[GateSafety.RAIL[key]].find(key)
		banks[bank].append(d)
	pose(layout.SPAWN,game.world.targets[GateSafety.A].position)
	# Sample the same normalized stroke on all drives, independent of
	# renderer frame time. Never open opposite ends at once.
	game.world.set_physics_process(false)
	for batch in banks:
		for d in batch:
			d.opened=true
			Drive.tick(d,d.duration*.5,game)
			check(phase_pose(d,.5) and d.moving,"mid_"+d.mechanism+"_"+d.key)
		for d in batch: Drive.tick(d,d.duration*.5,game)
		await get_tree().physics_frame
		for d in batch:
			check(phase_pose(d,1.) and door_rays(d,true),"clear_"+d.key)
			d.opened=false; Drive.tick(d,d.duration*.5,game)
			d.opened=true; Drive.tick(d,d.duration*.25,game)
			check(phase_pose(d,.75) and d.moving,"instant_reverse_"+d.key)
			d.opened=false; Drive.tick(d,d.duration,game)
		await get_tree().physics_frame
		for d in batch: check(phase_pose(d,0.) and door_rays(d,false),"reclosed_"+d.key)
	for key in ["door_b1_42","door_security_back",GateSafety.A]: await safety_stop(key)
	for d in game.world.doors.values():
		if d.mechanism in ["swing","fold"]: both_faces(d)
	game.world.set_physics_process(true)
	await entrance_route()
	await visual_entrance()
	finish("door-report")

func both_faces(d):
	var saved={"doors":{}}
	for side in [-1.,1.]:
		var at=d.root.to_global(Vector3(0,0,side))
		Drive.command(d,saved,true,at)
		Drive.tick(d,d.duration)
		var away=true
		for leaf in d.leaves:
			away=away and d.root.to_local(leaf.get_node("Contact").global_position).z*side<-.01
		check(away and phase_pose(d,1.),"push_away_"+d.key+"_"+str(side))
		var flip=d.reversed
		d.reversed=not flip
		Drive.sync(d,saved,true)
		check(d.reversed==flip and phase_pose(d,1.),"restore_face_"+d.key+"_"+str(side))
		Drive.command(d,saved,false)
		Drive.tick(d,d.duration*.5)
		Drive.command(d,saved,true,d.root.to_global(Vector3(0,0,-side)))
		check(d.reversed==flip and phase_pose(d,.5),"rebound_same_arc_"+d.key+"_"+str(side))
		Drive.command(d,saved,false)
		Drive.tick(d,d.duration)
		check(phase_pose(d,0.),"return_to_jamb_"+d.key+"_"+str(side))
	Drive.sync(d,game.state,true)

func wall_planes(deck):
	# Count coincident runs only at chest height on this deck. Stacked
	# lintels, stair skirtings and a wall on the floor below are not twins.
	var runs=[]
	var overlaps=0
	for body in deck.get_node("Bodies").get_children():
		if body.get_meta("fabric")!="wall": continue
		for shape in body.get_children():
			var box=shape.shape.size
			if absf(shape.global_position.y-deck.global_position.y-1.2)>=box.y*.5: continue
			var segment=preload("res://scripts/campaign/safe07_facility_drawing.gd").end_points(shape)
			var a=segment[0]; var b=segment[1]
			var axis=a.direction_to(b)
			for prior in runs:
				if absf(axis.cross(prior[1]-prior[0]))>.002 or absf(axis.cross(prior[0]-a))>.005: continue
				var lo=axis.dot(prior[0]-a); var hi=axis.dot(prior[1]-a)
				if minf(a.distance_to(b),maxf(lo,hi))-maxf(0.,minf(lo,hi))>.01: overlaps+=1
			runs.append(segment)
	check(not runs.is_empty() and overlaps==0,"no_overlapping_wall_runs_"+str(deck.name),overlaps)

func safety_stop(key: String):
	var d=game.world.doors[key]
	var p=game.local_player
	var safe=game.world.layout.SPAWN
	d.opened=true
	if d.mechanism in ["swing","fold"]:
		# Occupy the approaching elbow, not the closed leaf or a jamb.
		var elbow=Vector3(.38,0,.83) if d.mechanism=="swing" else Vector3(-.49,0,.39)
		pose(d.root.to_global(elbow),game.world.targets[key].position)
		for i in 60: Drive.tick(d,d.duration/60.,game)
		check(d.amount>0. and d.amount<1. and not Drive.intersects(d,p.position,d.amount*d.amount*(3.-2.*d.amount)),"shoulder_stops_opening_"+key,d.amount)
		pose(safe,d.root.global_position)
	Drive.tick(d,d.duration,game)
	await get_tree().physics_frame
	check(door_rays(d,true),"body_can_enter_"+key)
	pose(d.root.global_position,d.root.to_global(Vector3(0,1.6,.55)))
	d.opened=false
	for i in 60: Drive.tick(d,d.duration/60.,game)
	check(d.amount>0. and not Drive.intersects(d,p.position,d.amount*d.amount*(3.-2.*d.amount)),"body_stops_closure_"+key,d.amount)
	pose(safe,d.root.global_position)
	Drive.tick(d,d.duration,game)
	await get_tree().physics_frame
	check(phase_pose(d,0.) and door_rays(d,false),"release_after_clear_"+key)

func entrance_route():
	var p=game.local_player
	var d=game.world.doors[GateSafety.A]
	var previous=game.world.layout.SPAWN
	for at in [Vector3(-9,0,12.5),Vector3(-4,0,13),Vector3(-4,0,6.5),Vector3(-4,0,.5),Vector3(4,0,.5),Vector3(4,0,6.5),Vector3(4,0,14)]:
		check(not game.nav.get_id_path(Levels.cell(previous),Levels.cell(at)).is_empty(),"entrance_route_"+str(at))
		previous=at
	var desk=game.world.targets.reception.position
	pose(Vector3(-9,0,12.5),desk)
	check(p.aim_target()=="reception" and game.reception.reachable(p),"counter_operable_from_the_queue")
	pose(Vector3(-4,0,13.25),Vector3(-4,1.64,11))
	game.request_action("door",GateSafety.A)
	await wait(.76)
	check(d.opened and door_rays(d,true),"real_inbound_call")
	game.pointer.engaged=true; game.pointer.focused=true; p.set_physics_process(true)
	Input.action_press("forward")
	for frame in 160:
		await get_tree().physics_frame
		if p.position.z<8.9: break
	Input.action_release("forward")
	p.set_physics_process(false); game.pointer.release()
	check(GateSafety.inside(p.position) and absf(p.position.x+4.)<.2 and absf(p.position.y)<.1,"walk_into_the_inbound_chamber",p.position)
	GateSafety.tick(game)
	await wait(.76)
	check(not d.opened and door_rays(d,false),"real_inbound_seal")

func visual_entrance():
	if DisplayServer.get_name()=="headless": return
	game.world.set_physics_process(false)
	var d=game.world.doors[GateSafety.A]
	pose(Vector3(-3.7,0,15.2),Vector3(-4,1.54,11))
	await wait(.2); await shot("01-main-entrance-closed")
	d.opened=true; Drive.tick(d,d.duration*.5,game)
	await wait(.15); await shot("02-main-entrance-half-open")
	Drive.tick(d,d.duration*.5,game)
	await wait(.15); await shot("03-main-entrance-open")
	pose(Vector3(-7.73,0,12.77),Vector3(-9.265,1.505,10.5))
	await wait(.2); await shot("04-reception-desk")
	pose(Vector3(-11,0,15.4),Vector3(-3.3,1.4,10.6))
	await wait(.2); await shot("05-reception-circulation")
	for key in ["door_security_back","door_b1_42","door_b2_44","door_b4_03"]:
		d=game.world.doors[key]
		pose(d.root.to_global(Vector3(.31,0,-1.98)),game.world.targets[key].position)
		d.opened=true
		for step in ["closed","half","open"]:
			if step!="closed": Drive.tick(d,d.duration*.5,game)
			await wait(.14); await shot(key+"-"+step)
		d.opened=false; Drive.tick(d,d.duration,game)
	pose(Vector3(-.14,0,17.),Vector3(-5.2,1.56,10.76))
	await wait(.2); await shot("08-both-windows")
	pose(Vector3(-4.4,0,9.55),Vector3(-3.2,1.47,4.))
	game.world.doors[GateSafety.A].opened=false
	Drive.tick(game.world.doors[GateSafety.A],1.,game)
	await wait(.2); await shot("09-sealed-chamber")
	game.world.set_physics_process(true)

func network():
	if game.boot_args.has("--door-net-client"):
		game.join_game("127.0.0.1")
		var deadline=Time.get_ticks_msec()+44000
		var stage=0
		while not net_done and Time.get_ticks_msec()<deadline:
			await wait(.05)
			if not is_instance_valid(game.local_player) or stage>=WireDoors.size()*2: continue
			var key=WireDoors[stage>>1]
			if game.state.get("door_test","")!=key: continue
			game.local_player.set_physics_process(false)
			var d=game.world.doors[key]
			pose(d.root.to_global(Vector3(0,0,1.72)),game.world.targets[key].position)
			if stage%2==0:
				check(game.local_player.aim_target()==key and game._near(game.local_player,key),"client_aim_"+key)
				game.request_action("door",key)
				stage+=1
			elif not net_acks.has(key) and game.state.doors[key] and d.amount==1.:
				check(phase_pose(d,1.) and door_rays(d,true),"client_opens_synchronized_"+key)
				if key!=GateSafety.A:
					check(d.root.to_local(d.slab.get_node("Contact").global_position).z<0.,"guest_pushes_away_"+key)
				net_acks[key]=true
				acknowledge.rpc_id(1,key+":open")
			elif net_acks.has(key) and not game.state.doors[key] and d.amount==0.:
				check(phase_pose(d,0.) and door_rays(d,false),"host_close_replicates_mesh_and_collision_"+key)
				acknowledge.rpc_id(1,key+":closed"); stage+=1
		check(net_done and stage==WireDoors.size()*2,"client_completed_door_cycles",stage)
		finish("door-client-report"); return
	game.host_game()
	var deadline=Time.get_ticks_msec()+25000
	while game.roster.size()<2 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==2,"two_door_peers_connected")
	if game.roster.size()!=2: finish("door-host-report"); return
	game.start_round(7474); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	await wait(.6)
	var other
	for id in game.players:
		if id!=1: other=game.players[id]
	game.local_player.set_physics_process(false)
	for key in WireDoors:
		var d=game.world.doors[key]
		var a=d.root.to_global(Vector3(0,0,-1.72))
		# Keep the host out of the lock until the visitor has actually
		# boarded. A missed call times out and reseals on authority.
		pose(game.world.layout.SPAWN if key==GateSafety.A else a,game.world.targets[key].position)
		preload("res://scripts/player_motion_guard.gd").place(other,d.root.to_global(Vector3(0,0,1.72)),0.)
		other.position_revision+=1
		game.state.door_test=key
		deadline=Time.get_ticks_msec()+13500
		while not net_acks.has(key+":open") and Time.get_ticks_msec()<deadline: await wait(.05)
		check(net_acks.get(key+":open")==other.peer_id and phase_pose(d,1.) and door_rays(d,true),"host_validates_remote_open_"+key)
		if key!=GateSafety.A: game.request_action("door",key)
		while not net_acks.has(key+":closed") and Time.get_ticks_msec()<deadline: await wait(.05)
		check(net_acks.get(key+":closed")==other.peer_id and phase_pose(d,0.) and door_rays(d,false),"both_peers_close_gate_"+key)
		if not net_acks.has(key+":closed"): break
	stop_client.rpc_id(other.peer_id)
	await wait(.3); finish("door-host-report")

extends "res://dev/qa_five_day_continuous.gd"
func receiver_fixture():
	var tv=c.five_day.tv
	if not check(tv.screens.size()==4 and tv.bindings.size()==4,"four original glass surfaces remain connected after fitting the bezels"):return
	var layer_ok=true
	var out=0.
	var coverage=INF
	for i in tv.bindings.size():
		var row=tv.bindings[i]
		var screen=tv.screens[i]
		var rim=row.bezel
		var aperture=screen.node.to_global(screen.point)
		var bounds=rim.get_aabb()
		out=maxf(out,aperture.distance_to(rim.global_position))
		coverage=minf(coverage,rim.global_basis.z.dot(screen.front))
		print("RECEIVER ",screen.name," frame=",bounds," z=",rim.global_basis.z," layers=",rim.layers," id=",row.surface)
		if row.node.get_active_material(row.surface)!=row.material or rim.layers!=screen.node.layers or not rim.is_visible_in_tree(): layer_ok=false
		if absf(bounds.size.x-1.248)>.06 or absf(bounds.size.y-.769)>.06: layer_ok=false
	check(layer_ok and out<.001 and coverage>.9999,"every casing faces the existing picture, with a millimetre of center clearance")
	var home=c.map.get_node("Buildings/HouseA")
	var keys=home.get_node_or_null("Handset_Control_02")
	check(keys and keys.is_visible_in_tree() and absf(keys.position.y-4.483)<.0001 and not c.map.get_node("Buildings/A02/Control_02").visible,"west remote re-seated on the actual printed cover")

func pilot_check(tuned: bool):
	var tv=c.five_day.tv
	var ok=true
	for row in tv.bindings:
		if row.bezel.get_node("StatusWindow").visible!=tuned or row.material.get_shader_parameter("powered")!=tuned: ok=false
		if tuned and row.material.get_shader_parameter("programme")!=tv.viewport.get_texture():ok=false
	check(ok,"all signal windows agree with the shared decoder")

func bedside_lamps(home):
	var room=c.home_lighting.memory
	var ok=room.clocks.size()==3
	var signatures=[]
	for led in room.clocks:
		var face=led.get_parent()
		var at=home.to_local(face.global_position)
		signatures.append([at,face.global_basis.z,led.text])
		if led.text!=preload("res://scripts/campaign/phone_clock.gd").text(c.public) or not led.is_visible_in_tree() or not face.has_node("SleepTimer"): ok=false
	print("RADIO_CLOCK ",signatures)
	check(ok,"all three clock radios show the exact same minute as the handset")
	check(not c.map.get_node("Buildings/A02/Books_003").visible and home.get_node("RiverEditions").is_visible_in_tree(),"seven hardbacks replace the stamped nightstand books")

func sit(home: Node3D):
	const Suite=preload("res://scripts/campaign/drawing_room.gd")
	var pieces=[]
	for kind in Suite.SEATS:
		var prefix="furniture_a02_"+kind
		for i in Suite.SEATS[kind].size():
			var key_name=prefix+("_"+str(i+1) if i else "")
			var seat=c.furniture.furniture.get(key_name)
			if not check(seat!=null and c.targets.has(key_name),"physical seat "+key_name): return
			var point_at=home.to_local(seat.point)
			var pad=Suite.SEATS[kind][i]
			pieces.append(point_at)
			if not check(absf(point_at.x-pad[0].x)<.21 and absf(point_at.z-pad[0].z)<.21,"rest point on the cushion, not in the aisle"): return
	print("SITTING ",pieces)
	check(not c.furniture.furniture.has("furniture_a02_"+Suite.CASE) and c.targets.has("journal"),"the case has a table, not a seat prompt")
	var chosen="furniture_a02_"+Suite.CORNER
	if not await walk("inside the elbow",home.to_global(Vector3(3.236,.483,4.968))): return
	await aim(c.targets[chosen])
	print("SITTING reach=",c.aim()," exit=",home.to_local(p.position)," prompt=",c.prompt.text)
	await capture_endpoint("seating")
	if not check(c.aim()==chosen,"a single E rests on the chosen cushion"): return
	var exit_at=p.position
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(75)
	if not check(c.furniture.session(p.peer_id).get("key","")==chosen and p.collision_mask==0,"seated in front of the actual television"): return
	check(absf(p.camera.rotation.x)<.001 and p.camera.is_position_in_frustum(home.to_global(Vector3(5.53,1.665,4.597))),"settling lifts the gaze from the cushion to the screen")
	var hints=c.icon_hints
	check(hints.resting and hints.is_visible_in_tree() and hints.position.y>=720 and not c.crosshair.visible and hints.get_child_count()==1,"only a low stand-up key while seated; the view stays clear")
	await capture_endpoint("front-row")
	dispatched_key(KEY_E); dispatched_key(KEY_E,false)
	await step(3)
	check(not game.ui_block and c.furniture.session(p.peer_id).get("key","")==chosen,"E cannot use the set or open a second seat behind the cushion")
	var axis=p.rotation.y
	var at=p.camera.global_rotation.y
	p.screen_look(Vector2(1.17/game.sensitivity,-.38/game.sensitivity))
	await step(14)
	print("SITTING yaw=",p.camera.global_rotation.y," at=",at," foot=",home.to_local(p.position)," prompt=",c.prompt.text)
	check(absf(angle_difference(at,p.camera.global_rotation.y))>1. and is_equal_approx(axis,p.rotation.y),"free look turns the head over a stationary body")
	await capture_endpoint("seated")
	p.screen_look(Vector2(-8./game.sensitivity,0))
	await step(7)
	print("SITTING head=",p.camera.rotation," heading=",p.yaw," axis=",axis)
	check(is_equal_approx(p.camera.rotation.y,1.66),"a fast sweep cannot wrap back toward the middle")
	p.screen_look(Vector2(4./game.sensitivity,0))
	await step(5)
	check(is_equal_approx(p.camera.rotation.y,-1.66),"head travel limited even across the signed yaw seam")
	var heading=p.camera.global_rotation.y
	dispatched_key(KEY_SPACE); dispatched_key(KEY_SPACE,false)
	print("SITTING key frame=",Engine.get_physics_frames()," reserved=",p.jump_handled_frame)
	await step(16)
	print("SITTING stood=",home.to_local(p.position)," height change=",p.position.y-exit_at.y," yaw=",p.camera.global_rotation.y)
	if not check(c.furniture.session(p.peer_id).is_empty() and p.collision_mask==9 and p.position.distance_to(exit_at)<.23 and absf(p.position.y-exit_at.y)<.04,"Space restores feet and movement on the near side"): return
	check(not hints.resting and c.crosshair.visible,"aim and prompts resume only on standing")
	check(absf(angle_difference(heading,p.camera.global_rotation.y))<.01 and absf(p.camera.rotation.y)<.01,"standing preserves the gaze without a second turn")
	dispatched_key(KEY_SPACE); dispatched_key(KEY_SPACE,false)
	await step(9)
	check(p.position.y-exit_at.y>.23,"a new press jumps normally")
	await step(55)

func cross_rail(home: Node3D):
	# Use the live navigation corridor up both flights. First walk into
	# the low guard, then jump the same rail with the normal Space binding.
	var stand=home.to_global(Vector3(.77,3.814,1.565))
	if not await walk("up both flights to the landing",stand):return
	Input.action_release("forward")
	p.yaw=0.; p.pitch=-.46
	await step(12)
	print("STAIRCASE approach=",home.to_local(p.global_position))
	if not check(absf(home.to_local(p.global_position).y-3.8)<.1,"both flights can be climbed from the sitting room"):return
	Input.action_press("forward")
	await step(26)
	Input.action_release("forward")
	await step(10)
	var halt=home.to_local(p.global_position)
	if not check(halt.z>.91 and halt.z<1.42 and halt.y>3.74,"walking alone stops at the guard"):return
	Input.action_press("back")
	await step(12)
	Input.action_release("back")
	await step(8)
	var start=home.to_local(p.global_position)
	var highest=start.y
	var across=false
	dispatched_key(KEY_SPACE);dispatched_key(KEY_SPACE,false)
	Input.action_press("forward")
	for i in 50:
		await step()
		var at=home.to_local(p.global_position)
		highest=maxf(highest,at.y)
		if at.z<.465 and at.y>4.432:
			across=true
			break
	Input.action_release("forward")
	await step(106)
	var end=home.to_local(p.global_position)
	print("STAIRCASE stopped=",halt," takeoff=",start," peak=",highest," landing=",end)
	check(across and end.z<.73,"a real jump clears the crest")
	check(p.is_on_floor() and end.y>.42 and end.y<3.75,"supported landing on the original lower flight")

func route():
	await step(6)
	receiver_fixture()
	pilot_check(false)
	var home=c.map.get_node("Buildings/HouseA")
	bedside_lamps(home)
	var lens=p.camera
	var saved=lens.global_transform
	var mode=game.process_mode
	var basin=home.get_node("SlipperBath")
	var source=c.map.get_node("Buildings/A02")
	var glass=home.get_node("Frosted/Shower_Door")
	var chrome=home.get_node("Frosted")
	var old=source.get_node("bathtub")
	var before=home.global_transform.affine_inverse()*old.global_transform*old.get_aabb()
	var after=basin.transform*basin.get_aabb()
	check(not old.visible and after.has_point(before.get_center()) and absf(before.position.y-after.position.y)<.003 and absf(before.end.y-basin.position.y-.696)<.003,"the rolled bath and drain return to the same footprint")
	check(not source.get_node("Shower_Door").visible and chrome.layers==glass.layers and c.five_day.intrusion.shower==glass.material_override and not glass.material_override.get_shader_parameter("pressed"),"the west room is clean before a visitor")
	var sideboard=source.get_node("Table_35")
	var radio=home.get_node("Gameplay/PortableRadio/IndexedRadio/IndexedModel")
	var top=(home.global_transform.affine_inverse()*sideboard.global_transform*sideboard.mesh.get_aabb()).end.y
	var bottom=(home.global_transform.affine_inverse()*radio.global_transform*radio.mesh.get_aabb()).position.y
	print("SIDEBOARD ",top," radio=",bottom," layers=",sideboard.layers)
	check(sideboard.mesh.get_surface_count()>=5 and absf(top-bottom)<.001 and sideboard.is_visible_in_tree(),"radio still sits on the veneer at its actual use height")
	var cap=home.get_node("LandingRail")
	var height=cap.get_aabb().end.y
	var railing=c.map.get_node("Buildings/A02/railing_ladders_01")
	if not check(not railing.visible and not railing.find_children("*","StaticBody3D",true,false).is_empty() and absf(height-4.432)<.0004,"landing jumps retain their physical mesh and the 650 mm crest"):return
	var edges=home.get_node("StairEdges")
	var wood=preload("res://scripts/campaign/oak_flight.gd")
	# get_faces() returns TriangleMesh, which snaps local vertices to
	# 0.0001 units. These two imported meshes are scaled by 100. Inspect
	# the draw arrays for the finished edge, the physics server for feet.
	var visual_mm=0.
	var physics_mm=0.
	var max_snap_mm=0.
	for returning in [false,true]:
		var stairs=source.get_node("Ladders_01" if returning else "Ladders")
		var faces=PackedVector3Array()
		for k in stairs.mesh.get_surface_count():
			var data=stairs.mesh.surface_get_arrays(k)
			var coords=stairs.global_transform*data[Mesh.ARRAY_VERTEX]
			var indices=data[Mesh.ARRAY_INDEX]
			if indices==null: faces.append_array(coords)
			else:
				for vertex in indices: faces.append(coords[vertex])
		var outward=-1 if returning else 1
		var lips=wood.lips(home,stairs,outward)
		if not check(lips.size()==8,"eight distinct steps on "+str(stairs.name)):return
		for lip in lips:
			var tread=lip-Vector3.RIGHT*outward*.046
			var point=home.to_global(tread)
			var start=point+Vector3.UP*.17
			var distance=INF
			for j in range(0,faces.size(),3):
				var contact=Geometry3D.ray_intersects_triangle(start,Vector3.DOWN,faces[j],faces[j+1],faces[j+2])
				if contact!=null:distance=minf(distance,point.distance_to(contact))
			visual_mm=maxf(visual_mm,distance*1000.)
			var hit=home.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,point-Vector3.UP*.19,9))
			var snap=stairs.to_global(stairs.to_local(point).snappedf(.0001))
			max_snap_mm=maxf(max_snap_mm,absf(snap.y-point.y)*1000.)
			physics_mm=maxf(physics_mm,absf(hit.position.y-snap.y)*1000. if hit else INF)
	print("TREADS visible_mm=",visual_mm," collision_mm=",physics_mm," snap_mm=",max_snap_mm)
	check(edges.is_visible_in_tree() and visual_mm<2.,"sixteen rolled nosings hug both actual flights of steps")
	check(physics_mm<2. and max_snap_mm<5.1,"every tread meets the original snapped collision height")
	# Disabling the tree removes the static bodies. Leave the scene active
	# until all the casts have run against the same mask as the feet.
	game.process_mode=Node.PROCESS_MODE_DISABLED
	# The body still faces the cabinet at the checkpoint. Don't put its
	# cached prompt over close-ups taken with the detached camera.
	var hud=c.prompt.get_parent()
	var previous=hud.visible
	hud.hide()
	for frame in [["steps",Vector3(.641,5.317,1.293),Vector3(.175,3.291,-.431)],
		["newel",Vector3(1.889,4.87,-1.123),Vector3(1.03,4.186,-.451)],
		["flight",Vector3(1.708,1.561,.155),Vector3(-.382,1.46,.189)],
		["turning",Vector3(-1.932,3.556,1.527),Vector3(.341,3.266,1.211)],
		["willow",Vector3(4.489,4.814,1.254),Vector3(4.12,4.107,2.284)],
		["twine",Vector3(1.97,1.308,-2.01),Vector3(2.821,.788,-2.731)],
		["suds",Vector3(4.073,5.445,1.269),Vector3(4.837,4.514,-.69)],
		["spout",Vector3(5.004,4.984,-.227),Vector3(5.598,4.604,-.607)],
		["plug",Vector3(5.011,4.611,-.391),Vector3(5.408,4.124,-.544)],
		["pilots",Vector3(-1.346,5.377,-3.418),Vector3(-2.797,5.324,-2.738)],
		["pane",Vector3(-1.94,5.523,-3.208),Vector3(-2.804,5.362,-2.925)],
		["spray",Vector3(-3.179,5.153,-3.053),Vector3(-3.24,5.936,-2.472)],
		["leaves",Vector3(.497,1.432,6.51),Vector3(.027,1.323,6.831)],
		["planter",Vector3(-3.945,4.741,2.46),Vector3(-2.943,4.266,2.263)],
		["plant",Vector3(.831,1.533,5.536),Vector3(-.045,1.331,6.764)],
		["sprig",Vector3(4.784,1.52,5.996),Vector3(5.578,1.27,6.812)],
		["landing",Vector3(-3.136,5.305,1.173),Vector3(-2.957,4.319,2.119)],
		["herringbone",Vector3(3.266,1.681,5.287),Vector3(3.744,1.18,2.391)],
		["moss",Vector3(4.81,2.097,4.69),Vector3(2.114,1.28,5.527)],
		["tray",Vector3(4.473,1.724,5.071),Vector3(4.037,.997,4.615)],
		["idle",Vector3(3.97,1.81,4.64),Vector3(5.55,1.59,4.51)],
		["sweep",Vector3(4.58,1.21,3.76),Vector3(5.49,1.24,4.61)],
		["speaker",Vector3(5.026,1.307,4.943),Vector3(5.465,1.355,4.74)],
		["west-clock",Vector3(-6.394,5.015,2.129),Vector3(-6.997,4.798,2.25)],
		["south-clock",Vector3(2.824,5.062,-6.037),Vector3(3.531,4.797,-6.021)],
		["north-clock",Vector3(.728,5.099,4.614),Vector3(.041,4.776,4.343)],
		["nightstand",Vector3(-6.458,5.325,1.65),Vector3(-6.996,4.712,1.842)],
		["book",Vector3(-3.401,5.215,1.516),Vector3(-3.014,4.879,1.343)],
		["splice",Vector3(4.699,1.165,4.393),Vector3(5.515,.839,4.497)],
		["feet",Vector3(4.349,.716,5.126),Vector3(5.549,.815,4.46)],
		["works",Vector3(-3.371,5.322,1.825),Vector3(-3.014,4.879,1.432)],
		["red",Vector3(-5.078,4.934,.798),Vector3(-5.49,4.518,1.149)],
		["hold",Vector3(2.81,1.67,4.763),Vector3(2.44,1.11,4.24)]]:
		lens.global_position=home.to_global(frame[1]); lens.look_at(home.to_global(frame[2]))
		for i in 6: await process_frame
		await capture_endpoint(frame[0])
	lens.global_transform=saved
	hud.visible=previous
	game.process_mode=mode
	await sit(home)
	if failures.is_empty(): await cross_rail(home)

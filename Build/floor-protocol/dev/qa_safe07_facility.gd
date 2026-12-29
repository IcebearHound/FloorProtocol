extends "res://dev/qa_five_day_continuous.gd"
## Exercise the bound Floor07 with the real campaign objects, character
## capsule and input ray. Start after loading the basement; do not rely on
## test-only doorway visibility, the legacy procedural plan, or designer pins.
const Plant=preload("res://scripts/campaign/safe07_plant.gd")
const EXTRA=["door_staff","door_sterile","door_dispatch","door_custody"]
var origin: Vector2i
var collision=PhysicsShapeQueryParameters3D.new()

func run():
	root.unfocusable=true
	game=create_game(); game.name="FloorProtocol"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.model.save_path="user://safe07-architecture.json"
	game.reconnect_token="qa-safe07-facility".sha256_text(); game.display_name="设施验收"
	c.model.begin_five_day(26141001); c.model.transition("facility")
	c.model.save_game()
	await game.campaign_loading.begin(true)
	for i in 4: await physics_frame
	p=game.local_player
	if not check(is_instance_valid(p) and game.world.targets.has("supply_campaign") and game.nav_ready,"active campaign facility"): quit(2); return
	game.director.automatic=false; game.monsters.automatic=false
	game.set_physics_process(false); p.set_physics_process(false)
	collision.shape=CapsuleShape3D.new()
	collision.shape.radius=.27; collision.shape.height=1.72
	collision.collision_mask=9; collision.exclude=[p.get_rid()]
	var layout=game.world.layout
	origin=game.reachable_cell(layout.SPAWN)
	survey_maps(layout)
	for key in ["facility_office","facility_hub","facility_dense","facility_cold"]:
		var rack=game.world.targets[key].area.get_parent()
		check(rack.has_node("Housing/Millwork") and rack.get_node("Label").billboard==0 and rack.get_node("Lamp").visible and rack.get_node("ProgressFront").visible,"mounted live panel "+key)
	for part in game.world.get_node("Floor07/Areas/ward/Props").get_children():
		if part.get_meta("asset_key","")=="haunted/curtain":
			check(not part.visible or not is_equal_approx(part.position.x,28.8),"no old drape across a visible ward opening "+str(part.name))
	for id in EXTRA:
		if not check(game.world.doors.has(id) and game.state.doors.has(id),"live door "+id): continue
		var door=game.world.doors[id]
		check(not door.opened and rays(door,false) and blocked(door),"closed "+id)
		for side in [-1,1]:
			face_at(door.root.to_global(Vector3(side*1.25,0.,0.)),game.world.targets[id].position)
			check(free_at(p.position) and p.aim_target()==id and game._near(p,id),"handle "+id+" side "+str(side))
	for id in game.world.doors:
		var door=game.world.doors[id]
		door.opened=true; game.state.doors[id]=true
	await create_timer(.8).timeout
	for id in game.world.doors:
		check(rays(game.world.doors[id],true),"rigid slide clears opening "+id)
		if id in EXTRA: check(not blocked(game.world.doors[id]),"body crosses "+id)
	# Do not re-bake a new graph for QA. Use the one players actually have.
	for id in game.world.targets:
		if id!="dossier": check(approach(id),"routed, in reach and aimed "+id)
	for at in [Vector2(-6.,14.),Vector2(10.5,10.),Vector2(-25.5,-13.),Vector2(-12.,-22.),Vector2(22.,-23.),Vector2(-7.,-54.)]:
		var place=Vector3(at.x,0,at.y)
		check(layout.contains(at) and walkable(place) and on_floor(place),"added floor "+str(at))
	# No interaction anchors exist in the new interior passages. Sweep
	# an actual body across their jambs; a path via another door is not
	# evidence that this stretcher route or staff shortcut is passable.
	for at in [Vector2(-6.06,11.),Vector2(-5.015,16.38),Vector2(12.8,12.),Vector2(-25.75,-7.4),Vector2(26.68,-32.64),Vector2(3.415,-53.73),Vector2(7.655,-53.73)]:
		check(passage(at,Vector3.BACK),"through opening "+str(at))
	for at in [Vector2(-15.6,-22.),Vector2(-8.41,-22.),Vector2(-4.7,-22.),Vector2(8.7,-23.),Vector2(17.83,-23.495),Vector2(-4.4,-53.075),Vector2(29.185,-42.86),Vector2(29.185,-37.51),Vector2(6.77,-34.195),Vector2(6.77,-29.96)]:
		check(passage(at,Vector3.RIGHT),"through opening "+str(at))
	# A login or a monster spawn must not start inside any new furniture.
	for at in layout.MONSTER_SPAWNS+[Vector3(-22,0,-13),layout.CUSTODY,layout.RELEASE,layout.SPAWN]:
		check(walkable(at),"clear spawn "+str(at))
	for i in 8:
		var at=layout.SPAWN+Vector3((i%4-1.5)*.65,0,floorf(i/4.)*1.1)
		check(walkable(at),"clear teammate "+str(i))
	for at in [Vector3(-4,0,4),Vector3(-7.13,0,3.3),Vector3(9.,0,.64),Vector3(6.49,0,-34.),Vector3(6.77,0,-32.),Vector3(24.7,0,-38.),Vector3(-16.47,0,-54.),Vector3(12,0,-53.73),Vector3(-3,0,8)]:
		var place=Plant.safe_return(at)
		check(place!=layout.SPAWN and walkable(place) and place.is_equal_approx(Plant.safe_return(place)),"resume "+str(at)+" -> "+str(place))
	check(Plant.safe_return(Vector3(-3.,0,8.))==Vector3(-3.,0,8.),"unaffected save unchanged")
	var booth=Vector3(-3.,0,4.)
	check(game.nav.get_id_path(origin,game.reachable_cell(booth)).is_empty(),"no path around the admissions barrier")
	for start in [Vector3(-9.,0,4.),Vector3(.5,0,4.),Vector3(-3.,0,8.)]:
		check(p.test_move(Transform3D(Basis.IDENTITY,start),booth-start),"capsule cannot enter the booth "+str(start))
	face_at(Vector3(-3.,0,8.),game.world.targets.reception.position)
	check(p.aim_target()=="reception" and game.reception.reachable(p),"face-to-face through service aperture")
	if DisplayServer.get_name()!="headless": await sightlines()
	print("SAFE07 FACILITY ",checks," checks, ",failures.size()," failures ",failures)
	game.queue_free()
	for i in 8: await process_frame
	quit(0 if failures.is_empty() else 1)

func sightlines():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): return
	var eye=Camera3D.new(); root.add_child(eye)
	eye.environment=p.camera.environment; eye.cull_mask=1; eye.fov=70; eye.near=.04
	game.hud.canvas.hide(); c.ui.hide()
	var frames={
		"admission":[Vector3(.31,1.62,10.58),Vector3(-4.4,1.41,5.31)],
		"transfer":[Vector3(9.23,1.62,-22.18),Vector3(18.,1.49,-24.)],
		"ward":[Vector3(26.21,1.62,-34.51),Vector3(29.7,1.51,-40.51)],
		"bed":[Vector3(27.37,1.62,-42.19),Vector3(31.42,1.14,-42.63)],
		"medical":[Vector3(11.51,1.62,-30.921),Vector3(10.716,1.246,-35.554)],
		"office":[Vector3(-8.01,1.62,-31.894),Vector3(-11.,1.27,-33.99)],
		"loading":[Vector3(-21.84,1.62,-13.39),Vector3(-14.1,1.3,-14.05)],
		"manifest":[Vector3(-15.417,1.62,-3.775),Vector3(-17.761,1.138,-6.378)],
		"hub":[Vector3(-3.52,1.62,-10.33),Vector3(-4.6,1.32,-12.7)],
		"dense":[Vector3(-12.56,1.62,-45.635),Vector3(-10.32,1.4,-44.4)],
		"switch":[Vector3(23.39,1.62,-14.63),Vector3(24.38,1.45,-16.4)],
		"pump":[Vector3(7.22,1.62,-55.313),Vector3(7.77,1.39,-58.653)]
	}
	for key in frames:
		eye.position=frames[key][0]; eye.look_at(frames[key][1])
		eye.make_current()
		for i in 5: await process_frame
		await record_view(eye,out,key)
	var plan=preload("res://scripts/campaign/evacuation_plan.gd").new()
	plan.setup(game); root.add_child(plan)
	plan.size=Vector2(866,726)
	plan.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	for key in ["diagram","diagram2"]:
		if key=="diagram2":
			plan.zoom=2.5; plan.pan=Vector2(0,-370); plan.frame()
		await process_frame
		await record_view(eye,out,key)
	plan.free()
	eye.free()

func record_view(eye: Camera3D,out: String,key: String):
	await RenderingServer.frame_post_draw
	var pixels=root.get_texture().get_image()
	check(eye.current and pixels and not pixels.is_empty() and pixels.save_webp(out.path_join(key+".webp"),true,.95)==OK,"photo "+key)

func survey_maps(layout):
	var drawing=preload("res://scripts/campaign/safe07_facility_drawing.gd").survey(game.world)
	var car_gap=true
	for i in range(0,drawing.shell.size(),2):
		var a=drawing.shell[i]; var b=drawing.shell[i+1]
		if Geometry2D.segment_intersects_segment(a,b,Vector2(0.,18.),Vector2(0.,21.))!=null:
			car_gap=false
	check(car_gap and drawing.shell.size()==(layout.wall_segments.size()+4)*2,"lift alcove replaces the old wall on all plans")
	var bounds=game.monitoring.AREAS[1].grow(3.)
	var ink=PackedVector2Array()
	drawing.clip(drawing.partitions,bounds,ink)
	var contained=true
	for point in ink:
		if not bounds.grow(.001).has_point(point): contained=false
	check(contained and ink.size()>20,"radar crop includes internal partitions only inside its channel")

func free_at(place: Vector3) -> bool:
	collision.transform.origin=place+Vector3.UP*.87
	return game.get_world_3d().direct_space_state.intersect_shape(collision,1).is_empty()

func walkable(place: Vector3) -> bool:
	if not free_at(place): return false
	var cell=game.reachable_cell(place)
	return not game.nav.get_id_path(origin,cell).is_empty()

func on_floor(place: Vector3) -> bool:
	var probe=PhysicsRayQueryParameters3D.create(place+Vector3.UP*.24,place-Vector3.UP*.12,1)
	var hit=game.get_world_3d().direct_space_state.intersect_ray(probe)
	return not hit.is_empty() and absf(hit.position.y)<.035

func blocked(door) -> bool:
	var from=door.root.to_global(Vector3(1.25,.01,0.))
	return p.test_move(Transform3D(Basis.IDENTITY,from),door.root.to_global(Vector3(-1.25,.01,0.))-from)

func passage(at: Vector2,axis: Vector3) -> bool:
	var center=Vector3(at.x,.01,at.y)
	var from=center-axis*.52
	return walkable(center) and not p.test_move(Transform3D(Basis.IDENTITY,from),axis*1.04)

func face_at(place: Vector3,target: Vector3):
	p.position=place; p.last_safe=place; p.target_pos=place
	var delta=target-(place+Vector3.UP*1.64)
	p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	p.rotation.y=p.yaw; p.camera.rotation=Vector3(p.pitch,0,0); p.camera.position=Vector3.UP*1.64

func approach(id: String) -> bool:
	var target=game.world.targets[id].position
	var center=Vector2i(roundi(target.x*2.),roundi(target.z*2.))
	for dx in range(-5,6):
		for dz in range(-5,6):
			var cell=center+Vector2i(dx,dz)
			var place=Vector3(cell.x*.5,0,cell.y*.5)
			if not game.nav.is_in_boundsv(cell) or game.nav.is_point_solid(cell): continue
			if game.world.layout.at(place).id=="holding": continue
			var gap=Vector2(place.x-target.x,place.z-target.z).length()
			if gap<.75 or gap>2.65 or not free_at(place): continue
			face_at(place,target)
			if not game._near(p,id,3.) or p.aim_target()!=id: continue
			if not game.nav.get_id_path(origin,cell).is_empty(): return true
	return false

func rays(door,opened: bool) -> bool:
	for step in [-.40,-.18,0.,.18,.40]:
		var a=door.root.to_global(Vector3(.8,1.25,door.opening_width*step))
		var b=door.root.to_global(Vector3(-.8,1.25,door.opening_width*step))
		if game.clear_line(a,b)!=opened: return false
	return true

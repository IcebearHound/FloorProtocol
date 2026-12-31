extends "res://dev/qa_clinic_windows.gd"
## --script res://dev/qa_clinic_handover.gd -- --development --five-day-dev
## FLOOR_PROTOCOL_QA_DIR, isolated user dir. Optional --ward-checkpoint
## uses only the supplied continuous FILE + RESUME, without an event jump.
const Post=Desk.Handover
const Visit=preload("res://scripts/campaign/visit_line.gd")
const ENTRY=Vector3(-.86,.04,.54)
const NEAR=Vector3(-.73,.04,2.21)
const FACE=Vector3(.216,1.52,3.88)
var room: Node3D
var work
var restored=""

func run():
	if "--ward-checkpoint" not in OS.get_cmdline_user_args():
		await super.run()
		return
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	restored=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESUME")
	var source=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	if dir.is_empty() or source.is_empty() or restored not in ["D1-01","D1-04","D2-02","D3-01","D3-02"]:
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	root.unfocusable=true
	game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"
	game.qa_settings_path="user://qa-ward.cfg"
	root.add_child(game)
	await process_frame
	await process_frame
	c=game.campaign
	for probe in [rail,floor_test]:
		probe.game=game
		probe.output_dir=dir
		root.add_child(probe)
	game.reconnect_token="qa-five-day-continuous-v6".sha256_text()
	game.display_name="流程验收"
	c.model.save_path="user://qa-ward-"+str(OS.get_process_id())+".json"
	if not check(DirAccess.copy_absolute(source,ProjectSettings.globalize_path(c.model.save_path))==OK,"copy checkpoint to isolated slot"):
		game.request_quit()
		return
	await game.campaign_loading.begin(true)
	await physics_frame
	await physics_frame
	await physics_frame
	game.pointer=TestPointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	game.pointer.engaged=true
	p=game.local_player
	if check(c.active and is_instance_valid(p) and c.public.five_day.event==restored,"restored exact checkpoint "+restored):
		await drill()
	game.request_quit()

func stand(at: Vector3,look: Vector3,deck: Node3D):
	p.velocity=Vector3.ZERO
	p.global_position=deck.to_global(at)
	await create_timer(.19).timeout
	var d=deck.to_global(look)-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await create_timer(.39).timeout
	check(p.camera.current and p.global_position.distance_to(deck.to_global(at))<.32,"real floor "+str(at))

func shift_to(key: String):
	# In the isolated drill use actual event clocks, visuals and world setup.
	# Do not edit a public view, force a roster or turn a lamp on for a shot.
	c.State.FiveDay.enter(c.model,key)
	c.five_day.initialize_event()
	c.public=c.model.public_view()
	c.update_stage()
	c.civic_view.update(c)
	await create_timer(.61).timeout
	check(c.public.five_day.event==key and Desk.Clock.minutes(c.public)==int(c.State.FiveDay.catalog()[key].minute),"event time "+key)

func survey(tag: String):
	await vista(tag+"-nurse-station",Life.WARD,Vector3(-.86,1.58,.54),Vector3(0,1.375,3.39))
	await vista(tag+"-beds-13-15",Life.WARD,Vector3(8.56,1.61,5.74),Vector3(8.68,1.,2.49))

func support():
	var reader=hand_reader(work,["left","right"],"_foot")
	for side in ["left","right"]:
		var ankle=work.joint(side+"_foot").origin
		var heel=INF
		var toe=INF
		for v in reader.palm_points(side,work.global_basis):
			var point: Vector3=ankle+v
			if v.z<.04: heel=minf(heel,point.y)
			if v.z>.098: toe=minf(toe,point.y)
		samples[side+"_sole"]=[heel,toe]
		check(minf(heel,toe)>=-.002 and maxf(heel,toe)<.009,"heel and toe on clinic floor "+side)
	reader.free()
	var body=hand_reader(work,["left","right"],"_thigh")
	for side in ["left","right"]:
		var hip=work.joint(side+"_thigh").origin
		var gap=INF
		for v in body.palm_points(side,work.global_basis):
			var point: Vector3=hip+v
			# Inside edge of the low worktop. The front panel farther under
			# the top is clear of the toes, and the chair begins at z=4.116.
			if point.y>.74 and point.y<.825: gap=minf(gap,.168-point.z)
			if point.y<.51: gap=minf(gap,point.z+.146)
		samples[side+"_clearance"]=gap
		check(is_finite(gap) and gap>0.,"trousers clear of chair and desk "+side)
	body.free()

func inspect_pose(tag: String):
	await capture(tag)
	var page=work.slip.transform
	var head=work.joint("head")
	var row={"time":work.elapsed,"head":head,"page":page,"attention":work.following}
	check_pinch(work,row,tag)
	samples[tag]=row
	check((page.affine_inverse()*head.origin).z<0. and page.origin.y+page.basis.y.y*.121<head.origin.y-.071,"copy faces reader below chin "+tag)
	return head.basis.orthonormalized().get_rotation_quaternion()

func morning(tag: String):
	await stand(ENTRY,FACE,room)
	if not check(work.scheduled and work.staffed and is_instance_valid(work.actor) and work.is_processing(),"morning shift "+tag): return
	check(work.actor.appearance==Post.SKIN and not work.actor.is_in_group("dialogue_actors") and not work.actor.is_processing(),"independent double, no speaker or automatic motion")
	var indices=0
	for part in work.actor.find_children("*","MeshInstance3D",true,false):
		for surface in part.mesh.get_surface_count(): indices+=part.mesh.surface_get_array_index_len(surface)
	samples["actor_indices"]=indices
	check(indices>0 and indices<=75000*3,"single existing costume within 75k triangles")
	check(work.find_children("*","CollisionObject3D",true,false).is_empty() and work.find_children("*","Light3D",true,false).is_empty(),"no new blockers, triggers or real-time lamps")
	check(work.cloth and work.cloth.is_visible_in_tree() and work.cloth.mesh.get_faces().size()==516,"13 checked throw: 112 linen triangles and 60 for the bound edge")
	check(game.clear_line(p.camera.global_position,Desk.Speaker.eye(work.actor),1),"gallery sightline")
	check(c.targets[Desk.FRONT].collision_layer&4 and c.targets[Desk.FEE].collision_layer&4,"reception still open")
	support()
	var heat=c.handbook.phone.camera_app.thermal_scene
	var id=work.actor.detailed_face.get_instance_id()
	if heat.prepared:
		var row=heat.entries.get(id,{})
		check(row.get("temperature",0.)==34. and row.dynamic and is_instance_valid(row.proxy) and row.proxy.mesh==work.actor.detailed_face.mesh,"warm live mesh")
	var low=await inspect_pose("reading")
	await survey(tag)
	await stand(NEAR,FACE,room)
	var limit=Time.get_ticks_msec()+5500
	while work.following<.97 and Time.get_ticks_msec()<limit: await process_frame
	check(work.following>.95,"acknowledge approaching player")
	var high=await inspect_pose("glance")
	check(low.angle_to(high)>.35 and samples.reading.page.origin.y-samples.glance.page.origin.y>.046,"eyes up, register down")
	limit=Time.get_ticks_msec()+7500
	while work.following>.01 and Time.get_ticks_msec()<limit: await process_frame
	check(work.following<.02,"return to duty while player stays")
	await inspect_pose("return")
	await vista("carbon-face",Life.WARD,Vector3(.836,1.669,4.075),Vector3(.216,1.302,3.602),38.)
	await vista("carbon-back",Life.WARD,Vector3(-.118,1.493,2.959),Vector3(.216,1.315,3.665),42.)
	await vista("standing",Life.WARD,Vector3(.891,.341,3.98),Vector3(.216,.16,3.962),65.)
	await vista("wrap-13",Life.WARD,Vector3(7.695,1.531,4.518),Vector3(7.323,1.025,3.721),56.)
	await stand(Vector3(-5.93,.04,-3.49),Vector3(-5.91,1.28,-6.13),c.map.get_node(Life.LABS))
	check(not work.is_processing() and not is_instance_valid(work.actor) and not is_instance_valid(work.slip) and (not work.cloth or not work.cloth.visible),"leave deck releases rig, page and shoe contact")
	check(not heat.entries.has(id),"released heat proxy")
	await stand(ENTRY,FACE,room)
	check(is_instance_valid(work.actor) and work.is_processing() and work.actor.detailed_face.get_instance_id()!=id,"return to one live clerk")

func quiet(tag: String):
	await stand(ENTRY,FACE,room)
	check(not work.scheduled and not work.staffed and not work.day_bay and not work.is_processing() and work.timer.is_stopped(),"off duty "+tag)
	check(not is_instance_valid(work.actor) and not is_instance_valid(work.slip) and (not work.cloth or not work.cloth.visible),"no clerk, loose carbon or wrap "+tag)
	check(room.get_node("Station").visible and room.get_node("Bedside").visible,"clipped ledger and lunch stack remain "+tag)
	await survey(tag)

func telephone():
	check(Desk.outpatient(c.public) and c.public.five_day.world.has("clinic"),"D3 transfer while counter hours continue")
	var panel=c.targets[Visit.KEY]
	var phone=c.five_day.clinic.intercom
	var target=room.to_local(panel.global_position)
	check(target.distance_to(Vector3(-4.841,1.017,1.716))<.01,"unchanged third floor phone")
	await stand(Vector3(-3.691,.04,1.716),target,room)
	await capture("transfer-phone")
	for i in 3:
		var cap=phone.to_global(phone.KEYS[i])
		var pixel=p.camera.unproject_position(cap)
		check(p.camera.is_position_in_frustum(cap) and game.clear_line(p.camera.global_position,cap,1) and phone.pick(p.camera,pixel)==i,"phone key remains in reach "+str(i))
	await vista("transfer-red-chair",Life.WARD,Vector3(-2.12,1.57,1.93),Vector3(-4.84,1.36,2.13))

func changeovers():
	# Closing in view: finish the thought, clear the desk only on a turn.
	await shift_to("D1-04")
	check(not Desk.outpatient(c.public) and not work.scheduled and work.staffed and work.leaving>.09 and is_instance_valid(work.actor),"no cut on the visible clerk")
	await capture("close-in-view")
	await stand(ENTRY,Vector3(0,1.56,-3.),room)
	await quiet("close")
	# Likewise do not conjure a new shift in a watched alcove.
	await stand(ENTRY,FACE,room)
	check(work.watch.is_on_screen(),"empty post in view before reopening")
	await shift_to("D2-02")
	check(work.scheduled and not work.staffed and not is_instance_valid(work.actor),"opening waits for cut")
	await stand(ENTRY,Vector3(0,1.56,-3.),room)
	await stand(ENTRY,FACE,room)
	check(work.scheduled and is_instance_valid(work.actor) and work.cloth and work.cloth.visible,"second day morning returns")
	await survey("d2")
	# A family member's wrap has its own sightline, independent of the desk.
	await stand(Vector3(8.01,.04,5.697),Vector3(7.326,1.04,3.726),room)
	await shift_to("D3-01")
	check(not work.scheduled and work.bay.is_on_screen() and work.cloth and work.cloth.visible,"no cut on watched wrap")
	await capture("wrap-in-view")
	await stand(ENTRY,Vector3(0,1.56,-3.),room)
	await quiet("collection")
	await shift_to("D3-02")
	await quiet("transfer")
	await telephone()

func drill():
	room=c.map.get_node(Life.WARD)
	work=room.get_node_or_null(Post.POST)
	if check(DisplayServer.get_name()!="headless" and is_instance_valid(work),"rendered B01 handover"):
		var event=c.public.five_day.event
		var wallet=c.social.cents()
		var bag=c.campaign_inventory.contents().duplicate(true)
		if event in ["D1-01","D2-02"]:
			await morning(event)
		else:
			await quiet(event)
			if event=="D3-02": await telephone()
		check(wallet==c.social.cents() and bag==c.campaign_inventory.contents(),"no sale or issue")
		if restored.is_empty(): await changeovers()
	var report={"shots":shots,"work":samples,"checks":floor_test.checks,"failed":floor_test.failed,
		"source":"isolated morning + event transitions" if restored.is_empty() else "continuous checkpoint "+restored}
	FileAccess.open(dir.path_join("clinic-handover.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_HANDOVER_OK shots=",shots.size())
	else: print("CLINIC_HANDOVER_FAILED ",floor_test.failed)

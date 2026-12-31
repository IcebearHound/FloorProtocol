extends "res://dev/qa_clinic_gallery.gd"
## Compare the same daylight, transfer and shutter views in an isolated game.
## --script res://dev/qa_clinic_finish.gd -- --development --five-day-dev
const Fit=preload("res://scripts/campaign/clinic_fit.gd")
const RX_FEET=Vector3(8.38208,.04,7.15126)
var lighting={}

# Use the rendered triangles, not the opening used by the HUD. Exclude
# the floor queue marks and the unrelated furniture in these same batches.
func window_stock(key: String) -> PackedVector3Array:
	var points=PackedVector3Array()
	var x=c.targets[key].position.x
	if key==Desk.RX:
		var lobby=c.map.get_node(Life.LOBBY)
		for batch in ["RxIssue","RxBench","Dispensary","outpatient_EnamelInk"]:
			var part=lobby.get_node(batch)
			var before=points.size()
			for v in part.mesh.get_faces():
				if batch=="outpatient_EnamelInk" and (absf(v.x-9.628)>.002 or v.y>.9): continue
				if batch=="Dispensary" and (absf(v.x-9.654)>.002 or v.y<2.1): continue
				points.append(part.to_global(v))
			check(part.is_visible_in_tree() and points.size()>before,"03 projected "+batch)
	else:
		var lab=key in [Desk.DRAW,Desk.LAB]
		var part=c.map.get_node(Life.LABS+"/Samples" if lab else Life.LOBBY+"/Reception")
		for v in part.mesh.get_faces():
			if absf(v.x-x)>.61: continue
			if lab:
				if v.z< -6.45 or v.z> -5.90 or v.y<.904: continue
			elif v.z<5.29 or v.z>6. or v.y<1.045: continue
			points.append(part.to_global(v))
		check(part.is_visible_in_tree() and not points.is_empty(),"projected worktop and numbered fascia "+key)
	return points

func window_prompt(key: String):
	const Chip=preload("res://scripts/field_prompt.gd")
	var strip=c.icon_hints
	var screen=strip.get_parent()
	var lanes=c.field_calm.lanes
	var count=2 if key==Desk.RX else 1
	if not check(strip.is_visible_in_tree() and strip.get_child_count()==count and c.aim_key==key,"live window controls "+key): return
	var ink=Rect2()
	for i in count:
		var chip=strip.get_child(i)
		var rect=lanes.bounds(screen,chip)
		var verb=chip is Chip and chip.binding==("E" if i==0 else "Q") and rect.has_area()
		check(verb and (chip.text.begins_with("%02d 窗"%(WINDOWS.find(key)+1)) if i==0 else chip.text=="咨询药师"),"numbered E and original pharmacy Q "+key+" "+str(i))
		ink=rect if i==0 else ink.merge(rect)
	var clear=not lanes.occupied(screen,false,true).any(func(area): return ink.intersects(area))
	check(clear and Rect2(Vector2.ZERO,screen.size).encloses(ink) and ink.end.y<=screen.size.y*.9,"reachable row off the other HUD lanes "+key)
	var avatar=c.actions.DialogueActor.for_station(c,key,false)
	var work=avatar.get_node_or_null("ClinicDeskWork") if is_instance_valid(avatar) else null
	if not check(is_instance_valid(work) and work.last_clock>=0.,"working clinic staff "+key): return
	var points=window_stock(key)
	var reader=hand_reader(work,["left","right"])
	for side in ["left","right"]:
		var wrist=work.pose(work.bones[side+"_hand"]).origin
		for offset in reader.palm_points(side,Basis.IDENTITY): points.append(wrist+offset)
	reader.free()
	points.append(c.actions.DialogueActor.eye(avatar)-Vector3.UP*.14)
	if key in [Desk.FRONT,Desk.RX,Desk.LAB] and check(is_instance_valid(work.slip) and work.slip.is_visible_in_tree(),"paper in hand "+key):
		for v in work.slip.mesh.get_faces(): points.append(work.slip.to_global(v))
	var local=screen.get_global_transform_with_canvas().affine_inverse()
	var edge=-INF
	# The corners of the 03 enamel straddle the keys; its middle still counts.
	for point in points:
		var pixel=local*p.camera.unproject_position(point)
		edge=maxf(edge,pixel.y)
	print("CLINIC_ROW ",key," viewport=",screen.size," row=",ink," work_edge=",edge)
	check(is_finite(edge) and ink.position.y>edge+6.,"row below actual hands, paperwork, stock and signage "+key)
	var start=work.work_time
	await create_timer(.18).timeout
	await RenderingServer.frame_post_draw
	check(work.work_time>start and strip.is_visible_in_tree() and strip.ink_rect().get_center().distance_to(ink.get_center())<2.,"working hands leave the key row still "+key)

func capture(label: String):
	await super.capture(label)
	if label.begins_with("at-hospital_") or label.begins_with("near-hospital_"):
		await window_prompt(label.get_slice("-",1))
	elif label=="nurse-station":
		check(c.aim_key not in WINDOWS and " 窗 · " not in c.prompt.text,"leaving the counter retires its controls")

func reflectors(room: Node3D,deck: int):
	var level=Fit.FLOORS[deck]
	var rows: Array=Fit.SURVEY.get_meta(level+"_lights")
	var pools=[]
	var tilted=[]
	for i in rows.size():
		var lamp=room.get_node_or_null("Ballast"+str(i)) as SpotLight3D
		var row=rows[i]
		if not (lamp and lamp.position.is_equal_approx(row[0]) and lamp.light_color.is_equal_approx(Color(row[3]))
			and is_equal_approx(lamp.spot_range,row[1]) and not lamp.shadow_enabled): continue
		var axis=-lamp.basis.z
		if axis.y>-.99: tilted.append(i)
		# The district controller scales the same ballasts by time of day.
		pools.append({"id":i,"tint":row[3],"energy":lamp.light_energy,"visible":lamp.is_visible_in_tree()})
	lighting[level]={"pools":pools,"tilted":tilted}
	check(pools.size()==rows.size() and rows.size()==[14,19,19][deck],"surveyed unshadowed lights "+level)
	check(tilted==[[11],[9],[]][deck],"counter reflectors "+level)

func landing(lobby: Node3D,key: String,feet: Vector3):
	p.velocity=Vector3.ZERO
	await aim_at(lobby.to_global(feet),key)
	check(p.camera.current and absf(p.camera.fov-game.walking_fov)<.15 and p.global_position.distance_to(lobby.to_global(feet))<.15,"walking lens "+key)
	check(c.aim()==key and c.Reach.accessible(p,c.targets[key]),"service ray "+key)
	await capture("at-"+key)

func pharmacy_light(lobby: Node3D,factor: float):
	var lamp=lobby.get_node("Ballast13") as SpotLight3D
	var event=c.public.five_day.event
	lighting[event]={"rx_energy":lamp.light_energy,"issue":lobby.get_node("RxIssue").visible}
	check(lamp.is_visible_in_tree() and is_equal_approx(lamp.light_energy,Fit.SURVEY.get_meta("outpatient_lights")[13][2]*factor),"03 district light "+event)

func shift_to(key: String):
	c.State.FiveDay.enter(c.model,key)
	if key=="D3-02": c.five_day.initialize_event()
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	await create_timer(.61).timeout
	check(c.public.five_day.event==key and Desk.Clock.minutes(c.public)==int(c.State.FiveDay.catalog()[key].minute),"event clock "+key)

func drill():
	if not check(DisplayServer.get_name()!="headless" and Desk.outpatient(c.public),"rendered morning"): return
	var lobby=c.map.get_node(Life.LOBBY)
	var labs=c.map.get_node(Life.LABS)
	var ward=c.map.get_node(Life.WARD)
	await on_route("green-end",lobby,Vector3(-3.549,.04,7.856),Vector3(-6.94,1.,6.23))
	reflectors(lobby,0)
	await vista("open-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await landing(lobby,Desk.FRONT,Vector3(-7.410,.04,6.954))
	await near_window(Desk.FEE)
	await on_route("blue-start",lobby,Vector3(1.202,.04,7.845),Vector3(6.,.58,7.48))
	await vista("03-open",Life.LOBBY,Vector3(6.82,1.58,7.88),Vector3(10.,1.43,7.15),49.)
	await landing(lobby,Desk.RX,RX_FEET)
	pharmacy_light(lobby,.8)
	await on_route("205-door",labs,Vector3(-4.31,.04,-3.85),Vector3(-6.51,1.29,-5.84))
	reflectors(labs,1)
	await vista("04-05-open",Life.LABS,Vector3(-5.9,1.57,-3.31),Vector3(-5.93,1.26,-6.13))
	await near_window(Desk.DRAW)
	await near_window(Desk.LAB)
	await on_route("nurse-station",ward,Vector3(-.86,.04,.54),Vector3(0,1.375,3.39))
	reflectors(ward,2)
	await vista("beds-13-15",Life.WARD,Vector3(8.56,1.61,5.74),Vector3(8.68,1.,2.49))

	var saved=c.model.data.duplicate(true)
	await shift_to("D1-04")
	check(lobby.get_node("ClosedFee").visible and labs.get_node("ClosedDraw").visible
		and labs.get_node("ClosedLab").visible and not lobby.get_node("ClosedRx").visible,"late pharmacy only, 01 on duty")
	await on_route("04-05-paused",labs,Vector3(-5.9,.04,-3.31),Vector3(-5.93,1.26,-6.13))
	await on_route("02-paused",lobby,Vector3(-6.92,.04,8.22),Vector3(-6.94,1.47,5.87))
	await shift_to("D3-02")
	check(Desk.outpatient(c.public) and c.public.five_day.world.has("clinic"),"transfer during counter hours")
	await vista("transfer-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await shift_to("D5-01")
	p.velocity=Vector3.ZERO
	await aim_at(lobby.to_global(RX_FEET),Desk.RX)
	pharmacy_light(lobby,.15)
	check(lobby.get_node("ClosedRx").visible and not lobby.get_node("RxIssue").visible,"pharmacy shutter and clear tray")
	check(c.aim()!=Desk.RX and not c.icon_hints.is_visible_in_tree(),"no pickup or consultation on the pharmacy shutter")
	await vista("03-closed",Life.LOBBY,Vector3(6.82,1.58,7.88),Vector3(10.,1.43,7.15),49.)
	c.model.data=saved
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	var report={"shots":shots,"lighting":lighting,"checks":floor_test.checks,"failed":floor_test.failed}
	FileAccess.open(dir.path_join("clinic-finish.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_FINISH_OK shots=",shots.size())
	else: print("CLINIC_FINISH_FAILED ",floor_test.failed)

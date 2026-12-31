extends "res://dev/qa_five_day_continuous.gd"
## Resume the actual bridge landing. No station flags, movement, custody
## or train state is injected into this test.
var turn=0
var plate_checked=false

func route():
	var e=c.five_day.evacuation
	var t=e.transfer
	if not check(c.public.five_day.event in ["E-01","E-02"] and is_instance_valid(t.train_tag),"moving doorway has a physical plate"): return
	var leaves=e.train_doors.filter(func(leaf): return leaf.boarding)
	if not check(leaves.size()==2 and leaves[0].side!=leaves[1].side,"boarding doors slide apart, not on top of each other"): return
	var span=[]
	for leaf in leaves:
		var b: AABB=leaf.node.global_transform*leaf.node.mesh.get_aabb()
		span.append(b.end.x if leaf.side<0 else b.position.x)
	if not check(absf(span[0]-span[1])<.003 and absf(span[0]-e.train_frame.position.x-c.ORIGIN.x-e.entry.x)<.003,"closed sliding leaves actually meet over the boarding barrier"): return
	if not e.Space.active(c):
		if not printed_guides(): return
		var panels=c.five_day.false_platform.architecture.screens
		var stop=c.five_day.approach("train_door")
		if not check(panels.gap==0. and panels.stop.collision_layer==1 and stop.z>panels.stop.global_position.z+.7,"stand in the public lane to read through locked screen doors"): return
		if not check(e.state().destination=="SAFE-07" and points_to_express(panels,false),"the direct evacuation service replaces the ordinary destination before verification"): return
		if not check(panels.legend.text=="%s车厢 · 核验中"%e.state().sources.plate.carriage,"07 identifies a door; the status strip identifies the actual carriage"): return
		var body: AABB=e.train_source.global_transform*e.train_source.mesh.get_aabb()
		if not check(absf(body.get_center().x+e.train_frame.position.x-span[0])<.003 and absf(e.threshold.position.x-e.entry.x)<.003,"the closed pair covers the native opening, not an offset cut through a jamb"): return
	if not check(t.badge.text==e.state().sources.staff.credential and t.section.text==e.state().sources.entrance.section,"yellow line stand belongs to this save"): return
	await capture_endpoint("arrival")
	await dawn_evacuation_route()

func points_to_express(panels,departed: bool) -> bool:
	const Ink=preload("res://scripts/campaign/station_waybar.gd")
	var display=panels.displays
	var service=Ink.DEPARTED if departed else Ink.EXPRESS
	if display.service!=service or panels.spill.visible==departed: return false
	for row in [[display.destination,Ink.SIGNALS,Ink.ROUTES[service]],
			[display.to_right,Ink.PILLAR,Ink.CLOSED if departed else Ink.RIGHT_ARROW],
			[display.to_left,Ink.PILLAR,Ink.CLOSED if departed else Ink.LEFT_ARROW]]:
		var blind=row[0]
		var start=row[2].position/Vector2(row[1].get_size())
		if blind.albedo_texture!=row[1] or not Vector2(blind.uv1_offset.x,blind.uv1_offset.y).is_equal_approx(start): return false
	return true

func printed_guides() -> bool:
	const Prints=preload("res://scripts/campaign/station_signs.gd")
	const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
	var fascia=c.map.get_node("Underground/MetroLayoutStudy/StationSignPanel").get_active_material(0)
	if not check(fascia.albedo_color.is_equal_approx(Wayfinding.METRO) and fascia.emission.is_equal_approx(Wayfinding.METRO),"north entrance enamel and backing light match after street dressing"): return false
	var present={}
	for panel in c.map.find_children("*","MeshInstance3D",true,false):
		if not panel.has_meta("station_print") or not panel.is_visible_in_tree(): continue
		var key=panel.get_meta("station_print")
		var mat=panel.get_active_material(0)
		if not Prints.PRINTS.has(key) or not mat is StandardMaterial3D: return check(false,"unknown station print "+str(key))
		var source=Prints.PRINTS[key][0]
		if mat.albedo_texture!=source or mat.emission_texture!=source or mat.no_depth_test:
			return check(false,"the lamp illuminates its own printed lens: "+str(key))
		present[key]=true
	# The false queue and the inside-boarding lightbox are both dark
	# on arrival. Their own route checks inspect them when they turn on.
	for key in Prints.PRINTS:
		if present.has(key)!=(key not in [Prints.CHECK_IN,Prints.TOOLBOX]):
			return check(false,"incorrect arrival visibility for station print "+str(key))
	return check(true,"station print set fitted from street to train, including both faces of the north entrance")

func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	if label=="actual original carriage entry" and not c.five_day.evacuation.Space.active(c):
		var panels=c.five_day.false_platform.architecture.screens
		var clear=panels.right.position.x-panels.left.position.x
		if not check(panels.stop.collision_layer==0 and clear>1.85 and panels.gap==c.five_day.evacuation.door_open,"only the verified pair opens with the car before walking aboard"): return false
		if not check(points_to_express(panels,false),"boarding signal stays local to the door, destination stays on the header"): return false
		if not check(panels.legend.text.ends_with("请登车") and panels.spill.light_color.is_equal_approx(Color("80ffcc")),"green light and invitation after release"): return false
		var pad=c.five_day.evacuation.threshold
		if not check(pad.visible and pad.get_child(0).collision_layer==1 and absf(pad.position.z-c.five_day.evacuation.entry.z-.05)<.001,"anti-slip tread spans the physical gap through boarding"): return false
	if label=="original station walkway and public stair":
		turn+=1
		if turn in [2,6,9,10]:
			var delta=to-p.position
			p.yaw=atan2(-delta.x,-delta.z); p.pitch=0.; await step(6)
			await capture_endpoint("turn-"+str(turn))
	return await super.walk_line(label,to,sprint,precision)

# --drop-card follows the same station route, but leaves the real card on
# the platform. E at the nurse must find it without handing over a copy.
func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id=="medical" and c.public.five_day.event=="E-02" and "--drop-card" in OS.get_cmdline_user_args():
		if not await walk_target("station_medic","five_evac_medic",point("station_medic")): return false
		if not await recover_record(): return false
		move_to_station=false
	if not await super.physical(task_id,move_to_station): return false
	if task_id=="medical" and c.public.five_day.event=="E-02" and c.five_day.evacuation.route.carrying(c.public,p.peer_id):
		if not check(p.inventory.equipped=="evac_toolbox" and not p.inventory.available("medical_record",p),"nurse keeps the only original and the carrier draws the case before opening the map"): return false
	return true

func recover_record() -> bool:
	const Items=preload("res://scripts/campaign/physical_items.gd")
	var nurse=c.targets.five_evac_medic
	var desk=c.five_day.evacuation.transfer
	var item=desk.document("medical")
	await aim(nurse)
	p.yaw+=PI; p.pitch=-.55
	await step(40)
	game.ground.send("ground_bag",item)
	await step(40)
	var drop=Items.loose(c.public,p.peer_id,item,p.global_position)
	if not check(not drop.is_empty() and not p.inventory.available(item,p),"card is on the platform, not in the bag"): return false
	await aim(nurse)
	if not check(c.aim()=="five_evac_medic" and desk.hint(c.aim()).contains("查找掉落的伤情卡"),"nurse offers to locate a real dropped card in solo play"): return false
	if not check(c.handbook.navigation_destination().get("recover","")==drop.id,"the default route already leads to the dropped original"): return false
	key(KEY_E); key(KEY_E,false); await step(4)
	var nav=c.handbook.navigation_destination()
	if not check(nav.get("recover","")==drop.id and nav.goal.is_equal_approx(drop.at) and not c.public.five_day.done.has("medical"),"E marks this original without clearing roll call"): return false
	var delta=drop.at+Vector3.UP*.09-p.camera.global_position
	p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	await step(6)
	if not check(game.ground.target(p)==drop.id,"aim at the marked card"): return false
	key(KEY_E); key(KEY_E,false); await step(40)
	nav=c.handbook.navigation_destination()
	return check(p.inventory.amount(item,p)==1 and not nav.has("recover") and nav.get("key","")=="five_evac_medic","pick up one card and return to the same nurse")

func reclaim_evacuation_case() -> bool:
	var e=c.five_day.evacuation
	if e.route.carrying(c.public,1):
		if not check(p.inventory.equipped=="evac_toolbox" and not c.panel.visible,"closing the station map restores the original case without opening the bag"): return false
	return await super.reclaim_evacuation_case()

func aim(target: Node3D):
	if c.public.stage!="home":
		await super.aim(target)
		return
	var e=c.five_day.evacuation
	if target==c.targets.five_evac_train and not plate_checked and not c.public.five_day.done.has("train"):
		plate_checked=true
		p.pitch=-1.32; await step(198)
		if not check(not e.state().observed_train and not e.aboard(p),"a floor stare cannot board the carriage"): return
		await super.aim(target)
		if not check(c.aim()=="five_evac_train" and e.transfer.carriage.text==e.state().sources.plate.car,"the berth remains targetable while its numbered leaf moves"): return
		await step(198)
		if not check(not e.state().observed_train and e.state().junction.people.is_empty(),"waiting on the platform never commits a passenger"): return
	await super.aim(target)
	if target==c.targets.five_evac_train: await capture_endpoint("number")
	if target==c.targets.five_evac_phone and e.Call.phase(c.public.five_day,c.public.total_time)=="incoming":
		check(e.route.phantom.is_visible_in_tree() and e.route.phantom.position.distance_to(e.transfer.desk)<3.,"the unlisted caller is actually beside the ringing handset")
		await capture_endpoint("caller")

# Inspect the overlay when the card changes hands, not after a subclass
# has spent the next 25 seconds looking at the passenger instead.
func train_ride_assertions(with_card: bool=false) -> bool:
	if not await super.train_ride_assertions(with_card): return false
	if not with_card: return true
	var e=c.five_day.evacuation
	if not e.Space.active(c):
		var panels=c.five_day.false_platform.architecture.screens
		var berth=panels.stop.global_position.x-c.ORIGIN.x
		if not check(panels.gap==0. and panels.stop.collision_layer==1 and absf(berth-e.entry.x)<.003 and e.train_frame.position.x>0.,"07 reseals at the platform as the actual train leaves"): return false
		if not check(points_to_express(panels,true) and panels.legend.text=="已发车","the fixed display reports departure once the carriage has moved"): return false
		if not check(not e.threshold.visible and e.threshold.get_child(0).collision_layer==0 and e.threshold.position.z>e.entry.z+.8,"gap filler clear of moving train"): return false
	var ride=e.ride
	if not check(ride.cradle and ride.cradle.patient_arm.is_visible_in_tree() and ride.cradle.dressing.is_visible_in_tree(),"the seated patient receives the page on their bandaged arm"): return false
	var box=c.actions.textbox
	var first=INF
	var half=ride.medical_card.SIZE*.5
	for x in [-half.x,half.x]:
		for z in [-half.y,half.y]:
			first=minf(first,p.camera.unproject_position(ride.card.to_global(Vector3(x,0,z))).y)
	if not check(box.is_visible_in_tree() and box.get_global_rect().end.y<first,"live train caption clears every corner of the original medical record"): return false
	var keys=c.icon_hints
	var ink: Rect2=keys.get_parent().get_global_transform_with_canvas()*keys.ink_rect()
	return check(keys.is_visible_in_tree() and keys.source.text.contains("起身") and ink.end.y<first and ink.position.y>box.get_global_rect().end.y,"seat key stays visible between the announcement and the illustrated card")

func capture_endpoint(tag: String="endpoint"):
	var e=c.five_day.evacuation
	if tag.begins_with("station-actual-platform-leg-") and absf(p.global_position.x-c.ORIGIN.x-e.entry.x)<=.65:
		# At the platform turn, look down the last stretch of guide strip.
		var delta=e.entry+c.ORIGIN-p.global_position
		p.yaw=atan2(-delta.x,-delta.z); p.pitch=-.25
		await step(6)
	if tag.begins_with("station-held-"):
		var key=tag.trim_prefix("station-held-")
		await step(35)
		var arm=p.arm_motion
		var page=arm.item_models.get(key)
		check(p.held_arms.is_visible_in_tree() and arm.overlay.visible and is_instance_valid(page) and page.is_visible_in_tree() and arm.grip_error<.003,"an original sleeve holds the sheet at the final wrist: "+key)
		if key=="blueprint" and is_instance_valid(page):
			check(page.get_node("SegmentMark").text==c.public.five_day.codes.section and c.public.five_day.items.plate_rubbing,"printed segment is the one physically rubbed in this run")
	if tag.begins_with("checkpoint-") or tag.begins_with("station-held-"):
		var lamps=e.transfer.lamps
		var lit=lamps.keys().filter(func(key): return lamps[key].emission_energy_multiplier>0.)
		var target=c.handbook.destination()
		var expected=[target] if lamps.has(target) else []
		check(lamps.size()==4 and lit==expected and e.transfer.desk_light.visible!=expected.is_empty(),"one pool of light follows the current counter target: "+tag)
	await super.capture_endpoint(tag)
	if tag=="train-card-returned":
		# Looking away lets the uninvited passenger enter the aisle.
		for i in 900:
			if not e.ride.active(c.public) or c.public.five_day.world.evacuation.ride_seconds>=15.: break
			await step()
		if e.ride.active(c.public): await super.capture_endpoint("one-too-many")

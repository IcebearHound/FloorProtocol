extends "res://dev/qa_five_day_continuous.gd"
## Start from a normal D1-02 save, before reading the SMS. Exercise both
## real counter targets and a dropped handoff using the original input path.
var collect_at_box=false
var pickup_directions=""
var pickup_slip=""
var saw_collection=false
var parcel_only="--parcel-only" in OS.get_cmdline_user_args()

# Resume and stop at D1-02. Use the same phone, counter, lift, drop and
# recovery as the continuous route, then let its ordinary save checks run.
func route():
	if not parcel_only:
		await super.route()
		return
	if not check(qa_timing=="realtime" and DisplayServer.get_name()!="headless" and not OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").is_empty(),"rendered parcel handoff at real speed"): return
	if not check(current_endpoint()=="D1-02" and not c.public.five_day.done.has("sms") and p.inventory.equipped=="phone","real checkpoint before collection with phone in hand"): return
	if not await phone("sms"): return
	var original=game.subtitle_size
	var dark=game.dark_subtitles
	if "--large-captions" in OS.get_cmdline_user_args():
		game.subtitle_size=2; game.dark_subtitles=true
	var taken=await physical("parcel")
	game.subtitle_size=original; game.dark_subtitles=dark
	if taken: check(p.inventory.equipped=="parcel" and c.five_day.carrying(c.public,p.peer_id),"restored hands after the dropped parcel")

func directions_retired() -> bool:
	var row=c.field_calm.lanes.feedback
	return c.notice.text!=pickup_directions and (not row.is_visible_in_tree() or row.signature!=pickup_directions)

# Observe the existing exposures without adding a stop to the handoff.
func capture_endpoint(tag: String="endpoint"):
	if DisplayServer.get_name()!="headless" and tag in ["dispatch-consult","dispatch-directions","desk","stub","dropped"]:
		RenderingServer.frame_post_draw.connect(check_parcel_prompt.bind(tag),CONNECT_ONE_SHOT)
	if parcel_only and tag in ["hand-parcel","grip"]:
		RenderingServer.frame_post_draw.connect(check_held_caption.bind(tag),CONNECT_ONE_SHOT)
	await super.capture_endpoint(tag)

func check_held_caption(tag: String):
	var line=c.actions.textbox
	var screen=line.get_parent()
	var lanes=c.field_calm.lanes
	var band=lanes.caption_bounds(screen)
	var spoken=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN["D1-02/parcel"][0]
	var width=maxf(line.body.get_content_width(),line.mast.size.x)
	check(line.is_visible_in_tree() and line.walking and line.speaker.text==spoken[0] and line.body.get_parsed_text()==spoken[1] and line.hints.is_visible_in_tree(),"original courier line, name and skip control: "+tag)
	check(line.body.get_theme_font_size("normal_font_size")==25+5*game.subtitle_size and line.dark_backing==game.dark_subtitles and line.body.get_content_height()<=line.body.size.y+2,"complete caption at selected size: "+tag)
	check(Rect2(Vector2.ZERO,screen.size).encloses(band) and band.size.x>=width and band.size.x<=width+58. and absf(line.body.get_global_rect().get_center().x-band.get_center().x)<2.,"compact backing follows the actual row: "+tag)
	var phone=tag=="hand-parcel"
	var arms=p.arm_motion
	var face=arms.lock_slip.get_parent().get_node("HandsetOLED") if phone else c.five_day.parcel.get_node("AuntWaybill/Adhesive")
	var eye=arms.view_camera if phone else p.camera
	var area=Rect2()
	var half=face.mesh.size*.5
	for i in 4:
		var at=face.to_global(Vector3(-half.x if i%2==0 else half.x,-half.y if i<2 else half.y,0))
		var point=eye.unproject_position(at)/eye.get_viewport().get_visible_rect().size*screen.size
		area=Rect2(point,Vector2.ZERO) if i==0 else area.expand(point)
	print("PARCEL_BAND ",tag," screen=",screen.size," font=",line.letter_size," band=",band," print=",area)
	check(face.is_visible_in_tree() and area.has_area() and not area.grow(6.).intersects(band),"caption clears projected glass or 101 waybill: "+tag)
	# Also probe a full-width four-line footprint against this actual pose.
	# Never replace or complete the spoken line to do it.
	var height=band.size.y+3.*line.body.get_line_height(0)
	var wide=lanes.walking_band(screen,Rect2(0,line.field_baseline-height,line.size.x,height))
	check(Rect2(Vector2.ZERO,screen.size).encloses(wide) and not wide.intersects(area.grow(6.)) and wide.size==Vector2(line.size.x,height),"full four-line measure clears the same pose without resizing: "+tag)
	for row in [lanes.hints,lanes.feedback]:
		if row.is_visible_in_tree(): check(not row.ink_rect().intersects(band) and not row.ink_rect().intersects(area),"keys and feedback clear both caption and print: "+tag)
	if not phone:
		var footer=c.handbook.quickbar.get_meta("action_footer_cues",[])
		check(footer.any(func(row):return row.id==&"drop" and row.key=="G"),"drop key remains in the equipment bar")
		return
	check(c.item_intro.grip.docked and lanes.hints.is_visible_in_tree() and is_instance_valid(lanes.hints.pair),"combined E/T pickup remains visible")
	var unread=c.handbook.phone.juxin.unread_counts()
	var zhou=int(unread.get(c.five_day.phone_intro.CONTACT,0))
	var aunt=int(unread.get("npc:张阿姨 · 通讯录",0))
	var slip=arms.lock_slip
	print("PARCEL_UNREAD repair=",zhou," aunt=",aunt," locked=",slip.count)
	var note=slip.current==preload("res://scripts/campaign/lock_slip.gd").SMS
	check(aunt==0 and slip.clock.is_visible_in_tree() and slip.count==zhou and (not note or slip.text=="%d条短信"%zhou),"the lock note matches the other conversation, not the read aunt thread")

func check_parcel_prompt(tag: String):
	var row=c.field_calm.lanes.feedback
	match tag:
		"dispatch-consult","dispatch-directions":
			var directions=tag=="dispatch-directions"
			check(row.is_visible_in_tree() and row.signature==c.notice.text and not row.signature.is_empty(),"readable at the right counter: "+tag)
			check((c.notice_kind==c.actions.CounterCards.PICKUP_DIRECTIONS)==directions,"only the 左键 route can retire on arrival: "+tag)
		"desk","stub":
			var reader=c.map.get_node("Dispatch/Counter/Readout")
			check(c.aim_key=="parcel_desk" and "[ E ] 核对取件码" in c.prompt.text and directions_retired(),"code check replaces directions before acceptance: "+tag)
			check(not reader.text.is_empty() and reader.text==c.public.five_day.codes.parcel,"the actual SMS digits remain on the reader: "+tag)
			if c.notice_kind==c.actions.CounterCards.PICKUP_DIRECTIONS and c.notice_time>0.:
				pickup_slip=c.notice.text
				check(row.is_visible_in_tree() and row.signature==pickup_slip and reader.text in pickup_slip and "面单" in pickup_slip and "左边" not in pickup_slip,"live 左键 slip matches the reader without giving stale directions: "+tag)
		"dropped":
			check(c.aim_key=="five_cargo" and "[ E ] 捡起包裹" in c.prompt.text,"the unheld carton offers a ground pickup")
			if parcel_only:
				var screen=c.actions.textbox.get_parent()
				var lanes=c.field_calm.lanes
				var band=lanes.caption_bounds(screen)
				check(not lanes.held.has_area() and (not band.has_area() or absf(band.get_center().x-screen.size.x*.5)<1.),"dropping releases the carrying lane")

func watch_collection():
	if saw_collection or not c.public.five_day.done.has("parcel"): return
	saw_collection=true
	check(directions_retired(),"first confirmed pickup frame clears the shipping directions before raising the box")
	var row=c.field_calm.lanes.feedback
	check(c.notice_kind!=c.actions.CounterCards.PICKUP_DIRECTIONS and (pickup_slip.is_empty() or not row.is_visible_in_tree() or row.signature!=pickup_slip),"no verification slip over the departing carton")

func aim(target: Node3D):
	await super.aim(c.five_day.parcel if collect_at_box and target==c.targets.parcel_desk else target)

func read_aunt_sms() -> bool:
	if not await super.read_aunt_sms(): return false
	var inbox=c.services.notifications
	var sender="npc:张阿姨 · 通讯录"
	if not check(inbox.toast_sender!=sender or inbox.toast_fading,"reading a thread withdraws its own banner"):return false
	if not check(inbox.toast_sender!="fact:five_aunt_sms" and not inbox.pending.any(func(row):return row[4]=="fact:five_aunt_sms"),"no duplicate evidence toast above the SMS"):return false
	return check(not inbox.pending.any(func(row):return row[4]==sender),"read SMS cannot reappear in the toast queue")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	var w=c.five_day
	if c.public.five_day.event!="D1-02": return await super.physical(task_id,move_to_station)
	if task_id=="parcel":
		if not check(c.targets.has("dispatch_enquiries"),"shipping desk beside the pickup counter"): return false
		var questions=c.targets.dispatch_enquiries
		if not await walk("shipping desk",c.map.to_global(questions.get_meta("approach"))): return false
		await aim(questions)
		if not check(c.aim()=="dispatch_enquiries","shipping card is reachable from the ramp"): return false
		var waiting=w.parcel
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check("面单" in c.notice.text and "封箱" in c.notice.text,"shipping and damaged parcel advice"): return false
		await capture_endpoint("dispatch-consult")
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(3)
		if not check("左边" in c.notice.text and waiting==w.parcel and not c.public.five_day.done.has("parcel") and not w.carrying(c.public,p.peer_id),"wrong counter directs to the original scale without issuing 101"): return false
		pickup_directions=c.notice.text
		await capture_endpoint("dispatch-directions")
		if not await walk("parcel_desk",point("parcel_desk")): return false
		var box=w.parcel
		if not check(is_instance_valid(box) and box.visible and box.has_node("AuntWaybill"),"101 slip is on counter before collection"): return false
		await aim(c.targets.parcel_desk)
		if not check(c.aim()=="parcel_desk" and not w.physical_sources.has("D1-02/parcel/parcel"),"one carton and an unobstructed collection sheet"): return false
		var terminal=c.map.get_node_or_null("Dispatch/Counter/Readout")
		if not check(is_instance_valid(terminal) and terminal.text==c.public.five_day.codes.parcel,"counter confirms today's actual SMS digits"): return false
		var light=w.dispatch.lamp
		if not check(is_instance_valid(light) and light.pool.visible and light.flame.visible and light.raised==1.,"101 is waiting; the post lamp stands lit beside the reader"): return false
		p.pitch=.07; await step(5)
		await capture_endpoint("branch")
		await aim(c.targets.parcel_desk)
		await capture_endpoint("desk")
		await aim(box)
		var items=preload("res://scripts/campaign/physical_items.gd")
		if not check(c.aim()=="parcel_desk" and items.aimed(p,c.targets.parcel_desk,4.6),"looking at the box also passes the host ray check"):return false
		await capture_endpoint("stub")
		collect_at_box=true
		var visual=DisplayServer.get_name()!="headless"
		if visual: RenderingServer.frame_post_draw.connect(watch_collection)
		var taken=await super.physical(task_id,false)
		if visual: RenderingServer.frame_post_draw.disconnect(watch_collection)
		collect_at_box=false
		if not taken:return false
		if visual and not check(saw_collection,"observed the real counter handoff"):return false
		if not check(terminal.text.is_empty() and not is_instance_valid(w.counter_box),"no phantom pickup left on the scale"):return false
		p.pitch=-.14; await step(12)
		if not check(not light.pool.visible and not light.flame.visible and light.raised==0. and light.get_parent()==terminal.get_parent(),"lifting the parcel snuffs the lamp and leaves it at the post"): return false
		var e=p.equipment
		await capture_endpoint("grip")
		if not check(directions_retired(),"the old directions stay off the held carton"): return false
		if visual and qa_timing=="realtime":
			var caption=c.actions.textbox
			if not check(caption.is_visible_in_tree() and "101" in caption.source_text and caption.speaker.text=="驿站快递员","the courier's live confirmation stays on screen"): return false
		if not check(box==w.parcel and e.push.active and e.push.targets.size()==2,"both hands take the same parcel"): return false
		if not check(e.push.error<.036,"hand targets fit authored skeleton"): return false
		key(KEY_G); key(KEY_G,false); await step(22)
		await aim(w.moving_parcel); await step(4)
		var landed=inspect_landing(w,box)
		await capture_endpoint("dropped")
		if not check(c.aim()=="five_cargo" and box.visible and not w.carrying(c.public,p.peer_id) and not c.handbook.quickbar.text.contains("放下包裹"),"G releases one sealed box at the real pickup area"): return false
		if not landed: return false
		key(KEY_E); key(KEY_E,false); await step(40)
		if not check(w.carrying(c.public,p.peer_id) and box==w.parcel and box.visible and p.inventory.equipped=="parcel","E recovers the same object"): return false
		if not check(w.moving_parcel.collision_layer==0 and e.push.active and e.push.targets.size()==2 and e.push.error<.036,"pickup retires the floor target and restores both carrying wrists"): return false
		if not check(w.dispatch.lamp==light and not light.pool.visible,"a dropped handoff never relights the post"): return false
		return true
	if task_id=="pressure":
		if not await walk("aunt_junction",point("aunt_junction")):return false
		p.pitch=0.; await step(6)
		var footer=c.handbook.quickbar.get_meta("action_footer_cues",[])
		if not check(footer.any(func(row):return row.id==&"drop" and row.key=="G") and "放下包裹" not in c.prompt.text,"G is in the equipment bar, not over the label"):return false
		await capture_endpoint("entrance")
		p.pitch=-.53; await step(8)
		await capture_endpoint("enamel")
		return await super.physical(task_id,false)
	var ok=await super.physical(task_id,move_to_station)
	if ok and task_id=="store":
		p.yaw+=PI
		await step(112)
		if not check(w.parcel.visible and w.parcel.position.distance_to(w.station_target("parcel_shelf").global_position-c.ORIGIN)<.002,"same closed box rests on the table"): return false
		return await post_receipt(w)
	return ok

# Separate a leaked carrying arm from the deliberate second passenger.
# Inspect the ordinary dropped frame, without waiting for its slip to open.
func inspect_landing(w,box: Node3D) -> bool:
	var pickup=w.moving_parcel
	var shell=box.get_node("SealedCarton") as MeshInstance3D
	var label=box.get_node("AuntWaybill/Adhesive") as MeshInstance3D
	var bounds=shell.get_aabb()
	var offset=box.global_position.distance_to(pickup.global_position)
	var lid=shell.to_local(label.global_position).y-bounds.end.y
	if not check(box==w.parcel and c.map.find_children("Parcel101","Node3D",true,false).size()==1 and offset<.002 and pickup.collision_layer==4,"one landed carton centred in its pickup volume"): return false
	if not check(label.is_visible_in_tree() and label.global_basis.z.normalized().dot(Vector3.UP)>.999 and lid>=0. and lid<.004,"101 remains face up against the sealed lid"): return false
	var direct=preload("res://scripts/campaign/physical_items.gd").aimed(p,pickup,2.2)
	if not check(direct and c.Reach.accessible(p,pickup,2.2),"the host ray reaches the original carton through the display"): return false
	# Measure the rendered tape against the floor, independently of both
	# the stored player origin and the pickup volume.
	# Keep the five original probes, then sample the four actual folds
	# on the front and back faces of post_carton.build().
	var probes=[Vector2.ZERO]
	for depth in [.15,.1805]:
		for x in [-.189,.189]:
			probes.append(Vector2(x,-depth))
			probes.append(Vector2(x,depth))
	var gaps=[]
	var folds=[]
	var approach_mm=INF
	for uv in probes:
		var foot=shell.to_global(Vector3(uv.x,bounds.position.y,uv.y))
		var query=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.12,foot+Vector3.DOWN*.12,9)
		query.exclude=[p.get_rid()]
		var hit=p.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.normal.y<.95: break
		if uv==Vector2.ZERO and pickup.has_meta("approach"):
			var approach=pickup.get_parent().to_global(pickup.get_meta("approach"))
			approach_mm=approach.distance_to(hit.position)*1000.
		var gap=(foot.y-hit.position.y)*1000.
		if gaps.size()<5: gaps.append(gap)
		else: folds.append(gap)
	print("PARCEL_LANDING tape_mm=",gaps," folds_mm=",folds," approach_mm=",approach_mm," lid_mm=",lid*1000.," pickup_mm=",offset*1000.)
	if not check(gaps.size()==5 and gaps.min()>=-2. and gaps.max()<=2.,"centre and four tape clearances are each within 2 mm of the flat floor"): return false
	if not check(folds.size()==4 and folds.min()>=-2. and folds.max()<=2.,"all four bottom tape folds are within 2 mm of the flat floor"): return false
	if not check(approach_mm<=2.,"the pickup approach stays on the same floor under the carton"): return false
	if DisplayServer.get_name()=="headless": return true
	var arms=p.equipment.push
	var worn=is_instance_valid(arms.sleeves) and arms.sleeves.is_visible_in_tree()
	if not check(not arms.active and not worn and not p.held_arms.is_visible_in_tree(),"neither the carrier nor the release sleeves remain over the label"): return false
	var guest=w.air.other.stage
	if not check(is_instance_valid(guest) and guest.get_script()==preload("res://scripts/campaign/parcel_tenant.gd") and guest.get_parent()==box and guest.fingers.size()==2 and guest.tears.size()==2,"both passenger hands belong to the 101 encounter"): return false
	var linked=guest.shared.carrier==0
	for i in 2:
		var hand=guest.fingers[i]
		var tear=guest.tears[i]
		var cut=shell.to_local(tear.global_position)
		linked=linked and hand.get_meta("optical_only",false) and hand.visible==tear.visible
		linked=linked and absf(cut.y-bounds.end.y)<.003 and bounds.grow(.003).has_point(cut)
		if hand.visible:
			linked=linked and (hand.global_position-tear.global_position).slide(box.global_basis.y.normalized()).length()<.003
	print("PARCEL_PASSENGER age=",guest.time-guest.shared.at," open=",guest.opened," slip=",guest.chit.visible," reader=",guest.reading)
	return check(linked,"only optical hands emerge with the two tears in the carton lid")

func post_receipt(w) -> bool:
	var scene=w.air.other.stage
	if not check(c.public.five_day.event=="D1-03" and is_instance_valid(scene) and scene.shared.get("at",0.)<0. and not c.model.has_fact("five_night_post"),"looking away leaves the third tap unanswered"): return false
	var visual=DisplayServer.get_name()!="headless"
	if visual and not check(scene.mounted and scene.lamp.pool.visible and scene.get_parent()==w.parcel and scene.receipt.rotation.x>1.5 and not is_instance_valid(w.dispatch.lamp),"one relit lamp, face-down slip, same table carton"): return false
	for mark in [scene.GLASS,scene.INK]:
		var ray=w.parcel.to_global(mark)-p.camera.global_position
		p.yaw=atan2(-ray.x,-ray.z)
		p.pitch=atan2(ray.y,Vector2(ray.x,ray.z).length())
		if mark==scene.GLASS:
			await step(44)
			if not check(scene.shared.at>=0. and not c.model.has_fact("five_night_post"),"the knock precedes reading the label"): return false
			await capture_endpoint("night-post-palm")
		else:
			await step(89)
	var code=c.public.five_day.codes.parcel
	var note=c.public.evidence.get("five_night_post",{}).get("text","")
	if not check(code in note and "代领人" in note and not c.public.five_day.done.has("ask") and w.moving_parcel.collision_layer==0,"the shared receipt uses today's digits without answering the door or unlocking the box"): return false
	if visual:
		if not check(scene.lamp.raised==1. and scene.receipt.rotation.x<0. and code in scene.receipt.get_node("PickupCode").text,"the actual numbered slip is upright under the same handle"): return false
		await capture_endpoint("table")
	var first=scene.shared.at
	await step(48)
	return check(first==scene.shared.at and first==c.public.five_day.world.cargo.post_at,"staring cannot retrigger the strike; the same instant is saved with the carton")

extends "res://dev/qa_five_day_continuous.gd"
## The continuous route owns movement, E actions and the personal checkpoint.
## Add actual phone hit tests and verify directions at the moments of handoff.
func tap_label(caption: String) -> bool:
	var resolve=route_phone_button.bind(caption,false)
	return await opening_click(resolve.call(),caption,resolve)

func open_pass() -> bool:
	key(KEY_TAB); key(KEY_TAB,false); await step(5)
	if not await ready_phone(): return false
	# A fresh evidence notification can take Tab into a nested app.
	if c.handbook.page!="tasks":
		if not await phone_back_home() or not await tap_label("接待单"): return false
	return check(c.handbook.page=="tasks","phone opens personal reception card")

func safe_intake_route():
	if not check(c.safe_guidance().key=="register" and c.handbook.destination()=="register","arrival guides this player to registration"): return
	if not await open_pass(): return
	var slip=c.panel_body.find_child("ResidentPass",true,false)
	if not check(is_instance_valid(slip) and slip.serial.is_empty() and not slip.repeated,"no code before the band is issued"): return
	var clock=preload("res://scripts/campaign/phone_clock.gd")
	var minute=clock.minutes(c.public)
	check(minute>=clock.ANCHORS.intake and minute<clock.ANCHORS.safe_night and c.handbook.phone.time_text()==clock.format_time(minute),"the phone shows the reception evening before bed")
	await capture_endpoint("reception-slip")
	if not await tap_label("查看交接区平面图"): return
	var plan=c.panel_body.find_child("ReceptionFloorPlan",true,false)
	if not check(is_instance_valid(plan) and plan.is_visible_in_tree(),"native plan is visible on the player’s phone"): return
	var actual=plan.Drawing.reception(c.map)
	var shown=plan.drawing
	if not check(shown.shell.size()+shown.partitions.size()>=100 and shown.shell==actual.shell and shown.partitions==actual.partitions and shown.fittings==actual.fittings and shown.rooms==actual.rooms,"displayed walls, fittings and room index match the active P sheet"): return
	var route=plan.itinerary.route
	if not check(not route.is_empty() and route.back().distance_to(preload("res://scripts/campaign/safe07_route.gd").APPROACH.register)<.01,"arrival route ends on the public side of the registration counter"): return
	var stop=c.map.to_global(route.back())
	var marks=c.handbook.markers
	check(not marks.is_visible_in_tree() and not game.hud.facility_markers.is_visible_in_tree(),"the plan owns the screen without either walking layer")
	check(plan.pass_view.bed==-1,"no bed highlighted before registration")
	await capture_endpoint("reception-map")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	if not check(not c.panel.visible and not game.ui_block,"map dismiss restores field control"): return
	var leg=c.handbook.navigation_route()
	if not check(leg.status=="ready" and leg.key=="register" and leg.path.size()>=2,"first walking route belongs to this resident"): return
	check(leg.path[-1].is_equal_approx(stop) and leg.final_goal.is_equal_approx(c.targets.register.global_position),"paint ends by the desk; the pin stays on the actual counter")
	check(marks.is_visible_in_tree() and marks.trail.badge.is_finite() and marks.trail.caption=="前往接待台" and c.instrument.meters==roundi(leg.distance),"registration trail and dial share walking metres")
	await capture_endpoint("reception-guidance")
	await super.safe_intake_route()
	check(played,"post-meal fork was exercised at the actual table")

func safe07_bed_route(id: int,token: String):
	await super.safe07_bed_route(id,token)
	if c.public.stage=="morning":
		var place=c.safe07.service_view.setting
		check(place.mode=="breakfast" and place.sticks.visible==expect_mark(),"the selected dinner mark survives the natural wake")
		var door=c.safe07.room_for(int(c.safe07.live_row(p.peer_id).bed))
		if c.aim()==door: check(c.safe07.hint(door).contains("敲门"),"the wake view offers both door actions at the same reach")
		check(c.handbook.destination()==door and c.goal_text().contains("门外"),"on waking investigate the assigned door before revealing breakfast")

func safe07_observe(tag: String,phase: String,id: int,token: String) -> Dictionary:
	var expected={"register":"register","medical":"medical","take":"meal","eat":"safe_meal_table","meal_bowl":"safe_meal_table","closed_door":c.safe07.BED_KEYS[int(c.safe07.live_row(id).bed)],"sleep":""}
	if expected.has(phase): check(c.handbook.destination()==expected[phase] and c.goal_text()==c.safe_guidance().text,"HUD and route follow personal state: "+phase)
	# Capture transient service state before screenshot encoding can outlast it.
	if phase in c.safe07.DURATIONS:
		var dial=c.instrument
		var marks=c.handbook.markers
		check(not marks.trail.badge.is_finite() and marks.marker_labels.is_empty(),"no walking cue over active service: "+phase)
		check(dial.mode=="service" and dial.service==phase and dial.progress>0 and dial.progress<100 and not dial.needle.visible and not dial.via.visible,"action replaces directions on dial: "+phase)
	if phase=="eat":
		var place=c.safe07.service_view.setting
		check(place.mode=="eating" and place.opposite.visible,"opposite setting rises during the actual meal")
		check(c.safe07.bowls.size()==1 and place.rice.visible and place.rice.scale.x<1.,"the echo is not a second serving")
		c.safe07.perform(id,"safe07","rest_sticks","safe_meal_table")
		check(not c.safe07.profile(id).has("rested_sticks"),"premature input cannot mark a bowl")
		print("ECHO during: ",place.last_bite," rice ",place.rice.scale," player ",p.global_position)
	if phase=="sleep":
		check(c.safe07.valid(c.model.data) and not c.public.safe07.has("profiles") and c.safe07.live_row(id).get("rested_sticks",false)==expect_mark(),"valid private bedtime record projects only the personal mark")
	return await super.safe07_observe(tag,phase,id,token)

var played=false
func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	if not played and c.public.stage=="intake" and c.safe07.live_row(p.peer_id).get("meal",false) and c.aim()=="safe_meal_table":
		played=true
		await step(4)
		var place=c.safe07.service_view.setting
		check(place.mode=="open" and place.knocks==3 and place.rice.scale.x>.99,"the far dish fills in three answering strokes")
		check(place.empty.is_visible_in_tree() and place.empty.position==Vector3.UP*.041 and place.empty.mesh==place.opposite.get_child(0).mesh,"leave the printed bottom of the emptied bowl in reach")
		check(not c.safe07.bowls.has(p.peer_id) and not place.empty.has_node("RiceAndStew"),"the near place holds no second meal")
		print("ECHO after: ",place.mode," ray ",c.aim()," prompt ",c.prompt.text)
		check(place.guest.shadow.is_visible_in_tree() and place.guest.pigment.get_shader_parameter("turn")>.95,"the empty chair turns after three answers")
		await capture_endpoint("opposite")
		if not "--unmarked" in OS.get_cmdline_user_args():
			var before=c.model.data.nutrition.duplicate(true)
			c.safe07.perform(p.peer_id,"safe07","rest_sticks","meal")
			check(not c.safe07.profile(p.peer_id).has("rested_sticks"),"the counter cannot mark the table")
			key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(42)
			check(not place.guest.shadow.visible and place.guest.chair.position.is_equal_approx(place.guest.SEAT),"laying the sticks breaks the reflection")
			await capture_endpoint("across")
			check(place.mode=="marked" and c.safe07.live_row(p.peer_id).get("rested_sticks",false),"左键 lays the red pair across the opposite bowl")
			check("横放" not in c.prompt.text and "吃饭" not in c.prompt.text and not c.safe07.bowls.has(p.peer_id),"no repeat action, no second meal")
			var revision=c.model.data.revision
			c.safe07.perform(p.peer_id,"safe07","rest_sticks","safe_meal_table")
			check(c.model.data.revision==revision and c.model.data.nutrition[str(p.peer_id)].hunger<=before[str(p.peer_id)].hunger,"repeated request spends nothing and duplicates no nutrition")
		else:
			check(not c.safe07.live_row(p.peer_id).get("rested_sticks",false) and not c.safe07.profile(p.peer_id).get("rested_sticks",false),"leaving without 左键 keeps both copies unmarked")
		await read_pass(false)
	return await super.walk_line(label,to,sprint,precision)

func expect_mark() -> bool:
	var args=OS.get_cmdline_user_args()
	if "--marked" in args and "--unmarked" in args: return check(false,"choose only one dinner mark expectation")
	if played or "--unmarked" in args or "--marked" in args: return not "--unmarked" in args
	return c.safe07.profile(p.peer_id).get("rested_sticks",false)

func choose_evidence(station: String,choice: String) -> bool:
	return await super.morning_conversation(station,choice)

func morning_conversation(station: String,choice: String) -> bool:
	if station=="meal":
		var place=c.safe07.service_view.setting
		check(not place.empty.is_visible_in_tree(),"clear the near bowl before breakfast without moving the pencil mark")
		var expected=expect_mark()
		check(place.mode=="breakfast" and place.sticks.visible==expected,"personal marker survives sleep, or stays absent")
		await aim(c.targets[station])
		await capture_endpoint("thirteenth")
	var ok=await choose_evidence(station,choice)
	if ok and station=="meal":
		await step(18)
		var left=choice=="list"
		check(choice in ["list","withdraw"] and c.public.evidence.has("morning_list") and c.public.evidence.has("morning_bowl")==left and c.public.evidence.has("morning_stub")!=left,"breakfast commits exactly the selected evidence")
		check(c.safe07.service_view.setting.sticks.is_visible_in_tree()==(choice=="list" and expect_mark()),"marker leaves with the recalled serving")
		await read_pass(true)
	return ok

func read_pass(dawn: bool):
	if not await open_pass(): return
	var slip=c.panel_body.find_child("ResidentPass",true,false)
	var band=c.public.wristbands[str(p.peer_id)]
	if not check(is_instance_valid(slip) and slip.serial==band.serial and slip.room.contains("%02d"%[c.safe07.live_row(p.peer_id).bed+1]),"personal band and actual bunk on phone"): return
	check(slip.repeated==(dawn and band.serial==c.public.replacement.serial) and slip.resident.get("rested_sticks",false)==expect_mark(),"phone only prints an observed duplicate and own mark")
	await capture_endpoint("breakfast-stubs" if dawn else "meal-stub")
	if dawn:
		if not await tap_label("早餐名单"): return
		var receipt=c.panel_body.find_child("morning_list",true,false)
		if not check(is_instance_valid(receipt) and receipt.button_pressed and receipt.get_parent().get_child(1).visible and receipt.get_parent().get_child(1).text==c.public.evidence.morning_list.text,"open the full, chosen morning discovery"): return
		await process_frame; await process_frame
		var scroll=c.panel_body.get_parent()
		var note=receipt.get_parent().get_child(1)
		var y=(scroll.get_global_transform_with_canvas().affine_inverse()*note.get_global_transform_with_canvas()).origin.y
		check(y>=-1 and y+note.size.y<=scroll.size.y+1,"the opened discovery fits on screen without another gesture")
		await capture_endpoint("duplicate")
	else:
		if not await tap_label("查看交接区平面图"): return
		var plan=c.panel_body.find_child("ReceptionFloorPlan",true,false)
		check(is_instance_valid(plan) and plan.pass_view.bed==int(c.safe07.live_row(p.peer_id).bed),"map indicates the same assigned bunk")
		await capture_endpoint("bed-map")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(8)
	check(not c.panel.visible and not game.ui_block,"dismiss pass restores field control")

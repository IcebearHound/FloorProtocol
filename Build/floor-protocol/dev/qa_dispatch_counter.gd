extends "res://dev/qa_five_day_continuous.gd"
## Walk in from the D1-02 checkpoint, read the waybill, take custody
## and draw the actual parcel. No station fixtures, free camera or warps.
const Grip=preload("res://scripts/campaign/parcel_hold.gd")
var counter: Node3D
var shift
var box: Node3D
var pan=Transform3D.IDENTITY
var passed=false
var copy_visible=false
var unloaded=false
var expired="--counter-expired" in OS.get_cmdline_user_args()
var load_frames=0
var early_carry=false
var shown_held=false
var line_clear=true
var desk_line=Rect2()
var premature_guest=false

class Other extends RefCounted:
	var peer_id=37
	var inventory={"equipped":"phone"}

func remote_view():
	# Independent presentation snapshot. No multiplayer commands and no
	# alteration of the live holder, their bag or the story flags.
	var desk=c.targets.get("parcel_desk")
	if not check(is_instance_valid(desk) and not desk.has_meta("door_proxy"),"the remote hint reads the actual collection desk, not a door proxy"): return
	var companion=Other.new()
	var w=c.five_day.get_script().new()
	var data={"event":"D1-02","done":{"sms":true,"parcel":true},"branches":{},"world":{"cargo":{"holder":37}}}
	w.c={"public":{"five_day":data},"targets":{"parcel_desk":desk},"game":{"players":{37:companion},"local_player":p},"item_intro":{"grip":null}}
	w.dispatch.pending=37
	var act=w.counter_pickup
	check(act.settled(w.c) and not act.can_draw(w),"the settled remote receipt grants no local draw permission")
	check(not act.on_pan(w) and w.hint("parcel_desk").is_empty() and act.goal(w).begins_with("等同伴"),"a remote receipt has no local draw and does not imply lifting")
	companion.inventory.equipped="parcel"
	check(act.goal(w).is_empty() and w.hint("parcel_desk").is_empty(),"teammate's confirmed equip returns to ordinary rendezvous guidance")
	w.c.game.local_player=companion
	check(act.lifting(w) and "秤上" in act.goal(w),"local equipment can arrive just before the visible lift")
	w.dispatch.pending=0
	w.dispatch.receiver=37
	check(not act.lifting(w) and act.goal(w).is_empty(),"skipping the first-person lift does not delay the equipped route")
	w.dispatch.receiving=true
	companion.inventory.equipped="phone"
	check(not act.lifting(w),"stowing mid-lift immediately withdraws the local handover")
	w.dispatch.reset()
	check(not act.on_pan(w) and "背包" in act.goal(w) and w.hint("parcel_desk").is_empty(),"walking away with the phone, or reconnecting, points to the bag without another offer")
	data.event="D4-02"
	check(not act.settled(w.c) and act.goal(w).is_empty(),"later equipment pickups do not share this story receipt")

func verify_pair() -> bool:
	await aim(box)
	await step(4)
	var cue=c.item_intro.grip
	var strip=c.icon_hints
	if not check(cue.visible and cue.docked and strip.is_visible_in_tree() and strip.get_child_count()==1 and strip.get_child(0).accessibility_name=="E 或 T  抱起包裹","both working keys share one carton, one action, one strip"): return false
	await capture_endpoint("counter-both")
	var before=cue.elapsed
	var yaw=p.yaw
	p.yaw+=1.63
	await step(6)
	if not check(cue.visible and not cue.docked and c.aim()!="parcel_desk" and cue.elapsed>before,"looking away restores only the T receipt without restarting its clock"): return false
	await capture_endpoint("counter-glance")
	p.yaw=yaw
	await aim(box)
	await step(6)
	return check(cue.visible and cue.docked and strip.get_child_count()==1 and cue.elapsed>before,"looking back merges the two keys for the remaining time")

func draw_after_timeout() -> bool:
	var cue=c.item_intro.grip
	if not check(is_instance_valid(cue) and cue.visible and cue.item=="parcel","start with the usual T shortcut"): return false
	var until=Time.get_ticks_msec()+8400
	while cue.visible and Time.get_ticks_msec()<until: await step(4)
	if not check(not cue.visible and cue.item.is_empty() and c.five_day.dispatch.pending==p.peer_id,"after the real shortcut expires the same package stays offered"): return false
	await aim(box)
	await step(5)
	await capture_endpoint("counter-expired")
	if not check(not cue.docked and not is_instance_valid(c.icon_hints.pair) and c.icon_hints.get_child_count()==1 and c.aim()=="parcel_desk" and c.prompt.text=="[ E ] 抱起包裹" and not "路口" in c.goal_text(),"aim at the actual slid carton after timeout and still get E"): return false
	var before=p.inventory.serial
	key(KEY_E);key(KEY_E,false)
	key(KEY_E);key(KEY_E,false)
	key(KEY_T);key(KEY_T,false)
	await step(42)
	return check(p.inventory.serial==before+1 and p.inventory.equipped=="parcel" and not c.panel.visible and c.actions.talking.is_empty(),"one draw through the inventory despite a second E and T; no unrelated dialogue")

func transfer():
	var spring=c.five_day.dispatch.balance
	if spring.pan.position.y>.008 and spring.reading<.4: unloaded=true
	if c.five_day.dispatch.receiver!=p.peer_id: return
	var local=counter.to_local(box.global_position)
	if p.held_item.shows("cargo") and local.z<.32: copy_visible=true
	if passed or local.z<.22 or local.z>.74: return
	passed=true
	measure("clear of pan")
	call_deferred("capture_endpoint","counter-lift")

# Read the controls after layout, including the frames between the pan
# unloading and the carried pose. Never advance the arms or the receipt.
func watch_counter_hud():
	var w=c.five_day
	var visitor=w.air.other.stage
	if is_instance_valid(visitor) and (w.dispatch.pending!=0 or w.dispatch.receiving):
		if visitor.opened>0. or visitor.last_cue!="" or visitor.fingers.any(func(hand): return hand.is_visible_in_tree()):
			premature_guest=true
	if p.inventory.equipped!="parcel": return
	var cue=c.item_intro.grip
	var checkmark=cue.is_visible_in_tree() and cue.item=="parcel" and cue.raised and not cue.docked
	var footer=c.handbook.quickbar
	var drop=footer.get_meta("action_footer_cues",[]).any(func(row): return row.id==&"drop" and row.key=="G")
	var leaving="路口" in c.objective.text
	if not w.dispatch.receiving:
		if load_frames>0 and box.position.distance_to(Grip.carry_pose(p).origin)<.01:
			if drop and footer.is_visible_in_tree() and leaving and checkmark!=expired: shown_held=true
		return
	load_frames+=1
	if drop or checkmark or leaving or "秤上" not in c.objective.text: early_carry=true
	var line=c.actions.textbox
	if expired and not line.is_visible_in_tree(): return
	var screen=line.get_parent()
	var lanes=c.field_calm.lanes
	var band=lanes.caption_bounds(screen)
	if not desk_line.has_area(): desk_line=band
	if not band.has_area() or band!=desk_line or not Rect2(Vector2.ZERO,screen.size).encloses(band): line_clear=false
	var spoken=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN["D1-02/parcel"][0]
	if not line.walking or line.source_text!=spoken[1] or line.body.get_theme_font_size("normal_font_size")!=25+5*game.subtitle_size: line_clear=false
	if not line.hints.is_visible_in_tree() or line.body.get_content_height()>line.body.size.y+2: line_clear=false
	if band.intersects(lanes.bounds(screen,c.objective_hud)) or band.intersects(lanes.held): line_clear=false
	var guest=w.air.other.stage
	if not is_instance_valid(guest) or guest.get_parent()!=box: return
	var scale=screen.size/p.camera.get_viewport().get_visible_rect().size
	for hand in guest.fingers:
		if not hand.is_visible_in_tree(): continue
		var wrist=p.camera.unproject_position(hand.global_position)*scale
		var tip=p.camera.unproject_position(hand.to_global(Vector3.UP*hand.get_aabb().end.y))*scale
		if band.intersects(Rect2(wrist,tip-wrist).abs().grow(6.)): line_clear=false

func look_at_counter(at: Vector3,tag: String):
	for pass_index in 3:
		var delta=counter.to_global(at)-p.camera.global_position
		p.yaw=atan2(-delta.x,-delta.z)
		p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
		await step(3)
	await capture_endpoint(tag)

func measure(tag: String):
	var at=counter.global_transform.affine_inverse()*box.global_transform
	print("DISPATCH ",tag," parcel=",at.origin," taps=",shift.final_pose," residual=",shift.hand_error," gear=",p.inventory.equipped," handover=",c.five_day.dispatch.pending," release=",shift.leave)

func both_touch() -> bool:
	var frame=box.global_transform.affine_inverse()*counter.global_transform
	var right=frame*shift.final_pose.right
	var left=frame*shift.final_pose.left
	print("DISPATCH actual pads relative to box top=",right," side=",left)
	return check(absf(right.y-.156)<.009 and absf(right.x)<.24 and absf(right.z)<.16 and absf(left.x-.252)<.009 and absf(left.y)<.15 and absf(left.z)<.16,"the original two wrists put one palm on the lid and one along the seam")

func draw_pickup(key_name: String) -> bool:
	if key_name!="parcel": return await super.draw_pickup(key_name)
	await step(6)
	measure("receipt")
	if not check(c.five_day.dispatch.pending==p.peer_id and p.inventory.equipped!="parcel" and c.five_day.carrying(c.public,p.peer_id),"E gives custody before raising the parcel"): return false
	if not check(not is_instance_valid(c.five_day.counter_box) and c.five_day.moving_parcel.collision_layer==0,"neither person can take the pending box again"): return false
	verify_cleared()
	await capture_endpoint("counter-receipt")
	await step(41)
	measure("offered")
	var spring=c.five_day.dispatch.balance
	if not check(is_instance_valid(spring.pan) and spring.reading>.6 and absf(spring.pan.position.y)<.001 and spring.advance>.90,"custody and the offer still bear on the spring scale"): return false
	if not check(is_instance_valid(box) and box==c.five_day.parcel and box.visible and box.global_position.distance_to(counter.to_global(pan.origin))>.08,"the original box slides toward the customer without vanishing"): return false
	both_touch()
	var passenger=c.five_day.air.other.stage
	check(is_instance_valid(passenger) and passenger.shared.get("carrier")==p.peer_id and passenger.shared.at<0. and passenger.last_cue=="","receipt alone does not start the passenger's clock")
	if not await verify_pair(): return false
	physics_frame.connect(transfer)
	var rendered=qa_timing=="realtime" and DisplayServer.get_name()!="headless"
	if rendered: RenderingServer.frame_post_draw.connect(watch_counter_hud)
	var raised=await draw_after_timeout() if expired else await super.draw_pickup(key_name)
	if rendered: RenderingServer.frame_post_draw.disconnect(watch_counter_hud)
	physics_frame.disconnect(transfer)
	if not raised: return false
	if rendered:
		print("COUNTER_HUD frames=",load_frames," band=",desk_line," early=",early_carry," held=",shown_held)
		check(load_frames>0 and not early_carry,"no checkmark, G or junction until the local catch ends")
		check(shown_held,"drop and route return with the held carton; only a live receipt confirms it")
		check(line_clear and (expired or desk_line.has_area()),"steady readable courier line clears the task, carton and passenger throughout the lift")
		check(not premature_guest,"no extra fingers or sound over the courier's or player's hands")
	measure("held")
	check(passed and not copy_visible,"the same carton clears the lip before the real hands close")
	await capture_endpoint("counter-held")
	if not check(c.five_day.dispatch.pending==0 and box==c.five_day.parcel and box.position.distance_to(Grip.carry_pose(p).origin)<.01 and box.find_children("AuntWaybill","",true,false).size()==1,"the same box leaves the scale for the equipped hands"): return false
	await step(61)
	await capture_endpoint("counter-finish")
	if rendered and expired and is_instance_valid(passenger):
		# Wait out the real beat on the same box after the long E path.
		# Keep the short T path's immediate notebook and drop unchanged.
		for i in 150:
			if passenger.opened>.95: break
			await step()
		print("COUNTER_GUEST at=",passenger.shared.at," age=",passenger.time-passenger.shared.at," cue=",passenger.last_cue," open=",passenger.opened)
		check(passenger.shared.at>=0. and passenger.last_cue.begins_with("inside:") and passenger.opened>.95 and passenger.get_parent()==box and not passenger.chit.visible and passenger.fingers.size()==2 and passenger.fingers.all(func(hand): return hand.is_visible_in_tree()),"the held carton still knocks and opens after the visible catch")
		await capture_endpoint("counter-guest")
	print("DISPATCH unloaded=",unloaded," lift=",spring.pan.position.y," final reading=",spring.reading)
	check(unloaded and absf(spring.pan.position.y-.024)<.001 and is_zero_approx(spring.reading),"drawing takes the same box off the pan, returns the pointer to zero")
	verify_cleared()
	return true

func verify_cleared():
	var hint=c.five_day.hint("parcel_desk")
	print("COLLECT goal=",c.goal_text()," target=",c.handbook.destination()," reticle=",c.prompt.text," desk=",hint)
	check(c.five_day.owns("parcel_desk") and not "核对取件码" in hint and not "拿起包裹" in c.prompt.text and counter.get_node("Readout").text.is_empty(),"the reader and entitlement prompt retire on the same receipt")
	if p.inventory.equipped=="parcel":
		check(hint.is_empty() and c.prompt.text.is_empty() and c.handbook.destination()=="five_aunt" and "路口" in c.goal_text(),"only the confirmed holder sees the junction, without another counter conversation")
	else:
		check(hint=="[ E ] 抱起包裹" and c.prompt.text==hint and c.handbook.destination()=="parcel_desk" and "秤上" in c.goal_text(),"before equip, goal and direct E still point to the counter")
	check(not c.five_day.delivery.station_parcel.visible and not c.five_day.preparation.stock.visible and c.map.find_children("Parcel101","Node3D",true,false).size()==1,"no extra waybill, loan case or duplicate box at the counter")

func paired_edges():
	# Exercise the presentation latch separately from the walk. Either
	# player's replicated equip must win, never the observer's own gear.
	var latch=preload("res://scripts/campaign/counter_handover.gd").new()
	latch.timing(0,true,false,false,.1)
	latch.timing(37,false,true,false,.05)
	check(latch.pending==37,"observer follows the remote holder")
	latch.timing(37,false,true,true,.05)
	latch.timing(37,false,true,false,.2)
	check(latch.pending==0,"putting the remote box away never brings it back")
	latch.timing(0,true,false,false,.05)
	latch.timing(1,false,true,false,.05)
	latch.timing(37,false,true,false,.05)
	check(latch.pending==0,"a change of holder cannot restart the desk offer")
	latch.timing(0,true,false,false,.05)
	latch.timing(37,false,true,false,.05)
	latch.timing(37,false,false,false,.1)
	latch.timing(37,false,true,false,.1)
	check(latch.pending==0,"a carrier walking away with the phone ends the handover")

func route():
	if not check(c.public.five_day.event=="D1-02" and not c.public.five_day.done.has("parcel"),"start before original parcel pickup"): return
	paired_edges()
	remote_view()
	if not c.public.five_day.done.has("sms") and not await phone("sms"): return
	if not await walk_target("parcel_desk","parcel_desk",point("parcel_desk")): return
	await aim(c.targets.parcel_desk)
	await step(27)
	counter=c.map.get_node("Dispatch/Counter")
	shift=c.five_day.dispatch.clerk
	box=c.five_day.parcel
	if not check(is_instance_valid(shift) and shift.courier==c.household_view.courier and shift.actor==preload("res://scripts/dialogue/dialogue_actor.gd").for_station(c,"parcel_desk") and shift.actor.skeleton==shift.rig and shift.active and shift.final_pose.has_all(["right","left","head"]),"same visible clerk, original skeleton and two palm targets"): return
	pan=counter.global_transform.affine_inverse()*box.global_transform
	measure("original")
	print("DISPATCH original actor=",shift.original," feet=",counter.to_local(shift.actor.global_position)," counter=",counter.global_position-c.ORIGIN," customer=",counter.to_local(p.global_position)," neck=",shift.socket[shift.body.neck].origin," bones=",shift.actor.appearance)
	check(counter.get_node("Readout").text==str(c.public.five_day.codes.parcel),"physical reader shows the current SMS code before E")
	await capture_endpoint("counter-approach")
	both_touch()
	await look_at_counter(Vector3(.436,.095,.065),"counter-dockets")
	await look_at_counter(Vector3(-.45,.54,-.29),"counter-clerk")
	check(c.aim()=="parcel_desk","looking up at the clerk reaches the same original desk")
	await aim(box)
	if not check(c.aim()=="parcel_desk" and c.five_day.counter_box.get_parent()==c.targets.parcel_desk,"original carton still aims at the physical counter"): return
	await capture_endpoint("counter-101")
	var original=game.subtitle_size
	var dark=game.dark_subtitles
	if "--large-captions" in OS.get_cmdline_user_args():
		game.subtitle_size=2; game.dark_subtitles=true
	var taken=await physical("parcel",false)
	game.subtitle_size=original; game.dark_subtitles=dark
	if not taken: return
	# J now belongs to the notebook. A blocked G inside it isn't a drop.
	key(KEY_J); key(KEY_J,false); await step(3)
	if not check(c.five_day.carrying(c.public,p.peer_id) and p.inventory.equipped=="parcel","the former drop key cannot release the parcel"): return
	var ledger=c.five_day.carbon
	var book=ledger.page
	var opened=game.ui_block and c.panel.is_visible_in_tree() and c.modal_key==ledger.MODAL
	var readable=is_instance_valid(book) and book.is_visible_in_tree() and not book.pages.is_empty()
	if not check(opened and readable and book.sheet().id=="D1-02" and book.sheet().live,"J opens the live 101 page in the actual notebook"): return
	await capture_endpoint("counter-ledger")
	key(KEY_J); key(KEY_J,false); await step(3)
	var closed=not game.ui_block and not c.panel.visible and c.modal_key.is_empty()
	if not check(closed and not is_instance_valid(ledger.veil) and (not is_instance_valid(book) or not book.is_inside_tree()),"a second J closes the page and releases modal input"): return
	if not check(c.five_day.can_set_down_parcel() and box==c.five_day.parcel and box.visible and c.five_day.moving_parcel.collision_layer==0,"same equipped carton ready to set down, no ground copy"): return
	key(KEY_G); key(KEY_G,false); await step(14)
	print("DISPATCH G holder=",c.public.five_day.world.cargo.holder," gear=",p.inventory.equipped," notice=",c.notice_kind," ",c.notice.text)
	if not check(c.public.five_day.world.cargo.holder==0 and box==c.five_day.parcel and box.visible and c.five_day.moving_parcel.collision_layer==4 and c.five_day.dispatch.pending==0,"G sets down the same box and exposes only the actual pickup"): return
	check(c.handbook.destination()=="five_cargo" and "捡起" in c.goal_text(),"G routes to the single ground pickup")
	await aim(c.five_day.moving_parcel)
	if not check(c.aim()=="five_cargo","the dropped carton can be selected next to the dispatch counter"): return
	key(KEY_E); key(KEY_E,false); await step(12)
	print("DISPATCH E holder=",c.public.five_day.world.cargo.holder," gear=",p.inventory.equipped," notice=",c.notice_kind," ",c.notice.text)
	check(c.five_day.carrying(c.public,p.peer_id) and c.five_day.dispatch.pending==0 and box==c.five_day.parcel,"E collects from the floor and never replays the clerk's offer")
	check(c.five_day.moving_parcel.collision_layer==0 and c.notice_kind=="activity" and c.notice.text=="已接手包裹","ground recovery retires the pickup and reports a handoff, not a second counter receipt")
	check(is_zero_approx(c.five_day.dispatch.balance.reading),"the dropped parcel does not weigh twice")
	check(c.handbook.destination()=="five_aunt" and "路口" in c.goal_text() and p.inventory.equipped=="parcel","ground recovery directly equips and restores the route")

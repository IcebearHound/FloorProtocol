extends "res://dev/qa_five_day_continuous.gd"
## Start at a real hatch boundary. No injected pressure, injury or inventory.
const Feedback=preload("res://scripts/interaction_feedback.gd")
const Handle=preload("res://scripts/campaign/second_handle.gd")
const Items=preload("res://scripts/campaign/physical_items.gd")
var current_job=""
const Dial=preload("res://scripts/campaign/hatch_dial.gd")

func route():
	await fifth_day_refuge_route()
	if c.public.five_day.event=="D5-07":
		var spent=c.public.five_day.injury.get("used",[])
		check(spent.count(Handle.TOOL)==int(Handle.collected(c.public)),"medical handoff notes exactly the cuff that took a bite")

func aim(target: Node3D):
	await super.aim(target)
	if c.public.five_day.event=="D5-06" and not current_job.is_empty():
		if current_job=="pin":
			check(p.held_arms.is_visible_in_tree() and p.arm_motion.item_models.hatch_bar.is_visible_in_tree() and p.arm_motion.grip_error<.003,"the operator carries one red bar in the hand en route to the seat")
		await capture_endpoint("look-"+current_job)

func pause_insertion() -> bool:
	var h=c.five_day.hatch_struggle
	var partial=float(c.model.data.five_day.holds.pin.progress)
	key(KEY_E,false,true); await step(8)
	await capture_endpoint("pin-interrupted")
	if not check(h.grip(p).is_empty() and not h.rod.visible and p.arm_motion.item_models.hatch_bar.is_visible_in_tree() and p.held_arms.is_visible_in_tree(),"interruption returns the one rod to the hand instead of leaving it in mid-air"): return false
	if not check(is_equal_approx(partial,c.model.data.five_day.holds.pin.progress) and not h.state().pin_spent,"interruption retains pin progress without consuming the part"): return false
	key(KEY_E,true,true)
	return true

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if c.public.five_day.event!="D5-06": return await super.physical(task_id,move_to_station)
	var w=c.five_day; var h=w.hatch_struggle
	var before=int(w.preparation.reserve.state().goods.parts)
	var hp=float(p.health)
	current_job=task_id
	var ok=await super.physical(task_id,move_to_station)
	current_job=""
	if not ok: return false
	match task_id:
		"press":
			if not check(h.next_step().key=="five_final_bar" and c.handbook.destination()=="five_final_bar","a seated stop frees the solo player to take the red handle"): return false
			var boxes=[c.targets.five_hatch]
			for key in h.edges:
				var pad=c.targets[key]
				var bounds=AABB(pad.position-pad.get_child(0).shape.size*.5,pad.get_child(0).shape.size)
				for other in boxes:
					var dims=other.get_child(0).shape.size
					if not check(not bounds.intersects(AABB(other.position-dims*.5,dims)),"independent co-op triggers: "+key+" / "+str(other.name)): return false
				boxes.append(pad)
			if not check(h.state().stop and not c.panel.visible,"treadle catches without opening a modal"): return false
			if not check(not h.pressers.has(p.peer_id),"the foot is up on the authority at key release"): return false
			# Collision layers are presented once per render, not once per
			# fixed tick. Wait for the new frame before testing its ray.
			if DisplayServer.get_name()=="headless": await process_frame
			else: await RenderingServer.frame_post_draw
			await step()
			if not check(c.aim() not in h.edges and c.targets.five_pressure_0.collision_layer==0,"stable stop retires the idle pedal until it can relieve load"): return false
			# Stay in place long enough to hear the stop start slipping.
			for i in 960:
				if float(c.public.five_day.pressure)>=13.: break
				await step()
			var peak=float(c.public.five_day.pressure)
			if not check(peak>=13. and c.aim() in h.edges,"mechanical stop buys time but does not clear incoming load"): return false
			if not check(c.hatch_meter.is_visible_in_tree() and c.hatch_meter.stop and c.hatch_meter.state=="止挡在滑" and c.hatch_meter.pad_caption=="可回踩卸力","pressure meter shows a slipping stop, not another held pad"): return false
			await capture_endpoint("slip")
			if OS.get_environment("FLOOR_PROTOCOL_HATCH_TEAM")=="1":
				if not team_pads(h): return false
				for i in 360:
					if c.model.data.five_day.grace<=0: break
					await step()
			key(KEY_E,true,true)
			for i in 65:
				held_poll(KEY_E); await step()
			key(KEY_E,false,true); await step()
			if not check(not h.pressers.has(p.peer_id) and not w.inputs.has(p.peer_id) and h.count()==1,"foot releases immediately, only the solo stop remains"): return false
			await step(3)
			if not check(float(c.public.five_day.pressure)<peak-3. and h.state().stop,"stepping back onto the same pad unloads it without another task"): return false
		"bar":
			if not check(h.next_step().key=="five_final_pin" and c.handbook.destination()=="five_final_pin","the operator's pointer follows the bar to the pin"): return false
			if not check(not c.panel.visible and p.inventory.equipped=="hatch_bar" and h.state().holder==p.peer_id,"pulling the red handle puts the original rod directly into the operator's hand"): return false
			if not check(int(w.preparation.reserve.state().goods.parts)==before,"retrieval consumes no pin"): return false
		"pin":
			await step(5)
			if not check(h.state().pin_spent and int(w.preparation.reserve.state().goods.parts)==before-1 and not Items.owned(c.public,p.peer_id).has("hatch_bar"),"seat consumes one pin and removes the held prop"): return false
			var wound=w.wound_visuals
			var protected_arm=Handle.collected(c.public)
			var loss=8. if protected_arm else 18.
			print("BITE before=",hp," after=",p.health," guarded=",protected_arm)
			if not check(is_equal_approx(p.health,maxf(1.,hp-loss)),"guarded and bare bites have different damage floors"): return false
			if not await opening_sequence(h,wound): return false
			if not check(protected_arm==(is_instance_valid(wound.guard) and wound.guard.is_visible_in_tree() and wound.guard.layers==2),"only a collected cuff appears on the patient's own first-person arm"): return false
			if not check(wound.grip.visible and wound.fingers.is_visible_in_tree() and wound.patient_arm.visible and not c.panel.visible,"the trapped arm is the local player's skinned arm, not a popup"): return false
			var cloth=wound.rolled
			var gap_mark=h.fittings.split.global_position
			var blade=wound.fingers.limb
			var arm=wound.view_solver.chains.right
			var elbow=wound.view_solver.world_pose(arm.forearm).origin
			var wrist=wound.view_solver.world_pose(arm.hand).origin
			var slip=blade.to_global(Vector3(.100,0,0)).distance_to(gap_mark)
			var cuff=cloth[0].global_position
			var relative=(cuff-elbow).dot(wrist-elbow)/elbow.distance_squared_to(wrist)
			print("CUFF lip_mm=",slip*1000.," wrist=",wrist," elbow=",elbow," roll=",relative," forearm=",blade.global_basis.x.length()*.1)
			check(cloth[0].is_visible_in_tree() and cloth[0].layers==2 and relative>.1 and relative<.24,"the rolled jacket clears the grip")
			check(cloth[1].global_position.distance_to(elbow)<.002,"sleeve tracks the live elbow")
			check(slip<.001 and blade.material_override is ShaderMaterial,"anchored hand and skin finish")
			if not check(h.rod.visible and h.fittings.stem.visible and h.rod.position.z<h.at.z-.10,"red handle is visible clear of the spare bar"): return false
			key(KEY_TAB); key(KEY_TAB,false); key(KEY_B); key(KEY_B,false); await step(3)
			if not check(not c.panel.visible and not c.campaign_inventory.slots.visible and not c.handbook.quickbar.visible and not c.crosshair.visible,"a trapped hand cannot open inventory or phone; equipment shortcuts withdraw"): return false
			await capture_endpoint("grip")
			return await test_pull(h)
		"latch":
			await step(5)
			if not check(h.fittings.lip.boards.all(func(row):return row.board.mesh==row.original and not row.front.visible),"latch restores the unsplit painted leaf and its thickness"): return false
			if not check(not w.wound_visuals.grip.visible and h.escape.poses.is_empty(),"release restores the camera and frees the injured arm"): return false
			if not check(not h.fittings.visible and not c.interaction_indicator.escape_cue.is_visible_in_tree(),"dawn clears the rescue cues and fitting lights"): return false
			if not check(h.fittings.latch.is_visible_in_tree() and is_zero_approx(h.fittings.latch.rotation.x) and h.fittings.pads.all(func(row):return row.shoe.is_visible_in_tree() and row.lamp.emission_energy_multiplier==0.),"the real handle stays down and all three pedals remain in place"): return false
			if not check(not c.hatch_meter.is_visible_in_tree() and c.campaign_inventory.slots.visible and c.handbook.quickbar.visible and c.crosshair.visible,"no pressure meter after latching and field controls return"): return false
			if not check(h.state().latched and int(w.preparation.reserve.state().goods.parts)==before,"latch never spends a second pin"): return false
	return true

func opening_sequence(h,wound) -> bool:
	var lip=h.fittings.lip
	var split=h.fittings.split
	for mark in [.38,.84,1.32]:
		for i in 100:
			if float(h.state().load_seconds)>=mark: break
			await step()
		if DisplayServer.get_name()=="headless": await process_frame
		else: await RenderingServer.frame_post_draw
		if not check(not is_instance_valid(p.impact.shot) and p.camera.current,"the real hatch stays in view at %.2f"%mark): return false
		if mark<.48:
			if not check(lip.boards.size()==2 and lip.boards.all(func(row):return row.front.is_visible_in_tree() and row.board.mesh==row.back),"both original wood surfaces buckle in front of the bar"): return false
			var wood=lip.boards[1].front
			var edge=wood.to_global(wood.mesh.get_aabb().end)
			if not check(edge.y-h.fittings.global_position.y>.11 and not wound.fingers.is_visible_in_tree(),"edge rises before any fingers emerge"): return false
			await capture_endpoint("hatch-lift")
		elif mark<1.:
			var palm=wound.fingers.global_position
			if not check(wound.fingers.is_visible_in_tree() and palm.distance_to(wound.grip.global_position)>.14,"hand travels from the gap before catching the wrist"): return false
			for point in [split.global_position,palm,wound.grip.global_position]:
				if not check(p.camera.is_position_in_frustum(point),"opening, moving palm and patient's arm share the frame"): return false
			await capture_endpoint("hatch-reach")
		else:
			if not check(wound.fingers.global_position.distance_to(wound.grip.global_position)<.001,"the same moving palm closes on the skinned arm"): return false
	return true

# Simulated local roles for one host tick, not ENet clients. Join after
# the solo stop has caught. Never change the stop, pressure or event flags.
func team_pads(h) -> bool:
	var f=c.model.data.five_day
	for id in range(2,9):
		game.roster[id]=game.roster[1].duplicate(true)
		game._spawn_player(id)
		c.member_tokens[id]="pad-role-"+str(id)
		c.ready_peers[id]=true
		game.players[id].position=c.five_day.approach(h.edges[id-2]) if id<=4 else c.Layout.bathroom_spawn(c,id)
	for i in 3: h.request(i+2,h.edges[i])
	h.tick(0.)
	var s=h.state()
	var ok=check(h.participants().size()==8 and s.pressed_pads==7 and h.count()==4,"three different live pads plus the installed stop; eight ready roles")
	ok=check(s.pad_actors==[2,3,4],"each accepted foot has one replicated owner") and ok
	var plan=h.roles(s,h.participants(),3,0)
	ok=check(plan.feet=={2:0,3:1} and 4 in plan.runners and 1 in plan.runners,"two held pads plus the stop leave an extra foot free to move") and ok
	h.request(3,h.edges[0])
	ok=check(h.pressers.get(3,{}).get("key","")==h.edges[1],"a second identity cannot take an occupied pad") and ok
	c.member_tokens[3]="different-operator"
	h.tick(0.)
	h.fittings.sync(h,f,s)
	var pads=h.fittings.pads
	var slots=h.roles(s,h.participants(),3,1)
	ok=check(s.pad_actors==[2,0,4] and slots.feet=={2:0,4:2} and not slots.feet.has(1),"a replaced token frees its pad, never sending the operator back to it") and ok
	ok=check(s.pressed_pads==5 and h.count()==3 and pads[1].shoe.rotation.x<-.3 and is_zero_approx(pads[0].shoe.rotation.x) and is_zero_approx(pads[2].shoe.rotation.x),"only the released treadle rises on identity change") and ok
	for id in range(2,9):
		game.players[id].queue_free()
		game.players.erase(id); game.roster.erase(id)
		c.member_tokens.erase(id); c.ready_peers.erase(id)
	h.tick(0.)
	return check(s.pressed_pads==0 and h.count()==1 and f.grace>0,"disconnect drops all simulated feet and keeps the original stop with grace") and ok

func test_pull(h) -> bool:
	var e=h.escape
	for i in 95:
		if e.state().clock>=.055: break
		await step()
	if not check(e.state().beat=="sweep" and h.state().load_seconds>1.26,"needle waits for the hand to close"): return false
	var nonce=e.state().round
	key(KEY_H); key(KEY_H,false); key(KEY_LEFT); key(KEY_LEFT,false)
	e.request(p.peer_id,"mode_hold"); e.request(p.peer_id,"hold")
	if not check(e.state().beat=="sweep" and e.state().progress==0.,"neither old hold nor arrow packets can bypass the dial"): return false
	key(KEY_SPACE); key(KEY_SPACE,false); key(KEY_SPACE); key(KEY_SPACE,false)
	await step(3)
	var ui=Feedback.campaign(c,c.aim())
	if not check(c.interaction_indicator.escape_cue.is_visible_in_tree() and ui.beat=="miss" and ui.misses==1 and ui.step==0,"early double tap costs one miss, not two"): return false
	await capture_endpoint("wrong")
	for i in 60:
		if e.state().beat=="sweep" and e.state().clock>=.02: break
		await step()
	e.request(p.peer_id,nonce)
	if not check(e.state().beat=="sweep" and e.state().round!=nonce and e.state().misses==1,"previous round cannot score or burn the new attempt"): return false
	var fatal=OS.get_environment("FLOOR_PROTOCOL_HATCH_DRAG")=="1"
	var observed=[]
	var withdrawing=false
	for i in 410:
		var s=e.state()
		if s.beat=="drag": break
		if c.public.five_day.done.has("release") or c.failure: break
		if not fatal or s.phase==0: tap_hatch()
		await step()
		var phase=int(s.phase)
		if phase==2 and not withdrawing and s.progress>1.04:
			await capture_endpoint("hatch-withdraw")
			var hand=c.five_day.wound_visuals.fingers
			withdrawing=hand.extension>0. and hand.extension<.85 and hand.position.length()>.08
		if phase<3 and s.progress>.25 and phase not in observed:
			observed.append(phase)
			await capture_endpoint("pull-"+str(phase))
			var fingers=c.five_day.wound_visuals.fingers
			var angle=fingers.digits[3][0].rotation.y
			if not check(angle<-.33 if phase>=1 else absf(angle)<.04,"index finger peels off with actual effort: "+str(phase)): return false
	if fatal:
		await test_drag(h)
		return false # End this route at the restored pre-grab checkpoint.
	await step(4)
	check(withdrawing and h.fittings.lip.bent and not c.five_day.wound_visuals.grip.visible,"the arm withdraws but the edge stays up until the latch is pulled")
	await capture_endpoint("hatch-unlatched")
	return check(observed==[0,1,2] and c.public.five_day.done.has("release") and e.state().misses==1 and c.public.five_day.injury.token==c.member_tokens[p.peer_id],"three timed hits after a miss preserve the patient's identity")

func test_drag(h):
	var s=h.escape.state()
	if not check(s.phase==1 and s.misses==2 and s.beat=="drag" and not s.ready,"timeout after a hit is still the second strike"): return
	var saved=JSON.parse_string(JSON.stringify(s))
	check(h.escape.valid(saved),"irreversible drag survives the save codec")
	saved.misses=1
	check(not h.escape.valid(saved),"inconsistent lethal save rejected")
	h.escape.request(p.peer_id,s.round)
	for i in 60:
		if Dial.descent(s)>=.62: break
		await step()
	await capture_endpoint("hatch-drag")
	var under=h.fittings.to_local(p.camera.global_position)
	check(under.y<-.15 and absf(under.x)<.55 and under.z>.08 and under.z<.55 and h.fittings.lip.basis.z.y>.9,"camera crosses the actual open front half before blackout")
	for i in 55:
		if c.failure: break
		await step()
	if not check(c.failure and c.public.five_day.failure=="hatch_drag" and p.fully_dead() and not c.public.five_day.done.has("release"),"death, not rescue, pressure failure or release"): return
	await capture_endpoint("hatch-executed")
	c.request("retry")
	for i in 180:
		await process_frame
		if not c.failure and c.active and not game.campaign_loading.busy: break
	p=game.local_player
	check(not c.failure and not p.downed and c.public.five_day.injury.is_empty() and c.five_day.hatch_struggle.escape.state().is_empty(),"retry clears the lethal round and restores the pre-grab victim")

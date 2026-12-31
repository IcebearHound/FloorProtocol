extends "res://dev/qa_five_day_continuous.gd"
## Start from a fresh save and make the normal accusation. Deliberately do not
## flee, then use the real failure menu and replay the parcel event normally.
const Interior=preload("res://dev/qa_early_indoor_escape.gd")
var danger_exercised=false
var danger_choice="accuse"
func _initialize():
	var selected=OS.get_environment("FLOOR_PROTOCOL_EARLY_DANGER_CHOICE")
	if selected in ["accuse","speaker","enter","retreat"]: danger_choice=selected
	super._initialize()
func route():
	Interior.metadata(self,danger_choice,"started")
	if not check(c.public.five_day.event in ["D1-01","D1-02"] and not c.public.five_day.branches.has("invitation"),"early branch begins from an actual fresh or undecided invitation source"): return
	await super.route()
	Interior.metadata(self,danger_choice,"finished",{"danger_exercised":danger_exercised,"branches":c.public.five_day.branches,"contact":c.five_day.invitation.state()})
func invitation_threshold() -> bool:
	var invitation=c.five_day.invitation
	if not check(is_instance_valid(invitation.unit) and is_instance_valid(invitation.cup),"actual Unit101 and original empty cup are available"): return false
	if not await walk("public corridor outside actual 101 opening",invitation.entry+invitation.unit.global_basis.x*1.55-invitation.unit.global_basis.z*.4): return false
	if not await wait_actor("aunt","invitation_wait",1800): return false
	if not await walk_line("actual final 101 threshold step",invitation.entry+invitation.unit.global_basis.x*1.08-invitation.unit.global_basis.z*.4,false,.09): return false
	await aim(c.targets[invitation.CUP])
	if not check(invitation.at_threshold(p) and not invitation.Reach.accessible(p,c.targets[invitation.CUP]),"the cup must be readable from the indicated doorstep without arm's reach"): return false
	for i in 600:
		if c.public.five_day.done.has("threshold") or c.failure: break
		await step()
	await step(8)
	return check(c.public.five_day.done.has("threshold") and not c.public.five_day.branches.has("invitation") and int(invitation.state().observer)==p.peer_id and not c.public.five_day.world.actors.aunt.chasing,"real cup sight and shadow preserve the final retreat choice")
func invitation_cross_and_release() -> bool:
	var invitation=c.five_day.invitation
	# Use the opening's opposite side from her room-side waiting capsule.
	# The normal swept player body must cross; no positional task request.
	if not await walk_line("align with clear side of original 101 opening",invitation.entry+invitation.unit.global_basis.x*.85+invitation.unit.global_basis.z*.2): return false
	var crossing=invitation.entry-invitation.unit.global_basis.x*1.15+invitation.unit.global_basis.z*.2
	# Stop ordinary inward movement as soon as the actual grip latches. A
	# destination-only walker would continue dragging the held forearm before
	# the test could witness contact, then report the later release as a miss.
	var frames=0; var still=0; var previous=p.global_position
	while frames<240:
		var phase=str(invitation.state().get("contact_phase",""))
		if phase in ["holding","released"] or c.failure or p.downed: break
		var toward=crossing-p.global_position; toward.y=0
		if toward.length()<.18: break
		p.yaw=atan2(-toward.x,-toward.z); p.pitch=0.0
		Input.action_press("forward"); await step(); frames+=1
		still=still+1 if p.global_position.distance_to(previous)<.001 else 0; previous=p.global_position
		if still>90: break
	Input.action_release("forward"); await step(2)
	journeys.append({"label":"continue across original 101 opening until actual contact","frames":frames,"end":str(p.position-c.ORIGIN),"goal":str(crossing-c.ORIGIN),"contact_phase":str(invitation.state().get("contact_phase","")),"navigation":"ordinary controller crossing"})
	print("CONTINUOUS_INVITATION_CROSSING ",journeys[-1])
	contact_trace("crossing-stopped")
	for i in 120:
		if i%12==0: contact_trace("approach-wait-"+str(i))
		if invitation.state().get("contact_phase","")=="holding" or c.failure: break
		if invitation.state().get("contact_phase","")=="released": break
		await step()
	var s=invitation.state()
	if not check(c.public.five_day.done.has("enter") and c.public.five_day.branches.get("invitation","")=="enter" and s.get("contact_phase","")=="holding" and int(s.get("grabbed",0))==p.peer_id,"actual entry waits for original rendered forearm contact before holding"): return false
	if not check(not c.public.five_day.world.actors.aunt.chasing and not c.five_day.carrying(c.public,p.peer_id) and c.public.five_day.items.parcel,"actual grip pauses pursuit and drops the conserved parcel"): return false
	if not check(c.goal_text().contains("往门外挣") and c.State.FiveDay.objective(c.public,p.peer_id+1).contains("让开门口"),"no errand during a hold; the other resident leaves the exit clear"): return false
	var onset=p.health
	if not check(p.restrained() and p.impact.kind=="wrist","confirmed wrist contact briefly holds the receiver's view"): return false
	await step(14)
	await capture_endpoint("101-lunge")
	for frame in 39:
		if not p.restrained(): break
		await step()
	if not check(not p.restrained() and p.health>=onset and s.contact_phase=="holding" and is_zero_approx(s.effort),"the uninjured wrist is still physically held, ready for manual release"): return false
	await capture_endpoint("101-actual-grip")
	if DisplayServer.get_name()!="headless":
		var dial=c.icon_hints.wrist
		if not check(is_instance_valid(dial) and dial.is_visible_in_tree() and dial.face.cap=="S" and dial.face.towards.y>.9 and is_zero_approx(dial.face.fraction),"stationary latch faces back and does not accrue effort"): return false
		if not check(c.five_day.interaction.grip_exit(c.public,p.peer_id+1,p.yaw).is_empty(),"only the captured player sees the wrist"): return false
		p.pitch=-.84
		await step(4)
		await capture_endpoint("101-arm")
	var pull=0.; var turned=false
	var start=p.global_position; var outward=invitation.unit.global_basis.x.normalized()
	p.yaw=atan2(-outward.x,-outward.z); p.pitch=0.0
	Input.action_press("forward")
	for i in 300:
		if invitation.state().get("contact_phase","")=="released" or c.failure: break
		await step()
		if is_instance_valid(c.icon_hints.wrist) and c.icon_hints.wrist.is_visible_in_tree():
			var sample=c.icon_hints.wrist.face
			if sample.cap=="W" and sample.towards.y<-.9 and sample.down: turned=true
			if pull<.29 and sample.fraction>=.29: await capture_endpoint("101-escape")
			pull=maxf(pull,sample.fraction)
	Input.action_release("forward"); await step(2)
	s=invitation.state()
	if DisplayServer.get_name()!="headless":
		print("LIVE_PULL ",[turned,pull,s.effort])
		check(turned and pull>0. and pull<=float(s.effort)/invitation.FREE_SECONDS+.001,"dial turns with the exit and never leads authoritative effort")
		check(not is_instance_valid(c.icon_hints.wrist) or not c.icon_hints.wrist.is_visible_in_tree(),"no stale dial during the chase")
	return check(s.get("contact_phase","")=="released" and int(s.get("grabbed",0))==0 and (p.global_position-start).dot(outward)>.04 and c.public.five_day.world.actors.aunt.chasing,"real outward controller movement releases the actual grip before pursuit")
func contact_trace(tag: String):
	var invite=c.five_day.invitation; var contact=invite.contact; var body=c.five_day.actors.get("aunt"); var s=invite.state()
	var row={"tag":tag,"phase":s.get("contact_phase",""),"seconds":s.get("contact_seconds",0),"model_time":float(c.model.data.total_time),"until":c.model.data.five_day.world.actors.aunt.get("until",0),"player":str(invite.unit.to_local(p.global_position)),"player_yaw":p.yaw,"error":contact.last_error,"lane":str(contact.cached_lane)}
	if is_instance_valid(body): row["aunt"]=str(invite.unit.to_local(body.global_position)); row["aunt_yaw"]=body.rotation.y; row["physical_body"]=contact.physical_body_ready(body,p)
	for pair in [["receiver",contact.receiver_pose],["aunt_pose",contact.aunt_pose]]:
		var pose=pair[1]
		if is_instance_valid(pose): row[pair[0]]={"blend":pose.pose_blend,"serial":pose.rendered_serial,"target_serial":pose.target_receiver_serial,"age":Time.get_ticks_msec()-pose.observed_at,"rig_same":pose.rendered_rig_transform.is_equal_approx(pose.rig.global_transform),"hand_error":pose.hand_error,"contact_error":pose.contact_error}
	for pair in [["arm",contact.arm_mesh],["aunt_surface",contact.aunt_surface]]:
		if is_instance_valid(pair[1]): row[pair[0]]={"age":Time.get_ticks_msec()-pair[1].observed_at,"error":pair[1].error}
	if is_instance_valid(body) and is_instance_valid(contact.receiver_pose) and is_instance_valid(contact.aunt_pose): row["physical"]=contact.physical_ready(body,p); row["geometry"]=contact.geometry_ready(p,.04)
	print("QA_ENTER_CONTACT_TRACE ",JSON.stringify(row))
func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id=="question" and danger_choice=="speaker" and not danger_exercised:
		var question=c.State.FiveDay.find_task(c.public,"question")
		return check(not question.is_empty() and not question.required and c.public.five_day.done.has("parcel") and not c.public.five_day.done.has("question") and not c.public.five_day.branches.has("invitation"),"actual speaker route skips optional itinerary without recording an unspoken question")
	if task_id!="excuse" or danger_exercised or c.public.five_day.event!="D1-02":
		return await super.physical(task_id,move_to_station)
	danger_exercised=true
	var token=c.member_tokens[1]; var repair=c.public.five_day.codes.repair
	if not check(not c.public.five_day.world.actors.aunt.chasing,"private callback keeps accusation undisclosed"): return false
	if danger_choice in ["enter","retreat"]:
		if not await invitation_threshold(): return false
		if not check(not c.public.five_day.world.actors.aunt.chasing,"actual 101 threshold leaves the final retreat opportunity"): return false
		await capture_endpoint("101-threshold")
	if danger_choice=="retreat":
		var invitation=c.five_day.invitation
		if not await walk_line("step back from original 101 threshold",invitation.entry+invitation.unit.global_basis.x*1.65-invitation.unit.global_basis.z*.4): return false
		return check(c.public.five_day.branches.get("invitation","")=="retreat" and not c.public.five_day.world.actors.aunt.chasing,"actual last retreat ends invitation without a chase")
	if danger_choice=="enter":
		if not await invitation_cross_and_release(): return false
	elif not await super.physical(danger_choice): return false
	if not check(c.public.five_day.world.actors.aunt.chasing,"normal "+danger_choice+" starts the physical pursuer"): return false
	var health=p.health; var first_hit=false
	for i in 1800:
		await step()
		if p.health<health:
			first_hit=true; break
	if not check(first_hit and not p.downed and p.health>0,"first real pursuit hit is survivable"): return false
	if not check(not c.five_day.carrying(c.public,1) and c.public.five_day.items.parcel and not c.public.five_day.world.cargo.stored,"real hit drops the one parcel and preserves its entitlement"): return false
	await capture_endpoint("danger-first-hit")
	if DisplayServer.get_name()!="headless":
		check(c.survival.blood.stains.size()==3 and c.survival.blood.stains[0].node.size.x>0.,"the first real attack deposits peripheral droplets")
	for i in 2400:
		if c.failure or p.downed: break
		await step()
	if not check(not c.failure and p.downed,"real hit starts the rescue window"): return false
	await abandon_downed()
	if not check(c.failure and p.fully_dead() and c.modal_key=="failure","repeated actual attacks reach the normal local failure panel"): return false
	await capture_endpoint("danger-failure")
	var retry: Button
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.get_script()==preload("res://scripts/field_key.gd") and button.legend=="Enter" and button.accessibility_name.begins_with("重试") and button.accessibility_name.contains("已领取包裹"):
			retry=button
			break
	if not check(is_instance_valid(retry) and not retry.disabled,"failure exposes the actual checkpoint recovery button"): return false
	if not await opening_click(retry,"click the marked parcel checkpoint"): return false
	await step(165); p=game.local_player
	check(c.survival.blood.stains.is_empty(),"no spray left over after retry")
	if not check(not c.failure and not p.downed and not game.ui_block and c.public.five_day.event=="D1-02","actual retry restores a playable parcel checkpoint without resetting Day1 repair"): return false
	if not check(c.member_tokens[1]==token and c.public.five_day.codes.repair==repair and "D1-01" in c.public.five_day.history,"retry retains the original identity, session codes and completed repair history"): return false
	if not await phone("sms"): return false
	if not await super.physical("parcel"): return false
	if not check(c.five_day.carrying(c.public,1) and c.five_day.moving_parcel!=null,"actual pre-invitation checkpoint retains the one conserved parcel after retry"): return false
	if not await super.physical("question"): return false
	if not await phone("private_call"): return false
	return await super.physical(task_id,move_to_station)

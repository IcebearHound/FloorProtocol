extends "res://dev/qa_reception_field_guide.gd"
## Exercise the presentation from the real station route and carried save.
var previous_phase=""

func safe07_walk_anchor(label: String,at: Vector3) -> bool:
	var props=c.safe07.service_view
	if label=="medical" and previous_phase=="register":
		await step(3)
		var bed=c.safe07.live_row(p.peer_id).bed
		check(props.papers.stamp.is_visible_in_tree() and props.papers.assigned.text=="%02d  床"%(bed+1),"the clerk returns the original stub with the assigned bed and registration stamp")
		check(c.safe07.hint("register").is_empty(),"finished register no longer prompts an action")
		await capture_endpoint("signed-copy")
	if label=="meal" and previous_phase=="medical":
		await step(3)
		check(props.seal.is_visible_in_tree() and not props.reader.visible and c.safe07.hint("medical").is_empty(),"completed examination leaves only the cross on the wrist")
		await capture_endpoint("checked-band")
	if not await super.safe07_walk_anchor(label,at): return false
	if label=="meal":
		if not await walk_line("old dining-table reach",c.map.to_global(Vector3(0,0,-2.1))): return false
		c.request("safe07","take","meal")
		await step(2)
		var id=p.peer_id
		if not check(not c.safe07.work.has(id) and not c.safe07.live_row(id).meal_taken,"no taking a serving from the former table across the room"): return false
	return true

# Optional second path: leave every station with the normal controller
# and come back. Do not complete the first attempt or mint a second dish.
func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	if not await super.walk_line(label,to,sprint,precision): return false
	if not "--interrupt-service" in OS.get_cmdline_user_args() or not label.begins_with("actual SAFE-07 station: "): return true
	var station=label.get_slice(": ",1)
	var safe=c.safe07; var props=safe.service_view; var id=p.peer_id
	var at=p.global_position
	var before=safe.profile(id).duplicate(true)
	var hp=p.health
	await aim(c.targets[station])
	key(KEY_E); key(KEY_E,false)
	await step({"register":48,"medical":156,"meal":11,"safe_meal_table":65}[station])
	if not check(safe.work.has(id) and safe.work[id].station==station,"first attempt actually begins: "+station): return false
	if station=="safe_meal_table":
		if not check(props.setting.guest.shadow.visible and not props.papers.clipped,"the first reply arrives before leaving the table"): return false
	var away=Vector3.FORWARD if station in ["register","medical"] else Vector3.BACK
	if not await super.walk_line("leave "+station,at+away*1.34): return false
	await step(5)
	if not check(not safe.work.has(id) and safe.profile(id)==before and is_equal_approx(hp,p.health),"walking away grants no completion or health: "+station): return false
	if station=="safe_meal_table":
		check(props.papers.clipped and safe.bowls.size()==1 and not props.setting.guest.shadow.visible and not props.setting.opposite.visible,"cancelled meal returns the bowl and original ticket, not the echo")
	else:
		var actor=safe.actors[["register","medical","meal"].find(station)]
		check(actor.action.is_empty() and c.dialogue_audio.current.get("station","")!=station,"the attendant releases both gesture and speech: "+station)
		check(not props.papers.copy.visible and not props.ticket.visible and not props.cuff.visible and not props.arm.patient_arm.visible,"no ghost hand, stamp or slip after interruption: "+station)
	return await super.walk_line("return to "+station,at,false,.06)

func safe07_observe(tag: String,phase: String,id: int,token: String) -> Dictionary:
	# Sample the live prop before the parent awaits image encoding: the
	# host can finish the hand-off and release the rack slot meanwhile.
	var props=c.safe07.service_view
	var arm=props.arm
	previous_phase=phase
	if phase=="register":
		check(props.papers.copy.is_visible_in_tree() and not props.papers.stamp.visible and props.papers.assigned.text=="待 核","before the clerk signs there is no stamp or bed number")
		for i in 3:
			var item=["aid","battery","parts"][i]
			check(props.papers.counts[i].text==str(int(c.public.custody.get(item,0))),"B-07 item count: "+item)
	if phase=="medical":
		check(props.reader.is_visible_in_tree() and not props.seal.visible and props.pulse.front().emission_energy_multiplier>props.pulse.back().emission_energy_multiplier,"examination advances without granting the mark early")
	if phase in ["take","meal_bowl"]:
		var paper=props.papers
		var vessel=c.safe07.bowls.get(id)
		if phase=="take":
			var pending=c.safe07.pending_serving
			if not check(pending.get("peer",-1)==id and pending.has("slot"),"the server is passing this diner the original dish"):
				return await super.safe07_observe(tag,phase,id,token)
			vessel=c.safe07.serving_bowls[pending.slot]
		var rim=vessel.to_global(paper.RIM)
		check(paper.clip.is_visible_in_tree() and paper.clip.global_position.distance_to(rim)<.002 and paper.ticket.to_global(paper.TONGUE).distance_to(rim)<.002,"ticket and spring clip meet real porcelain: "+phase)
	if phase in ["register","medical","take","meal_bowl"]:
		check(arm.source_rig==p.equipment.rig and arm.patient_arm.is_visible_in_tree() and arm.meshes.size()>0,"original local rig presents its own arm: "+phase)
		check(arm.dressing.is_visible_in_tree()==not c.safe07.CounterService.record_for(c.public,token).is_empty(),"dressing agrees with personal medical handoff: "+phase)
		check(props.cuff.is_visible_in_tree() and props.number.text=="S-"+str(c.public.code),"wrist carries the registered number: "+phase)
		var point=p.camera.unproject_position(props.number.global_position)
		check(point.y<p.camera.get_viewport().get_visible_rect().size.y*.73 and not p.held_item.shows("phone"),"number readable above caption and no second handheld: "+phase)
	if phase in ["eat","meal_bowl"]:
		check(props.ticket.is_visible_in_tree() and props.serial.text==props.number.text,"counterfoil stays paired with the original number: "+phase)
		if phase=="meal_bowl":
			var bowl=c.safe07.bowls[id]
			check(bowl.to_global(Vector3(0,-.035,0)).distance_to(arm.palm_pose.origin)<.004,"actual serving touches palm")
		else:
			check(c.safe07.bowls[id].get_node("RiceAndStew").scale.x<1. and not props.papers.clipped,"first bite taken after setting the bowl down and detaching the ticket")
			check(props.setting.guest.shadow.is_visible_in_tree() and props.setting.guest.pigment.get_shader_parameter("density")>.4,"the first answering stroke casts a shadow behind the empty seat")
			check(arm.patient_arm.is_visible_in_tree() and arm.utensil_error<.003 and props.setting.dining,"same original sleeve reaches the chopsticks on the real table")
	if phase in ["closed_door","sleep"]:
		check(not props.cuff.visible and not props.ticket.visible and not arm.patient_arm.visible and not arm.view_light.visible,"no floating props or view light after dinner")
	return await super.safe07_observe(tag,phase,id,token)

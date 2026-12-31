extends "res://dev/qa_reception_field_guide.gd"
## Exercise the presentation from the real station route and carried save.
var previous_phase=""

# Sample the live underside of the fine tip and the wider lacquer grip.
# The two supports on a bowl are opposite points of the ceramic rim.
func marker_contacts(tag: String):
	var place=c.safe07.service_view.setting
	var mat=tag=="opposite"
	var hob=tag=="safe07-list-reach"
	if not mat and not expect_mark(): return
	var surface=place if mat else c.safe07.hot if hob else place.opposite if tag=="across" else c.safe07.serving_bowls[0]
	var height=.004 if mat else .955 if hob else .038
	var rim=not mat and not hob
	var error=0.
	for rod in place.pair:
		for handle in [false,true]:
			var piece=rod.get_child((5 if rim else 2) if handle else 0)
			var at=piece.get_aabb().position
			var along=(.299 if handle else .039) if rim else piece.position.z+at.z
			var foot=surface.to_local(rod.to_global(Vector3(0.,at.y,along)))
			error=maxf(error,absf(foot.y-height))
			if rim: error=maxf(error,absf(Vector2(foot.x,foot.z).length()-.131))
			if hob: error=maxf(error,maxf(0.,foot.z+4.98))
	print("MARKER_SEAT ",tag," offset_mm=",error*1000.)
	check(place.sticks.is_visible_in_tree() and error<.001,"both chopsticks meet the support: "+tag)

# A physics tick restores the authoritative dish; the evidence camera
# applies the close-up at render priority 6. Inspect the resulting frame,
# including when several physics ticks happen before a single draw.
func counter_frame():
	if DisplayServer.get_name()=="headless":
		await process_frame
		await physics_frame
	else:
		await RenderingServer.frame_post_draw

func capture_endpoint(tag: String="endpoint"):
	if tag in ["opposite","across","thirteenth","safe07-list-reach","safe07-withdraw-reach"]:
		await counter_frame()
		marker_contacts(tag)
	await super.capture_endpoint(tag)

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
	if label=="register" and "--counter-reach" in OS.get_cmdline_user_args():
		# Back up along the real queue, stopping between sight and hand reach.
		var counter=c.targets.register
		var spot=c.map.to_global(at)
		for i in 30:
			var eye=spot+c.Reach.EYE_OFFSET
			if eye.distance_to(c.Reach.nearest(counter,eye))>=2.18: break
			spot+=Vector3.BACK*.05
		if not await walk_line("outer registration queue",spot,false,.06): return false
		await aim(counter)
		if not check(c.aim()=="register" and not c.Reach.accessible(p,counter,2.),"see the clerk before reaching the paper"): return false
		var prompt=c.safe07.hint("register")
		if not check(prompt.contains("靠近接待台") and not prompt.contains("[ E ]"),"do not offer to sign from the queue"): return false
		key(KEY_E); key(KEY_E,false); await step(3)
		if not check(c.notice.text.contains("靠近接待台") and not c.safe07.work.has(p.peer_id) and not c.panel.visible,"E explains how to approach without starting paperwork"): return false
	if label=="meal":
		if not await walk_line("outer dining aisle beyond arm reach",c.map.to_global(Vector3(17.978,0,-16.65))): return false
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
	if station=="register": key(KEY_E,true,true)
	else: key(KEY_E); key(KEY_E,false)
	await step({"register":48,"medical":156,"meal":11,"safe_meal_table":65}[station])
	if not check(safe.work.has(id) and safe.work[id].station==station,"first attempt actually begins: "+station): return false
	if station=="safe_meal_table":
		if not check(props.setting.guest.shadow.visible and not props.papers.clipped,"the first reply arrives before leaving the table"): return false
	var away=Vector3.LEFT if station=="meal" else Vector3.BACK
	if not await super.walk_line("leave "+station,at+away*1.34): return false
	if station=="register": key(KEY_E,false,true)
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
	if phase in ["take","meal_bowl"]:
		var suit=c.safe07.counters.tunic
		var hip=suit.fitted_hip
		var fabric=suit.bodice
		var edge=suit.fitted_collar
		var top=fabric.to_global(Vector3.UP*.5)
		print("STITCH ",phase," hip=",fabric.global_position.distance_to(hip)," collar=",top.distance_to(edge))
		check(fabric.is_visible_in_tree() and suit.linen.is_visible_in_tree() and suit.skirt.is_visible_in_tree() and fabric.global_position.distance_to(hip)<.002 and top.distance_to(edge)<.002,"kitchen apron follows live hips and collar: "+phase)
		check(c.safe07.hot.to_local(hip).z< -5.74,"attendant stays behind the hob: "+phase)
	var line=c.safe07.fittings.ward.pass_rail
	if phase=="register":
		var clear=INF
		var above=INF
		var endpoints=true
		for slot in 8:
			var here=c.safe07.rack_position(slot)
			var dish=c.safe07.serving_bowls[slot]
			var foot=dish.get_child(0).get_aabb().position.y
			endpoints=endpoints and dish.position.distance_to(here)<.001 and absf(here.y+foot-.955)<.001
			for tick in 181:
				var v=line.pass_at(here,tick/180.)
				above=minf(above,v.y+foot-.955)
				for j in range(slot+1,8):
					var offset=v-c.safe07.rack_position(j)
					var xy=Vector2(offset.x,offset.z).length()-.270
					clear=minf(clear,maxf(xy,absf(offset.y)-.077))
			endpoints=endpoints and line.pass_at(here,1.).distance_to(line.COUNTER)<.001
		print("BAIN_MARIE clearance_mm=",clear*1000," support_mm=",above*1000)
		check(clear>.005 and above>-.0002 and endpoints and c.safe07.hot.has_node("BainMarie"),"all eight bowls have a clear slide onto the lip")
	if phase in ["register","meal_bowl"]:
		var lit=line.pilots.filter(func(n):return n.is_visible_in_tree()).size()
		check(lit==(8 if phase=="register" else 7),"only the occupied pads are on: "+phase)
	previous_phase=phase
	if phase=="register":
		var writing=p.arm_motion.signature
		if not check(is_instance_valid(writing) and writing.sheet.is_visible_in_tree() and writing.registering and writing.pen.visible and writing.ink.get_surface_count()>0,"two hands sign a live original"): return {"observation_valid":false}
		check(not props.papers.copy.visible and not props.cuff.visible and not c.safe07.live_row(id).register,"no second arm, stamp or issued wristband before the last stroke")
		check(writing.get_node("Cell0").text==c.safe07.live_row(id).serial and writing.get_node("Signer").text==p.name_tag,"the sheet identifies the applicant and actual signer")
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
	if phase in ["medical","take","meal_bowl"]:
		check(arm.source_rig==p.equipment.rig and arm.patient_arm.is_visible_in_tree() and arm.meshes.size()>0,"original local rig presents its own arm: "+phase)
		check(arm.dressing.is_visible_in_tree()==(not c.safe07.CounterService.record_for(c.public,token).is_empty()),"dressing agrees with personal medical handoff: "+phase)
		if phase=="meal_bowl":
			var table=c.map.get_node("P/Mounts/setting")
			var bowl=props.setting.opposite
			var pos=table.to_local(bowl.global_position)
			var point=c.map.to_local(table.global_position)
			var top=PhysicsRayQueryParameters3D.create(table.global_position+Vector3.UP*.35,table.global_position-Vector3.UP*.24,1)
			var hit=c.game.get_world_3d().direct_space_state.intersect_ray(top)
			check(not hit.is_empty() and absf(c.map.to_local(hit.position).y-point.y)<.012 and props.place.has_node("StitchedMat"),"real table top under the player's single mat")
			check(absf(pos.x-.025)<.001 and absf(pos.z+.674)<.001 and absf(pos.y+bowl.get_child(0).get_aabb().position.y)<.003,"opposite bowl rests on its worn ring")
		check(props.cuff.is_visible_in_tree() and props.number.text==c.public.wristbands[str(id)].serial,"wrist carries this passenger's registered number: "+phase)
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

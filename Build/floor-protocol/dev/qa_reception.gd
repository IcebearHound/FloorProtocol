extends "res://dev/qa_reception_field_guide.gd"
## Exercise the presentation from the real station route and carried save.
func safe07_walk_anchor(label: String,at: Vector3) -> bool:
	if not await super.safe07_walk_anchor(label,at): return false
	if label=="meal":
		if not await walk_line("old dining-table reach",c.map.to_global(Vector3(0,0,-2.1))): return false
		c.request("safe07","take","meal")
		await step(2)
		var id=p.peer_id
		if not check(not c.safe07.work.has(id) and not c.safe07.live_row(id).meal_taken,"no taking a serving from the former table across the room"): return false
	return true

func safe07_observe(tag: String,phase: String,id: int,token: String) -> Dictionary:
	var result=await super.safe07_observe(tag,phase,id,token)
	var props=c.safe07.service_view
	var arm=props.arm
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
			check(c.safe07.bowls[id].get_node("RiceAndStew").scale.x<1. and not arm.patient_arm.visible,"first bite taken after setting the bowl down")
	if phase in ["closed_door","sleep"]:
		check(not props.cuff.visible and not props.ticket.visible and not arm.patient_arm.visible and not arm.view_light.visible,"no floating props or view light after dinner")
	return result

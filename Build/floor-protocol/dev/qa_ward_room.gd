extends "res://dev/qa_clinic_shift.gd"
## Real D3-02 handoff, native clock, STOP=D3-03. The inherited path checks
## all three moving bodies, release/re-grip, voices, hands and kit transfer.
var reflected=[]

func inspect_gate(tag: String) -> bool:
	var ward=c.five_day.clinic; var rig=ward.fittings
	var hinge=c.door_pivot(ward.DOOR)
	var panel=hinge.get_node("Door_swing")
	var mounted=rig.shutter.get_node("PressureDoor")
	var bounds=mounted.get_aabb()
	var gap=rig.shutter.global_position.distance_to((hinge.global_transform*rig.shutter_offset).origin)
	print("WARD_GATE ",tag," hinge=",hinge.rotation.y," offset=",gap," profile=",bounds)
	var angle_ok=absf(hinge.rotation.y)>1.45 if tag=="open" else absf(hinge.rotation.y)<.02
	if not check(gap<.002 and angle_ok,"ironwork follows actual "+tag+" hinge"): return false
	if not check(panel.has_node("AssetCollision") and rig.shutter.find_children("*","CollisionObject3D",true,false).is_empty(),"original door owns the only solid, animated shutters have none"): return false
	return check(bounds.position.x>-.5 and bounds.end.x<.5 and bounds.position.y> -1.65 and bounds.end.y<.345 and bounds.end.z<.0631,"worn cover and pressure bar stay within original swinging grip envelope")

func inspect_room() -> bool:
	var ward=c.five_day.clinic; var rig=ward.fittings; var room=rig.room
	var table=room.table; var lamp=room.practical
	var top=(c.map.global_transform.affine_inverse()*table.global_transform*table.get_aabb()).end.y
	if not check(room.is_visible_in_tree() and table.is_visible_in_tree() and table.material_override==room.counter and absf(top-1.048)<.002,"same B01 table and 1.048 m support, no overlay plane"): return false
	if not check(is_instance_valid(lamp) and room.surfaces.size()==2 and room.work.is_visible_in_tree() and room.landing.is_visible_in_tree(),"only the existing counter and isolation door were refinished"): return false
	var time=room.Timekeeper.minutes(c.public)
	if not check(room.minute==time and absf(angle_difference(room.hands[1].rotation.z,-TAU*(time%60)/60.))<.001 and absf(angle_difference(room.hands[0].rotation.z,-TAU*(time%720)/720.))<.001,"ward clock agrees with this chapter's phone"): return false
	var shadows=RenderingServer.get_current_rendering_method()=="forward_plus" and game.neighborhood_shadows!=2
	if not check(room.work.shadow_enabled==shadows and not room.landing.shadow_enabled,"only the task lamp can spend a local shadow on supported settings"): return false
	var at=table.global_transform
	room.hide()
	var restored=room.surfaces.all(func(row):return row[0].material_override==row[1]) and is_equal_approx(lamp.omni_range,room.old_lamp[0]) and lamp.light_color==room.old_lamp[1] and is_equal_approx(lamp.light_specular,room.old_lamp[2])
	room.show()
	if not check(restored and room.surfaces.all(func(row):return row[0].material_override==row[2]) and table.global_transform==at,"ordinary room materials and practical return cleanly across hiding and showing"): return false
	print("WARD_DESK B01=",room.global_position-c.ORIGIN," top=",top," phone=",room.counter.get_shader_parameter("phone")," kit=",room.counter.get_shader_parameter("kit"))
	return check(room.counter.get_shader_parameter("has_kit") and room.counter.get_shader_parameter("has_linen")==rig.cloth.visible,"only present stock touches the new surface")

func watch():
	super.watch()
	var rig=c.five_day.clinic.fittings
	if not rig.active_echo: return
	for i in rig.slats.size():
		if rig.slats[i].emission_energy_multiplier>.08 and i not in reflected: reflected.append(i)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	match task_id:
		"door":
			if not inspect_gate("closed"): return false
			if not check(reflected.size()==6,"the two knocks still pass through every independent louvre"): return false
		"extension":
			await capture_endpoint("ward-counter")
		"kit":
			await step(4)
			var room=c.five_day.clinic.fittings.room
			if not check(not room.counter.get_shader_parameter("has_kit"),"taking the original kit removes its contact shading"): return false
	return true

func route():
	if not inspect_room() or not inspect_gate("open"): return
	await super.route()

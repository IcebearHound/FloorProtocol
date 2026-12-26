extends "res://dev/qa_five_day_danger_continuous.gd"
## Resume the genuine D1-02 checkpoint. Approach by the front hall with the
## original parcel, turn into the recess, observe the tea and back away.
var landing: Node3D
var needle: MeshInstance3D
var closed_pose=Transform3D.IDENTITY

func look_at_101(target: Vector3,tag: String):
	for pass_index in 3:
		var delta=landing.to_global(target)-p.camera.global_position
		p.yaw=atan2(-delta.x,-delta.z)
		p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
		await step(3)
	await capture_endpoint(tag)

func inspect_fittings() -> bool:
	var invite=c.five_day.invitation
	var frame=invite.unit.get_node("DoorFrame")
	landing=frame.get_node_or_null("ReturnLanding")
	needle=frame.get_node_or_null("Door/SwallowKnot")
	if not check(is_instance_valid(landing) and is_instance_valid(needle) and needle.get_parent()==c.door_pivot(invite.DOOR),"only the keepsake moves with the working 101 door"): return false
	closed_pose=needle.global_transform
	var sign=invite.unit.get_node("EnamelSign/Lettering")
	if not check(sign.text=="101" and sign.is_visible_in_tree(),"original exterior enamel number remains visible"): return false
	var collisions=landing.find_children("*","CollisionObject3D",true,false)+needle.find_children("*","CollisionObject3D",true,false)
	for obj in collisions: print("LANDING physics ",obj.get_path()," layer=",obj.collision_layer)
	print("LANDING extra leaf nodes ",needle.get_children())
	check(collisions.is_empty(),"finishes add no blockers or hit areas")
	var lamp=landing.get_node("LandingLight")
	check(lamp in c.household_view.apartment_lamps and lamp in c.household_view.lamps and lamp.get_meta("circuit")=="hallway","bracket lamp belongs to the switched hallway circuit")
	var triangles=0
	var surfaces=0
	for part in landing.find_children("*","MeshInstance3D",true,false)+[needle]:
		surfaces+=part.mesh.get_surface_count()
		for s in part.mesh.get_surface_count(): triangles+=part.mesh.surface_get_array_index_len(s)/3
	print("LANDING surfaces=",surfaces," triangles=",triangles," build_ms=",landing.get_meta("fit_ms")," lamp=",lamp.light_energy)
	return true

func circuit() -> bool:
	# Approach from outside the resident's capsule, not through it. Only
	# yaw and pitch are used for photographs, never the camera transform.
	var side=landing.to_global(Vector3(-1.58,.044,4.55))
	if not await walk_line("turn toward 101",side): return false
	await look_at_101(Vector3(0,1.44,.1),"approach")
	if not await walk_line("pass the guest into the recess",landing.to_global(Vector3(-1.50,.044,1.23))): return false
	await look_at_101(Vector3(-1.66,1.33,.14),"waybills")
	await look_at_101(Vector3(-.19,1.86,.074),"lintel")
	if not await walk_line("inspect the old letters",landing.to_global(Vector3(-1.62,.044,.874)),false,.09): return false
	await look_at_101(Vector3(-1.56,1.517,.188),"postmark")
	if not await walk_line("walk directly past the closed doorway",landing.to_global(Vector3(.25,.044,1.24))): return false
	await look_at_101(Vector3(0,1.99,.075),"swallows")
	var displays=c.objective_hud.get_parent().get_children().filter(func(node): return node.get_script()==preload("res://scripts/campaign/world_markers.gd"))
	if not check(displays.size()==1 and c.five_day.invitation.greeted and c.map_pins.is_empty(),"look back at 101 after greeting her without manual pins"): return false
	var labels=displays[0].marker_labels.map(func(label): return label.text)
	print("LANDING greeted sign markers=",labels," metres=",c.instrument.meters)
	if not check(not "回家路口" in str(labels) and c.instrument.meters==-1,"no obsolete junction marker or walking distance over the 101 sign"): return false
	await look_at_101(Vector3(1.9,1.47,.1),"lift")
	await look_at_101(Vector3(.08,.1,.424),"floor")
	if not await walk_line("outside the opening",landing.to_global(Vector3(-1.49,.044,1.67))): return false
	if not await walk_line("return along the wall",side): return false
	return check(not c.five_day.invitation.door_open() and c.five_day.carrying(c.public,p.peer_id),"approaching the decorated wall never hands over the parcel or opens the door")

func invitation_threshold() -> bool:
	if not await super.invitation_threshold(): return false
	return check(not needle.global_transform.is_equal_approx(closed_pose) and c.five_day.invitation.door_open(),"moving ornament followed the original open leaf")

func route():
	if not check(c.public.five_day.event=="D1-02","start with the actual post-repair checkpoint"): return
	if not inspect_fittings(): return
	if not c.public.five_day.done.has("sms") and not await phone("sms"): return
	if not c.public.five_day.done.has("parcel") and not await physical("parcel"): return
	if not c.public.five_day.done.has("private_call") and not await phone("private_call"): return
	if not await walk_target("aunt_junction","five_aunt",point("aunt_junction")): return
	await aim(c.targets.five_aunt)
	await step(53)
	await capture_endpoint("meeting")
	if not check(c.five_day.invitation.greeted and c.aim()=="five_aunt","E still selects the inviting resident over the held box"): return
	if not await circuit(): return
	danger_choice="retreat"
	if not await physical("pressure"): return
	if not await physical("question"): return
	if not await physical("excuse"): return
	check(c.public.five_day.branches.get("invitation")=="retreat" and c.five_day.carrying(c.public,p.peer_id),"unobstructed last retreat keeps the original parcel")

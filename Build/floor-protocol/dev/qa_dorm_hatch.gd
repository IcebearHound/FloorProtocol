extends "res://dev/qa_morning_knock.gd"
## Use an actual intake checkpoint, --knock and STOP=morning. Keep the
## normal night, three uneven taps, full audio sequence and pause-save.
func inspect_registers(assigned: int) -> bool:
	var safe=c.safe07
	var fittings=safe.fittings
	if not check(fittings.bed_cards.size()==safe.BED_KEYS.size(),"one card pair per real bed"): return false
	for bed in safe.BED_KEYS.size():
		var leaf=c.door_pivot(safe.room_for(bed)).get_node("Leaf")
		var faces=[]
		for card in fittings.bed_cards[bed]:
			var number=card[0]; var lens=card[1]
			var local=leaf.to_local(number.global_position)
			if not leaf.is_ancestor_of(number) or number.text!="%02d"%(bed+1) or lens.is_visible_in_tree()!=(assigned==bed): break
			if absf(local.z)>.043 and absf(local.x)<.5: faces.append(signf(local.z))
		if not check(faces.size()==2 and -1. in faces and 1. in faces,"bed %02d faces both ways on its own room, light follows assignment"%(bed+1)): return false
	return true

func inspect_mounts(door: String) -> bool:
	var pivot=c.door_pivot(door); var leaf=pivot.get_node("Leaf")
	var solid=pivot.get_node("Contact")
	# door_interactions.gd deliberately pairs the fixed jamb trigger with
	# one moving Area3D. Only the original physical leaf may block travel.
	var moving=pivot.get_node_or_null("LeafInteraction")
	var fixed=c.targets[door]
	var shapes=pivot.find_children("*","CollisionShape3D",true,false)
	print("DORM_MOUNT ",door," solid=",solid.shape.size," shapes=",shapes.map(func(node):return pivot.get_path_to(node)))
	if not check(not solid.disabled and solid.shape.size.is_equal_approx(Vector3(1.318,2.39,.111)) and solid.get_parent() is StaticBody3D,"physical swing slab: "+door): return false
	if not check(moving is Area3D and moving.get_meta("door_secondary",false) and moving.get_meta("campaign_target","")==door and fixed.get_path_to(moving) in fixed.get_meta("interaction_peers",[]),"both reach surfaces point to the same door: "+door): return false
	var reach=moving.get_node("Bounds")
	if not check(shapes.size()==2 and shapes.has(solid) and shapes.has(reach) and not reach.disabled and reach.shape.size.is_equal_approx(Vector3(1.433,2.422,.573)),"one solid and one moving reach: "+door): return false
	var slot=c.safe07.fittings.slots[door]
	var outside=leaf.find_child("MealChute",true,false)
	var inside=leaf.to_local(slot.global_position); var hall=leaf.to_local(outside.global_position)
	if not check(inside.z<-.043 and hall.z>.043 and Vector2(inside.x-hall.x,inside.y-hall.y).length()<.001,"inside and outside share one aperture: "+door): return false
	var plates=leaf.find_children("BedRegister","Node3D",true,false)
	if not check(plates.size()==2 and leaf.is_ancestor_of(slot) and leaf.is_ancestor_of(c.safe07.fittings.levers[door]),"both signs, lever and ticket travel with "+door): return false
	var clearance=AABB(Vector3(-.55,-.04,-.12),Vector3(1.1,.694,.24))
	for part in [slot.get_node("Receiver"),outside.get_node("Bezel"),plates[0].get_node("Enamel"),plates[1].get_node("Enamel")]:
		var bounds=(leaf.global_transform.affine_inverse()*part.global_transform)*part.get_aabb()
		if not check(clearance.encloses(bounds),"casting stays between rails and behind spindle: "+str(part.name)): return false
	return true

func safe07_observe(tag: String,phase: String,id: int,token: String) -> Dictionary:
	if phase=="closed_door":
		inspect_registers(int(c.safe07.live_row(id).bed))
		for door in c.safe07.DOORS: inspect_mounts(door)
	return await super.safe07_observe(tag,phase,id,token)

func close_from_hall(door: String,x: float) -> bool:
	await aim(c.targets[door])
	if not check(c.aim()==door,"corridor ray reaches "+door): return false
	if c.model.flag(door+"_open"):
		key(KEY_E); key(KEY_E,false); await step(72)
	if not check(c.safe07.door_closed(door) and not c.safe07.hint(door).contains("敲门"),"ordinary E latches from hall, no Q outside: "+door): return false
	if not await walk_line("read outside register",c.map.to_global(Vector3(x,0,-7.967))): return false
	await aim(c.targets[door]); await capture_endpoint("hall-"+door)
	return inspect_mounts(door)

func route():
	if not check(knock_path() and OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="morning","exercise the reply before breakfast"): return
	await super.route()
	if not failures.is_empty() or not check(c.public.stage=="morning","woke in the bedroom"): return
	var safe=c.safe07; var bed=int(safe.live_row(p.peer_id).bed)
	var door=safe.room_for(bed); var other=safe.DOORS[1-safe.DOORS.find(door)]
	var x=c.map.to_local(c.targets[door].global_position).x
	var second=c.map.to_local(c.targets[other].global_position).x
	if not inspect_registers(-1): return
	if not await safe07_walk_anchor("ward centre",Vector3(x,0,-12.61)): return
	if not await walk_line("morning inside door",c.map.to_global(Vector3(x,0,-10.46))): return
	var slot=safe.fittings.slots[door]
	for line in 2:
		var expected=3+line
		if not check(slot.pilots[line].filter(func(lamp): return lamp.is_visible_in_tree()).size()==expected,"lit glass follows the actual reply row: "+str(line)): return
	var extra=slot.pilots[1][3]
	if not check(extra.material_override.albedo_color.is_equal_approx(Color("ff5138")) and extra.material_override!=slot.pilots[1][2].material_override and safe.fittings.slots[other].lit==[0,0],"only the unmatched knock goes red; the other dorm stays dark"): return
	await aim(c.targets[door])
	if not check(c.aim()==door,"normal E can open the occupied latch"): return
	key(KEY_E); key(KEY_E,false); await morning_door_swing(door)
	if not inspect_mounts(door): return
	if not await walk_line("morning hallway",c.map.to_global(Vector3(x,0,-7.5))): return
	if not await close_from_hall(door,x): return
	if not await walk_line("cross the dorm hall",c.map.to_global(Vector3(-18,0,-7.5))): return
	if not await walk_line("approach the opposite door",c.map.to_global(Vector3(second,0,-7.5))): return
	if not await close_from_hall(other,second): return
	check(slot.paper.is_visible_in_tree() and not safe.fittings.slots[other].paper.visible and not c.public.safe07.knocks.has(other),"only the occupied room retains its physical receipt")

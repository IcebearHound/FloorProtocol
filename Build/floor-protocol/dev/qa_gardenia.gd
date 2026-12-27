extends "res://dev/qa_five_day_continuous.gd"
## Stop at the next decision. Comparing a physical detail is optional;
## looking through the lens must not speak for the player or spend a choice.
const Kit=preload("res://scripts/campaign/visiting_clothes.gd")

func inspect_pin(role: String):
	if DisplayServer.get_name()=="headless": return
	var woman=c.five_day.actors.aunt.avatar
	var layer=woman.detailed_face.get_node_or_null("Trade")
	check(is_instance_valid(layer) and layer.mesh.resource_path==role and layer.is_visible_in_tree(),"correct lapel "+role)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id=="question" and c.public.five_day.event=="D1-02":
		inspect_pin(Kit.FIRST)
		await capture_endpoint("first-flower")
	return await super.physical(task_id,move_to_station)

func route():
	await super.route()
	if not failures.is_empty() or not check(c.public.five_day.event=="D1-03","reached doorstep"): return
	if not await wait_actor("aunt","waiting"): return
	if not await walk("door mirror",point("visitor")): return
	await aim(c.targets.home_door)
	var done=c.public.five_day.done.duplicate()
	key(KEY_Q); key(KEY_Q,false); await step(12)
	if not check(c.actions.talking=="visitor","Q at 101's return visit"): return
	var lens=c.actions.lens
	var body=c.five_day.actors.aunt
	var optical=c.five_day.visitors.peek.lens_transform()
	check(lens.camera.global_position.distance_to(optical.origin)<.001 and optical.origin.z>c.door_pivot("home_door").global_position.z+.057,"live eye clears the lens, glass glint and retaining pins")
	if not check(lens.caller==body and lens.still==0.,"no automatic comparison"): return
	inspect_pin(Kit.RETURN)
	await capture_endpoint("glass")
	key(KEY_SHIFT)
	await step(105)
	var axis=body.global_position+Vector3.UP*1.495-lens.camera.global_position
	print("GLASS ",axis," facing=",body.global_basis.z.dot(-axis.normalized())," angle=",(lens.normal*Vector3.FORWARD).dot(axis.normalized())," fov=",lens.camera.fov," dwell=",lens.still)
	check(lens.zoom and lens.camera.fov<65 and lens.still>1.,"lean to recall which lapel")
	await capture_endpoint("second-flower")
	key(KEY_SHIFT,false); await step(54)
	check(not lens.zoom and lens.still==0. and is_equal_approx(lens.camera.fov,lens.resting_fov),"lean releases")
	key(KEY_Q); key(KEY_Q,false); await step(6)
	check(c.actions.talking=="" and not lens.visible and not is_instance_valid(lens.caller),"unhook view")
	check(c.public.five_day.done==done and not c.model.flag("home_door_open"),"viewing changes no choices")

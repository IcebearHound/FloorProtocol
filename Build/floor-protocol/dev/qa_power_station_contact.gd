extends "res://dev/qa_five_day_continuous.gd"
func route():
	if not await take_out_owned("portable_power"):return
	await step(37)
	var e=p.equipment
	var model=e.items.get("portable_power")
	var hand=p.arm_motion.item_models.get("portable_power")
	if not check(is_instance_valid(model) and is_instance_valid(hand) and model.visible and hand.visible,"real device in both equipped representations"): return
	var b=model.get_child(0)
	var local=hand.get_child(0)
	if not check(b.has_node("BatteryHousing") and local.has_node("BatteryHousing") and b.get_meta("meter",-1)==local.get_meta("meter",-2),"both device meters share current battery level"): return
	# Godot restores the unmodified animation pose after skeleton_updated.
	# Measure the rendered wrist inside the callback, in its original world.
	var contacts=[]
	var sample=func():
		var palm=e.flashlight_skin_contact()
		if palm.is_empty():return
		var base=b.get_node("RubberFeet")
		var plane=base.mesh.get_aabb().position.y
		var nearest=INF
		for point in palm.points:
			var relative=base.to_local(point)
			if absf(relative.x)>.129 or absf(relative.z)>.079: continue
			nearest=minf(nearest,absf(relative.y-plane)*base.global_basis.y.length())
		contacts.append(nearest)
	e.rig.skeleton_updated.connect(sample)
	for i in 12:await RenderingServer.frame_post_draw
	e.rig.skeleton_updated.disconnect(sample)
	if not check(contacts.size()>=6,"continuously evaluated palm skin"):return
	var max_glide=contacts.max()
	print("STATION_CONTACT ",max_glide," value ",b.get_meta("meter",-1)," visible ",model.is_visible_in_tree()," ",local.is_visible_in_tree())
	await capture_endpoint("station")
	if not check(max_glide<.006,"power station on palm, not at actor origin"):return

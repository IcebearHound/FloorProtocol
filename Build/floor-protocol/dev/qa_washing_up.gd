extends "res://dev/qa_eye_focus.gd"
## Use the actual sink from the pantry approach; hands stay off the taps.
func route():
	var before=c.public.five_day.event
	var night=before=="D4-04"
	var home=c.map.get_node("Buildings/A02")
	var tap=home.get_node_or_null("WashingUp")
	if not check(tap and tap.has_node("RiverAndBamboo") and tap.has_node("GlazedSteel"),"paired china and pressed steel installed"): return
	if not check(not home.get_node("Plate").visible and not home.get_node("Plate_rack").visible and not home.get_node("Plate_01").visible,"no faceted duplicates under the new dishes"): return
	var counter=home.get_node("Kitchen")
	print("BASIN ",tap.global_position-c.ORIGIN," ",tap.get_node("GlazedSteel").get_aabb()," granite=",counter.get_active_material(1).resource_name," front=",counter.get_active_material(0).resource_name)
	if not check(counter.mesh.get_surface_count()==2 and counter.get_active_material(1).resource_name=="Marble","granite and fronts remain"):return
	if not check(counter.find_children("*","CollisionShape3D",true,false).size()>0,"original inset collision retained"):return
	game.pointer=LensPointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	lens_button(true,MOUSE_BUTTON_LEFT); await step(2); lens_button(false,MOUSE_BUTTON_LEFT); await step(3)
	if not await walk("kitchen doorway",point("pantry")): return
	await aim(tap)
	if night and not p.effective_flashlight():
		dispatched_key(KEY_F); dispatched_key(KEY_F,false)
		await step(4)
	await capture_endpoint("sink")
	var handset=p.arm_motion.item_models.get("phone")
	var origin=handset.position if is_instance_valid(handset) else Vector3.ZERO
	var hand=p.inventory.equipped
	lens_button(true)
	var rise=false; var fall=false; var frame=false; var ripple=false
	for i in 310:
		var y=tap.bead.position.y
		var was=tap.bead.visible
		await step()
		if tap.bead.visible and was:
			rise=rise or tap.bead.position.y>y+.001
			fall=fall or tap.bead.position.y<y-.001
			if not frame and tap.drop>.19 and tap.drop<.77:
				await capture_endpoint("returning" if night else "falling")
				frame=true
		ripple=ripple or tap.wave.visible
		if tap.seen: break
	print("SINK_PROOF ",before," seconds=",tap.clock," sounds=",tap.landed," pos=",p.camera.global_position-c.ORIGIN," rise=",rise," fall=",fall," ripple=",ripple," aim=",c.aim())
	check(tap.seen and frame and ripple and rise==night and fall!=night and tap.landed==(2 if night else 1),"night reverses only the drops, once at rest")
	check(p.study.held and p.camera.fov<46.,"the actual near lens at the pantry")
	if not night:
		check(hand=="phone" and handset.visible and handset.position.y<origin.y-.092 and p.arm_motion.grip_error<.01,"the actual phone and grip lower together for a closer look")
	else:
		check(p.effective_flashlight() and p.arm_motion.grip_error<.01,"torch remains in hand")
	await capture_endpoint("kiln")
	lens_button(false)
	await step(41)
	if not night: check(handset.position.distance_to(origin)<.012 and p.inventory.equipped==hand,"letting go restores the phone without a selection change")
	check(not tap.bead.visible and not tap.wave.visible and before==c.public.five_day.event,"dries in silence, no task or transition")

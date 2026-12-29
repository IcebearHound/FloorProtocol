extends "res://dev/qa_eye_focus.gd"
## Use the first home delivery save. Reach A09 from inside via a normal
## door, look through the real camera, then use the same lens as a receipt.
func route():
	var booth=c.map.get_node("Buildings/SecurityBooth")
	var card=booth.get_node_or_null("SecondVisitor")
	if not check(card and card.is_visible_in_tree() and booth.has_node("SentryTrim") and booth.has_node("LastWatch"),"open shift has both the front and its print"): return
	var door=booth.get_node("ServiceDoor")
	var leaf=door.get_node("SideLeaf")
	check(leaf.has_node("SafetyGlass") and leaf.has_node("Escutcheons") and c.targets.service_SecurityBooth_entry.get_parent()==door,"handles ride the working side leaf")
	if not await phone("sms"): return
	if not await walk("A09 from the courtyard",booth.to_global(Vector3(.63,.14,-10.65))): return
	await step(9)
	await aim(card)
	await capture_endpoint("gate")
	check(card.age<0. and card.steps==0,"walking by did not trigger the second visitor")
	if not await walk("south notice case",booth.to_global(Vector3(.09,.14,-4.65))): return
	await step(10)
	await aim(card)
	var held=p.position
	var original=c.public.five_day.done.duplicate(true)
	var evidence=c.public.evidence.duplicate(true)
	await step(58)
	if not check(card.age<0. and card.studying(p)==false,"no effect from simply facing the notice"): return
	await capture_endpoint("day-watch")
	var previous=game.pointer
	game.pointer=LensPointer.new()
	game.pointer.game=game; game.pointer.focused=true
	lens_button(true,MOUSE_BUTTON_LEFT); await step(2); lens_button(false,MOUSE_BUTTON_LEFT); await step(4)
	lens_button(true); await step(18)
	if not check(p.study.phase>.8 and card.age<0.,"lens engages first"):
		lens_button(false); game.pointer=previous
		return
	await capture_endpoint("two")
	lens_button(false); await step(16)
	check(card.dwell==0. and card.age<0.,"a glance releases the print without advancing it")
	lens_button(true)
	for i in 120:
		await step()
		if card.steps>0: break
	if not check(card.steps==1 and card.age>0.,"a sustained look sets the ink moving"):
		print("WATCH_MISS ",card.global_position-c.ORIGIN," eye ",p.camera.global_position-c.ORIGIN," study ",p.study.phase," gaze ",card.dwell," aim ",c.aim())
		lens_button(false); game.pointer=previous
		return
	await capture_endpoint("stride")
	for i in 148:
		await step()
		if card.age>=card.STEP*3.: break
	check(card.steps==3 and card.mesh.material.get_shader_parameter(&"passing")==1.,"three audible paces and a still page")
	await capture_endpoint("alone")
	lens_button(false); await step(18)
	check(held.distance_to(p.position)<.058 and is_equal_approx(p.camera.fov,game.walking_fov),"no pull or forced camera motion")
	if check(card.trail.size()==3,"the three paces leave prints on the flat path behind the player"):
		for i in 3:
			var print_at=card.trail[i].global_position
			print("WATCH_TRAIL ",i," ",print_at-c.ORIGIN)
			var heel=print_at-p.global_position
			var contact=PhysicsRayQueryParameters3D.create(print_at+Vector3.UP*.35,print_at+Vector3.DOWN*.24,1,[p.get_rid()])
			var hit=p.get_world_3d().direct_space_state.intersect_ray(contact)
			check(heel.dot(-p.camera.global_basis.z)<0. and not hit.is_empty() and absf(hit.position.y+.005-print_at.y)<.002 and card.trail[i].global_basis.y.dot(card.crossing)>.96,"heel grounded behind the observer, toes face away: %d"%i)
		await aim(card.trail[1])
		await capture_endpoint("crossing")
		await aim(card)
	lens_button(true); await step(75); lens_button(false); await step(16)
	game.pointer=previous
	for i in 750:
		if not card.is_physics_processing(): break
		await step()
	check(card.steps==3 and card.trail.is_empty() and not card.is_physics_processing() and c.public.evidence==evidence and c.public.five_day.done==original,"no repeat, no substitute evidence or task changes")
	check(not game.ui_block and not c.panel.visible,"no modal after the observation")
	if not await walk("approach side service",booth.to_global(Vector3(-5.4,.16,.64))): return
	await step(12)
	await aim(c.targets.service_SecurityBooth_entry)
	await capture_endpoint("security")
	check(c.aim()=="service_SecurityBooth_entry","side door reached through the normal reticle")

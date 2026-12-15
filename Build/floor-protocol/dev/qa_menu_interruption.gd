extends "res://dev/qa_registry_duty.gd"
## The press itself must interrupt. Do not wait an extra frame between
## recording a pose and comparing it to the camera after the press.
func poke(at: Vector2):
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT; event.pressed=pressed
		event.position=at; event.global_position=at
		root.push_input(event,true)

func run():
	await open_office()
	await key(KEY_V); await settle(.8)
	var gallery=stage.tv_gallery
	stage._layout_objects()
	for delay in [.02,.2,.6]:
		game.hud.open_modal("cg"); await create_timer(delay).timeout
		var pose=stage.camera.global_transform; var before_blend=gallery.blend
		var inside=stage.camera.unproject_position(gallery.television.to_global(gallery.CENTER))
		poke(inside)
		check(game.hud.modal=="" and not gallery.opening,"single click inside TV interrupts approach at "+str(delay))
		check(stage.camera.global_transform.is_equal_approx(pose),"TV interruption reverses from current camera pose")
		await create_timer(.06).timeout
		check(gallery.blend<before_blend,"TV camera moves back immediately")
		if gallery.active:
			poke(inside)
			check(not gallery.active and game.hud.menu_controls.visible,"another click finishes the TV return")
		check(not gallery.panel.media_enabled,"cancelled approach never starts media")
		await process_frame
	for delay in [.02,.2,.6]:
		stage.set_drawer_inspection(true); await create_timer(delay).timeout
		var before_blend=stage.drawer_blend; var pose=stage.camera.global_transform
		# Click directly on the drawer, which previously bypassed outside-click exit.
		var at=stage.camera.unproject_position(stage.props.center("cabinet"))
		poke(at)
		check(not stage.drawer_inspecting and not stage.props.drawer_open,"single click on cabinet interrupts approach at "+str(delay))
		check(stage.camera.global_transform.is_equal_approx(pose),"drawer interruption reverses from current camera pose")
		await create_timer(.06).timeout
		check(stage.drawer_blend<before_blend,"drawer camera moves back immediately")
		if stage.drawer_returning:
			poke(at)
			check(not stage.drawer_returning and stage.drawer_blend==0,"another click finishes drawer return")
		check(not stage.props.drawer_tween.is_running(),"interruption cancels the physical drawer tween")
		await process_frame
	# Freeze room-marker history throughout both TV approach and return.
	stage._layout_objects()
	var original=stage.object_labels.marker_centers.duplicate()
	game.hud.open_modal("cg"); await create_timer(.5).timeout
	check(stage.object_labels.marker_centers==original,"TV approach does not move hidden room-marker centers")
	while not gallery.input_ready or not is_instance_valid(gallery.panel.video): await process_frame
	check(stage.object_labels.marker_centers==original,"TV closeup does not contaminate marker layout history")
	var blank=Vector2(35,450)
	poke(blank); await create_timer(.25).timeout
	check(stage.object_labels.marker_centers==original,"TV return keeps hidden markers at their room positions")
	while gallery.active: await process_frame
	check(not gallery.active and game.hud.menu_controls.visible,"normal TV return still completes")
	var max_error=0.0
	for key in stage.object_labels.MARKERS:
		var marker=stage.buttons[key]
		var target=stage.camera.unproject_position(stage.object_labels.marker_world(stage,key))
		max_error=maxf(max_error,marker.get_global_rect().get_center().distance_to(target))
	check(max_error<3,"first visible markers are already at restored room anchors; error "+str(max_error))
	await shot("returned-markers")
	# Fully arrived TV controls keep their normal click behavior.
	game.hud.open_modal("cg")
	while not gallery.input_ready: await process_frame
	var casing=stage.camera.unproject_position(gallery.television.to_global(Vector3(.249,.30,.231)))
	poke(casing); check(game.hud.modal=="cg","settled television casing click does not interrupt archive")
	game.hud.close_modal(); poke(blank)
	check(not gallery.active and stage.navigation_enabled(),"TV return interruption restores room input")
	stage.set_drawer_inspection(true); await create_timer(1.3).timeout
	stage.set_drawer_inspection(false); await create_timer(.2).timeout
	check(stage.drawer_returning and not stage.buttons.cabinet.visible,"drawer return hides room markers until camera settles")
	poke(blank)
	check(not stage.drawer_returning and stage.buttons.cabinet.visible,"drawer return interruption restores anchored room markers")
	print("INTERRUPTION_QA: ",checks.size()," checks, failures=",failures.size())
	var file=FileAccess.open(output.path_join("interruption.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures},"  ")); file.close()
	if not failures.is_empty(): quit(1); return
	game.request_quit()

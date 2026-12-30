extends "res://dev/qa_hallway_hud.gd"
## Use the ordinary isolated hallway fixture. Sample the fitted hand in
## both lenses, not the logical hinge or the position of the door prompt.

func drill():
	if c.panel.visible: c.close_panel()
	c.actions.finish()
	var rig=c.wardrobe.cabinets.rig("cabinet_housea_side")
	var inside=c.Layout.home_point(c,"EntryInside","HouseA")
	var arm=p.arm_motion
	var latch=c.door_pivot("home_door").get_node("Latch")
	c.equip_owned_item(p.peer_id,"none")
	await aim_at(inside,"home_door")
	await tap(KEY_E)
	await inspect(latch.grip,"bolt")
	check(latch.short_press and not c.model.flag("home_door_open"),"fingers follow a blocked latch without admitting anyone")
	await create_timer(.48).timeout
	check(arm.contact.age<0. and not arm.hand.visible() and not arm.driver_hand.visible(),"both sleeves retired")
	c.equip_owned_item(p.peer_id,"phone")
	await aim_at(rig.exit_position()+rig.global_basis*Vector3(.50,0,.15),"cabinet_housea_side")
	if not check(c.aim()=="cabinet_housea_side" and p.held_item.shows("phone"),"service door, right hand occupied"): return
	await tap(KEY_E)
	await inspect(rig.get_node("RightDoor"),"cabinet")
	check(arm.contact.left and arm.hand.visible() and arm.item_models.phone.visible,"left turns the knob while the right still holds the handset")
	c.equip_owned_item(p.peer_id,"none")
	await process_frame
	await process_frame
	check(arm.contact.age<0. and not arm.driver_hand.visible(),"changing equipment cancels the reach, not the cabinet motor")
	await create_timer(.67).timeout
	check(rig.opening>.92,"cabinet completes independently")
	c._door_cue("home_door",c.session_clock_epoch-1,p.peer_id)
	c._door_cue("home_door",c.session_clock_epoch,p.peer_id+1)
	check(arm.contact.age<0.,"a stale cue or a teammate's door cannot take either hand")

func inspect(expected: Node3D,label: String):
	var arm=p.arm_motion
	var action=arm.contact
	for i in 90:
		if action.age<0. or action.age>=.112: break
		await process_frame
	if not check(action.part==expected and action.age>=.082 and action.age<.22,"contact window: "+label): return
	var palm=arm.driver_hand if action.left else arm.hand
	var actual=arm.view_camera.unproject_position(palm.model.global_position)/Vector2(arm.viewport.size)
	var target=p.camera.unproject_position(expected.to_global(action.center))/p.camera.get_viewport().get_visible_rect().size
	var gap=arm.driver_error if action.left else arm.grip_error
	print("WALK_CONTACT ",label," left=",action.left," wrist_m=",gap," projection=",actual.distance_to(target))
	check(palm.visible() and palm.clip=="Clutch" and palm.curl>.94 and gap<.003,"closed fingers and fitted wrist: "+label)
	check(actual.distance_to(target)<.024,"projected bore follows the moving fitting: "+label)
	if DisplayServer.get_name()!="headless": await floor_test.shot("walk-"+label)

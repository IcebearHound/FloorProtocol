extends "res://dev/qa_five_day_continuous.gd"
## Resume a solo E-02 continuous save with the original packed drawings.
## Use only the existing inventory controls; never grant or equip test items.
func route():
	if not await reclaim_evacuation_case(): return
	key(KEY_B); key(KEY_B,false); await step(9)
	if not check(c.modal_key=="handbook" and c.handbook.page=="inventory","B opens the pack"): return
	var phone=c.handbook.phone
	var mat=phone.inventory_inspection
	var pocket=c.campaign_inventory
	var counts=pocket.contents().duplicate(true)
	var shipped=p.inventory.equipped
	var current=pocket.quick.duplicate()
	var marked=c.public.five_day.done.duplicate(true)
	for item in ["paper_map","blueprint","plate_rubbing","medical_record","flashlight","phone"]:
		# Quick cells stow rather than select. Keep inspecting the plan even
		# now that receiving the evacuation case puts it on the belt.
		var binding=current.find(item)
		if item=="blueprint" and binding>=0:
			if not await opening_click(pocket.quick_buttons[binding],"unstrap plan for inspection"): return
			if not check(item in pocket.order,"plan moved to a selectable pocket"): return
		var slot: Button
		for tile in pocket.bag_buttons+pocket.quick_buttons:
			if tile.item==item: slot=tile; break
		if not check(is_instance_valid(slot) and counts.get(item,0)>0,"original inventory contains "+item): return
		if not slot in pocket.bag_buttons: continue # Quick cells return items; they do not select.
		if not await opening_click(slot,"select "+item): return
		if not check(mat.current==item and is_instance_valid(mat.rig) and mat.lens.is_visible_in_tree(),"same prop available for inspection: "+item): return
		var rig=mat.rig
		var original=mat.get_parent()
		if item=="paper_map": await capture_endpoint("mini")
		if not await opening_click(mat.lens,"inspect "+item): return
		if not check(mat.enlarged and mat.rig==rig and not slot.is_visible_in_tree() and mat.close_lens.is_visible_in_tree(),"one active model fills the bench"): return
		if item=="blueprint": check(rig.get_node("SegmentMark").text==c.public.five_day.codes.section,"real saved section printed on plan")
		await capture_endpoint("inspect-"+item)
		var at=mat.get_global_transform_with_canvas()*mat.size*.5
		var motion=InputEventMouseMotion.new(); motion.position=at; motion.global_position=at
		root.push_input(motion,true); mouse(root,at,true)
		var before=mat.yaw
		motion=InputEventMouseMotion.new(); motion.position=at+Vector2(61,0); motion.global_position=motion.position; motion.relative=Vector2(61,0)
		root.push_input(motion,true); mouse(root,motion.position,false); await step(3)
		check(absf(mat.yaw-before)>.1,"turn model without closing or using: "+item)
		var wheel=InputEventMouseButton.new(); wheel.button_index=MOUSE_BUTTON_WHEEL_UP; wheel.pressed=true; wheel.position=at; wheel.global_position=at
		# A native Win32 wheel tick carries a release too; otherwise the
		# Viewport keeps the next press captured by the inspection surface.
		root.push_input(wheel,true)
		var up=wheel.duplicate(); up.pressed=false; root.push_input(up,true)
		await step(3)
		check(mat.magnification>1.,"wheel zoom")
		if item=="paper_map":
			var pull=InputEventMouseButton.new(); pull.button_index=MOUSE_BUTTON_RIGHT; pull.position=at; pull.global_position=at; pull.pressed=true
			root.push_input(pull,true); root.push_input(motion,true)
			var release=pull.duplicate(); release.pressed=false; release.position=motion.position; release.global_position=motion.position
			root.push_input(release,true)
			check(mat.offset.length()>.001,"right drag pans the magnified paper")
		if not await opening_click(mat.power,"reset zoom and pose"): return
		check(is_equal_approx(mat.yaw,before) and is_equal_approx(mat.magnification,1.),"reset framing")
		if item=="paper_map": key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(6)
		elif not await opening_click(mat.close_lens,"return to same bag"): return
		if not check(not mat.enlarged and mat.get_parent()==original and mat.current==item and mat.rig==rig and slot.is_visible_in_tree(),"same selection and hierarchy restored: "+item): return
		if item=="blueprint":
			await capture_endpoint("return")
			if binding>=0:
				key(KEY_1+binding); key(KEY_1+binding,false); await step(3)
				check(pocket.quick==current,"restore the original plan shortcut")
	check(counts==pocket.contents() and current==pocket.quick and p.inventory.equipped==shipped and c.public.five_day.done==marked,"inspection changed neither story, quickbar, inventory nor equipped prop")
	key(KEY_B); key(KEY_B,false); await step(6)
	check(not c.panel.visible and not game.ui_block and mat.surface.render_target_update_mode==SubViewport.UPDATE_DISABLED,"closing the pack releases input and parks the render target")

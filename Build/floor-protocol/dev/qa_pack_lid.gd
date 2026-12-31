extends "res://dev/qa_field_instruments.gd"
## The same bag, rendered cells, device receiver and on-disk layout as a
## new game. No items are spawned, consumed or removed by this exercise.

func face_button(button:int):
	for down in [true,false]:
		var e=InputEventJoypadButton.new()
		e.device=81
		e.button_index=button
		e.pressed=down
		root.push_input(e,true)
		for frame in 3: await process_frame

func drill():
	await create_timer(.5).timeout
	var inv=c.campaign_inventory
	var phone=c.handbook.phone
	var stock=inv.contents().duplicate()
	var belt=inv.quick.duplicate()
	var serial=p.inventory.serial
	var held=p.inventory.equipped
	await tap(KEY_B)
	if not check(c.handbook.page=="inventory" and phone.pack_lid.available(),"open the working bag"): return
	var lid=phone.pack_lid
	var dividers=phone.dividers
	inv.assign("bag",14,{"item":"repair_pliers"})
	inv.assign("bag",8,{"item":"food"})
	var scattered=inv.order.duplicate()
	var expected=["water","food","aid","parts","battery","repair_pliers"]
	var units=phone.inventory_count.text
	await capture("loose")
	if not check(inv.order.count("")>6 and not lid.fold.disabled and not inv.can_undo(),"a bag with holes"): return
	await click(dividers.tabs[2])
	if not check(phone.selected_item=="aid","filter to one first-aid kit"): return
	await click(lid.fold.get_node("Centre/Legend").get_child(0))
	await create_timer(.32).timeout
	print("LID ",scattered," -> ",inv.order," belt=",inv.quick)
	if not check(inv.order==expected and inv.quick==belt and dividers.current==0,"mouse through F keycap packs in stable section order"): return
	check(inv.can_undo() and lid.stamp.text.contains("撤销") and phone.inventory_count.text==units,"visible undo and same occupied count")
	check(phone.selected_item=="aid" and phone.inventory_bag_slots[2].highlighted and phone.inventory_inspection.current=="aid","preview follows the stack into its physical pocket")
	await capture("folded")
	var disk=ConfigFile.new()
	check(disk.load(inv.layout_path)==OK and disk.get_value(inv.context,"bag")==expected and disk.get_value(inv.context,"quick")==belt,"new layout on disk, same belt")
	await tap(KEY_ESCAPE)
	await tap(KEY_B)
	lid=phone.pack_lid
	if not check(lid.available() and inv.can_undo(),"one undo survives closing the bag"): return
	await tap(KEY_F)
	check(inv.order==scattered and inv.quick==belt and not inv.can_undo(),"restore intentional empty pockets")
	await face_button(JOY_BUTTON_Y)
	check(inv.order==expected and inv.can_undo(),"pad Y folds the same pockets")
	var item=phone.selected_item
	await face_button(JOY_BUTTON_X)
	check(inv.quick[1]==item and item not in inv.order and not inv.can_undo(),"pad X first free loop invalidates undo")
	await capture("loop")
	await tap(KEY_Q)
	check(inv.quick==belt and inv.order==expected and lid.fold.disabled,"return to first gap with Q, already tidy")
	await click(phone.inventory_bag_slots[1])
	phone.inspection_mode(true)
	await create_timer(.45).timeout
	for code in [KEY_E,KEY_T,KEY_F,KEY_Q,KEY_G,KEY_1]: await tap(code)
	check(c.panel.visible and not lid.visible and inv.order==expected and inv.quick==belt and inv.contents()==stock and p.inventory.equipped==held,"enlarged inspection cancels a pending draw and blocks bag shortcuts")
	await tap(KEY_ESCAPE)
	if not check(lid.available(),"escape returns to the same bag"): return
	await tap(KEY_4)
	if not check(inv.quick[3]=="food","move a specific stack to a numbered pocket"): return
	await tap(KEY_F)
	if not check(inv.can_undo() and inv.quick[3]=="food","sort around a deliberately sparse shortcut belt"): return
	await select_stack(phone.inventory_bag_slots[1])
	await tap(KEY_4)
	check(not inv.can_undo() and inv.quick[3]=="aid" and inv.order[1]=="food","numbered swap replaces stale undo")
	var bind={"food":KEY_2,"water":KEY_3,"parts":KEY_5,"battery":KEY_6}
	for key in bind:
		await select_stack(phone.inventory_bag_slots[inv.order.find(key)])
		await tap(bind[key])
	await select_stack(phone.inventory_bag_slots[inv.order.find("repair_pliers")])
	check(lid.transfer.disabled and lid.target.text.contains("满") and not inv.quick.has(""),"full belt explains the alternative")
	var full=inv.quick.duplicate()
	await tap(KEY_Q)
	check(inv.quick==full and inv.order.has("repair_pliers"),"Q cannot displace a full belt")
	await capture("full")
	await tap(KEY_F)
	await tap(KEY_ESCAPE)
	await create_timer(.35).timeout
	check(not c.panel.visible and stock==inv.contents() and p.inventory.serial==serial and held==p.inventory.equipped,"close during tuck: same inventory and hands")
	print("PACK_LID checks=",floor_test.checks.size()," failed=",floor_test.failed)

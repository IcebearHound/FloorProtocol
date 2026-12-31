extends "res://dev/qa_field_instruments.gd"
## The same bag, rendered cells, device receiver and on-disk layout as a
## new game. No items are spawned, consumed or removed by this exercise.

func face_edge(button:int,down:bool):
	var e=InputEventJoypadButton.new()
	e.device=81
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)
	for frame in 3: await process_frame

func face_button(button:int):
	for down in [true,false]: await face_edge(button,down)

func hold_with_pad(cell:Button):
	game.field_pad.desk.point=cell.get_global_transform_with_canvas()*(cell.size*.5)
	await face_edge(JOY_BUTTON_A,true)
	check(game.field_pad.desk.has_press() and root.gui_get_hovered_control()==cell,"A held on the intended pocket")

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
	await hold_with_pad(phone.inventory_bag_slots[0])
	await face_edge(JOY_BUTTON_A,false)
	check(phone.selected_item=="water" and inv.contents()==stock,"pad A selects the stack without using it")
	var item=phone.selected_item
	# Releasing A must not undo X when the empty loop becomes occupied.
	await hold_with_pad(phone.inventory_quick_slots[1])
	await face_button(JOY_BUTTON_X)
	await face_edge(JOY_BUTTON_A,false)
	check(inv.quick[1]==item and item not in inv.order and not inv.can_undo(),"pad X fills first loop exactly once and invalidates undo")
	await capture("loop")
	await tap(KEY_Q)
	check(inv.quick==belt and inv.order==expected and lid.fold.disabled,"return to first gap with Q, already tidy")
	var parts=phone.inventory_bag_slots[3]
	await click(parts,Vector2.INF,MOUSE_BUTTON_RIGHT)
	parts.grab_focus()
	await tap(KEY_ENTER)
	check(phone.selected_item=="parts" and c.panel.visible,"keyboard confirm selects even after a right click")
	await click(phone.inventory_bag_slots[1])
	phone.inspection_mode(true)
	await process_frame
	for code in [KEY_E,KEY_T,KEY_F,KEY_Q,KEY_G,KEY_1]: await tap(code)
	check(c.panel.visible and not lid.visible and inv.order==expected and inv.quick==belt and inv.contents()==stock and p.inventory.equipped==held,"enlarged inspection blocks use, draw and reordering shortcuts")
	await tap(KEY_ESCAPE)
	if not check(lid.available(),"escape returns to the same bag"): return
	await tap(KEY_4)
	if not check(inv.quick[3]=="food","move a specific stack to a numbered pocket"): return
	var cell=phone.inventory_bag_slots[2]
	var down=InputEventMouseButton.new()
	down.position=cell.get_global_transform_with_canvas()*(cell.size*.5)
	down.global_position=down.position; down.button_index=MOUSE_BUTTON_LEFT; down.pressed=true
	var motion=InputEventMouseMotion.new()
	motion.position=down.position; motion.global_position=down.position
	root.push_input(motion,true)
	root.push_input(down,true)
	check(cell.item=="aid" and root.gui_get_hovered_control()==cell,"mouse held on aid before sorting")
	await tap(KEY_F)
	var up=down.duplicate(); up.pressed=false; root.push_input(up,true)
	check(cell.item=="parts" and phone.selected_item=="food","releasing the old aid pocket after F cannot select parts")
	if not check(inv.can_undo() and inv.quick[3]=="food","sort around a deliberately sparse shortcut belt"): return
	await click(phone.inventory_bag_slots[1])
	await tap(KEY_4)
	check(not inv.can_undo() and inv.quick[3]=="aid" and inv.order[1]=="food","numbered swap replaces stale undo")
	var bind={"food":KEY_2,"water":KEY_3,"parts":KEY_5,"battery":KEY_6}
	for key in bind:
		await click(phone.inventory_bag_slots[inv.order.find(key)])
		await tap(bind[key])
	await click(phone.inventory_bag_slots[inv.order.find("repair_pliers")])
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

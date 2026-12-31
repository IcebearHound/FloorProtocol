extends "res://dev/qa_hallway_hud.gd"
## Fresh game, not a detached inventory mock. The HUD probe supplies a
## real window, isolated settings, pointer and the published input routing.
func slot_for(item: String):
	for b in c.campaign_inventory.bag_buttons:
		if b.item==item: return b
	return null

func drill():
	var inv=c.campaign_inventory
	var phone=c.handbook.phone
	await tap(KEY_B)
	if not check(c.modal_key=="handbook" and c.handbook.page=="inventory","B opens a real backpack"): return
	print("PACK contents ",inv.cached_contents," layout ",inv.order," quick ",inv.quick)
	check(inv.bag_buttons.size()==60 and inv.quick_buttons.size()==6,"all storage and shortcut controls ready")
	await floor_test.shot("arrival")
	if not check(not inv.contents().has("powerbank") and not inv.order.has("powerbank") and slot_for("powerbank")==null,"no unowned power bank in a fresh bag"): return
	var meals=preload("res://scripts/campaign/counter_meals.gd")
	c.nutrition_view.prepare(c)
	for dish in meals.MENU:
		var serving=c.nutrition_view.prototypes[dish].find_child("Serving_"+dish,true,false)
		check(serving is MeshInstance3D and serving.mesh==meals.dishes[dish],"inspection and eating use matching solids: "+dish)
	var initial=inv.order.duplicate()
	var before=inv.contents()
	var original_hand=p.inventory.equipped
	await click(slot_for("food"))
	print("PACK readings ",phone.field_benefit.rows)
	check(phone.inventory_use.visible and phone.field_benefit.rows.size()==2 and phone.field_benefit.rows[0][3]<38 and phone.field_benefit.rows[1][3]<20,"real benefit limited by both personal needs")
	await click(slot_for("aid"))
	check(not phone.inventory_use.visible and phone.inventory_equip.visible,"healthy person can carry a kit but not waste it")
	await floor_test.shot("healthy")
	await click(slot_for("battery"))
	check(phone.inventory_use.visible and phone.field_benefit.rows.size()==1 and phone.field_benefit.rows[0][3]==90,"cell previews the home supply, not the monitor")
	await floor_test.shot("cell")
	await click(slot_for("parts"))
	check(not phone.inventory_use.visible and phone.inventory_equip.visible,"materials need hands, not a use command")
	check(phone.inventory_equip.text=="E/T  拿在手里" and phone.inventory_equip.accessibility_name==phone.inventory_equip.text,"both draw keys are on the actual hands-only button")
	await create_timer(.5).timeout
	if not check(c.panel.visible and phone.selected_item=="parts" and p.inventory.equipped==original_hand and inv.contents()==before,"single click selects materials without drawing even after the old delay"): return
	await floor_test.shot("parts")
	await tap(KEY_E)
	if not check(not c.panel.visible and p.inventory.equipped=="parts" and inv.contents()==before,"E draws a hands-only item without spending it"): return
	await tap(KEY_B)
	await click(slot_for("food"))
	await create_timer(.5).timeout
	if not check(c.panel.visible and phone.selected_item=="food" and p.inventory.equipped=="parts" and inv.contents()==before,"single click selects an edible stack without holding or using it"): return
	await click(slot_for("repair_pliers"))
	await tap(KEY_T)
	if not check(not c.panel.visible and p.inventory.equipped=="repair_pliers" and inv.contents()==before,"T also draws a hands-only tool"): return
	await tap(KEY_B)
	await click(slot_for("battery"))
	await tap(KEY_T)
	if not check(not c.panel.visible and p.inventory.equipped=="battery" and inv.contents()==before,"T draws a usable cell without consuming it"): return
	await tap(KEY_B)
	await click(slot_for("water"))
	var prop=phone.inventory_inspection
	if not check(is_instance_valid(prop.rig) and prop.current=="water","actual bottle model for inspection"): return
	var rotation=prop.spin.basis
	await floor_test.shot("water")
	var at=prop.get_global_transform_with_canvas()*(prop.size*.5)
	await drag(at,at+Vector2(94,31))
	check(not prop.turning and not rotation.is_equal_approx(prop.spin.basis) and inv.contents()==before,"drag inspects a real prop without touching stock")
	await floor_test.shot("turned")
	var old=inv.order.find("water")
	await tap(KEY_1)
	if not check(inv.quick[0]=="water" and inv.order[old]=="phone" and inv.contents()==before,"1 swaps the selected stack and the original phone pocket"): return
	check(phone.inventory_quick_slots[0].highlighted,"selection follows stack into the belt")
	await tap(KEY_4)
	check(inv.quick[0]=="" and inv.quick[3]=="water" and inv.contents()==before,"number moves a selected stack from one pocket to another")
	check(not slot_for("phone").task_hint.is_empty() and "手机任务" in slot_for("phone").accessibility_name and slot_for("phone").tooltip_text.is_empty(),"task marker and reading order without focus popup")
	await floor_test.shot("belt")
	await click(phone.inventory_quick_slots[3])
	check(inv.order.has("water") and not inv.quick.has("water"),"return stack with one click")
	await click(slot_for("phone"))
	await floor_test.shot("phone")
	check(prop.current=="phone" and is_instance_valid(prop.rig) and prop.rig.get_node("PhoneShell/StandbyClock").visible,"real phone shell reflects the charged standby screen")
	await tap(KEY_T)
	if not check(not c.panel.visible and p.inventory.equipped=="phone","T holds the phone without opening its apps"): return
	await tap(KEY_B)
	await tap(KEY_1)
	check(inv.quick[0]=="phone","phone can be bound again without opening it")
	await click(slot_for("water")); await tap(KEY_3)
	await tap(KEY_B)
	check(not game.ui_block and not c.panel.visible,"leaving the bag restores play")
	await tap(KEY_3)
	await create_timer(.4).timeout
	check(p.inventory.equipped=="water","same key now equips the bound stack")
	await tap(KEY_B)
	var disk=ConfigFile.new()
	check(disk.load(inv.layout_path)==OK and disk.get_value(inv.context,"quick")==inv.quick and disk.get_value(inv.context,"bag")==inv.order,"binding survives reopening and matches local settings")
	var stack=inv.contents().water
	await click(phone.inventory_quick_slots[2],Vector2.INF,MOUSE_BUTTON_RIGHT)
	await create_timer(.45).timeout
	check(not c.panel.visible and not game.ui_block and c.nutrition_view.effects.has(p.peer_id),"confirmed right-click returns to the drinking action")
	check(inv.contents().water==stack-1 and p.inventory.equipped=="water" and c.public.nutrition[str(p.peer_id)].hydration>99,"one drink, one bottle; surviving stack stays in hand")
	var receipt=c.survival.supply_gain
	check(receipt.visible and receipt.title=="饮水" and "水分" in receipt.gain and "饱食" not in receipt.gain and not inv.has_inventory_use("water"),"only the affected gauge is credited during the action")
	await floor_test.shot("drink")
	var bottle=p.arm_motion.item_models.water
	check(p.held_arms.visible and bottle.visible and bottle.get_node("OpenSpout").visible and c.nutrition_view.props[p.peer_id].get_node("OpenSpout").visible,"one sleeve and an open spout in both views")
	await create_timer(.36).timeout
	await floor_test.shot("sip")
	await create_timer(1.85).timeout
	await tap(KEY_B)
	var from=slot_for("parts"); var to=phone.inventory_quick_slots[4]
	await drag(from.get_global_transform_with_canvas()*(from.size*.5),to.get_global_transform_with_canvas()*(to.size*.5))
	check(inv.quick[4]=="parts" and inv.contents().parts==before.parts,"native drag still moves the entire stack")
	await click(slot_for("aid"))
	await click(phone.inventory_notes_button)
	await floor_test.shot("notes")
	check(phone.inventory_notes_panel.visible and "35" in phone.notes_caption.text and phone.notes_icon.texture!=null and "受伤" in phone.inventory_notes_text.text and not prop.visible,"notes stay reachable without a second preview")
	var pockets=initial.filter(func(x):return not x.is_empty())
	pockets.sort()
	check(pockets==["aid","battery","food","parts","repair_pliers","water"] and before.repair_pliers==1,"five supply stacks plus the resident’s own pliers; handset on belt")
	await click(phone.inventory_notes_button)
	# Controlled boundary cases on the isolated profile, after the clean route.
	var needs=c.model.data.nutrition[str(p.peer_id)]
	needs.hunger=31.; needs.hydration=93.
	c.model.data.power=573.
	c.public=c.model.public_view()
	await click(slot_for("food"))
	await floor_test.shot("meal")
	var forecast=phone.field_benefit.rows
	check(forecast.size()==2 and forecast[0][3]==38 and forecast[1][3]==7,"meal projects only the available room on each bar")
	check(phone.inventory_use.is_visible_in_tree() and phone.inventory_use.text=="E  喝汤" and phone.inventory_equip.is_visible_in_tree() and phone.inventory_equip.text=="T  拿在手里","the meal buttons show their own shortcuts and specific verbs")
	check(phone.context_use.is_visible_in_tree() and phone.double_click_hint.is_visible_in_tree(),"mouse gestures remain together in the footer")
	await tap(KEY_E)
	await create_timer(.47).timeout
	print("PACK consumed ",receipt.title," ",receipt.gain)
	check(receipt.visible and receipt.title=="炖肉蔬菜汤" and receipt.gain=="饱食 +38    水分 +7" and inv.contents().food==before.food-1,"host reports the actual two capped changes, not the recipe")
	await floor_test.shot("eaten")
	var grip=c.nutrition_view.item_hands[p.peer_id]
	check(p.held_arms.visible and p.arm_motion.item_models.food.visible and grip.contact_error<.001 and not is_instance_valid(grip.arms) and not bottle.get_node("OpenSpout").visible,"bowl supported on the animated palm in both views")
	await create_timer(.36).timeout
	await floor_test.shot("taste")
	var fx=c.nutrition_view.effects.get(p.peer_id,{})
	while float(fx.get("time",2))<1.1 and c.nutrition_view.effects.has(p.peer_id): await process_frame
	var body=c.nutrition_view.props.get(p.peer_id)
	var closeup=p.arm_motion.item_models.food.find_child("Serving_food",true,false)
	check(is_instance_valid(body) and body.find_child("Serving_food",true,false).mesh==meals.bites.food and closeup.is_visible_in_tree() and closeup.mesh==meals.bites.food,"the first sip lowers the broth for owner and bystanders")
	await floor_test.shot("second")
	await create_timer(1.65).timeout
	await tap(KEY_B); await click(slot_for("battery"))
	check(not receipt.visible and phone.field_benefit.rows[0][3]==27,"receipt clears and cell clamps to remaining capacity")
	var hand=p.inventory.equipped
	var cell=slot_for("battery")
	var centre=cell.get_global_transform_with_canvas()*(cell.size*.5)
	for twice in [false,true]:
		for down in [true,false]:
			var edge=InputEventMouseButton.new()
			edge.button_index=MOUSE_BUTTON_LEFT; edge.pressed=down; edge.double_click=twice and down
			edge.position=centre; edge.global_position=centre
			root.push_input(edge,true)
		if not twice: check(c.panel.visible and p.inventory.equipped==hand and inv.contents().battery==before.battery,"first click does not pre-empt a double-click")
	await create_timer(.43).timeout
	check(receipt.visible and receipt.gain=="备用电 +27" and inv.contents().battery==before.battery-1 and p.inventory.equipped==hand,"double-click spends exactly one battery without a delayed draw")
	await floor_test.shot("recharged")
	await create_timer(1.9).timeout
	await tap(KEY_B); await click(slot_for("battery"))
	await click(slot_for("battery"),Vector2.INF,MOUSE_BUTTON_RIGHT)
	check(not phone.inventory_use.visible and c.panel.visible and inv.contents().battery==before.battery-1,"full backup never offers or spends a second cell")
	check(phone.inventory_equip.text=="E/T  拿在手里","a full backup switches the same cell to both hold keys")
	await tap(KEY_B)
	var kit=c.model.data.physical_items.bags[c.member_tokens[p.peer_id]]
	kit.water=1; c.model.data.supplies.water=1
	c.model.data.nutrition[str(p.peer_id)].hydration=20.
	c.sync_state()
	await tap(KEY_3)
	await create_timer(.55).timeout
	if not check(p.inventory.equipped=="water" and inv.contents().water==1,"last bottle in the bound pocket"): return
	await tap(KEY_T)
	await create_timer(.45).timeout
	check(not inv.contents().has("water") and p.inventory.equipped=="none" and p.held_item.desired(p)=="nutrition","T spends only the last bottle, not the drinking action")
	await create_timer(1.95).timeout
	check(inv.quick[2].is_empty() and p.free_for_torch(),"after the last sip the empty hand can draw a light")

func drag(start: Vector2,end: Vector2):
	var down=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT; down.pressed=true
	down.position=start; down.global_position=start
	root.push_input(down,true); await process_frame
	var last=start
	for i in range(1,8):
		var slide=InputEventMouseMotion.new()
		slide.position=start.lerp(end,i/7.); slide.global_position=slide.position
		slide.button_mask=MOUSE_BUTTON_MASK_LEFT; slide.relative=slide.position-last; last=slide.position
		root.push_input(slide,true)
		await process_frame
	var up=down.duplicate(); up.pressed=false
	up.position=end; up.global_position=end
	root.push_input(up,true)
	for i in 4: await process_frame

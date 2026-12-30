extends "res://dev/qa_five_day_continuous.gd"
## D4-02 after the robot drill. Never inject a radio, a slot or an arm pose.
func route():
	if not check(c.Domestic.radio_location(c.public)=="living","this household still has the original receiver"):return
	var deployed=c.Layout.house_node(c).get_node("Gameplay/PortableRadio")
	var model=deployed.find_child("IndexedModel",true,false)
	if not check(model.has_node("Dials/Tuning") and model.mesh.get_aabb().size.y>.5,"full aerial and physical controls on the home receiver"):return
	if not await walk_target("living-room radio pickup","portable_radio",point("portable_radio")):return
	await aim(c.targets.portable_radio)
	if not check(c.aim()=="portable_radio","the original living-room interaction still works"):return
	await capture_endpoint("on-cabinet")
	key(KEY_E); key(KEY_E,false); await step(5)
	if not check(c.Domestic.radio_location(c.public)=="packed" and not deployed.visible,"one receiver leaves the table"):return
	if not await acknowledge_items():return
	key(KEY_B); key(KEY_B,false); await step(9)
	var pocket=c.campaign_inventory
	var phone=c.handbook.phone
	var slot: Button
	for tile in pocket.bag_buttons:
		if tile.item=="radio": slot=tile; break
	if not check(slot!=null and pocket.contents().get("radio")==1,"a single receiver in the actual pack"):return
	if not await opening_click(slot,"select receiver"): return
	var mat=phone.inventory_inspection
	if not await opening_click(mat.lens,"inspect actual receiver"): return
	var shell=mat.rig.find_child("IndexedModel",true,false)
	if not check(mat.enlarged and shell.has_node("Dials/Tuning") and shell.mesh.get_aabb().size.y<.165 and model.mesh.get_aabb().size.y>.5,"only the packed radio retracts its antenna"):return
	var folded=shell.mesh
	await capture_endpoint("inspect")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	if not await opening_click(phone.inventory_use if pocket.use_places_in_hand("radio") else phone.inventory_equip,"carry receiver"):return
	await step(72)
	var hands=p.arm_motion
	var held=hands.item_models.get("radio")
	if not check(p.held_item.shows("radio") and is_instance_valid(held) and held.visible and hands.hand.visible() and hands.grip_error<.004,"folded radio in the fitted right palm"):return
	var displayed=held.find_child("IndexedModel",true,false)
	if not check(displayed.mesh==folded and displayed.has_node("Dials/Tuning") and p.equipment.items.radio.visible,"same stowed geometry inside and outside the pack"):return
	await capture_endpoint("held")
	if not await walk("original bathroom shelf",point("bath_storage")):return
	await aim(c.targets.five_lower_stock)
	if not check(c.aim()=="five_lower_stock","supply box beside the washer, clear of the receiver"):return
	key(KEY_E); key(KEY_E,false); await step(36)
	if not check(deployed.visible and c.Domestic.radio_location(c.public)=="bathroom" and not pocket.contents().has("radio") and not p.held_item.shows("radio"),"the original tall antenna returns when placed; no second item remains equipped"):return
	await aim(c.targets.pipe)
	if not check(c.aim()=="pipe","retained washer interaction after placement"):return
	await capture_endpoint("placed")

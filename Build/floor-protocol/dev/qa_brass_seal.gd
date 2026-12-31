extends "res://dev/qa_field_instruments.gd"
## The normal D4 handoff, a real B / Tools click and a teammate changing
## the shared selection while the inspection surface stays open.
const Plan=preload("res://scripts/campaign/house_priority.gd")

func drill():
	await create_timer(.5).timeout
	var inv=c.campaign_inventory
	var phone=c.handbook.phone
	c.State.FiveDay.enter(c.model,"D4-02")
	c.public=c.model.public_view()
	c.Layout.assign(c)
	c.five_day.initialize_event()
	c.update_stage()
	var f=c.model.data.five_day
	var prep=c.five_day.preparation
	check(not inv.contents().has("brass_seal"),"no service key before collection")
	f.done={"route":true,"order":true,"pickup":true}
	f.local_order={"status":"received","fulfillment":"community_stock"}
	prep.effect("D4-02","pickup",{"id":1})
	preload("res://scripts/campaign/physical_items.gd").reconcile(c,1)
	c.public=c.model.public_view()
	await tap(KEY_B)
	await create_timer(.3).timeout
	if not check(c.handbook.page=="inventory" and phone.pack_lid.available(),"B opens the backpack"): return
	var layout=inv.order.duplicate()
	var belt=inv.quick.duplicate()
	var seal=phone.inventory_seal
	if not check(seal.is_visible_in_tree() and inv.contents().get("brass_seal",0)==1 and seal.item=="brass_seal","one shared pocket under All"): return
	await click(phone.dividers.tabs[3])
	if not check(seal.is_visible_in_tree() and seal.item_image.texture==inv.Catalog.ui_icon("brass_seal") and seal.tag=="铜签","illustrated item under Tools"): return
	await click(seal)
	var lens=phone.inventory_inspection
	if not check(lens.current=="brass_seal" and is_instance_valid(lens.rig) and lens.lens.visible,"click selects the 3D casting"): return
	check(not phone.inventory_equip.visible and not phone.inventory_drop.visible and not phone.pack_lid.transfer.visible,"no personal stack actions")
	await capture("brass-seal")
	for code in [KEY_Q,KEY_1,KEY_G,KEY_T]: await tap(code)
	check(inv.order==layout and inv.quick==belt and "brass_seal" not in layout and "brass_seal" not in belt and c.panel.visible,"no pocket consumed or duplicate shortcut")
	await tap(KEY_E)
	check(phone.inventory_notes_panel.visible and "厨房" in phone.inventory_notes_text.text,"instructions identify the power unit")
	await tap(KEY_E)
	await click(lens.lens)
	if not check(lens.enlarged,"inspect full size"): return
	var s=f.world.preparation
	if not check(Plan.turn_key(f,"five_lower_stock",Plan.key_turn(s)),"teammate chooses reserve"): return
	c.public=c.model.public_view()
	prep.seals.sync(prep)
	phone.refresh_inventory_detail()
	var key=prep.seals.key
	if not check(is_instance_valid(key) and key.visible and key.get_parent()==prep.seals.plates.store,"one mounted lever"): return
	check(key.get_node("Thumbturn").mesh==lens.rig.get_node("Thumbturn").mesh and "已加强储备箱" in lens.item_name.text,"same mesh, live status")
	await capture("brass-seal-installed")
	Plan.turn_key(f,"five_lower_stock",Plan.key_turn(s))
	c.public=c.model.public_view()
	prep.seals.sync(prep)
	phone.refresh_inventory_detail()
	check(not key.visible and "未使用" in phone.inventory_detail.text and inv.contents().get("brass_seal",0)==1,"cancellation keeps exactly one key")

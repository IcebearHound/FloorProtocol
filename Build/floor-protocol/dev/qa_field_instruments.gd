extends "res://dev/qa_hallway_hud.gd"
## Actual D1 controls and first-person camera. Low nutrition, torch ownership
## and the facility handoff below are fixtures in a private QA save.
var samples={}

func capture(tag: String):
	for frame in 5: await process_frame
	await RenderingServer.frame_post_draw
	var bars=[c.survival.health_bar,c.survival.needs_bars.hunger,c.survival.needs_bars.hydration,c.handbook.stamina]
	var values=bars.map(func(bar): return bar.value)
	samples[tag]={
		"vitals":values,"readback":bars.map(func(bar): return bar.accessibility_name),
		"mode":c.instrument.mode,"leg":c.instrument.place,"distance":c.instrument.meters,
		"goal":c.objective.text,"slots":c.campaign_inventory.buttons.filter(func(b): return b.is_visible_in_tree()).map(func(b): return b.slot_index+1),
		"hints":c.handbook.quickbar.get_meta("action_footer_cues",[]),
		"care":c.survival.condition.mode,"emf":p.emf_signal,"cooldown":p.emf_until,"terminal":p.battery,
	}
	print("FIELD ",tag," ",JSON.stringify(samples[tag]))
	var image=root.get_texture().get_image()
	check(image.save_webp(dir.path_join(tag+".webp"),false,.95)==OK,"rendered "+tag)

# Exercise the same rendered controls used by MouseButton and DeskCursor;
# the preview and the two reversible moves must not duplicate ownership.
func pack_drill():
	var inv=c.campaign_inventory
	var phone=c.handbook.phone
	var held=inv.contents().duplicate(true)
	var pocket=phone.inventory_quick_slots[3]
	if not check(pocket.item.is_empty() and phone.selected_item in inv.order,"a spare loop and a selected stack"): return
	var selected=phone.selected_item
	var original=inv.quick.duplicate()
	var packed=inv.order.duplicate()
	var count=phone.inventory_count.text
	var shell=phone.inventory_view
	var selected_icon=inv.item_icon(selected)
	var motion=InputEventMouseMotion.new()
	motion.position=pocket.get_global_rect().get_center()
	motion.global_position=motion.position
	root.push_input(motion,true)
	await process_frame
	check(pocket.previewing() and pocket.preview_icon==selected_icon and not pocket.item_image.visible and not pocket.quantity.visible,"rollover previews without inventing a stack")
	await capture("pack-offer")
	await click(pocket,Vector2.INF,MOUSE_BUTTON_RIGHT)
	check(inv.quick==original and held==inv.contents(),"right button on empty loop does not use the selection")
	await click(pocket)
	check(pocket.item==selected and not pocket.previewing() and pocket.highlighted and selected not in inv.order and inv.quick.count(selected)==1,"one tap moves, not copies, the selected stack")
	check(phone.inventory_count.text!=count and phone.pocket_hint.index==3,"detail and load update on release")
	await capture("pack-set")
	await tap(KEY_6)
	check(pocket.item.is_empty() and inv.quick[5]==selected and phone.pocket_hint.index==5,"keys and pointer share one slot map")
	await click(phone.inventory_quick_slots[5])
	check(inv.quick==original and inv.order==packed and phone.inventory_count.text==count and phone.inventory_view==shell,"click occupied loop to put back in the same bag")
	check(held==inv.contents() and inv.settings.get_value(inv.context,"quick",[])==original and inv.settings.get_value(inv.context,"bag",[])==packed,"return persists without affecting supplies")
	var food=inv.order.find("food")
	if food>=0:
		await select_stack(phone.inventory_bag_slots[food])
		await capture("pack-food")
		var box=Rect2(Vector2.ZERO,c.panel.get_parent().size)
		check(phone.field_benefit.visible and box.encloses(phone.inventory_use.get_global_rect()) and box.encloses(pocket.get_global_rect()),"benefits and both actions fit")
		await select_stack(phone.inventory_bag_slots[packed.find(selected)])
		await click(phone.inventory_inspection.lens)
		await capture("pack-lens")
		check(phone.inventory_inspection.enlarged and phone.inventory_inspection.visible,"selected prop enlarged on the work mat")
		await click(phone.inventory_inspection.close_lens)
		check(not phone.inventory_inspection.enlarged and shell.is_visible_in_tree(),"return to same view")

func drill():
	await create_timer(.65).timeout
	var inv=c.campaign_inventory
	var pulse=c.survival.health_bar
	var pace=c.handbook.stamina
	var bars=[pulse,c.survival.needs_bars.hunger,c.survival.needs_bars.hydration,pace]
	await capture("wake")
	check(c.instrument.mode=="phone" and c.instrument.is_visible_in_tree(),"the network check lights the phone")
	check(bars.all(func(bar): return bar.is_visible_in_tree() and not bar.accessibility_name.is_empty()),"all four real readouts are named")
	for b in bars:
		check(not bars.any(func(other): return other!=b and other.get_global_rect().intersects(b.get_global_rect())),"no overlap: "+b.name)
	await tap(KEY_6)
	await capture("six")
	check(inv.selected==5 and inv.buttons.all(func(b):return b.visible),"6 selects and expands all slots")
	await tap(KEY_B)
	await create_timer(.3).timeout
	check(c.panel.visible and bars.all(func(bar): return not bar.is_visible_in_tree()) and not inv.slots.visible,"inventory suppresses field controls")
	await capture("pack")
	await pack_drill()
	await tap(KEY_ESCAPE)
	await create_timer(.7).timeout
	check(bars.all(func(bar): return bar.is_visible_in_tree()),"inventory dismissal restores field controls")
	c.handbook.tracked_place="home_door"
	await capture("route")
	var heading=c.instrument.heading
	var leg=c.handbook.navigation_route()
	if not check(c.instrument.mode=="walk" and c.instrument.meters==roundi(leg.distance) and "下楼" in c.instrument.place,"walkable length to the front door"): return
	# Interrupt one cached query, as when a sprint takes the walker just
	# outside the mesh. This only replaces the private test readback.
	var landing=c.map.to_local(leg.goal)
	c.map_pins["21"]={"x":landing.x+3.,"z":landing.z,"name":"小林"}
	c.handbook.map_route_cache=leg.duplicate()
	c.handbook.map_route_cache.merge({"status":"unreachable","path":PackedVector3Array()},true)
	c.handbook.map_route_cache.erase("distance")
	c.handbook.map_route_cached_at=Time.get_ticks_msec()+6000
	await capture("floor")
	check(c.instrument.mode=="level" and c.instrument.meters<0 and not c.instrument.needle.visible and "楼下" in c.instrument.via.text,"unrouted floor is not a fictitious shortcut")
	var markers=c.objective_hud.get_parent().get_children().filter(func(node): return node.get_script()==preload("res://scripts/campaign/world_markers.gd"))
	check(markers.size()==1 and markers[0].marker_labels.size()==1 and "小林" in markers[0].marker_labels[0].text,"only the explicit teammate pin remains")
	c.map_pins.erase("21")
	c.handbook.map_route_cached_at=-1000
	c.handbook.map_route_cache=leg
	p.apply_mouse_look(Vector2(.6,0)/game.sensitivity)
	await capture("turn")
	check(c.instrument.mode=="walk" and absf(wrapf(c.instrument.heading-heading+.6,-PI,PI))<.03,"the needle counters actual look")
	p.apply_mouse_look(Vector2(-.6,0)/game.sensitivity)
	var at=p.global_position
	Input.action_press("forward"); Input.action_press("sprint")
	await create_timer(.18).timeout
	await capture("run")
	check(pace.running and pace.value<p.max_stamina(),"running consumes stamina and switches the mark")
	Input.action_release("sprint"); Input.action_release("forward")
	print("WALKED ",p.global_position.distance_to(at))
	Input.action_press("crouch")
	await capture("low")
	check(pace.low and "蹲行" in pace.accessibility_name,"crouch replaces the run mark")
	Input.action_release("crouch")
	c.model.data.supplies.flashlight=1
	preload("res://scripts/campaign/physical_items.gd").reconcile(c,p.peer_id)
	c.public=c.model.public_view(); c.item_intro.pending.clear(); c.item_intro.current={}
	await create_timer(.45).timeout
	inv.assign("quick",4,{"item":"flashlight","kind":"bag","index":inv.order.find("flashlight")})
	await tap(KEY_F)
	await create_timer(.65).timeout
	await capture("lamp")
	check(p.effective_flashlight() and inv.buttons[4].visible and inv.buttons[4].key_number.text=="5","F draws the real lamp; sparse key 5 remains")
	game.set_physics_process(false); p.set_physics_process(false)
	c.phone_power.state().level=12.
	c.public.nutrition[str(p.peer_id)]={"hunger":50.,"hydration":5.}
	p.stamina=15.; p.sprint_exhausted=true; p.health=31.
	await capture("hurt")
	var finder=inv.quiet_hud.finder
	check(finder.is_visible_in_tree() and finder.value==12 and finder.target.begins_with("charger_"),"low handset finds a live bedside pad, without a notice")
	check(not c.notice.text.contains("请及时充电") and not c.notice.text.contains("已低至"),"the finder never overwrites dialogue")
	check(pulse.value==31. and pulse.damage_flash and pulse.animation_time>0,"confirmed damage leaves a transient arc")
	check(pace.rearm>0. and is_equal_approx(pace.get_node("UnavailableCapacity").available,.5),"capacity and rearm threshold are distinct")
	await create_timer(1.2).timeout
	await capture("thirst")
	check(c.survival.ration.visible and not pulse.is_processing(),"ration cue survives the damage afterimage")
	c.public.nutrition[str(p.peer_id)].hydration=58.; p.health=71.
	await capture("restored")
	check(not pulse.damage_flash and pulse.animation_time>0 and not c.survival.ration.visible,"positive readback retires urgent ration hint")
	var pad=finder.target
	var power=c.phone_power
	power.set_process(false)
	power.peers[924]={"level":15.,"source":pad}
	await capture("next-pad")
	check(finder.target!=pad and finder.target.begins_with("charger_"),"a pad taken by a teammate is skipped")
	power.peers.erase(924)
	power.state().bank_uses=1
	await capture("in-pack")
	check(finder.target=="powerbank" and finder.lead.contains("1 次"),"the last portable charge is usable without a spare pack")
	power.state().source="bank"
	await capture("on-lead")
	check(not finder.is_visible_in_tree(),"charging dismisses the finder")
	power.state().source=""; power.state().bank_uses=0
	power.set_process(true)
	c.handbook.tracked_place=""
	c.public.day=4
	var f=c.public.five_day
	f.event="D4-02"; f.done={"pickup":true,"board_latch":true,"board_east":true,"board_north":true}
	f.world.preparation={"boarding":{"latch":true,"east":true,"north":true},"board_kits":7}
	await capture("repairs")
	check(c.task_progress_bar.visible and not c.task_progress.visible and c.instrument.stops==[[2,8],[1,2]],"separate real counts for windows and latches")
	check(c.instrument.jobs==[["window","一楼",2,3],["window","二楼",0,5],["lock","锁件",1,2]],"show the floor of the fitted windows and the two catches")
	c.public.day=3; f.event="D3-04"; f.done={"arrive":true}; f.gate_remaining=18.8
	await capture("gate")
	check(c.instrument.remaining==19 and c.title.text.ends_with("00:19"),"the gate counts up to the next second")
	c.model.data.stage="facility"; c.public=c.model.public_view()
	c.enter_facility()
	p.detector=true; p.inventory.equipped="detector"; p.inventory.action_until=0.; p.battery=9.
	c.phone_facility.tick(0.)
	await capture("receiver")
	await tap(KEY_Z)
	c.phone_facility.tick(0.)
	await capture("signal")
	check(p.battery==4. and p.emf_until>0. and p.inventory.action=="scan","accepted scan consumes terminal charge and starts cooldown")
	var serial=p.inventory.serial
	p.emf_until=0.; p.inventory.action_until=0.; p.health=28.
	p.inventory.counts.aid=1
	await tap(KEY_Z)
	check(p.battery==4. and p.emf_until==0. and p.inventory.serial==serial,"an underpowered repeat never fakes a scan")
	await capture("empty")
	check(c.survival.condition.visible,"field care and the receiver can coexist")
	var report={"renderer":RenderingServer.get_current_rendering_method(),"checks":floor_test.checks,"samples":samples}
	FileAccess.open(dir.path_join("instruments.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))

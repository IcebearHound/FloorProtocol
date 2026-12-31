extends "res://dev/qa_five_day_continuous.gd"
## Begin at the real post-hatch save. The same route also exercises the
## split-kit, drawer and staged-bottle path with FLOOR_PROTOCOL_CARE_*.
const Items=preload("res://scripts/campaign/physical_items.gd")
var inspected_arm=false
var watched=false
var returned=false

func route():
	var care=c.five_day.medical_care
	var props=care.fittings
	if not check(c.public.five_day.event=="D5-07" and props.visible,"the original post-hatch bathroom has its work light"): return
	if not inspect_bench(care): return
	await capture_endpoint("arrival")
	await fifth_day_refuge_route()
	if c.public.five_day.event!="E-01": return
	await step(6)
	check(props.visible and props.receiver.global_position.is_equal_approx(props.radio_mark.global_position+Vector3.UP*.1) and props.speaker.position.is_equal_approx(props.speaker_slot) and props.radio_mark.global_position.is_equal_approx(c.ORIGIN+props.radio_slot),"dawn leaves both receivers and the tuning ray on the same shelf without overlap")
	check(props.radio_lamp.visible==c.five_day.refuge_radio.powered(c.public) and not props.line_lamp.visible,"only a placed, powered receiver gets the dawn listening light")
	var line="night-line:"+str(c.public.get("seed",0))
	var count=c.services.notifications.entries.filter(func(row): return row.key==line).size()
	check(count==int(care.rest.state().get("line_waiting",false)),"a real unanswered line is reported once, only at dawn")
	check(not care.rest.overlay.visible and not care.rest.sleeping() and p.camera.position.y>1.4,"dawn returns the player to standing")

func inspect_bench(care) -> bool:
	var pad=care.rest.pad
	if not check(pad.visible and pad.is_ancestor_of(care.models.blanket) and pad.global_position.distance_to(c.targets.bath.global_position)<.5 and c.handbook.marker_title("bath").contains("坐垫"),"quilt, marker and the actual bathroom target share a wall"): return false
	var loader=c.five_day.refuge_radio.washroom.get_node("TopLoader")
	var shell=c.map.get_node("Buildings/A02/Washing_machine_02")
	var lid=c.map.get_node("Buildings/A02/Washing_machine_d_02")
	var badge=loader.get_node("SwallowBadge")
	var old=shell.global_transform*shell.mesh.get_aabb()
	var deck=loader.to_global(Vector3(0,1.196,.0598))
	if not check(not shell.visible and shell.has_node("AssetCollision") and loader.is_visible_in_tree() and lid.is_visible_in_tree(),"only the solid washer skin is replaced; retain original collision and lid"): return false
	if not check(badge.global_basis.z.dot(Vector3.RIGHT)>.99 and absf(badge.global_position.x-old.end.x)<.012 and deck.distance_to(c.ORIGIN+Vector3(care.surface.x,care.lamp_support.end.y,care.surface.z))<.002,"washer and badge face the aisle under the original treatment plane"): return false
	var stock=c.five_day.preparation.reserve.locker
	var label=stock.get_node("InventoryPlate")
	if not check(is_equal_approx(stock.to_local(c.targets.five_lower_stock.global_position).x,label.position.x),"stock aim is on the clear enamel, not on a supply"): return false
	for key in care.DETAILS:
		if not check(c.targets[key].collision_layer==0,"detail shares the bench without stealing the ray: "+key): return false
	for item in care.supplies.KEYS:
		if care.supplies.state()[item].mode!="stock": continue
		var model=care.models[item]
		if not model.visible: continue
		var b=care.supplies.mesh_bounds(model)
		var area=c.targets[care.supplies.KEYS[item]]
		if not check(area.position.is_equal_approx(b.get_center()) and area.collision_layer==(0 if item=="dirty_canvas" else 4),"stock centre and pickup layer: "+item): return false
		if item=="dirty_canvas":
			var hit=c.targets[care.BENCH].get_child(0)
			var inside=hit.to_local(care.w.root.to_global(b.get_center())).abs()
			if not check(inside.x<hit.shape.size.x*.5 and inside.z<hit.shape.size.z*.5 and absf(b.position.y-care.lamp_support.end.y-.004)<.002,"dirty cloth rests on the shared bench"): return false
		elif not check(b.end.x<stock.position.x+label.position.x-label.mesh.size.x*.5 and absf(b.position.y-stock.position.y-stock.LID)<.005,"stocked prop clears all three windows and rests on the lid: "+item): return false
	var props=care.fittings
	if not check(props.plate_hits.size()==2 and props.plate_hits.keys().all(func(hit): return not hit.disabled and hit.global_position.is_equal_approx(props.plate_hits[hit])),"both shelf faces share the devices' approach and ray"): return false
	if not check(props.lever.global_position.distance_to(c.targets.five_medical_power.global_position)<.002,"power lever matches the switch, not the tray"): return false
	return check(care.models.card.position.is_equal_approx(care.clipboard) and care.clipboard.distance_to(c.targets.five_medical_card.position)<.025,"original hospital sheet and registration spot share one physical board")

func capture_endpoint(tag: String="endpoint"):
	await super.capture_endpoint(tag)
	var arm=c.five_day.wound_visuals
	if tag=="medical-posture-care":
		var lap=arm.lap
		if not check(is_instance_valid(lap) and lap.is_visible_in_tree() and lap.rig==p.equipment.rig and not arm.patient_arm.visible,"seated eyes use the actual actor rig instead of the standing view arm"): return
		if not check(lap.pieces.size()>arm.meshes.size() and lap.pieces.all(func(part): return part.copy.layers==2 and part.copy.get_node(part.copy.skeleton)==lap.rig),"knees, uncovered hand and rolled sleeve share the same seated skeleton"): return
		if not check(arm.pad_profiles.has("lap") and arm.local_cloth.is_visible_in_tree() and arm.local_cloth.mesh==arm.pad_profiles.lap.cloth,"the fitted dressing reaches the seated wrist"): return
		var center=arm.dressing.global_position
		var point=p.camera.unproject_position(center)/p.camera.get_viewport().get_visible_rect().size
		check(not p.camera.is_position_behind(center) and point.x>.33 and point.x<.87 and point.y>.38 and point.y<.9,"seated glance frames the bandaged wrist above the action strip")
	if tag!="watch-start": return
	var watch=c.five_day.medical_care.rest
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(6)
	var at=watch.state().elapsed
	await step(12)
	check(c.paused and c.ui.visible and c.panel.is_visible_in_tree() and not watch.overlay.visible and watch.threshold.glass.stream_paused and is_equal_approx(watch.state().elapsed,at),"pause covers the watch and freezes its clock and footsteps")
	await super.capture_endpoint("watch-pause")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(6)
	check(not c.paused and watch.overlay.visible and not c.ui.visible and not watch.threshold.glass.stream_paused and watch.state().elapsed>at,"resume restores the same watch, not another intro")

func aim(target: Node3D):
	await super.aim(target)
	var name=c.aim()
	match name:
		"five_care_dirty": await capture_endpoint("isolate")
		"five_care_kit": await capture_endpoint("kit")
		"five_medical_surface":
			if not c.five_day.medical_care.state().clean: await capture_endpoint("contamination")
			elif p.inventory.equipped=="care_dressing": await capture_endpoint("place-dressing")
			elif p.inventory.equipped=="care_water": await capture_endpoint("place-water")
			elif p.inventory.equipped=="care_kit": await capture_endpoint("place-case")
			elif c.five_day.medical_care.state().lamp_fixed: await capture_endpoint("lit-surface")
		"five_patient":
			var f=c.public.five_day
			if not inspected_arm and game.players.size()==1 and f.done.has("kit") and not f.done.has("dress"):
				inspected_arm=true
				var visuals=c.five_day.wound_visuals
				for i in 48:
					await step()
					if visuals.inspection>=1.: break
				await step(2)
				var marker=visuals.forearm.get_node("Wound")
				var point=p.camera.unproject_position(marker.global_position)
				var screen=p.camera.get_viewport().get_visible_rect()
				var cue=c.interaction_indicator.current.get("wrap",{})
				check(visuals.inspection>=1. and marker.is_visible_in_tree() and marker.mesh is ArrayMesh,"looking down presents the actual wounded arm")
				check(point.distance_to(screen.get_center())<screen.size.y*.11 and point.distance_to(cue.get("focus",Vector2.INF))<6.,"wound and targeting brackets agree near the reticle")
				check(c.prompt.text=="[ 按住 E ] 包扎右前臂" and c.five_day.medical_care.next_step().key.is_empty(),"one self-wrap command, not R or a route to the floor")
				check(not visuals.dressing.get_node("SealedPad").visible,"packaging never appears on skin")
				await capture_endpoint("inspect-right-forearm")
			if p.inventory.equipped=="care_water":
				await capture_endpoint("offer-drink")
				var arm=c.five_day.wound_visuals
				var solver=arm.view_solver
				var bounds=solver.palm_bounds("right",arm.palm_pose.basis)
				var wrist=solver.world_pose(solver.chains.right.hand).origin
				var foot=arm.bottle_box.get_center()
				foot.y=arm.bottle_box.position.y
				check(bounds.size.x<.23 and arm.palm_pose.origin.distance_to(wrist)<.15 and arm.lit_bottle.to_global(foot).distance_to(arm.palm_pose.origin)<.002,"original bottle base rests on the measured palm without a map-offset jump")
		"bath":
			if watched or not c.public.five_day.done.has("comfort"): return
			check(c.five_day.hint("bath")=="[ E ] 靠墙歇到天亮","one watch action, without a plot spoiler or duplicate panel legend")
			check(not c.services.notifications.seen.has("night-line:"+str(c.public.get("seed",0))),"no disconnection notice on approach or cancelled watch")
			watched=true
			key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(4)
			if not check(c.panel.visible and c.modal_key=="bath","左键 checks the watch face"): return
			await capture_endpoint("watch-face")
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
			check(not c.five_day.medical_care.rest.ready_here(c.five_day.medical_care.rest.state()),"reading the watch does not consent to rest")

func take_out_owned(key_name: String) -> bool:
	if key_name=="care_kit" and OS.get_environment("FLOOR_PROTOCOL_CARE_SEPARATE")!="1" and not returned:
		var care=c.five_day.medical_care
		var slots=care.supplies.state()
		var owned=Items.owned(c.public,p.peer_id)
		if not check(slots.dressing.mode=="clipped" and owned.get("care_kit",0)==1 and owned.get("care_dressing",0)==0 and c.model.valid(c.model.data),"the original case and clipped packet have one carry slot in a valid world"): return false
		if not check(care.supplies.support_arm.visible and care.models.medical_kit==c.five_day.preparation.reserve.kit,"the left hand supports the original reserve case"): return false
		if not check(c.aim()=="five_care_kit","the case can be returned to its previous position"): return false
		key(KEY_E); key(KEY_E,false); await step(5)
		if not check(care.supplies.together(care.supplies.state()) and p.inventory.equipped!="care_kit" and c.public.five_day.world.reserve.gear.medical_kit,"E returns both intact to stock"): return false
		if not check(not c.five_day.preparation.reserve.gear_names(c.public).has("medical_kit"),"the case on the lid cannot also be taken from the drawer"): return false
		returned=true
		await aim(c.targets.five_care_kit)
		key(KEY_E); key(KEY_E,false); await step(40)
		if not check(p.inventory.equipped=="care_kit" and care.supplies.state().dressing.mode=="clipped" and not c.panel.visible,"E lifts the pair directly a second time"): return false
	return await super.take_out_owned(key_name)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	if task_id=="record":
		var owned=Items.owned(c.public,p.peer_id)
		if not check(p.inventory.equipped!="medical_card" and owned.get("medical_card",0)==0 and owned.get("medical_record",0)==1 and not c.public.five_day.world.reserve.gear.has("medical_card"),"one original sheet becomes exactly one departure record"): return false
		var care=c.five_day.medical_care
		if not check(not care.models.card.visible and care.fittings.find_child("RecordClipboard",true,false).is_visible_in_tree(),"signed original travels in the bag; the actual writing board remains"): return false
		await aim(c.targets.five_medical_surface)
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(4)
		if not check(c.panel.visible and c.modal_key=="five_medical_surface","left click opens the shared bench menu"): return false
		if not await actual_button("记录"): return false
		if not check(c.panel.visible and c.modal_key=="five_medical_card","bench shows the actual signed injury record"): return false
		await capture_endpoint("record-signed")
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
		var receiver=c.five_day.refuge_radio
		if receiver.ringing(c.public):
			await aim(c.targets.pipe)
			if not check(c.aim()=="pipe" and c.five_day.hint("pipe")=="[ E ] 接夏禾的电话" and Items.legacy_action(c,"pipe").is_empty(),"incoming call owns the actual blue plate"): return false
			key(KEY_E); key(KEY_E,false); await step(4)
			if not check(c.modal_key=="five_refuge_radio" and receiver.page=="splice" and receiver.powered(c.public) and Items.owned(c.public,p.peer_id).get("radio",0)==0,"E answers once and leaves the physical set on its shelf"): return false
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
	return true

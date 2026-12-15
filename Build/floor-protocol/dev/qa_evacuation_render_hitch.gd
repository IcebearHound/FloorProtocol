extends "res://dev/qa_five_day_continuous.gd"
## Actual failed-route save and ordinary retrieval; the isolated intentional
## stall diagnoses elapsed wall time with no simulation motion or user release.
func _initialize():
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_RESUME","E-02")
	# A real E-02 checkpoint can be supplied from the current continuous
	# route; the October fixture is optional, not a shipping dependency.
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE").is_empty():
		OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE",ProjectSettings.globalize_path("res://qa/root-oct8-evac-render-hitch-r1-save.json"))
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP","E-02")
	OS.set_environment("FLOOR_PROTOCOL_QA_TIMING","realtime")
	super._initialize()

func route():
	var desk=c.five_day.evacuation.transfer
	var f=c.public.five_day
	if f.done.has("batch") and not f.done.has("route") and f.world.evacuation.route.cargo.mode=="ground" and f.world.get("reserve",{}).get("gear",{}).get("blueprint",false):
		check(c.handbook.destination()=="five_evac_cargo" and "工具箱" in c.goal_text() and "队友" not in desk.hint("five_evac_receiver"),"recover the original drawing from the dropped case, not a nonexistent teammate")
	if not await reclaim_evacuation_case(): return
	var route=c.five_day.evacuation.route
	# The first acquisition has a real .95-second reach window. Diagnose a
	# settled carry after that window, rather than accepting its protection.
	await step(70)
	for frame in 120:
		if not route.case_contact.is_empty() and Time.get_ticks_msec()-int(route.case_contact.ticks)<100: break
		await process_frame
	if not check(route.carrying(c.public,1) and route.live_player(p,true) and not route.case_contact.is_empty() and route.cargo_acquire<=.25,"settled original carry has live final-Skin contact after acquisition window"): return
	# Stall just before real physics dispatch. An idle-frame stall can be
	# followed by skeleton_updated in that same idle frame before physics.
	await physics_frame
	var before={"wall":Time.get_ticks_msec(),"physics":Engine.get_physics_frames(),"process":Engine.get_process_frames(),"position":p.position,"contact":route.case_contact.duplicate(true),"cargo":route.state().cargo.duplicate(true)}
	OS.delay_msec(400)
	var after={"wall":Time.get_ticks_msec(),"physics":Engine.get_physics_frames(),"process":Engine.get_process_frames(),"position":p.position,"live":route.live_player(p,true)}
	print("ISOLATED_RENDER_HITCH ",{"before":before,"after":after})
	if not check(after.physics==before.physics and after.process==before.process and after.position==before.position and after.live,"intentional renderer hitch advances no physics, pose or live-player guard"): return
	await step(8)
	print("ISOLATED_RENDER_HITCH_RESULT ",route.state().cargo)
	if not check(route.carrying(c.public,1),"original toolbox custody survives a renderer hitch without input or physics release"): return
	# Consecutive late frames. Delay after the real capture: the next native
	# physics burst can receive a new binding already older than 250 ms.
	var hands=route.hand_rigs[p.peer_id]
	var late=[]
	var block=func():
		if late.size()>=4 or route.case_contact.is_empty(): return
		var stamp=int(route.case_contact.ticks)
		if not late.is_empty() and late.back()==stamp: return
		late.append(stamp)
		OS.delay_msec(320)
	hands.rig.skeleton_updated.connect(block)
	for frame in 12:
		await process_frame
		if not route.carrying(c.public,p.peer_id) or late.size()>=4: break
	hands.rig.skeleton_updated.disconnect(block)
	await step(8)
	if not check(late.size()==4 and route.carrying(c.public,p.peer_id),"four consecutive late frames with actual Skin updates retain original case"): return
	if f.done.has("batch") and not f.done.has("route"):
		check(desk.recover_case().is_empty() and c.handbook.destination()!="five_evac_cargo","retrieval restores the actual station objective")
	await missing_skin_release_regression()

# Deliberately suppresses only the original modifier's real capture signal.
# Never edits snapshot/contact/usable/busy/cargo/player/model success fields.
func hitch_stock_snapshot() -> Dictionary:
	var world=c.model.data.get("five_day",{}).get("world",{})
	return {"inventory_counts":p.inventory.counts.duplicate(true),"supplies":c.model.data.get("supplies",{}).duplicate(true),"reserve_goods":world.get("reserve",{}).get("goods",{}).duplicate(true),"reserve_gear":world.get("reserve",{}).get("gear",{}).duplicate(true),"five_day_items":c.model.data.get("five_day",{}).get("items",{}).duplicate(true),"well_tools":world.get("well_tools",{}).duplicate(true)}

func hitch_actual_holder(route) -> Dictionary:
	return {"same_local_player":game.local_player==p,"peer":p.peer_id,"token":str(c.member_tokens.get(p.peer_id,"")),"live":route.live_player(p,true),"position":str(p.global_position),"health":p.health,"downed":p.downed,"hidden":p.hidden,"captured":p.captured,"traversing":p.traversing,"death_until":p.death_until,"inventory_busy":p.inventory.busy(p),"bag_open":p.inventory.bag_open,"inventory_serial":p.inventory.serial,"inventory_action":p.inventory.action,"inventory_action_until":p.inventory.action_until,"game_elapsed":float(game.state.get("elapsed",0)),"monitor":p.monitor,"hold":p.hold_progress}

func hitch_ground_observation(route,case_instance: int) -> Dictionary:
	var cargo=route.state().get("cargo",{}).duplicate(true)
	var bounds: AABB=route.case.get_meta("box_bounds")
	var box=route.case.global_transform*bounds
	var center=box.get_center()
	var query=PhysicsRayQueryParameters3D.create(center+Vector3.UP*.08,center-Vector3.UP*3,9)
	query.exclude=[p.get_rid(),route.case_body.get_rid()]
	var floor_hit=p.get_world_3d().direct_space_state.intersect_ray(query)
	var floor_ok=not floor_hit.is_empty() and floor_hit.normal.dot(Vector3.UP)>.7 and absf(box.position.y-floor_hit.position.y-.005)<.03
	var reachable=c.Reach.accessible(p,c.targets.five_evac_cargo,2.0)
	return {"cargo":cargo,"same_case_instance":is_instance_valid(route.case) and route.case.get_instance_id()==case_instance,"case_instance":route.case.get_instance_id(),"source":str(route.state().get("source","")),"case_bottom_world":box.position.y,"floor_hit_world":str(floor_hit.get("position",Vector3.INF)),"floor_body":str(floor_hit.collider.get_path()) if not floor_hit.is_empty() else "","original_floor_projection":floor_ok,"actual_reach_2m":reachable,"case_body_layer":route.case_body.collision_layer,"cargo_area_layer":c.targets.five_evac_cargo.collision_layer,"holder":hitch_actual_holder(route),"stock":hitch_stock_snapshot()}

func missing_skin_release_regression() -> bool:
	var route=c.five_day.evacuation.route; var id=p.peer_id; var token=str(c.member_tokens.get(id,""))
	var hands=route.hand_rigs.get(id)
	if not check(native_route_scheduler and Engine.physics_ticks_per_second==60 and Engine.time_scale==1.0 and game.is_physics_processing() and c.is_processing(),"missing-Skin diagnostic uses actual native60Hz/time_scale1 scheduler"): return false
	if not check(game.local_player==p and id==game.multiplayer.get_unique_id() and token.length()==64 and is_instance_valid(route.case) and is_instance_valid(hands) and hands.usable() and route.carrying(c.public,id) and route.live_player(p,true),"missing-Skin diagnostic begins with real original player/rig/held case"): return false
	var rig=hands.rig; var callback=Callable(hands,"capture"); var case_instance=route.case.get_instance_id()
	if not check(is_instance_valid(rig) and rig.skeleton_updated.is_connected(callback),"original final-Skin capture callback is genuinely connected before isolated withdrawal"): return false
	for frame in 120:
		if not route.case_contact.is_empty() and Time.get_ticks_msec()-int(route.case_contact.ticks)<100 and hands.fresh(): break
		await process_frame
	var stock=hitch_stock_snapshot(); var pose=p.global_position
	var initial_contact=route.case_contact.duplicate(true); var initial_snapshot=hands.snapshot.duplicate(true)
	if not check(not initial_contact.is_empty() and initial_contact.peer==id and hands.fresh() and route.cargo_acquire>0 and route.cargo_acquire<=.25,"real settled hand receipt and existing short carry window precede callback withdrawal"): return false
	var before={"wall":Time.get_ticks_msec(),"physics":Engine.get_physics_frames(),"model":float(c.model.data.total_time),"contact":initial_contact,"snapshot_ticks":initial_snapshot.get("ticks",-1),"cargo_acquire":route.cargo_acquire,"holder":hitch_actual_holder(route),"stock":stock,"case_instance":case_instance}
	# This is an explicitly isolated loss of readback. Skeleton animation,
	# modifiers, Game physics, original carry and all live guards keep running.
	# All controlled exits below reconnect this exact original callable first.
	rig.skeleton_updated.disconnect(callback)
	var observations=[]; var last_contact_ticks=int(initial_contact.ticks)
	var first_stale={}; var valid_holder=true; var same_receiver=true; var unrefreshed=true
	var deadline=Time.get_ticks_msec()+10000
	while route.state().cargo.mode=="held" and Time.get_ticks_msec()<deadline:
		if not is_instance_valid(hands) or not is_instance_valid(rig) or not is_instance_valid(route.case):
			same_receiver=false; break
		var contact=route.case_contact
		var age=Time.get_ticks_msec()-last_contact_ticks
		valid_holder=valid_holder and route.live_player(p,true) and game.local_player==p and p.peer_id==id and c.member_tokens.get(id,"")==token and p.global_position.distance_to(pose)<.025
		same_receiver=same_receiver and route.hand_rigs.get(id)==hands and hands.rig==rig and route.case.get_instance_id()==case_instance and not rig.skeleton_updated.is_connected(callback)
		unrefreshed=unrefreshed and int(hands.snapshot.get("ticks",-2))==int(initial_snapshot.get("ticks",-1)) and not contact.is_empty() and int(contact.get("ticks",-1))==last_contact_ticks
		var row={"wall":Time.get_ticks_msec(),"physics":Engine.get_physics_frames(),"model":float(c.model.data.total_time),"wall_contact_age":age,"cargo_acquire":route.cargo_acquire,"cargo_mode":str(route.state().cargo.mode),"holder_live":route.live_player(p,true),"capture_connected":rig.skeleton_updated.is_connected(callback)}
		if age>=250 and first_stale.is_empty(): first_stale=row.duplicate(true)
		observations.append(row)
		if observations.size()>96: observations.pop_front()
		await step()
	var release={"wall":Time.get_ticks_msec(),"physics":Engine.get_physics_frames(),"model":float(c.model.data.total_time),"wall_contact_age":Time.get_ticks_msec()-last_contact_ticks,"cargo_acquire":route.cargo_acquire,"cargo":route.state().cargo.duplicate(true),"holder":hitch_actual_holder(route)}
	valid_holder=valid_holder and release.holder.live and game.local_player==p and c.member_tokens.get(id,"")==token
	if is_instance_valid(rig) and is_instance_valid(hands) and not rig.skeleton_updated.is_connected(callback): rig.skeleton_updated.connect(callback)
	var restored=is_instance_valid(rig) and is_instance_valid(hands) and rig.skeleton_updated.is_connected(callback)
	var released=release.cargo.mode=="ground" and str(release.cargo.holder).is_empty()
	var timed=release.wall_contact_age>=250 and float(release.cargo_acquire)<=.000001 and float(release.model)-float(before.model)>=.25-2*DT and not first_stale.is_empty() and float(release.model)-float(first_stale.model)>=.25-2*DT
	# Wait only for ordinary presentation to catch up to the already grounded
	# host state. The original body and area must become available naturally.
	await step(3); await process_frame
	var ground=hitch_ground_observation(route,case_instance)
	var evidence={"scope":"Isolated real capture-signal withdrawal and real native ticks; not a natural renderer failure or full-story/network acceptance","before":before,"observations":observations,"first_stale":first_stale,"release":release,"capture_restored":restored,"original_holder_valid_throughout":valid_holder,"same_original_receiver":same_receiver,"no_new_skin_receipt":unrefreshed,"ground":ground}
	var ok=check(restored and released and timed and valid_holder and same_receiver and unrefreshed,"sustained absence of actual Skin readback exhausts wall250ms plus existing .25-model-second carry window and normally grounds original case")
	ok=check(ground.same_case_instance and ground.source=="well_tools" and ground.original_floor_projection and ground.actual_reach_2m and ground.case_body_layer==1 and ground.cargo_area_layer==4 and ground.stock==stock,"released original box lands on real reachable standing surface, retains collision/area and consumes no inventory") and ok
	if not ok:
		store_hitch_release_evidence(evidence); return false
	# Reacquire the SAME actual grounded box using the existing ordinary E ray
	# route. No contact, carry mode, position or stock is written by the fixture.
	if not await reclaim_evacuation_case():
		store_hitch_release_evidence(evidence); return false
	await step(70)
	for frame in 120:
		if not route.case_contact.is_empty() and Time.get_ticks_msec()-int(route.case_contact.ticks)<100 and hands.fresh(): break
		await process_frame
	if not check(route.case.get_instance_id()==case_instance and route.carrying(c.public,id) and route.live_player(p,true) and hands.fresh() and route.cargo_acquire>0 and hitch_stock_snapshot()==stock,"ordinary E restores the same original box with a fresh hand receipt"):
		store_hitch_release_evidence(evidence); return false
	# Changing slots packs the box, it is not a drop. The holder must still
	# explicitly use J to release it, even while an original is in hand.
	if not await take_out_owned("blueprint"):
		store_hitch_release_evidence(evidence); return false
	await step(35)
	var packed=route.state().cargo
	ok=check(p.inventory.equipped=="blueprint" and route.carrying(c.public,id) and not route.case.visible and packed.holder==token and route.case.get_instance_id()==case_instance and hitch_stock_snapshot()==stock,"equipping the original drawing keeps the same conserved box packed") and ok
	key(KEY_J); key(KEY_J,false); await step(6)
	var dropped=route.state().cargo
	ok=check(dropped.mode=="ground" and str(dropped.holder).is_empty() and route.case.visible and route.case.get_instance_id()==case_instance and hitch_stock_snapshot()==stock,"explicit J still puts down the same toolbox and supplies") and ok
	if ok: ok=await reclaim_evacuation_case()
	evidence["final"]={"holder":hitch_actual_holder(route),"cargo":route.state().cargo.duplicate(true),"capture_connected":rig.skeleton_updated.is_connected(callback),"stock":hitch_stock_snapshot()}
	store_hitch_release_evidence(evidence)
	return ok

func store_hitch_release_evidence(evidence: Dictionary):
	var result_path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if not result_path.is_empty(): FileAccess.open(result_path.get_basename()+"-missing-skin-release-state.json",FileAccess.WRITE).store_string(JSON.stringify(evidence,"\t"))
	print("ISOLATED_MISSING_SKIN_RELEASE ",evidence)

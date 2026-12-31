extends "res://dev/qa_registry_entry.gd"
## Measure real presentations, not engine delta (clamped on long frames).
## Exercise the authored map changes with isolated stage fixtures, not a
## five-day playthrough. Do not read back any frames during a timing run.
var phase="boot"
var last_us=0
var scene_us=-1
var samples=[]
var closing=false
var stock: WeakRef
var captures="--captures" in OS.get_cmdline_user_args()
var prepared="--prepared" in OS.get_cmdline_user_args()
const SAVE="user://campaign-five-day-v2-dev.json"
const SEED=909147

# Keep the click policy but never capture or query the user's desktop.
class WalkPointer extends MenuPointer:
	func refresh(): pass

func sample():
	var now=Time.get_ticks_usec()
	if last_us>0:
		var owner=current_scene if phase=="boot" else game.campaign_loading
		if (scene_us==0 and game.phase=="playing" and not owner.visible and not root.disable_3d
				and is_instance_valid(game.local_player) and game.local_player.camera.current):
			scene_us=now
		var label=owner.caption.text if is_instance_valid(owner) and owner.get("caption") else ""
		var percent=owner.progress.value if is_instance_valid(owner) and owner.get("progress") else 0.
		samples.append([phase,now-last_us,label,percent])
	last_us=now

func report():
	RenderingServer.frame_post_draw.disconnect(sample)
	var frames=FileAccess.open(dir.path_join("loading.tsv"),FileAccess.WRITE)
	frames.store_line("stage\tus\tcaption\tprogress")
	var groups={}
	for row in samples:
		frames.store_line("%s\t%d\t%s\t%.2f"%row)
		if not groups.has(row[0]): groups[row[0]]=[]
		groups[row[0]].append(row[1])
	frames.close()
	for key in groups:
		var spans=groups[key]
		spans.sort()
		print("LOAD_METRICS ",key," frames=",spans.size()," ms=",snappedf(spans.reduce(func(a,b): return a+b,0)/1000.,.1)," p95=",spans[floori(.95*(spans.size()-1))]/1000.," max=",spans.back()/1000.," over100=",spans.filter(func(v):return v>100000).size())

func run():
	if dir.is_empty() or DisplayServer.get_name()=="headless" or "--development" not in OS.get_cmdline_user_args() or FileAccess.file_exists(SAVE):
		quit(2); return
	var saved=""
	for from in ["home","intake","safe_night","morning","facility"]:
		if "--from-"+from in OS.get_cmdline_user_args(): saved=from
	if not saved.is_empty():
		var model=load("res://scripts/campaign/campaign_state.gd").new()
		model.begin_five_day(SEED)
		if saved=="home": model.data.flags.home_lights={"home_light_living":true}
		else: model.transition(saved)
		if not model.save_game(SAVE): quit(2); return
	root.unfocusable=true
	last_us=Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(sample)
	var boot=load("res://scenes/startup.tscn").instantiate()
	root.add_child(boot); current_scene=boot
	boot.progress.value_changed.connect(measure)
	if captures: await capture_preload(boot,"startup")
	game=await boot.completed
	check(backwards.is_empty() and last_value==100.,"boot completes monotonically")
	last_value=-1.
	var loader=game.campaign_loading
	loader.progress.value_changed.connect(measure)
	game.pointer=WalkPointer.new(); game.pointer.game=game; game.pointer.focused=true
	await process_frame
	if saved.is_empty():
		phase="home"
		if check(press(game.menu_stage.buttons.new),"start at the real desk"):
			await route(loader)
	else:
		phase="continue_"+saved
		await resume_route(loader,saved)
		if saved=="home" and "--repeat-home" in OS.get_cmdline_user_args() and failures.is_empty():
			var lighting=game.campaign.home_lighting
			var local_hit=lighting.reuse_source=="disk" and loader.room_archive.started_with_pso and lighting.warmup_draws in [2,4,6] and lighting.warmup_draws>=lighting.required_views and lighting.warmup_draws+lighting.reused_views==8
			check(local_hit or (lighting.warmup_draws==8 and lighting.reused_views==0),"first entry presents every light state unless validated against the local cache")
			phase="repeat_home"; last_value=-1.
			game.return_menu()
			await process_frame
			await resume_route(loader,saved)
			lighting=game.campaign.home_lighting
			check(lighting.warmup_draws+lighting.reused_views==8 and lighting.warmed_map_id==lighting.map_id and not lighting.entry_pending,"second home has a complete warmup before control")
			if lighting.reused_views:
				check(not loader.startup_package_path.is_empty() and loader.background_pipelines() and lighting.warmup_draws in [2,4,6] and lighting.warmup_draws>=lighting.required_views,"reuse still draws both entrance states and the required room pairs")
			print("LOAD_METRICS repeat_home drawn=",lighting.warmup_draws," reused=",lighting.reused_views)
	report()
	# SERVICE owns the shared checkpoint props. A solo apartment no longer
	# builds these; check their lifetime on the real facility/metro route.
	if saved in ["","facility"]:
		var checkpoint=game.world.checkpoint
		if check(game.facility_ready and checkpoint and is_instance_valid(checkpoint.stock) and checkpoint.stock.get_parent()==game.world,"checkpoint cast belongs to the live facility"):
			stock=weakref(checkpoint.stock)
	closing=true
	game.request_quit()

func _finalize():
	if not closing: return
	if stock: check(stock.get_ref()==null,"checkpoint cast released with the world")
	print("TRAVEL_RESULT ",JSON.stringify(failures))

func verify_fittings(loader,map: Node3D):
	var index=loader.resources.get(loader.startup_package_path)
	if not index or index.fitting_patterns.is_empty():
		check(not prepared and loader.fitting_patterns.has("elapsed_us"),"source or legacy route completed the CPU job")
		return
	if prepared:
		check(not map.get_meta("startup_targets",[]).is_empty() and map.has_meta("startup_children"),"street has the offline interaction index")
		var visual=map.get_node("Buildings/A02")
		check(not visual.get_meta("startup_bulbs",[]).is_empty() and not visual.get_meta("startup_panels",[]).is_empty(),"fixtures have baked paths")
		check(map.has_meta("startup_city_paths") and map.get_meta("startup_city_paths",[]).size()==map.get_meta("native_city_rows",[]).size(),"distance tiers restored from the street")
		var walls=map.get_meta("walkup_facades",{}).values()
		var fitted=0
		var isolated=true
		for node in map.get_node("Backdrop/ContinuousNeighborhood").get_children():
			if not node is MultiMeshInstance3D or not node.material_override or not walls.has(node.material_override): continue
			fitted+=1
			if node.material_override==node.multimesh.mesh.surface_get_material(0): isolated=false
		check(isolated and fitted>0 and fitted==map.get_meta("startup_walkup_count",0),"prebuilt facade cells use map-local window and weather controls")
		var restored=loader.solid_count>0 and loader.staged_solids.is_empty()
		for path in map.get_meta("startup_solids",[]):
			var body=map.get_node_or_null(path)
			if body is StaticBody3D and body.disable_mode!=CollisionObject3D.DISABLE_MODE_REMOVE: restored=false
		check(restored,"static colliders registered under cover and normal pause semantics restored")
	var patterns=index.fitting_patterns
	check(not index.parent_slots.is_empty() and loader.incremental_scene.native_scenes>=index.parent_slots.size(),"native street replay completed")
	check(loader.pattern_task<0 and is_same(patterns,loader.fitting_patterns),"prepared street uses the index without a pattern worker")
	var block=map.get_node("Buildings/NPCResidence")
	for i in 7:
		var floor_node=block.get_node("Floor"+str(i+1))
		check(floor_node.has_node("Porcelain") and floor_node.has_node("LandingInlay"),"fixed trim on floor "+str(i+1))
	var dies=patterns.get("door_dies",{})
	check(block.get_node("Floor1/Unit101/DoorFrame/Door/Fittings").mesh==dies.get("hardware"),"hinged door uses prepared hardware")
	var props=index.entry_props
	var meals=load("res://scripts/campaign/counter_meals.gd")
	var ground=load("res://scripts/campaign/duty_vehicle.gd")
	var air=load("res://scripts/campaign/airlift_rig.gd")
	if check(props.has_all(["motors","rotor","dishes","bites","pizza"]),"street entry props"):
		check(ground.drive_loop(true)==props.motors[true] and ground.drive_loop(false)==props.motors[false] and air.engine()==props.rotor,"reuse three baked motor loops")
		for key in meals.MENU:
			check(meals.portion(key,false)==props.dishes[key] and meals.portion(key,true)==props.bites[key],"reuse both meshes: "+key)
		for after in [false,true]:
			check(meals.portion("pizza",after) in props.pizza.values(),"reuse baked pizza portion")
	if prepared and check(props.has("kit"),"street includes the starter kit"):
		var kit=props.kit
		var items=game.local_player.equipment.items
		check(items.badge.get_node("Casting").mesh==kit.badge and items.terminal.get_node("Casting").mesh==kit.terminal,"player reuses the two issued castings")
		check(items.terminal.get_node("Standby").mesh==kit.standby and kit.standby.material.albedo_texture.get_width()>0,"terminal retains its standby display")
		check(items.powerbank.get_node("Aluminium").mesh==kit.bank,"player reuses the bank mesh")
		check(load("res://scripts/campaign/beam_optics.gd").reflector()==kit.beam and kit.beam.get_size()==Vector2(192,192),"player reuses the full reflector")
		check(loader.prepared_player_detail==null,"handoff releases the probe outfit")
	var matches=[["Buildings/HouseA/ReadingRoom",patterns.linen],["Buildings/NPCResidence/Floor1/Unit101/Living",patterns.flats[101].living],["Dispatch",patterns.counters.B07.faces]]
	if patterns.counters.B07.has("depot"):
		matches.append(["Buildings/B07/Depot/Storefront",patterns.counters.B07.depot.front])
		matches.append(["Buildings/B07/Depot/Shelving",patterns.counters.B07.depot.room])
	for row in matches:
		var part=map.get_node_or_null(row[0])
		if not check(part is MeshInstance3D and part.mesh==row[1].mesh,"reuse baked mesh: "+row[0]): continue
		check(part.get_active_material(0)!=part.mesh.surface_get_material(0),"sampler edits stay local: "+row[0])

func no_street(loader) -> bool:
	var map_free=not is_instance_valid(loader.prepared_map) or loader.prepared_path==loader.SCENES[1]
	return (map_free and not loader.resources.has(loader.PACKAGE) and loader.source_pass==null
		and not loader.pending_requests.has(loader.PACKAGE) and loader.startup_package_path.is_empty()
		and not loader.pending_requests.keys().any(func(path): return "/page_" in path))

func resume_route(loader,saved: String):
	var place=saved if saved in ["home","facility"] else "intake"
	var deadline=Time.get_ticks_msec()+(240000 if saved=="home" else 120000)
	while not game.menu_stage.room_interactive() and Time.get_ticks_msec()<deadline: await process_frame
	if saved!="home": check(no_street(loader),"no speculative street assembly for "+saved)
	if not check(press(game.menu_stage.buttons.new),"open the saved investigation from Start"): return
	while (game.menu_stage.transition_busy or loader.foreground_claimed) and Time.get_ticks_msec()<deadline: await process_frame
	# Services can still be compiling while the validated tray is visible.
	var indoor_only=true
	if saved!="home":
		check(loader.desk_stage==saved and (not loader.preloading or not is_instance_valid(game.campaign))
			and no_street(loader),"no street warmup while choosing an indoor slot")
	if not check(game.hud.modal==game.hud.CAMPAIGN_OVERWRITE,"a single save still offers a choice"): return
	var tray=game.hud.modal_controls
	if not check(tray.index==0 and tray.overwrite.visible and tray.take.text.begins_with("读取"),"read or replace the saved book"): return
	# Arm the draw observer only for this confirmation, including repeat entries.
	scene_us=0
	var clicked=Time.get_ticks_usec()
	if not check(press(tray.take),"read the selected book"): return
	var seen=false
	while game.phase!="playing" or loader.busy or game.pointer.blocked():
		if Time.get_ticks_msec()>deadline: check(false,"continue timeout"); return
		await process_frame
		if saved!="home": indoor_only=indoor_only and no_street(loader)
		if loader.visible and not seen:
			seen=true
			check(loader.plate.destination==place and loader.plate.cancel_button.is_visible_in_tree(),"actual destination and return action")
			if captures: await shot(phase)
	if not backwards.is_empty(): print("LOAD_BACKWARDS ",backwards.slice(0,5))
	check(seen and backwards.is_empty() and last_value==100. and not game.ui_block and not loader.visible,"continue covered until ready")
	var c=game.campaign
	if not check(is_instance_valid(c),"chapter installed before handoff"): return
	print("LOAD_METRICS ",place,"_click_to_control ms=",(Time.get_ticks_usec()-clicked)/1000.)
	if scene_us==0: await RenderingServer.frame_post_draw
	if check(scene_us>=clicked,"fully revealed player view"):
		print("LOAD_METRICS ",place,"_confirm_to_scene ms=",(scene_us-clicked)/1000.)
	check(c.model.data.stage==saved and c.model.data.seed==SEED,"same saved stage and seed")
	if saved=="home":
		if not check(c.active and c.map_kind=="home" and is_instance_valid(c.map),"resume the residential map"): return
		var fixtures=c.home_lighting.fixtures
		check(fixtures.size()==15 and fixtures.home_light_living.on and not fixtures.home_light_kitchen.on,"saved lighting replaces the warmup state")
		check(loader.pattern_task<0 and loader.fitting_patterns.flats.size()==6 and loader.fitting_patterns.counters.size()==8,"one complete set of fitting patterns")
		var flat=c.map.get_node("Buildings/NPCResidence/Floor1/Unit101")
		check(flat.has_node("Living") and flat.has_node("ReadingLamp") and c.map.has_node("Dispatch/Counter/WeighPlaten"),"home and shop fittings mounted on resume")
		verify_fittings(loader,c.map)
		# A shorter curtain is not useful if the first live frames inherit
		# the compiler stall. Keep this separate from click-to-control.
		phase="repeat_living_room" if phase=="repeat_home" else "resumed_living_room"
		var before=pipelines()
		for i in 90: await RenderingServer.frame_post_draw
		var delta=pipelines()
		for key in delta: delta[key]-=before[key]
		print("LOAD_METRICS resumed_pipelines ",JSON.stringify(delta))
		verify_residential_boundary(loader)
		return
	check(indoor_only and no_street(loader) and not loader.resources.keys().any(func(path): return "/page_" in path),"no residential pages requested")
	check(loader.resources.has(loader.Runtime.GALLERY) and not ResourceLoader.has_cached(loader.Runtime.SHOWROOM),"indoor handset keeps the gallery without the physical showroom")
	if place=="intake":
		check(loader.resources.has_all(loader.Runtime.HANDSET_PAGES)
			and not loader.Runtime.STREET_ONLY.any(func(path): return loader.resources.has(path)),"reception skips residential fittings")
		check(c.map_kind=="intake" and c.active and c.ui.visible and c.safe07.enabled(),"continue at reception")
		verify_reception_light(c)
		if prepared: check(c.handbook.phone.camera_app.thermal_scene.prepared,"reception sensor ready")
		# Leave a committed transfer before its deferred draw. The old
		# completion must not reveal gameplay over the restored menu.
		c.model.transition("facility")
		c.public=c.model.public_view()
		c.enter_facility()
		var ticket=loader.generation
		check(loader.busy and loader.visible,"transfer holds the input lock")
		phase="return_to_menu"
		game.return_menu()
		for i in 5: await RenderingServer.frame_post_draw
		check(loader.generation!=ticket and game.phase=="menu" and not loader.visible and not loader.busy and not game.ui_block and not game.pointer.engaged,"cancelled reveal cannot capture the desk")
	else:
		check(game.nav_ready and not c.active and is_instance_valid(c.facility_story) and game.world.visible,"continue at facility")
		check(loader.facility_runtime_only and not loader.resources.has("res://scripts/campaign/neighborhood_preparation.gd"),"skip street builders on a direct shift")
		phase="resumed_facility"
		var player=game.local_player
		var ground=Vector2(player.position.x,player.position.z)
		click(root.get_visible_rect().get_center())
		check(game.pointer.gameplay(),"first click arms facility controls")
		var walked=0.
		for action in ["forward","back","right"]:
			Input.action_press(action)
			for i in 16:
				await physics_frame
				walked=Vector2(player.position.x,player.position.z).distance_to(ground)
				if walked>.08: break
			Input.action_release(action)
			if walked>.08: break
		check(walked>.05,"facility accepts movement")
		print("LOAD_METRICS facility_click_to_move ms=",(Time.get_ticks_usec()-clicked)/1000.," walk_m=",walked)
		for i in 90: await RenderingServer.frame_post_draw
		check(c._five_day==null and c._home_lighting==null,"direct shift never constructs the residential world")
		phase="facility_handset"
		c.handbook.open()
		await RenderingServer.frame_post_draw
		check(c.panel.visible and c.modal_key=="handbook" and not c.handbook.phone.time_text().is_empty(),"shift handset and clock ready")
		c.close_panel()
		await RenderingServer.frame_post_draw
		c.remember_member(1,false)
		check(c._five_day==null and c._home_lighting==null,"shift handset and player snapshot stay independent of the residential world")
		# The lighter set of scripts must never stand in for a full street
		# when the player chooses a blank volume in the same process.
		phase="another_volume"
		game.return_menu()
		await process_frame
		var other="user://qa-blank-volume.json"
		loader.select_save_path(other)
		loader.startup()
		var until=Time.get_ticks_msec()+90000
		while loader.preloading and (loader.facility_runtime_only or not loader.runtime_ready) and Time.get_ticks_msec()<until:
			await process_frame
		check(loader.runtime_ready and not loader.facility_runtime_only and loader.resources.has("res://scripts/campaign/neighborhood_preparation.gd"),"blank volume adds the street scripts")
		loader.cancel()
		await loader.drain_requests()
		check(not FileAccess.file_exists(other) and not c.active and not game.ui_block,"the new volume was only staged")

func verify_reception_light(c):
	var env=c.environment
	check(env==game.local_player.camera.environment and env.background_mode==Environment.BG_COLOR
		and env.ambient_light_source==Environment.AMBIENT_SOURCE_COLOR and env.fog_enabled
		and env.reflected_light_source==Environment.REFLECTION_SOURCE_SKY and env.sky
		and env.sky.sky_material is ShaderMaterial and env.sky.sky_material.shader
		and env.sky.sky_material.shader.resource_path=="res://shaders/service_reflection.gdshader"
		and not env.get_meta("district_lighting",false),"reception reflects its own ceiling, not the outdoor clock")

func verify_residential_boundary(loader):
	if not ResourceLoader.exists(loader.FLOOR): return
	var floor=game.world.staged_floor
	check(game.has_floor_registry() and not game.facility_ready and is_instance_valid(floor) and floor.binding==floor.Binding.LOCKERS,"no hidden facility construction during play")

func route(loader):
	var c=game.campaign
	var deadline=Time.get_ticks_msec()+240000
	var snapped=false
	while game.phase!="playing" or loader.busy or loader.preloading:
		await process_frame
		if captures and not snapped and loader.visible and loader.progress.value>=46:
			snapped=true; await shot("street")
		if Time.get_ticks_msec()>deadline:
			check(false,"home timeout"); return
	await RenderingServer.frame_post_draw
	if not check(backwards.is_empty() and last_value==100. and c.map_kind=="home" and c.active and not game.ui_block,"occupied home after continuous loading"): return
	if prepared: check(not loader.startup_package_path.is_empty() and c.handbook.phone.camera_app.thermal_scene.prepared,"use baked street and camera")
	verify_fittings(loader,c.map)
	phase="living_room"
	for i in 90: await RenderingServer.frame_post_draw
	verify_residential_boundary(loader)
	phase="intake"
	var cuts=preload("res://scripts/campaign/vent_geometry_cut.gd")
	var misses=cuts.cache_misses
	var old=weakref(c.map)
	var index=loader.resources.get(loader.startup_package_path)
	var old_heat=weakref(c.handbook.phone.camera_app.sensors[true].view) if prepared else null
	var at=Time.get_ticks_usec()
	c.model.transition("intake")
	c.five_day.commit()
	print("TRAVEL_COMMIT ",phase," ms=",(Time.get_ticks_usec()-at)/1000.)
	await settle(loader)
	if not check(not old.get_ref() and c.map_kind=="intake" and c.safe07.enabled() and c.targets.has("register") and not game.ui_block,"reception reachable after train handoff"): return
	verify_reception_light(c)
	check(game.facility_ready and not is_instance_valid(game.world.staged_floor),"the transfer completes facility binding before input")
	if prepared:
		check(c.handbook.phone.camera_app.source_roots[0]==c.map,"reception camera rebound to the new map")
		check(cuts.cache_misses==misses and game.world.dressing.lockers.size()==5,"five floor lockers use prepared geometry")
	c.update_stage()
	check(not loader.busy and not loader.visible,"ordinary updates on the same map have no curtain")
	phase="reception"
	for i in 90: await RenderingServer.frame_post_draw
	if prepared:
		check(old_heat.get_ref()==null and c.handbook.phone.camera_app.thermal_scene.prepared,"initial thermal world retired; intake lens remains prepared")
		check(index and not index.pages.is_empty() and loader.resources.get(loader.startup_package_path)==index,"keep the validated page index")
		if index:
			var resident=0
			for path in index.pages:
				if loader.resources.has(path): resident+=1
			check(resident==0,"intake no longer pins the old street's packed scenes")
	if captures: await shot("reception")
	# A host can move the party on before a dormitory door has settled.
	var pivot=c.door_pivot(c.safe07.DOORS[0])
	if not check(is_instance_valid(pivot),"dormitory door found"): return
	load("res://scripts/campaign/door_separation.gd").advance(c,pivot,pivot.rotation.y+.4,.02)
	check(game.local_player in pivot.get_meta("door_separation").passengers,"door is moving across the handoff")
	phase="facility"
	old=weakref(c.map)
	at=Time.get_ticks_usec()
	c.model.transition("facility")
	c.public=c.model.public_view()
	c.enter_facility()
	print("TRAVEL_COMMIT ",phase," ms=",(Time.get_ticks_usec()-at)/1000.)
	await settle(loader)
	check(not old.get_ref() and not c.active and is_instance_valid(c.facility_story) and game.nav_ready and not game.ui_block and game.world.visible,"facility ready with its navigation")
	check(null not in game.local_player.get_collision_exceptions(),"no collision exceptions for retired bodies")
	if captures: await shot("landing")
	if "--grid" in OS.get_cmdline_user_args():
		verify_grid()
		await RenderingServer.frame_post_draw
	phase="metro"
	at=Time.get_ticks_usec()
	game.subway.begin()
	print("TRAVEL_COMMIT ",phase," ms=",(Time.get_ticks_usec()-at)/1000.)
	await settle(loader)
	check(game.subway.active() and game.subway.enabled and game.nav_subway_enabled and not game.ui_block,"arrival at the platform")
	if "--grid" in OS.get_cmdline_user_args():
		verify_grid()
		await RenderingServer.frame_post_draw

func settle(loader):
	var deadline=Time.get_ticks_msec()+30000
	var presented=false
	for i in 1800:
		await RenderingServer.frame_post_draw
		if loader.visible and not presented:
			presented=true
			check(loader.plate.destination==phase and loader.busy and game.ui_block and not loader.plate.cancel_button.is_visible_in_tree(),"covered transfer to "+phase)
			var esc=InputEventKey.new(); esc.keycode=KEY_ESCAPE; esc.pressed=true
			root.push_input(esc,true)
			esc.pressed=false; root.push_input(esc,true)
			check(loader.visible and game.phase=="playing","no rollback of a committed transfer")
			if captures: await shot(phase)
		if not loader.busy and (phase=="intake" or game.nav_ready) and i>=2: break
		if Time.get_ticks_msec()>deadline: break
	print("TRAVEL_SHEET ",phase," visible=",presented)
	check(presented and not loader.busy and not loader.visible and not loader.plate.artwork.is_processing() and not loader.plate.glass.is_processing_input(),"retire the "+phase+" sheet and its input")

func verify_grid():
	# Rebuild and compare every cell in the same physics snapshot. Use
	# point queries against the floor plan, independent of the rasterizer.
	phase="grid_"+phase
	game._build_navigation()
	var grid=game.nav
	var shape=BoxShape3D.new(); shape.size=Vector3(.44,1.,.44)
	var query=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=1
	var space=game.get_world_3d().direct_space_state
	var mismatch=0
	for x in range(grid.region.position.x,grid.region.end.x):
		for z in range(grid.region.position.y,grid.region.end.y):
			var at=Vector3(x*.5,.85,z*.5)
			var valid=game._inside_floor(Vector2(at.x,at.z))
			if valid:
				query.transform=Transform3D(Basis.IDENTITY,at)
				valid=space.intersect_shape(query,1).is_empty()
			if valid==grid.is_point_solid(Vector2i(x,z)):
				if mismatch<4: print("GRID_MISMATCH ",phase," at=",at," walkable=",valid)
				mismatch+=1
	check(not game._inside_floor(Vector2(-33,-59)) and grid.is_point_solid(Vector2i(-66,-118)),"no phantom floor outside the west corridors")
	check(mismatch==0,"%s: %d cells, %d mismatches"%[phase,grid.region.get_area(),mismatch])

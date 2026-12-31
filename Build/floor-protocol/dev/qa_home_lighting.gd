extends SceneTree
var game
var c
var p
var view
var checks=0
var failures=[]
var shots={}
var rendering={}
var output="res://qa/home-lighting"
func _initialize(): call_deferred("run")
func draw():
	if DisplayServer.get_name()!="headless": RenderingServer.force_draw(false)
func check(ok: bool,title: String):
	checks+=1; print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
func frames(count=3):
	for i in count: await physics_frame
func rendering_checks(_lighting): pass
func aim_panel(panel: Area3D) -> bool:
	var home=c.map.get_node("Buildings/HouseA"); var at=home.to_local(panel.global_position)
	var floor_y=.57 if at.y<3.5 else 3.87
	for offset in [Vector3(0,0,-.65),Vector3(0,0,.65),Vector3(-.65,0,0),Vector3(.65,0,0)]:
		p.position=home.to_global(Vector3(at.x,floor_y,at.z)+offset); p.target_pos=p.position
		p.camera.position=Vector3(0,1.5,0); p.camera.look_at(panel.global_position); await frames()
		var key=panel.get_meta("campaign_target","")
		if c.aim()==key and c.Reach.accessible(p,c.targets[key]): return true
	return false
func shot(name: String,at: Vector3,look: Vector3):
	if DisplayServer.get_name()=="headless": return
	var home=c.map.get_node("Buildings/HouseA")
	p.avatar.hide(); c.ui.hide(); game.hud.hide()
	p.camera.global_position=home.to_global(at); p.camera.look_at(home.to_global(look)); p.camera.current=true
	for i in 8: await process_frame; RenderingServer.force_draw(false)
	var img=view.get_texture().get_image(); img.save_webp(output.path_join(name+".webp"))
	# Compare a fixed room region, excluding the sky and HUD.
	var total=0.0; var count=0
	for y in range(220,740,8):
		for x in range(200,1200,8):
			var color=img.get_pixel(x,y); total+=color.r*.2126+color.g*.7152+color.b*.0722; count+=1
	shots[name]=total/count
	return img
func run():
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED
	process_frame.connect(draw)
	if not OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(): output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output)
	view=root; root.size=Vector2i(1440,900)
	rendering.user_data_dir=OS.get_user_data_dir()
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); print("HOME_LIGHTING_GAME_CREATED"); await frames()
	game.pointer=load("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-home-lighting.json"
	print("HOME_LIGHTING_LOADING"); await game.campaign_loading.begin(false); print("HOME_LIGHTING_LOADED"); await frames()
	rendering.five_day_loaded_before_warmup=c.State.FiveDay.active(c.public)
	c.model.save_path="user://qa-home-lighting.json"
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	if is_instance_valid(c.social): c.social.set_process(false)
	p=game.local_player; p.set_physics_process(false); p.set_process_unhandled_input(false)
	if not c.State.FiveDay.active(c.public): c.model.begin_five_day(26140929); c.public=c.model.public_view()
	c.Layout.assign(c); c.update_stage()
	c.paused=false; c.failure=false; c.close_panel(); c.actions.finish(true)
	c.item_intro.pending.clear(); c.item_intro.current={}; p.flashlight=false; p.inventory.equipped="none"; p.avatar.hide()
	c.ui.hide(); game.hud.hide()
	var lighting=c.home_lighting; var home=c.map.get_node("Buildings/HouseA")
	check(lighting.fixtures.size()==15,"eight room fixtures and seven original desk lamps retain illumination")
	check(lighting.fixtures.values().all(func(row):return c.targets.has(row.circuit) and row.target==c.targets[row.circuit] and row.target.get_meta("authored_wall_switch",false)),"every light is controlled by its room's original wall panel")
	check(lighting.fixtures.keys().filter(func(key):return lighting.operable(key)).size()==8,"only the eight original panel circuits accept light actions")
	check(lighting.fixtures.values().filter(func(row):return not row.sources.is_empty()).size()==8,"original CFL models and emission masks serve all eight room circuits")
	var panels=home.find_children("*","Area3D",true,false).filter(func(area):return area.get_meta("authored_wall_switch",false))
	check(panels.size()==14,"all fourteen original wall panels have real interaction areas")
	check(home.get_node("HomeLighting").find_children("*","Area3D",true,false).all(func(area):return area.get_meta("authored_wall_switch",false)),"no light interactions are added to bulbs, lamps or new controls")
	check(home.get_node("HomeLighting").find_children("Pull*","MeshInstance3D",true,false).is_empty(),"no supplemental pull cords or switches are created")
	check(not c.permitted("home_light","toggle","home_light_desk_lamp") and lighting.hint("home_light_desk_lamp").is_empty(),"direct lamp operation is unavailable in both host validation and hints")
	var visual=c.map.get_node("Buildings/A02")
	var lamp_bodies=[]
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		var source=str(mesh.get_meta("source_node",mesh.name))
		if source.begins_with("Focus_") or source.begins_with("Desk_lamp") or source=="Lamp_01": lamp_bodies.append_array(mesh.find_children("*","StaticBody3D",true,false))
	check(lamp_bodies.all(func(body):return not str(body.get_meta("campaign_target","")).begins_with(lighting.PREFIX)),"authored bulbs and lamps are not switch collision targets")
	check(lighting.fixtures.values().all(func(row):return not row.on and row.light.light_energy==0 and row.glass.emission_energy_multiplier==0),"new and old saves default to lights off without residual bulb emission")
	check(lighting.fixtures.values().all(func(row):return row.materials.all(func(material):return material.emission_enabled)),"bulb shader features remain constant while switches change only emission uniforms")
	check(lighting.fixtures.values().all(func(row):return row.energy<=.35 and row.light.light_specular<=.201) and lighting.GLOW<=.7,"room lighting and bulb emission use the softer intensity")
	check(DisplayServer.get_name()=="headless" or lighting.warmed_map_id==lighting.map_id and lighting.warmup_draws==8,"four representative room views each prewarm one circuit and all circuits before the first switch")
	check(c.environment.ambient_light_energy<=.055,"daytime unlit ambient is dim")
	var sample=c.map.get_node("Buildings/A02/bed_01").get_active_material(0)
	check(sample is BaseMaterial3D and not sample.emission_enabled,"furniture does not emit light after switches turn off")
	check(not c.map.get_node("Sun").light_cull_mask & lighting.LAYER,"global sun cannot flood unlit interiors on shadowless settings")
	check(p.camera.cull_mask & lighting.LAYER,"player camera renders the indoor receiving layer")
	var room=lighting.memory
	check(room.page.text=="01" and room.clocks.size()==3 and room.clocks.all(func(led):return led.visible and led.text=="08:00"),"all three alarm faces and the calendar start on phone time")
	check(is_equal_approx(room.hour_hand.rotation.z,wrapf(-TAU*8./12.,-PI,PI)) or is_equal_approx(room.hour_hand.rotation.z,-TAU*8./12.),"the landline clock starts at eight")
	check(home.find_children("Locator*","MeshInstance3D",true,false).size()==panels.size(),"each real switch has one physical locator")
	var original=lighting.fixtures.size(); lighting.setup(c)
	check(lighting.fixtures.size()==original and home.get_children().filter(func(n):return n.name=="HomeLighting").size()==1,"repeated scene refresh does not duplicate bulbs or lights")
	var key="home_light_living"; var row=lighting.fixtures[key]; var target=c.targets[key]
	check(row.pilot.emission_energy_multiplier>0,"powered wall locator glows while the circuit is open")
	var away=p.position; p.position=home.to_global(Vector3(-5,.57,-6)); p.target_pos=p.position; await frames()
	c.perform(1,"home_light","toggle",key)
	check(not lighting.switched(c.public,key),"host rejects remote operation outside switch reach")
	var before_aim=Engine.get_frames_drawn()
	check(await aim_panel(target),"living room original panel is reachable and selected by the real view ray")
	var input=InputEventKey.new(); input.pressed=true; input.physical_keycode=KEY_E
	rendering.frames_before_first_switch=Engine.get_frames_drawn()-before_aim
	var switch_start=Time.get_ticks_usec()
	var pipeline_start=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
	check(c.actions.input(input),"E key operates the physical light switch")
	rendering.first_switch_action_ms=(Time.get_ticks_usec()-switch_start)/1000.0
	switch_start=Time.get_ticks_usec(); RenderingServer.force_draw(false)
	rendering.first_switch_draw_ms=(Time.get_ticks_usec()-switch_start)/1000.0
	rendering.first_switch_new_pipelines=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)-pipeline_start
	check(lighting.switched(c.public,key) and row.light.light_energy>0 and row.glass.emission_enabled,"host switch simultaneously lights bulb and actual room")
	check(row.pilot.emission_energy_multiplier==0,"a lit room extinguishes its locator")
	check(not lighting.switched(c.public,"home_light_kitchen"),"switch does not change a neighboring room")
	var wall=panels.filter(func(area):return area!=target and area.get_meta("campaign_target","")==key)[0]
	check(await aim_panel(wall),"second original wall panel operates the same circuit")
	c.actions.input(input)
	check(not lighting.switched(c.public,key) and row.glass.emission_energy_multiplier==0,"E on original wall switch turns off the actual CFL and room light")
	c.actions.input(input)
	check(lighting.switched(c.public,key),"original wall switch toggles back on")
	c.model.save_game(); var saved=load("res://scripts/campaign/campaign_state.gd").new(); saved.save_path=c.model.save_path
	check(saved.load_game() and lighting.switched(saved.data,key),"switch positions survive saving and loading")
	for panel in panels:
		var panel_key=str(panel.get_meta("campaign_target","")); var before=lighting.switched(c.public,panel_key)
		check(await aim_panel(panel),"real aim reaches authored panel "+str(panel.get_meta("authored_switch_source")))
		c.actions.input(input)
		var members=lighting.fixtures.values().filter(func(item):return item.circuit==panel_key)
		var plates=lighting.fixtures[panel_key].rockers
		check(not plates.is_empty() and plates.all(func(n):return n.is_visible_in_tree() and absf(n.rotation.x)>.1 and (n.rotation.x<0.)!=before),"all the physical paddles latch together "+panel_key)
		check(lighting.switched(c.public,panel_key)!=before and members.all(func(item):return item.on==(not before) and (item.glass.emission_energy_multiplier>0)==(not before)),"E on authored panel synchronizes every assigned bulb and lamp: "+str(panel.get_meta("authored_switch_source")))
		c.actions.input(input)
	c.model.data.flags.home_lights[key]=false; c.public=c.model.public_view(); lighting.tick()
	await shot("day-off",Vector3(-.25,2.15,4.6),Vector3(4,1.45,1.3))
	c.public.flags.home_lights[key]=true; lighting.tick()
	check(row.on and row.light.visible and row.latched,"editing the current switch map in place lights the room on the same tick")
	c.public.flags.home_lights.erase(key); lighting.tick()
	check(not row.on and not row.light.visible and not row.latched,"deleting a switch entry restores the off state without a snapshot change")
	c.model.data.flags.home_lights[key]=true; c.public=c.model.public_view(); lighting.tick()
	await shot("day-on",Vector3(-.25,2.15,4.6),Vector3(4,1.45,1.3))
	c.State.FiveDay.enter(c.model,"D3-06"); c.public=c.model.public_view(); c.update_stage(); lighting.tick()
	check(room.page.text=="03" and room.clocks[0].text=="23:00" and room.ferry.get_shader_parameter("day")==3,"story transition updates paint, calendar and time together")
	check(lighting.windows.all(func(light):return not light.visible and light.light_energy==0),"all daylight lights are disabled after sunset")
	check(c.Household.evening(c.public) and c.environment.ambient_light_energy<=.0061,"night has lower unlit ambient than daytime")
	c.model.data.flags.home_lights[key]=false; c.public=c.model.public_view(); lighting.tick()
	await shot("night-off",Vector3(-.25,2.15,4.6),Vector3(4,1.45,1.3))
	c.model.data.flags.home_lights[key]=true; c.public=c.model.public_view(); lighting.tick()
	await shot("night-on",Vector3(-.25,2.15,4.6),Vector3(4,1.45,1.3))
	var desk=lighting.fixtures["home_light_desk_lamp"]
	c.model.data.flags.home_lights[desk.circuit]=false; c.model.data.flags.home_lights["home_light_desk_lamp"]=true; c.public=c.model.public_view(); lighting.tick()
	check(not desk.light.visible and desk.glass.emission_energy_multiplier==0,"obsolete direct-lamp save flags cannot bypass the original panel")
	check(await aim_panel(desk.target),"bedside lamp's original room panel is reachable")
	c.actions.input(input)
	check(desk.light.visible and desk.glass.emission_enabled and lighting.fixtures[desk.circuit].on,"original room panel turns on both its CFL and bedside lamps")
	await shot("bedroom-night-lamp",Vector3(-4.2,5.38,3.2),Vector3(-7.2,4.9,2.2))
	c.model.data.day=4; c.model.data.power=0; c.public=c.model.public_view(); lighting.tick()
	check(room.clocks.all(func(led):return not led.visible) and lighting.fixtures.home_light_kitchen.pilot.emission_energy_multiplier==0,"power failure blanks digital displays and locators even on open circuits")
	check(not row.light.visible and row.glass.emission_energy_multiplier==0 and lighting.switched(c.public,key) and row.rockers.all(func(n):return n.rotation.x<0.),"power failure extinguishes light and emission while retaining physical switch position")
	var bath="home_light_bath"
	check(await aim_panel(c.targets[bath]),"aim at the first-floor bathroom switch in a blackout")
	var revision=c.model.data.revision
	c.notice.text=""; c.notice_time=0.
	c.update_interaction_prompt()
	await process_frame; await process_frame
	check(c.prompt.text=="[ E ] 打开一楼卫生间灯" and c.notice.text.is_empty(),"aim shows only the verb; no outage notice yet")
	check(c.icon_hints.get_child_count()==1 and c.icon_hints.get_child(0).unavailable,"grey action even before the first press")
	check(c.actions.input(input) and c.notice.text=="停电了。" and c.notice_time>0.,"E explains the outage below the action")
	check(not lighting.switched(c.model.data,bath) and c.model.data.revision==revision,"a refused press cannot latch a switch or publish a change")
	check(lighting.toggle(c.model,key)=="停电了。" and lighting.switched(c.model.data,key),"the same refusal protects a switch already on")
	c.model.data.power=120; c.public=c.model.public_view(); lighting.tick()
	c.update_interaction_prompt()
	await process_frame; await process_frame
	check(c.prompt.text=="[ E ] 打开一楼卫生间灯" and c.icon_hints.get_child_count()==1 and not c.icon_hints.get_child(0).unavailable,"power restores the key without re-aiming or changing the verb")
	check(room.clocks.all(func(led):return led.visible) and lighting.fixtures.home_light_kitchen.pilot.emission_energy_multiplier>0,"restored power brings back displays and open-circuit locators")
	check(row.light.visible and row.glass.emission_enabled,"restoring supply restores the saved on position")
	for lamp_key in lighting.fixtures: c.model.data.flags.home_lights[lamp_key]=true
	c.public=c.model.public_view(); lighting.tick()
	var shadow_count=0
	for item in lighting.fixtures.values():
		for light in item.lights:
			if light.shadow_enabled: shadow_count+=1
	check(shadow_count<=3,"shadow casting stays within the three-light budget")
	await rendering_checks(lighting)
	await check_ferry(room,home,lighting)
	var optical=Camera3D.new(); c.add_child(optical); optical.cull_mask=5; await frames()
	check(optical.cull_mask & lighting.LAYER,"new optical cameras see the same indoor geometry")
	optical.free()
	if not shots.is_empty():
		check(shots["night-off"]<shots["day-off"]*.65,"rendered unlit night is visibly darker than rendered unlit day")
		check(shots["night-on"]>shots["night-off"]*1.5,"actual lamp illumination brightens the rendered night room")
		check(shots["day-on"]>shots["day-off"],"actual lamp illumination also changes the daytime room")
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"checks":checks,"failures":failures,"room_luminance":shots,"rendering":rendering},"\t"))
	print("HOME_LIGHTING_QA checks=",checks," failures=",failures.size()," luminance=",shots)
	# Allow the just-drawn labels and their material RIDs to retire before
	# the test releases the game's shared caches, as in normal shutdown.
	game.return_menu()
	await game.campaign_loading.drain_requests()
	await process_frame
	await physics_frame
	draw()
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)

func check_ferry(room,home,lighting):
	# Same custody and equip path as a real pickup. The day and the choice
	# are local fixtures; this test doesn't pretend to play through four days.
	c.State.FiveDay.enter(c.model,"D4-01")
	c.model.data.supplies.erase("flashlight")
	var items=preload("res://scripts/campaign/physical_items.gd")
	items.reconcile(c,p.peer_id); c.public=c.model.public_view(); c.update_stage()
	p.camera.global_position=home.to_global(Vector3(-5.55,5.71,.85))
	p.camera.look_at(room.picture.global_position); p.camera.current=true
	c.close_panel(); c.paused=false; c.actions.finish(true)
	p.inventory.equipped="none"; p.inventory.bag_open=false; p.inventory.action_until=0
	p.flashlight=false; settle_hands()
	p.toggle_flashlight()
	check(not p.effective_flashlight() and p.inventory.equipped=="none","empty-hand shortcut cannot invent a lamp")
	c.model.data.supplies.flashlight=1
	items.reconcile(c,p.peer_id); c.public=c.model.public_view()
	p.inventory.equipped="phone"
	settle_hands(); p.toggle_flashlight()
	check(not p.flashlight and p.inventory.equipped=="phone","occupied hands are never replaced by the shortcut")
	p.inventory.equipped="none"; p.inventory.action_until=0; settle_hands()
	p.toggle_flashlight()
	check(p.inventory.equipped=="flashlight" and not p.effective_flashlight(),"empty hand requests the owned lamp but does not skip the raise")
	settle_hands(); lighting.tick()
	check(p.lamp.visible and room.beam>.9,"the equipped physical lens reaches the painted figure")
	p.toggle_flashlight(); settle_hands(); lighting.tick()
	check(not p.lamp.visible and is_zero_approx(room.beam),"switching off restores the figure")
	var original=c.public
	var branch=original.duplicate(true)
	branch.evidence.line_brake={"source":"07","text":"connected"}
	branch.five_day.branches.donation="donate"
	c.public=branch; lighting.tick()
	check(room.ferry.get_shader_parameter("answered") and room.ferry.get_shader_parameter("canvas"),"line and donation outcomes reach the print")
	c.public=original; lighting.tick()
	check(not room.ferry.get_shader_parameter("answered") and not room.ferry.get_shader_parameter("canvas"),"restoring an earlier snapshot removes later marks")

func settle_hands():
	for i in 35:
		p.held_item.update(p,1./60.)
		p.arm_motion.update(1./60.)

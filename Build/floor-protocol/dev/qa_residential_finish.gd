extends "./qa_home_cabinet_light.gd"
## Render a live, isolated campaign. Furniture positions and phone power
## states here are fixtures; qa_window_watch exercises actual E/Tab pickup.
const Finish=preload("res://scripts/campaign/residential_finish.gd")
const Layout=preload("res://scripts/campaign/huaiyin_apartment.gd")
const Pad=preload("res://scripts/campaign/wireless_pad.gd")
const Device=preload("res://scripts/campaign/phone_device.gd")
var home
var apartments

func photo(frame: Node3D,key: String,eye: Vector3,target: Vector3,fov=67.0):
	p.global_position=frame.to_global(eye)-Vector3.UP*1.64
	p.target_pos=p.position
	p.camera.global_position=frame.to_global(eye)
	p.camera.look_at(frame.to_global(target))
	p.camera.fov=fov
	p.camera.current=true
	var img=await render_image()
	if img.save_png(output.path_join(key+".png"))!=OK: failures.append("save "+key)
	print("SHOT ",key)

func check_fit(rig):
	var shell=AABB(Vector3(-rig.size.x*.5,0,-rig.size.z),rig.size).grow(.006)
	var within=true
	for m in rig.find_children("*","MeshInstance3D",true,false):
		if not m.is_visible_in_tree(): continue
		var transform=rig.global_transform.affine_inverse()*m.global_transform
		var bounds=transform*m.get_aabb()
		if not shell.encloses(bounds):
			print("MISFIT ",m.get_path()," ",bounds," expected ",shell)
			within=false
	check(within and rig.has_node("Joinery"),rig.key+" fits closed shell")

func check_apartments():
	for level in Layout.FLOORS:
		var floor=apartments.get_node("Floor"+str(level+1))
		check(floor.has_node("LandingInlay"),"landing "+str(level+1))
		if level>=2:
			check(floor.get_meta("reserved_floor",false) and floor.find_children("Unit*","Node3D",true,false).is_empty(),str(floor.name)+" stays reserved")
			continue
		for i in 4:
			var unit=floor.get_node("Unit"+str((level+1)*100+i+1))
			var furnished=Layout.occupied(level,i)
			var good=true
			for key in ["Living","BedLinen","BathTrim","KitchenTrim","ReadingLamp","SlattedBlinds"]:
				if unit.has_node(key)!=furnished: good=false
			if not unit.has_node("DoorFrame/Door/Fittings"): good=false
			check(good,str(unit.name)+" respects occupancy and door use")

	var lamps=apartments.find_children("ReadingLamp","OmniLight3D",true,false)
	check(lamps.size()==Layout.OCCUPIED_UNITS.size() and lamps.all(func(l): return l in c.household_view.apartment_lamps),"bedside lamps share the building circuit")
	for light in lamps:
		var cloth=light.get_node("../LampShade").mesh.surface_get_material(0)
		light.hide()
		check(is_zero_approx(cloth.emission_energy_multiplier),"lampshade stops glowing with its lamp")
		light.show()

func check_computer():
	var pc=home.get_node("HomeComputer")
	var desk=c.map.get_node("Buildings/A02/Table_18")
	var top: AABB=desk.global_transform*desk.get_aabb()
	var library=preload("res://scripts/asset_library.gd").new()
	for part in ["Monitor","Tower","Keyboard","Mouse"]:
		var model=pc.get_node(part)
		var bounds=library.bounds(model,pc.global_transform)
		var base=top.end.y+(.004 if part=="Mouse" else 0.)
		check(model.is_visible_in_tree() and bounds.has_volume() and absf(bounds.position.y-base)<.002,part+" rests on the desk or mat")
	var monitor=pc.get_node("Monitor")
	var terminal=c.targets.computer
	var sensor=c.Reach.first_box(terminal)
	var glass=monitor.to_global(Vector3(0,.30235,.2518))
	check(terminal.global_position.distance_to(glass)<.002 and sensor.global_position.distance_to(glass)<.002,"HUD pin and interaction both centered on CRT glass")
	var stand=terminal.get_parent().to_global(terminal.get_meta("approach"))
	await photo(home,"computer",home.to_local(stand)+Vector3.UP*1.64,home.to_local(glass),56)
	check(c.aim()=="computer" and c.Reach.accessible(p,terminal),"standing at route end reaches the monitor over the chair")
	p.camera.look_at(glass+Vector3.UP*.45)
	check(c.aim()!="computer","empty wallpaper above the CRT does not open the terminal")
	var seat="furniture_a02_Chair_11"
	p.camera.look_at(c.targets[seat].global_position)
	check(c.aim()==seat,"aiming down at the chair still selects sit")

func check_pads():
	var power=c.phone_power
	power.set_process(false)
	var world=power.world
	var state=power.ensure(p.peer_id)
	var at=home.to_local(c.targets.charger_0.global_position)
	await photo(home,"pad",at+Vector3(.54,.68,.24),at,50)
	check(world.docks.size()==4 and world.docks.charger_0.label.text=="无线充电","four powered pads")
	state.level=64.
	for i in 4:
		var key="charger_"+str(i)
		var dock=c.targets[key]
		state.source=key
		await process_frame
		await process_frame
		var phone=world.props[p.peer_id]
		var center=dock.to_local(phone.global_position)
		var oled=phone.get_node("HandsetOLED").material_override
		var surface=["Chest_drawers_03_002","Chest_drawers_03_006","Chest_drawers_03_012","Table"][i]
		var table=c.map.get_node("Buildings/A02/"+surface)
		var top=table.global_transform*table.get_aabb()
		var pad=dock.get_node("InductionPad")
		var bounds=pad.global_transform*pad.get_aabb()
		var inside=Rect2(top.position.x,top.position.z,top.size.x,top.size.z).encloses(Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z))
		check(not dock.has_node("BedsideWing") and inside and absf(bounds.position.y-top.end.y)<.004,key+" sits directly on the tabletop without overhang")
		check(center.distance_to(Vector3.UP*Pad.PHONE_Y)<.0001 and phone.global_basis.z.normalized().dot(Vector3.UP)>.999,key+" handset rests flat on the pad")
		if i<3:
			var aim=home.to_local(dock.global_position)
			await photo(home,key+"-table",aim+Vector3(-.96 if i==1 else .96,.735,-.14 if i==0 else .14),aim,52)
			check(c.Reach.accessible(p,dock,power.PICKUP_RANGE),key+" is reachable from beside the bed")
		check(world.docks[key].label.text=="充电中" and oled.get_shader_parameter("mode")==Device.Display.CHARGE and is_equal_approx(oled.get_shader_parameter("charge"),.64),key+" reads the live level")
	state.source="charger_0"
	await photo(home,"charging",at+Vector3(.416,.36,.064),at,48)
	state.level=100.
	await photo(home,"full",at+Vector3(.446,.25,.02),at,47)
	check(world.docks.charger_0.label.text=="已充满","full charge")
	state.level=64.
	var original=c.public
	c.public=original.duplicate(true)
	c.public.day=5; c.public.power=0.
	c.public.five_day.world.preparation={"backup_connected":false}
	await photo(home,"paused",at+Vector3(.416,.36,.064),at,48)
	check(world.docks.charger_0.label.text=="充电暂停" and world.docks.charger_1.label.text=="已断电","occupied and empty pads lose power")
	c.public.five_day.world.preparation.merge({"backup_connected":true,"backup_seconds":80.},true)
	await process_frame
	await process_frame
	check(world.docks.charger_0.label.text=="充电中","backup power restores the pad")
	c.public=original; state.source=""
	await create_timer(.4).timeout
	check(world.props.is_empty(),"handset cleared on pickup")

func prepare_residence() -> bool:
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or OS.get_environment("APPDATA")!=output+"/profile" or OS.get_environment("LOCALAPPDATA")!=output+"/local" or not "--development" in OS.get_cmdline_user_args():
		push_error("Use an isolated FLOOR_PROTOCOL_QA_DIR profile."); quit(1); return false
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED; RenderingServer.render_loop_enabled=false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	view=SubViewport.new(); view.size=Vector2i(1280,800); view.own_world_3d=true; view.msaa_3d=Viewport.MSAA_4X
	view.use_occlusion_culling=true; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view)
	game=load("res://scenes/main.tscn").instantiate(); view.add_child(game); await frames(2)
	game.pointer=preload("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-residential-finish.json"
	game.campaign_loading.begin(false)
	var deadline=Time.get_ticks_msec()+420000
	while not c.active or game.campaign_loading.busy:
		if Time.get_ticks_msec()>deadline:
			push_error("campaign load timeout"); quit(1); return false
		await process_frame
		draw()
	await frames(5)
	p=game.local_player; p.set_physics_process(false); p.set_process_unhandled_input(false); p.set_process(false)
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	c.close_panel(); c.actions.finish(true); p.avatar.hide(); c.ui.hide(); game.hud.hide()
	home=c.map.get_node("Buildings/HouseA")
	apartments=c.map.get_node("Buildings/NPCResidence")
	var doors=preload("res://scripts/campaign/indoor_leaf.gd")
	check(doors.SERIES.keys().all(func(k): return home.has_node("Door_"+k+"/ReturnSpring")),"interior door fittings installed")
	check(home.has_node("Gameplay/SpiderbotRoute/landing_relay/Junction") and home.has_node("PictureRail"),"relay and bedroom fittings installed")
	var desks=preload("res://scripts/campaign/clinic_windows.gd")
	for key in desks.INQUIRIES:
		var row=desks.DESKS[key]
		check(c.map.get_node(row.room).has_node(row.person),"service desk staffed: "+key)
	var water=c.map.get_node("Buildings").get_children().filter(func(n): return n.has_node("WaterDispenser"))
	check(not water.is_empty() and water.all(func(n): return n.has_node("SpringWorks")),"all dispenser stations fitted")
	check(Finish.steps(c.map,c.home_lighting.LAYER).is_empty(),"no duplicate finish jobs")
	return true

func run():
	if not await prepare_residence(): return
	check_apartments()
	await check_computer()
	await check_pads()
	for row in c.home_lighting.fixtures.values(): c.home_lighting.present(row,true)
	for i in 4:
		var at=home.to_local(c.targets["charger_"+str(i)].global_position)
		var pos=Vector3(-.71 if i in [1,3] else .71,.8,.33)
		await photo(home,"pad"+str(i),at+pos,at)
	var v=c.home_lighting.WARM_VIEWS
	for i in v.size():
		await photo(home,"room"+str(i),v[i][0],v[i][1])
	await photo(home,"stoop",Vector3(-1.55,2.03,7.91),Vector3(-1.72,1.84,5.1))
	await photo(home,"front",Vector3(-.9,1.81,12.52),Vector3(-2.06,2.7,5.2))
	await photo(home,"hallphone",Vector3(2.06,1.9,1.392),Vector3(1.4,1.441,1.52),50)
	await photo(home,"wardwall",Vector3(-6.12,5.311,-2.29),Vector3(-6.12,4.846,-4.229))
	await photo(home,"sofa",Vector3(4.915,2.253,2.234),Vector3(3.473,1.17,5.22))
	await photo(home,"kitchen",Vector3(1.47,2.215,-4.653),Vector3(3.535,1.482,-3.83))
	await photo(home,"dine",Vector3(2.43,2.266,-1.237),Vector3(3.664,1.381,0))
	await photo(home,"garage",Vector3(-5.42,1.48,1.74),Vector3(-3.217,1.26,2.414))
	await photo(home,"bath",Vector3(4.566,5.438,1.251),Vector3(4.55,4.79,-1.156))
	for key in ["wardrobe","cabinet_housea_wardrobe_1","cabinet_housea_foyer","cabinet_housea_upper","cabinet_housea_side","cabinet_apartment_0","cabinet_apartment_1"]:
		var rig=c.wardrobe.cabinets.rig(key)
		if "wardrobe" in key: check_fit(rig)
		var eye=Vector3(.1,rig.size.y*.67,.98 if key=="cabinet_housea_foyer" else 1.22 if key.begins_with("cabinet_housea_") and not "wardrobe" in key else 1.7)
		var look=Vector3(0,rig.size.y*.54,-.13)
		await photo(rig,key,eye,look,76)
		for i in 50: rig.advance(1.,.02)
		check(rig.reached_opening(1.) and not rig.needs_advance(1.),key+" fully open")
		await photo(rig,key+"-open",eye,look,76)
		for i in 50: rig.advance(0.,.02)
		check(rig.reached_opening(0.) and not rig.needs_advance(0.),key+" fully closed")
	for shot in [
		["door",Vector3(.34,1.59,.58),Vector3(-2,1.294,.034)],
		["post",Vector3(3.416,1.57,11.373),Vector3(3.,1.22,13.15)],
		["entrance",Vector3(6.18,1.74,18.9),Vector3(6.095,2.26,13.3)],
		["sink",Vector3(-5.38,1.65,1.65),Vector3(-5.58,.991,3.09)],
		["hall",Vector3(-.25,1.7,4.8),Vector3(-1.8,1.5,-.2)],
		["lobby",Vector3(6.1,1.7,10.1),Vector3(3.5,1.15,13.2)],
		["lift",Vector3(4.6,1.7,1.7),Vector3(1.3,1.5,-3.8)],
		["room",Vector3(-2.8,1.75,2.4),Vector3(-9,1.4,-1)],
		["bed",Vector3(-5.6,1.6,-1.52),Vector3(-8.9,.84,-3.4)],
		["bath",Vector3(-4.2,1.7,-1.25),Vector3(-3.7,1.4,-4)],
		["kitchen",Vector3(-5.54,1.7,-1.2),Vector3(-5.33,1.05,3.2)],
		["sofa",Vector3(-6.5,1.6,-.38),Vector3(-8.7,.88,2.7)],
		["203",Vector3(2.1,5.7,6.2),Vector3(7.5,5.,7.)],
		["202",Vector3(-4.3,5.7,7.5),Vector3(-7.5,5.,12.)]]:
		await photo(apartments,"apt-"+shot[0],shot[1],shot[2])
	c.paused=false; game.ui_block=false
	await cabinet_controls()
	print("RESIDENTIAL_FINISH ",checks," checks, failures=",failures)
	if failures.is_empty(): game.request_quit()
	else: quit(1)

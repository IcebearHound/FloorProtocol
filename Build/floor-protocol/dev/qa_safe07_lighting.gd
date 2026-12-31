extends "res://dev/qa_safe07_facility.gd"
## Rendered comparison, not a route replay. The real camera, lamp, optics,
## materials and sight lines stay live while the authority clock is parked.
var photos=""
var readings={}

func run():
	photos=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not check(DisplayServer.get_name()!="headless" and not photos.is_empty() and DirAccess.make_dir_recursive_absolute(photos)==OK,"rendered run with isolated photo directory"):
		quit(2)
		return
	root.unfocusable=true
	game=create_game(); game.name="FloorProtocol"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	game.reconnect_token="07b1b2b3b4a70001".repeat(4); game.display_name="照明验收"
	c.model.save_path="user://safe07-lighting.json"
	c.model.begin_five_day(26141001); c.model.transition("facility")
	c.model.save_game()
	await game.campaign_loading.begin(true)
	game.director.automatic=false; game.monsters.automatic=false
	p=game.local_player
	if not check(is_instance_valid(p) and game.nav_ready,"campaign facility bound"):
		quit(2)
		return
	game.set_physics_process(false); p.set_physics_process(false)
	game.hud.canvas.hide(); c.ui.hide()
	game.ui_block=false; p.focus_blocked=false
	p.camera.make_current()
	var s=game.state
	s.elapsed=12.; s.blackout=false
	s.erase("intake_arrival")
	await process_frame; await process_frame
	check_supply(false,"direct")
	s.intake_arrival={"count":1,"trip_at":14.}
	s.elapsed=12.1
	await process_frame; await process_frame
	check_supply(true,"utility before trip")
	s.elapsed=25.
	# The reported approach looks out through the open W door at the plan.
	var door=game.world.doors.door_b3_00
	door.opened=true; s.doors.door_b3_00=true; door.amount=1.
	Hardware.tick(door,0.)
	await process_frame; await process_frame
	check_supply(false,"after trip")
	check_switched_prints()
	check_abandoned_test()
	await round_trip_power(false)
	await photograph(false)
	game.state.power_done=true
	game.state.elapsed+=.1
	await process_frame; await process_frame
	game.state.elapsed+=3.2
	await process_frame; await process_frame
	check_supply(true,"contactor settled")
	await round_trip_power(true)
	await photograph(true)
	for key in readings:
		var levels=readings[key]
		if not check(levels.size()==4,"all four exposures "+key): continue
		print("LIGHTING ",key," outage/off outage/on restored/off restored/on ",levels)
		check(levels[0]>.005 and levels[2]>levels[0]*1.25,"visible emergency route, distinct mains "+key)
		check(levels[1]>levels[0]+.005,"inspection beam adds reflected light "+key)
	print("SAFE07 LIGHTING ",checks," checks; failures=",failures)
	game.queue_free()
	for i in 6: await process_frame
	quit(0 if failures.is_empty() else 1)

func check_supply(live: bool,tag: String):
	var panel=game.world.display
	var reserve=[0,0,0,0]
	var dark=[0,0,0,0]
	var wrong=0
	for lamp in panel.lamps:
		var level=lamp.level-1
		var expected=1. if live else lamp.reserve
		if not is_equal_approx(lamp.feeder,expected): wrong+=1
		if not live and lamp.reserve==0. and not is_zero_approx(lamp.light.light_energy): wrong+=1
		if lamp.reserve>0.: reserve[level]+=1
		else: dark[level]+=1
		if lamp.tube and not live and lamp.reserve==0. and not lamp.diffuser.get_shader_parameter("exposure").is_zero_approx(): wrong+=1
	check(wrong==0 and not reserve.has(0) and not dark.has(0),tag+" four wired decks, unlit tubes and emergency branches")
	var finishes_ok=not panel.finishes.is_empty()
	for rail in panel.finishes:
		var expected=Vector3.ONE*(1. if live else rail.reserve)
		if not rail.paint.get_shader_parameter("exposure").is_equal_approx(expected): finishes_ok=false
	check(finishes_ok,tag+" matching light output on shared finishes")
	check(is_equal_approx(panel.air.ambient_light_energy,panel.normal_air.ambient_light_energy*(1. if live else .18)) and panel.air.reflected_light_source==(panel.normal_air.reflected_light_source if live else Environment.REFLECTION_SOURCE_DISABLED),tag+" fill and reflections")
	check(panel.air.tonemap_exposure==panel.normal_air.tonemap_exposure,tag+" unchanged camera exposure")

func check_switched_prints():
	# The B3/B4 contact plates can select an alternate image after the
	# fixture registry has already been built. Exercise both supply edges.
	var panel=game.world.display
	for index in [2,3]:
		var sheet=game.world.layout.floors[index]
		var piece=sheet.get_node("Details/plate_end" if index==2 else "Details/plate_start")
		var plate=piece.find_child("LS_AtrDatumShift",true,false)
		var prior=plate.material_override
		var master=sheet.coating("AtrDatumShift")
		sheet.shift_frame(piece,"AtrDatumShift",Vector2(.5,0.))
		var ink=plate.material_override
		panel.set_feed(1.)
		check(ink!=master and ink.get_shader_parameter("exposure").is_equal_approx(Vector3.ONE),"the alternate print regains mains on B%d"%(index+1))
		panel.set_feed(0.)
		check(ink.get_shader_parameter("frame_offset")==Vector2(.5,0.) and ink.get_shader_parameter("exposure").is_equal_approx(master.get_shader_parameter("exposure")),"the alternate print keeps its crop but loses its backlight on B%d"%(index+1))
		plate.material_override=prior

func check_abandoned_test():
	var panel=game.world.display
	var west=panel.lamps.filter(func(item):return item.level==3 and item.tube and item.reserve==0. and item.channel in range(8))
	if not check(not west.is_empty(),"ordinary B3 circuit"): return
	var fixture=west.front()
	var prior=p.camera.global_position
	var s=game.state
	var tests=s.lamp_tests
	s.lamp_tests={}
	s.lamp_tests[fixture.channel]=s.elapsed+4.
	p.camera.global_position=fixture.pos+Vector3.UP
	panel.step(game,0.,.2)
	check(fixture.light.visible and not fixture.diffuser.get_shader_parameter("exposure").is_zero_approx(),"a live B3 test pulse reaches the diffuser")
	p.camera.global_position=game.world.layout.SPAWN+Vector3.UP*1.64
	panel.step(game,0.,.2)
	check(not fixture.light.visible,"B3 light is culled from reception")
	s.elapsed+=4.1
	panel.step(game,0.,.2)
	check(is_zero_approx(fixture.light.light_energy) and fixture.diffuser.get_shader_parameter("exposure").is_zero_approx(),"the expired pulse leaves no bright tube behind")
	s.elapsed-=4.1
	s.lamp_tests=tests
	p.camera.global_position=prior
	panel.step(game,0.,.2)

func round_trip_power(powered: bool):
	face_at(game.world.layout.SPAWN,game.world.targets.reception.position)
	if not check(c.facility_story.checkpoint(),"write isolated facility checkpoint"): return
	game.world.hide()
	game.state.power_done=not powered
	var restored=c.facility_story.restore()
	game.world.show()
	if not check(restored and game.state.power_done==powered,"restore real power bit"): return
	await process_frame; await process_frame
	check_supply(powered,"restored checkpoint")

func photograph(powered: bool):
	var sites=camera_sites()
	sites["west"]=[Vector3(-39.57951,-6.779056,-21.23219),Vector3(-39.,-7.10,-20.)]
	p.inventory.counts.flashlight=1
	p.inventory.equipped="flashlight"
	p.flashlight=false
	await create_timer(.85).timeout
	for key in ["counter","ward","west","switch","print"]:
		var lens=sites[key]
		face_at(lens[0]-Vector3.UP*1.64,lens[1])
		var pose=p.camera.global_transform
		if not readings.has(key): readings[key]=[]
		for beam in [false,true]:
			if p.flashlight!=beam: p.toggle_flashlight()
			for tick in 10: await process_frame
			await RenderingServer.frame_post_draw
			var tag=key+("-mains" if powered else "-outage")+("-beam" if beam else "-off")
			check(p.camera.current and p.camera.global_transform.is_equal_approx(pose) and p.effective_flashlight()==beam and p.lamp.is_visible_in_tree()==beam,"same camera and physical lamp "+tag)
			var image=root.get_texture().get_image()
			if not check(image and not image.is_empty() and image.save_png(photos.path_join(tag+".png"))==OK,"photo "+tag): continue
			# Fixed central crop excludes the hand and the HUD.
			var total=0.
			for y in range(6,18):
				for x in range(8,24):
					total+=image.get_pixel(floori(image.get_width()*x/32.),floori(image.get_height()*y/24.)).get_luminance()
			readings[key].append(total/192.)

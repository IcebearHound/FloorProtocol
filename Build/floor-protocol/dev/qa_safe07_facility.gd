extends "res://dev/qa_five_day_continuous.gd"
## Exercise the bound Floor07 with the real campaign objects, character
## capsule and input ray. Start after loading the basement; do not rely on
## test-only doorway visibility, the legacy procedural plan, or designer pins.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const SectionTest=preload("res://dev/qa_safe07_section.gd")
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const Census=preload("res://scripts/campaign/safe07_census.gd")
const Underprint=preload("res://scripts/campaign/safe07_underprint.gd")
const Plant=preload("res://scripts/campaign/safe07_plant.gd")
const EXTRA=["door_screening","door_reception","door_staff","door_sterile","door_dispatch","door_custody"]
var origin: Vector2i
var collision=PhysicsShapeQueryParameters3D.new()

func run():
	root.unfocusable=true
	game=create_game(); game.name="FloorProtocol"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.model.save_path="user://safe07-architecture.json"
	game.reconnect_token="qa-safe07-facility".sha256_text(); game.display_name="设施验收"
	c.model.begin_five_day(26141001); c.model.transition("facility")
	c.model.save_game()
	await game.campaign_loading.begin(true)
	for i in 4: await physics_frame
	p=game.local_player
	if not check(is_instance_valid(p) and game.world.targets.has("supply_campaign") and game.nav_ready,"active campaign facility"): quit(2); return
	game.director.automatic=false; game.monsters.automatic=false
	game.set_physics_process(false); p.set_physics_process(false)
	collision.shape=CapsuleShape3D.new()
	collision.shape.radius=.27; collision.shape.height=1.72
	collision.collision_mask=9; collision.exclude=[p.get_rid()]
	var layout=game.world.layout
	origin=game.reachable_cell(layout.SPAWN)
	survey_maps(layout)
	for key in ["facility_office","facility_cold"]:
		var rack=game.world.targets[key].area.get_parent()
		check(rack.has_node("Housing/Millwork") and rack.get_node("Label").billboard==0 and rack.get_node("Lamp").visible and rack.get_node("ProgressFront").visible,"mounted live panel "+key)
	for key in ["facility_dense","facility_hub"]:
		var unit=game.world.targets[key].area.get_node("Terminal")
		unit.sync(game)
		check(unit==game.world.terminals[key] and unit.get_node("Glass").is_visible_in_tree() and unit.status.text=="断电" and unit.face.get_shader_parameter("fill")==0.,"inset service panel shows its own power interlock "+key)
		check(unit.plate==preload("res://scripts/campaign/terminal_display.gd").Plate.LOCK and not unit.keycap.visible,"power interlock displays a lock instead of a key "+key)
	for part in game.world.get_node("Floor07/Areas/ward/Props").get_children():
		if part.get_meta("asset_key","")=="haunted/curtain":
			check(not part.visible or not is_equal_approx(part.position.x,28.8),"no old drape across a visible ward opening "+str(part.name))
	for id in EXTRA:
		if not check(game.world.doors.has(id) and game.state.doors.has(id),"live door "+id): continue
		var door=game.world.doors[id]
		check(not door.opened and rays(door,false) and blocked(door),"closed "+id)
		for side in [-1,1]:
			face_at(door.root.to_global(Vector3(side*1.25,0.,0.)),game.world.targets[id].position)
			check(free_at(p.position) and p.aim_target()==id and game._near(p,id),"handle "+id+" side "+str(side))
	check(Air.return_only(game,"door_entry",Vector3(0,0,12)) and not Air.return_only(game,"door_entry",Vector3(0,0,9.)),"staff release only on the lift return")
	check(not Air.reachable(game,Vector3(2.99,0,4.8),Air.A),"no operation through side glazing")
	await pressure_cycle()
	for id in game.world.doors:
		var door=game.world.doors[id]
		door.opened=true; game.state.doors[id]=true
	await create_timer(.8).timeout
	for id in game.world.doors:
		check(rays(game.world.doors[id],true),"rigid slide clears opening "+id)
		if id in EXTRA: check(not blocked(game.world.doors[id]),"body crosses "+id)
	# Do not re-bake a new graph for QA. Use the one players actually have.
	for id in game.world.targets:
		# No public nav cell ends in the folded hallway. Section.wickets
		# and Section.switchboard sweep this last stretch, verifies its floor and tests the live ray.
		if id in [Underprint.PALM,Underprint.FOURTH,"dossier"] or id in Underprint.KEYS or id in Underprint.October.COPIES: continue
		if id not in SectionTest.Exchange.KEYS and not id.begins_with(SectionTest.Contact.KEY): check(approach(id),"routed, in reach and aimed "+id)
	for at in [Vector2(-6.,14.),Vector2(10.5,10.),Vector2(-25.5,-13.),Vector2(-10.25,-22.),Vector2(22.,-23.),Vector2(-7.,-54.)]:
		var place=Levels.ground(at.x,at.y)
		check(layout.contains(at) and walkable(place) and on_floor(place),"added floor "+str(at))
	court_walks(layout)
	# No interaction anchors exist in the new interior passages. Sweep
	# an actual body across their jambs; a path via another door is not
	# evidence that this stretcher route or staff shortcut is passable.
	for at in [Vector2(-6.06,11.),Vector2(-5.015,16.38),Vector2(12.8,12.),Vector2(-25.75,-7.4),Vector2(26.68,-32.64),Vector2(3.415,-53.73),Vector2(7.655,-53.73)]:
		check(passage(at,Vector3.BACK),"through opening "+str(at))
	for at in [Vector2(-4.,14.58),Vector2(-15.6,-22.),Vector2(-4.7,-22.),Vector2(8.7,-23.),Vector2(17.83,-23.495),Vector2(-4.4,-53.075),Vector2(29.185,-42.86),Vector2(29.185,-37.51),Vector2(6.77,-34.195),Vector2(6.77,-29.96)]:
		check(passage(at,Vector3.RIGHT),"through opening "+str(at))
	# A login or a monster spawn must not start inside any new furniture.
	for at in layout.MONSTER_SPAWNS+[Vector3(-22,0,-13),layout.CUSTODY,layout.RELEASE,layout.SPAWN]:
		check(walkable(Levels.seated(at)),"clear spawn "+str(at))
	for i in 8:
		var at=layout.SPAWN+Vector3((i%4-1.5)*.65,0,floorf(i/4.)*1.1)
		check(walkable(at),"clear teammate "+str(i))
	for at in [Vector3(-4,0,4),Vector3(-7.13,0,3.3),Vector3(9.,0,.64),Vector3(6.49,0,-34.),Vector3(6.77,0,-32.),Vector3(24.7,0,-38.),Vector3(-16.47,0,-54.),Vector3(12,0,-53.73),Vector3(-3,0,8)]:
		var place=Plant.safe_return(at)
		check(place!=layout.SPAWN and walkable(place) and place.is_equal_approx(Plant.safe_return(place)),"resume "+str(at)+" -> "+str(place))
	check(Plant.safe_return(Vector3(-3.,0,8.))==Vector3(-3.,0,8.),"unaffected save unchanged")
	var booth=Vector3(-3.,0,4.)
	check(game.nav.get_id_path(origin,game.reachable_cell(booth)).is_empty(),"no path around the admissions barrier")
	for start in [Vector3(-9.,0,4.),Vector3(.5,0,4.),Vector3(-3.,0,8.)]:
		check(p.test_move(Transform3D(Basis.IDENTITY,start),booth-start),"capsule cannot enter the booth "+str(start))
	face_at(Vector3(-3.,0,8.),game.world.targets.reception.position)
	check(p.aim_target()=="reception" and game.reception.reachable(p),"face-to-face through service aperture")
	await machinery()
	impressions()
	await SectionTest.new().inspect(self)
	if DisplayServer.get_name()!="headless": await sightlines()
	print("SAFE07 FACILITY ",checks," checks, ",failures.size()," failures ",failures)
	game.queue_free()
	for i in 8: await process_frame
	quit(0 if failures.is_empty() else 1)

func pressure_cycle():
	# Advance ONLY the authority relay clock while the real rail strokes
	# are driven by World. No test override in the playable airlock.
	var s=game.state
	var start=s.elapsed
	var saved=s.duplicate(true)
	var safety=p.safe_until
	s.monsters=[]; s.night_phase="calm"
	var doors=game.world.doors
	for key in [Air.A,Air.B]:
		var other=Air.other(key)
		var inward=-1. if key==Air.A else 1.
		p.position=Vector3(0,0,Air.RAIL[key]-inward*1.41)
		game._action(p.peer_id,"door",key)
		check(doors[key].opened and not Air.request(game,other,p.position),"mutually exclusive calls "+key)
		await create_timer(.71).timeout
		p.position.z=Air.RAIL[key]
		s.elapsed+=6.; Air.tick(game)
		check(doors[key].opened and doors[key].amount==1.,"do not shut on a body "+key)
		p.position.z=Air.RAIL[key]+inward*1.47
		Air.tick(game)
		check(not doors[key].opened and not doors[other].opened,"entered; no simultaneous movement "+key)
		await create_timer(.22).timeout
		p.position.z=Air.RAIL[key]+inward*.31
		Air.tick(game)
		check(doors[key].opened and not doors[other].opened,"backstep interrupts close "+key)
		await create_timer(.71).timeout
		p.position.z=4.22
		Air.tick(game)
		await create_timer(.71).timeout
		Air.tick(game)
		var sight=game.world.imprint
		sight.tick(game)
		var duration=s.airlock.get("hold",Air.SEALED)
		check(duration==(sight.Cues.PATTERN if key==Air.A else Air.SEALED),"only the first crossing leaves prints")
		s.elapsed+=duration*.81
		Air.tick(game)
		sight.present(game)
		if key==Air.A:
			check(sight.tracks[0].visible and sight.tracks[7].visible and not sight.tracks[9].visible,"floor then glass, in the shut chamber")
		check(s.get("airlock",{}).get("phase")==Air.BALANCE and not doors[other].opened and rays(doors[key],false) and rays(doors[other],false),"sealed pressure interval "+key)
		s.elapsed+=duration*.3
		Air.tick(game)
		await create_timer(.78).timeout
		check(doors[other].opened and rays(doors[other],true) and rays(doors[key],false),"release opposite side "+other)
		p.position.z=Air.RAIL[other]+inward*1.2
		s.elapsed+=2.; Air.tick(game)
		await create_timer(.73).timeout
		Air.tick(game)
		check(not s.has("airlock") and not doors[other].opened,"empty lock returns to rest "+key)
	for choice in ["sign","withdraw"]: return_weighing(choice)
	var old={"elapsed":17.,"doors":{Air.A:true,Air.B:true}}
	Air.resume(old)
	check(not old.doors[Air.A] and old.doors[Air.B] and old.airlock.entry==Air.B,"legacy conflicting resume keeps original gate only")
	s.elapsed=start
	game.state=saved; p.safe_until=safety
	game.world.imprint.present(game)

func return_weighing(choice: String):
	var s=game.state
	var start=97.0 if choice=="sign" else 111.0
	var at=p.position
	var signed=choice=="sign"
	var sight=game.world.imprint
	var meter=game.world.checkpoint.census
	s.elapsed=start
	s.section_file={"entered":9.,"filed":18.,"choice":choice}
	s.imprints={"tracks":6.,"reverse":false}
	p.position=Vector3(0.,0.,4.34)
	s.airlock={"entry":Air.B,"phase":Air.SEAL,"until":start}
	Air.tick(game); sight.Cues.tick(game)
	if not check(s.airlock.get("hold",0.)==Census.HOLD and s.imprints.get("weighed")==1,"B4: only a real return can start a weigh-in "+choice):
		p.position=at
		return
	s.elapsed=start+.971
	sight.present(game)
	check(meter.last[0].y==(2 if signed else 1) and meter.last[1].y==(1 if signed else 2),"opposite leading wheels "+choice)
	check(meter.prints[0].visible and not meter.prints[1].visible and not Underprint.transcript(s,1).has("measure:rollcall"),"a face before the knock, no early journal entry")
	var resumed=s.duplicate(true)
	Air.resume(resumed)
	check(resumed.airlock.until==start+Census.HOLD and Census.stroke(resumed,0)==meter.last[0],"snapshot keeps the same asymmetric reading")
	s.elapsed=start+1.62
	sight.Cues.tick(game); sight.present(game)
	check(meter.prints[1].visible and meter.last[1].y==2 and s.airlock.until==start+Census.HOLD,"palm, measured second person, no second hold")
	s.elapsed=start+Census.HOLD+.01
	Air.tick(game); sight.present(game)
	check(game.world.doors[Air.A].opened and not game.world.doors[Air.B].opened and not meter.prints[0].visible,"end equalisation on time "+choice)
	p.position.z=8.25
	s.elapsed+=1.4
	Air.tick(game); sight.Cues.tick(game); Air.tick(game)
	s.elapsed+=.34; sight.present(game)
	var n=1 if signed else 0
	check(not s.has("airlock") and meter.last[0].y==n and meter.last[1].y==n and meter.prints[1].visible==signed,"the duplicate has no physical weight "+choice)
	check(Underprint.transcript(s,1).get("measure:rollcall",{}).get("text","").contains("01" if signed else "00"),"empty chamber recorded "+choice)
	p.position=at

func impressions():
	var trace=game.world.imprint
	var saved=game.state.duplicate(true)
	var s=game.state
	var safety=p.safe_until
	var focus=p.focus_blocked
	p.focus_blocked=false
	s.night_phase="calm"; s.monsters=[]
	s.elapsed=6.; s.imprints={}
	s.double_entry.echo_at=5.37
	trace.present(game)
	check(trace.blind.visible and not game.world.reception_npc.visible and trace.carbon.visible,"second carbon under closed shutter")
	face_at(Vector3(.5,0,-1.57),Vector3(-1,1.46,-6.))
	trace.tick(game)
	if check(s.imprints.has("well"),"occupied gallery triggers from the real south sightline"):
		s.elapsed+=6.
		trace.tick(game); trace.present(game)
		check(not s.imprints.has("turned") and trace.well.visible and absf(trace.blades[5].position.z)>3.,"shaft open but chair cannot move in view")
		check(not game.world.get_node("Floor07/Areas/hub/Props/MeshInstance3D_027").visible and is_instance_valid(trace.chair),"neither original slab nor old grille obscures gallery")
		face_at(p.position,Vector3(0.,1.57,2.))
		s.elapsed+=.2
		trace.tick(game); trace.present(game)
		check(s.imprints.has("turned") and absf(trace.chair.rotation.y)<.01,"chair moved after losing sight")
	s.reception_done=true
	face_at(Vector3(-14.21,0,-16.38),Vector3(-12.21,1.62,-16.89))
	s.elapsed+=1.
	trace.tick(game)
	s.elapsed+=2.6
	trace.present(game)
	check(trace.copy.visible and trace.screen.scale.y<.04 and is_instance_valid(trace.applicant),"second staffed window at a different address")
	check(p.test_move(Transform3D(Basis.IDENTITY,p.position),Vector3.RIGHT*2.6),"archive view cannot become a shortcut")
	face_at(Vector3(-14.141,0,-14.116),Vector3(-14.155,1.09,-12.47))
	s.elapsed+=2.
	trace.tick(game)
	s.elapsed+=2.36
	trace.present(game)
	check(trace.drawers.all(func(drawer): return drawer.position.z>.38),"cabinet travels on real slides")
	game.state=saved; p.safe_until=safety; p.focus_blocked=focus
	trace.present(game)
	check(not trace.well.visible and not trace.copy.visible and not trace.carbon.visible,"shift reset parks all effects")

func court_walks(layout):
	var runs={
		"卷宗分拣":[Vector2(-25.7,-17.6),Vector2(-25.7,-22.),Vector2(-21.5,-22.)],
		"货运厅":[Vector2(16.3,1.5),Vector2(17.,6.),Vector2(17.,9.)],
		"净水机房":[Vector2(11.,-40.),Vector2(12.,-37.5),Vector2(17.,-37.5),Vector2(18.7,-43.),Vector2(18.7,-50.54)],
		"折返维修廊":[Vector2(-16.,-58.35),Vector2(-11.,-58.35),Vector2(-6.,-58.35),Vector2(-11.,-63.)]
	}
	for title in runs:
		for pt in runs[title]:
			var at=Levels.ground(pt.x,pt.y)
			var area=layout.at(at)
			check(area.id=="corridor" and area.title==title and layout.contains(pt) and on_floor(at) and walkable(at),title+" floor and route "+str(pt))
	for at in [Vector2(-25.7,-15.6),Vector2(16.2,-1.6),Vector2(17.,4.5),Vector2(17.,7.5),Vector2(17.,-35.6),Vector2(18.7,-51.4),Vector2(-16.,-61.6),Vector2(-6.,-61.6)]:
		check(passage(at,Vector3.BACK),"court threshold "+str(at))
	for at in [Vector2(-20.4,-22.),Vector2(9.5,-40.),Vector2(-4.4,-58.35)]:
		check(passage(at,Vector3.RIGHT),"cross-aisle "+str(at))
	var drum=preload("res://scripts/campaign/facility_clarifier.gd").CENTER
	for at in [drum,preload("res://scripts/campaign/facility_exhaust.gd").BANK]:
		var restored=Plant.safe_return(at)
		check(not free_at(Levels.seated(at)) and restored!=layout.SPAWN and walkable(restored),"resume outside new plant "+str(at))
	for i in 12:
		var pt=Levels.seated(drum)+Vector3.BACK.rotated(Vector3.UP,i*TAU/12.)*2.89
		check(Plant.safe_return(pt)==pt and walkable(pt),"continuous tank gallery "+str(i))

func machinery():
	var works=game.world.get_node("Floor07/FacilityJoinery")
	var drive=works.get_node("FilterHouse/Pressure")
	var fans=works.get_node("FanWalk/Extractors")
	var s=game.state
	var before=s.power_done
	var bypass=s.wing_relays.relay_pump
	var fan=fans.wheels[0].basis
	var idle=drive.paddle.basis
	s.power_done=true
	s.wing_relays.relay_pump=false
	await create_timer(.36).timeout
	check(not fan.is_equal_approx(fans.wheels[0].basis) and idle.is_equal_approx(drive.paddle.basis),"extractors run before bypass")
	var needle=drive.needle.basis
	s.wing_relays.relay_pump=true
	await create_timer(.42).timeout
	check(not idle.is_equal_approx(drive.paddle.basis) and not needle.is_equal_approx(drive.needle.basis),"bypass drives the sight glass and gauge together")
	s.wing_relays.relay_pump=bypass
	s.power_done=before

func sightlines():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): return
	var eye=Camera3D.new(); root.add_child(eye)
	eye.environment=p.camera.environment; eye.cull_mask=1; eye.fov=70; eye.near=.04
	game.hud.canvas.hide(); c.ui.hide()
	var frames={
		"admission":[Vector3(.31,1.62,10.58),Vector3(-4.4,1.41,5.31)],
		"counter":[Vector3(-3.283,1.62,8.31),Vector3(-3.287,1.51,5.92)],
		"pressure":[Vector3(.432,1.55,6.226),Vector3(-.272,1.421,2.87)],
		"threshold":[Vector3(-6.031,1.657,11.67),Vector3(-2.159,1.487,6.79)],
		"shaft":[Vector3(1.939,1.579,-3.8),Vector3(-1.,5.985,-6.49)],
		"other_side":[Vector3(-15.014,1.62,-16.286),Vector3(-12.031,1.576,-16.88)],
		"rotunda":[Vector3(1.57,1.6,-.15),Vector3(-1.,2.01,-6.)],
		"sorting":[Vector3(-24.36,1.62,-17.28),Vector3(-28.61,1.28,-20.87)],
		"freight":[Vector3(16.4,1.62,6.45),Vector3(17.25,1.5,11.75)],
		"water":[Vector3(17.14,1.58,-36.43),Vector3(14.56,2.01,-40.785)],
		"blowers":[Vector3(-16.44,1.55,-63.53),Vector3(-11.82,1.36,-61.1)],
		"transfer":[Vector3(9.23,1.62,-22.18),Vector3(18.,1.49,-24.)],
		"ward":[Vector3(26.21,1.62,-34.51),Vector3(29.7,1.51,-40.51)],
		"bed":[Vector3(27.37,1.62,-42.19),Vector3(31.42,1.14,-42.63)],
		"medical":[Vector3(11.51,1.62,-30.921),Vector3(10.716,1.246,-35.554)],
		"office":[Vector3(-8.01,1.62,-31.894),Vector3(-11.,1.27,-33.99)],
		"loading":[Vector3(-21.84,1.62,-13.39),Vector3(-14.1,1.3,-14.05)],
		"manifest":[Vector3(-15.417,1.62,-3.775),Vector3(-17.761,1.138,-6.378)],
		"hub":[Vector3(-3.52,1.62,-10.33),Vector3(-4.6,1.32,-12.7)],
		"dense":[Vector3(-12.56,1.62,-45.635),Vector3(-10.32,1.4,-44.4)],
		"switch":[Vector3(23.39,1.62,-14.63),Vector3(24.38,1.45,-16.4)],
		"pump":[Vector3(7.22,1.62,-55.313),Vector3(7.77,1.39,-58.653)],
		"timeclock":[Vector3(-18.444,1.584,-36.002),Vector3(-18.922,1.626,-37.535)],
		"office_switchboard":[Vector3(-11.983,1.572,-32.363),Vector3(-11.522,1.242,-33.793)],
		"personnel":[Vector3(-19.015,1.482,-33.427),Vector3(-18.,1.096,-34.95)],
		"form":[Vector3(-13.515,1.47,-31.809),Vector3(-17.928,.648,-33.427)],
		"tea_service":[Vector3(11.701,1.575,15.22),Vector3(14.759,1.422,18.141)],
		"tv_reader":[Vector3(15.918,1.463,17.491),Vector3(17.175,1.298,16.928)],
		"evening":[Vector3(14.536,1.36,18.257),Vector3(14.15,1.094,19.033)],
		"aisle":[Vector3(-20.923,1.573,-50.855),Vector3(-17.869,1.391,-51.592)],
		"miniature":[Vector3(-17.79,1.572,-51.349),Vector3(-17.993,1.479,-52.041)],
		"inventory":[Vector3(22.253,1.638,2.155),Vector3(24.001,1.027,4.268)],
		"phone_entry":[Vector3(23.18,1.58,-51.93),Vector3(22.53,1.54,-55.75)],
		"phone_one":[Vector3(38.357,1.595,-57.431),Vector3(38.556,1.555,-59.627)],
		"phone_five":[Vector3(48.482,1.594,-63.148),Vector3(50.777,1.587,-63.204)],
		"phone_voucher":[Vector3(22.176,1.42,-58.467),Vector3(22.756,1.066,-59.288)],
		"machine":[Vector3(5.923,1.417,-54.258),Vector3(4.214,1.091,-56.672)],
		"standby":[Vector3(12.246,1.582,-16.608),Vector3(16.764,1.113,-18.504)],
		"rain":[Vector3(4.726,1.581,-55.06),Vector3(9.014,2.081,-56.371)],
		"pool":[Vector3(6.765,1.502,-54.583),Vector3(7.808,3.526,-56.92)],
		"vacant":[Vector3(28.87,1.61,-42.644),Vector3(32.825,1.09,-41.93)],
		"curtain":[Vector3(28.162,1.632,-37.5),Vector3(31.19,1.28,-37.21)],
		"occupied":[Vector3(30.63,1.516,-38.17),Vector3(31.874,.761,-36.82)],
		"chiller":[Vector3(11.887,1.471,-32.683),Vector3(12.8,1.241,-34.072)],
		"going_down":[Vector3(1.64,1.64,-16.33),Vector3(6.38,1.66,-17.44)],
		"backflow":[Vector3(4.608,1.57,-15.974),Vector3(6.62,1.38,-17.879)],
		"drain_film":[Vector3(5.943,.604,-19.052),Vector3(6.517,.018,-19.371)],
		"valve_air":[Vector3(5.82,1.507,-17.84),Vector3(6.64,1.45,-17.53)],
		"a_bend":[Vector3(4.371,1.53,-16.19),Vector3(5.786,.09,-17.677)],
		"a_uphill":[Vector3(2.03,1.11,-18.44),Vector3(4.231,.044,-18.82)],
		"west_break":[Vector3(-8.94,1.04,-21.82),Vector3(-7.37,.39,-22.)],
		"west_surge":[Vector3(-8.94,1.04,-21.82),Vector3(-7.37,.39,-22.)],
		"west_rise":[Vector3(-10.39,.91,-21.72),Vector3(-12.86,.037,-22.07)],
		"west_held":[Vector3(-10.39,.91,-21.72),Vector3(-12.86,.037,-22.07)],
		"west_drain":[Vector3(-10.39,.91,-21.72),Vector3(-12.86,.037,-22.07)],
		"cross_landing":[Vector3(-1.36,1.64,-43.79),Vector3(2.277,1.66,-43.94)],
		"unit_lift":[Vector3(18.33,1.59,-44.8),Vector3(18.61,1.45,-48.45)],
		"staff":[Vector3(-71.4,1.597,-60.657),Vector3(-66.4,1.614,-59.653)],
		"depth":[Vector3(-71.62,1.609,-59.08),Vector3(-71.247,1.535,-61.30)],
		"return_run":[Vector3(64.1,1.59,-22.8),Vector3(79.82,1.97,-23.29)],
		"return_counter":[Vector3(74.684,1.612,-22.192),Vector3(78.149,1.473,-23.643)],
		"return_terminal":[Vector3(40.23,1.61,-23.726),Vector3(45.038,1.492,-22.896)],
		"return_slip":[Vector3(44.13,1.638,-23.082),Vector3(44.795,1.249,-23.01)],
		"return_double":[Vector3(43.851,1.62,-23.626),Vector3(45.173,1.549,-23.29)],
		"carriage":[Vector3(-16.41,1.62,-62.33),Vector3(-11.47,1.4,-64.933)],
		"breaker":[Vector3(-33.029,1.613,-52.029),Vector3(-35.424,1.498,-50.451)],
		"shadow":[Vector3(-35.026,1.638,-53.119),Vector3(-32.14,1.554,-47.943)],
		"extra_shadow":[Vector3(-34.619,1.622,-47.184),Vector3(-32.389,1.532,-46.07)],
		"stubs":[Vector3(-33.929,1.61,-57.693),Vector3(-33.617,1.453,-45.326)],
		"carbon":[Vector3(-30.77,1.615,-33.877),Vector3(-30.611,1.473,-30.80)]
	}
	var trace=game.world.imprint
	var stored=game.state.get("imprints",{}).duplicate(true)
	var observer=p.position
	var lanes={
		"backflow":Passage.MAIN,"drain_film":Passage.MAIN,"valve_air":Passage.MAIN,
		"a_bend":Passage.MAIN,"a_uphill":Passage.MAIN,
		"west_break":Passage.WEST,"west_surge":Passage.WEST,
		"west_rise":Passage.WEST,"west_held":Passage.WEST,"west_drain":Passage.WEST,
		"return_counter":Passage.RETURN,"return_run":Passage.RETURN,"staff":Passage.STAFF,
		"depth":Passage.STAFF,"shadow":Passage.PRINT,"extra_shadow":Passage.PRINT
	}
	for key in frames:
		game.state.imprints={"well":game.state.elapsed-6.,"copy":game.state.elapsed-4.} if key in ["shaft","other_side"] else stored
		if key in ["timeclock","office_switchboard","form","personnel"]: game.state.imprints={"payroll":game.state.elapsed-10.,"payee":game.state.elapsed-1.6}
		if key=="evening": game.state.imprints={"edition":game.state.elapsed-4.658}
		if key=="miniature": game.state.imprints={"call_slip":{"index":2,"at":game.state.elapsed-6.8,"seen":game.state.elapsed-2.1}}
		if key in ["rain","pool"]: game.state.imprints={"inversion":game.state.elapsed-5.682}
		if key in ["curtain","occupied"]: game.state.imprints={"first_bed":1,"drape":game.state.elapsed-(3.48 if key=="curtain" else 8.7)}
		if lanes.get(key,-1) in [Passage.MAIN,Passage.WEST]:
			var leg=lanes[key]
			game.state.imprints={"flight":leg}
			# Same low view, first with the bore at the foot, then under
			# the near handrail. Catch a subsequent crest on the turn.
			var age={"west_break":.46,"west_surge":.97,"a_bend":5.32}.get(key,7.)
			preload("res://scripts/campaign/safe07_relief.gd").open(game.state.imprints,4,leg,game.state.elapsed-age)
			var water=game.state.imprints.water
			if key in ["west_held","west_drain"]:
				water.stage=1
				water["touch"]=game.state.elapsed-2.
				water["stilled"]=water.touch
			if key=="west_drain":
				water.stage=2
				water["restored"]=game.state.elapsed-.693
		if key=="carriage": game.state.imprints={"train":game.state.elapsed-4.48,"clerk":p.avatar.appearance}
		if key in ["return_counter","return_run"]:
			game.state.imprints={"refund":{"at":game.state.elapsed-6.31,"step":1,"count":4}}
		if key in ["return_terminal","return_slip","return_double"]:
			game.state.imprints={"refund":{"step":3,"released":game.state.elapsed-3.4}}
			if key=="return_double": game.state.imprints.refund["claimed"]=game.state.elapsed-.55
		if key in ["staff","depth"]: game.state.imprints={"sounding":{"at":game.state.elapsed-29.,"readers":{p.peer_id:{"landings":10,"last":6,"arm":7,"steps":4,"arrived":game.state.elapsed-2.}}}}
		if key in ["shadow","extra_shadow"]: game.state.imprints={"negative":{"at":game.state.elapsed-6.8,"index":2,"dark":game.state.elapsed-4.5}}
		if key.begins_with("phone_"):
			var sample=SectionTest.Exchange.code(game.state)
			var t=game.state.elapsed
			game.state.imprints={"ring":{"at":t-8.,"lines":sample,"sent":sample,"turns":1,"strike":t-1.5,"reply":t-1.5}}
			if key=="phone_voucher": game.state.imprints.ring["closed"]=t-1.75
		if key.begins_with("phone_") or key.begins_with("return_") or lanes.has(key): p.position=Levels.place(frames[key][0])-Vector3.UP*1.617
		else: p.position=observer
		if lanes.has(key): Passage.enter(game.state,p,lanes[key])
		game.world.depth.spans.sync(game)
		eye.cull_mask=Passage.view(lanes[key]) if lanes.has(key) else 1
		eye.environment=p.camera.environment
		trace.previous=-INF
		trace.present(game)
		eye.position=Levels.place(frames[key][0]); eye.look_at(Levels.place(frames[key][1]))
		eye.make_current()
		for i in 5: await process_frame
		await record_view(eye,out,key)
	game.state.imprints=stored
	p.position=observer
	game.world.depth.spans.sync(game)
	var plan=preload("res://scripts/campaign/evacuation_plan.gd").new()
	plan.setup(game); root.add_child(plan)
	plan.size=Vector2(866,726)
	plan.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	for key in ["diagram","diagram2"]:
		if key=="diagram2":
			plan.zoom=2.5; plan.pan=Vector2(0,-370); plan.frame()
		await process_frame
		await record_view(eye,out,key)
	plan.free()
	eye.free()

func record_view(eye: Camera3D,out: String,key: String):
	await RenderingServer.frame_post_draw
	var pixels=root.get_texture().get_image()
	check(eye.current and pixels and not pixels.is_empty() and pixels.save_webp(out.path_join(key+".webp"),true,.95)==OK,"photo "+key)

func survey_maps(layout):
	var drawing=preload("res://scripts/campaign/safe07_facility_drawing.gd").survey(game.world)
	for kind in ["vessel","machine","well","conveyor"]:
		check(drawing.fittings.any(func(row):return row[2]==kind),"drawn from collision: "+kind)
	var car_gap=true
	for i in range(0,drawing.shell.size(),2):
		var a=drawing.shell[i]; var b=drawing.shell[i+1]
		if Geometry2D.segment_intersects_segment(a,b,Vector2(0.,18.),Vector2(0.,21.))!=null:
			car_gap=false
	check(car_gap and drawing.shell.size()==(layout.wall_segments.size()+29+7)*2,"lift alcove replaces the old wall on all plans")
	check(drawing.extent.end.x<32.+Levels.EXTERIOR and drawing.extent.position.y<=-69.65 and drawing.fittings.any(func(row):return row[2]=="switchroom"),"only the four-sided public exchange is on the survey")
	var bounds=game.monitoring.AREAS[1].grow(3.)
	var ink=PackedVector2Array()
	drawing.clip(drawing.partitions,bounds,ink)
	var contained=true
	for point in ink:
		if not bounds.grow(.001).has_point(point): contained=false
	check(contained and ink.size()>20,"radar crop includes internal partitions only inside its channel")

func free_at(place: Vector3) -> bool:
	collision.transform.origin=place+Vector3.UP*.87
	return game.get_world_3d().direct_space_state.intersect_shape(collision,1).is_empty()

func walkable(place: Vector3) -> bool:
	if not free_at(place): return false
	var cell=game.reachable_cell(place)
	return not game.nav.get_id_path(origin,cell).is_empty()

func on_floor(place: Vector3) -> bool:
	var probe=PhysicsRayQueryParameters3D.create(place+Vector3.UP*.24,place-Vector3.UP*.12,1)
	var hit=game.get_world_3d().direct_space_state.intersect_ray(probe)
	return not hit.is_empty() and absf(hit.position.y-place.y)<.035

func blocked(door) -> bool:
	var from=door.root.to_global(Vector3(1.25,.01,0.))
	return p.test_move(Transform3D(Basis.IDENTITY,from),door.root.to_global(Vector3(-1.25,.01,0.))-from)

func passage(at: Vector2,axis: Vector3) -> bool:
	var center=Levels.ground(at.x,at.y)+Vector3.UP*.01
	var from=center-axis*.52
	return walkable(center) and not p.test_move(Transform3D(Basis.IDENTITY,from),axis*1.04)

func face_at(place: Vector3,target: Vector3):
	p.position=place; p.last_safe=place; p.target_pos=place
	var delta=target-(place+Vector3.UP*1.64)
	p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	p.rotation.y=p.yaw; p.camera.rotation=Vector3(p.pitch,0,0); p.camera.position=Vector3.UP*1.64

func approach(id: String) -> bool:
	var target=game.world.targets[id].position
	var center=Vector2i(roundi(target.x*2.),roundi(target.z*2.))
	for dx in range(-5,6):
		for dz in range(-5,6):
			var cell=center+Vector2i(dx,dz)
			var place=Levels.ground(cell.x*.5,cell.y*.5)
			if not game.nav.is_in_boundsv(cell) or game.nav.is_point_solid(cell): continue
			if game.world.layout.at(place).id=="holding": continue
			var gap=Vector2(place.x-target.x,place.z-target.z).length()
			if gap<.75 or gap>2.65 or not free_at(place): continue
			face_at(place,target)
			if not game._near(p,id,3.) or p.aim_target()!=id: continue
			if not game.nav.get_id_path(origin,cell).is_empty(): return true
	return false

func rays(door,opened: bool) -> bool:
	for step in [-.40,-.18,0.,.18,.40]:
		var a=door.root.to_global(Vector3(.8,1.25,door.opening_width*step))
		var b=door.root.to_global(Vector3(-.8,1.25,door.opening_width*step))
		if game.clear_line(a,b)!=opened: return false
	return true

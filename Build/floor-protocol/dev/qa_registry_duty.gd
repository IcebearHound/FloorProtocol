extends "res://dev/qa_registry_interface.gd"
## Run with FLOOR_PROTOCOL_QA_DIR and an isolated profile. Send the same
## mouse and key events as the player; don't call knock() or choose().
var stage
var beats=[]

func open_office():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or DisplayServer.get_name()=="headless":
		quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.position=Vector2i(-12000,-12000); root.size=Vector2i(1440,900)
	Engine.max_fps=60
	# The collision baker creates a stage without building the visual room.
	var before=Node.get_orphan_node_ids().size()
	var shell=preload("res://scripts/menu_stage.gd").new()
	shell.free()
	check(Node.get_orphan_node_ids().size()==before,"a stage used for baking leaves no detached room nodes")
	game=Session.new(); root.add_child(game)
	await frames(3)
	root.position=Vector2i(-12000,-12000)
	game.campaign.model.save_path="user://qa-registry-story.json"
	game.pointer=Pointer.new(); game.pointer.setup(game); game.pointer.focused=true; game.pointer.engaged=true
	stage=game.menu_stage
	stage.door.struck.connect(func(uv,reply,extra):
		beats.append({"at":stage.time,"point":uv,"reply":reply,"extra":extra}))
	await settle(.68)

func run():
	await open_office()
	check(stage.scene.find_children("*Window*","",true,false).is_empty(),"no main room windows or bars")
	check(stage.door.visitor.get_viewport()==root and stage.door.visitor.layers==stage.RENDER_LAYER,"the visitor is occluded by the room, not a second camera")
	await shot("01-night")
	await key(KEY_DOWN); await frames()
	check(stage.buttons.network.has_focus() and stage.buttons.network.marked,"the first arrow moves from Start past a locked save")
	await key(KEY_UP); await frames()
	check(stage.buttons.new.has_focus() and stage.buttons.new.marked,"Start is selected again")
	game.horror_fx=false; await frames()
	check(stage.door.visitor.material_override.get_shader_parameter("seconds")==0.,"the effects setting stops the relief's movement")
	game.horror_fx=true; await frames()
	check(stage.door.visitor.material_override.get_shader_parameter("seconds")>0.,"motion returns without a scene rebuild")
	await rhythm()
	await desk()
	await views()
	await sheets()
	print("DUTY ROOM: ",checks.size()," checks, failures=",failures.size())
	var report=FileAccess.open(output.path_join("duty.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"failures":failures,"checks":checks,"beats":beats},"  "))
	report.close()
	if not failures.is_empty(): quit(1); return
	game.request_quit()

func settle(seconds: float):
	var until=stage.time+seconds
	while stage.time<until: await process_frame

func key(code: Key):
	for down in [true,false]:
		var ev=InputEventKey.new()
		ev.keycode=code; ev.physical_keycode=code; ev.pressed=down
		root.push_input(ev,true)
		await process_frame

func move(at: Vector2):
	var ev=InputEventMouseMotion.new()
	ev.position=at; ev.global_position=at
	root.push_input(ev,true)

func click(control: Control):
	move(control.get_global_rect().get_center())
	await process_frame
	await super.click(control)

func tap(at: Vector2):
	move(at)
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.position=at; ev.global_position=at; ev.button_index=MOUSE_BUTTON_LEFT; ev.pressed=down
		root.push_input(ev,true)
		await process_frame

func leaf(uv: Vector2) -> Vector2:
	return stage.camera.unproject_position(stage.to_global(stage.door.point_at(uv)))

func rhythm():
	var door=stage.door
	var p=Vector2(.46,.48)
	move(leaf(p)); await settle(.31)
	check(stage.hover=="door" and stage.props.pick(leaf(p))=="door","the hinged leaf takes a real screen ray")
	check(door.under(stage.camera,leaf(p)).distance_to(p)<.003,"knock coordinates follow the moving leaf")
	await shot("02-door")
	await tap(leaf(p))
	await settle(.2)
	await key(KEY_E)
	await settle(.34)
	await click(stage.atmosphere.actions[1])
	check(door.taps.size()==3,"door, E and its keycap play the same phrase")
	await settle(2.92)
	check(beats.size()==7 and beats.back().extra and door.response,"the answer adds exactly one unplayed beat")
	if beats.size()==7:
		var mirrored=true
		var timed=true
		for i in 3:
			var note=beats[i]; var echo=beats[i+3]
			mirrored=mirrored and echo.reply and echo.point.distance_to(Vector2(1.-note.point.x,note.point.y))<.001
			timed=timed and absf((note.at-beats[0].at)-(echo.at-beats[3].at))<.10
		check(mirrored and timed,"the reply mirrors both position and rhythm")
	check(door.openness>.92 and door.visitor.visible and stage.hint.text.contains("第四声"),"three knocks bring the visitor to Door 07")
	check(door.chain[0].position.distance_to(door.chain[-1].position)>.89,"the chain tightens against the stop")
	await shot("03-fourth")
	await settle(4.25)
	check(door.openness<.04 and not door.visitor.visible,"the visitor retreats completely")
	await click(stage.buttons.lamp); await settle(.87)
	check(not stage.props.lamp_on and door.visitor.visible and door.openness>.62,"turning off the lamp draws her back")
	await shot("04-dark-reveal")
	await click(stage.buttons.lamp); await settle(1.95)
	check(stage.props.lamp_on and door.openness<.04,"the room recovers")
	await key(KEY_E); await settle(1.68)
	check(not door.response and beats.size()==10 and beats.back().extra,"a single tap still earns one extra knock")
	await key(KEY_E); await click(stage.buttons.settings); await settle(.52)
	check(game.hud.modal=="settings" and door.taps.is_empty() and not door.visitor.visible,"a modal cancels every pending reply")
	await key(KEY_ESCAPE); await settle(.55)
	check(game.hud.modal=="" and beats.size()==11,"no delayed sound after closing settings")

func desk():
	var spot=stage.camera.unproject_position(stage.to_global(stage.desk.top(1.18,.38)))
	move(spot); await settle(.65)
	check(stage.hover=="desk" and stage.props.highlights.get_shader_parameter("cursor_uv").is_equal_approx(spot/root.get_visible_rect().size),"moving over the desk places the glint under the pointer")
	await shot("05-lamplight")
	for prop in ["lamp","mug","pen","clock","keys","notice"]:
		var marker=stage.buttons[prop]
		var pos=marker.get_global_rect().get_center()
		move(pos); await settle(.3)
		check(stage.pointer_target(marker.get_global_rect().get_center())==prop,prop+" marker stays on target")
		await click(marker)
		await settle(.51)
		check(stage.props.interactions.has(prop),prop+" is interactive")
		if prop=="lamp":
			check(not stage.props.lamp_on and stage.door.openness>.42,"the lamp changes the visitor's distance")
			await shot("06-dark")
			await create_timer(.28).timeout
			await click(marker); await settle(.56)
			check(stage.props.lamp_on,"the desk lights back up")
		elif prop=="keys":
			check(stage.hint.text.contains("709") and stage.door.last_rattle>stage.time-1.,"the red key tag rings and reveals its number")
		elif prop=="pen":
			check(stage.desk.autograph.text==game.display_name,"the signature uses only the in-game name")
			await shot("07-pen")
		elif prop=="notice":
			await shot("08-rules")
			await key(KEY_ESCAPE); await settle(.53)

func views():
	await key(KEY_V); await settle(.71)
	check(stage.navigation.exploring and not stage.navigation.panel.visible,"V opens the whole room")
	for prop in ["clock","cabinet","pen","lamp","mug","chair"]:
		var projected=stage.camera.unproject_position(stage.object_labels.marker_world(stage,prop))
		check(stage.buttons[prop].get_global_rect().get_center().distance_to(projected)<32.,prop+" marker follows the wide shot")
	check(stage.buttons.door.has_focus() and stage.hover=="door","V starts keyboard exploration on the door")
	await key(KEY_RIGHT); await frames()
	check(stage.hover!="door" and stage.hover!="continue" and stage.object_labels.entries[stage.hover].has_focus(),"arrows move onto a nearby unlocked label")
	await shot("09-wide")
	var cabinet=stage.buttons.cabinet
	move(cabinet.get_global_rect().get_center()); await settle(.32)
	var action=cabinet.get_global_transform()*cabinet.detail.get_center()
	move(action); await frames(2)
	check(stage.hover=="cabinet" and cabinet.hot,"moving onto its verb keeps the drawer selected")
	await tap(action); await settle(1.24)
	check(stage.drawer_inspecting and stage.props.drawer_open,"the original drawer opens")
	check(stage.object_labels.entries.values().filter(func(b): return b.visible).size()==2,"only two files are labelled inside the drawer")
	await shot("10-drawer")
	move(stage.camera.unproject_position(stage.props.center("identity"))); await frames()
	check(stage.hover=="identity","hover on the physical personnel file reveals its label")
	await click(stage.room_buttons.identity); await settle(.66)
	var back=game.hud.menu_controls.get_node_or_null("DeskForm/Return")
	check(stage.page=="identity" and is_instance_valid(back) and back.text=="返回抽屉","the personnel form knows it was opened from the drawer")
	if is_instance_valid(back):
		await click(back); await settle(.66)
		for file in ["identity","modes"]:
			move(stage.camera.unproject_position(stage.props.center(file))); await frames()
			check(stage.drawer_inspecting and stage.hover==file and stage.room_buttons[file].is_visible_in_tree(),file+" still responds after the form is closed")
	await key(KEY_ESCAPE); await settle(1.24)
	check(not stage.drawer_inspecting and stage.navigation.exploring,"Escape backs out one level")
	await click(stage.buttons.tv); await settle(.8)
	check(stage.tv_gallery.active and game.hud.modal=="cg","the TV still opens the gallery")
	await key(KEY_ESCAPE); await settle(1.25)
	await key(KEY_TAB); await settle(.64)
	check(not stage.navigation.exploring and stage.buttons.new.has_focus(),"Tab restores focus to the rail")
	await key(KEY_DOWN); await frames()
	check(stage.buttons.network.has_focus(),"keyboard skips a locked save")
	await key(KEY_UP); await frames()
	check(stage.buttons.new.has_focus(),"keyboard moves back to Start")
	for dimensions in [Vector2i(1280,720),Vector2i(1920,810),Vector2i(1024,768)]:
		root.size=dimensions; await frames()
		move(stage.buttons.modes.get_global_rect().get_center()); await settle(.56)
		check(root.get_visible_rect().encloses(stage.buttons.exit.get_global_rect()),"exit fits at "+str(dimensions))
		check(stage.hover=="modes" and stage.buttons.modes.marked,"the painted selection follows hover at "+str(dimensions))
		var aspect=stage.navigation.panel.get_global_transform().get_scale()
		check(absf(aspect.x-aspect.y)<.01,"the title retains its aspect ratio at "+str(dimensions))
		await shot("11-"+str(dimensions.x))
	root.size=Vector2i(1440,900); await frames()
	await click(stage.atmosphere.actions[0]); await settle(.62)
	check(stage.navigation.exploring,"the V keycap is clickable")
	await click(stage.atmosphere.back); await settle(.55)
	check(not stage.navigation.exploring,"the Esc keycap is clickable")

func sheets():
	await click(stage.navigation.panel.seal); await settle(.61)
	check(stage.page=="notice","the red night stamp opens the notice")
	await key(KEY_ESCAPE); await settle(.63)
	for action in ["identity","modes","exit"]:
		await click(stage.buttons[action]); await settle(.66)
		check(stage.page==action,action+" opens")
		if action=="exit" and stage.page=="exit":
			var relief=game.hud.menu_controls.get_node("DeskForm/NextShift")
			check(relief.visible_ratio<.5,"the next shift is initially unsigned")
			await settle(1.25)
			check(relief.visible_ratio==1. and relief.text==game.display_name,"the next name signs itself")
		await shot("12-"+action)
		if action=="identity" and stage.page==action:
			var form=game.hud.menu_controls.get_node("DeskForm")
			check(form.portrait.texture!=null and form.get_node("EmployeeName").max_length==16,"identity shows the current portrait and name field")
			await click(form.get_node("Appearance")); await settle(.25)
			check(game.hud.modal=="cast","the portrait selector is reachable from the form")
			await key(KEY_ESCAPE); await settle(.33)
			check(game.hud.modal=="" and form.is_visible_in_tree(),"the selector returns to the form")
		await key(KEY_ESCAPE); await settle(.53)
		check(stage.page=="" and stage.buttons.new.visible,action+" returns to the same room")

extends SceneTree
## The F6 preview now boots the campaign itself. Use the real cabin,
## controls and controller instead of a second, obsolete preview rig.
var checks=[]
var failures=[]
func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label})
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
	return ok

func finish(game):
	var dest=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var path="res://qa/v090-neighborhood-lift.json" if dest.is_empty() else dest.path_join("v090-neighborhood-lift.json")
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"  "))
	print("NEIGHBORHOOD_LIFT ",checks.size()," checks ",failures.size()," failures")
	if failures.is_empty(): game.request_quit()
	else: quit(1)

func run():
	root.unfocusable=true
	var preview=load("res://scenes/neighborhood/playtest.tscn").instantiate()
	root.add_child(preview)
	var game=preview.get_child(0)
	var c=game.campaign
	var deadline=Time.get_ticks_msec()+240000
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if c.active and not game.campaign_loading.busy: break
	if not check(c.active and not game.campaign_loading.busy and c.elevator.present(),"campaign preview finishes loading its own residential lift"):
		finish(game); return
	game.pointer=FieldPointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	var lift=c.elevator
	var rig=c.map.get_node("ResidentialElevator")
	var p=game.local_player
	var levels=lift.heights()
	var basis=lift.cabin_basis()
	var origin=c.ORIGIN+lift.center()
	var landing=int(c.public.elevator.floor)
	check(levels.size()==7 and landing==0,"native seven-floor lift starts in the lobby")
	p.position=origin+Vector3.UP*(levels[landing]+.05); p.target_pos=p.position
	p.last_safe=p.position; p.velocity=Vector3.ZERO; p.yaw=0.
	for i in 10: await physics_frame
	c.open_panel("lift_control")
	await process_frame
	if not check(c.panel.visible and is_instance_valid(lift.controls) and lift.controls.stops.size()==levels.size(),"cabin uses the live seven-stop control panel"):
		finish(game); return
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp(folder.path_join("cabin.webp"),true,.91)
	lift.controls.stops[1].pressed.emit()
	if not check(c.model.data.elevator.queue==[1],"second-floor button dispatches exactly one stop"):
		finish(game); return
	check(not c.panel.visible and not game.ui_block,"accepting the floor puts the controls away and restores movement")
	var walked=false; var tracked=true; var gates=true
	var deck=rig.get_node("Car")
	for i in 500:
		await physics_frame
		if p.lift_riding:
			var before=p.lift_offset
			lift.move_passenger(p,Vector2.RIGHT if i<20 else Vector2.LEFT if i<40 else Vector2.ZERO,1./60.)
			walked=walked or p.lift_offset.distance_to(before)>.001
			tracked=tracked and absf(p.position.y-deck.global_position.y)<.015 and absf(p.lift_offset.x)<=lift.WALK_LIMIT.x+.0001
		if c.public.elevator.phase=="moving":
			for n in levels.size(): gates=gates and rig.get_node("Landing%d/ClosedGate"%n).collision_layer==1
		if int(c.public.elevator.floor)==1 and c.public.elevator.phase=="idle": break
	check(walked and tracked and gates,"passenger can walk in the moving car; all landing gates stay shut in transit")
	check(c.public.elevator.floor==1 and c.public.elevator.phase=="idle" and not p.lift_riding and rig.get_node("Landing1/ClosedGate").collision_layer==0,"second-floor doors open and release passenger")
	# Walk off the moving floor and back across the real threshold.
	p.set_physics_process(false)
	for i in 100:
		await physics_frame
		var lateral=lift.local_offset(p.position).x
		p.velocity=basis*Vector3(-lateral*3.,-.5,1.8); p.move_and_slide()
		if lift.local_offset(p.position).z>2.2: break
	var at=lift.local_offset(p.position)
	check(at.z>2.1 and absf(at.y-levels[1])<.24,"crossed the actual gallery landing: "+str(at))
	for i in 110:
		await physics_frame
		p.velocity=basis*Vector3(0,-.5,-1.8); p.move_and_slide()
		if lift.local_offset(p.position).z<.2: break
	p.velocity=Vector3.ZERO; p.set_physics_process(true)
	check(lift.inside(p,.05),"walk back into upstairs cabin")
	lift.request(1,"0","lift_control")
	for i in 620:
		await physics_frame
		if c.public.elevator.floor==0 and c.public.elevator.phase=="idle": break
	check(c.public.elevator.floor==0 and c.public.elevator.phase=="idle" and absf(p.position.y-origin.y-levels[0])<.12 and not p.lift_riding,"return trip releases passenger on lobby floor")
	if failures.is_empty(): await night_shift(game,c,lift,p)
	finish(game)

class FieldPointer extends "res://scripts/pointer_policy.gd":
	func gameplay(): return true
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false

func pace(count: int=1):
	for i in count: await physics_frame

func key(game,code: int):
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		game._input(event)

func click(cap: Button):
	var at=cap.get_global_transform_with_canvas()*(cap.size*.5)
	var motion=InputEventMouseMotion.new()
	motion.position=at
	root.push_input(motion,true)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=at
		root.push_input(event,true)

func shot(tag: String):
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp(folder.path_join(tag+".webp"),true,.96)

func night_shift(game,c,lift,p):
	var door=lift.landing_door
	if not check(is_instance_valid(door),"the seventh landing owns a separate partition"):return
	lift.request(1,"knock",door.KEY)
	check(door.door.taps.is_empty(),"a knock from the lobby cannot reach the duty door")
	var before=c.public.get("dialogue_serial",0)
	lift.request(1,"bell","lift_call_0")
	check(before==c.public.get("dialogue_serial",0),"an outside button cannot speak into the cabin")
	p.yaw=-PI*.5;p.pitch=0.
	await pace(8)
	if not check(c.aim()=="lift_control","the mounted brass plate remains the control target"):return
	key(game,KEY_E)
	await pace(6)
	if not check(c.panel.visible and is_instance_valid(lift.controls.bell),"E exposes seven controls and one real intercom"):return
	await shot("panel")
	click(lift.controls.bell)
	await pace(6)
	if not check(not c.panel.visible and c.public.elevator.queue.is_empty() and c.public.elevator.has("intercom"),"clicking the bell answers without moving the car"):return
	lift.request(1,"bell","lift_control")
	check(c.public.dialogue_serial==before+2,"no double dial or duplicate conversation while the lamp is on")
	for i in 46:
		if is_instance_valid(c.dialogue_audio.current_voice) and c.dialogue_audio.current_voice.active:break
		await pace(2)
	var voice=c.dialogue_audio.current_voice
	if not check(is_instance_valid(voice) and voice.active and voice.positional and voice.player.playing and voice.player.stream==lift.Line.TAKES[lift.Line.INTRO],"the mounted speaker plays Zhou through the live dialogue bus"):return
	await shot("call")
	key(game,KEY_E);await pace(4)
	key(game,KEY_7)
	if not check(not c.panel.visible and 6 in c.model.data.elevator.queue,"a floor can be keyed while listening"):return
	var midway=false
	for i in 1230:
		await physics_frame
		if c.public.elevator.phase=="moving" and not midway and lift.carrier.face.at==2:
			midway=true
			check(lift.carrier.face.lit==64 and lift.carrier.face.direction==1 and lift.carrier.plates[6][0].text=="3F ↑" and lift.carrier.plates[6][2].text=="3F ↑","live passage, direction and request lamps agree inside and out")
			check(is_instance_valid(c.dialogue_audio.current_voice) and c.dialogue_audio.current_voice.active and c.dialogue_audio.current_voice.player.global_position.distance_to(c.targets.lift_control.global_position)<.22,"audio follows the car rather than the lobby")
			await shot("travel")
		if c.public.elevator.phase=="idle" and c.public.elevator.floor==6:break
	if not check(midway and c.public.elevator.floor==6 and not c.public.elevator.has("intercom"),"the lift reaches its seventh landing and the call ends"):return
	p.yaw=PI
	await pace(6)
	await shot("first_light")
	check(not c.public.evidence.has("lift_reflection"),"arriving alone does not award an unseen clue")
	p.yaw=-PI*.5
	await pace(7)
	key(game,KEY_E);await pace(4)
	if not check(c.panel.visible,"the intercom is still in reach upstairs"):return
	click(lift.controls.bell)
	await pace(5)
	check(c.public.dialogue_log.back().text==lift.Line.MIRROR,"the seventh-floor reply depends on the actual stop")
	# The previous walk stops near the threshold, not the plane's
	# centre line. Aim through the pane rather than into the panelling.
	var silver=lift.silver
	var ray=p.global_position.direction_to(silver.to_global(silver.FRAME))
	p.yaw=atan2(-ray.x,-ray.z)
	p.pitch=-.055
	await pace(27)
	check(silver.sees_panel(p,silver.carrier),"the sightline crosses the real glass after the walk")
	var passer=silver.passenger
	if not check(is_instance_valid(passer) and passer.visible and silver.developed and silver.camera.current,"a second passenger appears in the live reflection"):return
	var hidden=true
	for mesh in passer.find_children("*","MeshInstance3D",true,false):
		hidden=hidden and not (mesh.layers&p.camera.cull_mask) and (mesh.layers&silver.camera.cull_mask)!=0
	check(hidden,"the visitor cannot leak out of the silver into the normal camera")
	await shot("someone")
	await pace(146)
	check(not passer.visible and c.public.evidence.has("lift_reflection"),"holding the gaze releases him and records a single sighting")
	await shot("blank")
	p.pitch=0.
	# A second press with the memory committed must change the speaker.
	for i in 170:
		if not c.public.elevator.has("intercom"): break
		await pace(2)
	p.yaw=-PI*.5
	await pace(8)
	key(game,KEY_E);await pace(4)
	if not check(c.panel.visible and not lift.controls.face.busy,"the handset releases after the first warning"):return
	click(lift.controls.bell)
	await pace(5)
	check(c.public.dialogue_log.back().text==lift.Line.AGAIN,"someone else answers after the mirror has cleared")
	p.yaw=PI
	# Use the same swept character and cross the open landing to 07.
	p.set_physics_process(false)
	for i in 205:
		await physics_frame
		var current=lift.local_offset(p.position)
		if current.z>=4.1:break
		p.velocity=lift.cabin_basis()*Vector3(-current.x*3.,-.5,2.1)
		p.move_and_slide()
	p.velocity=Vector3.ZERO
	p.set_physics_process(true)
	await pace(6)
	if not check(c.aim()==door.KEY and c.actions.hints(c.aim()).contains("敲门"),"the partition is within reach after leaving the car"):return
	await shot("door")
	for n in 3:
		key(game,KEY_E)
		check(door.door.taps.size()==n+1 and door.telltales[n].emission_energy_multiplier>1.,"one contact for tap "+str(n+1))
		await pace(12 if n==0 else 26 if n==1 else 1)
	for i in 121:
		if door.door.response:break
		await pace(2)
	check(door.door.response and door.chime.playing and not door.ready_for_tap(),"the extra reply shakes the chain and stops new knocks")
	await pace(48)
	check(door.door.visitor.visible and door.door.openness>.84,"the fourth beat opens a gap onto a visitor")
	await shot("chain")
	await pace(145)
	check(not lift.carrier.plates[6][2].double_sided,"no reversed floor digits shine through the inside of the door")
	check(door.print_index==6 and door.wet.get_shader_parameter("linger")>.9,"the trail reaches the car after the extra beat")
	p.yaw=0.
	p.pitch=-.55
	await pace(8)
	await shot("the_way_back")
	check(c.public.evidence.has("duty_fourth"),"the reply has a permanent record without advancing the itinerary")

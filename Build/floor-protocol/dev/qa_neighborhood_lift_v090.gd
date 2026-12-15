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
	for i in 3600:
		await process_frame
		if c.active and not game.campaign_loading.busy: break
	if not check(c.elevator.present(),"campaign preview finishes loading its own residential lift"):
		finish(game); return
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
	finish(game)

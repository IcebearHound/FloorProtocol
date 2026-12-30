extends "res://dev/qa_hallway_hud.gd"
## Start through the actual loading pipeline. Project later story beats in
## this isolated room to inspect task transitions without granting any items.
var marks

func settle(tag: String):
	for i in 14: await process_frame
	var route=c.handbook.navigation_route()
	print("DIAL ",tag," key=",c.handbook.destination()," status=",route.status," goal=",c.goal_text()," marks=",marks.marker_labels.map(func(l):return l.text)," meters=",route.get("distance",0.)," legs=",route.path.size()," hud=",c.objective_hud.size)
	if not route.path.is_empty(): print("NEXT ",Array(route.path.slice(0,4)).map(func(at):return at-p.global_position)," target=",route.goal-p.global_position)
	await floor_test.shot(tag)

func drill():
	for control in c.objective_hud.get_parent().get_children():
		if control.get_script()==preload("res://scripts/campaign/world_markers.gd"): marks=control
	if not check(is_instance_valid(marks),"neighborhood route guide"): return
	await settle("opening")
	var dial=c.instrument
	if not check(dial.mode=="phone" and marks.marker_labels.is_empty(),"first action is on the phone, not a world anchor"): return
	c.handbook.tracked_place="home_door"
	await settle("front")
	var at=p.global_position; var start_yaw=p.yaw; var pitch=p.pitch
	var route=c.handbook.navigation_route()
	if not check(dial.mode=="walk" and dial.meters==roundi(route.distance) and dial.meters>at.distance_to(route.goal)+4.,"path to the front door goes downstairs"): return
	if not check(marks.marker_labels.is_empty() and "下楼" in dial.place,"one bearing, no competing crow-flight hint"): return
	# Hide a straight line to my pin through the floor, but keep another
	# player's request for help and the original task after switching back.
	var landing=c.map.to_local(route.goal)
	var me=str(game.multiplayer.get_unique_id())
	c.map_pins[me]={"x":landing.x,"z":landing.z,"name":"我"}
	c.handbook.map_route_mode="pin"
	await step_frames(4)
	check(dial.pin and dial.mode=="walk" and marks.marker_labels.is_empty(),"own map pin only has one direction at a bend")
	c.map_pins["21"]={"x":landing.x+3.,"z":landing.z,"name":"小林"}
	c.handbook.map_route_mode="task"
	await step_frames(4)
	check(not dial.pin and marks.marker_labels.size()==1 and "小林" in marks.marker_labels[0].text,"other resident's pin survives switching back")
	c.map_pins.erase(me); c.map_pins.erase("21")
	var original=dial.heading
	p.apply_mouse_look(Vector2(.95,0)/game.sensitivity)
	await step_frames(3)
	if not check(absf(wrapf(original-.95-dial.heading,-PI,PI))<.02,"bearing rotates against actual free look"): return
	p.apply_mouse_look(Vector2(-.95,0)/game.sensitivity)
	await step_frames(3)
	p.apply_mouse_look(Vector2(dial.heading,0)/game.sensitivity)
	await step_frames(4)
	check(dial.turn=="直行" and not dial.needle.visible and dial.readout.visible,"forward is an instruction, not an upward pointer")
	await floor_test.shot("straight")
	for look_pitch in [1.1,-1.1,pitch]:
		p.apply_mouse_look(Vector2(0,p.pitch-look_pitch)/game.sensitivity)
		await step_frames(3)
		check(dial.turn=="直行","looking up or down leaves the walk direction alone")
	await walk_downstairs(dial)
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	p.global_position=at
	p.apply_mouse_look(Vector2(p.yaw-start_yaw,p.pitch-pitch)/game.sensitivity)
	c.handbook.tracked_place=""
	var f=c.public.five_day
	f.done={"wifi_check":true}
	await settle("receipt")
	f.event="D1-02"; f.done={}
	await settle("aunt")
	check(dial.mode=="phone" and dial.prompt.is_empty() and marks.marker_labels.is_empty(),"later SMS shows a phone key, not a landline")
	c.public.day=4; f.event="D4-02"; f.done={"pickup":true,"board_latch":true,"board_east":true,"board_north":true}
	f.world.preparation={"boarding":{"latch":true,"east":true,"north":true},"board_kits":7}
	var boards=c.five_day.preparation.boarding
	boards.visuals()
	await settle("repair")
	check(dial.stops==[[2,8],[1,2]] and c.task_progress_bar.visible,"three occupied scales, separate windows and latches")
	for site in boards.TASKS.map(func(id):return "five_board_"+id)+c.five_day.preparation.surveillance.required().map(func(id):return "camera_"+id):
		c.handbook.tracked_place=site
		route=c.handbook.navigation_route()
		check(route.status=="ready" and route.path[-1].distance_to(route.goal)<=.65,"reachable approach: "+site)
	c.handbook.tracked_place="five_board_west"
	c.handbook.tracked_event="D4-02"
	route=c.handbook.navigation_route()
	if route.status=="ready":
		await aim_at(route.path[-1],"five_board_west")
		await settle("window")
		check(c.aim()=="five_board_west" and c.Reach.accessible(p,c.targets.five_board_west),"actual camera hits west glass from the reachable side of the bed")
		check(boards.labels.west.visible and not boards.labels.west is Label3D and not boards.labels.east.visible,"only unfinished panes carry tape")
		f.holds.board_west={"actor":p.peer_id,"progress":.58,"station":"board_west"}
		await settle("partial")
		check(c.icon_hints.work.get("id","")=="board_west" and c.icon_hints.work.progress>0 and c.prompt.text.count("[ 按住 E ]")==1 and not c.interaction_indicator.visible and c.task_progress_bar.is_visible_in_tree() and c.instrument.has_diagram(),"one native hold command with progress; physical counts stay visible")
		f.holds.erase("board_west")
		# The count updates once; no second completion card over the native strip.
		for id in boards.Flow.circuit("board_west"):
			f.world.preparation.boarding[id.trim_prefix("board_")]=true
			f.done[id]=true
			f.world.preparation.board_kits-=1
		await step_frames(2)
		check(c.icon_hints.work.is_empty() and not c.interaction_indicator.visible,"completed work leaves no duplicate action or completion card")
		await create_timer(1.05).timeout
		await settle("shut")
		check(c.objective.visible and not c.interaction_indicator.visible and dial.stops==[[5,8],[1,2]],"completed circuit clears the reticle and advances the count")
		check(dial.place.is_empty() and "北窗" in c.objective.text,"the next pane is named only once")
		check(not boards.labels.west.visible and c.targets.five_board_west.collision_layer==0 and boards.boards.west.get_child(0).get_child(1).collision_layer==1,"fitted timber takes over; the action leaves the ray")
	c.handbook.tracked_place=""
	c.public.day=3; f.event="D3-04"; f.done={"arrive":true}; f.gate_remaining=18.8
	await settle("gate")
	check(c.instrument.remaining==19 and c.title.text.ends_with("00:19"),"remaining time rounds up, no early zero")
	c.public.day=5; f.event="D5-06"; f.done={"press":true}
	f.injury={"actor":21}
	f.pressure=71.
	f.world.hatch_struggle={"grabbed":true,"escape":{"phase":1,"progress":.75},"pressed_pads":1}
	await settle("grasp")
	check(c.hatch_meter.is_visible_in_tree() and c.hatch_meter.patient=="同伴" and c.hatch_meter.struggle==1.5 and not c.task_progress.visible,"observer sees the other resident's three-notch struggle instead of a task bar")

func step_frames(n):
	for i in n: await process_frame

func walk_downstairs(dial):
	var start=p.global_position
	var last=start; var stuck=0; var visited=false
	for frame in 600:
		var diff=c.targets.home_door.global_position-p.global_position
		if absf(diff.y)<2. and Vector2(diff.x,diff.z).length()<1.75: break
		if dial.mode!="walk": break
		var door=c.aim()
		if door.begins_with("interior_Door") and not c.model.flag(door+"_open"):
			Input.action_release("forward")
			await floor_test.shot("passage")
			await tap(KEY_E); await step_frames(26)
			if not check(c.model.flag(door+"_open"),"E opens the door in the route"): return
			continue
		p.apply_mouse_look(Vector2(dial.heading,p.pitch+.15)/game.sensitivity)
		Input.action_press("forward")
		await process_frame
		if not visited and p.global_position.y<start.y-1.1:
			visited=true
			await floor_test.shot("descent")
		if p.global_position.distance_to(last)>.25:
			stuck=0; last=p.global_position
		else: stuck+=1
		if stuck>30:
			for j in p.get_slide_collision_count():
				var wall=p.get_slide_collision(j)
				print("STALLED ",wall.get_collider().get_path()," at ",p.global_position-start," heading=",dial.heading)
			break
	Input.action_release("forward")
	await settle("end")
	print("WALK result=",p.global_position-start," aim=",c.aim()," mode=",dial.mode)
	check(visited and p.global_position.distance_to(c.targets.home_door.global_position)<2.7,"walk from bedroom to entry using the needle and E")

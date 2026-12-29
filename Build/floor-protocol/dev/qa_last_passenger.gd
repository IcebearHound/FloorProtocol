extends "res://dev/qa_transfer_station.gd"
## Start on the original dawn save, not a mock crew. Move the camera through
## normal look input; the host still decides recognition, movement and time.
func physical(task_id: String,move_to_station: bool=true) -> bool:
	if c.public.five_day.event=="E-02" and task_id=="answer":
		await save_checkpoint("before-call")
		var e=c.five_day.evacuation
		var s=e.state()
		if e.Call.phase(c.public.five_day,c.public.total_time)=="incoming":
			if not check(not e.guard("E-02","answer",1).is_empty(),"a generic compare cannot skip the call"): return false
			if c.five_day.request_context(1,"station_phone").is_empty():
				c.request("five_evac_line","invite","station_phone")
				if not check(not s.has("line"),"a remote party member cannot accept the call from elsewhere"): return false
	if c.public.five_day.event=="E-02" and task_id=="terminal":
		await save_checkpoint("after-call")
	return await super.physical(task_id,move_to_station)

func move_paper(passenger:Control,drop:Vector2):
	var start=passenger.rest()
	for i in 7:
		var at=passenger.get_global_transform_with_canvas()*(start.lerp(drop,float(i)/6.))
		var motion=InputEventMouseMotion.new()
		motion.position=at
		motion.global_position=at
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT if i>0 else 0
		root.push_input(motion,true)
		if i==0 or i==6:
			var press=InputEventMouseButton.new()
			press.position=at
			press.global_position=at
			press.button_index=MOUSE_BUTTON_LEFT
			press.button_mask=MOUSE_BUTTON_MASK_LEFT if i==0 else 0
			press.pressed=i==0
			root.push_input(press,true)
		await step(2)
		if i==1 and not check(passenger.drag,"button acquired the printed fare"): return
		if i==4 and passenger.reached(): await capture_endpoint("perforation")

func station_callback() -> bool:
	var e=c.five_day.evacuation
	var s=e.state()
	var args=OS.get_cmdline_user_args()
	if ("--give-ticket" in args or "--slide-fare" in args) and e.Call.phase(c.public.five_day,c.public.total_time)=="incoming":
		var registry=s.sources.callback.registry.duplicate(true)
		var keycap=c.field_panel.keys[KEY_Q]
		if not check(keycap.is_visible_in_tree() and keycap.caption=="递返程票","real household fare attached to the station"): return false
		await capture_endpoint("before-giving")
		var paper=c.panel_body.find_child("Counterfoil",true,false)
		if not check(is_instance_valid(paper) and paper.is_visible_in_tree(),"counterfoil under the reader"): return false
		if "--slide-fare" in args:
			await move_paper(paper,paper.rest()+Vector2(-36,0))
			if not check(not e.Call.Fare.sent(s) and not paper.drag,"short drag returns the ticket"): return false
			await move_paper(paper,paper.receiver())
		else:
			dispatched_key(KEY_Q); dispatched_key(KEY_Q,false)
		await step(21)
		if not check(e.Call.phase(c.public.five_day,c.public.total_time)=="returned" and e.Call.Fare.sent(s),"fare on the yellow line"): return false
		await capture_endpoint("tear")
		c.request("five_evac_line","invite","station_phone")
		c.request("five_evac_line","return","station_phone")
		await step(72)
		if not check(not s.line.invited and s.sources.callback.registry==registry and e.valid(s) and c.model.valid(c.model.data),"no double charge, extra name or seat"): return false
		await capture_endpoint("cutter")
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(10)
		key(KEY_J); key(KEY_J,false); await step(15)
		var book=c.five_day.carbon.page
		if not check(is_instance_valid(book) and book.insert()=="fare" and not book.reversible() and "票根" in book.accessibility_name,"the torn half survives closing the phone"): return false
		await capture_endpoint("counterfoil")
		key(KEY_J); key(KEY_J,false); await step(8)
		key(KEY_E); key(KEY_E,false); await step(10)
		if not check(c.panel.visible and not c.field_panel.keys[KEY_Q].is_visible_in_tree() and not c.field_panel.keys[KEY_E].is_visible_in_tree(),"reopening offers only the callback"): return false
	return await super.station_callback()

func look_at_passenger(e):
	var face=c.ORIGIN+e.Stranger.feet(e,e.state())+Vector3.UP*1.56
	turn_to(face)

func turn_to(face:Vector3):
	var sight=(face-p.camera.global_position).normalized()
	var yaw=atan2(-sight.x,-sight.z)
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-asin(sight.y))/(game.sensitivity*p.study.scale))

func ride_until(e,t: float) -> bool:
	for i in 550:
		if c.public.stage!="home" or c.failure: return false
		if float(e.state().ride_seconds)>=t: return true
		await step(2)
	return false

func train_ride_assertions(with_card: bool=false) -> bool:
	if not await super.train_ride_assertions(with_card): return false
	if not with_card: return true
	var e=c.five_day.evacuation
	var invited="--invite" in OS.get_cmdline_user_args()
	var s=e.state()
	if not check(s.get("line",{}).get("invited",false)==invited and s.manifest.size()==game.players.size(),"only the real roster gets seats"): return false
	await capture_endpoint("card")
	if not await ride_until(e,8.46): return false
	var loops=e.windows.loops
	var band=e.windows.crossing
	var pane=1. if invited else .5
	if not check(loops.is_visible_in_tree() and loops.pull.x==pane and loops.pull.z>.985 and band.settings.x==pane,"both impacts pull the handle under the moving print"): return false
	var rest=Vector2(p.yaw,p.pitch)
	study(true)
	turn_to(loops.to_global(Vector3(2.41 if invited else -2.53,2.31,-1.21)))
	var ok=await ride_until(e,9.64)
	if ok: await frame_at("grip")
	study(false)
	p.apply_mouse_look((Vector2(p.yaw,p.pitch)-rest)/(game.sensitivity*p.study.scale))
	if not ok or not check(band.settings.y==3. and band.is_visible_in_tree(),"the print above the palm rolls to the abandoned jetty"): return false
	if not await ride_until(e,13.): return false
	var figure=e.route.phantom
	if not check(figure.is_visible_in_tree() and e.stranger.visible and not c.objective_hud.visible,"the same gate figure is visible under the dimmed cabin lamps, no destination overlay"): return false
	var start=figure.global_position.distance_to(p.global_position)
	if e.Call.Fare.sent(s):
		if not check(not invited and e.stranger.returned and e.stranger.cutter.paper.is_visible_in_tree(),"only the ticket travels with the extra passenger"): return false
		return await watch_clerk(e,s,start)
	if not check((start<5.)==invited and e.transfer.ceiling[1].bulb.light_energy<.1,"only an invitation brings the figure to the near bay"): return false
	await capture_endpoint("aisle")
	if not await ride_until(e,18.): return false
	if not check(figure.global_position.distance_to(p.global_position)<start-.2 and s.watch.held==0.,"unwatched passenger advances between the seats"): return false
	await capture_endpoint("closer")
	if invited:
		for i in 96:
			if s.watch.gone>=0.: break
			look_at_passenger(e)
			await step(2)
			if i==20: await capture_endpoint("hold")
		# The server writes gone on a physics tick. Wait for that pose to
		# reach the rendered scene before inspecting the visible mesh.
		for frame in 4:
			if not figure.visible: break
			await process_frame
		if not check(s.watch.gone>=0. and not figure.visible and s.watch.near<1.,"turning only the seated head halts and dismisses the extra passenger"): return false
		await capture_endpoint("clear")
		if not await ride_until(e,22.): return false
	else:
		if not await ride_until(e,31.): return false
		if not check(not figure.visible and s.watch.gone<0.,"looking away all the way through does not falsely record recognition"): return false
	if not check(e.windows.loops.pull==Vector3.ZERO and e.windows.crossing.settings.y==(0. if invited else 3.),"an unrecognised visitor leaves the night picture behind"): return false
	await capture_endpoint("empty")
	await develop()
	return check(e.transfer.ceiling[1].bulb.light_energy>.7 and p.traversing and e.valid(s),"cab lights return before arrival; the original ride remains loadable")

func study(down:bool):
	var button=InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_MIDDLE
	button.pressed=down
	button.position=root.get_visible_rect().size*.5
	button.global_position=button.position
	game.set_process_input(true)
	game.pointer.engaged=true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	game.set_process_input(false)

# Do not let the WebP encoder keep looking at the clerk. Retain these
# viewport reads until the real-time gaze check has finished.
var prints={}
func frame_at(tag:String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	prints[tag]=root.get_texture().get_image()

func develop():
	var out=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if out.is_empty() or prints.is_empty(): return
	var job=WorkerThreadPool.add_task(func():
		for tag in prints:
			var full=prints[tag]
			var stem=out.get_basename()+"-"+tag
			full.save_webp(stem+"-detail.webp",true,.9)
			var ratio=512./full.get_height()
			if ratio<1.: full.resize(roundi(full.get_width()*ratio),512,Image.INTERPOLATE_LANCZOS)
			full.save_webp(stem+".webp",true,.83))
	while not WorkerThreadPool.is_task_completed(job): await process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	prints.clear()

func watch_clerk(e,s:Dictionary,start:float) -> bool:
	var cutter=e.stranger.cutter
	var actor=e.route.phantom
	var fov=p.camera.fov
	var base=p.rotation.y
	study(true)
	await step(18)
	if not check(p.study.held and p.camera.fov<fov*.5 and not p.shoulder.allowed(p),"the walking lens, not the sprint turn, works on the seat"):
		study(false)
		return false
	look_at_passenger(e)
	await step(6)
	await frame_at("window")
	var n=0
	for i in 211:
		if s.watch.gone>=0.: break
		look_at_passenger(e)
		await step(2)
		if cutter.snips>n:
			n=cutter.snips
			await frame_at("notch"+str(n))
			check(cutter.hand_error<.007 and actor.global_position.distance_to(p.global_position)>start,"punch follows the visible hands away from the bench")
			if n==1:
				p.apply_mouse_look(Vector2(1.41,0)/(game.sensitivity*p.study.scale))
				await step(6)
				var held=s.watch.held
				print("CLOCKED_OUT first=",held," time=",s.ride_seconds," yaw=",p.yaw)
				await step(22)
				if not check(is_equal_approx(s.watch.held,held) and cutter.snips==1,"the notch waits when the passenger turns away"): return false
	study(false)
	await step(15)
	if not check(is_equal_approx(fov,p.camera.fov) and p.traversing and is_equal_approx(base,p.rotation.y),"lens returns to the same seat and projection"): return false
	if not check(s.watch.gone>=0. and n==3 and not actor.visible and not cutter.active,"three strokes send him back"): return false
	if not await ride_until(e,s.watch.gone+1.72): return false
	if not check(e.windows.loops.pull==Vector3.ZERO and e.windows.crossing.settings.y==0.,"the clasp is free and the dawn ferry is back"): return false
	await capture_endpoint("off-duty")
	await develop()
	return check(s.watch.near==0. and e.valid(s) and c.model.valid(c.model.data),"no advance and no unlisted seat")

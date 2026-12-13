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

func look_at_passenger(e):
	var face=c.ORIGIN+e.Stranger.feet(e,e.state())+Vector3.UP*1.56
	var sight=(face-p.camera.global_position).normalized()
	var yaw=atan2(-sight.x,-sight.z)
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-asin(sight.y))/game.sensitivity)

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
	if not await ride_until(e,13.): return false
	var figure=e.route.phantom
	if not check(figure.is_visible_in_tree() and e.stranger.visible and not c.objective_hud.visible,"the same gate figure is visible under the dimmed cabin lamps, no destination overlay"): return false
	var start=figure.global_position.distance_to(p.global_position)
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
	await capture_endpoint("empty")
	return check(e.transfer.ceiling[1].bulb.light_energy>.7 and p.traversing and e.valid(s),"cab lights return before arrival; the original ride remains loadable")

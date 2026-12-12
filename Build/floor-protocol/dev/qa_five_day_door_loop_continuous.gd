extends "res://dev/qa_five_day_continuous.gd"
func route():
	if not check(c.public.five_day.event=="D1-03","door-loop branch begins at an actual first-day saved checkpoint"): return
	if c.public.five_day.done.has("open") and not c.model.flag("home_door_open") and not c.residential_space.inside_home(c,c.five_day.actors.aunt.global_position):
		await finish_interior(); return
	# Prepare the existing garage connection as the alternate physical exit.
	for spec in [["hall_door","garage_inner"],["garage_front","garage_shutter"]]:
		if not await walk("prepare original alternate exit "+spec[0],point(spec[1])): return
		await aim(c.targets[spec[0]])
		if not c.model.flag(spec[0]+"_open"):
			key(KEY_X); key(KEY_X,false); await step(120)
		if not check(c.model.flag(spec[0]+"_open"),"normal X opens original alternate exit "+spec[0]): return
	if not await walk("return indoors to front mirror",point("visitor")): return
	if not await wait_actor("aunt","waiting"): return
	if not await visitor("ask"): return
	if not await visitor("open"): return
	await exit_dialogue()
	Input.action_press("sprint")
	if not await walk("living room furniture detour",point("pantry")): return
	var entered=false
	for i in 180:
		var actor=c.five_day.actors.aunt
		if c.residential_space.inside_home(c,actor.global_position): entered=true; break
		await step()
	if not check(entered and not p.downed,"the actual pursuer crosses the front threshold while player survives indoors"): return
	await capture_endpoint("indoor-chase")
	if not await walk("original house to garage connection",point("garage_inner")): return
	if not await walk("original garage alternate exit",point("garage_shutter")): return
	if not await walk_line("step through original garage exit",c.ORIGIN+Vector3(-16.5,.05,-17.9),true): return
	Input.action_press("sprint")
	if not await walk("front porch after outside loop",c.ORIGIN+Vector3(-12.86,.05,-17)): return
	if not check(not c.residential_space.inside_home(c,c.five_day.actors.aunt.global_position),"actual pursuer is outside the house after alternate-exit loop"): return
	if not await walk_line("reenter original front doorway",point("home_door"),true): return
	if not await close_door("home_door"): return
	Input.action_release("sprint")
	if not await physical("isolate",false): return
	check(c.public.five_day.event=="D1-04" and not c.public.five_day.branches.get("broken_window",false),"actual outside pursuer, closed entry and blocked sight complete indoor loop")
func finish_interior():
	Input.action_press("sprint")
	if not await walk("garage side of original hall doorway",c.five_day.preparation.boarding.hallway_entry()): return
	if not await walk_line("cross original hall threshold before sealing",point("garage_inner"),true): return
	if not await close_door("hall_door"): return
	Input.action_release("sprint")
	print("LOOP_ISOLATION actor=",c.five_day.actors.aunt.global_position-c.ORIGIN," inside=",c.residential_space.inside_home(c,c.five_day.actors.aunt.global_position)," player_inside=",c.residential_space.inside_home(c,p.global_position)," clear_line=",c.game.clear_line(c.five_day.actors.aunt.global_position+Vector3.UP,p.global_position+Vector3.UP))
	if not await physical("isolate"): return
	check(c.public.five_day.event=="D1-04" and not c.public.five_day.branches.get("broken_window",false),"successful physical indoor loop advances without invented window damage or glass repair")

extends RefCounted
## Run from the disposable Dawn preview, after the actual checkpoint setup.
## Move between stations but use the player camera, live keys and host guards.
var c
var e
var p
var folder=""

func frames(count: int):
	for i in count: await c.get_tree().process_frame

func shot(label: String):
	if folder.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	c.get_viewport().get_texture().get_image().save_png(folder.path_join(label+".png"))

func aim(at: Vector3):
	for i in 3:
		var d=at-p.camera.global_position
		p.yaw=atan2(-d.x,-d.z)
		p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
		await frames(2)

func visit(station: String):
	c.rehouse_player(1,c.five_day.approach(station))
	await frames(6)
	await aim(c.five_day.station_target(station).global_position)
	print("B10 visit ",station," aim=",c.aim()," hand=",p.inventory.equipped)

func wait_for(task: String) -> bool:
	for i in 180:
		if c.public.five_day.done.has(task): return true
		await frames(1)
	print("B10 incomplete ",task," done=",c.public.five_day.done," hint=",e.transfer.hint(c.aim())," notice=",c.notice.text)
	return false

func run(game) -> bool:
	c=game.campaign
	e=c.five_day.evacuation
	p=game.local_player
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var tr=e.transfer
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		for i in 3:
			c.rehouse_player(1,c.ORIGIN+Vector3(24.5+i*.58,-10.04,-74.51))
			p.yaw=-PI*.5
			p.pitch=.55
			await frames(8)
			await shot("ceiling-"+str(i))
	await visit("station_receiver")
	if c.aim()!="five_evac_receiver" or tr.hint(c.aim())!="[ E ] 出示检修图": return false
	await aim(e.counter.to_global(Vector3(-.76,1.265,.03)))
	if c.aim()!="five_evac_receiver" or not tr.input(KEY_E): return false
	var prev=Time.get_ticks_usec()
	var slowest=0.
	var start=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
	var seen=false
	for i in 100:
		await frames(1)
		var now=Time.get_ticks_usec()
		slowest=maxf(slowest,(now-prev)*.001)
		prev=now
		seen=seen or p.inventory.equipped=="blueprint"
		if c.public.five_day.done.has("route"): break
	print("B10 handoff blueprint=",seen," peak_ms=",slowest," draw_compiles=",Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)-start)
	if not seen or not await wait_for("route"): return false
	await shot("phone-ring")
	await visit("station_phone")
	if e.Call.phase(c.public.five_day,c.public.total_time)!="incoming": return false
	if tr.hint(c.aim())!="[ E ] 接起电话" or not tr.input(KEY_E): return false
	await frames(3)
	if not c.panel.visible or not c.field_panel.keys[KEY_R].is_visible_in_tree(): return false
	c.field_panel.keys[KEY_R].pressed.emit()
	c.close_panel()
	for i in 360:
		if e.Call.phase(c.public.five_day,c.public.total_time)=="reply": break
		await c.get_tree().physics_frame
	if e.Call.phase(c.public.five_day,c.public.total_time)!="reply" or c.public.five_day.done.has("answer"): return false
	if not tr.input(KEY_E): return false
	for i in 480:
		if c.public.five_day.done.has("answer"): break
		await c.get_tree().physics_frame
	if c.panel.visible or not c.public.five_day.done.has_all(["answer","terminal"]) or c.handbook.destination()!="five_evac_medic": return false
	# The terminal is still inspectable, never a required trip or another E.
	await visit("station_terminal")
	if not tr.input(MOUSE_BUTTON_LEFT) or not c.panel.visible or e.record_key!="five_evac_terminal": return false
	c.close_panel()
	await visit("station_medic")
	await aim(e.counter.to_global(Vector3(.748,1.151,.022)))
	if c.aim()!="five_evac_medic" or tr.hint(c.aim())!="[ E ] 递交伤情卡": return false
	if not tr.input(KEY_E) or not await wait_for("medical"): return false
	await visit("train_door")
	var s=e.state()
	var side=e.Release.wet_side(s)
	var switches=tr.release.switches
	await aim(e.entry+c.ORIGIN+Vector3(0,1.24,0))
	if c.aim()!="five_evac_train" or e.Release.side_at(e,p)!=0 or "[ E ]" in tr.hint(c.aim()): return false
	var wave=s.junction.wave
	if not tr.input(KEY_E) or s.junction.wave!=wave or not s.junction.people.is_empty(): return false
	await aim(switches[side].seat.global_position+Vector3.UP*.498)
	var trip=preload("res://dev/qa_night_trip.gd")
	if "--preview-trials" in OS.get_cmdline_user_args():
		var focus=game.pointer
		game.pointer=preload("res://dev/pointer_phone_input.gd").new()
		game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
		var ok=await trials(s,switches[-side].seat)
		game.pointer=focus
		if not ok: return false
	elif not await trip.pass_impostors(c,shot,true): return false
	await aim(switches[side].seat.global_position)
	await frames(8)
	await shot("knock")
	if c.aim()!="five_evac_train" or s.observed_train: return false
	if not tr.input(KEY_E): return false
	await frames(3)
	print("B10 wet side=",side," blocked=",s.has("knock_at")," door=",e.door_open)
	if not s.has("knock_at") or s.observed_train or e.bar.collision_layer!=1: return false
	await shot("occupied")
	await aim(switches[-side].seat.global_position)
	if c.aim()!="five_evac_train" or not tr.input(KEY_E) or not await wait_for("train"): return false
	for i in 200:
		if e.door_open>=.99: break
		await frames(1)
	await shot("boarding")
	var panels=c.five_day.false_platform.architecture.screens
	var clear=e.door_open>=.99 and e.bar.collision_layer==0 and panels.stop.collision_layer==0
	if not tr.release.print_node.visible or c.notice.text==e.Release.OCCUPIED: return false
	print("B10 open=",clear," carried=",p.inventory.equipped," valid=",c.model.valid(c.model.data))
	return clear and s.observed_train and p.inventory.equipped=="evac_toolbox" and c.model.valid(c.model.data)

func trials(s: Dictionary,switch: Node3D) -> bool:
	var line=e.journey.Line
	var token=c.member_tokens[1]
	var trip=preload("res://dev/qa_night_trip.gd")
	# Force a three-car rotation in the disposable preview. No player
	# coordinates, injuries, switches or encounter clocks are written.
	s.junction.seed=1
	c.five_day.commit()
	var j=s.junction
	for kind in line.CARS:
		var walker=preload("res://dev/qa_night_walk.gd").new()
		await aim(switch.global_position+Vector3.UP*.479)
		await frames(7)
		if c.aim()!="five_evac_train" or line.train(j)!=kind or j.delay>0.: return false
		await shot("waiting-"+kind)
		var health=p.health
		trip.key(c,KEY_E)
		await frames(3)
		if p.rail_phase!="escape" or s.observed_train or s.boarded or c.panel.visible:
			print("B10 wrong door ",kind," aim=",c.aim()," ptr=",c.game.pointer.gameplay()," msg=",c.notice.text)
			return false
		var row=j.people[token]; var r=j.rooms[row.room]
		if r.kind!=kind or not c.model.valid(c.model.data) or e.guard("E-02","board",1)=="": return false
		await shot("trapped-"+kind)
		for tick in 2400:
			if p.downed or c.failure or not j.people.has(token): break
			walker.keys(walker.drive(c,e.journey,row,r))
			await c.get_tree().physics_frame
		walker.keys(Vector2.ZERO)
		await frames(7)
		var ok=not p.downed and p.health>=health and not j.people.has(token) and j.rooms.is_empty() and p.rail_phase.is_empty() and not s.observed_train and e.bar.collision_layer==1
		print("PASS " if ok else "FAIL ","walk through ",kind," using real switches, room=",row," health=",p.health)
		if not ok: return false
		for i in 310:
			if j.delay<=0.: break
			await c.get_tree().physics_frame
	return line.train(j)==line.SAFE and c.model.valid(c.model.data)

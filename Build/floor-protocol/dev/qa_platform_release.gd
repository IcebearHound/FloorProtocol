extends RefCounted
## Run from the disposable Dawn preview, after the actual checkpoint setup.
## Move between stations but use the player camera, live keys and host guards.
const Trip=preload("res://dev/qa_night_trip.gd")
const Walk=preload("res://dev/qa_night_walk.gd")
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
	var focus=game.pointer
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var ok=await boarding(s)
	Walk.keys(Vector2.ZERO)
	game.pointer=focus
	return ok

func boarding(s: Dictionary) -> bool:
	if "--preview-trials" in OS.get_cmdline_user_args():
		if not await trials(s): return false
	else:
		# Step inside, change our mind, then let the actual train leave.
		var wave=s.junction.wave
		if not await enter_car(s): return false
		Walk.keys(Vector2.DOWN)
		for tick in 160:
			if p.global_position.z>=c.five_day.approach("train_door").z: break
			await c.get_tree().physics_frame
		Walk.keys(Vector2.ZERO)
		for tick in 960:
			if s.junction.wave!=wave: break
			await c.get_tree().physics_frame
		if s.junction.wave==wave or not s.junction.people.is_empty() or s.observed_train: return false
	await visit("train_door")
	if not await Trip.pass_impostors(c,shot): return false
	if not await enter_car(s): return false
	await shot("boarding")
	for tick in 960:
		if s.observed_train: break
		await c.get_tree().physics_frame
	return s.observed_train and s.junction.people.is_empty() and c.model.valid(c.model.data)

func enter_car(s: Dictionary) -> bool:
	p.yaw=0.; p.pitch=0.
	for tick in 360:
		if e.door_open>=.99 and s.junction.dwell>1.25: break
		await c.get_tree().physics_frame
	var panels=c.five_day.false_platform.architecture.screens
	if e.door_open<.99 or e.bar.collision_layer!=0 or panels.stop.collision_layer!=0: return false
	if not e.transfer.input(KEY_E) or not e.transfer.input(MOUSE_BUTTON_LEFT): return false
	if c.panel.visible or s.observed_train or not s.junction.people.is_empty(): return false
	var consist=e.journey.consist
	var kind=e.journey.Line.train(s.junction)
	await shot("waiting-"+kind)
	for angle in [PI*.5,PI,0.]:
		p.yaw=angle
		await frames(4)
	if kind==e.journey.Line.SAFE:
		if not consist.draw.is_empty() or not consist.active_trim.is_empty(): return false
		if e.windows.glass.get_shader_parameter("false_pane")!=Vector3.ZERO or e.windows.cloth.get_shader_parameter("seam")!=Vector3.ZERO: return false
	elif consist.witness.furthest!=e.journey.Line.Tells.BACK or consist.active_trim!=consist.draw.trim: return false
	await shot("rechecked-"+kind)
	Walk.keys(Vector2.UP)
	for tick in 180:
		if e.aboard(p): break
		await c.get_tree().physics_frame
	Walk.keys(Vector2.ZERO)
	return e.aboard(p) and not s.observed_train and p.rail_phase.is_empty()

func trials(s: Dictionary) -> bool:
	var line=e.journey.Line
	var token=c.member_tokens[1]
	# Fix only the service order in this disposable fixture. Door, player
	# and survival state advance through the same host code as live play.
	var j=s.junction
	j.seed=1
	j.wave=0
	c.five_day.commit()
	for kind in line.CARS:
		var walker=Walk.new()
		await visit("train_door")
		if line.train(j)!=kind or not await enter_car(s): return false
		var health=p.health
		for tick in 960:
			if p.rail_phase=="escape": break
			await c.get_tree().physics_frame
		if p.rail_phase!="escape" or s.observed_train or s.boarded or c.panel.visible: return false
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
		print("PASS " if ok else "FAIL ","walk through ",kind," after automatic departure, room=",row," health=",p.health)
		if not ok: return false
		for i in 310:
			if j.delay<=0.: break
			await c.get_tree().physics_frame
	return line.train(j)==line.SAFE and c.model.valid(c.model.data)

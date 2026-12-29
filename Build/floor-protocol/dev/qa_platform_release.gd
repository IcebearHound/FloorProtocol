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
	c.request("five_evac_line","dial","station_phone")
	for i in 300:
		if e.Call.phase(c.public.five_day,c.public.total_time)=="reply": break
		await frames(1)
	c.request("five_act","E-02/answer","station_phone")
	if not await wait_for("answer"): return false
	await visit("station_terminal")
	if not tr.input(KEY_E) or not await wait_for("terminal"): return false
	await visit("station_medic")
	if not tr.input(KEY_E) or not await wait_for("medical"): return false
	await visit("train_door")
	var s=e.state()
	var side=e.Release.wet_side(s)
	var switches=tr.release.switches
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

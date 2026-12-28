extends SceneTree
const Marks=preload("res://dev/inbreath_cases.gd")
class Pointer extends "res://scripts/pointer_policy.gd":
	func gameplay(): return true
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false
var game
var c
var w
var p
var checks=0
var failed=[]
var visual=false
var episode="Laundry"

func _initialize():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--episode="): episode=arg.trim_prefix("--episode=")
	run.call_deferred()

func check(ok: bool,title: String) -> bool:
	checks+=1
	if not ok:
		failed.append(title)
		print("INBREATH_FAIL ",title)
	return ok

func step(count: int=1):
	for i in count: await physics_frame

func face(at: Vector3):
	var v=at-p.camera.global_position
	p.yaw=atan2(-v.x,-v.z)
	p.pitch=atan2(v.y,Vector2(v.x,v.z).length())
	await step(3)

func take(label: String):
	if not visual: return
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if path.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path.path_join(episode+"-"+label+".png"))

func key(code: int):
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=code
		event.keycode=code
		event.pressed=pressed
		game._input(event)

func laundry():
	var fittings=w.laundry.machines
	var rack=w.station_target("laundry_dryer")
	var start=p.global_position
	var expected=fittings.covers-2
	print("INBREATH_DRUM at=",start," target=",rack.global_position," f=",c.public.five_day.event," aim=",c.aim()," count=",expected)
	await face(rack.global_position)
	await step(235)
	await take("bank")
	if visual:
		if not check(is_instance_valid(w.air.glance),"opened machine eyes"): return
		check(w.air.glance.mounts.size()==expected and expected>12,"one tracking lens in every unused hatch")
		var frames=w.air.glance.mounts
		check(frames.any(func(r): return not r.base.is_equal_approx(r.bank.get_instance_transform(r.index))),"the entire metal rim turns, not just a texture")
		await face(start+Vector3(2.4,1.38,-.93))
		await take("row")
	await step(125)
	await face(rack.global_position)
	await take("ready")
	if not check(c.aim()=="five_laundry_dryer","ordinary ray picks the original dryer: "+c.aim()): return
	key(KEY_E)
	await step(5)
	print("INBREATH_CLOTH ",c.public.five_day.done," ui=",game.ui_block," submerged=",p.submerged)
	if not check(p.submerged and c.public.five_day.done.has("cloth"),"collecting the cloth drops only the operator"): return
	var last=Vector2(p.yaw,p.pitch)
	var origin=p.position
	await step(44)
	await take("drop")
	p.apply_mouse_look(Vector2(339,144))
	key(KEY_E)
	if not check(w.air.dip.get("choice")==-1,"early push blocked"): return
	await step(142)
	await take("bank-below")
	check(Vector2(p.yaw,p.pitch)==last and origin.distance_to(p.position)<.07,"world body and aim held in place")
	if w.air.dip.dry==0: key(KEY_A)
	if w.air.dip.dry==2: key(KEY_D)
	await step(30)
	key(KEY_E)
	await step(100)
	await take("wake")
	check(c.public.five_day.world.get("backwash","")=="dry","silent hatch answered")
	check(not p.restrained() and p.position.distance_to(start)<.25 and not is_instance_valid(w.air.stage),"room retired, feet at dryer")
	check(w.Rules.valid(c.model.data.five_day),"story still validates")
	var copy=preload("res://scripts/campaign/campaign_state.gd").new()
	var saved=c.model.save_game() and copy.load_game(c.model.save_path)
	check(saved and copy.data.five_day.world.get("backwash","")=="dry" and not copy.data.has("inbreath"),"save reopens on the dry side with no live hold")
	await face(w.actors.laundry_admin.global_position+Vector3.UP*1.51)
	await step(65)
	check(c.public.five_day.done.has("admin"),"counter observation resumes")

func alley():
	var row=c.model.data.five_day.world.alley
	await face(w.station_target("alley_panel").global_position)
	await take("switch")
	key(KEY_E)
	await step(21)
	print("INBREATH_SWITCH ",row," aim=",c.aim()," done=",c.model.data.five_day.done)
	if not check(c.model.data.five_day.done.has("light"),"E throws the repaired breaker"): return
	await face(c.ORIGIN+w.alley.START+Vector3.UP*1.32)
	await step(155)
	await take("turn")
	await step(58)
	var body=w.actors.alley_figure
	check(row.lamps==3 and body.visible,"all lamps and the resident exposed")
	await face(body.global_position+Vector3.UP*1.34)
	await take("wires")
	if "--no-light" in OS.get_cmdline_user_args():
		var still=0
		var hauling=0
		for i in 375:
			await step()
			if not row.get("calling",false): continue
			if body.moving: hauling+=1
			elif body.global_position.distance_to(p.global_position)>1.6: still+=1
			if p.restrained(): break
		print("INBREATH_HAUL ",hauling," moving, ",still," suspended, ",row)
		check(row.get("cut",0)==0 and hauling>12 and still>4,"the unlit attack alternates hauling with stillness")
		check(p.health==75 and p.impact.kind=="alley","the pulled resident strikes through the normal contact window")
		await step(63)
		check(not p.restrained() and p.health==75,"free to flee before the next hit")
		return
	p.toggle_flashlight()
	for i in 295:
		await step()
		if i==75: await take("holding")
		if row.get("cut",0)==3: break
	print("INBREATH_PULL ",row," lens=",p.effective_flashlight()," aim=",p.yaw," pos=",body.position)
	check(row.get("cut",0)==3 and not row.get("loose",false),"sustained flashlight cuts all three wires")
	var at=body.global_position
	p.toggle_flashlight()
	await step(95)
	await take("free")
	check(body.global_position.distance_to(at)<.07 and p.health==100,"no last hit after letting the beam go")
	check(not w.alley.safe_team(),"recognition never substitutes for leaving the lane")
	c.rehouse_player(1,w.approach("shop_safe"))
	await step(118)
	check(c.public.five_day.done.has("escape"),"the actual road clears the danger")

func run():
	root.unfocusable=true
	visual=DisplayServer.get_name()!="headless"
	game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"
	root.add_child(game)
	await process_frame
	await process_frame
	game.pointer=Pointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	game.campaign_loading.select_save_path("user://inbreath-map.json")
	await game.campaign_loading.begin(false)
	while game.campaign_loading.busy: await process_frame
	c=game.campaign
	p=game.local_player
	w=c.five_day
	if check(c.active and is_instance_valid(p) and game.phase=="playing","campaign boot"):
		Marks.place(c,episode)
		await step(12)
		match episode:
			"Laundry": await laundry()
			"Alley": await alley()
			_: check(false,"unknown episode")
	game.return_menu()
	game.queue_free()
	await process_frame
	await process_frame
	print("INBREATH_MAP ",episode," ",checks," failures=",failed)
	quit(0 if failed.is_empty() else 1)

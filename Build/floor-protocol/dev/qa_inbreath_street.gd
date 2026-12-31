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

func terrace(ward,nearest: Vector3) -> Vector3:
	var across=Marks.Ground.flat(p.global_position-nearest).normalized()
	var side=Vector3.UP.cross(across)
	for metres in [11.,14.6,9.,17.]:
		for shift in [0.,4.,-4.,7.,-7.]:
			var guess=nearest+across*metres+side*shift
			guess.y=c.ORIGIN.y+.16
			var at=Marks.Ground.road(c,guess)
			if not at.is_finite(): continue
			var bay=ward.closest(at)
			if c.game.clear_line(at+Vector3.UP*1.44,bay+across*.4): return at+Vector3.UP*.026
	return Vector3.INF

func blackout():
	var board=w.preparation.boarding.boards.north
	await face(board.global_position)
	await step(126)
	print("INBREATH_FRONT ",p.global_position," glass=",board.global_position," side=",board.to_local(p.camera.global_position))
	await take("street")
	check(board.to_local(p.camera.global_position).z<-.6,"outside the north bay")
	if visual:
		if not check(is_instance_valid(w.air.facade),"outgoing trip after marking map"): return
		var eye=w.air.facade.panes.north
		check(eye.glass.visible and eye.level>.56,"the exterior is awake")
		await step(144)
		await take("blink")
		var ward=w.air.facade
		var nearest=ward.closest(p.camera.global_position)
		print("INBREATH_WARD count=",ward.bays.size()," nearest=",nearest," night=",c.neighborhood_environment.last_night)
		if not check(is_instance_valid(ward.block) and nearest.is_finite() and c.neighborhood_environment.last_night,"the lit T-block facades belong to this same live street"): return
		var at=ward.block.get_shader_parameter("roll_call")
		check(at.y>.95 and at.z>.91,"stopping outside brings the shadows up to the sashes")
		var street=terrace(ward,nearest)
		if not check(street.is_finite(),"a real street with sight of the T block"): return
		c.rehouse_player(1,street)
		await step(8)
		nearest=ward.closest(p.camera.global_position)
		await face(nearest+Vector3.UP*1.85)
		await step(96)
		print("TERRACE ",p.global_position," at ",nearest," lift=",ward.halted," choir=",ward.chorus)
		check(p.global_position.distance_to(nearest)<21. and ward.halted>.89,"within the softly breathing windows")
		await take("tower")
		Input.action_press("back")
		await step(16)
		Input.action_release("back")
		await take("moving")
		check(ward.halted<.81,"walking breaks the collective hold")
		await step(133)
		await take("held")
		check(ward.halted>.94,"they come back when footsteps stop")
		c.rehouse_player(1,w.approach("five_board_north"))
		await face(board.global_position)
		await step(60)
		await take("inside")
		check(not eye.glass.visible,"on night one it is still afraid of the inside")
	c.model.data.five_day.done.flashlight=true
	c.public=c.model.public_view()
	await step(17)
	check(not is_instance_valid(w.air.facade),"original shop scene gets its own view")

func receipt():
	var door=c.targets.home_door
	var actor=w.actors.fake_courier
	var row=c.model.data.five_day.world.actors.fake_courier
	for i in 360:
		# Arrival enters "waiting" within the last stride. Measure from
		# actual rest; the last 2 cm on the landing are not a pursuit.
		if row.phase=="waiting" and not actor.moving: break
		await step()
	await face(door.global_position)
	await face(door.global_position)
	var feet=actor.global_position
	print("DELIVERY_WAIT ",row," feet=",p.global_position," door=",door.global_position," aim=",c.aim())
	if not check(row.phase=="waiting" and not actor.moving and not row.chasing,"real visitor has arrived and planted their feet"): return
	await take("door")
	key(KEY_E)
	await step(20)
	var roll=w.air.delivery
	print("DELIVERY_SENT ",row," open=",c.model.flag("home_door_open")," printing=",roll.line)
	if not check(row.get("printing",false) and c.model.flag("home_door_open"),"normal E opens the door and binds the printer"): return
	check(p.health==78 and p.impact.kind=="receipt" and p.restrained(),"a single addressed strike on admission")
	check(roll.line.get("id",0)==p.peer_id,"the waybill tracks the same person")
	if visual: check(is_instance_valid(roll.stage) and roll.stage.paper.mesh.get_surface_count()==4,"four moving label strips")
	await take("opening")
	await step(43)
	await face(door.global_position)
	await face(door.global_position)
	if not check(not p.restrained() and feet.distance_to(actor.global_position)<.1,"recovery gives the resident time to move"): return
	key(KEY_E)
	await step(127)
	await take("slit")
	var hunt=w.Hunt.for_player(c.model.data,p.peer_id)
	print("DELIVERY_SHUT ",c.aim()," open=",c.model.flag("home_door_open")," cover=",hunt.get("mode","")," t=",hunt.get("seconds",0)," pos=",actor.global_position)
	if not check(not c.model.flag("home_door_open") and not c.public.five_day.done.has("escape") and row.chasing and hunt.get("mode","")=="corner","a physical barrier starts cover but does not end the hunt"): return
	check(roll.line.is_empty() and not is_instance_valid(roll.stage) and p.health>=78 and p.impact.kind.is_empty(),"paper retracts, no second contact through the door")
	await step(438)
	check(row.chasing and hunt.seconds<10. and hunt.seconds>=8.,"continuous clock, no early credit")
	await step(95)
	check(c.public.five_day.done.has("escape") and c.model.has_fact("five_cod") and not row.chasing,"ten seconds out of view receipts the story")
	var copy=preload("res://scripts/campaign/campaign_state.gd").new()
	check(c.model.save_game() and copy.load_game(c.model.save_path) and copy.data.five_day.done.has("escape") and not copy.data.has("inbreath"),"escape save has no suspended arm")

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
	if not check(not p.submerged and c.public.five_day.done.has("cloth"),"canvas alone does not pull the operator"): return
	await face(w.station_target("laundry_washer").global_position)
	await step(26)
	if not check(c.aim()=="five_laundry_washer","turn back to actual washing machine"): return
	await take("own-coat")
	key(KEY_E)
	await step(5)
	if not check(p.submerged and not c.public.five_day.done.has("coat"),"pull begins on the named coat"): return
	var last=Vector2(p.yaw,p.pitch)
	var origin=p.position
	await step(39)
	await take("wrist")
	await step(52)
	await take("face")
	await step(64)
	await take("drop")
	p.apply_mouse_look(Vector2(339,144))
	key(KEY_E)
	if not check(w.air.dip.get("choice")==-1,"early push blocked"): return
	for i in 240:
		if w.air.dip.t>=w.air.Stage.FALL+.7: break
		await step()
	await take("bank-below")
	check(Vector2(p.yaw,p.pitch)==last and origin.distance_to(p.position)<.07,"world body and aim held in place")
	if w.air.dip.dry==0: key(KEY_A)
	if w.air.dip.dry==2: key(KEY_D)
	await step(30)
	key(KEY_E)
	await step(100)
	await take("wake")
	check(c.public.five_day.world.get("backwash","")=="dry","silent hatch answered")
	check(not p.restrained() and p.position.distance_to(start)<.25 and not is_instance_valid(w.air.stage),"room retired, feet back in the aisle")
	check(p.inventory.amount("returned_coat",p)==1 and c.public.five_day.done.has("coat"),"the owner receives the returned coat")
	check(w.Rules.valid(c.model.data.five_day),"story still validates")
	var copy=preload("res://scripts/campaign/campaign_state.gd").new()
	var saved=c.model.save_game() and copy.load_game(c.model.save_path)
	check(saved and copy.data.five_day.world.get("backwash","")=="dry" and not copy.data.has("inbreath"),"save reopens on the dry side with no live hold")
	await face(w.actors.laundry_admin.global_position+Vector3.UP*1.51)
	await step(105)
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
	check(not c.public.five_day.done.has("escape") and row.get("loose",false) and body.global_position.distance_to(at)>.5,"three cuts buy a head start, not a permanent stop")

func storm():
	var pressure=w.air.storm
	var start=p.global_position
	game.tap_to_crouch=false
	for i in 180:
		if not pressure.front.is_empty(): break
		await step()
	if not check(not pressure.front.is_empty(),"weather reaches the open street"): return
	var row=pressure.front
	check(row.eye.distance_to(start)<.25 and row.bearing.dot(Vector3.LEFT)>.995,"storm uses street coordinates")
	while row.t<1.4 and not pressure.front.is_empty(): await step()
	await take("gather")
	if visual: check(pressure.sheet.papers.size()>0 and pressure.sheet.chits.size()>0,"canopies and loose tickets lift")
	var sheltered="--shelter" in OS.get_cmdline_user_args()
	if sheltered:
		c.rehouse_player(1,w.approach("laundry_dryer"))
		await step(8)
		start=p.global_position
		check(not pressure.clear_above(c,p),"the laundry ceiling is solid")
	Input.action_press("crouch")
	while row.t<2.1 and not pressure.front.is_empty(): await step()
	check(p.crouching and w.air.guide(c)[2].contains("龙卷"),"crouching does not promise safety")
	while row.t<2.79 and not pressure.front.is_empty(): await step()
	Input.action_release("crouch")
	await take("rising")
	var rising=p.global_position.y-start.y
	while row.t<3.32 and not pressure.front.is_empty(): await step()
	await take("suspended")
	var high=p.global_position.y-start.y
	print("INBREATH_UPDRAFT rise=",rising," apex=",high," hp=",p.health," guide=",w.air.guide(c))
	check(rising>.04 and high>rising and (high<3.5 if sheltered else high>4.9),"an actual lift, limited by the ceiling")
	check(not p.grounded and p.restrained() and p.health==100 and row.taken.is_empty(),"held clear of the floor, no damage at the top")
	if visual: check(pressure.sheet.columns.has(p.peer_id),"wind wraps the lifted player")
	while row.t<4.08 and not pressure.front.is_empty(): await step()
	await take("falling")
	check(p.global_position.y<start.y+high*.8 and p.global_position.y>start.y and p.health==100,"fall precedes injury")
	while row.t<4.44 and not pressure.front.is_empty(): await step()
	await take("hit")
	check(row.gust==1 and p.health==89 and p.grounded and not p.restrained() and p.global_position.distance_to(start)<.19,"one landing, controls restored")
	var struck_again=false
	for i in 820:
		if pressure.front.is_empty(): break
		await step()
		struck_again=struck_again or not p.wind_lift.is_empty() or p.health<89.
	await step(17)
	await take("over")
	print("INBREATH_OVER hp=",p.health," peaks=",row.gust," taken=",row.taken)
	check(row.gust==3 and row.taken==[p.peer_id] and not struck_again,"no repeat lift or hit")
	check(pressure.front.is_empty() and not is_instance_valid(pressure.sheet) and w.air.guide(c).is_empty(),"pressure front and guide leave")
	var copy=preload("res://scripts/campaign/campaign_state.gd").new()
	var saved=c.model.save_game() and copy.load_game(c.model.save_path)
	check(saved and copy.data.five_day.world.get("updraft","")=="taken" and not copy.data.has("inbreath"),"weather result survives reload without live effects")

func ward():
	var q=w.clinic
	var row=c.model.data.five_day.world.clinic
	var p0=q.bed.position
	var eye=q.bed.to_global(Vector3(0,1.68,-.33))
	await face(eye)
	await take("empty")
	print("INBREATH_BED ",p.global_position," trolley=",q.cart.global_position," start=",q.bed.global_position," lane=",c.targets.five_medical_lane.global_position)
	if not check(row.bed_crossing and not row.bed_clear and row.delivered,"handoff sends the real emergency bed across the room"): return
	if visual:
		if not check(is_instance_valid(q.sheet) and q.sheet.get_parent()==q.bed,"a single cloth anchored to the moving bed"): return
		check(q.sheet.lift<.01 and q.sheet.find_children("*","CollisionObject3D",true,false).is_empty(),"empty and without a second collider")
	for i in 370:
		if p0.distance_to(q.bed.position)>5.12: break
		if i==164: await face(q.bed.to_global(Vector3(0,1.44,-.33)))
		await step()
	var person=q.bed.to_global(Vector3(0,1.58,-.33))
	await face(person)
	await step(13)
	await take("shape")
	var baseline=q.sheet.lift if visual else 0.
	await face(p.camera.global_position+Vector3(0,0,4))
	await step(41)
	await face(q.bed.to_global(Vector3(0,1.54,-.33)))
	await step(13)
	await take("turn")
	if visual:
		print("INBREATH_BED_TURN ",baseline," → ",q.sheet.lift," lookaways=",q.sheet.turns," split=",q.sheet.parted," facing=",q.sheet.facing)
		check(q.sheet.lift>baseline+.08 and q.sheet.turns>0 and q.sheet.parted>.62,"a broken gaze lets the seam open")
	await step(58)
	await face(q.bed.to_global(Vector3(0,1.46,-.33)))
	await take("fall")
	for i in 369:
		if row.bed_clear: break
		await step()
	await step(23)
	await face(q.bed.global_position+Vector3.UP*.94)
	await take("after")
	if visual: check(q.sheet.lift<.01 and q.sheet.parted<.01,"the empty linen drops flat")
	check(row.bed_clear and q.bed.position.distance_to(p0)>10.45 and p.health==100,"the original open aisle endpoint still works")
	await face(c.targets.five_medical_lane.global_position)
	if not c.public.five_day.done.has("lane"): key(KEY_E)
	await step(30)
	print("INBREATH_LANE ",c.public.five_day.done," aim=",c.aim()," panel=",c.modal_key)
	check(c.public.five_day.done.has("lane") and c.model.has_fact("five_empty_bed"),"the bed gets its own entry at the real yellow mark")

func approach_wave() -> bool:
	var wake=w.air.wake
	Input.action_press("forward")
	var last=Time.get_ticks_usec()
	var frames=[]
	for i in 428:
		if visual:
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			frames.append((now-last)*.001)
			last=now
		else: await step()
		if not wake.wave.is_empty():
			Input.action_release("forward")
			if visual: print("INBREATH_REVEAL approach_ms=",frames.slice(-12,-1)," first_draw_ms=",frames.back())
			return true
	Input.action_release("forward")
	print("INBREATH_NO_ROW ",p.global_position," ",wake.strides," ",wake.wave," ",c.model.data.five_day.done)
	return false

func procession():
	var wake=w.air.wake
	var unspent=c.model.data.duplicate(true)
	var start=p.global_position
	await face(start+Vector3(-10,1.,0))
	await step(43)
	check(wake.wave.is_empty() and not c.public.five_day.world.has("procession"),"turning in place spends no footsteps")
	var prepared=wake.stage
	if visual:
		if not check(is_instance_valid(prepared) and not prepared.visible and prepared.cast.size()==wake.LANE.size(),"the whole cast is dressed offscreen before walking"): return
		check(prepared.cast.all(func(piece): return not piece.body.visible and not piece.mist.visible),"no spare suit or mist visible")
	if not check(await approach_wave(),"the first actual walk calls a group"): return
	var row=wake.wave
	if visual: check(wake.stage==prepared,"the reveal uses the prepared cast")
	check(c.public.five_day.world.procession.seen==1 and c.model.has_fact("five_fourth_queue"),"opening spends the encounter before any contact")
	var first=row.line[0][0]
	print("INBREATH_FIRST ",row," player=",p.global_position," start=",start)
	check(row.line.size()>=3 and row.line.all(func(m): return (m[0]-p.global_position).dot(Vector3.LEFT)>7.),"several bodies emerge ahead, not around or on the player")
	await step(34)
	await take("rise")
	await step(74)
	await take("line")
	if visual:
		if not check(is_instance_valid(wake.stage) and wake.stage.cast.filter(func(piece): return piece.body.visible).size()==row.line.size(),"one visible suit per body"): return
		check(wake.stage.cast[0].step>0.,"motion drives the gait")
	check(p.peer_id in row.quiet and w.air.guide(c)[2].contains("别动"),"standing still opens a way")
	check(row.line[0][0].distance_to(first)>1.45 and row.line[0][0].distance_to(p.global_position)<first.distance_to(p.global_position),"after the rise they walk towards the player")
	await step(73)
	await take("near")
	await step(39)
	await take("pass")
	var y=p.global_position.y
	# Watch the first group finish behind us without spending a footstep.
	if visual: await face(p.global_position+Vector3(10,1.,0))
	var overlap=false
	var dispersed=false
	for i in 335:
		if wake.wave.is_empty(): break
		if visual and is_instance_valid(wake.stage) and not dispersed:
			for piece in wake.stage.cast:
				if not piece.mist.visible: continue
				if piece.body.visible:
					overlap=true
					check(absf(piece.body.global_position.y-piece.at.y+.096)<.01,"the fading figure stays at walking height")
				else:
					dispersed=true
					check(piece.mist.global_position.distance_to(piece.at+Vector3.UP)<.3,"only mist remains at the last step")
					await take("mist")
					break
		await step()
	if visual:
		check(overlap and dispersed,"the procession fades into mist before the street clears")
		await face(start+Vector3(-10,1.,0))
	check(wake.wave.is_empty() and p.health==100 and not p.restrained() and row.line.any(func(m):return m[0].x>p.global_position.x),"the procession passes without striking a still player")
	check(not is_instance_valid(wake.stage) and absf(p.global_position.y-y)<.09,"no invisible wall or stale cast")
	check(c.model.has_fact("five_queue_ends") and not c.public.five_day.world.procession.claimed,"letting them pass closes the encounter too")
	for action in ["back","forward"]:
		Input.action_press(action)
		await step(245)
		Input.action_release(action)
		check(wake.wave.is_empty() and wake.strides.is_empty() and not is_instance_valid(wake.stage) and p.health==100,"returning on foot cannot call another group: "+action)

	# Independent fresh run: keep the real collision and portrait coverage
	# without depending on a second wave in the same save.
	c.model.finish_hand()
	c.model.data=unspent
	Marks.place(c,episode)
	await step(24)
	if not check(await approach_wave(),"a fresh errand still allows contact"): return
	row=wake.wave
	Input.action_press("forward")
	for i in 245:
		await step()
		if p.restrained(): break
	Input.action_release("forward")
	print("INBREATH_RETURN ",row," hp=",p.health," portrait=",p.impact.kind," pos=",p.global_position)
	check(p.impact.kind=="procession" and p.health==88 and p.restrained(),"walking into the group costs exactly one grab")
	await step(19)
	await take("hit")
	c.model.finish_hand()
	var copy=preload("res://scripts/campaign/campaign_state.gd").new()
	var saved=copy.load_game(c.model.save_path)
	check(saved and copy.data.five_day.world.get("procession",{}).get("seen")==1 and copy.data.five_day.world.procession.claimed and not copy.data.has("inbreath"),"the automatic contact save includes the outcome but no live actors or grab")
	if saved:
		copy.restore_checkpoint()
		check(wake.spent(copy.data.five_day) and not copy.data.five_day.world.procession.claimed,"retry restores the pre-hit outcome without replaying the crossing")
	await step(56)
	check(not p.restrained() and p.health>=88 and row.taken==[p.peer_id],"let go in the middle of the line")

func windows():
	var boarding=w.preparation.boarding
	var board=boarding.boards.east
	var target=w.station_target("five_board_east")
	await face(target.global_position)
	await step(52)
	print("INBREATH_WINDOWS ",p.global_position," aim=",c.aim()," target=",target.global_position," fixtures=",boarding.boards.size())
	for name in boarding.boards:
		var pane=boarding.boards[name]
		print("PANE ",name," at=",pane.global_position," normal=",pane.global_basis.z," size=",Vector2(pane.plank_width,pane.height))
	await take("bay")
	var facade=w.air.facade
	if visual:
		if not check(is_instance_valid(facade) and facade.panes.size()==7,"all fixed exterior panes develop a film"): return
		check(facade.panes.east.glass.visible and facade.panes.east.level>.7 and facade.panes.east.count==3.,"inside face of the three lights looks back")
		check(facade.find_children("*","CollisionObject3D",true,false).is_empty(),"no collider replaces the blind")
	check(c.aim()=="five_board_east","actual ray reaches the spring catch: "+c.aim())
	var view=c.Layout.house_node(c,"HouseA").to_global(Vector3(1.03,.57,2.91))
	if visual:
		var previous=facade.panes.east.look
		var next=c.residential_space.restore_position(c,view,p.global_position)
		c.rehouse_player(1,next)
		await face(board.global_position)
		await step(43)
		await take("room")
		check(facade.panes.east.look.distance_to(previous)>.104,"pupils follow the walker across the room")
		print("BAY_LOOK ",previous," -> ",facade.panes.east.look," at=",p.global_position)
		c.rehouse_player(1,w.approach("five_board_east"))
		await face(target.global_position)
		await step(7)
	for i in 250:
		w.transact(1,"five_hold","D4-02/board_east","five_board_east")
		await step()
		if i==34:
			await take("startle")
			if visual: check(facade.panes.east.draw and facade.panes.east.jolt>0.,"the eye flinches at the actual hold")
		if i==81: await take("fold")
		if c.public.five_day.done.has("board_east"): break
	await step(29)
	await take("sealed")
	var s=c.public.five_day.world.preparation
	check(s.board_kits==7 and s.boarding.has("north") and s.boarding.has("entry_side"),"one stroke shuts the linked bank and spends three kits")
	if visual:
		check(not facade.panes.east.glass.visible and not facade.panes.north.glass.visible and not facade.panes.entry_side.glass.visible,"no eye leaks through sealed slats")
		check(facade.panes.west_front.glass.visible,"the western witness is independent")
	for k in ["west_front","south"]: boarding.effect("board_"+k)
	await step(18)
	check(not is_instance_valid(w.air.facade) and w.air.guide(c).is_empty(),"closing all fixed panes retires the membrane")
	check(board.rows.all(func(r): return r.get_child(1).collision_layer==1),"ordinary closed screens are still solid")
	var copy=preload("res://scripts/campaign/campaign_state.gd").new()
	check(c.model.save_game() and copy.load_game(c.model.save_path) and copy.data.five_day.world.preparation.boarding.size()==7,"exactly the same seven fixed panes save")

func pulse():
	var u=w.underground
	var t=c.targets.five_bypass_indicator
	var home=c.Layout.house_node(c)
	var switches=c.public.flags.duplicate(true)
	print("INBREATH_WIRING house=",home.global_position," player=",home.to_local(p.global_position)," envelope=",home.get_meta("home_bounds",AABB())," indicator=",home.to_local(t.global_position))
	if visual:
		var room=w.air.circuit
		if not check(is_instance_valid(room) and room.lamps.size()==4,"all four ground-floor circuits take root"): return
		check(room.mark=="five_bypass_indicator","pulse converges at the real indicator")
		for name in room.lamps:
			print("WIRING ",name," ceiling=",home.to_local(room.lamps[name].stem.global_position))
		var l=room.lamps.living
		await step(80)
		await face(l.heart.global_position)
		await take("rise")
		var high=0.
		var low=INF
		for i in 240:
			await step()
			high=maxf(high,l.heart.global_position.y)
			low=minf(low,l.heart.global_position.y)
			if i==94 or i==190:
				await face(l.heart.global_position)
				await take("reach"+str(i))
		check(high-low>.32 and l.petals.size()==5,"articulated bulb descends and actually beats")
		print("WIRING_LOOK ",p.camera.global_position," high=",high," low=",low," bulb=",l.heart.global_position," beam=",p.effective_flashlight())
		if not p.effective_flashlight(): p.toggle_flashlight()
		# Raising a pocketed torch is a physical equip. Count response
		# frames only once a real beam can land on the moving bulb.
		for frame in 50:
			if p.effective_flashlight(): break
			await step()
		check(p.effective_flashlight(),"the hand has finished raising the light")
		await face(l.heart.global_position)
		await step(22)
		await take("recoil")
		print("WIRING_RECOIL withdraw=",l.withdraw," reach=",l.reach.length()," pose=",l.heart.global_position)
		check(l.withdraw>.82 and l.reach.length()<.39,"aiming the real hand lamp makes the socket recoil")
		if p.effective_flashlight(): p.toggle_flashlight()
		await step(182)
		await face(t.global_position+Vector3.DOWN*.74)
		await take("route")
		check(l.withdraw<.1 and room.find_children("*","CollisionObject3D",true,false).is_empty(),"the skin relaxes without blocking furniture")
		for k in c.home_lighting.fixtures: check(switches.get(k)==c.public.flags.get(k),"did not touch "+k)
	c.rehouse_player(1,w.approach("bypass_indicator"))
	await step(11)
	await face(t.global_position)
	await face(t.global_position)
	await take("window")
	print("WIRING_AIM ",c.aim()," pos=",p.global_position," at=",t.global_position)
	await step(99)
	if not check(c.public.five_day.done.has("indicator") and c.model.has_fact("five_filament"),"observing the instrument adds field notes"): return
	if visual: check(w.air.circuit.mark=="five_hatch","flow follows the old hatch")
	key(KEY_R)
	await step(12)
	if not check(c.panel.visible,"blueprint still opens"): return
	key(KEY_5)
	await step(6)
	key(KEY_1)
	await step(9)
	key(KEY_ESCAPE)
	await step(13)
	if not check(u.knows_route() and not game.ui_block,"traced the real sheet"): return
	c.rehouse_player(1,w.approach("hatch"))
	await step(15)
	await face(c.targets.five_hatch.global_position)
	await face(c.targets.five_hatch.global_position)
	key(KEY_E)
	await step(19)
	if not check(c.public.five_day.done.has("route"),"matched the plan to the hatch"): return
	for i in [1,0,2]:
		var k=u.lock_anchors[i]
		await face(c.targets[k].global_position)
		await face(c.targets[k].global_position)
		if visual:
			check(w.air.circuit.mark==u.lock_anchors[2 if i==2 else 0],"only an untested catch has a pulse: "+k)
			await take("lock"+str(i))
		check(c.aim()==k,"metal catch can still be aimed at: "+k)
		key(KEY_E)
		await step(38)
	await step(56)
	check(c.public.five_day.event=="D5-03" and u.state().locks.size()==3,"all three metal catches keep their effects")
	check(not is_instance_valid(w.air.circuit) and not p.restrained(),"the fixture lets go of the house")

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
			"Blackout": await blackout()
			"Receipt": await receipt()
			"Laundry": await laundry()
			"Alley": await alley()
			"Storm": await storm()
			"Ward": await ward()
			"Procession": await procession()
			"Windows": await windows()
			"Pulse": await pulse()
			_: check(false,"unknown episode")
	game.return_menu()
	game.queue_free()
	await process_frame
	await process_frame
	print("INBREATH_MAP ",episode," ",checks," failures=",failed)
	quit(0 if failed.is_empty() else 1)

extends "res://dev/qa_return_feast.gd"
## Native map, original ray, real player capsule, controller and E dispatch.
## Set only the preceding events and the initial stair pose; walk both
## directions inside. --script res://dev/qa_seventh_hall.gd -- --photos
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const DT=1./60.
var hall
var f

func review():
	hall=c.five_day.seventh
	game.ui_block=false; p.camera.current=true
	game.set_process_input(false); game.set_process_unhandled_input(false)
	var start=hall.landing()
	check(c.residential_space.clear_position(c,start),"physical stair landing has standing clearance")
	for event_id in Rite.NIGHTS:
		Rules.enter(c.model,event_id)
		f=c.model.data.five_day
		if event_id=="D4-04":
			c.five_day.preparation.initialize("D4-02")
			c.five_day.intrusion.initialize("D4-03")
		c.five_day.initialize_event()
		c.public=c.model.public_view(); c.update_stage(); c.home_lighting.tick()
		hall.present(0.)
		check(not hall.night and c.targets[Rite.DOOR].collision_layer==0,"no early door "+event_id)
		for need in Rules.find_task(c.model.data,"seventh").needs: f.done[need]=true
		c.public=c.model.public_view(); c.update_stage()
		var n=Rite.NIGHTS[event_id]
		stand(Vector3(-.46,3.17,.13),END)
		hall.present(0.); observe(15)
		await photo(str(n)+"stairs")
		p.position=start; p.velocity=Vector3.ZERO; p.last_safe=start; p.target_pos=start
		p.camera.position=Vector3.UP*1.64
		hall.present(0.)
		await physics_frame; await physics_frame
		look(Rite.DOOR)
		observe(155)
		check(hall.night==n and not Rules.available(c.public,Rules.find_task(c.public,"rest")),"rest inaccessible before "+event_id)
		check(not c.furniture.available("bed",c.public),"no nap during "+event_id)
		check(c.five_day.interaction.automatic(event_id,Rules.find_task(c.public,"seventh")),"ordinary task clicks cannot pay the debt")
		await photo(str(n)+"door")
		# The usual story request and an unrelated day are both invalid.
		c.request("five_act",event_id+"/seventh",Rite.DOOR)
		c.request(Rite.ACTION,"D1-05",Rite.DOOR)
		check(not f.done.has("seventh") and not hall.inside(p.position),"no direct task or stale entry")
		if not await use(Rite.DOOR): continue
		check(hall.inside(p.position) and hall.local_beat()==Rite.ARRIVED,"actually crossed "+event_id)
		if not hall.inside(p.position): continue
		await frames_in_room(31)
		if DisplayServer.get_name()!="headless":
			check(is_instance_valid(hall.stage) and hall.stage.visible and hall.stage.time>0.,"rendering the local visit "+event_id)
		check(c.residential_space.clear_position(c,p.position) and p.grounded,"supported floor "+event_id)
		check(c.handbook.destination().is_empty(),"no exterior navigation while inside")
		check(hall.room.to_local(p.position).distance_to(Rite.START)<.24,"the crossing starts on the near bank")
		c.request(Rite.ACTION,event_id,Rite.KNOT if n==2 else Rite.REST if n==3 else Rite.STRING)
		check(hall.local_beat()==Rite.ARRIVED,"no remote last step")
		await photo(str(n)+"inside")
		await with_hud(str(n)+"objective")
		match n:
			2: await wedding()
			3: await funeral()
			4: await theatre()
		if not is_instance_valid(hall.room): continue
		check(hall.local_beat()==Rite.RELEASED and not f.done.has("seventh"),"still must walk home "+event_id)
		await walk_to(Rite.RETURN_STEP)
		if not await use(Rite.EXIT): continue
		await frames_in_room(2)
		check(f.done.has("seventh") and Rules.available(c.model.data,Rules.find_task(c.model.data,"rest")),"rest restored after "+event_id)
		check(not hall.inside(p.position) and p.position.distance_to(start)<.32 and not p.is_on_wall(),"physical landing on return")
		check(not arrangement() and c.targets[Rite.DOOR].collision_layer==0 and not hall.night,"plaster wall and no stale target")
		check(c.model.valid(c.model.normalize_json(JSON.parse_string(JSON.stringify(c.model.data)))),"roundtrip "+event_id)
	print("SEVENTH_HALL checks=",checks," failures=",failures.size())

func with_hud(tag: String):
	if not "--photos" in OS.get_cmdline_user_args(): return
	c.ui.show()
	c.refresh_objective_hud(1.); c.update_interaction_prompt()
	await photo(tag)
	c.ui.hide()

func tick_room():
	p._physics_process(DT)
	Rules.tick(c.model,DT,c.game.players.keys())
	hall.tick(DT); hall.present(DT); c.Domestic.update(c,DT)

func frames_in_room(frames: int):
	for i in frames:
		tick_room()
		if i%8==0: await physics_frame

func walk_to(at: Vector3):
	var goal=hall.room.to_global(at)
	Input.action_press("forward")
	# Keep the old arrival tolerance. Allow two more spans for the walk.
	for i in 880:
		var v=goal-p.global_position; v.y=0
		if v.length()<.154: break
		p.yaw=atan2(-v.x,-v.z); p.pitch=0.
		tick_room()
		if i%6==0: await physics_frame
	Input.action_release("forward")
	await frames_in_room(6)
	var arrived=goal.distance_to(p.global_position)<.31
	check(arrived,"walked to "+str(at)+" reached "+str(hall.room.to_local(p.global_position)))

func look(key: String):
	look_at_point(c.targets[key].global_position)

func look_at_point(world: Vector3):
	var delta=world-p.camera.global_position
	p.yaw=atan2(-delta.x,-delta.z); p.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	p.face_yaw(p.yaw); p.camera.rotation=Vector3(p.pitch,0,0)

func use(key: String) -> bool:
	look(key)
	await physics_frame
	var aimed=c.aim()
	var ok=aimed==key and hall.hint(key).begins_with("[ E ]")
	print("RITE target=",key," at=",p.position-c.ORIGIN," aimed=",aimed," tip=",hall.hint(key)," guide=",hall.guide()," look=",Vector2(p.yaw,p.pitch)," allowed=",hall.able(p)," facing=",hall.facing(p,key))
	check(ok,"ray and E prompt "+key)
	if not ok: return false
	for pressed in [true,false]:
		var ev=InputEventKey.new(); ev.physical_keycode=KEY_E; ev.keycode=KEY_E; ev.pressed=pressed
		game._input(ev)
	await physics_frame
	hall.present(DT); c.Domestic.update(c,DT)
	return true

func beam():
	var stage=hall.stage
	var clock=stage.time
	c.paused=true; hall.present(.1); c.paused=false
	game.ui_block=true; hall.present(.1); game.ui_block=false
	check(stage.time==clock,"menus stop the room clock")
	c.campaign_inventory.equip("none")
	await frames_in_room(38)
	var lamp=stage.lanterns.lamps[0]
	look_at_point(lamp.bulb.global_position)
	var light=InputEventKey.new()
	light.keycode=KEY_F; light.physical_keycode=KEY_F; light.pressed=true
	p._unhandled_input(light)
	for i in 49:
		p.held_item.update(p,DT)
		tick_room()
		if i%8==0: await physics_frame
	check(p.effective_flashlight() and lamp.shy>.72 and lamp.lid<.02,"F raises the actual torch and closes the targeted eye")
	await photo("2torch")
	p._unhandled_input(light)
	c.campaign_inventory.equip("none")
	check(not p.effective_flashlight() and hall.local_beat()==Rite.ARRIVED,"stowing the light costs no gesture")

func wedding():
	if is_instance_valid(hall.stage): await beam()
	await walk_to(Vector3(0.,0.,6.))
	check(p.grounded and hall.local_beat()==Rite.ARRIVED and not hall.facing(p,Rite.KNOT),"solid bridge, no remote reply")
	if is_instance_valid(hall.stage):
		check(hall.stage.horizon.opening>.8,"the sedan has opened over the real walk")
	await photo("2bridge")
	await walk_to(Rite.CUSHION)
	p.yaw=0.; p.pitch=-.12
	await frames_in_room(65)
	check(hall.local_beat()==Rite.ANSWER,"she bows first")
	await photo("2first")
	p.yaw=PI; p.pitch=-.97; await frames_in_room(40)
	check(hall.local_beat()==Rite.ANSWER,"looking down with one's back turned is not a reply")
	p.yaw=0.; game.ui_block=true; await frames_in_room(38); game.ui_block=false
	check(hall.local_beat()==Rite.ANSWER,"reading a menu is not a reply")
	p.impact.left=1.
	for i in 32: hall.tick(DT)
	check(hall.local_beat()==Rite.ANSWER and not hall.holding.has(p.peer_id),"forced head movement is not a bow")
	p.impact.left=0.
	await frames_in_room(47)
	check(hall.local_beat()==Rite.CLAIM,"bow answered")
	look(Rite.KNOT); await photo("2near")
	await use(Rite.KNOT)
	p.pitch=-.087
	await frames_in_room(88)
	await photo("2silk")

func funeral():
	await walk_to(Vector3(0,0,-7.792))
	p.yaw=0.; p.pitch=-.134; await frames_in_room(7)
	await photo("3bowls")
	check(not hall.hint(Rite.BOWLS[0]).begins_with("[ E ]") and not hall.hint(Rite.BOWLS[1]).begins_with("[ E ]"),"an empty space between bowls offers neither pair")
	look(Rite.BOWLS[Rite.hot_side(f)])
	await with_hud("3choice")
	var hot=Rite.hot_side(f)
	await use(Rite.BOWLS[1-hot]); await frames_in_room(22)
	check(hall.local_beat()==Rite.ARRIVED and Rite.visitor(c.public,p.peer_id).get("cold",false),"cold rice startles but is recoverable")
	await photo("3cold")
	p.yaw=PI*.658; p.pitch=-.08; await frames_in_room(2)
	await photo("3attendants")
	await use(Rite.BOWLS[hot])
	check(hall.local_beat()==Rite.ANSWER,"lifted only the hot pair")
	p.yaw=PI; p.pitch=-.074; await frames_in_room(83)
	if is_instance_valid(hall.stage):
		check(hall.stage.procession.pairs[0].step>.38 and hall.stage.procession.lift[9]>.93,"the sightline closes behind the resident, not the corridor")
	await photo("3procession")
	await walk_to(Rite.RETURN_STEP)
	await use(Rite.EXIT)
	check(not hall.inside(p.position) and not f.done.has("seventh"),"retreat does not unlock the bed")
	var saved=c.model.data.members[c.member_tokens[p.peer_id]].position
	check(Vector3(saved[0],saved[1],saved[2]).distance_to(hall.landing())<.13,"temporary room does not strand an offline resident")
	await use(Rite.DOOR)
	check(hall.local_beat()==Rite.ANSWER,"the pair is still in hand after coming back")
	await walk_to(Rite.PLACE_STEP)
	look(Rite.REST)
	await photo("3before")
	await use(Rite.REST)
	await frames_in_room(44)
	await photo("3after")

func theatre():
	await walk_to(Rite.LIGHT)
	p.yaw=0; p.pitch=0; await frames_in_room(26)
	check(hall.local_beat()==Rite.ANSWER,"in the follow spot")
	await photo("4find")
	await walk_to(Rite.LIGHT+Vector3.RIGHT*Rite.mark(f))
	p.yaw=0.; p.pitch=0.; await frames_in_room(57)
	check(hall.local_beat()==Rite.CLAIM,"physically aligned on the lit strip")
	await photo("4match")
	await walk_to(Vector3(0,0,-8.58))
	await use(Rite.STRING)
	p.yaw=PI; p.pitch=-.14; await frames_in_room(56)
	if is_instance_valid(hall.stage):
		check(hall.stage.wings.shadows.visible_instance_count==6 and not hall.stage.cord.visible,"all six shadows leave the screen")
	await photo("4company")
	await walk_to(Vector3(0,0,-4.387))
	await photo("4return")

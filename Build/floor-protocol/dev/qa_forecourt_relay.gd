extends "res://dev/qa_kit_relay.gd"
## Two real residents in separate game processes. Stage only the remaining
## metre of the push. After that, the two sets of eyes and feet are live.
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const GUEST=Vector3(-8.9,.03,4.37)
const DOCK_OFFSET=.93
var wake_heard=false
var obscured=false

func bank_at_crossing():
	var stage=c.five_day.air.other.stage
	if is_instance_valid(stage) and stage.mounted and stage.wrap.visible:
		var breath=stage.smoke.get_shader_parameter("breath")
		if breath is Vector4 and breath.x>=.98: obscured=true

func road() -> Dictionary:
	return c.public.five_day.world.get("fuel",{}).get("road",{})

func clock_on_road() -> float:
	var wave=road().get("wave",-1.)
	return c.public.five_day.event_seconds-wave if wave>=0. else -1.

func stage_push(visitor: int):
	var w=c.five_day
	w.Rules.enter(c.model,"D2-03")
	c.public=c.model.public_view()
	w.initialize_event()
	var f=c.model.data.five_day
	var cart=w.fuel.CART_END+Vector3.BACK*DOCK_OFFSET
	f.done.register=true
	w.fuel.effect("D2-03","register",{"id":1})
	f.world.fuel.cart=[cart.x,cart.y,cart.z]
	c._restore_pose(c.ORIGIN+cart+Vector3(0,.03,1.18))
	var at=w.fuel.passage.bay+GUEST
	var partner=game.players[visitor]
	partner.position=at; partner.target_pos=at; partner.last_safe=at
	c._restore_pose.rpc_id(visitor,at)
	w.commit()

func face_point(at: Vector3):
	var d=at-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await step(5)

func listen_at_glass():
	if wake_heard or c.dialogue_audio.current.get("station","")!="five_fuel_wake": return
	var v=c.dialogue_audio.current_voice
	if not is_instance_valid(v) or not v.player.playing: return
	wake_heard=true
	check(v.player is AudioStreamPlayer3D and v.player.global_position.distance_to(p.camera.global_position)<2.4 and clock_on_road()<Sheet.BACK,"clerk reaches my ears before the street returns")

func fleet_at_crest(stage):
	var installed=not stage.Stock.Cars.path_for(stage.Stock.TAXI).is_empty()
	var procession=stage.procession
	check(procession.revealed==24 and stage.chorus.fields.size()==8,"all rings and directional stems")
	var budget={"NearFleet":44,"MiddleFleet":288,"HorizonFleet":4464}
	if installed: budget.CabLamps=44
	check(procession.get_child_count()==budget.size(),"no individual cars outside the articulated lanes")
	for key in budget:
		var batch=procession.get_node(key).multimesh
		check(batch.instance_count==budget[key] and batch.visible_instance_count==budget[key],"bounded, fully revealed "+key)
		var upper=batch.get_instance_transform(0).origin
		var lower=batch.get_instance_transform(1).origin
		check((upper*Vector3(1.,-1.,1.)).distance_to(lower)<.001,"reflection shares the ring "+key)
	if installed:
		check(procession.get_node("NearFleet").multimesh.mesh==stage.traffic[0].above.get_node("Distant").mesh,"near ring reuses the distant saloon, not its door rigs")
	for lane in stage.traffic:
		check(lane.roof.transform.is_equal_approx(lane.reflection.transform) and lane.reflection.visible==lane.roof.visible,"lake follows this observer's taxi")
		check(lane.tires.size()==4 and lane.wet_wheels.size()==4 and lane.grips.size()==2,"four reflected wheels, two live hands")
		for hand in lane.grips:
			check(lane.roof.is_ancestor_of(hand),"hand hangs under the real roof")
		for node in lane.reflection.find_children("*","Node3D",true,false):
			if node.get_script()==stage.Hand: check(false,"lake must not reach back")
		for i in lane.tires.size():
			check(is_equal_approx(lane.tires[i].rotation.x,lane.wet_wheels[i].rotation.x),"shared wheel phase")
		if installed:
			check(lane.above.get_meta("stock")==stage.Stock.TAXI and lane.below.get_meta("stock")==stage.Stock.TAXI,"same body on both sides of water")

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"two residents",15.): return
	p=game.local_player
	game.pointer.engaged=true
	var visitor=game.players.keys().filter(func(id):return id!=1)[0]
	if not await join_at("spawn"): return
	if host: stage_push(visitor)
	var w=c.five_day
	var passage=w.fuel.passage
	var mark=c.ORIGIN+w.fuel.CART_END+Vector3(0,.03,DOCK_OFFSET+1.18) if host else passage.bay+GUEST
	if not await wait_for(func():return c.public.five_day.event=="D2-03" and p.global_position.distance_to(mark)<.35,"start at different points on the apron",15.): return
	await step(20)
	if host: await point_at(c.targets.five_fuel_cart)
	else: await face_point(p.camera.global_position+Ground.flat(GUEST))
	if not await join_at("looking-away"): return
	if host:
		if not check(c.aim()=="five_fuel_cart","live grip at the dock"): return
		key(KEY_E)
		for i in 250:
			if c.public.five_day.done.has("cart"): break
			held_poll(KEY_E)
			await step()
		key(KEY_E,false)
	if not await wait_for(func():return c.public.five_day.done.has("cart"),"host finishes the shared push",15.): return
	await step(37)
	if not check(road().is_empty() and not passage.sees_bay(c,p),"the original cry starts with both looking away"): return
	var before=Ground.flat(p.global_position-passage.bay)
	var revision=p.trail_revision
	var visual=DisplayServer.get_name()!="headless"
	if not await join_at("dock"): return
	if visual: process_frame.connect(bank_at_crossing)
	if not host: await point_at(c.targets.five_fuel_bay)
	if not await wait_for(func():return not road().is_empty(),"the remote gaze opens one common road",8.): return
	check(road().witnesses==[visitor],"only the guest saw bay 03")
	if not await wait_for(func():return passage.inside(p.global_position) and c.public.five_day.event_seconds-road().opened>1.7,"both arrive on the upper floor",10.): return
	check(p.trail_revision==revision+1 and Ground.flat(p.global_position-passage.centre).distance_to(before)<.23,"entry preserves the individual offset")
	var stage=w.air.other.stage
	if visual:
		process_frame.disconnect(bank_at_crossing)
		check(obscured,"black fog closes on this eye")
		if not check(is_instance_valid(stage) and stage.mounted and stage.highway.is_visible_in_tree(),"inverted road mounted on this screen"): return
		check(stage.visible_car!=host and stage.traffic[0].roof.is_visible_in_tree()!=host,"only the player looking sees the first taxi")
	await shot("bay-first-look")
	if not await join_at("one-witness"): return
	await face_point(passage.centre+Vector3.UP*2.59)
	if visual: check(stage.visible_car and stage.traffic[0].roof.is_visible_in_tree(),"the second observer can turn freely")
	check(road().wave<0.,"no timer substitutes for walking")
	if not await join_at("both-see"): return
	if not host and not await walk_line("guest approaches across the water",passage.centre+Vector3(-3.46,0.,-.58)): return
	if not await wait_for(func():return clock_on_road()>=0.,"guest movement accepted by the host",15.): return
	var onset=road().wave
	if host and not await walk_line("host leaves the handle's position",passage.centre+Vector3(-8.95,0.,1.87)): return
	await face_point(passage.centre+Vector3.UP*2.59)
	await step(14)
	var offset=Ground.flat(p.global_position-passage.centre)
	var heading=p.yaw
	await shot("bay-crest")
	if not await wait_for(func():return clock_on_road()>8.51,"crest reaches the horizon",22.): return
	check(road().wave==onset and not road().called,"one front, neither step restarts it")
	if visual: fleet_at_crest(stage)
	await shot("bay-horizon")
	obscured=false
	if visual: process_frame.connect(bank_at_crossing)
	process_frame.connect(listen_at_glass)
	var home=await wait_for(func():return c.public.five_day.done.has("empty"),"both wake to the glass knock",15.)
	process_frame.disconnect(listen_at_glass)
	if visual:
		process_frame.disconnect(bank_at_crossing)
		check(obscured,"the return has its own black cover")
	if not home: return
	check(wake_heard and road().is_empty() and not passage.inside(p.global_position),"wake heard and no residual road")
	check(p.trail_revision==revision+2 and absf(angle_difference(p.yaw,heading))<.03,"only two crossings, preserving the final gaze")
	check(Ground.flat(p.global_position-passage.bay).distance_to(offset)<.2,"individual final walking offset is restored")
	check(c.handbook.destination()=="five_fuel_counter" and not c.public.five_day.done.has("manager"),"the question still belongs to a player")
	await shot("bay-awake")
	if not await join_at("back"): return
	await step(14)
	for other in game.players.values():
		check(not passage.inside(other.global_position),"no resident stranded upstairs")
	await join_at("both-home")

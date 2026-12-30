extends "res://dev/qa_watch_round.gd"
## Vehicle-only field pass. Reuses the normal D1-01 setup and isolated
## checkpoint in qa_five_day_continuous; no progression required.
const Cars=Desk.Cars
const Paint=Desk.Paint
var key_car="elva"

func route():
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	rides=c.rides; origin=p.position
	baseline=c.model.data.duplicate(true)
	shots=DisplayServer.get_name()!="headless" and "--photos" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--model="): key_car=arg.trim_prefix("--model=")
	var power=c.phone_power.ensure(1)
	power.settings.airplane=false; power.settings.cellular=true; power.cellular_seconds=600.
	c.model.data.five_day.branches.network_repaired=true
	c.sync_state(); await step(5)
	var token=c.member_tokens[1]
	var data=c.model.data
	var balance=c.social.cents()
	check(not Cars.path_for(key_car).is_empty(),"installed "+key_car)
	for slot in [94.4,90.75,80.65,77.02]:
		var at=rides.delivery_at(key_car,Vector3(slot,.159,69.6),0.)
		print("CAR SLOT ",slot," ",at.origin-c.ORIGIN)
	check(not rides.delivery_at(key_car,Vector3(0,0,417),0.).origin.is_finite(),"out-of-bounds appointment")
	c.perform(1,"ride_order",key_car,"buy:0:1")
	check(not data.watch_round.has(key_car),"no car sales at the duty desk")
	c.perform(1,"ride_order",key_car,"loan")
	await step(6)
	if check(rides.vehicles.has(key_car),"shared car rolls out: "+c.notice.text):
		var v=rides.vehicles[key_car]
		var fresh=data.watch_round[key_car]
		var at=v.frame.origin
		print("CAR BAY ",key_car," ",at-c.ORIGIN," ",v.motion.yaw)
		check(not fresh.get("private",false) and c.social.cents()==balance,"public car free, no title")
		c.perform(1,"ride_order",key_car,"loan")
		check(not data.watch_round.has(key_car+"_2") and at==v.frame.origin,"one trial per model")
		var paint={"body":"23847b","finish":"metallic","rim":"ab744b","rim_finish":"satin"}
		var code=Paint.encode(paint)
		var quote="...:"+code
		c.perform(1,"ride_paint",key_car,quote)
		if key_car not in Cars.DUTY:
			check(fresh.get("paint")==paint,"repaint delivered to same instance")
			c.perform(1,"ride_paint",key_car,"...:bf1761.matte..")
			check(fresh.get("paint")==paint,"stale paint refused")
			c.perform(1,"ride_paint",key_car,code+":...")
			check(not fresh.has("paint"),"factory paint restored")
			var private_key=Desk.add_private(data,token,key_car,[],paint)
			check(private_key==key_car+"_2" and data.watch_round[private_key].paint==paint,"private serial and independent paint")
		else:
			check(not fresh.has("paint") and Desk.add_private(data,token,key_car,[],paint)=="","duty vehicle never for sale")
		c.sync_state()
		await on_road(v)
		if not rides.riders.is_empty():
			for who in rides.riders.keys(): rides.leave(who)
		var charge=Desk.Power.level(data.watch_round[key_car],true)
		c.perform(1,"ride_order",key_car,"store")
		check(not rides.vehicles.has(key_car) and fresh.park.is_empty(),"return to garage")
		c.perform(1,"ride_order",key_car,"recall")
		check(rides.vehicles.has(key_car) and is_equal_approx(Desk.Power.level(fresh,true),charge),"recall keeps fuel")
		if rides.vehicles.has(key_car):
			var file="user://temporary-car.json"
			var other=c.model.get_script().new()
			c.remember_member(1)
			var ok=c.model.save_game(file) and other.load_game(file)
			check(ok,"vehicle save and reload without seat occupants")
			if ok: check(Desk.valid(other.data) and is_equal_approx(Desk.Power.level(other.data.watch_round[key_car],true),charge),"fuel survives checkpoint")
			if other is Node: other.free()
	clear_actors()
	rides.reset()
	c.model.data=baseline; c.sync_state()
	p.global_position=origin; p.last_safe=origin; p.target_pos=origin; p.velocity=Vector3.ZERO
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	await step(9)

func clear_actors():
	for id in range(2,9):
		if game.players.has(id):
			game.players[id].queue_free()
			game.players.erase(id); game.roster.erase(id); c.member_tokens.erase(id)

func to_door(person,v,side: float,z: float):
	person.global_position=v.frame*Vector3(side*(v.spec.hull.x*.5+.58),.034,z)
	person.velocity=Vector3.ZERO; person.target_pos=person.position; person.last_safe=person.position
	person.yaw=wrapf(v.motion.yaw+side*PI*.5,-PI,PI); person.target_yaw=person.yaw
	person.face_yaw(person.yaw); person.pitch=-.34
	await step(6)
	print("CAR DOOR ",person.peer_id," ",person.position-c.ORIGIN," ",rides.hint(person))

func new_passenger(id: int):
	game.roster[id]=game.roster[1].duplicate(true)
	game.roster[id].name="搭乘验收"+str(id); game.roster[id].role=(id-1)%4
	game.roster[id].skin=game.cast.uniform((id-1)%4)
	game._spawn_player(id); c.member_tokens[id]=str(id).repeat(64)
	return game.players[id]

func body_fit(v,actor):
	var rec=rides.riders[actor.peer_id]
	if not rec.has("measure") or rec.measure.is_empty(): return
	var to_seat=v.hull.global_transform.affine_inverse()
	print("CAR FIT ",actor.peer_id," seat ",rec.seat," hip ",rec.measure[0]," head ",rec.measure[1]," hands ",rec.measure[2]," feet ",rec.measure[3]," camera ",to_seat*p.camera.global_position)

var samples=[]
var prev_frame=0
func timed_frame():
	var now=Time.get_ticks_usec()
	if prev_frame: samples.append((now-prev_frame)*.001)
	prev_frame=now

func sample_start():
	if not shots: return
	prev_frame=0; samples.clear()
	RenderingServer.frame_post_draw.connect(timed_frame)

func sample_end(section: String):
	if not shots: return
	RenderingServer.frame_post_draw.disconnect(timed_frame)
	if samples.size()<2: return
	samples.sort()
	var mean=samples.reduce(func(a,b):return a+b,0.)/samples.size()
	print("CAR FRAMES ",section," ",root.size," count=",samples.size()," ms_avg=",snappedf(mean,.01)," p50=",snappedf(samples[samples.size()>>1],.01)," p95=",snappedf(samples[floori(.95*samples.size())],.01)," fps=",snappedf(1000./mean,.1)," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func on_road(v):
	await to_door(p,v,-1.,Cars.hip(v.code,0).z)
	await photo("car-"+v.code+"-arrival")
	tap_e(); await step(22)
	if not check(v.seats[0]==1,"driver takes left seat · "+c.notice.text): return
	check(v.car and v.seats.size()==Cars.seat_count(key_car) and not v.ready_to_move(),"entry keeps parking brake on")
	rides.riders[1].measure=[]
	await photo("car-"+v.code+"-open",1.66,-.22)
	await step(58); await process_frame
	check(v.ready_to_move() and p.traversing and p.camera.cull_mask==1048573,"driver settled, chase view")
	body_fit(v,p)
	await photo("car-"+v.code+"-driver",2.55,-.23)
	var passenger=new_passenger(2)
	await to_door(passenger,v,1.,Cars.hip(v.code,1).z)
	c.perform(2,"ride_mount",v.key,str(v.generation))
	if not check(v.seats[1]==2,"passenger sits in right seat"): return
	rides.riders[2].measure=[]
	await step(83); await process_frame
	body_fit(v,passenger)
	rides.accept(2,c.session_clock_epoch,v.generation,Vector2(1,1),true,false)
	check(v.stick==Vector2.ZERO,"passenger cannot steer")
	await photo("car-"+v.code+"-front",PI,-.147)
	await photo("car-"+v.code+"-rear",-.63,-.178)
	await photo("car-"+v.code+"-chase")
	await step(24)
	sample_start()
	if shots: await step(108)
	sample_end("parked")
	var before=v.frame.origin
	Input.action_press("forward")
	sample_start()
	await step(62)
	sample_end("launch")
	print("CAR DRIVE ",v.frame.origin-c.ORIGIN," · ",v.motion.speed," m/s · ",v.meters," m")
	check(v.motion.speed>2. and v.meters>1.,"loaded car accelerates down the lane")
	await photo("car-"+v.code+"-moving")
	Input.action_press("right")
	await step(8)
	body_fit(v,p)
	await photo("car-"+v.code+"-corner",1.16,-.21)
	Input.action_release("right"); Input.action_release("forward")
	c.perform(2,"ride_park",v.key,str(v.generation)); await step(42)
	await photo("car-"+v.code+"-step",-1.71,-.25)
	await step(92)
	check(v.seats[0]==1 and v.seats[1]==0 and not passenger.traversing,"independent passenger stop and exit")
	check(not v.rolling() and before.distance_to(v.frame.origin)>1. and rides.service.level(c,v)<100.,"physical travel consumed fuel")
	tap_e(); await step(73)
	check(not rides.riders.has(1) and not p.traversing and p.collision_mask==9 and p.camera.cull_mask==1048571,"driver clears chassis, restores walking camera")
	check(c.handbook.markers.trail.mode==c.handbook.markers.trail.Mode.WALK,"street arrows return to walk")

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
	var list=Cars.keys() if "--all" in OS.get_cmdline_user_args() else [key_car]
	check("elva" in Cars.keys(),"base model installed")
	if "--full-fleet" in OS.get_cmdline_user_args():
		for model in Cars.MODELS:
			check(model in list,"vehicle pass includes "+model)
	print("CAR FLEET ",list)
	for code in list:
		key_car=code
		if not check(not Cars.path_for(key_car).is_empty(),"installed "+key_car): continue
		if "--pump-only" in OS.get_cmdline_user_args():
			c.perform(1,"ride_order",key_car,"loan")
			await step(5)
			if check(rides.vehicles.has(key_car),"issued before tow: "+key_car): await pump(rides.vehicles[key_car])
		else: await test_model()
		clear_actors()
		p.global_position=origin; p.last_safe=origin; p.target_pos=origin; p.velocity=Vector3.ZERO
		if rides.vehicles.has(key_car): c.perform(1,"ride_order",key_car,"store")
		await step(5)
	rides.reset()
	c.model.data=baseline; c.sync_state()
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	await step(9)

# A long car's bumper reaches the sensor well before the driver's seat.
# Test the fitted car box against the actual rear frame without relocating
# the car, which is about to be boarded on the street.
func shutter_fit(v):
	var door=c.targets.garage_rear
	var pose=door.global_transform
	pose.origin=door.to_global(Vector3(0,-door.get_child(0).shape.size.y*.5+.1,-7.))
	var probe={"frame":pose,"motion":{"speed":-2.},"footprint":v.footprint}
	var gap=rides.Shutter.approach_gap(door,probe)
	check(absf(gap-(7.-v.footprint.end.z))<.002,"rear shutter measures the reversing bumper: "+v.code)
	probe.frame.origin+=pose.basis.x*4.
	check(not is_finite(rides.Shutter.approach_gap(door,probe)),"no lift through the wall beside the garage: "+v.code)
	probe.frame=Transform3D(pose.basis*Basis(Vector3.UP,PI*.5),pose.origin+pose.basis.z*5.)
	check(not is_finite(rides.Shutter.approach_gap(door,probe)),"passing across the rear door does not trigger it: "+v.code)

func test_model():
	var token=c.member_tokens[1]
	var data=c.model.data
	var balance=c.social.cents()
	var spots=0
	for slot in [94.4,90.75,80.65,77.02]:
		var at=rides.delivery_at(key_car,Vector3(slot,.159,69.6),0.)
		if at.origin.is_finite(): spots+=1
	check(spots==0 if key_car in Cars.DUTY else spots>=1,"dealership slots: "+key_car+" "+str(spots))
	check(not rides.delivery_at(key_car,Vector3(0,0,417),0.).origin.is_finite(),"out-of-bounds appointment")
	c.perform(1,"ride_order",key_car,"buy:0:1")
	check(not data.watch_round.has(key_car),"no car sales at the duty desk")
	c.perform(1,"ride_order",key_car,"loan")
	await step(6)
	if check(rides.vehicles.has(key_car),"shared car rolls out: "+c.notice.text):
		var v=rides.vehicles[key_car]
		shutter_fit(v)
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
		if key_car=="elva": await dry_exit(v)
		await on_road(v)
		if not rides.riders.is_empty():
			for who in rides.riders.keys(): rides.leave(who)
		var charge=Desk.Power.level(data.watch_round[key_car],true,key_car)
		c.perform(1,"ride_order",key_car,"store")
		check(not rides.vehicles.has(key_car) and fresh.park.is_empty(),"return to garage")
		c.perform(1,"ride_order",key_car,"recall")
		check(rides.vehicles.has(key_car) and is_equal_approx(Desk.Power.level(fresh,true,key_car),charge),"recall keeps fuel")
		if rides.vehicles.has(key_car):
			var file="user://temporary-car.json"
			var other=c.model.get_script().new()
			c.remember_member(1)
			var ok=c.model.save_game(file) and other.load_game(file)
			check(ok,"vehicle save and reload without seat occupants")
			if ok: check(Desk.valid(other.data) and is_equal_approx(Desk.Power.level(other.data.watch_round[key_car],true,key_car),charge),"fuel survives checkpoint")
			if other is Node: other.free()
		if "--pump" in OS.get_cmdline_user_args() and rides.vehicles.has(key_car):
			await pump(rides.vehicles[key_car])

func exit_barrier(rails,centre: Vector3,span: Vector3):
	var box=CollisionShape3D.new()
	box.shape=BoxShape3D.new(); box.shape.size=span
	box.position=centre; rails.add_child(box)
	return box

func dry_exit(v):
	await to_door(p,v,-1.,Cars.hip(v.code,0).z)
	tap_e(); await step(84)
	if not check(v.seats[0]==1 and v.ready_to_move(),"driver seated before dry stop"): return
	# Thin walls leave clear pavement behind them. Neither the initial
	# search nor the last frame of a door animation may cross a wall.
	var rails=StaticBody3D.new()
	c.map.add_child(rails); rails.global_transform=v.frame
	var hull=v.footprint
	var side=Vector3(hull.size.x*.5+.12,0.,0.)
	var centre=Vector3(0.,1.,hull.get_center().z)
	var span=Vector3(.08,2.,hull.size.z+.5)
	var left=exit_barrier(rails,centre-side,span)
	exit_barrier(rails,centre+side,span)
	for edge in [hull.position.z-.12,hull.end.z+.12]:
		exit_barrier(rails,Vector3(0.,1.,edge),Vector3(hull.size.x+.5,2.,.08))
	await step(3)
	tap_e(); await step(4)
	check(v.seats[0]==1 and not v.parking and not v.dismount[0],"powered driver can still reposition when boxed in")
	var row=c.model.data.watch_round[v.key]
	var fuel=rides.service.level(c,v)
	Desk.Power.set_level(row,true,.000001,v.code)
	v.travel_this_tick=1.
	rides.service.burn(c,v,0.)
	await step(22)
	check(not v.powered and v.parking and v.dismount[0] and p.traversing and not rides.road.exit_for(p,v,0).is_finite(),"dry stop stays queued and never crosses a thin wall")
	left.free(); await step(22)
	check(v.passages.get(0,{}).get("out",false),"cleared driver side starts automatic exit")
	left=exit_barrier(rails,centre-side,span)
	await step(75)
	check(v.parking and v.dismount[0] and v.seats[0]==1 and p.traversing,"a newly blocked door cannot teleport the driver back to pickup")
	left.free(); await step(148)
	var local=v.frame.affine_inverse()*p.global_position
	check(not p.traversing and not v.occupied() and not v.parking and local.x<-hull.size.x*.5 and local.x>-side.x-.7 and c.residential_space.supported(c,p.global_position),"driver automatically reaches nearby supported ground on the clear side")
	rails.free()
	Desk.Power.set_level(row,true,fuel,v.code)
	v.powered=true; c.sync_state()
	await step(4)

func pump(v):
	var row=c.model.data.watch_round[v.key]
	var service=rides.service
	row.fuel=0.; v.powered=false; c.sync_state()
	c.request("ride_order",v.key,"tow"); await step(4)
	if not check(service.in_lane(c,v) and row.fuel==0.,"dry tow to 02: "+v.code):
		print("CAR TOW ",v.key," at ",v.frame.origin-c.ORIGIN," cap ",v.frame*v.cap()-c.ORIGIN-Desk.Power.PUMP," fuel ",row.fuel," ",c.notice.text)
		return
	var cap=v.frame*v.cap()
	var spot=Vector3(cap.x-.716,v.frame.origin.y+.04,cap.z)
	p.global_position=spot; p.target_pos=spot; p.last_safe=spot; p.velocity=Vector3.ZERO
	p.yaw=-PI*.5; p.target_yaw=p.yaw; p.face_yaw(p.yaw); p.pitch=-.78
	await step(20)
	if not check(rides.nearest(p)==v and service.can_fill(rides,p,v),"right-rear cap reachable: "+v.code):
		print("CAR PUMP ",v.code," at ",v.frame.origin-c.ORIGIN," foot ",p.global_position-c.ORIGIN," cap ",cap-c.ORIGIN," nearest ",rides.nearest(p)==v," hint ",rides.hint(p))
		return
	Input.action_press("rules"); key(KEY_R); await step(92)
	check(service.busy(v.key) and row.fuel>0. and row.fuel<Desk.Power.flow(v.key),"hold R feeds tank after contact: "+v.code)
	await photo("car-"+v.code+"-pump")
	Input.action_release("rules"); key(KEY_R,false); await step(60)
	check(service.session.is_empty() and v.powered and row.fuel>0.,"partial tank preserved and nozzle stowed")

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
	print("CAR FIT ",v.code," id ",actor.peer_id," seat ",rec.seat," hip ",rec.measure[0]," head ",rec.measure[1]," hands ",rec.measure[2]," feet ",rec.measure[3]," camera ",to_seat*p.camera.global_position)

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

func check_chase(v):
	var rec=rides.riders[1]
	var base=v.frame
	var rear=base*Vector3(0.,.145,v.spec.hull.y+v.spec.size.z*.5)
	var lens=p.camera
	var y=lens.unproject_position(rear).y/root.get_visible_rect().size.y
	check(y<.829 and y>.51,"rear bumper clears instruments: "+v.code+" "+str(y))
	if v.code not in ["elva","frackhearth"]: return
	rides.Rider.look(p,rec,Vector2(190.,27.))
	await step(5)
	var held=rec.orbit
	var rear_action=rides.Rider.Cabin.REAR
	Input.action_press(rear_action)
	await step(4)
	check(rec.glance and rec.chase.basis.z.dot(base.basis.z)<-.71,"Alt sees approach from rear")
	Input.action_release(rear_action)
	await step(4)
	check(not rec.glance and absf(held)>.04 and is_equal_approx(held,rec.orbit),"release restores manual camera")
	key(KEY_G); key(KEY_G,false)
	await step(34)
	check(absf(rec.orbit)<.015 and rec.chase.basis.z.dot(base.basis.z)>.9 and base==v.frame,"G re-centres stationary chase without moving car")

func on_road(v):
	await to_door(p,v,-1.,Cars.hip(v.code,0).z)
	await photo("car-"+v.code+"-arrival")
	tap_e(); await step(22)
	if not check(v.seats[0]==1,"driver takes left seat · "+c.notice.text): return
	check(v.car and v.seats.size()==Cars.seat_count(key_car) and not v.ready_to_move(),"entry keeps parking brake on")
	rides.riders[1].measure=[]
	await photo("car-"+v.code+"-open")
	await step(58); await process_frame
	check(v.ready_to_move() and p.traversing and p.camera.cull_mask==1048573,"driver settled, chase view")
	if shots:
		for layer in v.EXHAUST:
			var emitter=v.sound[layer]
			check(emitter.stream==v.EXHAUST[layer] and emitter.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,v.code+" shared engine loop "+layer)
		check(v.sound.Low.playing and not v.sound.Boost.playing,"only the low layer runs at idle")
	if shots and c.public.five_day.event=="D1-01": check(not v.light.visible and not v.reflection.visible and v.motion.wet==0.,"dry daylight: running lamps only")
	if shots and c.public.five_day.event=="D1-05": check(v.light.visible and v.reflection.visible and v.motion.wet>.51,"rain and dusk: beams and reduced grip")
	body_fit(v,p)
	await step(18)
	await check_chase(v)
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
	if "--full" in OS.get_cmdline_user_args():
		await fill_cabin(v)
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
	check(v.motion.speed>2. and v.meters>1. and v.clean,"loaded car accelerates down the lane: "+v.code)
	if shots:
		for layer in v.EXHAUST:
			var emitter=v.sound[layer]
			if emitter.playing:
				check(emitter.max_db<=emitter.volume_db+4.01 and emitter.pitch_scale>.41 and emitter.pitch_scale<2.18,v.code+" bounded near-field "+layer)
	await photo("car-"+v.code+"-moving")
	Input.action_press("right")
	await step(8)
	body_fit(v,p)
	await photo("car-"+v.code+"-corner",1.16,-.21)
	Input.action_release("right"); Input.action_release("forward")
	c.perform(2,"ride_park",v.key,str(v.generation)); await step(42)
	await photo("car-"+v.code+"-step",1.41,-.25)
	await step(92)
	check(v.seats[0]==1 and v.seats[1]==0 and not passenger.traversing,"independent passenger stop and exit")
	check(not v.rolling() and before.distance_to(v.frame.origin)>1. and rides.service.level(c,v)<100.,"physical travel consumed fuel")
	tap_e(); await step(73)
	check(not rides.riders.has(1) and not p.traversing and p.collision_mask==9 and p.camera.cull_mask==1048571,"driver clears chassis, restores walking camera")
	if shots: check(not v.sound.Low.playing and not v.sound.Boost.playing,"engine stops when the driver steps out")
	check(c.handbook.markers.trail.mode==c.handbook.markers.trail.Mode.WALK,"street arrows return to walk")
	if "--full" in OS.get_cmdline_user_args() and v.occupied():
		var old=v.generation
		var next=v.seats[2]
		if next==0: return
		c.perform(next,"ride_take",v.key,str(old))
		await step(84)
		check(next!=0 and v.seats[0]==next and v.generation!=old and v.ready_to_move(),"remaining passenger takes wheel")
		for id in v.seats.duplicate():
			if id!=0: c.perform(id,"ride_park",v.key,str(v.generation))
		await step(70*(v.seats.size()-2))
		check(not v.occupied() and not v.parking,"queued occupants exit without losing a request: "+str(v.seats))

func fill_cabin(v,first=2,inspect=true):
	# Fill outboard seats before the middle of a three-wide bench.
	var order=[]
	for i in range(first,v.seats.size()):
		if Cars.hip(v.code,i).x!=0.: order.append(i)
	for i in range(2,v.seats.size()):
		if Cars.hip(v.code,i).x==0.: order.append(i)
	for i in order:
		var hip=Cars.hip(v.code,i)
		var person=new_passenger(i+1)
		await to_door(person,v,-1. if hip.x<0. else 1.,hip.z)
		c.perform(person.peer_id,"ride_mount",v.key,str(v.generation))
		if not check(v.seats[i]==person.peer_id,"assigned "+v.code+" "+Cars.place(v.code,i)+" "+str(v.seats)): return
		if inspect: rides.riders[person.peer_id].measure=[]
		await step(19)
	await step(89); await process_frame
	check(v.ready_to_move() and not v.seats.has(0),"all "+str(v.seats.size())+" aboard, doors shut")
	if not inspect: return
	for i in order: body_fit(v,game.players[i+1])
	var extra=new_passenger(8)
	await to_door(extra,v,1.,.2)
	c.perform(8,"ride_mount",v.key,str(v.generation))
	check(8 not in v.seats and not extra.traversing,"no extra passengers on "+v.code)
	extra.global_position=origin; extra.target_pos=origin; extra.last_safe=origin

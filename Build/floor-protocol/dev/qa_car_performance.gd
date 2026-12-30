extends "res://dev/qa_road_cars.gd"
## Run with FLOOR_PROTOCOL_QA_TIMING=realtime, a real viewport and temporary
## D1-01 profile. No picture readback between frame stamps. Activation,
## shader warm-up, photographs and moving windows are kept separate.
const GROUP_SIZE=64
var measured={}
var mark_us=0
var bucket={}

func open_window(label: String):
	if not measured.has(label):
		measured[label]={"wall":[],"gpu":[],"cpu":[],"physics":[],"setup":[],"draw":[],"shadow":[],"tris":[]}
	bucket=measured[label]
	mark_us=0
	RenderingServer.frame_post_draw.connect(vehicle_stamp)

func close_window():
	RenderingServer.frame_post_draw.disconnect(vehicle_stamp)

func vehicle_stamp():
	var now=Time.get_ticks_usec()
	if mark_us:
		var rid=root.get_viewport_rid()
		bucket.wall.append((now-mark_us)*.001)
		bucket.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		bucket.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		bucket.physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)
		bucket.setup.append(RenderingServer.get_frame_setup_time_cpu())
		bucket.draw.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		bucket.shadow.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		bucket.tris.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	mark_us=now

func frame_report(label: String):
	var data=measured[label]
	if not check(data.wall.size()>1,label+" has real rendered frames"): return
	var line="CAR PROFILE %s %s %s n=%d"%[key_car,root.size,label,data.wall.size()]
	for item in data:
		var series=data[item]
		series.sort()
		var n=series.size()
		var mean=series.reduce(func(a,b):return a+b,0.)/n
		if item=="wall":
			line+=" fps=%.2f"%[1000./mean]
		line+=" %s(mean/50/95)=%.2f/%.2f/%.2f"%[item,mean,series[n>>1],series[ceili(.95*n)-1]]
	print(line)

func test_model():
	if not check(qa_timing=="realtime" and native_route_scheduler and DisplayServer.get_name()!="headless","native scheduler, rendered"): return
	c.perform(1,"ride_order",key_car,"loan")
	await step(6)
	if not check(rides.vehicles.has(key_car),"loaned "+key_car): return
	var v=rides.vehicles[key_car]
	await to_door(p,v,-1.,Cars.hip(v.code,0).z)
	tap_e(); await step(101)
	if not check(v.seats[0]==1 and v.ready_to_move(),"seat and parking brake"): return
	var loaded="--full" in OS.get_cmdline_user_args()
	measured.clear()
	var rid=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	if loaded:
		# Only the additional people change. Keep the same scene and lens.
		await step(160)
		open_window("solo")
		for i in GROUP_SIZE*2+1: await RenderingServer.frame_post_draw
		close_window()
		await fill_cabin(v,1,false)
	print("CAR RENDER ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",v.frame.origin-c.ORIGIN," yaw=",v.motion.yaw," eyes=",p.camera.global_position-c.ORIGIN," fov=",p.camera.fov," scale=",root.scaling_3d_scale," occupants=",v.seats.size()-v.seats.count(0))
	await step(160)
	# ABBA. Only the vehicle assembly (including its headlamps and contact
	# shadow) changes. Keep the driver's mesh, camera, HUD and street live.
	var lens=p.camera.global_transform
	for show in [true,false,false,true]:
		v.visuals.visible=show
		for j in 12: await RenderingServer.frame_post_draw
		var label="parked" if show else "no_shell"
		open_window(label)
		for j in GROUP_SIZE+1: await RenderingServer.frame_post_draw
		close_window()
		check(p.camera.global_position.distance_to(lens.origin)<.025 and p.camera.global_basis.z.dot(lens.basis.z)>.999,"fixed chase lens "+label)
	await photo("car-"+key_car+"-profile")
	await course(v)
	if "--north" in OS.get_cmdline_user_args() and v.clean: await street_run(v)
	RenderingServer.viewport_set_measure_render_time(rid,false)
	for label in measured: frame_report(label)
	if rides.riders.has(1):
		for id in v.seats.duplicate():
			if id!=0: c.perform(id,"ride_park",v.key,str(v.generation))
		for i in 91*v.seats.size():
			if not v.occupied(): break
			await step()
	check(not p.traversing and not v.occupied(),"walk away from timed car")

func course(v):
	var initial=v.frame
	var m=v.motion
	var to_speed=9.
	var peak=0.
	var drift=0.
	var max_step=0.
	var before=p.camera.global_position
	# A real lane, no teleports or artificial time changes. Reach the
	# same entry speed with each engine before the handbrake impulse.
	open_window("moving")
	Input.action_press("forward"); Input.action_press("sprint")
	for i in 200:
		await step(1)
		max_step=maxf(max_step,p.camera.global_position.distance_to(before))
		before=p.camera.global_position
		peak=maxf(peak,m.speed)
		if peak>=to_speed or not v.clean: break
	Input.action_release("sprint")
	check(peak>=to_speed and v.clean,"unobstructed run-up")
	Input.action_press("right"); Input.action_press("jump")
	for i in 19:
		await step(1)
		drift=maxf(drift,m.skid)
	Input.action_release("jump"); Input.action_release("right")
	Input.action_press("left"); Input.action_release("forward")
	await step(13)
	Input.action_release("left")
	Input.action_press("back")
	for i in 49:
		await step(1)
		if m.speed<=.04: break
	var braking=m.speed
	close_window()
	Input.action_release("back")
	check(drift>.45 and is_instance_valid(v.traces) and v.traces.multimesh.visible_instance_count>=4,"handbrake draws both rear tracks")
	check(absf(braking)<=.05 and v.clean,"countersteer and service brake stay on road")
	var at=v.frame.origin
	print("CAR COURSE launch=",peak," drift=",drift," stop=",braking," yaw=",wrapf(m.yaw-atan2(initial.basis.z.x,initial.basis.z.z),-PI,PI)," end=",at-c.ORIGIN," path=",v.meters," camera_step=",max_step," clean=",v.clean)
	await photo("car-"+key_car+"-treads",2.69,-.62)
	await step(10)
	rides.riders[1].delay=0.; rides.riders[1].orbit=0.
	Input.action_press("back")
	open_window("reverse")
	await step(79)
	var reverse=m.speed
	Input.action_release("back"); Input.action_press("jump")
	await step(38)
	Input.action_release("jump")
	close_window()
	check(reverse< -2. and not v.rolling() and v.frame.origin.distance_to(at)>1. and v.clean,"reverse and full stop")
	check(rides.riders[1].reverse>.97,"reverse camera follows the road behind")
	await photo("car-"+key_car+"-reverse")
	var lens=rides.riders[1]
	rides.Rider.look(p,lens,Vector2(89.,0.))
	await step(15)
	check(lens.reverse>.97 and lens.chase.basis.z.dot(v.frame.basis.z)<-.72,"orbit retains the reverse view")
	key(KEY_G); key(KEY_G,false)
	await step(295)
	check(not is_instance_valid(v.traces) or v.traces.multimesh.visible_instance_count==0 and not v.traces.is_processing(),"tyre ink expires without polling")

# Drive out under the north folding gate, take the first right at the
# station and brake before the shop. Follow the road with analogue axes;
# don't move the body or touch yaw, velocity or the steering rack.
const LINE=[
	Vector2(-26.6,-20.6),Vector2(-26.95,-33.1),Vector2(-28.87,-43.1),
	Vector2(-29.06,-48.35),Vector2(-28.58,-50.46),Vector2(-27.21,-52.31),
	Vector2(-25.42,-53.57),Vector2(-23.34,-54.),Vector2(4.8,-54.)
]

func horizon_point(at: Vector2) -> Vector2:
	var error=INF
	var ahead=Vector2.ZERO
	for i in range(1,LINE.size()):
		var start=Geometry2D.get_closest_point_to_segment(at,LINE[i-1],LINE[i])
		var miss=at.distance_squared_to(start)
		if miss>=error: continue
		error=miss
		var left=3.67
		ahead=start
		for j in range(i,LINE.size()):
			var end=ahead.move_toward(LINE[j],left)
			left-=ahead.distance_to(end)
			ahead=end
			if left<=.001: break
	return ahead

func street_run(v):
	var m=v.motion
	var peak=0.
	var start=v.meters
	var stalled=0
	var mark=v.frame.origin
	var stop_from=Vector3.INF
	open_window("north")
	for i in 885:
		var here=v.frame.origin-c.ORIGIN
		if here.x>=-7.8 and here.z<-50.:
			stop_from=here
			break
		var at=Vector2(here.x,here.z)
		var aim=horizon_point(at)-at
		var local=v.frame.basis.transposed()*Vector3(aim.x,0.,aim.y)
		var curvature=minf(tan(.636)/m.wheelbase,m.grip_limit()/maxf(1.,m.speed*m.speed))
		var lock=clampf(2.*local.x/maxf(.01,aim.length_squared()*curvature),-1.,1.)
		var pace=8.45 if here.z>-36. else 5.6 if here.x<-23. else 13.7
		Input.action_press("forward",minf(1.,pace/(m.drive.x*.632)))
		if m.speed>pace+1.38: Input.action_press("back",.43)
		else: Input.action_release("back")
		Input.action_release("left" if lock>=0. else "right")
		Input.action_press("right" if lock>=0. else "left",absf(lock))
		await step()
		peak=maxf(peak,m.speed)
		if i%75==0: print("CAR STREET ",i," at=",here," yaw=",m.yaw," speed=",m.speed," steer=",lock)
		if v.frame.origin.distance_squared_to(mark)>.001:
			mark=v.frame.origin; stalled=0
		else: stalled+=1
		if not v.clean or stalled>60: break
	for input in ["left","right","forward","back"]: Input.action_release(input)
	Input.action_press("back")
	for i in 84:
		if m.speed<=.02: break
		await step()
	Input.action_release("back")
	close_window()
	var end=v.frame.origin-c.ORIGIN
	print("CAR NORTH ",key_car," path=",v.meters-start," peak=",peak," stopped=",end," brake_m=",end.distance_to(stop_from) if stop_from.is_finite() else -1.)
	check(stop_from.is_finite() and v.clean and not v.rolling() and absf(end.z+54.)<1.35 and end.x<2.,"clear gate and turn east to the shop without a collision")
	await photo("car-"+key_car+"-north")

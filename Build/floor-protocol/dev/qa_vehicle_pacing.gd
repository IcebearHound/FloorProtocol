extends SceneTree
## Run with --headless --fixed-fps 120. Measure the actual shown wheel, lens
## and rotor between 60 Hz ticks, not just the simulated end positions.
const Rides=preload("res://scripts/campaign/ride_control.gd")
const Flight=preload("res://scripts/campaign/drone_link.gd")
const Lens=preload("res://scripts/campaign/drone_screen.gd").FlightLens
const ORIGIN=Vector3(3000,0,0)
const DT=1./60.
var checks=0
var failures=0
var world=Node3D.new()

func check(ok: bool,label: String):
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): run.call_deferred()

func network():
	var host=Rides.new(); var guest=Rides.new()
	var bike=Rides.Vehicle.new(); var local=Rides.Vehicle.new()
	bike.seats=[23,1]; bike.generation=5; bike.motion.speed=9.4
	host.riders={23:{"seat":0,"v":bike},1:{"seat":1,"v":bike}}
	guest.riders={23:{"seat":0,"v":local}}
	var link=Flight.new()
	var row={"at":[0.,3.,0.],"unit":{"id":99},"phase":"manual","yaw":0.,"pitch":0.}
	link.c={"game":{"players":{23:true}},"member_tokens":{23:"pilot"},"model":{"data":{"physical_items":{"airlift":{"pilot":row}}}}}
	link.c.public={"physical_items":{"members":{"23":"pilot"}}}
	var air=Flight.Playback.new()
	link.tracks.pilot=air
	var pending=[]
	var bounds=Vector2(INF,0.)
	var spin_error=0.
	for i in 240:
		var t=i*DT
		bike.frame=Transform3D(Basis(Vector3.UP,t),ORIGIN+Vector3.FORWARD*9.4*t)
		row.at[2]=-23.*t; row.yaw=wrapf(t,-PI,PI); row.pitch=-t*.25
		if i%7==0: local.receive(bike.snapshot(),t)
		# Jitter, a missed packet and occasional older packets overtaken
		# by a chapter update. Only the latter can grant a seat.
		if i%3==0 and i!=54:
			var delay=[0,1,0,2,0,1][(i/3)%6]
			pending.append([i+delay,t,host.motion_samples(),link.motion_samples()])
		while not pending.is_empty() and pending.front()[0]<=i:
			var packet=pending.pop_front()
			guest.receive_motion(packet[1],packet[2])
			link.receive_motion(packet[1],packet[3])
		var old=local.frame; var prev=air.frame
		local.interpolate(DT); air.advance(DT)
		if i<24: continue
		for ratio in [(old.origin.z-local.frame.origin.z)/(DT*9.4),(prev.origin.z-air.frame.origin.z)/(DT*23.)]:
			bounds.x=minf(bounds.x,ratio); bounds.y=maxf(bounds.y,ratio)
		spin_error=maxf(spin_error,absf(angle_difference(old.basis.get_euler().y,local.motion.yaw)/DT-1.))
		spin_error=maxf(spin_error,absf(angle_difference(prev.basis.get_euler().y,air.frame.basis.get_euler().y)/DT-1.))
	check(bounds.x>.9 and bounds.y<1.1 and spin_error<.1,"host-timed travel %s and wraparound yaw error %.4f"%[bounds,spin_error])
	check(absf(air.controls.x-air.frame.origin.z/92.)<.001,"gimbal and airframe sampled together")
	var stale=host.motion_samples()
	var confirmed=air.samples.back().frame
	bike.generation+=1; bike.frame.origin=ORIGIN
	local.receive(bike.snapshot(),4.)
	guest.receive_motion(4.05,stale)
	for i in 36: local.interpolate(DT); air.advance(DT)
	check(local.frame==bike.frame and air.frame==confirmed,"old trip rejected; no projection on silence")
	var riding=[]; var flying=[]
	for i in 8:
		riding.append(stale[0]); flying.append_array(link.motion_samples())
	var size=var_to_bytes([1234567,42,268,12345.67,riding,flying]).size()
	check(size<=1200,"eight drivers plus eight aircraft: %d bytes"%size)

func wall(at: Vector3,size: Vector3):
	var body=StaticBody3D.new()
	var collider=CollisionShape3D.new()
	collider.shape=BoxShape3D.new(); collider.shape.size=size
	body.add_child(collider); world.add_child(body)
	body.position=ORIGIN+at

func fly_by():
	var link=Flight.new()
	link.c={"game":world,"ORIGIN":ORIGIN}; link.reset()
	for speed in [Flight.SPEED,Flight.FAST]:
		var row={"at":[0.,2.,0.]}
		var slowest=INF; var nearest=0.
		var wanted=Vector3(1,0,-1).normalized()*speed
		for i in 120:
			var before=Flight.point(row)
			var v=link.velocities.get("test",Vector3.ZERO).move_toward(wanted,Flight.ACCEL*DT)
			link.slide("test",row,v,DT)
			var at=Flight.point(row)
			if i>=40: slowest=minf(slowest,(before.z-at.z)/DT)
			nearest=maxf(nearest,at.x)
		check(nearest<=.66 and slowest>speed*.6,"%.0f m/s glancing approach, min tangent %.2f m/s"%[speed,slowest])
		for i in 180: link.slide("test",row,wanted,DT)
		var end=Flight.point(row)
		check(end.x<=.66 and end.z>=-33.66 and end.z< -33.6,"tangent stops at perpendicular wall")
		link.velocities.clear()

class Observer extends Node:
	var collect: Callable
	func _process(_dt): collect.call()

class Driver extends CharacterBody3D:
	var local=true
	var game={"campaign":{"paused":false,"failure":false},"walking_fov":85.}
	var camera=Camera3D.new()
	var avatar=Node3D.new()
	var yaw=0.
	var target_yaw=0.
	var target_pos=Vector3.ZERO
	var traversing=true
	func face_yaw(angle): basis=Basis(Vector3.UP,angle)
	func update_stamina(_dt,_sprint): pass

func render_steps(key: String):
	var v=Rides.Vehicle.new()
	var kit=load(v.kit_path()).instantiate()
	v.build({"map":world},key,Transform3D(Basis.IDENTITY,ORIGIN),kit)
	kit.free(); v.seats[0]=1
	var lens=Lens.new(); world.add_child(lens)
	var rig=Flight.Rig.new(); rig.mount(world,true)
	var player=Driver.new(); world.add_child(player)
	player.add_child(player.avatar); player.add_child(player.camera); player.collision_layer=2
	var ray=PhysicsRayQueryParameters3D.new()
	ray.collision_mask=9; ray.exclude=[v.body.get_rid()]
	var rec={"v":v,"seat":0,"time":1.,"orbit":0.,"pitch":-.26,"delay":10.,"eye":false,"gap":0.,"ray":ray}
	v.motion.speed=-2.4
	Rides.Rider.place(player,rec,0.)
	var last=[]
	var ratios=[]
	var boom=[]
	var tick=func():
		v.frame.origin.z-=v.motion.speed*DT
		v.motion.roll=fposmod(v.motion.roll+v.motion.speed*DT,TAU*10.56)
		v.display(false); Rides.Rider.place(player,rec,DT)
		rig.transform=v.frame; rig.animate(DT,2.4,false)
		lens.follow(v.frame,74.,DT)
	var observer=Observer.new(); observer.process_priority=999; world.add_child(observer)
	observer.collect=func():
		Rides.Rider.render(player,rec)
		var current=[v.visuals.global_position.z,rig.position.z,lens.global_position.z,v.front.basis,rig.blades[0].basis,player.camera.global_position.y]
		if not last.is_empty() and v.frame.origin.z>.5:
			for i in 3: ratios.append((current[i]-last[i])*120./2.4)
			for i in [3,4]:
				var angle=current[i].get_rotation_quaternion().angle_to(last[i].get_rotation_quaternion())
				ratios.append(angle*120./(2.4/(.33 if v.motor else .132) if i==3 else rig.motor.pitch_scale*47.))
			if rec.gap<3.4 and rec.gap>1.8:
				boom.append((current[5]-last[5])*120./(2.4*tan(rec.pitch)))
		last.assign(current)
	physics_frame.connect(tick)
	for i in 100: await physics_frame
	physics_frame.disconnect(tick)
	check(ratios.size()>750 and ratios.min()>.97 and ratios.max()<1.03,"%s: wheel, chassis, courier, lens and rotor per-frame ratios %.3f..%.3f"%[key,ratios.min(),ratios.max()])
	check(boom.size()>30 and boom.min()>.97 and boom.max()<1.03,key+" retracts continuously on a flat wall approach")
	if not v.motor:
		v.motion.yaw=PI-.01; v.display(false)
		var before=v.front.basis.get_rotation_quaternion()
		v.motion.yaw=-PI+.01; v.display(false)
		check(absf(before.angle_to(v.front.basis.get_rotation_quaternion())-.051)<.001,"board wheels cross +/- pi without a kick")
	observer.free(); player.free(); rig.free(); lens.free(); v.body.free()

func run():
	network()
	root.add_child(world)
	wall(Vector3(1,2,0),Vector3(.1,5,100))
	wall(Vector3(0,2,-34),Vector3(20,5,.1))
	wall(Vector3(0,2,6.25),Vector3(20,5,.1))
	await physics_frame
	fly_by()
	for key in ["board","motorcycle"]: await render_steps(key)
	world.free()
	print("VEHICLE_PACING checks=",checks," failures=",failures)
	quit(1 if failures else 0)

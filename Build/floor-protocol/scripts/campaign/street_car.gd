extends "res://scripts/campaign/duty_vehicle.gd"
## The network body is authoritative. Wheel phase, springs, exhaust,
## glass, doors and instruments belong to the interpolated display.
const Cars=preload("res://scripts/campaign/road_models.gd")
const CarMotion=preload("res://scripts/campaign/car_motion.gd")
const OPEN_TIME=1.16
const EXIT_TIME=.98
const TYRES=["FL","FR","RL","RR"]
const DOORS=["DoorL","DoorR","RearL","RearR"]
const AXIS=Vector3(0,.28,.96)
const LOOPS=["Low","Boost","Asphalt","Slip"]
const EXHAUST={
	"Low":preload("res://assets/rides/exhaust_low.tres"),
	"Boost":preload("res://assets/rides/exhaust_boost.tres")
}
static var sounds={}
var spec: Dictionary
var hull: Node3D
var wing: Node3D
var wheel_axis=AXIS
var hinge={}
var door_target={}
var door_state={}
var rubber=[]
var calipers=[]
var optics=[]
var sound={}
var audible_rpm=950.
var throttle=0.
var phases=[]
var passages={}
var shocks=Vector4.ZERO
var spin=0.
var spoiler=0.
var impact_age=0.
var locked=false
var screen=Vector4.ZERO
var traces
var dipped=false

func build(chapter,kind: String,initial: Transform3D,kit: Node3D):
	key=kind; code=key.get_slice("_",0); car=true; motor=true
	spec=Cars.MODELS[code]
	seats.resize(Cars.seat_count(code)); seats.fill(0)
	phases.resize(seats.size()); phases.fill(0.)
	motion=CarMotion.new(); motion.tune(code)
	body=StaticBody3D.new(); body.name="StreetCar"
	body.set_meta("gameplay_dynamic",true)
	body.collision_mask=0; body.collision_layer=1
	chapter.map.add_child(body)
	var collision=CollisionShape3D.new()
	collision.shape=BoxShape3D.new()
	collision.shape.size=Cars.envelope(code)-Vector3(.035,.12,.035)
	collision.position=Vector3(0.,collision.shape.size.y*.5+.087,spec.hull.y)
	body.add_child(collision)
	footprint=AABB(collision.position-collision.shape.size*.5,collision.shape.size)
	visuals=Node3D.new(); visuals.name="RideVisuals"
	body.add_child(visuals)
	model=kit; visuals.add_child(model)
	hull=model.get_node("Hull")
	steering=hull.get_node("Wheel")
	wheel_axis=steering.get_meta("axis",AXIS)
	preload("res://scripts/campaign/ride_cluster.gd").fit_column(self)
	wing=hull.get_node_or_null("Wing")
	for name in TYRES: rubber.append(model.get_node(name))
	for name in ["BrakeL","BrakeR"]:
		if model.has_node(name): calipers.append(model.get_node(name))
	for key_name in DOORS:
		if hull.has_node(key_name):
			hinge[key_name]=hull.get_node(key_name)
			door_state[key_name]=0.
	# The two LOD representations must receive identical paint and lamps.
	optics=[hull.get_node("Lights" if code=="elva" else "Shell"),model.get_node("Distant")]
	if DisplayServer.get_name()!="headless":
		ground_shadow()
		light=SpotLight3D.new(); hull.add_child(light)
		light.position=Vector3(0.,clampf(spec.size.y*.45,.57,.86),footprint.position.z+.24)
		light.spot_range=27.; light.spot_angle=32.
		light.rotation.x=-.094; light.light_energy=4.5
		light.light_cull_mask=1; light.light_color=Color("e7f2ff")
		light.distance_fade_enabled=true; light.distance_fade_begin=31.; light.distance_fade_length=8.
		reflection=OmniLight3D.new(); hull.add_child(reflection)
		reflection.position=Vector3(0.,Cars.roof(code)*.82,-.35)
		reflection.light_color=Color("ffdbb6")
		reflection.light_energy=.27; reflection.omni_range=1.83; reflection.light_cull_mask=5
		audio_setup()
	relocate(initial)

# Keep the contact in the interpolated axle plane, never on the pitching
# hull. A rounded floor pan still covers both sills and the front lip where
# the generic radial patch has already faded. No projection onto walls.
func ground_shadow():
	var contact=preload("res://scripts/campaign/forecourt_contact.gd")
	var ax: Vector4=spec.axles
	var centre: float=spec.hull.y
	var feet=Vector3(ax.x,ax.z-centre,ax.w-centre)
	var half=Vector2(spec.hull.x*.48,spec.size.z*.476)
	var tread=Vector2(clampf(rubber[0].get_aabb().size.x*.51,.095,.157),ax.y*.46)
	var shade=MeshInstance3D.new()
	shade.name="TyreContacts"
	shade.mesh=ArrayMesh.new()
	contact.press(shade.mesh,feet,half,ax.y*1.55,tread)
	# RideSpace already raises the tyre plane 4 mm above the support.
	shade.position=Vector3(0.,.002-contact.FILM,centre)
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	shade.set_meta(&"optical_only",true)
	shade.visibility_range_end=30.
	visuals.add_child(shade)

func audio_setup():
	# Only the first non-Elva needs to resolve the shared road and door sounds.
	if code!="elva" and sounds.is_empty():
		var donor=load(Cars.path_for("elva")).instantiate()
		for child in donor.get_children():
			if child is AudioStreamPlayer3D and not EXHAUST.has(str(child.name)):
				sounds[str(child.name)]=child.stream
		donor.free()
	for key_name in LOOPS+["Seal","Unlock","Impact"]:
		var player=model.get_node_or_null(key_name)
		if player==null:
			player=AudioStreamPlayer3D.new()
			player.name=key_name
			if not EXHAUST.has(key_name): player.stream=sounds[key_name]
			player.unit_size=5.; player.max_distance=49.; player.attenuation_filter_cutoff_hz=6200
			player.position=Vector3(0.,.51,1.43 if EXHAUST.has(key_name) else .04)
			model.add_child(player)
		# Elva can already have emitters from the original embedded bank.
		if EXHAUST.has(key_name): player.stream=EXHAUST[key_name]
		player.bus="SFX"; sound[key_name]=player
	set_cabin_mix(false)

func set_cabin_mix(aboard: bool):
	if sound.is_empty(): return
	# The occupant hears the whole chassis. Door and impact cues still
	# point to their source, as do all the other cars in the street.
	var pan=0. if aboard else Hearing.steady_pan()
	for layer in LOOPS: sound[layer].panning_strength=pan

func cap() -> Vector3:
	return Cars.cap(code)

func clearance_for(seat: int) -> float:
	return OPEN_TIME+.23*maxi(0,Cars.row_at(code,seat)-1)

func door_for(seat: int,side: float) -> String:
	var door=("Rear" if Cars.row_at(code,seat)>0 else "Door")+("L" if side<0. else "R")
	return door if hinge.has(door) else ("DoorL" if side<0. else "DoorR")

func begin(seat: int,where: Vector3):
	var approach=frame.affine_inverse()*where
	var side=-1. if approach.x<0. else 1.
	var target=Cars.hip(code,seat)
	if absf(approach.x)<.32 and target.x!=0.: side=signf(target.x)
	phases[seat]=0.
	passages[seat]={"at":approach,"side":side}
	cue("Unlock",-10.)

func remove_rider(seat: int):
	phases[seat]=0.
	passages.erase(seat)
	door_tick(0.)

func ready_to_move() -> bool:
	if parking: return false
	for i in seats.size():
		if seats[i]!=0 and phases[i]<1.: return false
	return true

func door_tick(dt: float):
	locked=false
	for door in hinge: door_target[door]=0.
	for i in seats.size():
		if seats[i]==0 or not passages.has(i): continue
		var out=dismount[i] and passages[i].get("out",false)
		phases[i]=move_toward(phases[i],0. if out else 1.,dt/(EXIT_TIME if out else clearance_for(i)))
		if not out and phases[i]>=1.: continue
		locked=true
		if passages[i].get("swap",false): continue
		var key_name=door_for(i,passages[i].side)
		var t=phases[i]
		var amount=smoothstep(.015,.265,t)*(1.-smoothstep(.729,.988,t))
		door_target[key_name]=maxf(door_target[key_name],amount)
	for door in hinge:
		var was=door_state[door]
		var amount=door_target[door]
		if was==amount: continue
		if amount==0. and was>0.: cue("Seal",-8.)
		door_state[door]=amount
		var side=-1. if door.ends_with("L") else 1.
		if code=="elva":
			hinge[door].basis=Basis(Vector3.UP,side*.54*amount)*Basis(Vector3.RIGHT,-1.15*amount)
		elif code=="frackhearth" and door.begins_with("Rear"):
			var part=hinge[door]
			part.position=part.get_meta("shut")+Vector3(side*.127*smoothstep(0.,.23,amount),0.,.9*smoothstep(.14,1.,amount))
		else: hinge[door].rotation.y=side*amount*1.045

func packet() -> Array:
	return [phases.duplicate(),passages.duplicate(true),dismount.duplicate(),motion.rpm,motion.gear,motion.skid,motion.pedal,motion.drift,shocks,spoiler,boost]

func receive(row: Array,at: float):
	var prior=seats
	var was=bump
	super.receive(row,at)
	var state=row[17]
	passages=state[1]; dismount=state[2]
	# Correct drift without repeatedly restarting the local doorway curve.
	for i in seats.size():
		if prior[i]!=seats[i] or absf(phases[i]-state[0][i])>.104 or state[0][i] in [0.,1.]:
			phases[i]=state[0][i]
		if prior[i]==0 and seats[i]!=0 and phases[i]<.69: cue("Unlock",-10.)
	motion.rpm=state[3]; motion.gear=state[4]; motion.skid=state[5]; motion.pedal=state[6]; motion.drift=state[7]
	shocks=state[8]; spoiler=state[9]
	if state.size()>10: boost=state[10]
	if bump>was+.31: cue("Impact",-6.)

func interpolate(dt: float):
	var origin=frame.origin
	super.interpolate(dt)
	spin=wrapf(spin+(frame.origin-origin).dot(frame.basis.z)/spec.axles.y,-PI,PI)
	motion.curvature()

func conditions(front: Vector2,night: bool,dt: float):
	motion.mass=1.+.044*maxi(0,seats.size()-seats.count(0)-1)
	motion.wet=move_toward(motion.wet,front.y,dt*.65)
	dipped=night or front.x>.28
	# Filter only the sound, once per tick on both host and peers. Gear
	# changes, packet arrivals and abrupt pedal releases need not click.
	audible_rpm=lerpf(audible_rpm,motion.rpm,1.-exp(-24.*dt))
	throttle=lerpf(throttle,motion.pedal,1.-exp(-13.*dt))

func advance(road,dt: float) -> float:
	travel_this_tick=0.
	if dt<=0.: return 0.
	input_age+=dt
	bump=maxf(0.,bump-dt)
	motion.forced=not powered or parking or locked or shutter_brake or input_age>.34
	var count=maxi(1,ceili(dt*90.-.0001))
	var step=dt/count
	var ignore=null
	for i in count:
		if rebound_left>0.:
			if ignore==null: ignore=road.except(self)
			bounce(road,step,ignore)
			continue
		var was=motion.yaw
		var old=absf(motion.speed)
		motion.grade=-frame.basis.z.y*8.
		var travel=motion.advance(step,stick,boost,holding)
		if travel.length_squared()<.0000000001: continue
		if ignore==null: ignore=road.except(self)
		var next=road_test(road,frame.origin+travel,motion.yaw,ignore)
		if not next.origin.is_finite():
			var hit=road.normal
			motion.yaw=was; motion.turn.rate=0.
			# Release a caught corner by trying a straight retreat, never
			# turning or advancing through an untested section of the hull.
			var straight=-frame.basis.z*motion.speed*step
			straight.y=0.
			next=road_test(road,frame.origin+straight,was,ignore)
			if not next.origin.is_finite():
				if road.normal!=Vector3.ZERO: hit=road.normal
				if hit!=Vector3.ZERO and absf(travel.normalized().dot(hit))<.64:
					road.normal=hit
					next=glide(road,travel,signf(motion.speed),step,ignore)
			if not next.origin.is_finite():
				var closing=old*maxf(0.,-travel.normalized().dot(hit))
				var fresh=bump<=0.
				motion.stop(); bump=.58
				if not fresh or closing<MIN_IMPACT: return 0.
				clean=false; rebound=hit*minf(.43,closing*.026); rebound_left=REBOUND_TIME
				motion.pitch_rate=-minf(1.2,.09*closing)
				cue("Impact",lerpf(-12.,-2.,smoothstep(1.,15.,closing)))
				return closing
			motion.lateral*=.31
		var delta=next.origin-frame.origin
		var travel_m=clampf(delta.dot(travel.normalized()),0.,travel.length())
		frame=next
		tyre_heights=road.tyre_heights
		shocks=shocks.lerp(road.compression,1.-exp(-step*27.))
		travel_this_tick+=travel_m
		meters=minf(9999.,meters+travel_m)
		spin=wrapf(spin+delta.dot(next.basis.z)/spec.axles.y,-PI,PI)
	var open=1. if absf(motion.speed)>17. or motion.brake and absf(motion.speed)>7. else 0.
	spoiler=move_toward(spoiler,open,dt*(3.8 if motion.brake else 2.4))
	return 0.

func pose_parts(pose: Vector4):
	if drawn_parts==pose and screen==shocks: return
	drawn_parts=pose; screen=shocks
	hull.rotation=Vector3(pose.y,0.,pose.z)
	steering.basis=Basis(wheel_axis,pose.w*2.19)
	var half=spec.axles.x
	var turn_scale=tan(pose.w)*half/motion.wheelbase
	for i in 4:
		var tyre=rubber[i]
		var side=-1. if i%2==0 else 1.
		var angle=atan(tan(pose.w)/(1.+side*turn_scale)) if i<2 else 0.
		var axle=Basis(Vector3.UP,angle)
		var rolling=Basis(Vector3.RIGHT,pose.x)
		if code=="elva" and side<0.: rolling*=Basis(Vector3.UP,PI)
		tyre.basis=axle*rolling
		tyre.position.y=spec.axles.y+shocks[i]
		if i<calipers.size():
			calipers[i].basis=axle
			calipers[i].position.y=tyre.position.y

func cue(name: String,db: float):
	if not sound.has(name): return
	var player=sound[name]; player.volume_db=db; player.play()

func loop(name: String,pitch: float,amplitude: float):
	var player=sound[name]
	if amplitude<.001:
		if player.playing: player.stop()
		return
	player.pitch_scale=clampf(pitch,.41,2.18); player.volume_db=linear_to_db(amplitude)
	# A rear-seat ear can be centimetres from an emitter. Limit proximity
	# gain relative to each layer, so the quiet side of a fade stays quiet.
	player.max_db=player.volume_db+4.
	if not player.playing: player.play()

func slip_marks():
	var strength=smoothstep(.36,.82,motion.skid)*smoothstep(2.8,8.,absf(motion.speed))
	if strength>.015:
		var camera=body.get_viewport().get_camera_3d()
		if not camera or camera.global_position.distance_squared_to(frame.origin)>900.: strength=0.
		elif not traces:
			traces=preload("res://scripts/campaign/tyre_trace.gd").new()
			traces.attach(body)
	if traces: traces.sample(self,strength*(1.-.49*motion.wet))

func display(suspended: bool):
	if body.global_transform!=frame: body.global_transform=frame
	var active=seats[0]!=0 and powered
	if not active or suspended: visuals.transform=Transform3D.IDENTITY
	parts=Vector4(spin,motion.pitch,motion.bank,motion.rack)
	pose_parts(parts)
	if wing!=null: wing.rotation.x=-spoiler*(.48 if motion.brake else .264)
	var lit=active or flashing
	var level=2 if active and (motion.brake or parking) else 1 if lit else 0
	if active and motion.speed<-.08: level+=4
	# Daytime running lights are emissive only. Keep the two real lights
	# for night, rain or a find-my-car pulse, not every occupied car.
	var beam=flashing or active and dipped
	var state=level+(8 if beam else 0)
	if warm!=state:
		warm=state
		if light:
			light.visible=beam
			reflection.visible=active and dipped
		var head=(2.7 if code=="elva" else 1.37) if beam else .24 if lit else 0.
		var tail=2.45 if level%4==2 else (.56 if beam else .14) if lit else 0.
		for piece in optics:
			piece.set_instance_shader_parameter("lamps",Vector2(head,tail))
			if code!="elva": piece.set_instance_shader_parameter("reverse_lamp",float(level>=4))
	if sound.is_empty(): return
	if traces or motion.skid>.36: slip_marks()
	if not active or suspended:
		audible_rpm=motion.rpm if active else 950.
		throttle=0.
		for player in sound.values():
			if player.playing and (suspended or player.stream.loop_mode!=AudioStreamWAV.LOOP_DISABLED): player.stop()
		return
	# Crossfade on the audible shaft speed, including each model's voice.
	# Neither loop should hit the pitch clamp while it is still audible.
	var rpm=(300.+audible_rpm*.83)*spec.drive.w
	var blend=smoothstep(2310.,3570.,rpm)
	var gain=.135+throttle*.095+smoothstep(2100.,6100.,audible_rpm)*.054
	loop("Low",rpm/1920.,sqrt(1.-blend)*gain)
	loop("Boost",rpm/5280.,sqrt(blend)*gain)
	var pace=absf(motion.speed)
	loop("Asphalt",.67+pace*.022,smoothstep(.3,24.,pace)*.20)
	loop("Slip",.79+pace*.008,motion.skid*smoothstep(.6,3.,pace)*.27)

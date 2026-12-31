extends RefCounted
## One authoritative chassis and one rigid display assembly per purchase.
## Historic save data never contains nodes, peer IDs or wheel speeds.
const Motion=preload("res://scripts/campaign/ride_motion.gd")
const Hearing=preload("res://scripts/player_hearing.gd")
const FLEET="res://assets/rides/community_set.scn"
const HERITAGE="res://assets/rides/watch_round.scn"
const REBOUND_TIME=.16
const MIN_IMPACT=1.25
static var motors={}
var key=""
var motor=false
var car=false
var code=""
var paint_code=""
var body: StaticBody3D
var footprint: AABB
var visuals: Node3D
var model: Node3D
var frame: Transform3D
var tyre_heights=Vector4.INF
var playback=preload("res://scripts/campaign/vehicle_playback.gd").new()
var motion=Motion.new()
var seats=[0]
var generation=0
var input_age=1.
var stick=Vector2.ZERO
var boost=false
var holding=true
var shutter_brake=false
var parking=false
var meters=0.
var travel_this_tick=0.
var powered=true
var locate_until=0.
var flashing=false
var freight=preload("res://scripts/campaign/freight_case.gd").new()
var clean=true
var bump=0.
var rebound=Vector3.ZERO
var rebound_left=0.
var light: SpotLight3D
var reflection: OmniLight3D
var pad: MeshInstance3D
var head: StandardMaterial3D
var tail: StandardMaterial3D
var engine: AudioStreamPlayer3D
var engine_speed=-1.
var front: MeshInstance3D
var rear: MeshInstance3D
var steering: Node3D
var stand: Node3D
var parts=Vector4.ZERO
var drawn_parts=Vector4.INF
var wheel_yaw=0.
var differential=0.
var warm=-1
var dismount=[false,false]

static func kit_path() -> String:
	# Original municipal chassis in the public checkout; the optional
	# purchased assembly is present in the packaged Windows build.
	return HERITAGE if ResourceLoader.exists(HERITAGE) else FLEET

func build(chapter,kind: String,initial: Transform3D,kit: Node3D):
	key=kind; code=kind.get_slice("_",0); motor=code=="motorcycle"; motion.motor=motor
	if motor: seats=[0,0]
	body=StaticBody3D.new()
	body.name="PatrolBike" if motor else "PatrolBoard"
	# Road contacts are static bodies, but display() and recall move the
	# chassis between cells. Only the painted bay stays at the garage.
	body.set_meta("gameplay_dynamic",true)
	body.collision_mask=0; body.collision_layer=1
	chapter.map.add_child(body)
	var collision=CollisionShape3D.new()
	collision.shape=BoxShape3D.new()
	collision.shape.size=Vector3(.61,1.16,2.26) if motor else Vector3(.804,.268,.337)
	collision.position.y=collision.shape.size.y*.5+.013
	body.add_child(collision)
	footprint=AABB(collision.position-collision.shape.size*.5,collision.shape.size)
	model=kit.get_node("Motorcycle" if motor else "Board")
	model.owner=null
	for child in model.find_children("*","Node",true,false): child.owner=model
	kit.remove_child(model)
	visuals=Node3D.new(); visuals.name="RideVisuals"
	body.add_child(visuals); visuals.add_child(model)
	if motor:
		steering=model.get_node("Steering")
		front=steering.get_node("Front"); rear=model.get_node("Rear")
		stand=model.get_node("Stand")
	else:
		steering=model; front=model.get_node("Left"); rear=model.get_node("Right")
	head=lens(steering.get_node("Head"),Color("ffe1ab") if motor else Color("91faeb"))
	tail=lens(model.get_node("Tail"),Color("ff3515"))
	light=SpotLight3D.new()
	steering.add_child(light)
	light.position=Vector3(0,.78,-.732)-steering.position if motor else Vector3(0,.168,-.189)
	light.rotation.x=-.105 if motor else -.033
	light.spot_range=19. if motor else 7.; light.spot_angle=29. if motor else 43.
	light.light_energy=4.3 if motor else 1.9
	light.light_color=head.emission
	light.light_cull_mask=1
	if DisplayServer.get_name()!="headless":
		# A little light bounced off the fairing / deck keeps the rider's
		# posture readable at dusk without brightening the entire road.
		reflection=OmniLight3D.new()
		reflection.position=Vector3(.39,1.28,-.81) if motor else Vector3(.54,1.23,.82)
		reflection.light_color=Color("ffddbd") if motor else Color("bcfaff")
		reflection.light_energy=.39 if motor else .32
		reflection.omni_range=2.32; reflection.light_cull_mask=5
		model.add_child(reflection)
		if motor and not preload("res://scripts/campaign/watch_round.gd").demonstrator(key): mark_bay(chapter)
		ground_shadow()
		engine=AudioStreamPlayer3D.new()
		engine.stream=drive_loop(motor); engine.bus="SFX"
		engine.max_distance=32. if motor else 10.
		engine.unit_size=3.5; engine.attenuation_filter_cutoff_hz=3500
		body.add_child(engine)
		set_cabin_mix(false)
	relocate(initial)

func set_cabin_mix(aboard: bool):
	if is_instance_valid(engine): engine.panning_strength=0. if aboard else Hearing.steady_pan()

# One draw for the painted corner brackets and the short chevron showing
# the safe direction out of the garage. Stays put when the vehicle moves.
func mark_bay(chapter):
	var builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_normal(Vector3.UP)
	var depth=1.38 if motor else .69
	var span=.66 if motor else .63
	for s in [-1.,1.]:
		for t in [-1.,1.]:
			var corner=Vector2(s*span,t*depth)
			stroke(builder,corner,corner-Vector2(s*.27,0.))
			stroke(builder,corner,corner-Vector2(0.,t*.38))
		stroke(builder,Vector2(.23*s,-depth+.105),Vector2(0.,-depth-.036))
	var paint=StandardMaterial3D.new()
	paint.albedo_color=Color("e2bc81") if motor else Color("96c7c1")
	paint.roughness=.92
	pad=MeshInstance3D.new(); pad.name="BayPaint"
	pad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.mesh=builder.commit(); pad.material_override=paint
	chapter.map.add_child(pad)
	var route=preload("res://scripts/campaign/watch_round.gd")
	pad.global_transform=Transform3D(Basis(Vector3.UP,route.YAW),chapter.ORIGIN+route.INFO[route.kind(key)].bay)

static func stroke(builder: SurfaceTool,from: Vector2,to: Vector2):
	var line=(to-from).normalized().orthogonal()*.026
	for at in [from-line,from+line,to+line,from-line,to+line,to-line]:
		builder.add_vertex(Vector3(at.x,0.,at.y))

func cap() -> Vector3:
	return preload("res://scripts/campaign/ride_power.gd").CAP

func occupied() -> bool:
	return seats.count(0)<seats.size()

# Wheel contacts must still read when the district sun atlas is disabled.
# One small radial texture and one draw for both tyres and the chassis.
func ground_shadow():
	var falloff=GradientTexture2D.new()
	falloff.width=64; falloff.height=64
	falloff.fill=GradientTexture2D.FILL_RADIAL
	falloff.fill_from=Vector2(.5,.5); falloff.fill_to=Vector2(1.,.5)
	falloff.gradient=Gradient.new()
	falloff.gradient.offsets=PackedFloat32Array([0.,.25,.65,1.])
	falloff.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.85),Color(1,1,1,.28),Color(1,1,1,0)])
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=falloff; mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var builder=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES); builder.set_normal(Vector3.UP)
	if car:
		var spec=preload("res://scripts/campaign/road_models.gd").MODELS[code]
		patch(builder,Vector2(0.,spec.hull.y),Vector2(spec.hull.x*1.9,spec.size.z*1.44),.54)
		for s in [-1.,1.]:
			for z in [spec.axles.z,spec.axles.w]:
				patch(builder,Vector2(s*spec.axles.x,z),Vector2(.54,.77),.84)
	else:
		patch(builder,Vector2.ZERO,Vector2(1.34,2.86) if motor else Vector2(1.14,.62),.32)
		for s in [-1.,1.]:
			var at=Vector2(0.,.825*s) if motor else Vector2(.337*s,0.)
			patch(builder,at,Vector2(.44,.65) if motor else Vector2(.29,.35),.63)
	var shadow=MeshInstance3D.new()
	shadow.name="TyreContacts"; shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.set_meta("optical_only",true)
	shadow.visibility_range_end=30.; shadow.mesh=builder.commit(); shadow.material_override=mat
	visuals.add_child(shadow)

static func patch(builder: SurfaceTool,at: Vector2,size: Vector2,opacity: float):
	builder.set_color(Color(.024,.026,.03,opacity))
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
		var p=at+(uv-Vector2(.5,.5))*size
		builder.set_uv(uv); builder.add_vertex(Vector3(p.x,.008,p.y))

func lens(node: MeshInstance3D,tint: Color) -> StandardMaterial3D:
	var material=node.mesh.surface_get_material(0).duplicate()
	material.emission_enabled=true; material.emission=tint
	node.material_override=material
	return material

func under_gate(leaf: Transform3D,size: Vector3) -> bool:
	var box=(leaf.affine_inverse()*frame)*footprint
	return AABB(-size*.5,size).intersects(box)

func relocate(at: Transform3D):
	frame=at; playback.samples.clear()
	tyre_heights=Vector4.INF
	locate_until=0.; flashing=false
	motion.yaw=atan2(frame.basis.z.x,frame.basis.z.z); motion.stop()
	wheel_yaw=motion.yaw
	# Opening a gate on foot must not reset the odometer or clear a
	# collision. A new trip begins at delivery, recovery or recall.
	meters=0.; clean=true
	park_inputs()
	body.global_transform=frame
	display(false)

func park_inputs():
	stick=Vector2.ZERO; boost=false; input_age=1.; holding=true
	shutter_brake=false
	parking=false; bump=0.; dismount.resize(seats.size()); dismount.fill(false)
	rebound=Vector3.ZERO; rebound_left=0.

func command(move: Vector2,sprinting: bool,braking: bool):
	input_age=0.; stick=move.clamp(Vector2(-1,-1),Vector2.ONE)
	boost=sprinting; holding=braking

func rolling() -> bool:
	return rebound_left>0. or absf(motion.speed)>.15

# Return the closing speed once, not on every tick of the warning light.
func advance(road,dt: float) -> float:
	travel_this_tick=0.
	if dt<=0.: return 0.
	bump=maxf(0.,bump-dt)
	input_age+=dt
	var forced=not powered or parking or shutter_brake or input_age>.34
	var count=maxi(1,ceili(dt*60.-.0001))
	var step=dt/count
	var ignore=null
	for i in count:
		if rebound_left>0.:
			if ignore==null: ignore=road.except(self)
			bounce(road,step,ignore)
			continue
		var old_speed=absf(motion.speed)
		var yaw=motion.yaw
		var roll=motion.roll
		var distance=motion.integrate(step,Vector2.ZERO if forced else stick,boost,forced or holding,motor and seats[1]!=0)
		if motion.cut>0.: clean=false
		if absf(distance)<.000001 and yaw==motion.yaw: continue
		if ignore==null: ignore=road.except(self)
		var travel=Vector3.FORWARD.rotated(Vector3.UP,motion.yaw)*distance
		var result=road.candidate(motor,frame.origin+travel,motion.yaw,ignore,frame.origin,frame.basis)
		if not result.origin.is_finite():
			# Never store up a turn against a gate or a wall.
			motion.turn.rate=0.
			# With feet down the corner of the box needs a few centimetres
			# of room to rotate away from a flush wall. Walk it out by at most
			# the tip's angular travel, without adding mileage or wheel spin.
			if absf(distance)<.0001 and yaw!=motion.yaw:
				if road.normal!=Vector3.ZERO:
					var room=absf(angle_difference(yaw,motion.yaw))*(1.21 if motor else .52)
					var at=frame.origin+road.normal*room
					result=road.candidate(motor,at,motion.yaw,ignore,frame.origin,frame.basis)
				if result.origin.is_finite(): frame=result
				else: motion.yaw=yaw
				motion.roll=roll
				continue
			# The fork can catch a wall even when a straight retreat fits.
			if yaw!=motion.yaw:
				motion.yaw=yaw
				travel=Vector3.FORWARD.rotated(Vector3.UP,yaw)*distance
				result=road.candidate(motor,frame.origin+travel,yaw,ignore,frame.origin,frame.basis)
			# Glide runs more road queries and can overwrite this normal.
			var normal=road.normal
			if not result.origin.is_finite() and normal!=Vector3.ZERO:
				result=glide(road,travel,signf(distance),step,ignore)
			if not result.origin.is_finite():
				if old_speed>3.: clean=false
				var closing=old_speed*maxf(0.,-travel.normalized().dot(normal))
				var fresh=bump<=0.
				motion.stop(); motion.roll=roll; bump=.64
				# No kick on a missing floor, a parking nudge or repeated
				# throttle into the same wall. Reverse impacts work too.
				if not fresh or closing<MIN_IMPACT: return 0.
				rebound=normal*minf(.40,closing*.026)
				rebound_left=REBOUND_TIME
				return closing
			# Never credit blocked throttle or the outward correction as travel.
			var progress=(result.origin-frame.origin).dot(travel.normalized())
			distance=signf(distance)*clampf(progress,0.,absf(distance))
			motion.roll=fposmod(roll+distance,TAU*10.56)
		frame=result
		travel_this_tick+=absf(distance)
		meters=minf(9999.,meters+absf(distance))
	return 0.

# Decelerate to rest over the same short interval at any tick rate.
# Check the whole hull again: another wall or a pedestrian may be behind
# us. Never bounce off the rebound itself or award patrol mileage for it.
func road_test(road,at: Vector3,yaw: float,ignore: Array[RID]) -> Transform3D:
	if car: return road.automobile(code,at,yaw,ignore,frame.origin,frame.basis,tyre_heights)
	return road.candidate(motor,at,yaw,ignore,frame.origin,frame.basis)

func bounce(road,step: float,ignore: Array[RID]):
	var before=rebound_left/REBOUND_TIME
	rebound_left=maxf(0.,rebound_left-step)
	var after=rebound_left/REBOUND_TIME
	var travel=rebound*(before*before-after*after)
	var next=road_test(road,frame.origin+travel,motion.yaw,ignore)
	if not next.origin.is_finite():
		rebound_left=0.
		return
	motion.roll=fposmod(motion.roll-(next.origin-frame.origin).dot(frame.basis.z),TAU*10.56)
	frame=next
	if car: tyre_heights=road.tyre_heights

func glide(road,travel: Vector3,direction: float,step: float,ignore: Array[RID]) -> Transform3D:
	var normal=road.normal
	var along=travel.slide(normal)
	# A head-on impact must stop. On a scrape, ease the bars parallel to
	# the obstacle and re-test the entire slide (including the other end).
	if along.length_squared()<travel.length_squared()*.14: return road.BLOCKED
	var at=frame.origin+along+normal*minf(.006,travel.length()*.3)
	var heading=along*direction
	var yaw=rotate_toward(motion.yaw,atan2(-heading.x,-heading.z),step*1.85)
	var next=road_test(road,at,yaw,ignore)
	if next.origin.is_finite(): motion.yaw=yaw
	else: next=road_test(road,at,motion.yaw,ignore)
	if next.origin.is_finite():
		motion.speed*=exp(-step*3.5*absf(normal.dot(travel.normalized())))
	return next

func snapshot() -> Array:
	return [frame,seats.duplicate(),generation,motion.speed,motion.steer,motion.bank,motion.pitch,motion.tilt,motion.brake,motion.cut,meters,clean,bump,parking]

func receive(row: Array,at: float):
	# Seat ownership and transaction flags are immediate, even if the
	# authority published them in the very same tick as a motion sample.
	if generation!=row[2] or seats[0]!=row[1][0] or row[1][0]==0: playback.samples.clear()
	seats=row[1].duplicate(); generation=row[2]
	motion.brake=row[8]; motion.cut=row[9]
	meters=row[10]; clean=row[11]; bump=row[12]; parking=row[13]
	playback.push(at,row[0],Vector4(row[4],row[5],row[6],row[7]),row[3])
	if playback.samples.size()==1: apply_motion()

func apply_motion():
	frame=playback.frame
	motion.yaw=atan2(frame.basis.z.x,frame.basis.z.z)
	motion.speed=playback.speed
	motion.steer=playback.controls.x; motion.bank=playback.controls.y
	motion.pitch=playback.controls.z; motion.tilt=playback.controls.w

func interpolate(dt: float):
	var previous=playback.frame
	playback.advance(dt)
	apply_motion()
	var travel=frame.origin-previous.origin
	var distance=-travel.dot((previous.basis.z+frame.basis.z).normalized())
	motion.roll=fposmod(motion.roll+distance,TAU*10.56)

# Wheel phases, lean and fork angle are sampled with the chassis. Interpolate
# phases around the short arc, including when the odometer wraps.
func pose_parts(pose: Vector4):
	if drawn_parts==pose: return
	if drawn_parts.x!=pose.x: front.rotation.x=pose.x
	if drawn_parts.y!=pose.y: rear.rotation.x=pose.y
	if motor:
		if drawn_parts.z!=pose.z: model.rotation.z=pose.z
		if drawn_parts.w!=pose.w: steering.basis=Basis(Vector3(0,.86,.51).normalized(),pose.w)
	elif drawn_parts.z!=pose.z: model.rotation.x=pose.z
	drawn_parts=pose

func locator(now: float):
	var lit=locate_until>now and seats[0]==0 and fposmod(locate_until-now,1.1)<.63
	if flashing==lit: return
	flashing=lit
	display(false)

func display(suspended: bool):
	if body.global_transform!=frame: body.global_transform=frame
	var active=seats[0]!=0 and powered
	if not active or suspended: visuals.transform=Transform3D.IDENTITY
	if motor:
		var fork=-motion.steer*lerpf(.36,.065,smoothstep(0.,10.,absf(motion.speed)))
		parts=Vector4(-motion.roll/.33,-motion.roll/.32,-motion.bank,fork)
		stand.visible=seats[0]==0
	else:
		# Integrate the wheel difference across north; multiplying the
		# wrapped absolute heading makes both wheels kick at +/- pi.
		differential=fposmod(differential+angle_difference(wheel_yaw,motion.yaw)*2.55,TAU)
		wheel_yaw=motion.yaw
		parts=Vector4(-motion.roll/.132+differential,-motion.roll/.132-differential,-motion.pitch*.75,0.)
	pose_parts(parts)
	var lit=active or flashing
	var brightness=1 if lit else 0
	if active and (motion.brake or parking): brightness=2
	if brightness!=warm:
		warm=brightness
		head.emission_energy_multiplier=2.2 if lit else .015
		tail.emission_energy_multiplier=[.07,.63,4.1][warm]
		light.visible=lit
		if is_instance_valid(reflection): reflection.visible=lit
	if not is_instance_valid(engine): return
	if not active or suspended:
		if engine.playing: engine.stop()
		engine_speed=-1.
		return
	if engine.playing and engine_speed==absf(motion.speed): return
	engine_speed=absf(motion.speed)
	var rate=clampf(engine_speed/Motion.SPRINT[int(motor)],0.,1.)
	engine.pitch_scale=.84+rate*1.02 if motor else .72+rate*.54
	engine.volume_db=(-28.+rate*7.) if motor else (-54.+smoothstep(0.,.22,rate)*12.+rate*5.)
	engine.max_db=engine.volume_db+4.
	if not engine.playing: engine.play()

# A seamless mechanical loop: uneven exhaust pulses or a quiet hub motor,
# pitched by wheel speed and spatialized at the chassis through the SFX bus.
static func drive_loop(bike: bool) -> AudioStreamWAV:
	if motors.has(bike): return motors[bike]
	var sound=AudioStreamWAV.new()
	var rate=16000
	var samples=PackedByteArray(); samples.resize(rate*2)
	for i in rate:
		var t=TAU*i/rate
		var wave=0.
		if bike:
			var phase=t*31.+.047*sin(t*3.)+.026*sin(t*7.)
			var beat=sin(phase*2.+.48*sin(phase))
			wave=(beat*.45+sin(phase*3.)*.19+sin(phase*4.)*.14+sin(phase*6.)*.06)*(.91+.09*sin(t*5.))
		else:
			var phase=t*109.+.06*sin(t*5.)
			wave=sin(phase)*.44+sin(phase*2.)*.14+sin(phase*3.)*.035
		samples.encode_s16(i*2,roundi(wave*30000.))
	sound.data=samples; sound.mix_rate=rate; sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.loop_mode=AudioStreamWAV.LOOP_FORWARD; sound.loop_end=rate
	motors[bike]=sound
	return sound

extends StaticBody3D
## A story car, never a player ride. Local -Z is forward; the origin is the
## centre of the footprint, not necessarily the model's chassis origin.
const Cars=preload("res://scripts/campaign/road_models.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const Saloon=preload("res://scripts/campaign/parked_saloons.gd")
const Edit=preload("res://scripts/campaign/east_signal.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const DRIVERS={"street":"17_Police","aid":"18_Police","watch":"20_Female_Police"}
const BACKUP="res://assets/rides/patrol/"
var model: Node3D
var shell: MeshInstance3D
var distant: MeshInstance3D
var wheel: MeshInstance3D
var wheels: Array[Node3D]=[]
var axles: Vector4
var roof: float
var bar: OmniLight3D
var beam: SpotLight3D
var engine: AudioStreamPlayer3D
var siren: AudioStreamPlayer3D
var circuit=Vector4.ZERO
var bay: Vector3
var forward: Vector3
var lane: float
var metres=INF
var speed=0.

static func driver_skin(key: String) -> String:
	return "cast/psx/Character_"+DRIVERS[key]

static func queue_entry(paths: Array[String],key: String,code: String):
	var path=Cars.path_for(code)
	if path.is_empty():
		paths.append(BACKUP+key+".glb")
	else:
		paths.append(path)
		paths.append(Avatar.detail_path(driver_skin(key)))

func hull(at: Vector3,size: Vector3):
	var hit=CollisionShape3D.new()
	hit.shape=BoxShape3D.new()
	hit.shape.size=size
	hit.position=at
	add_child(hit)

func fit(key: String,code: String):
	name=key
	set_meta(&"gameplay_dynamic",true)
	collision_layer=0
	collision_mask=0
	var van=key=="watch"
	var path=Cars.path_for(code)
	var length: float
	if not path.is_empty():
		var spec=Cars.MODELS[code]
		length=spec.size.z
		axles=spec.axles
		roof=Cars.roof(code)
		model=load(path).instantiate()
		model.position.z=-spec.hull.y
		shell=model.get_node("Hull/Shell")
		wheel=model.get_node("Hull/Wheel")
		distant=model.get_node("Distant")
		distant.set_meta(&"optical_only",true)
		if RenderingServer.get_current_rendering_method()=="forward_plus":
			distant.visibility_range_end_margin=12.
			distant.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DEPENDENCIES
		for piece in model.find_children("*","GeometryInstance3D",true,false):
			piece.set_meta(Street.MANAGED,true)
		for hub in ["FL","FR","RL","RR"]: wheels.append(model.get_node(hub))
		hull(Vector3(0,.48,0),Vector3(spec.hull.x,.96,length-.09))
		hull(Vector3(0,(.96+roof)*.5,.27),Vector3(spec.hull.x-.26,roof-.96,3.82 if van else 2.86))
	else:
		# Public builds without the game-only cars use the approved +X bodies.
		length=4.74 if van else 4.24
		axles=Vector4(.957,.32444,-1.30626,1.43927) if van else Vector4(.87,.32444,-1.36543,1.12608)
		roof=1.72 if van else 1.42
		model=load(BACKUP+key+".glb").instantiate()
		model.rotation.y=PI*.5
		shell=model if model is MeshInstance3D else model.find_children("*","MeshInstance3D",true,false)[0]
		var paint=ShaderMaterial.new()
		paint.shader=preload("res://shaders/patrol_finish.gdshader")
		paint.set_shader_parameter("weather",preload("res://assets/fieldwork/rain_limewash.png"))
		paint.set_shader_parameter("condensation",preload("res://assets/fieldwork/carriage_condensation.png"))
		shell.material_override=paint
		Street.detail(shell,110.)
		hull(Vector3(0,.49,0),Vector3(1.99 if van else 1.81,.98,length-.11))
		hull(Vector3(0,1.35,.29) if van else Vector3(0,1.21,.31),
			Vector3(1.89,.75,3.88) if van else Vector3(1.49,.48,1.85))
	add_child(model)
	# Use the measured hubs, including the Enforcer's chassis offset.
	var ground=Saloon.new()
	ground.contact_patch(false,Vector3(axles.x,axles.w+model.position.z,axles.z+model.position.z))
	var contact=MeshInstance3D.new()
	contact.name="TyreContact"
	contact.mesh=ground.bake()
	contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Street.detail(contact,32.)
	add_child(contact)
	engine=source("Rolling",preload("res://assets/rides/patrol/coast.wav"),.45,4.,42.)
	engine.panning_strength=preload("res://scripts/player_hearing.gd").steady_pan()
	if van: return
	siren=source("Wail",preload("res://assets/rides/patrol/wail.wav"),roof,8.,82.)
	siren.pitch_scale=.935 if key=="aid" else 1.
	bar=OmniLight3D.new()
	bar.name="RoofSpill"
	bar.position=Vector3(0,roof+.23,model.position.z+.18)
	bar.omni_range=5.4
	bar.light_volumetric_fog_energy=0.
	bar.distance_fade_enabled=true
	bar.distance_fade_begin=23.
	bar.distance_fade_length=9.
	bar.hide()
	add_child(bar)
	if key!="aid": return
	# Aim at the kerb relative to the parked bumper, never the moving actor.
	beam=SpotLight3D.new()
	beam.name="Kerb"
	beam.transform=Transform3D(Basis.IDENTITY,Vector3(-.57,.72,-length*.5-.06)).looking_at(Vector3(-3.9,.18,-6.5))
	beam.spot_range=9.
	beam.spot_angle=26.
	beam.spot_angle_attenuation=1.4
	beam.light_color=Color("ffdfa4")
	beam.light_energy=4.2
	beam.light_volumetric_fog_energy=0.
	beam.hide()
	add_child(beam)

# A fitted double behind the glass, not a network NPC. Pose once in car
# space; the skeleton, its grip and the factory seat then travel together.
func seat_driver(code: String):
	if not distant: return
	var officer=Avatar.new()
	officer.name="Driver"
	model.add_child(officer)
	officer.build_double(driver_skin(str(name)))
	officer.rotation.y=PI
	var rig=officer.skeleton
	var joints={}
	for i in rig.get_bone_count(): joints[officer.Motion.tag(rig.get_bone_name(i))]=i
	var ik=preload("res://scripts/actor_equipment.gd").new()
	ik.actor=officer
	ik.rig=rig
	var seat=Cars.hip(code,0)
	var pelvis=officer.to_local(ik.world_pose(joints.hips).origin)
	officer.scale=Vector3.ONE*minf(.96,(roof-seat.y-.065)/(1.82-pelvis.y))
	officer.position=seat-officer.basis*pelvis
	for side in ["left","right"]:
		var chain={}
		for part in ["arm","forearm","hand","thigh","shin","foot"]:
			var tag=side+"_"+part
			if joints.has(tag): chain[part]=joints[tag]
		ik.chains[side]=chain
		var sign_x=signf(model.to_local(ik.world_pose(chain.arm).origin).x-seat.x)
		var radius=.155 if code=="frackcruiser91baero" else .181
		ik.solve(side,wheel.to_global(Vector3(sign_x*radius,.027,.037)))
		var pedal=model.to_global(seat+Vector3(sign_x*.12,-.39,-.51))
		ik.bend(chain.thigh,chain.shin,chain.foot,pedal,model.global_basis*Vector3(0,1,-.32))
	ik.free()
	for part in officer.find_children("*","GeometryInstance3D",true,false):
		part.set_meta(Street.MANAGED,true)
		part.visibility_parent=part.get_path_to(distant)

func source(label: String,stream: AudioStreamWAV,height: float,nearby: float,reach: float) -> AudioStreamPlayer3D:
	var emitter=AudioStreamPlayer3D.new()
	emitter.name=label
	emitter.stream=stream
	emitter.bus=&"SFX"
	emitter.position.y=height
	emitter.unit_size=nearby
	emitter.max_distance=reach
	emitter.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	emitter.attenuation_filter_cutoff_hz=3100.
	add_child(emitter)
	return emitter

func mix(emitter: AudioStreamPlayer3D,level: float,gain: float,time: float):
	if level<.001:
		if emitter.playing: emitter.stop()
		return
	# Cap the close field too: a camera beside the roof must never undo ducking.
	emitter.volume_db=gain+linear_to_db(level)
	emitter.max_db=emitter.volume_db
	if not emitter.playing: emitter.play(fposmod(time*emitter.pitch_scale,emitter.stream.get_length()))

func silence():
	engine.stop()
	if siren: siren.stop()

# Signed distance to the bay. A shallow S-bend joins the through lane.
# Evaluate heading, steer and tyre contact from the same path on every peer.
func drive(s: float,velocity: float):
	if metres==s and speed==velocity: return
	metres=s
	speed=velocity
	var bend=exp(-s*s/144.)
	var slope=lane*bend*s/72.
	var curvature=lane*bend*(1.-s*s/72.)/72.
	var at=bay+forward*s+forward.cross(Vector3.UP)*lane*(1.-bend)
	var edge=maxf(at.x-151.36,-133.56-at.x) if forward.x!=0. else maxf(at.z-105.19,-96.53-at.z)
	at.y-=.16*smoothstep(0.,2.47,edge)
	transform=Transform3D(Basis(Vector3.UP,atan2(-forward.x,-forward.z)-atan(slope)),at)
	# All arrivals play during the reel / behind the closed gate. Only the
	# parked body blocks walking; never drag a peer along a departure path.
	collision_layer=1 if speed<.15 else 0
	var spin=wrapf(-s/axles.y,-PI,PI)
	if distant:
		var steer=-atan((axles.w-axles.z)*curvature)*smoothstep(0.,1.5,speed)
		wheel.basis=Basis(wheel.get_meta("axis"),steer*2.19)
		for i in wheels.size():
			wheels[i].basis=Basis(Vector3.UP,steer if i<2 else 0.)*Basis(Vector3.RIGHT,spin)
	else:
		shell.set_instance_shader_parameter(&"tyres",Vector3(-axles.z,-axles.w,spin))

func light(sweep: float,front: float,rear: float,searching:=false):
	if beam: beam.visible=searching
	var value=Vector4(maxf(sweep,0.),maxf(-sweep,0.),front,rear)
	if value==circuit: return
	circuit=value
	if distant:
		for mesh in [shell,distant]:
			mesh.set_instance_shader_parameter(&"lamps",Vector2(front*3.1,rear))
			if bar: mesh.set_instance_shader_parameter(&"patrol_bar",Vector3(value.x,value.y,roof))
	else:
		shell.set_instance_shader_parameter(&"circuit",value)
	if bar:
		bar.visible=absf(sweep)>.015
		bar.light_color=Edit.RED if sweep>0. else Edit.BLUE
		bar.light_energy=absf(sweep)*1.85

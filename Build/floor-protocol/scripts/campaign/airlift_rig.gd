extends Node3D
## Shared visuals for the courier and the player aircraft. The licensed frame
## is packed locally; source-only builds use the same axes and mounting points.
const Power=preload("res://scripts/campaign/drone_power.gd")
const SKIN="res://assets/rides/airlift.scn"
const PINS=["FL","FR","BL","BR"]
static var motor_sound: AudioStreamWAV
static var frame_scene: PackedScene
var blades=[]
var markers=[]
var motor: AudioStreamPlayer3D
var beacon: OmniLight3D
var parcel: Node3D
var frame: Node3D
var phase=0.
var elapsed=0.
var courier=false
var warning=0
var gimbal=0.
var tilt=Vector3.ZERO
var tick=-1
var previous: Transform3D
var target: Transform3D
var previous_tilt=Vector3.ZERO
var previous_phase=0.

static func engine() -> AudioStreamWAV:
	if motor_sound: return motor_sound
	# Four slightly detuned three-blade rotors, turbulent air and blade pass.
	const RATE=22050
	var pcm=PackedByteArray(); pcm.resize(RATE*2)
	var rng=RandomNumberGenerator.new(); rng.seed=177
	var hiss=0.
	for i in RATE:
		var t=TAU*i/RATE
		hiss=lerpf(hiss,rng.randf_range(-1.,1.),.43)
		var v=hiss*(.17+.046*sin(33*t))
		for speed in [92,95,97,99]:
			var a=t*speed+.33*sin(t*3+speed)
			v+=.048*sin(a)+.105*sin(3*a)+.033*sin(6*a)+.018*sin(12*a)
		pcm.encode_s16(i*2,int(clampf(v,-1.,1.)*30000))
	motor_sound=AudioStreamWAV.new()
	motor_sound.format=AudioStreamWAV.FORMAT_16_BITS
	motor_sound.mix_rate=RATE; motor_sound.data=pcm
	motor_sound.loop_mode=AudioStreamWAV.LOOP_FORWARD; motor_sound.loop_end=RATE
	return motor_sound

static func block(parent: Node3D,at: Vector3,size: Vector3,color: Color,lit=false) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	var box=BoxMesh.new(); box.size=size; node.mesh=box
	var mat=StandardMaterial3D.new()
	mat.albedo_color=color
	if lit:
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled=true; mat.emission=color; mat.emission_energy_multiplier=4.
	box.material=mat; node.position=at
	parent.add_child(node)
	return node

static func cell() -> Node3D:
	var pack=Node3D.new()
	block(pack,Vector3.ZERO,Vector3(.122,.081,.077),Color("2b3b44"))
	block(pack,Vector3(0,0,.041),Vector3(.113,.067,.008),Color("17232c"))
	for i in 4:
		block(pack,Vector3(.02,.015-i*.01,.046),Vector3(.033,.005,.002),Color("62f3b8"),true)
		block(pack,Vector3(-.023+i*.015,.042,0),Vector3(.008,.004,.021),Color("ffca63"))
	for side in [-1,1]:
		block(pack,Vector3(-.024,.01*side,.046),Vector3(.009,.026,.002),Color("62f3b8"),true).rotation.z=-.57
	block(pack,Vector3(-.024,0,.046),Vector3(.024,.006,.002),Color("62f3b8"),true)
	return pack

static func utility() -> Node3D:
	var body=Node3D.new()
	var graphite=Color("263439")
	block(body,Vector3.ZERO,Vector3(.088,.046,.18),graphite)
	block(body,Vector3.UP*.035,Vector3(.068,.032,.11),Color("e98f36"))
	block(body,Vector3(0,0,-.097),Vector3(.05,.039,.02),Color("11171d"))
	block(body,Vector3(0,0,-.108),Vector3(.023,.023,.005),Color("75cbd3"))
	for pin in PINS:
		var hub=Vector3(.115 if pin.ends_with("R") else -.115,0,.105 if pin.begins_with("B") else -.105)
		block(body,hub*.5,Vector3(.018,.014,hub.length()),graphite).rotation.y=atan2(hub.x,hub.z)
		block(body,hub,Vector3(.03,.032,.03),Color("47555a"))
		var rotor=Node3D.new(); rotor.name=pin; body.add_child(rotor); rotor.position=hub+Vector3.UP*.02
		for j in 3:
			var angle=TAU*j/3.
			block(rotor,Vector3(.045,0,0).rotated(Vector3.UP,angle),Vector3(.09,.004,.015),graphite).rotation.y=angle
	return body

static func airframe() -> Node3D:
	if frame_scene==null and ResourceLoader.exists(SKIN): frame_scene=load(SKIN)
	return frame_scene.instantiate() if frame_scene else utility()

func mount(parent: Node3D,delivery: bool):
	courier=delivery
	set_process(false)
	parent.add_child(self)
	frame=airframe()
	add_child(frame)
	frame.scale=Vector3.ONE*(3.3 if courier else 1.65)
	for pin in PINS:
		var rotor=frame.get_node(pin)
		blades.append(rotor)
		var color=Color("ff4528") if pin.ends_with("L") else Color("27ffd0")
		var nav=rotor.position-Vector3.UP*.041
		block(frame,nav+Vector3.UP*.009,Vector3(.027,.019,.027),Color("222831"))
		markers.append(block(frame,nav-Vector3.UP*.005,Vector3(.026,.012,.026),color,true))
	var width=.5 if courier else .24
	parcel=preload("res://scripts/campaign/post_carton.gd").order(width)
	add_child(parcel); parcel.position.y=-width*.52
	for x in [-1.,1.]:
		block(self,Vector3(x*width*.26,-width*.21,0),Vector3(width*.035,width*.26,width*.26),Color("202529"))
	beacon=OmniLight3D.new(); beacon.position.y=-width*.32
	beacon.light_color=Color("ffaf54") if courier else Color("8defff")
	beacon.omni_range=4.; beacon.shadow_enabled=false; add_child(beacon)
	motor=AudioStreamPlayer3D.new()
	motor.stream=engine(); motor.unit_size=5. if courier else 2.3
	motor.max_distance=115.; motor.volume_db=-8. if courier else -15.
	if AudioServer.get_bus_index("SFX")>=0: motor.bus="SFX"
	add_child(motor); motor.play()

func show_charge(charge: float):
	var band=2 if charge<=Power.RETURN else 1 if charge<=Power.WARNING else 0
	if band==warning: return
	warning=band
	beacon.light_color=Color("ff4d33") if band==2 else Color("ffae36") if band==1 else Color("8defff")

func park(loaded: bool):
	set_process(false)
	tick=-1
	motor.stream_paused=true
	beacon.visible=false
	parcel.visible=loaded
	tilt=Vector3.ZERO
	frame.rotation=Vector3.ZERO
	for lamp in markers: lamp.visible=false

func animate(dt: float,speed: float,loaded: bool,landing=false,bank=Vector3.ZERO):
	# The pilot and courier set an absolute pose on every simulation tick.
	# Never read a partially drawn frame back into flight or navigation.
	var now=Engine.get_physics_frames()
	if tick<0: set_process(true)
	var snap=tick!=now-1 or target.origin.distance_squared_to(position)>1.
	previous=transform if snap else target
	target=transform; tick=now
	previous_tilt=tilt
	tilt=bank if tilt.is_equal_approx(bank) else tilt.lerp(bank,1.-exp(-dt*10.))
	previous_phase=phase
	if not beacon.visible: beacon.visible=true
	if parcel.visible!=loaded: parcel.visible=loaded
	elapsed+=dt
	var rpm=.89+minf(.41,speed*.017)+.018*sin(elapsed*11.)
	motor.pitch_scale=rpm
	phase=fmod(phase+dt*rpm*47.,TAU)
	# Keep the hidden pilot's rotor clock and sound running, not the
	# lights. Each side flashes together; only touch nodes at a transition.
	if not visible: return
	var beat=fmod(elapsed,.68)
	for i in 2:
		var lit=fmod(beat+i*.34,.68)<.38
		if markers[i].visible!=lit:
			markers[i].visible=lit; markers[i+2].visible=lit
	var power=(1.2 if landing else .18)+(1.4 if beat<.09 or beat>.16 and beat<.24 else 0.)
	if not is_equal_approx(beacon.light_energy,power): beacon.light_energy=power

func _process(_dt: float):
	if not visible or tick!=Engine.get_physics_frames(): return
	var fraction=clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
	if previous!=target: transform=previous.interpolate_with(target,fraction)
	if previous_tilt!=tilt: frame.rotation=previous_tilt.lerp(tilt,fraction)
	elif not frame.rotation.is_equal_approx(tilt): frame.rotation=tilt
	var spin=lerp_angle(previous_phase,phase,fraction)
	for i in 4: blades[i].rotation.y=spin if i==0 or i==3 else -spin

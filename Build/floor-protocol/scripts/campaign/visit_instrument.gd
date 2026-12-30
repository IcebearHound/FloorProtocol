extends Node3D
## The 3F visitor intercom. The camera, indicator jewels, sound sources
## and mouse hits all use the same local frame as the three brass seats.
const Visit=preload("res://scripts/campaign/visit_line.gd")
const Survey=preload("res://assets/clinic_2013/survey.tres")
const HIT=preload("res://assets/audio/field/desk_knock.wav")
const CONTACT=preload("res://assets/switchboard/detent.wav")
const CATCH=preload("res://assets/switchboard/pawl.wav")
const KEYS=[Vector3(-.264,-.028,.054),Vector3(0,-.028,.054),Vector3(.264,-.028,.054)]
const AMBER=Color("ffae45")
var queue: ShaderMaterial
var photograph: ShaderMaterial
var station: OmniLight3D
var lamp: OmniLight3D
var eyes=[]
var caps=[]
var speakers=[]
var contact: AudioStreamPlayer3D
var latch: AudioStreamPlayer3D
var played=[0,0]
var serial=0
var schedule=[]
var phase=-1
var pressed=-1
var depth=0.
var clock=0.

func fit(b: Node3D,panel: Node3D,slip: Node3D):
	name="VisitorRoom"
	global_transform=Transform3D(b.global_basis.orthonormalized()*Basis(Vector3.UP,PI*.5),panel.global_position)
	var board=b.get_node_or_null("Clinic2013/outpatient_Amber")
	var frame=b.get_node_or_null("HospitalUpper/Floor3/Clinic2013/inpatient_Art_lineup")
	if board: queue=board.material_override
	if frame: photograph=frame.material_override
	station=pool_of_light(Vector3(0,.212,.38),.912)
	lamp=pool_of_light(to_local(slip.global_position+Vector3.UP*.23),.792)
	lamp.light_color=Color("ffcb94")
	contact=sound(CONTACT,Vector3.ZERO,-15.)
	latch=sound(CATCH,Vector3.ZERO,-13.)
	for x in [-.264,.264]:
		var pilot=MeshInstance3D.new()
		var lens=SphereMesh.new()
		lens.radius=.016; lens.height=.032; lens.radial_segments=16; lens.rings=7
		pilot.mesh=lens; pilot.scale.z=.61
		var enamel=StandardMaterial3D.new()
		enamel.emission_enabled=true; enamel.emission=AMBER
		enamel.emission_energy_multiplier=0.
		enamel.roughness=.23; enamel.albedo_color=Color("6e2816")
		pilot.material_override=enamel
		pilot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pilot.position=Vector3(x,.051,.022)
		add_child(pilot); eyes.append(enamel)
		speakers.append(sound(HIT,Vector3(x,.114,.073),-9.))
	for i in 3:
		var cap=MeshInstance3D.new()
		var face=CylinderMesh.new()
		face.top_radius=.039; face.bottom_radius=.043; face.height=.016; face.radial_segments=32
		cap.mesh=face; cap.rotation.x=PI*.5; cap.position=KEYS[i]+Vector3.BACK*.007
		var enamel=StandardMaterial3D.new()
		enamel.albedo_color=Color("bf5535" if i==1 else "578577")
		enamel.roughness=.36; cap.material_override=enamel
		add_child(cap); caps.append(cap)

func pool_of_light(at: Vector3,radius: float) -> OmniLight3D:
	var light=OmniLight3D.new()
	light.position=at; light.omni_range=radius; light.omni_attenuation=1.06
	light.light_color=Color("ffeab9"); light.light_specular=.22; light.light_energy=0.
	light.light_bake_mode=Light3D.BAKE_DISABLED
	add_child(light)
	return light

func sound(clip: AudioStreamWAV,at: Vector3,level: float) -> AudioStreamPlayer3D:
	var player=AudioStreamPlayer3D.new()
	player.stream=clip; player.bus="SFX"; player.position=at
	player.volume_db=level; player.max_distance=7.; player.unit_size=1.4
	player.max_polyphony=3
	add_child(player)
	return player

func tap(index: int):
	pressed=index; depth=.118
	contact.play()

func respond(side: int,after: bool=false):
	var player=speakers[side]
	player.pitch_scale=.93 if after else 1.17
	player.play()
	eyes[side].emission_energy_multiplier=3.5

func pick(camera: Camera3D,point: Vector2) -> int:
	for i in 3:
		var centre=camera.unproject_position(to_global(KEYS[i]))
		var edge=camera.unproject_position(to_global(KEYS[i]+Vector3.RIGHT*.095))
		if point.distance_to(centre)<=maxf(24.,centre.distance_to(edge)): return i
	return -1

func pose(camera: Camera3D,amount: float):
	# Above the switch is a real, two-exposure group portrait. Pull
	# back far enough to include the empty chair, not a duplicate on HUD.
	var dims=camera.get_viewport().get_visible_rect().size
	var aspect=dims.x/maxf(1.,dims.y)
	var eye=Vector3(0,-.047,1.055).lerp(Vector3(-.454,.595,1.774),amount)
	camera.global_transform=global_transform*Transform3D(Basis.IDENTITY,eye)
	var tall=maxf(.815,1.148/maxf(.1,aspect))
	var wide=maxf(1.68,2.15/maxf(.1,aspect))
	camera.fov=rad_to_deg(2.*atan(.5*lerpf(tall,wide,amount)/(eye.z-.05)))

func call_number(index: int):
	if phase==index: return
	phase=index
	if queue: queue.set_shader_parameter("call_shift",Survey.get_meta("calls")[index])
	if photograph: photograph.set_shader_parameter("exposure_lock",1. if index==4 else -1. if index==3 else 0.)

func _exit_tree():
	call_number(0)

func present(data: Dictionary,key: String,delta: float):
	var f=data.five_day
	var active=f.event=="D3-02"
	var outcome=Visit.result(f)
	var number=0
	if active:
		if outcome!= "": number=3 if outcome==Visit.HOME else 4
		elif f.done.has("extension"): number=2
		elif f.done.has("label"): number=1
	call_number(number)
	if not active and not serial: return
	clock+=delta
	lamp.light_energy=.58 if key==Visit.NOTE else 0.
	station.light_energy=.42 if key==Visit.KEY or number>2 else 0.
	if pressed>=0:
		depth=maxf(0.,depth-delta)
		caps[pressed].position.z=KEYS[pressed].z+.007-.014*sin(PI*depth/.118)
		if depth==0.:
			latch.play()
			pressed=-1
	for eye in eyes:
		eye.emission_energy_multiplier=move_toward(eye.emission_energy_multiplier,0.,delta*27.)
	if not active:
		serial=0
		return
	if key!=Visit.KEY: return
	var line=f.get("visit_line",{})
	if line.is_empty():
		var ring=.4+.35*sin(clock*3.6)
		for eye in eyes: eye.emission_energy_multiplier=ring
		return
	if serial!=int(line.serial):
		serial=int(line.serial); played=[0,0]
		schedule=Visit.timetable(f)
	var now=Visit.elapsed(data)
	for side in 2:
		var row=schedule[side]
		while played[side]<row.size() and row[played[side]]<=now:
			var index=played[side]
			played[side]+=1
			# A late join sees all the marks but hears no simultaneous burst.
			if now-row[index]<150: respond(side,index==line.beats.size())

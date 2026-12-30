extends Node3D
## Street furniture for the alarm and the following daylight patrol. The crew
## never owns these cars; everything below is derived from the shared story.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Edit=preload("res://scripts/campaign/east_signal.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const Saloon=preload("res://scripts/campaign/parked_saloons.gd")
const STREET=Vector3(60.,0.,-51.4)
const AID=Vector3(39.1,0.,-27.5)
const WATCH=Vector3(39.1,0.,8.3)
enum Shift { NONE, RETREAT, DAYLIGHT }
var shift=Shift.NONE
var street: Unit
var aid: Unit
var watch: Unit

class Unit extends StaticBody3D:
	var shell: MeshInstance3D
	var bar: OmniLight3D
	var beam: SpotLight3D
	var circuit=Vector4.ZERO

	func hull(at: Vector3,size: Vector3):
		var hit=CollisionShape3D.new()
		hit.shape=BoxShape3D.new()
		hit.shape.size=size
		hit.position=at
		add_child(hit)

	func fit(key: String,paint: ShaderMaterial,shadow: ArrayMesh):
		var van=key=="watch"
		var model=load("res://assets/rides/patrol/"+key+".glb").instantiate()
		add_child(model)
		shell=model if model is MeshInstance3D else model.find_children("*","MeshInstance3D",true,false)[0]
		shell.material_override=paint
		Street.landmark(shell)
		collision_layer=1
		collision_mask=0
		hull(Vector3(0,.49,0),Vector3(4.64,.98,1.99) if van else Vector3(4.13,.98,1.81))
		hull(Vector3(-.29,1.35,0) if van else Vector3(-.31,1.21,0),
			Vector3(3.88,.75,1.89) if van else Vector3(1.85,.48,1.49))
		# District contact patch is authored nose +Z, these GLBs nose +X.
		var contact=MeshInstance3D.new()
		contact.name="TyreContact"
		contact.mesh=shadow
		contact.rotation.y=PI*.5
		contact.scale=Vector3(1.39,1.,1.126) if van else Vector3(1.26,1.,1.022)
		contact.position.x=-.037 if van else .147
		contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Street.detail(contact,32.)
		add_child(contact)
		if van: return
		bar=OmniLight3D.new()
		bar.name="RoofSpill"
		bar.position=Vector3(-.325,1.68,0)
		bar.omni_range=5.4
		bar.light_volumetric_fog_energy=0.
		bar.distance_fade_enabled=true
		bar.distance_fade_begin=23.
		bar.distance_fade_length=9.
		bar.hide()
		add_child(bar)
		if key!="aid": return
		# A pool on the kerb, not a marker on the woman's body. No tracking
		# once she gets up and no light following her double to the gate.
		beam=SpotLight3D.new()
		beam.name="Kerb"
		beam.transform=Transform3D(Basis.IDENTITY,Vector3(2.16,.72,-.49)).looking_at(Vector3(7.,.18,-2.6))
		beam.spot_range=9.
		beam.spot_angle=26.
		beam.spot_angle_attenuation=1.4
		beam.light_color=Color("ffdfa4")
		beam.light_energy=4.2
		beam.light_volumetric_fog_energy=0.
		beam.hide()
		add_child(beam)

	func light(sweep: float,front: float,rear: float):
		var value=Vector4(maxf(sweep,0.),maxf(-sweep,0.),front,rear)
		if value==circuit: return
		circuit=value
		shell.set_instance_shader_parameter(&"circuit",value)
		if beam: beam.visible=front>0.
		if bar:
			bar.visible=absf(sweep)>.015
			bar.light_color=Edit.RED if sweep>0. else Edit.BLUE
			bar.light_energy=absf(sweep)*1.85

func park(key: String,at: Vector3,yaw: float,paint: ShaderMaterial,shadow: ArrayMesh) -> Unit:
	var car=Unit.new()
	car.name=key
	car.position=at
	car.rotation.y=yaw
	car.fit(key,paint,shadow)
	add_child(car)
	return car

func change(c,next: int):
	for car in get_children():
		remove_child(car)
		car.queue_free()
	street=null; aid=null; watch=null
	shift=next
	if shift==Shift.NONE: return
	var paint=ShaderMaterial.new()
	paint.shader=preload("res://shaders/patrol_finish.gdshader")
	paint.set_shader_parameter("weather",preload("res://assets/fieldwork/rain_limewash.png"))
	paint.set_shader_parameter("condensation",preload("res://assets/fieldwork/carriage_condensation.png"))
	var ground=Saloon.new()
	ground.contact_patch()
	var shadow=ground.bake()
	if shift==Shift.RETREAT:
		street=park("street",Space.point(c,"B06",STREET),PI,paint,shadow)
		aid=park("aid",Space.point(c,"east_gate",AID),deg_to_rad(-80.),paint,shadow)
	else:
		watch=park("watch",Space.point(c,"east_gate",WATCH),PI*.5,paint,shadow)

static func duty(f: Dictionary) -> int:
	match f.event:
		"D3-03": return Shift.RETREAT if Edit.running(f) else Shift.NONE
		"D3-04","D3-05": return Shift.RETREAT
		"D4-01","D4-02": return Shift.DAYLIGHT
	return Shift.NONE

func sync(c):
	var f=c.public.five_day
	var next=duty(f)
	if next!=shift: change(c,next)
	if shift==Shift.NONE: return
	var camp=f.world.get("camp",{})
	if shift==Shift.DAYLIGHT:
		# The van waits dark through the false visit. No all-clear until
		# the actual pedestrian leaf is released; never signal the main gate.
		var open=f.event=="D4-02" and camp.get("daylight_route",false)
		watch.light(0.,.48 if open else 0.,.6 if open else 0.)
		return
	var film=f.event=="D3-03"
	var lit=film or (f.event=="D3-04" and not camp.get("locked",false) and not f.get("failed",false))
	var time=Edit.elapsed(f) if film else Edit.LENGTH+float(f.event_seconds)
	var returning=lit and time>=Edit.TURN
	var guiding=returning and not camp.get("started",false)
	var searching=returning and not camp.get("rescued",false)
	street.light(Edit.sweep(time) if guiding else 0.,.72 if guiding else 0.,.8 if guiding else 0.)
	aid.light(Edit.sweep(time+.36) if returning else 0.,1. if searching else 0.,.8 if returning else 0.)

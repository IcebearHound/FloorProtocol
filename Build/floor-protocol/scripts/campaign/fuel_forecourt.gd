extends "res://scripts/campaign/field_hardware.gd"
const Deck=preload("res://scripts/campaign/roller_deck.gd")
var bogie=Deck.new()
var caster_shade: MeshInstance3D
## Measurements are relative to the counter, handle and grid anchors.
## The gate, crate and actor retain their collisions in FiveDayFuel.
const Iron=preload("res://scripts/campaign/forecourt_iron.gd")
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Livery=preload("res://scripts/campaign/petrol_eaves.gd")
var dispatch
var clock
var yard
var life=preload("res://scripts/campaign/forecourt_dayshift.gd").new()
var limit: StandardMaterial3D
const Print=preload("res://scripts/campaign/forecourt_print.gd")
var interlock: MeshInstance3D
var lane_sign: MeshInstance3D
var cart_grip: Node3D
var slide_grip: Node3D
var crate: Node3D
var handle: Node3D
var lip: Node3D
var mast: OmniLight3D
var warning: StandardMaterial3D
var casters: AudioStreamPlayer3D
var mesh_motor: AudioStreamPlayer3D
var last_position=Vector3.INF
var last_opening=-1.
var last_roll=-1.
var last_pull=-1.
const SOUNDS={
	"contact":preload("res://assets/five-day/authored/forecourt-contact.wav"),
	"casters":preload("res://assets/five-day/authored/forecourt-casters.wav"),
	"mesh":preload("res://assets/five-day/authored/forecourt-mesh.wav")
}

func emitter(root: Node3D,at: Vector3,asset: String,volume: float) -> AudioStreamPlayer3D:
	var node=AudioStreamPlayer3D.new()
	node.bus="SFX"; node.unit_size=2.1; node.max_distance=22; node.volume_db=volume
	node.stream=SOUNDS[asset]
	root.add_child(node); node.position=at
	return node

func lens(root: Node3D,at: Vector3,radius: float,length: float,glass: Color,front: bool) -> StandardMaterial3D:
	var tube=CylinderMesh.new()
	tube.top_radius=radius; tube.bottom_radius=radius; tube.height=length; tube.radial_segments=20
	var lamp=MeshInstance3D.new()
	lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.mesh=tube
	var bulb=StandardMaterial3D.new()
	bulb.albedo_color=glass.darkened(.49)
	bulb.roughness=.28
	bulb.emission_enabled=true; bulb.emission=glass
	lamp.material_override=bulb
	root.add_child(lamp); lamp.position=at
	if front: lamp.rotation.x=PI*.5
	return bulb

func setup(fuel):
	name="BayThree"
	Livery.install(fuel.c.map)
	yard=preload("res://scripts/campaign/forecourt_yard.gd").new()
	add_child(yard); yard.position=fuel.Space.offset(fuel.c,"B02")
	yard.install()
	fuel.w.root.add_child(life); life.position=yard.position
	life.fit()

func steps(fuel,parts) -> Array:
	return yard.steps(parts)+life.steps(yard,parts)+[
		_clock.bind(parts.clock),_dispatch.bind(parts.phone),
		assemble_station.bind(fuel.Space.point(fuel.c,"B02",Vector3(-110.8,1.11,15.826))),
		_wheels.bind(fuel.cart.get_child(1)),assemble_cart.bind(parts.battery),
		assemble_gate.bind(fuel.GATE_AT,parts.cabinet,parts.handle),
		assemble_bay.bind(fuel.GATE_AT+Vector3(0,0,Sheet.BAY.z-Sheet.GATE.z))]

func _clock(frame):
	clock=preload("res://scripts/campaign/forecourt_clock.gd").new()
	yard.add_child(clock); clock.setup(self,frame)

func _dispatch(handset):
	dispatch=preload("res://scripts/campaign/forecourt_dispatch.gd").new()
	yard.add_child(dispatch); dispatch.setup(self,handset)

func _wheels(trolley):
	bogie.fit(trolley,"fuel")
	caster_shade=preload("res://scripts/campaign/forecourt_contact.gd").cart(bogie.chassis,true)

func assemble_station(at: Vector3):
	# The shop owns the counter and the notice on the glass, even off shift.
	light(self,at+Vector3(-.11,1.31,-.32),Color("fff0ca"),.15,1.8)

func assemble_cart(hardware):
	crate=mount(self,Vector3.ZERO)
	hardware.attach(crate,"StandbyBattery")
	cart_grip=mount(crate,Vector3(.095,.85,.283))
	Print.mount(crate,Vector3(0,.626,-.013),Vector2(.367,.094),Print.LED,Print.CELL).rotation.x=-PI/2
	plate(crate,Vector3(0,.352,.256),Vector3(.43,.148,.019),INK)
	Print.mount(crate,Vector3(0,.352,.268),Vector2(.422,.141),Print.LED,Print.CELL)
	var tag=mount(crate,Vector3(0,.352,-.245),PI)
	plate(tag,Vector3.ZERO,Vector3(.392,.188,.01),Livery.WHITE)
	Print.mount(tag,Vector3(0,.045,.014),Vector2(.381,.087),Print.LED,Print.CELL)
	Print.mount(tag,Vector3(0,-.046,.014),Vector2(.381,.087),Print.LED,Print.BACK)
	light(crate,Vector3(.02,1.64,.57),Color("fae3c6"),1.05,2.7)
	casters=emitter(crate,Vector3(0,.16,.24),"casters",-19.)

func assemble_gate(at: Vector3,cabinet,yoke):
	var frame=mount(self,at)
	for x in [-Sheet.RAIL,Sheet.RAIL]:
		plate(frame,Vector3(x,2.23,0),Vector3(.15,4.7,.226),CAST)
		plate(frame,Vector3(x,.42,0),Vector3(.204,1.05,.27),PAINT)
		plate(frame,Vector3(x,2.59,.111),Vector3(.038,3.21,.02),TRIM)
	plate(frame,Vector3(0,4.54,0),Vector3(3.68,.34,.33),Livery.RED)
	plate(frame,Vector3(0,4.379,.166),Vector3(3.68,.043,.018),Livery.WHITE)
	plate(frame,Vector3(0,4.326,0),Vector3(3.4,.065,.17),INK)
	Print.mount(frame,Vector3(0,4.54,.176),Vector2(2.069,.335),Print.LANE,Print.SERVICE,0.,.19,57.)
	plate(frame,Vector3(0,-.051,0),Vector3(3.34,.097,.171),CAST)
	lip=mount(self,Vector3.ZERO)
	# Read the clearance from the other side of the apron. The repeater
	# rides the grille; the smaller indicator belongs to the fixed switch.
	plate(lip,Vector3(0,-.118,.113),Vector3(2.31,.474,.108),CAST)
	plate(lip,Vector3(0,-.118,.174),Vector3(2.224,.391,.02),INK)
	lane_sign=Print.mount(lip,Vector3(0,-.118,.19),Vector2(2.214,.382),Print.LED,Print.REPAIRS,0.,.61,42.)
	plate(lip,Vector3(0,-1.03,.018),Vector3(3.3,.14,.117),INK)
	for i in 15:
		plate(lip,Vector3(-1.5+i*.214,-1.031,.081),Vector3(.1,.122,.008),GOLD).rotation.z=-.39
	cabinet.attach(frame,"SwitchBox")
	interlock=Print.mount(frame,Vector3(1.448,1.55,.259),Vector2(.234,.089),Print.LED,Print.STAFF,0.,.52,15.)
	limit=lens(frame,Vector3(1.61,1.55,.274),.027,.017,GOLD,true)
	handle=mount(frame,Vector3(1.49,1.37,.257))
	yoke.attach(handle,"OrangeGrip")
	slide_grip=mount(handle,Vector3(.046,0,.168))
	light(frame,Vector3(1.39,1.83,.92),Color("ffe2b0"),.78,1.76)
	mesh_motor=emitter(frame,Vector3(1.38,2.12,.12),"mesh",-20.)

func assemble_bay(at: Vector3):
	# The sign is perpendicular to the approach from the window. Its feet
	# stand outside the figure's crossing and the public push lane.
	var post=mount(self,at+Vector3(Sheet.RAIL,0,0),-PI*.5)
	plate(post,Vector3(0,1.25,0),Vector3(.14,2.73,.14),CAST)
	plate(post,Vector3(0,1.99,.12),Vector3(1.58,.88,.12),INK)
	plate(post,Vector3(0,1.99,.193),Vector3(1.52,.817,.04),Livery.RED)
	Print.mount(post,Vector3(0,1.99,.219),Vector2(1.495,.801),Print.BAYS,Print.THREE,0.,.14,42.)
	plate(post,Vector3(0,2.53,0),Vector3(.4,.18,.34),CAST)
	var guard=Iron.new()
	guard.warning_cage()
	guard.attach(post,"SteelGuard").position=Vector3(0,2.73,0)
	warning=lens(post,Vector3(0,2.746,0),.114,.203,GOLD,false)
	mast=light(post,Vector3(0,2.43,.96),Color("ffb34c"),3.2,4.2)

func refresh(fuel,state: Dictionary,now: float):
	clock.refresh(fuel,state,now)
	dispatch.refresh(fuel,state,now)
	crate.visible=fuel.cart.visible
	if crate.visible:
		# The signed-off location includes 10 mm spawn clearance; the
		# physics body then settles during the first push. Only the caster
		# stems telescope. Never move the shared handle or replicated body.
		var drop=clampf(fuel.cart.position.y-life.position.y,0.,Sheet.CART.y)
		if not is_equal_approx(caster_shade.position.y,-drop):
			caster_shade.position.y=-drop
			for axle in bogie.axles: axle.pin.position.y=Deck.RAD-drop
		bogie.roll()
	crate.position=fuel.cart.position
	lip.position=fuel.gate.position
	var f=fuel.c.public.five_day
	var progress=float(state.get("gate",0.))
	handle.position.y=1.37-.36*progress
	var locked=progress>=.99
	var blocked=state.get("obstructed",false)
	var ready=f.event=="D2-03" and (f.done.has("rollcall") or Sheet.precleared(f))
	var pulse=0.
	if not locked and f.event=="D2-03":
		pulse=1.45+.64*sin(now*5.) if f.done.has("cart") else .29
	warning.emission_energy_multiplier=pulse
	mast.light_energy=pulse*3.
	var status=Print.LOCKED if locked else Print.PERSON if blocked else Print.STAFF if Sheet.attendant(f) else Print.CLEAR if ready else Print.WAIT
	Print.select(interlock,status)
	var board=Print.WARNING if Sheet.calling(f) else Print.REPAIRS if f.event=="D2-03" else Print.OFF
	if locked: board=Print.CLOSED
	elif blocked: board=Print.BLOCKED
	elif Sheet.attendant(f): board=Print.CLOSING
	elif ready: board=Print.CLEAR
	Print.select(lane_sign,board)
	limit.emission=GREEN if locked else WIRE if blocked else GOLD
	limit.emission_energy_multiplier=1.12 if locked else pulse if ready else .0
	if last_position.is_finite() and last_position.distance_to(crate.position)>.001 and int(state.get("cart_owner",0))>0:
		last_roll=now
		if not casters.playing: casters.play()
	if now-last_roll>.13 and casters.playing: casters.stop()
	if last_opening>=0 and progress>last_opening and ready:
		last_pull=now
		if not mesh_motor.playing and progress<.98: mesh_motor.play(progress*3.)
	if now-last_pull>.15 and mesh_motor.playing: mesh_motor.stop()
	last_position=crate.position if crate.visible else Vector3.INF
	last_opening=progress

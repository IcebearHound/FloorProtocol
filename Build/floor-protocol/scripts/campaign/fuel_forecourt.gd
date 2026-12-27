extends "res://scripts/campaign/field_hardware.gd"
const Deck=preload("res://scripts/campaign/roller_deck.gd")
var bogie=Deck.new()
## Measurements are relative to the counter, handle and grid anchors.
## The gate, crate and actor retain their collisions in FiveDayFuel.
const Iron=preload("res://scripts/campaign/forecourt_iron.gd")
var limit: StandardMaterial3D
var cart_grip: Node3D
var slide_grip: Node3D
var crate: Node3D
var handle: Node3D
var lip: Node3D
var mast: OmniLight3D
var warning: StandardMaterial3D
var receive: StandardMaterial3D
var casters: AudioStreamPlayer3D
var mesh_motor: AudioStreamPlayer3D
var last_position=Vector3.INF
var last_opening=-1.
var last_roll=-1.
var last_pull=-1.

func emitter(root: Node3D,at: Vector3,asset: String,volume: float) -> AudioStreamPlayer3D:
	var node=AudioStreamPlayer3D.new()
	node.bus="SFX"; node.unit_size=2.1; node.max_distance=22; node.volume_db=volume
	node.stream=load("res://assets/five-day/authored/forecourt-"+asset+".wav")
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
	preload("res://scripts/campaign/petrol_eaves.gd").install(fuel.c.map)
	assemble_station(fuel.radio.position)
	bogie.fit(fuel.cart.get_child(1),"fuel")
	assemble_cart()
	assemble_gate(fuel.GATE_AT)
	assemble_bay(fuel.GATE_AT+Vector3(0,0,-2.6))

func assemble_station(at: Vector3):
	var dock=mount(self,at)
	var fixed=Iron.new()
	fixed.open_circuit()
	fixed.attach(dock,"OpenCircuit")
	print_on(dock,Vector3(.066,.392,-.107),"03    检修对讲",.063)
	receive=lens(dock,Vector3(.352,.394,-.086),.022,.012,GOLD,true)
	light(dock,Vector3(.03,.46,.64),Color("f7e2c5"),.48,1.42)
	# Ticket slot and collection shelf on the outside of the glass.
	var sill=mount(dock,Vector3(-1.27,-.355,-.06))
	plate(sill,Vector3.ZERO,Vector3(1.04,.135,.14),TEAL)
	plate(sill,Vector3(-.28,0,.076),Vector3(.392,.101,.02),INK)
	plate(sill,Vector3(-.28,0,.09),Vector3(.33,.023,.015),TRIM)
	print_on(sill,Vector3(.196,0,.075),"社区领取",.071)
	light(sill,Vector3(-.11,1.31,-.32),Color("fff0ca"),.15,1.8)

func assemble_cart():
	crate=mount(self,Vector3.ZERO)
	var hardware=Iron.new()
	hardware.crate()
	hardware.attach(crate,"EmergencyChest")
	cart_grip=mount(crate,Vector3(.095,.85,.283))
	print_on(crate,Vector3(0,.622,-.013),"应急电源",.073,INK).rotation.x=-PI/2
	light(crate,Vector3(.02,1.64,.57),Color("fae3c6"),1.05,2.7)
	casters=emitter(crate,Vector3(0,.16,.24),"casters",-19.)

func assemble_gate(at: Vector3):
	var frame=mount(self,at)
	for x in [-1.71,1.71]:
		plate(frame,Vector3(x,2.23,0),Vector3(.15,4.7,.226),CAST)
		plate(frame,Vector3(x,.42,0),Vector3(.204,1.05,.27),PAINT)
		plate(frame,Vector3(x,2.59,.111),Vector3(.038,3.21,.02),TRIM)
	plate(frame,Vector3(0,4.54,0),Vector3(3.68,.34,.33),TEAL)
	plate(frame,Vector3(0,4.326,0),Vector3(3.4,.065,.17),INK)
	print_on(frame,Vector3(0,4.54,.17),"03     检 修 区",.222)
	lip=mount(self,Vector3.ZERO)
	plate(lip,Vector3(0,-1.03,.018),Vector3(3.3,.14,.117),INK)
	for i in 15:
		plate(lip,Vector3(-1.5+i*.214,-1.031,.081),Vector3(.1,.122,.008),GOLD).rotation.z=-.39
	var cabinet=Iron.new()
	cabinet.switch_box()
	cabinet.attach(frame,"SwitchBox")
	print_on(frame,Vector3(1.448,1.55,.259),"落 闸",.063)
	limit=lens(frame,Vector3(1.61,1.55,.274),.027,.017,GOLD,true)
	handle=mount(frame,Vector3(1.49,1.37,.257))
	var yoke=Iron.new()
	yoke.pull_handle()
	yoke.attach(handle,"OrangeGrip")
	slide_grip=mount(handle,Vector3(.046,0,.168))
	light(frame,Vector3(1.39,1.83,.92),Color("ffe2b0"),.78,1.76)
	mesh_motor=emitter(frame,Vector3(1.38,2.12,.12),"mesh",-20.)

func assemble_bay(at: Vector3):
	# The sign is perpendicular to the approach from the window. Its feet
	# stand outside the figure's crossing and the public push lane.
	var post=mount(self,at+Vector3(1.62,0,0),-PI*.5)
	plate(post,Vector3(0,1.25,0),Vector3(.14,2.73,.14),CAST)
	plate(post,Vector3(0,1.99,.12),Vector3(1.58,.88,.12),INK)
	plate(post,Vector3(0,1.99,.193),Vector3(1.52,.817,.04),TEAL)
	print_on(post,Vector3(-.31,2,.221),"03",.57)
	print_on(post,Vector3(.39,2,.221),"检修",.229)
	plate(post,Vector3(0,2.53,0),Vector3(.4,.18,.34),CAST)
	var guard=Iron.new()
	guard.warning_cage()
	guard.attach(post,"SteelGuard").position=Vector3(0,2.73,0)
	warning=lens(post,Vector3(0,2.746,0),.114,.203,GOLD,false)
	mast=light(post,Vector3(0,2.43,.96),Color("ffb34c"),3.2,4.2)
	for z in [-1.23,1.23]:
		plate(post,Vector3(z,-.084,1.69),Vector3(.085,.01,3.2),GOLD)
		plate(post,Vector3(z,.286,.38),Vector3(.128,.81,.128),PAINT)
		for y in [.34,.57]: plate(post,Vector3(z,y,.38),Vector3(.137,.079,.137),PAPER)

func refresh(fuel,state: Dictionary,now: float):
	crate.visible=not state.collected
	bogie.roll()
	crate.position=fuel.cart.position
	lip.position=fuel.gate.position
	var progress=float(state.gate)
	handle.position.y=1.37-.36*progress
	var pulse=1.-.5*progress
	if progress<.99:
		pulse=1.45+.64*sin(now*5.) if state.registered else .48
	warning.emission_energy_multiplier=pulse
	mast.light_energy=pulse*3.
	limit.emission=GREEN if progress>=.99 else WIRE if state.get("obstructed",false) else GOLD
	limit.emission_energy_multiplier=1.12 if progress>=.99 else pulse
	var audio=fuel.c.dialogue_audio
	var live=audio.current.get("source_key","")=="fuel_intercom" and is_instance_valid(audio.current_voice) and audio.current_voice.player.playing
	receive.emission_energy_multiplier=2.2+sin(now*27.) if live else 0.
	if last_position.is_finite() and last_position.distance_to(crate.position)>.001 and int(state.cart_owner)>0:
		last_roll=now
		if not casters.playing: casters.play()
	if now-last_roll>.13 and casters.playing: casters.stop()
	if last_opening>=0 and progress>last_opening:
		last_pull=now
		if not mesh_motor.playing and progress<.98: mesh_motor.play(progress*3.)
	if now-last_pull>.15 and mesh_motor.playing: mesh_motor.stop()
	last_position=crate.position; last_opening=progress

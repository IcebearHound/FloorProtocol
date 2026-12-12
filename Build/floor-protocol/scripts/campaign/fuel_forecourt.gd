extends Node3D
## All measurements are relative to surveyed counter, handle and grid anchors.
## The gate, crate and actor keep their gameplay collisions in FiveDayFuel.
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const INK=Color("161e23")
const CAST=Color("374749")
const TRIM=Color("808989")
const TEAL=Color("195455")
const PAINT=Color("c9752d")
const GOLD=Color("ffbd41")
const PAPER=Color("f3e8cb")
const WIRE=Color("b9482d")
const GREEN=Color("86ffce")
var palette={}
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

func mount(parent: Node3D,at: Vector3,yaw: float=0.) -> Node3D:
	var node=Node3D.new()
	parent.add_child(node); node.position=at; node.rotation.y=yaw
	return node

func plate(root: Node3D,at: Vector3,extent: Vector3,color: Color) -> MeshInstance3D:
	if not palette.has(color):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=color; mat.roughness=.76
		if color==TRIM: mat.metallic=.55; mat.roughness=.42
		palette[color]=mat
	var obj=MeshInstance3D.new(); var box=BoxMesh.new()
	box.size=extent; obj.mesh=box; obj.material_override=palette[color]
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(obj); obj.position=at
	return obj

func lit(panel: MeshInstance3D,color: Color) -> StandardMaterial3D:
	var mat=panel.material_override.duplicate()
	mat.emission_enabled=true; mat.emission=color; mat.emission_energy_multiplier=1.2
	panel.material_override=mat
	return mat

func print_on(root: Node3D,at: Vector3,words: String,height: float,color: Color=PAPER) -> Label3D:
	var ink=Label3D.new()
	ink.font=FONT; ink.font_size=56; ink.pixel_size=height/56.
	ink.text=words; ink.modulate=color; ink.outline_size=0; ink.double_sided=false
	root.add_child(ink); ink.position=at
	return ink

func light(root: Node3D,at: Vector3,color: Color,energy: float,radius: float) -> OmniLight3D:
	var bulb=OmniLight3D.new()
	root.add_child(bulb); bulb.position=at; bulb.light_color=color
	bulb.omni_range=radius; bulb.light_energy=energy; bulb.omni_attenuation=1.28
	return bulb

func emitter(root: Node3D,at: Vector3,asset: String,volume: float) -> AudioStreamPlayer3D:
	var node=AudioStreamPlayer3D.new()
	node.bus="SFX"; node.unit_size=2.1; node.max_distance=22; node.volume_db=volume
	node.stream=load("res://assets/five-day/authored/forecourt-"+asset+".wav")
	root.add_child(node); node.position=at
	return node

func setup(fuel):
	name="BayThree"
	assemble_station(fuel.radio.position)
	assemble_cart()
	assemble_gate(fuel.GATE_AT)
	assemble_bay(fuel.GATE_AT+Vector3(0,0,-2.6))

func assemble_station(at: Vector3):
	var dock=mount(self,at)
	plate(dock,Vector3(.12,.17,-.163),Vector3(.63,.72,.053),TRIM)
	plate(dock,Vector3(.12,.17,-.133),Vector3(.6,.69,.013),TEAL)
	plate(dock,Vector3(.12,-.022,-.008),Vector3(.65,.044,.32),CAST)
	plate(dock,Vector3(.12,.394,-.121),Vector3(.6,.12,.009),INK)
	print_on(dock,Vector3(.055,.392,-.114),"03    检修对讲",.065)
	# The lower connector and both its contacts are visibly clear of the jack.
	plate(dock,Vector3(.265,.21,-.113),Vector3(.21,.19,.044),PAPER)
	plate(dock,Vector3(.265,.21,-.088),Vector3(.124,.092,.012),CAST)
	for x in [.242,.288]: plate(dock,Vector3(x,.21,-.079),Vector3(.012,.041,.009),INK)
	plate(dock,Vector3(.258,.026,.037),Vector3(.088,.054,.073),WIRE)
	for x in [.235,.281]: plate(dock,Vector3(x,.069,.037),Vector3(.009,.036,.012),TRIM)
	var cable=PackedVector3Array([Vector3(.258,.018,.071),Vector3(.263,-.016,.17),Vector3(.252,-.177,.193),Vector3(.189,-.244,.212),Vector3(.078,-.238,.211),Vector3(.034,-.147,.189),Vector3(.048,.022,.158),Vector3(.061,.042,.072)])
	for i in cable.size()-1:
		var segment=cable[i+1]-cable[i]
		plate(dock,(cable[i+1]+cable[i])*.5,Vector3(.019,.019,segment.length()+.007),WIRE).basis=Basis.looking_at(segment)
	receive=lit(plate(dock,Vector3(.362,.394,-.108),Vector3(.022,.068,.016),INK),GOLD)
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
	# Stand directly on the trolley deck. Latches and straps move with it.
	plate(crate,Vector3(0,.348,0),Vector3(.648,.445,.464),TEAL)
	for y in [.16,.52]:
		plate(crate,Vector3(0,y,0),Vector3(.67,.052,.491),CAST)
	plate(crate,Vector3(0,.584,0),Vector3(.674,.052,.5),TEAL)
	for x in [-.229,.229]:
		plate(crate,Vector3(x,.364,0),Vector3(.054,.49,.513),PAINT)
		plate(crate,Vector3(x,.61,0),Vector3(.054,.011,.514),GOLD)
		plate(crate,Vector3(x,.48,.26),Vector3(.079,.086,.02),TRIM)
		plate(crate,Vector3(x,.48,.273),Vector3(.049,.046,.008),INK)
	plate(crate,Vector3(0,.613,0),Vector3(.345,.009,.189),PAPER)
	print_on(crate,Vector3(0,.622,-.013),"应急电源",.073,INK).rotation.x=-PI/2
	plate(crate,Vector3(0,.62,.053),Vector3(.24,.005,.013),WIRE)
	for x in [-.25,.25]:
		plate(crate,Vector3(x,.85,.27),Vector3(.031,.067,.067),INK)
	plate(crate,Vector3(0,.85,.27),Vector3(.48,.056,.055),GOLD)
	for x in [-.18,-.15,.15,.18]: plate(crate,Vector3(x,.85,.27),Vector3(.014,.059,.059),CAST)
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
	plate(frame,Vector3(1.517,1.26,.134),Vector3(.433,.85,.151),TRIM)
	plate(frame,Vector3(1.517,1.26,.217),Vector3(.411,.831,.03),CAST)
	plate(frame,Vector3(1.48,1.195,.241),Vector3(.166,.53,.027),INK)
	plate(frame,Vector3(1.48,1.195,.257),Vector3(.042,.49,.016),TRIM)
	print_on(frame,Vector3(1.51,1.55,.235),"落 闸",.079)
	handle=mount(frame,Vector3(1.49,1.37,.257))
	plate(handle,Vector3(0,0,.063),Vector3(.056,.073,.143),INK)
	plate(handle,Vector3(0,0,.145),Vector3(.34,.069,.069),GOLD)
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
	warning=lit(plate(post,Vector3(0,2.73,0),Vector3(.28,.24,.277),GOLD),GOLD)
	mast=light(post,Vector3(0,2.43,.96),Color("ffb34c"),3.2,4.2)
	for z in [-1.23,1.23]:
		plate(post,Vector3(z,-.084,1.69),Vector3(.085,.01,3.2),GOLD)
		plate(post,Vector3(z,.286,.38),Vector3(.128,.81,.128),PAINT)
		for y in [.34,.57]: plate(post,Vector3(z,y,.38),Vector3(.137,.079,.137),PAPER)

func refresh(fuel,state: Dictionary,now: float):
	crate.visible=not state.collected
	crate.position=fuel.cart.position
	lip.position=fuel.gate.position
	var progress=float(state.gate)
	handle.position.y=1.37-.36*progress
	var pulse=1.-.5*progress
	if progress<.99:
		pulse=1.45+.64*sin(now*5.) if state.registered else .48
	warning.emission_energy_multiplier=pulse
	mast.light_energy=pulse*3.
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

extends "res://scripts/campaign/field_hardware.gd"
const Deck=preload("res://scripts/campaign/roller_deck.gd")
var bogie=Deck.new()
## East gate machinery. Sound and motion follow replicated travel, not input.
const HORN=preload("res://assets/five-day/authored/east-horn.wav")
const DRIVE=preload("res://assets/five-day/authored/east-drive.wav")
const BOLT=preload("res://assets/five-day/authored/east-bolt.wav")
const IMPACT=preload("res://assets/five-day/authored/east-impact.wav")
const ROLL=preload("res://assets/five-day/authored/ward-castors.wav")
const ORANGE=Color("ff7b27")
const BLUE=Color("a3c8ff")
const SIGNAL=Color("ff3522")
const IRON=Color("243135")
const YELLOW=Color("f4ab24")
var wheel: Node3D
var latch: Node3D
var rescue: Node3D
var spill: OmniLight3D
var torch_lens: StandardMaterial3D
var rim_light: OmniLight3D
var alarm: OmniLight3D
var lens: StandardMaterial3D
var rail_lights=[]
var cart_lamp: OmniLight3D
var handle: StandardMaterial3D
var warning: AudioStreamPlayer3D
var motor: AudioStreamPlayer3D
var click: AudioStreamPlayer3D
var impact: AudioStreamPlayer3D
var rollers: AudioStreamPlayer3D
var last={}
var moving_until=0.
var rolling_until=0.

func sound(parent,at,stream,level):
	var s=AudioStreamPlayer3D.new(); parent.add_child(s)
	s.position=at; s.stream=stream; s.volume_db=level; s.bus="SFX"
	s.unit_size=2.2; s.max_distance=24.
	return s

func solid(base: Node3D,at: Vector3,extent: Vector3):
	var body=StaticBody3D.new(); base.add_child(body); body.position=at
	body.collision_layer=1; body.collision_mask=0
	var shape=CollisionShape3D.new(); body.add_child(shape)
	shape.shape=BoxShape3D.new(); shape.shape.size=extent

func wheel_hub(root,at,radius,depth,color):
	var part=plate(root,at,Vector3.ONE,color)
	var mesh=CylinderMesh.new(); mesh.radial_segments=16; mesh.rings=1
	mesh.height=depth; mesh.top_radius=radius; mesh.bottom_radius=radius
	part.mesh=mesh; part.rotation.x=PI/2
	return part

static func press(parent: Node3D,part: String) -> MeshInstance3D:
	var piece=MeshInstance3D.new()
	piece.name=part.to_pascal_case()
	piece.mesh=load("res://assets/after_hours/winch/"+part+".res")
	parent.add_child(piece)
	return piece

func beacon(parent: Node3D,at: Vector3,scale_by: float) -> StandardMaterial3D:
	var base=mount(parent,at)
	base.scale=Vector3.ONE*scale_by
	press(base,"cage")
	var glass=press(base,"beacon")
	var mat=glass.mesh.surface_get_material(0).duplicate()
	mat.albedo_color=Color("c34219")
	mat.roughness=.25
	mat.emission_enabled=true
	mat.emission=SIGNAL
	glass.material_override=mat
	return mat

func build(g):
	# Keep each part in its existing kinematic frame; the right hand
	# follows a point on the turning crank and the left hand stays fixed.
	var post=mount(self,g.c.targets.five_camp_gate.position,-PI/2)
	press(post,"housing")
	solid(post,Vector3(0,-.29,-.24),Vector3(.45,1.3,.23))
	print_on(post,Vector3(0,.286,-.06),"东 门   /   07",.047,INK)
	wheel=mount(post,Vector3.ZERO)
	press(wheel,"crank")
	var spare=mount(self,g.Space.point(g.c,"east_gate",g.WINCH_SIDE),2.15)
	press(spare,"deputy")
	lens=beacon(post,Vector3(0,.493,-.236),1.)
	alarm=light(post,Vector3(0,.56,-.22),SIGNAL,0.,2.6)
	light(post,Vector3(-.43,.74,.71),Color("ffd39a"),.84,3.1)
	warning=sound(post,Vector3.UP*.5,HORN,-17)
	motor=sound(post,Vector3.ZERO,DRIVE,-14)
	impact=sound(post,Vector3(-1.68,.2,-1.12),IMPACT,-6)
	build_latch(g)
	build_crossing(g)
	build_cart(g)
	build_rescue(g)

func build_latch(g):
	var lock=mount(self,g.c.targets.five_camp_latch.position,-PI/2)
	press(lock,"latch_tower")
	solid(lock,Vector3(0,-.31,-.214),Vector3(.144,1.25,.2))
	print_on(lock,Vector3(0,.275,-.044),"侧 门",.047)
	latch=mount(lock,Vector3.ZERO)
	press(latch,"slide")
	click=sound(lock,Vector3.ZERO,BOLT,-9)
	light(lock,Vector3(.31,.61,.81),Color("ffc38f"),.92,3.35)
	if is_instance_valid(g.pedestrian):
		var door=g.pedestrian
		for y in [.33,1.28]:
			plate(door,Vector3(.61,y,0),Vector3(1.13,.091,.083),YELLOW)
			for x in [.16,.48,.8,1.12]: plate(door,Vector3(x,y,0),Vector3(.105,.088,.089),IRON)
		var badge=mount(door,Vector3(.585,.84,-.061),PI)
		plate(badge,Vector3.ZERO,Vector3(.49,.215,.047),TEAL)
		print_on(badge,Vector3(0,0,.026),"人 行",.104)

func build_crossing(g):
	var street=mount(self,g.Space.point(g.c,"east_gate",Vector3(35.2,.156,0)))
	for x in [-.164,.164]:
		plate(street,Vector3(x,0,-.55),Vector3(.055,.012,10.53),TRIM)
	for i in 14:
		var y=.31 if i%2==0 else .26
		plate(street,Vector3(-.336,.002,-5.11+.7*i),Vector3(.096,.013,y),YELLOW).rotation.y=-.34
	light(street,Vector3(2.55,2.65,-2.29),BLUE,2.46,6.35)
	light(street,Vector3(2.1,2.34,2.1),Color("b3e2ea"),2.55,5.4)
	light(street,Vector3(6.52,2.65,.35),Color("ffc281"),2.27,6.4)
	if not g.c.compound_gates.gates.has(g.KEY): return
	for leaf in g.c.compound_gates.gates[g.KEY].leaves:
		# An independent cap follows the original head, including its impact.
		var cap=mount(street,Vector3.ZERO)
		var lamp=beacon(cap,Vector3(-.123,.886,0),.74)
		rail_lights.append([cap,leaf.head,lamp])

func build_cart(g):
	var body=g.cart
	bogie.fit(body.get_child(1),"gate")
	var casework=Deck.new()
	casework.relief_stock()
	casework.attach(body,"FloodRelief")
	handle=lit(plate(body,Vector3(0,.879,.278),Vector3(.093,.009,.017),YELLOW),GOLD)
	cart_lamp=light(body,Vector3(-.32,1.63,.39),Color("ffcb81"),.91,2.86)
	rollers=sound(body,Vector3.UP*.16,ROLL,-11)

func build_rescue(g):
	rescue=mount(self,g.c.targets.five_camp_survivor.position-Vector3.UP)
	var torch=mount(rescue,Vector3(-.36,.091,.48),1.2)
	wheel_hub(torch,Vector3.ZERO,.058,.328,IRON)
	wheel_hub(torch,Vector3(0,0,.127),.084,.136,PAINT)
	torch_lens=lit(wheel_hub(torch,Vector3(0,0,.203),.072,.018,PAPER),Color("ffdfad"))
	spill=light(torch,Vector3(0,.29,.32),Color("ffb475"),1.01,2.84)
	rim_light=light(rescue,Vector3(-.59,1.98,-.81),BLUE,1.37,3.7)

func sync(g,s,delta: float):
	bogie.roll()
	var f=g.c.public.five_day; var gate=g.c.compound_gates.state(g.KEY)
	var here=f.event=="D3-04"
	rescue.visible=not s.rescued
	spill.visible=here; rim_light.visible=here; torch_lens.emission_enabled=here
	var now={"start":s.started,"open":float(gate.opening),"lock":s.locked,"hit":s.damaged,"cart":g.cart.position}
	if not last.is_empty() and delta>0:
		if now.start and not last.start: warning.play()
		if now.open<last.open: moving_until=.16
		if now.cart.distance_squared_to(last.cart)>.000001: rolling_until=.16
		if now.lock and not last.lock: click.play()
		if now.hit and not last.hit: impact.play()
	last=now
	moving_until=maxf(0.,moving_until-delta); rolling_until=maxf(0.,rolling_until-delta)
	if moving_until>0 and here:
		if not motor.playing: motor.play()
	elif motor.playing: motor.stop()
	if rolling_until>0 and here:
		if not rollers.playing: rollers.play()
	elif rollers.playing: rollers.stop()
	wheel.rotation.z=-TAU*3.*(1.-now.open)
	var fraction=1. if s.locked and not s.get("daylight_route",false) else clampf(float(f.holds.get("lock",{}).get("progress",0))*.5,0.,1.)
	latch.position.y=lerpf(.114,-.162,smoothstep(.62,1.,fraction))
	handle.emission_energy_multiplier=.52 if not s.cleared else 0.
	cart_lamp.light_energy=.91 if not s.cleared else .08
	var pulse=0. if not here or not s.started else .5+.5*cos(float(f.event_seconds)*7.)
	alarm.light_energy=1.26*pulse
	lens.emission_energy_multiplier=.13+pulse*2.3
	for row in rail_lights:
		row[0].global_transform=row[1].global_transform
		row[2].emission_energy_multiplier=.19+1.8*pulse

extends RefCounted
## Door roots stay in survey coordinates. Both leaf colliders travel on
## the rail, while the beacon, pressure needle and glass stay on the jamb.
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const Cast=preload("res://scripts/campaign/night_cast.gd")
const Glass=preload("res://shaders/checkpoint_glass.gdshader")
const Layers=preload("res://scripts/render_layers.gd")
const AMBER=Color("ffaf34")
const STOP=Color("ff3824")
const PASS=Color("28e476")
var stock: Cast
var signals={}
var census=preload("res://scripts/campaign/safe07_census.gd").new()
var tray: Node3D
var slip: Node3D
var lost_power=false
var insert=0.
var feed=0.
var previous=-INF
var serial=-1
var office: Node3D
var passage: Node3D
var chamber_light: SpotLight3D

func fit(bay,world):
	# Cast is a Node3D, not a RefCounted resource. The shared lamp materials
	# are still used after fitting, so retain it for exactly this world's life.
	stock=Cast.new()
	world.add_child(stock,false,Node.INTERNAL_MODE_BACK)
	var glass=ShaderMaterial.new()
	glass.shader=Glass
	glass.set_shader_parameter("wash",Cast.BEADS)
	stock.dyes["Glass0"]=glass
	bay.locate(Vector3.ZERO)
	office=stock.piece("check_office",bay.room)
	passage=stock.piece("check_lock",bay.room)
	tray=stock.piece("check_tray",bay.room,Vector3(-2.931,1.096,5.902))
	slip=stock.piece("check_receipt",bay.room,Vector3(-2.925,.817,6.727))
	slip.hide()
	# Knee wall and return screens. The eye-height slot above the counter
	# stays free of ray blockers; all paths under/around the glass are solid.
	bay.solid(Vector3(-4.686,.535,6.034),Vector3(4.972,1.07,1.271),"counter")
	bay.solid(Vector3(-7.166,1.11,7.06),Vector3(.15,2.22,2.63))
	bay.solid(Vector3(-5.145,1.11,7.303),Vector3(.146,2.22,3.079))
	bay.solid(Vector3(-2.228,1.60,6.484),Vector3(.14,3.20,1.14))
	bay.solid(Vector3(-1.866,1.60,6.18),Vector3(.718,3.20,.628))
	bay.solid(Vector3(-2.17,.448,8.034),Vector3(.117,.896,1.55))
	for side in [-1.,1.]:
		bay.solid(Vector3(1.519*side,1.6,4.337),Vector3(.182,3.20,4.366))
		bay.solid(Vector3(1.33*side,.874,4.337),Vector3(.06,.096,4.278),"")
		for z in Air.RAIL.values():
			bay.solid(Vector3(side*1.637,1.3,z+.08),Vector3(1.17,2.6,.691))
	for x in [-6.19,-3.477]:
		bay.task_light(bay.room,Vector3(x,2.436,6.566),2.91,.83)
	chamber_light=bay.task_light(bay.room,Vector3(0,2.748,4.336),3.56,1.46,false)
	# A new survey point, on the same side of the rail as B's original
	# Area. E can reach both call plates when either pair is shut.
	world.layout.portal(Air.A,"reception",0.,6.99,Vector2.UP)
	var root=Node3D.new()
	root.name="Door_"+Air.A
	bay.room.add_child(root)
	root.position=Vector3(0,0,6.99)
	root.rotation.y=PI*.5
	world.doors[Air.A]={"root":root,"opened":false,"amount":0.,"angle":PI*.5,
		"locked":false,"ai_next":0.,"opening_width":2.10}
	world.target(Air.A,Vector3(0,1.25,6.99),"外闸 A · 气闸通道",Vector3(2.1,2.4,.85))
	world.targets[Air.A].area.reparent(root)
	for key in Air.RAIL: gate(world,key)

func gate(world,key: String):
	var door=world.doors[key]
	var outer=key==Air.A
	for part in door.root.get_children():
		if not part is Area3D: part.free()
	var frame=stock.piece("check_gate" if outer else "check_inner",door.root,Vector3(.24,0,0))
	frame.rotation.y=-PI*.5
	var lamp=frame.find_child("LS_Beacon",true,false)
	var beacon=StandardMaterial3D.new()
	beacon.emission_enabled=true
	beacon.emission_energy_multiplier=2.45
	beacon.albedo_color=AMBER
	beacon.emission=AMBER
	lamp.material_override=beacon
	door.light=lamp
	door["opposing"]=Air.other(key)
	var gauge=Node3D.new()
	frame.add_child(gauge)
	gauge.position=Vector3(1.644,1.84,.575) if outer else Vector3(-1.644,1.84,-.421)
	if not outer: gauge.rotation.y=PI
	var needle=Node3D.new()
	gauge.add_child(needle)
	world.box(Vector3(0,.039,0),Vector3(.007,.112,.005),world.mat("c52614",.21,.35),false,needle)
	signals[key]={"light":beacon,"needle":needle}
	var leaves=[]
	for side in [-1,1]:
		var closed=Vector3(.24,1.29,side*.525)
		var leaf=world.box(closed,Vector3(.16,2.56,1.05),world.mats.black,true,door.root)
		leaf.name="SlidingLeafLeft" if side<0 else "SlidingLeafRight"
		leaf.get_child(0).collision_layer=8
		leaf.get_child(0).set_meta("airlock",true)
		leaf.set_meta("closed_position",closed)
		leaf.set_meta("slide_offset",Vector3(0,0,side*1.086))
		# A moveable box is the rail proxy, not a blank plate over the porthole.
		Layers.set_mask(leaf,0)
		leaf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var skin=stock.piece("check_leaf",leaf)
		skin.rotation.y=-PI*.5
		if outer: census.fit(skin,stock,side)
		leaves.append(leaf)
	door.leaves=leaves
	door.slab=leaves[0]

func present(game,delta: float):
	var s=game.state
	var cycle=s.get("airlock",{})
	var phase=cycle.get("phase",Air.IDLE)
	var pressure=0.
	if phase==Air.BALANCE: pressure=sin(PI*clampf((cycle.until-s.elapsed)/cycle.get("hold",Air.SEALED),0.,1.))
	for key in signals:
		var gear=signals[key]
		var door=game.world.doors[key]
		var color=AMBER if phase==Air.IDLE or phase==Air.BALANCE else STOP
		if door.opened: color=PASS if door.amount>.86 else AMBER
		if gear.light.emission!=color:
			gear.light.albedo_color=color
			gear.light.emission=color
		gear.needle.rotation.z=1.71-3.32*pressure-.25*door.amount
	var loss=not s.power_done and s.has("intake_arrival") and s.intake_arrival.has("trip_at")
	if lost_power!=loss:
		lost_power=loss
		stock.dress("Lamp",0).set_shader_parameter("light_output",.58 if loss else 3.2)
	var now=float(s.elapsed)
	var stamp=int(s.get("visitor_serial",0))
	var changed=serial!=stamp
	var fresh=now<previous or now-previous>.56
	var checked=s.visitor_checked and not s.reception_done
	var issued=s.get("visitor_crosschecked",false) or s.reception_done
	if not fresh and not changed:
		if checked and insert<=0.: game.sound.spatial("drawer_slide",tray.global_position,-13.)
		if issued and feed<=0.: game.sound.spatial("drawer_catch",slip.global_position,-13.)
	insert=move_toward(insert,1. if checked else 0.,1. if fresh else delta*2.23)
	feed=move_toward(feed,1. if issued else 0.,1. if fresh else delta*2.84)
	tray.position.z=lerpf(5.902,6.323,smoothstep(0.,1.,insert))
	slip.visible=feed>.001
	slip.scale=Vector3(1.,maxf(.001,feed),maxf(.001,feed))
	serial=stamp
	previous=now

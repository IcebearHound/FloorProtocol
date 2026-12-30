extends RefCounted
## Door roots stay in survey coordinates. Both leaf colliders travel on
## the rail, while the beacon, pressure needle and glass stay on the jamb.
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const Fault=preload("res://scripts/campaign/safe07_fault.gd")
const Cast=preload("res://scripts/campaign/night_cast.gd")
const Glass=preload("res://shaders/checkpoint_glass.gdshader")
const VISIT=[Air.A,Air.B,Air.C,Air.D]
const AMBER=Color("ffaf34")
const STOP=Color("ff3824")
const PASS=Color("89d7f5")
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
var tray_home: Vector3

func fit(map: Node3D,world):
	# Retain a single stock owner for housings with shared finishes. The
	# public office and the two complete pressure chambers are native geometry.
	stock=Cast.new()
	world.add_child(stock,false,Node.INTERNAL_MODE_BACK)
	var floor_node=map.get_node("Areas/B1")
	var pieces=floor_node.get_node("Details")
	var glass=ShaderMaterial.new()
	glass.shader=Glass
	glass.set_shader_parameter("wash",Cast.BEADS)
	stock.dyes["Glass0"]=glass
	office=floor_node.get_node("Mounts/registration")
	passage=floor_node.get_node("Mounts/pad_in")
	tray=pieces.get_node("registration_tray")
	slip=pieces.get_node("registration_receipt")
	slip.hide()
	tray_home=tray.position
	for key in VISIT:
		var frame=pieces.get_node(key+"_frame")
		var lamp=frame.find_child("LS_Beacon",true,false)
		var beacon=StandardMaterial3D.new()
		beacon.emission_enabled=true
		beacon.emission_energy_multiplier=2.45
		beacon.albedo_color=AMBER
		beacon.emission=AMBER
		lamp.material_override=beacon
		var needle=Node3D.new()
		frame.add_child(needle)
		needle.position=Vector3(1.644,1.84,.575)
		world.box(Vector3(0,.039,0),Vector3(.007,.112,.005),world.mat("c52614",.21,.35),false,needle)
		signals[key]={"light":beacon,"needle":needle}
		# The second witness counts the departure lane, never the visitor queue.
		if key==Air.D:
			for leaf in world.doors[key].leaves:
				census.fit(leaf.get_node("Panel"),stock,signi(roundi(leaf.position.x*2.)))

func present(game,delta: float):
	var s=game.state
	for key in signals:
		var cycle=s.get(Air.RAIL[key],{})
		var phase=cycle.get("phase",Air.IDLE)
		var pressure=0.
		if phase==Air.BALANCE: pressure=sin(PI*clampf((cycle.until-s.elapsed)/cycle.get("hold",Air.SEALED),0.,1.))
		var gear=signals[key]
		var door=game.world.doors[key]
		var color=AMBER if phase==Air.IDLE or phase==Air.BALANCE else STOP
		if door.opened: color=PASS if door.amount>.86 else AMBER
		if gear.light.emission!=color:
			gear.light.albedo_color=color
			gear.light.emission=color
		gear.needle.rotation.z=1.71-3.32*pressure-.25*door.amount
	var loss=not Fault.supplied(s)
	if lost_power!=loss:
		lost_power=loss
		stock.dress("Lamp",0).set_shader_parameter("light_output",.11 if loss else 3.2)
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
	tray.position=tray_home+Vector3.BACK*(.342*smoothstep(0.,1.,insert))
	slip.visible=feed>.001
	slip.scale=Vector3(1.,maxf(.001,feed),maxf(.001,feed))
	serial=stamp
	previous=now

extends "res://scripts/campaign/field_hardware.gd"
## Parked customers share their saloon body. The taxi has a genuinely
## open arch and the dairy keeps an independent cold-chain chassis.
const Delivery=preload("res://scripts/campaign/delivery_bodies.gd")
const Contact=preload("res://scripts/campaign/forecourt_contact.gd")
const Stock=preload("res://scripts/campaign/street_coachwork.gd")
const Print=preload("res://scripts/campaign/forecourt_print.gd")
var line=Stock.new()
var shell_lights: Node3D
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const Car=preload("res://scripts/campaign/parked_saloons.gd")
const Kit=preload("res://scripts/campaign/forecourt_garage.gd")
const MILK_BLUE=Color("426794")
const SUNFLOWER=Color("eaa534")
const FLOUR=Color("ece6d6")
const OXBLOOD=Color("ac4135")
var cab: StaticBody3D
var customers: Node3D
var lamps: StandardMaterial3D
var was_open=true
var has_cab=true

func collision(parent: Node3D,at: Vector3,extent: Vector3):
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=extent
	parent.add_child(shape); shape.position=at

func park(parent: Node3D,id: String,at: Vector3,colour: Color,number: String,body: ArrayMesh,trim: ArrayMesh=null) -> StaticBody3D:
	var frame=StaticBody3D.new()
	frame.name=id
	frame.collision_layer=1; frame.collision_mask=0
	parent.add_child(frame)
	frame.position=at
	if at!=Sheet.CAB: frame.rotation.y=PI
	collision(frame,Vector3(0,.408,0),Vector3(1.6,.754,4.246))
	if at==Sheet.MILK:
		collision(frame,Vector3(0,1.405,-1.),Vector3(1.73,1.39,2.21))
		collision(frame,Vector3(0,1.132,.817),Vector3(1.43,.812,1.43))
	else: collision(frame,Vector3(0,.974,-.197),Vector3(1.411,.473,2.06))
	var modern=at!=Sheet.MILK and line.scene!=null
	if modern:
		var skin=line.mount(frame,colour,1,at==Sheet.CAB)
		if at==Sheet.CAB: shell_lights=skin
	else:
		var shell=MeshInstance3D.new(); frame.add_child(shell); shell.mesh=body
		shell.name="Body"
		var coat=body.surface_get_material(0).duplicate()
		coat.set_shader_parameter("finish",colour)
		shell.set_surface_override_material(0,coat)
		Street.landmark(shell)
	if trim:
		var hardware=MeshInstance3D.new(); frame.add_child(hardware); hardware.mesh=trim
		hardware.name="Hardware"
		Street.detail(hardware,29.)
		hardware.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Stock.registration(frame,number,modern)
	return frame

func fit():
	name="Regulars"
	customers=mount(self,Vector3.ZERO)
	customers.name="Afternoon"
	var shell=Car.new()
	var trim=Car.new()
	if not line.scene:
		shell.shell(); shell.cabin(); shell.wheels(trim); trim.fittings()
	var feet=line.footprint() if line.scene else Vector3(.69,Car.REAR,Car.FRONT)
	var shared=shell.bake() if not line.scene else null
	var detail=Contact.car(trim.bake(),feet)
	var family=park(customers,"PackedForTheRoad",Sheet.FAMILY,OXBLOOD,"槐C·67N30",shared,detail)
	var goods=Kit.new(); goods.luggage(); goods.attach(family,"RopedBags")
	collision(family,Vector3(0,1.489,-.22),Vector3(1.36,.52,1.28))
	var ivory=park(customers,"Filling",Sheet.FILL,FLOUR,"槐A·3F929",shared,detail)
	var fill=Kit.new(); fill.hose(); fill.attach(ivory,"FillerHose")
	var van=Delivery.new()
	van.cab(); van.refrigerator()
	var hubs=Delivery.new()
	var gear=Delivery.running_gear()
	if gear.is_empty(): van.wheels(hubs)
	hubs.near_cab(not gear.is_empty())
	var hardware=Contact.car(hubs.bake(),Vector3(.69,Car.REAR,Car.FRONT))
	var milk=park(customers,"MilkRound",Sheet.MILK,MILK_BLUE,"槐B·32M58",van.bake(),hardware)
	Delivery.fit_wheels(milk,gear,1)
	for side in [-1,1]:
		Print.mount(milk,Vector3(.878*side,1.529,-1.),Vector2(1.68,.71),Print.BAYS,Print.MILK,side*PI*.5)
	Print.mount(milk,Vector3(.441,1.278,-2.161),Vector2(.51,.145),Print.LANE,Print.COLD,PI)
	# Stock parking anchors sit four millimetres above the level pad.
	# Seat the complete optical assemblies, not the collisions or taxi.
	for frame in [family,ivory,milk]:
		for piece in frame.get_children():
			if piece is Node3D and not piece is CollisionShape3D:
				piece.position.y-=frame.position.y
	var taxi=Car.new(); var bright=Car.new()
	if not line.scene:
		taxi.shell(); taxi.cabin(); taxi.wheels(bright,true); bright.fittings()
	bright.contact_patch(true,feet)
	cab=park(self,"Puncture",Sheet.CAB,SUNFLOWER,Sheet.PLATE,taxi.bake() if not line.scene else null,bright.bake())
	var service=Kit.new()
	service.taximeter()
	service.missing_wheel(Stock.HUB if line.scene else Vector3(.692,.265,Car.FRONT),feet.y)
	service.attach(cab,"ThreeWheels")
	Stock.meter(cab,line.scene!=null,false)
	for side in [-1,1]:
		Print.mount(cab,Vector3(side*.823,.404,.299),Vector2(.428,.109),Print.LANE,Print.PASSENGER,side*PI*.5)
	if line.scene: return
	var bulb=BoxMesh.new()
	bulb.size=Vector3(.093,.083,.018)
	lamps=StandardMaterial3D.new()
	lamps.albedo_color=Color("d67023"); lamps.emission_enabled=true; lamps.emission=Color("ff8626")
	bulb.material=lamps
	for s in [-1,1]:
		for end in [-1,1]:
			var blinker=MeshInstance3D.new(); cab.add_child(blinker)
			blinker.mesh=bulb
			blinker.position=Vector3(s*.658,.535 if end>0 else .59,2.137*end)
			blinker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Street.detail(blinker,35.)

func present(working: bool,occupied: bool,hazard: bool,now: float):
	if working!=was_open:
		was_open=working; customers.visible=working
		for car in customers.get_children(): car.collision_layer=1 if working else 0
	if occupied!=has_cab:
		has_cab=occupied; cab.visible=occupied; cab.collision_layer=1 if occupied else 0
	if occupied:
		var blink=hazard and fmod(now,.89)<.37
		if shell_lights: Stock.lamps(shell_lights,Vector2(1.38,3.8) if blink else Vector2.ZERO)
		else: lamps.emission_energy_multiplier=3.7 if blink else 0.

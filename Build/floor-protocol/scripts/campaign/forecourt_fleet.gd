extends "res://scripts/campaign/field_hardware.gd"
## These are parked customers, not ride spawns. The two saloons share a
## casting. The taxi really has three wheels; the fourth arch is open.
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

# A short bonnet, an upright cab and two cold-room doors on the district
# wheelbase. Windows use the same cloudy glass as the parked street cars.
class FloatBody extends "res://scripts/campaign/parked_saloons.gd":
	func coach():
		shell()
		for s in [-1,1]:
			var a=Vector3(.753*s,.77,1.756)
			var b=Vector3(.647*s,1.523,1.32)
			var c=Vector3(.666*s,1.523,.18)
			var d=Vector3(.769*s,.77,.18)
			panel(a,b,c,d,Vector3.RIGHT*s,BLACK,PANE)
			panel(b,a,Vector3(0,.77,1.8),Vector3(0,1.519,1.348),Vector3.BACK,BLACK,PANE)
			rod(a,b,.054,LACQUER,PAINT)
			rod(c,d,.085,LACQUER,PAINT)
			rod(a,d,.037,LACQUER,PAINT)
			rod(a,Vector3(0,.774,1.8),.032,BLACK,CLOTH)
			rod(a.lerp(d,.28),b.lerp(c,.28),.019,BLACK,CLOTH)
			rod(a-Vector3.BACK*.57,Vector3(.938*s,.988,1.17),.019,BLACK,CLOTH)
			soft(Vector3(.962*s,1.017,1.151),Vector3(.168,.102,.207),.031,BLACK,CLOTH,END)
			rod(Vector3(.819*s,.61,.34),Vector3(.819*s,.61,.493),.019,CHROME,METAL)
			rod(Vector3(.06*s,.804,1.79),Vector3(.553*s,.85,1.696),.012,BLACK,CLOTH)
			box(Vector3(.79*s,.502,.166),Vector3(.038,.466,.014),BLACK,CLOTH)
		box(Vector3(0,.73,1.359),Vector3(1.522,.093,.832),LACQUER)
		box(Vector3(0,1.117,.15),Vector3(1.413,.78,.06),LACQUER)
		soft(Vector3(0,1.551,.74),Vector3(1.436,.086,1.316),.112,LACQUER,PAINT,Basis.IDENTITY,.033)
		soft(Vector3(0,1.404,-1.006),Vector3(1.72,1.394,2.178),.076,Color("ece6d6"),METAL,Basis.IDENTITY,.036)
		for s in [-1,1]:
			for y in [.781,1.978]:
				box(Vector3(.86*s,y,-1.006),Vector3(.021,.046,2.111),CHROME,METAL)
			for k in 9:
				box(Vector3(.86*s,1.834,-1.924+.23*k),Vector3(.016,.215,.015),CHROME,METAL)
			box(Vector3(.865*s,1.043,-1.006),Vector3(.018,.324,2.156),Color("213c67"),METAL)
			box(Vector3(.866*s,1.238,-1.006),Vector3(.02,.047,2.156),Color("a63930"),METAL)
			box(Vector3(.406*s,1.409,-2.102),Vector3(.799,1.307,.043),BLACK,CLOTH)
			box(Vector3(.406*s,1.409,-2.13),Vector3(.771,1.269,.033),IVORY,METAL)
			rod(Vector3(.135*s,.806,-2.167),Vector3(.135*s,2.02,-2.167),.021,CHROME,METAL)
			for y in [.929,1.498,1.87]:
				box(Vector3(.734*s,y,-2.164),Vector3(.18,.074,.043),CHROME,METAL)
				box(Vector3(.115*s,y,-2.168),Vector3(.112,.048,.067),BLACK,CLOTH)
			for j in 4:
				box(Vector3(s*(.3+.132*j),.866,-2.152),Vector3(.126,.061,.02),RUBY if j%2 else IVORY,GLAZE)
		box(Vector3(0,1.772,.159),Vector3(.947,.354,.18),IVORY,METAL)
		for i in 6: box(Vector3(0,1.664+i*.046,.259),Vector3(.798,.021,.014),BLACK,CLOTH)
		for j in 4: box(Vector3(0,.474+.038*j,2.14),Vector3(.447,.012,.016),CHROME,METAL)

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
		var coat=body.surface_get_material(0).duplicate()
		coat.set_shader_parameter("finish",colour)
		shell.set_surface_override_material(0,coat)
		Street.landmark(shell)
	if trim:
		var hardware=MeshInstance3D.new(); frame.add_child(hardware); hardware.mesh=trim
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
	trim.contact_patch()
	var shared=shell.bake() if not line.scene else null
	var detail=trim.bake()
	var family=park(customers,"PackedForTheRoad",Sheet.FAMILY,OXBLOOD,"槐C·67N30",shared,detail)
	var goods=Kit.new(); goods.luggage(); goods.attach(family,"RopedBags")
	collision(family,Vector3(0,1.489,-.22),Vector3(1.36,.52,1.28))
	var ivory=park(customers,"Filling",Sheet.FILL,FLOUR,"槐A·3F929",shared,detail)
	var fill=Kit.new(); fill.hose(); fill.attach(ivory,"FillerHose")
	var van=FloatBody.new(); van.coach()
	var hubs=Car.new(); van.wheels(hubs); hubs.contact_patch()
	var milk=park(customers,"MilkRound",Sheet.MILK,MILK_BLUE,"槐B·32M58",van.bake(),hubs.bake())
	for side in [-1,1]:
		Print.mount(milk,Vector3(.878*side,1.529,-1.),Vector2(1.68,.71),Print.BAYS,Print.MILK,side*PI*.5)
	Print.mount(milk,Vector3(.441,1.278,-2.161),Vector2(.51,.145),Print.LANE,Print.COLD,PI)
	var taxi=Car.new(); var bright=Car.new()
	if not line.scene:
		taxi.shell(); taxi.cabin(); taxi.wheels(bright,true); bright.fittings()
	bright.contact_patch(true)
	cab=park(self,"Puncture",Sheet.CAB,SUNFLOWER,Sheet.PLATE,taxi.bake() if not line.scene else null,bright.bake())
	var service=Kit.new()
	service.taximeter()
	service.missing_wheel(Stock.HUB if line.scene else Vector3(.692,.265,1.193))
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

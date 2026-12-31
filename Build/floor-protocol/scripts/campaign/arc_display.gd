extends "res://scripts/campaign/arc_fit.gd"
## Only visual instances are on the dais. A display must never get a
## driver, an engine, a watch-round key, or a saved parking position.
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const Bike=preload("res://scripts/campaign/duty_vehicle.gd")
const Paint=preload("res://scripts/campaign/ride_paint.gd")
const TOP=.112
const STANDS={
	"elva":[Vector3(-5.586,0,2.094),-2.245,Vector3(-2.585,0,3.812),.724],
	"jade":[Vector3(5.823,0,2.094),2.245,Vector3(2.754,0,3.769),-.724],
	"motorcycle":[Vector3(-6.256,0,-3.495),-1.364,Vector3(-4.239,0,-3.924),.652]
}

func fit(hall: Node3D,power: Light3D):
	for sku in STANDS:
		if not sku in hall.inventory: continue
		var stand=STANDS[sku]
		var motor=sku=="motorcycle"
		var at=stand[0]
		var radius=1.69 if motor else 2.978
		dais(at,radius)
		if not motor:
			halo(at+Vector3.UP*3.921,Vector2(2.74,2.369),.558)
			downlight(hall,"HighKey",at+Vector3(.46,4.18,1.498),4.65,7.3,53.,Color("fff7ef"))
			downlight(hall,"Rim",at+Vector3(-.982,4.,-1.335),3.,6.,48.,Color("eaf3ff"))
		else:
			halo(at+Vector3.UP*3.54,Vector2(1.636,1.235),.94)
		exhibit(hall,sku,at+Vector3.UP*TOP,stand[1])
		placard(hall,sku,stand[2],stand[3])
	finish_group(hall,"Plinths",power,51.)

func dais(at: Vector3,r: float):
	turn(at,[Vector2(r-.095,.023),Vector2(r-.095,.082)],GRAPHITE,METAL,76)
	turn(at,[Vector2(r-.089,.031),Vector2(r-.089,.052)],FOG,OPAL,76)
	turn(at,[Vector2(r-.102,.067),Vector2(r-.005,.067),Vector2(r,.071),Vector2(r,.104),Vector2(r-.008,.11),Vector2(r-.066,.11)],CHAMPAGNE,METAL,84)
	turn(at,[Vector2(r-.065,TOP),Vector2(0,TOP)],Color("c1c7d8"),STONE,84)
	for i in range(0,64,4):
		var rot=Basis(Vector3.UP,TAU*i/64.)
		box(at+rot*Vector3(0,TOP+.0015,r-.107),Vector3(.022,.002,.082),CHAMPAGNE,METAL,rot)

static func visual(sku: String,stock: PackedScene=null) -> Node3D:
	var kind=Catalog.model(sku)
	if kind=="motorcycle":
		var kit=load(Bike.kit_path()).instantiate()
		var model=kit.get_node("Motorcycle")
		model.owner=null
		for part in model.find_children("*","Node",true,false): part.owner=model
		kit.remove_child(model); kit.free()
		return model
	var car=(stock if stock else load(Catalog.Cars.path_for(kind))).instantiate()
	Paint.apply(kind,car,Catalog.paint(sku))
	return car

static func display_model(sku: String,stock: PackedScene=null) -> Node3D:
	var display=visual(sku,stock)
	for mesh in display.find_children("*","GeometryInstance3D",true,false):
		if mesh.visibility_range_end==0. or mesh.visibility_range_end>58.:
			mesh.visibility_range_end=58.
	return display

static func exhibit(hall: Node3D,sku: String,at: Vector3,yaw: float):
	var key="arc_car_"+sku
	var body=fixed(hall,"Show_"+sku,key)
	body.position=at; body.rotation.y=yaw
	var motor=sku=="motorcycle"
	var span=Vector3(.651,1.18,2.27) if motor else Catalog.Cars.size_for(Catalog.model(sku))
	if not motor: span.x*=.903 # exclude the mirrors from the solid envelope
	block(body,Vector3.UP*span.y*.5,span)
	target(body,key,Catalog.caption(sku),Vector3.UP*span.y*.5,span+Vector3(.133,.373,.115))
	body.add_child(display_model(sku))
	# A soft footprint still grounds the tyres with dynamic shadows off.
	var grad=Gradient.new()
	grad.offsets=PackedFloat32Array([0.,.54,.74,1.])
	grad.colors=PackedColorArray([Color("0b1214c9"),Color("0c1014a3"),Color("14182062"),Color("11191c00")])
	var shade=GradientTexture2D.new()
	shade.gradient=grad; shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(.5,.5); shade.fill_to=Vector2(1.,.5)
	shade.width=128; shade.height=128
	var material=StandardMaterial3D.new()
	material.albedo_texture=shade
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var puddle=sheet(body,"Footprint",Vector3.UP*.003,Vector2(span.x*1.54,span.z*1.231),material,0.,41.)
	puddle.rotation.x=-PI*.5

func placard(hall: Node3D,sku: String,at: Vector3,yaw: float):
	var key="arc_card_"+sku
	var body=fixed(hall,"Ticket_"+sku,key)
	body.position=at; body.rotation.y=yaw
	block(body,Vector3(0,.631,0),Vector3(.629,1.217,.294))
	target(body,key,Catalog.caption(sku),Vector3(0,.758,0),Vector3(.83,1.299,.41))
	locate(at,yaw)
	soft(Vector3(0,.057,0),Vector3(.569,.067,.384),.071,GRAPHITE,METAL)
	box(Vector3(0,.623,-.054),Vector3(.179,1.093,.072),CHAMPAGNE,METAL)
	box(Vector3(0,.623,-.013),Vector3(.112,1.093,.012),INDIGO)
	var face=Transform3D(Basis(Vector3.RIGHT,-.338),Vector3(0,1.121,0))
	pose*=face
	soft(Vector3.ZERO,Vector3(.814,.059,.521),.045,CHAMPAGNE,METAL,FACE)
	soft(Vector3(0,0,.032),Vector3(.796,.014,.501),.039,INDIGO,PAINT,FACE)
	var ticket=plaque(body,sku,face*Vector3(0,0,.043),.777,17.)
	ticket.basis=face.basis
	pose=Transform3D.IDENTITY

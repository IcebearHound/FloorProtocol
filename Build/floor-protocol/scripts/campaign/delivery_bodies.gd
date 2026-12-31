extends "res://scripts/campaign/delivery_cab.gd"
## Short-wheelbase commercial cab. The dairy keeps two insulated doors
## and an evaporator; B07 has either a locked or a rolled-up loading door.
## Never substitute a passenger compartment for a freight bay.
const Print=preload("res://scripts/campaign/forecourt_print.gd")
const GREEN=Color("29644e")
const STRIPE=Color("e5b03b")
const CHILL=Color("a7bdbe")

func refrigerator():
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
	# Cold-chain pipes sit behind the cab. Two thin fin packs, a grille
	# and a pair of roof fans distinguish it even from an elevated camera.
	soft(Vector3(0,2.117,-.388),Vector3(1.134,.082,.543),.047,CHILL,METAL)
	for side in [-1,1]:
		var hub=Vector3(.278*side,2.157,-.384)
		turn(hub,[Vector2(.202,.0),Vector2(.193,.032),Vector2(0,.032)],BLACK,CLOTH,24)
		for j in 6:
			var rot=Basis(Vector3.UP,j*PI/3.)
			box(hub+rot*Vector3(0,.037,.104),Vector3(.071,.01,.145),CHILL,METAL,rot)
		for j in range(-4,5):
			var span=sqrt(.197*.197-pow(.042*j,2))
			var bar=hub+Vector3(.042*j,.046,0)
			rod(bar-Vector3.BACK*span,bar+Vector3.BACK*span,.005,CHROME,METAL,6)
		tube([Vector3(.483*side,2.133,-.263),Vector3(.483*side,2.126,.094),
			Vector3(.483*side,1.874,.131),Vector3(.31*side,1.874,.168)],.027,CHROME,METAL)

func mail(open: bool):
	# Recesses and ribs are geometry, including the loading face visible
	# from the side alley. The roll door stays INSIDE the existing bounds.
	soft(Vector3(0,2.065,-1.),Vector3(1.711,.091,2.191),.048,IVORY,METAL)
	box(Vector3(0,.768,-1.),Vector3(1.661,.051,2.151),TYRE,CLOTH)
	# Fixed front wall, not a second loading opening. Return the side
	# panel pitch around the corner posts, under the folded roof flashing.
	box(Vector3(0,1.409,.043),Vector3(1.624,1.278,.051),IVORY,METAL)
	for i in range(-4,5):
		var x=.154*i
		var rib=[Vector3(x-.025,.793,.0685),Vector3(x-.013,.793,.082),
			Vector3(x+.013,.793,.082),Vector3(x+.025,.793,.0685)]
		for k in 3:
			var rise=Vector3.UP*1.219
			panel(rib[k],rib[k]+rise,rib[k+1]+rise,rib[k+1],Vector3.BACK,Color("c9c8b5"),METAL)
	for y in [.793,2.006]:
		box(Vector3(0,y,.076),Vector3(1.612,.035,.023),CHROME,METAL)
	for side in [-1,1]:
		box(Vector3(side*.816,1.389,-1.),Vector3(.076,1.32,2.16),IVORY,METAL)
		for y in [.822,1.896,2.013]:
			box(Vector3(side*.86,y,-1.),Vector3(.018,.031,2.13),CHROME,METAL)
		for i in 13:
			box(Vector3(side*.859,1.457,-1.956+i*.154),Vector3(.013,1.067,.026),Color("c9c8b5"),METAL)
		for z in [-2.063,.058]:
			box(Vector3(side*.846,1.409,z),Vector3(.075,1.331,.063),CHROME,METAL)
		box(Vector3(side*.869,1.037,-1.),Vector3(.019,.329,2.073),GREEN,METAL)
		box(Vector3(side*.87,1.177,-1.),Vector3(.021,.036,2.068),STRIPE,METAL)
		box(Vector3(side*.809,1.403,-2.109),Vector3(.112,1.364,.064),GREEN,METAL)
		for j in 3:
			box(Vector3(side*.803,.834+.344*j,-2.148),Vector3(.081,.188,.016),RUBY if j==0 else IVORY,GLAZE)
		rod(Vector3(side*.739,.789,-2.097),Vector3(side*.739,2.02,-2.097),.023,CHROME,METAL)
	if open:
		for k in 13:
			box(Vector3(.111*(k-6),.799,-1.),Vector3(.035,.013,2.122),Color("8a8f8a"),METAL)
		for side in [-1,1]:
			for y in [.994,1.585]:
				rod(Vector3(side*.739,y,-1.973),Vector3(side*.739,y,-.013),.026,CHROME,METAL)
		for k in 8:
			box(Vector3(0,1.99,-2.031+.119*k),Vector3(1.47,.036,.107),CHILL,METAL)
		for k in 2:
			soft(Vector3(-.317,.951+.304*k,-.348),Vector3(.731,.293,.607),.022,Color("b78753"),WOOD)
			for x in [-.549,-.137]:
				box(Vector3(x,.951+.304*k,-.657),Vector3(.048,.293,.016),STRIPE)
	else:
		for k in 13:
			box(Vector3(0,.834+.092*k,-2.091),Vector3(1.444,.086,.036),CHILL,METAL)
		box(Vector3(0,1.117,-2.114),Vector3(.306,.106,.042),BLACK,CLOTH)
		rod(Vector3(-.134,1.117,-2.145),Vector3(.134,1.117,-2.145),.016,CHROME,METAL)
	box(Vector3(0,1.983 if open else .831,-2.116),Vector3(1.467,.066,.044),STRIPE)

# Keep only references to the detachable utility parts. The rest of the
# donor (including the seats in its long bonnet shell) never enters the map.
static func running_gear() -> Dictionary:
	var source=Stock.new("bwchoogland")
	if not source.scene: return {}
	var car=source.scene.instantiate()
	var gear={"steering":car.get_node("Hull/Wheel").mesh}
	for key in Stock.WHEELS: gear[key]=car.get_node(key).mesh
	car.free()
	return gear

static func fit_wheels(root: Node3D,gear: Dictionary,layer: int):
	if gear.is_empty(): return
	var rack=MeshInstance3D.new()
	rack.name="Steering"
	rack.mesh=gear.steering
	rack.layers=layer
	rack.transform=Transform3D(Basis(Vector3.UP,PI),RACK)
	rack.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Street.detail(rack,18.)
	root.add_child(rack)
	for i in Stock.WHEELS.size():
		var wheel=MeshInstance3D.new()
		wheel.name=Stock.WHEELS[i]
		wheel.mesh=gear[Stock.WHEELS[i]]; wheel.layers=layer
		var bounds=wheel.get_aabb()
		var diameter=.528
		var fit=Vector3(.197/bounds.size.x,diameter/bounds.size.y,diameter/bounds.size.z)
		var axis=Basis(Vector3.UP,PI).scaled(fit)
		var center=Vector3(-.69 if i<2 else .69,.264,REAR if i%2==0 else FRONT)
		wheel.transform=Transform3D(axis,center-axis*bounds.get_center())
		wheel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheel.set_meta(Street.MANAGED,true)
		root.add_child(wheel)

static func fit_mail(map: Node3D):
	var station=map.get_node_or_null("Buildings/B07")
	if not station or station.has_node("PostalVan"): return
	var gear=running_gear()
	var hardware: ArrayMesh
	for i in 2:
		var truck=station.get_node_or_null("openMailTruck" if i else "mailTruck") as MeshInstance3D
		if not truck or not truck.mesh: continue
		var stock=truck.get_aabb()
		var foot=stock.get_center()
		foot.y=stock.position.y
		var carrier=Node3D.new()
		carrier.name="OpenPostalVan" if i else "PostalVan"
		# Source OBJ: +X nose, 14.9 units long. Centre on the transformed
		# feet, not its offset import pivot. Keep all collision descendants.
		var alignment=truck.basis.orthonormalized()*Basis(Vector3.UP,PI*.5)
		var extent=stock.size*truck.basis.get_scale().abs()
		var fit=Vector3(extent.z/2.093,extent.y/2.111,extent.x/4.34)
		carrier.transform=Transform3D(alignment*Basis.from_scale(fit),truck.transform*foot)
		station.add_child(carrier)
		var shell=new()
		shell.cab(); shell.mail(i==1)
		var trim=new()
		if gear.is_empty(): shell.wheels(trim)
		if not hardware:
			trim.near_cab(not gear.is_empty())
			trim.contact_patch()
			hardware=trim.bake()
		var body=Street.mount(shell,carrier,"Body",truck.layers)
		body.mesh.surface_get_material(0).set_shader_parameter("finish",GREEN)
		var detail=shell.mount_mesh(carrier,"Hardware",hardware,truck.layers)
		detail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Street.detail(detail,28.)
		fit_wheels(carrier,gear,truck.layers)
		for side in [-1,1]:
			var badge=Print.mount(carrier,Vector3(side*.882,1.518,-1.),Vector2(1.604,.47),Print.LANE,Print.MAIL,side*PI*.5)
			badge.layers=truck.layers
		Stock.registration(carrier,Print.NUMBERS[10+i],false,truck.layers)
		truck.hide()

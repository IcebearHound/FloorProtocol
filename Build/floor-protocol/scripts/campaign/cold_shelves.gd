extends "res://scripts/campaign/casting_surface.gd"
## Retain HouseA's hinge, collision, ray and lock. Everything here uses
## its closed pose, including when loading a snapshot with the door open.
const Stock=preload("res://scripts/campaign/fridge_storage.gd")
const Food=preload("res://scripts/campaign/counter_meals.gd")
const Spring=preload("res://scripts/campaign/spring_bottle.gd")
const Milk=Color("deede7")
const TEAL=Color("47716d")
const RAIL=Color("93aead")
const FOIL=Color("d4d4c9")
const SEAL=Color("45514f")
const HANDLE=Color("c6c4ab")
const CARD=preload("res://assets/fieldwork/xiaoman_prints.png")
const PLANE=Basis(Vector3.UP,-PI*.5)
const DECK=[1.008,.63,.252]

static func fit(home: Node3D,visual: Node3D,layer: int):
	var hinge=home.get_node("Gameplay/FridgeDoor")
	# Keep the imported frame and original child bodies in the physics
	# scene; do not leave a fake roast or dummy parcels in an empty fridge.
	for key in ["Refrigerator_001","Bottle_001","Box_strawberries_001",
			"Cake_001","Cake_01_001","Cake_02_001","Can_001","Chicken_001",
			"Flan_001","Ice_cream_001","Ice_cream_01_001","Meat_001",
			"Milk_001","Palette_001","Pizza_001"]:
		visual.get_node(key).hide()
	for key in ["Refrigerator_Door_001","Refrigerator_Door_01_001"]: hinge.get_node(key).hide()
	home.get_node("Gameplay/ChilledFood").hide()
	var casework=Node3D.new()
	casework.name="Icebox"; home.add_child(casework)
	casework.transform=Transform3D(PLANE,home.to_local(hinge.global_position))
	var b=load("res://scripts/campaign/cold_shelves.gd").new()
	b.liner(); b.mount(casework,"Liner",layer)
	var moving=Node3D.new()
	moving.name="PorcelainFront"; hinge.add_child(moving)
	moving.basis=PLANE
	b=load("res://scripts/campaign/cold_shelves.gd").new()
	b.doors(moving,layer); b.mount(moving,"Enamel",layer)
	var lamp=OmniLight3D.new(); lamp.name="ColdLamp"
	lamp.position=Vector3(.49,1.205,-.181)
	lamp.light_color=Color("dbefff")
	lamp.omni_range=1.24; lamp.light_energy=.58; lamp.light_specular=.28
	lamp.light_cull_mask=layer|5
	lamp.light_bake_mode=Light3D.BAKE_DISABLED; lamp.hide()
	casework.add_child(lamp)
	for i in 6:
		var place=Node3D.new(); place.name="Shelf%d"%i
		place.position=Vector3(.273+.417*(i%2),DECK[i/2],-.303)
		casework.add_child(place)
	casework.set_meta("layer",layer)

func liner():
	# Heel, return flanges and two raised caps.
	soft(Vector3(.48,-.04,-.372),Vector3(.892,.082,.62),.038,SEAL)
	for x in [.035,.926]:
		soft(Vector3(x,1.004,-.369),Vector3(.068,2.005,.683),.02,Milk,GLAZE,Basis.IDENTITY,.018)
		box(Vector3(x,.67,-.037),Vector3(.037,1.286,.024),FOIL,METAL)
	box(Vector3(.481,1.,-.672),Vector3(.866,1.988,.075),Milk,GLAZE)
	soft(Vector3(.481,1.945,-.367),Vector3(.955,.125,.687),.021,Milk,GLAZE,Basis.IDENTITY,.02)
	soft(Vector3(.481,1.324,-.354),Vector3(.858,.056,.642),.013,IVORY,GLAZE)
	soft(Vector3(.481,.106,-.357),Vector3(.837,.221,.615),.046,Color("a0c8ca"),GLAZE)
	soft(Vector3(.481,.14,-.054),Vector3(.506,.052,.029),.014,TEAL,GLAZE)
	for x in [.109,.853]:
		for i in 5:
			soft(Vector3(x,1.58+.037*i,-.63),Vector3(.057,.022,.013),.004,SEAL)
	for i in 12:
		box(Vector3(.221+.047*i,1.145,-.629),Vector3(.018,.13,.013),RAIL)
	# Fluted cold plate, thermistor, light hood.
	soft(Vector3(.484,1.269,-.263),Vector3(.404,.055,.19),.024,FOIL,METAL)
	soft(Vector3(.484,1.244,-.237),Vector3(.365,.039,.141),.019,LIGHT,GLAZE)
	for j in 13: box(Vector3(.33+j*.025,1.223,-.233),Vector3(.008,.006,.122),Milk)
	for y in DECK:
		box(Vector3(.48,y-.009,-.356),Vector3(.843,.018,.564),RAIL,GLAZE)
		soft(Vector3(.48,y-.006,-.085),Vector3(.831,.025,.033),.01,FOIL,METAL)
		for x in [.086,.874]:
			box(Vector3(x,y-.025,-.36),Vector3(.061,.027,.53),Milk)
	for x in [.055,.904]:
		for y in [1.376,1.811]:
			rod(Vector3(x,y,-.024),Vector3(x,y,-.014),.01,FOIL)
	for i in 2:
		soft(Vector3(.481,1.565+.21*i,-.357),Vector3(.81,.187,.556),.038,Color("b8d0cf"),GLAZE)
		soft(Vector3(.481,1.604+.211*i,-.074),Vector3(.33,.032,.032),.013,TEAL,GLAZE)

func doors(node: Node3D,layer: int):
	for upper in [false,true]:
		var y=1.678 if upper else .66
		var h=.651 if upper else 1.342
		casting(Vector3(.481,y,-.022),Vector3(.926,h-.029,.032),.02,PAINT,SEAL)
		casting(Vector3(.481,y,.031),Vector3(.961,h,.091),.041,GLAZE,Color("abc6b8"))
		casting(Vector3(.481,y,.057),Vector3(.951,h-.015,.054),.035,GLAZE,Color("c6d6c3"))
		casting(Vector3(.481,y,-.037),Vector3(.874,h-.078,.018),.051,GLAZE,Milk)
		var grip=1.603 if upper else .995
		var span=.161 if upper else .24
		for s in [-1,1]:
			var t=grip+s*span
			rod(Vector3(.844,t,.075),Vector3(.844,t,.14),.021,HANDLE)
			rod(Vector3(.844,t,.082),Vector3(.844,t,.098),.032,TEAL,GLAZE,20)
			rod(Vector3(.019,y+s*(h*.5-.06),-.018),Vector3(.019,y+s*(h*.5-.033),-.018),.027,SEAL)
		rod(Vector3(.844,grip-span-.014,.137),Vector3(.844,grip+span+.014,.137),.023,HANDLE,METAL,24)
		rod(Vector3(.844,grip-span+.018,.137),Vector3(.844,grip+span-.018,.137),.0245,TEAL,GLAZE,24)
	for y in [.168,.58,.974,1.496]:
		box(Vector3(.48,y,-.086),Vector3(.767,.025,.101),RAIL,GLAZE)
		for x in [.101,.859]:
			box(Vector3(x,y+.06,-.087),Vector3(.015,.129,.097),Milk)
		rod(Vector3(.092,y+.108,-.13),Vector3(.868,y+.108,-.13),.009,HANDLE)
		rod(Vector3(.092,y+.082,-.13),Vector3(.868,y+.082,-.13),.006,HANDLE)
	for i in 8: box(Vector3(.169+.019*i,1.861,.085),Vector3(.008,.051,.003),TEAL)
	# Kitchen magnets from the same printer as the little railway poster.
	pin(node,layer,Vector3(.324,1.172,.088),.113,1)
	pin(node,layer,Vector3(.516,1.124,.089),-.136,2)
	pin(node,layer,Vector3(.697,1.643,.088),-.077,0)

func pin(node: Node3D,layer: int,pos: Vector3,angle: float,column: int):
	var rot=Basis(Vector3.BACK,angle)
	box(pos,Vector3(.152,.2,.004),IVORY,PAINT,rot)
	var image=MeshInstance3D.new()
	image.name="Stamp%d"%column
	image.mesh=QuadMesh.new(); image.mesh.size=Vector2(.14,.185)
	image.transform=Transform3D(rot,pos+rot*Vector3(0,.002,.0029))
	var m=StandardMaterial3D.new()
	m.albedo_texture=CARD; m.roughness=.86
	m.uv1_scale=Vector3(.322,.485,1)
	m.uv1_offset=Vector3(float(column)/3.+.005,.506,0.)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	image.material_override=m; image.layers=layer
	image.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(image)
	turn(pos+rot*Vector3(-.008,.085,.004),[Vector2(.023,0),Vector2(.024,.011),Vector2(.019,.018),Vector2(0,.021)],[TEAL,Color("983729"),BRASS][column],GLAZE,20,FACE)

static func update(casework: Node3D,f: Dictionary,powered: bool,angle: float):
	var lamp=casework.get_node("ColdLamp")
	var lit=powered and absf(angle)>.026
	if lamp.visible!=lit: lamp.visible=lit
	if not casework.has_meta("opened") and absf(angle)<.012: return
	var stock=Stock.contents(f)
	if casework.has_meta("opened") and casework.get_meta("opened")==stock: return
	casework.set_meta("opened",stock.duplicate())
	var contents=slots(stock)
	for i in 6:
		var place=casework.get_node("Shelf%d"%i)
		var item=contents[i] if i<contents.size() else ""
		if place.get_meta("item","")==item: continue
		place.set_meta("item",item)
		if place.get_child_count():
			var prior=place.get_child(0); place.remove_child(prior); prior.queue_free()
		if item.is_empty(): continue
		var product=MeshInstance3D.new()
		product.name="Chilled_"+item
		if item=="water":
			if not Spring.sealed: Spring.cast_bottle()
			product.mesh=Spring.sealed
		elif item in Stock.Catalog.Food.CANS: product.mesh=preload("res://scripts/campaign/drink_can.gd").body(item)
		else: product.mesh=Food.portion(item,false)
		var box=product.mesh.get_aabb()
		var k=minf(1.,minf(.312/box.size.y,.359/maxf(box.size.x,box.size.z)))
		product.scale=Vector3.ONE*k
		product.position=Vector3(-box.get_center().x,-box.position.y,-box.get_center().z)*k
		product.layers=casework.get_meta("layer")
		place.add_child(product)

# A count is a stack in the bag but one object per position here. Catalogue
# order is stable across JSON round trips and identical on all clients.
static func slots(stock: Dictionary) -> Array:
	var result=[]
	for item in Stock.ITEMS:
		for i in int(stock.get(item,0)): result.append(item)
	return result

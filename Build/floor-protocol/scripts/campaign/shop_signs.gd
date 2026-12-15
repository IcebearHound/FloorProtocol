extends RefCounted
## Fit AFTER the lots have moved. All four shops face +Z in the street frame.
## Leave the original architecture, collisions and service targets in place.
const Metal=preload("res://scripts/campaign/route_objects.gd")
const ENAMEL=preload("res://assets/fieldwork/shopfronts.png")
const MARKET=preload("res://assets/fieldwork/storefronts.png")
const GLASS=preload("res://assets/fieldwork/market_glass.png")
const MENU=preload("res://assets/fieldwork/pizza_chalk.png")
const STUDIO=preload("res://assets/fieldwork/studio_shutter.png")
const HOURS=preload("res://assets/fieldwork/market_hours.png")
const TILE=.486
const EDGE=.007

static func find(map: Node3D,zone: String,key: String) -> MeshInstance3D:
	var shop=map.get_node_or_null("Buildings/"+zone)
	if not shop: return null
	for node in shop.find_children(key,"MeshInstance3D",true,false):
		if node.mesh: return node
	return null

static func surface(node: MeshInstance3D,filename: String) -> int:
	if node:
		for i in node.mesh.get_surface_count():
			var m=node.get_active_material(i)
			if m is BaseMaterial3D and m.albedo_texture and m.albedo_texture.resource_path.get_file()==filename: return i
	return -1

static func bounds(map: Node3D,node: MeshInstance3D) -> AABB:
	return map.global_transform.affine_inverse()*node.global_transform*node.get_aabb()

static func face(sheet: Texture2D,lower: bool,lamp: Light3D=null,watts: float=.36) -> StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_texture=sheet
	m.uv1_scale=Vector3(.994,TILE,1)
	m.uv1_offset=Vector3(.003,(.5 if lower else 0.)+EDGE,0.)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.47
	m.metallic=.085
	if watts>0.:
		m.emission_enabled=true
		m.emission=Color.WHITE
		m.emission_texture=sheet
		m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		light(m,lamp,watts)
	return m

static func light(m: StandardMaterial3D,lamp: Light3D,watts: float):
	m.emission_energy_multiplier=watts
	if lamp:
		# Share the shop's physical circuit, including outages and restoration.
		var follow=func(): m.emission_energy_multiplier=watts if lamp.visible else 0.
		lamp.visibility_changed.connect(follow)
		follow.call()

static func cabinet(host: Node3D,key: String,at: Vector3,size: Vector2,depth: float,m: Material):
	var rail=Metal.new()
	var edge=minf(.05,size.y*.034)
	var casing=Vector3(size.x+edge*2,depth,size.y+edge*2)
	rail.soft(Vector3(0,0,-depth*.5),casing,edge*1.45,Color("403f36"),rail.METAL,rail.FACE,edge*.45)
	rail.soft(Vector3(0,0,-edge*.4),Vector3(casing.x-edge*.6,edge,casing.z-edge*.6),edge,Color("ad966a"),rail.METAL,rail.FACE,edge*.24)
	for x in [-1,1]:
		for y in [-1,1]:
			var screw=Vector3(x*(size.x*.5-edge*.58),y*(size.y*.5-edge*.58),edge*.28)
			rail.turn(screw,[Vector2(edge*.34,0.),Vector2(edge*.32,edge*.083),Vector2(0.,edge*.16)],Color("50493d"),rail.METAL,8,rail.FACE)
	var frame=rail.mount(host,key,1,140)
	frame.position=at
	var panel=MeshInstance3D.new()
	var mesh=QuadMesh.new()
	mesh.size=size
	panel.name="Enamel"
	panel.mesh=mesh
	panel.material_override=m
	frame.add_child(panel)
	panel.position.z=edge*.18
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.visibility_range_end=140

# The opening-hours plate hangs on the right glazing rail. The other
# window stays clear: the player must see the customer there on night one.
static func hours(parent: Node3D,street: bool) -> StandardMaterial3D:
	var hours_mat=face(HOURS,false,null,.28)
	var at=Vector3(4.26,1.635,.135) if street else Vector3(-25.7,1.5,18.18)
	cabinet(parent,"ShopServiceNotice",at,Vector2(1.24,.62),.049,hours_mat)
	var support=Metal.new()
	for side in [-1,1]:
		var eye=Vector3(.459*side,.31,-.025)
		var pin=Vector3(.372*side,1.538 if street else 1.03,-.033)
		support.rod(eye,pin,.008,Metal.INK,Metal.METAL,6)
		support.rod(pin+Vector3.BACK*.042,pin+Vector3.FORWARD*.061,.022,Metal.STEEL,Metal.METAL,10)
	support.mount(parent.get_node("ShopServiceNotice"),"Twine",1,48)
	return hours_mat

static func set_hours(m: StandardMaterial3D,open: bool):
	var line=EDGE+(0. if open else .5)
	if not is_equal_approx(m.uv1_offset.y,line): m.uv1_offset.y=line

static func surface_bounds(map: Node3D,node: MeshInstance3D,index: int) -> AABB:
	var pose=map.global_transform.affine_inverse()*node.global_transform
	var v: PackedVector3Array=node.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
	var r=AABB(pose*v[0],Vector3.ZERO)
	for point in v: r=r.expand(pose*point)
	return r

static func roof_plate(host: Node3D,key: String,r: AABB,size: Vector2,advance: float,rise: float,m: Material):
	# Move the counters' signs out of the shadow of their deep awnings.
	# Two braced uprights bring the weight back to the original roof.
	var center=r.get_center()
	var rim=Vector3(center.x,center.y+rise,r.end.z+advance)
	cabinet(host,key,rim,size,.22,m)
	var feet=Metal.new()
	for side in [-1,1]:
		var edge=rim+Vector3(side*size.x*.37,-size.y*.5,-.11)
		var foot=Vector3(edge.x,r.position.y-.035,edge.z-.15)
		var back=Vector3(edge.x,foot.y,center.z)
		feet.box((foot+back)*.5,Vector3(.19,.108,foot.z-back.z+.32),Metal.INK,Metal.METAL)
		feet.rod(foot,edge+Vector3.UP*.04,.067,Metal.STEEL,Metal.METAL,8)
		feet.rod(back,edge+Vector3(0,.53,-.13),.05,Metal.STEEL,Metal.METAL,8)
	feet.mount(host,key+"Feet",1,96)

static func laundry_neon(map: Node3D,host: Node3D):
	var a=find(map,"B04","Text_002")
	var b=find(map,"B04","Text_007")
	if not a or not b: return
	var r=bounds(map,a).merge(bounds(map,b))
	var wire=Metal.new()
	# An open pane with bent glass tubing. No all-night promise in a blackout.
	var water=Color("41cbca")
	var frame=Color("f1744d")
	var ring=[]
	for i in 33:
		var turn=TAU*i/32
		ring.append(Vector3(.27*cos(turn),.27*sin(turn),0))
	wire.tube(ring,.014,water,wire.GLAZE)
	var foam=[]
	for i in 21:
		foam.append(Vector3(-.211+.0211*i,-.105+.023*sin(i*PI/5),0))
	wire.tube(foam,.013,water,wire.GLAZE)
	wire.tube([Vector3(-.05,.116,0),Vector3(-.038,.156,0),Vector3(.015,.17,0),Vector3(.046,.13,0),Vector3(0,.071,0),Vector3(0,.053,0),Vector3(-.161,-.03,0),Vector3(.161,-.03,0),Vector3(0,.053,0)],.012,frame,wire.PAINT)
	var holder=wire.mount(host,"Spin",1,48)
	holder.position=r.get_center()+Vector3(0,0,.041)
	holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 2:
		var gas=holder.get_active_material(i)
		gas.emission_enabled=true
		gas.emission=water if i==0 else frame
		light(gas,map.get_node_or_null("WashHouse/Downlight"),1.6)
	a.hide(); b.hide()

# The neighboring studio is part of the same imported wall. Its old canvas
# has no separate material slot. Cover only its bay, without a new doorway.
static func studio(map: Node3D,host: Node3D,shop: MeshInstance3D,index: int):
	var front=surface_bounds(map,shop,index)
	var wall=bounds(map,shop)
	var width=wall.end.x-front.end.x-.27
	if width<3. or width>6.:return
	var glass=face(STUDIO,false,null,0.)
	glass.uv1_scale.y=.232
	glass.uv1_offset.y=.005
	var center=front.end.x+width*.5
	var h=front.position.y
	cabinet(host,"Studio",Vector3(center,h+.60,wall.end.z+.038),Vector2(width-.08,1.16),.117,glass)
	var shutter=face(STUDIO,false,null,0.)
	shutter.roughness=.69; shutter.metallic=.22
	shutter.uv1_scale.y=.743
	shutter.uv1_offset.y=.253
	var blind=MeshInstance3D.new(); blind.name="Shutter"
	blind.mesh=QuadMesh.new()
	blind.mesh.size=Vector2(width,h)
	blind.material_override=shutter
	blind.position=Vector3(center,h*.5,front.position.z+.013)
	blind.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blind.visibility_range_end=124
	host.add_child(blind)
	var trim=Metal.new()
	trim.box(Vector3(0,-h*.5+.043,.016),Vector3(width,.086,.088),Metal.INK,Metal.METAL)
	for side in [-1,1]:
		trim.box(Vector3(side*(width*.5-.035),0,.036),Vector3(.084,h,.106),Metal.INK,Metal.METAL)
		var x=side*1.15
		trim.tube([Vector3(x-.13,-1.12,.01),Vector3(x-.13,-1.11,.082),Vector3(x+.13,-1.11,.082),Vector3(x+.13,-1.12,.01)],.015,Metal.STEEL,Metal.METAL)
	trim.mount(blind,"Guides",1,72)

static func install(map: Node3D):
	if map.has_node("Shopfronts"): return
	var host=Node3D.new(); host.name="Shopfronts"; map.add_child(host)
	preload("res://scripts/campaign/booth_album.gd").hang(map,host)
	var diner=find(map,"B03","Sing_DINER")
	var kitchen=map.get_node_or_null("BreakfastService/Downlight")
	if diner:
		var r=bounds(map,diner)
		roof_plate(host,"Diner",r,Vector2(r.size.x,2.04),2.39,.69,face(ENAMEL,false,kitchen))
		diner.hide()
	var short_sign=find(map,"B03","Sign")
	if short_sign:
		var r=bounds(map,short_sign)
		cabinet(host,"Noodles",Vector3(r.get_center().x,r.get_center().y,r.end.z+.013),Vector2(r.size.x,r.size.y),r.size.z,face(GLASS,true,kitchen,.55))
		short_sign.hide()
	var laundry=find(map,"B04","Sign_Laundry")
	var letters=find(map,"B04","Text")
	if laundry and letters:
		var r=bounds(map,laundry)
		roof_plate(host,"WashHouse",r,Vector2(r.size.x-.052,r.size.y-.09),1.39,.51,face(ENAMEL,true,map.get_node_or_null("WashHouse/Downlight")))
		laundry_neon(map,host)
		letters.hide()
	var shop=find(map,"B05","6twelve")
	var logo=surface(shop,"6twelve.jpg")
	var fascia=surface(shop,"Sign.jpg")
	if logo>=0:
		# The front logo is a single surface of the entire building. Its quad
		# stays behind the housing. Never hide or recolour that whole mesh.
		var r=surface_bounds(map,shop,logo)
		cabinet(host,"SixTwelve",Vector3(r.get_center().x,r.get_center().y,r.end.z+.182),Vector2(8.32,r.size.y+.085),.25,face(MARKET,false,null,.65))
		if fascia>=0:
			var strip=face(GLASS,false,null,.44)
			strip.uv1_scale.x=3.1
			shop.set_surface_override_material(fascia,strip)
	var pizzeria=find(map,"B06","building_01_001")
	var title=surface(pizzeria,"Pizzeria_Scene_sign.png")
	if title>=0:
		studio(map,host,pizzeria,title)
		var m=face(MARKET,true,map.get_node_or_null("BakeHouse/Downlight"),.5)
		pizzeria.set_surface_override_material(title,m)
		# Both lightboxes project over the pavement by the same amount.
		# Recessing the red half lets the studio cast a stripe across the name.
		var front=surface_bounds(map,pizzeria,title)
		var edge=bounds(map,pizzeria).end.z+.038
		var depth=edge-front.end.z
		if depth>.18 and depth<1.3:
			cabinet(host,"Oven",Vector3(front.get_center().x,front.get_center().y,edge),Vector2(front.size.x-.067,front.size.y-.072),depth+.02,m)
	var board=find(map,"B06","Cube_033")
	var chalk=surface(board,"Pizzeria_Scene_Menu.png")
	if chalk>=0:
		# Original counter menu repeats its UVs almost three times. Fit one
		# continuous handwritten line to this sloping face and keep its lip.
		var m=face(MENU,false,null,0.)
		m.roughness=.95; m.metallic=0.
		m.emission_enabled=true; m.emission=Color("ffedcd"); m.emission_texture=MENU
		m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		light(m,map.get_node_or_null("BakeHouse/Downlight"),.41)
		var uv: PackedVector2Array=board.mesh.surface_get_arrays(chalk)[Mesh.ARRAY_TEX_UV]
		var span=Rect2(uv[0],Vector2.ZERO)
		for coord in uv:span=span.expand(coord)
		m.uv1_scale.x=.99/span.size.x
		m.uv1_offset.x=.005-span.position.x*m.uv1_scale.x
		board.set_surface_override_material(chalk,m)
		map.set_meta("pizza_menu",m)

static func menu(map: Node3D,invitation: bool):
	if not map or not map.has_meta("pizza_menu"): return
	var chalk: StandardMaterial3D=map.get_meta("pizza_menu")
	var line=EDGE+(.5 if invitation else 0.)
	if not is_equal_approx(chalk.uv1_offset.y,line): chalk.uv1_offset.y=line

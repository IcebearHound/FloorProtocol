extends "res://scripts/campaign/residential_mesh.gd"
## B02, in the imported lot's metre space. Keep the original fascia, square
## lightbox and pump canopy: the station wraps those three draws in place.
const ENAMEL=preload("res://assets/night_round/petrol_enamel.png")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const TYPE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const NUMBER=preload("res://assets/fonts/Oswald-Variable.ttf")
const FACE=Basis(Vector3.RIGHT,PI*.5)
const PLATE=Color("263b38")
const EDGE=Color("ada280")
const OCHRE=Color("d79442")
const SHADE=Color("172b2b")
const SIGN=Vector3(-4.00145,4.6067,-6.2131)
const CANOPY=Vector3(-2.49718,7.06181,11.28337)
var letters=SurfaceTool.new()

static func stock(lot: Node3D,key: String,slot: int,atlas: String,at: Vector3) -> MeshInstance3D:
	var item=lot.get_node_or_null(key) as MeshInstance3D
	if not item or not item.visible or item.material_override or not item.mesh or item.mesh.get_surface_count()<=slot: return null
	if item.position.distance_to(at)>.005: return null
	var face=item.get_active_material(slot) as BaseMaterial3D
	if not face or not face.albedo_texture or face.albedo_texture.resource_path!="res://huaiyin_v6/assets/gas/"+atlas: return null
	return item

# The front and returns have V downwards, U centred on .5. Retain those UVs;
# put the small break between scans directly under a folded panel seam.
static func sheet(repeats: float) -> StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_texture=ENAMEL
	m.uv1_scale.x=repeats
	m.uv1_offset.x=-.5*repeats
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.56
	m.metallic=.12
	return m

static func install(map: Node3D):
	var lot=map.get_node_or_null("Buildings/B02")
	if not lot: return
	# 6twelve_Sign is the separate tall price pylon, NOT the fascia.
	var pylon=lot.get_node_or_null("6twelve_Sign") as MeshInstance3D
	if pylon: Street.landmark(pylon)
	var shop=stock(lot,"6twelve",1,"Sign.jpg",Vector3(-4.66131,1.84641,-12.47252))
	var badge=stock(lot,"6twelve_Logo",0,"6twelve.jpg",Vector3(-3.29071,4.62789,-6.21262))
	if shop and badge and not lot.has_node("OilDrop"):
		var group=new()
		group.letters.begin(Mesh.PRIMITIVE_TRIANGLES)
		group.cashier()
		Street.landmark(shop)
		Street.landmark(badge)
		var eaves=Street.mount(group,lot,"OilDrop",shop.layers)
		eaves.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var porcelain=StandardMaterial3D.new()
		porcelain.albedo_color=Color("f4ead0"); porcelain.roughness=.47
		porcelain.emission_enabled=true; porcelain.emission=Color("ffe6b3")
		porcelain.emission_energy_multiplier=.14
		group.letters.set_material(porcelain)
		group.letters.commit(eaves.mesh)
		shop.set_surface_override_material(1,sheet(4./.840478))
		var housing=StandardMaterial3D.new()
		housing.albedo_color=PLATE; housing.roughness=.43; housing.metallic=.22
		badge.set_surface_override_material(0,housing)
	var island=stock(lot,"The_ceiling",1,"Sign.jpg",CANOPY)
	if island and not lot.has_node("PumpEaves"):
		var edge=new()
		edge.island_rim()
		Street.landmark(island)
		var rim=Street.mount(edge,lot,"PumpEaves",island.layers)
		rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		island.set_surface_override_material(1,sheet(6./.52497))

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(finish)
	m.metallic=.19
	m.roughness=.49
	if finish==GLAZE:
		m.metallic=0.
		m.emission_enabled=true
		m.emission=Color("ffeabe")
		m.emission_energy_multiplier=.84
	return m

func glyph(at: Vector3,copy: String,font: Font,height: float,depth: float):
	var die=TextMesh.new()
	die.font=font; die.font_size=64
	die.curve_step=4.; die.pixel_size=height/64.
	die.depth=depth; die.text=copy
	letters.append_from(die,0,pose*Transform3D(Basis.IDENTITY,at-die.get_aabb().get_center()))

func cashier():
	pose=Transform3D(Basis.IDENTITY,SIGN)
	hem(13.614,.586,13.614/4.)
	# Split the station name around the existing projecting logo housing.
	var font=FontVariation.new()
	font.base_font=TYPE; font.variation_embolden=.38
	for i in 3:
		glyph(Vector3(-4.28+1.72*i,.028,.039),"槐荫里"[i],font,.80,.084)
		glyph(Vector3(2.26+1.72*i,.028,.039),"加油站"[i],font,.80,.084)
	# Stamped asset number on a smaller riveted oxide-red plate. No new
	# luminous yellow marker in the sight line from the window to bay 03.
	var tag=Vector3(-5.75,.016,.018)
	soft(tag,Vector3(1.44,.052,.701),.061,EDGE,PAINT,FACE)
	soft(tag+Vector3.BACK*.027,Vector3(1.384,.014,.646),.044,Color("884532"),PAINT,FACE)
	glyph(tag+Vector3.BACK*.041,"B02",NUMBER,.615,.018)
	for x in [-.62,.62]:
		for y in [-.239,.239]:
			var pin=tag+Vector3(x,y,.032)
			rod(pin,pin+Vector3.BACK*.018,.022,EDGE,PAINT,6)
	# One dead bank and a darkened end on the old service tube.
	for x in [-4.68,-1.83,1.68,4.07]:
		batten(Vector3(x,-.586,-.238),x!=-1.83)
	for side in [-1,1]:
		pose=Transform3D(Basis(Vector3.UP,side*PI*.5),SIGN+Vector3(6.807*side,0,-2.995))
		hem(5.99,.586,13.614/4.)
		wing(side)
		pose=pose*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.83),Vector3(-side*1.80,.021,0))
		crest()
	pose=Transform3D(Basis.IDENTITY,Vector3(-3.29071,4.62789,-6.06941))
	crest()

# Thin folded zinc at the top; a single honey-coloured rolled drip bead
# wraps from the front onto the returns. No light or transparent pass.
func hem(width: float,half: float,pitch: float):
	box(Vector3(0,half-.018,.029),Vector3(width+.06,.073,.091),PLATE)
	box(Vector3(0,half+.015,.067),Vector3(width+.124,.021,.034),EDGE)
	box(Vector3(0,.061-half,.013),Vector3(width+.021,.114,.047),SHADE)
	box(Vector3(0,.077-half,.036),Vector3(width+.067,.059,.018),OCHRE)
	box(Vector3(0,.003-half,.034),Vector3(width+.066,.035,.081),Color("697569"))
	var end=floori((width*.5-.05)/pitch)
	for i in range(-end,end+1):
		box(Vector3(i*pitch,.035,.006),Vector3(.029,half*2.-.16,.022),PLATE)

func island_rim():
	var span=Vector2(21.6749,16.72745)
	for i in 4:
		var rot=Basis(Vector3.UP,i*PI*.5)
		pose=Transform3D(rot,CANOPY+rot.z*(span[1-i%2]*.5))
		hem(span[i%2],.53,span.x/6.)

func wing(side: float):
	# Enamel feather bars on the two short returns.
	for i in 3:
		var height=.56-.113*i
		box(Vector3(side*(1.97-.262*i),.016,.017),Vector3(.159,height,.042),OCHRE if i==0 else IVORY,PAINT,Basis(Vector3.BACK,-.41*side))

func batten(at: Vector3,live: bool):
	box(at+Vector3.DOWN*.032,Vector3(1.442,.079,.19),PLATE)
	box(at+Vector3.DOWN*.066,Vector3(1.41,.026,.149),EDGE)
	var tube=at+Vector3.DOWN*.114
	for side in [-1,1]:
		box(tube+Vector3(.626*side,.021,0),Vector3(.088,.134,.113),Color("a2987d"))
		rod(tube+Vector3(.519*side,0,0),tube+Vector3(.586*side,0,0),.037,SHADE,PAINT,8)
	rod(tube-Vector3.RIGHT*.524,tube+Vector3.RIGHT*.524,.033,IVORY if live else Color("64716b"),GLAZE if live else PAINT,8)

# The amber petrol drop and paired pale leaves are pressed into the centre
# of the round boss. Convex outlines are given clockwise from the street.
func inset(points: Array,c: Color):
	use(PAINT)
	var first=count
	for v in points: point(Vector3(v.x,v.y,.052),Vector3.BACK,c)
	cap(first,points.size(),true)
	for i in points.size():
		var a=Vector3(points[i].x,points[i].y,.036)
		var v=points[(i+1)%points.size()]
		var b=Vector3(v.x,v.y,.036)
		var n=Vector3.BACK.cross(b-a).normalized()
		var j=count
		point(a+Vector3.BACK*.016,n,c); point(a,n,c)
		point(b,n,c); point(b+Vector3.BACK*.016,n,c)
		tri(j,j+1,j+2); tri(j,j+2,j+3)

func crest():
	turn(Vector3.ZERO,[Vector2(.508,-.008),Vector2(.508,.026),Vector2(.487,.048),Vector2(.436,.048),Vector2(.422,.036)],IVORY,PAINT,32,FACE)
	turn(Vector3.ZERO,[Vector2(.422,.036),Vector2(0,.036)],SHADE,PAINT,32,FACE)
	inset([Vector2(0,.357),Vector2(.143,.112),Vector2(.158,.052),Vector2(.144,-.008),Vector2(.103,-.066),Vector2(.05,-.097),Vector2(0,-.105),Vector2(-.05,-.097),Vector2(-.103,-.066),Vector2(-.144,-.008),Vector2(-.158,.052),Vector2(-.143,.112)],OCHRE)
	for side in [-1,1]:
		var leaf=[]
		for p in [Vector2(.354,.05),Vector2(.311,-.106),Vector2(.247,-.204),Vector2(.139,-.273),Vector2(.015,-.296),Vector2(.078,-.172),Vector2(.212,-.047)]:
			leaf.append(Vector2(side*p.x,p.y))
		if side<0: leaf.reverse()
		inset(leaf,IVORY)

extends "res://scripts/campaign/casting_surface.gd"
## B05 kept the shop mesh, the collision and the register. At arm's length
## the old impulse stand was a blank cube with four blurry shelf photos.
## Lay the real break-room drinks and the loaves on the original counter.
const CARTON=preload("res://assets/fieldwork/carton.png")
const TOP=preload("res://assets/fieldwork/till_formica.png")
const TINS=preload("res://assets/fieldwork/xiaoman_soda.png")
const SHOP=preload("res://assets/fieldwork/storefronts.png")
const Bottle=preload("res://scripts/campaign/spring_bottle.gd")
const GREEN=Color("1f5848")
const CLAY=Color("b72e22")
const DARK=Color("162629")
const SEAL=Color("ebc780")
enum { MAT=12, SLEEVE, SUN, MOON, PRINT }
const DECK=Vector3(4.295,1.888,-77.972)
var red=[]
var green=[]
var rolls=[]
var water=[]

# Generator light on the back wall is a broad bounce, not a point
# reflected through the solid worktop into every cooler shelf.
static func generator(parent: Node3D,c) -> OmniLight3D:
	var lamp=OmniLight3D.new()
	lamp.name="EmergencyWash"
	parent.add_child(lamp)
	lamp.position=preload("res://scripts/campaign/campaign_space.gd").point(c,"B05",Vector3(4.2,2.65,-76))
	lamp.light_color=Color("ffd6a0")
	lamp.light_energy=2.4
	lamp.light_specular=.035
	lamp.omni_range=7
	lamp.hide()
	return lamp

static func install(map: Node3D,host: Node3D):
	var shop=map.get_node("Buildings/B05")
	for name in ["Candys","Candys_01","Candys_02"]:
		var paper=shop.get_node_or_null(name)
		if is_instance_valid(paper): paper.hide()
	var s=new()
	s.locate(DECK)
	s.box(Vector3(0,-.0025,0),Vector3(7.755,.005,1.121),Color.WHITE,MAT)
	s.box(Vector3(0,-.036,.562),Vector3(7.762,.065,.011),DARK)
	s.box(Vector3(0,-.011,.57),Vector3(7.762,.006,.004),SEAL,METAL)
	s.soda_stand()
	s.breakfast()
	s.cold_rack()
	s.assemble(host)

func locate(at: Vector3):
	pose=Transform3D(Basis(Vector3.UP,PI*.5),at)

func surface(finish: int) -> StandardMaterial3D:
	if finish<MAT: return super.surface(finish)
	var m=StandardMaterial3D.new()
	m.roughness=.42
	m.metallic_specular=.24
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_texture=[TOP,CARTON,TINS,TINS,SHOP][finish-MAT]
	if finish in [MAT,SLEEVE]:
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*(1.65 if finish==MAT else 2.62)
		m.roughness=.38 if finish==MAT else .84
	elif finish==PRINT: m.texture_repeat=false
	else: m.metallic=.15
	return m

func sticker(at: Vector3,w: float,h: float,finish: int,rot=Basis.IDENTITY):
	use(finish)
	var k=count
	var normal=rot.z
	var v=.503 if finish==MOON else .003
	for pair in [Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(1,1)]:
		tool.set_uv(Vector2(pair.x,v+pair.y*.492))
		point(at+rot*Vector3((pair.x-.5)*w,(.5-pair.y)*h,0),normal,Color.WHITE)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func display_can(daylight: bool) -> ArrayMesh:
	# Indexed side seam on the far side, a rolled double lip and a dark
	# slot below the pull tab; one set of geometry for every can of a flavour.
	var can=new()
	var body=.038
	var ink=CLAY if daylight else GREEN
	can.turn(Vector3.ZERO,[Vector2(.03,0),Vector2(.035,.003),Vector2(body,.009),Vector2(body,.018)],ink,GLAZE,16)
	can.turn(Vector3.ZERO,[Vector2(body,.13),Vector2(.037,.136),Vector2(.032,.143),Vector2(.032,.147),Vector2(.029,.149),Vector2(.028,.145),Vector2(0,.145)],Color("dadcce"),METAL,16)
	can.box(Vector3(0,.145,.008),Vector3(.014,.002,.017),DARK)
	can.box(Vector3(0,.147,-.003),Vector3(.011,.002,.018),Color("aaa586"),METAL,Basis(Vector3.UP,.08))
	can.use(SUN if daylight else MOON)
	var k=can.count
	for i in 17:
		var u=i/16.
		var a=TAU*(u-.5)
		var d=Vector3(sin(a),0,cos(a))
		for j in 2:
			can.tool.set_uv(Vector2(u,(.493 if j==0 else .008)+(0. if daylight else .5)))
			can.point(body*d+Vector3.UP*(.018+j*.112),d,Color.WHITE)
		if i>0:
			can.tri(k,k+1,k+3); can.tri(k,k+3,k+2); k+=2
	return can.bake()

func bottle(at: Vector3,sun: bool,i: int,angle=0.):
	var stock=red if sun else green
	var yaw=angle+.63*sin(i*12.791)+.083*cos(i)
	stock.append(pose*Transform3D(Basis(Vector3.UP,yaw),at))

func batch(parent: Node3D,key: String,source: Mesh,items: Array,extent: float):
	var draw=MultiMeshInstance3D.new()
	draw.name=key
	draw.multimesh=MultiMesh.new()
	draw.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	draw.multimesh.mesh=source
	draw.multimesh.instance_count=items.size()
	for i in items.size():
		draw.multimesh.set_instance_transform(i,items[i])
	draw.visibility_range_end=extent
	draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(draw)

func assemble(host: Node3D):
	var base=mount(host,"Groceries",1,30.)
	batch(base,"Sun",display_can(true),red,23.)
	batch(base,"Moon",display_can(false),green,23.)
	var bread=preload("res://scripts/campaign/porcelain_kitchen.gd").new().cook("bread")
	batch(base,"Bread",bread,rolls,16.)
	if not Bottle.sealed: Bottle.cast_bottle()
	batch(base,"Spring",Bottle.sealed,water,17.)

func soda_stand():
	locate(Vector3(4.621,DECK.y,-79.01))
	# Two broken cartons on the side facing the player. No sign or
	# foreground bottle in front of the till, clerk, or exchange slot.
	for n in 2:
		var x=-.247+n*.492
		var origin=Vector3(x,0,0)
		box(origin+Vector3(0,.005,0),Vector3(.475,.01,.425),Color.WHITE,SLEEVE)
		for side in [-1,1]:
			box(origin+Vector3(side*.232,.07,0),Vector3(.009,.14,.425),Color.WHITE,SLEEVE)
			box(origin+Vector3(side*.232,.142,-.11),Vector3(.009,.045,.205),Color.WHITE,SLEEVE,Basis(Vector3.RIGHT,.2))
		for outside in [-1,1]:
			var edge=origin+Vector3(0,.045,outside*.207)
			box(edge,Vector3(.474,.09,.012),Color.WHITE,SLEEVE)
			sticker(edge+Vector3(0,.002,outside*.0068),.33,.069,SUN if n==0 else MOON,Basis(Vector3.UP,PI if outside<0 else 0.))
		for i in 5:
			for j in 4:
				if i==0 and n==1 or i==2 and j==1 or n==0 and j>1 and i>2: continue
				bottle(origin+Vector3(-.177+i*.089,.01,-.145+j*.095),n==0,18*n+5*j+i)
	# This laminated end cap sits against the back of the register moulding.
	box(Vector3(0,.159,-.204),Vector3(.958,.305,.013),DARK)
	sticker(Vector3(0,.245,.0)-Vector3(0,0,.1962),.566,.124,PRINT)
	for x in [-.423,.423]:
		for i in 5:
			box(Vector3(x+i*.006,.214+i*.017,-.194),Vector3(.066,.004,.003),SEAL)

func breakfast():
	locate(Vector3(4.5,DECK.y,-76.676))
	# Slatted tray with thin waxed paper, two uneven rows of small loaves.
	soft(Vector3(0,.018,0),Vector3(.678,.036,.552),.028,Color("c19869"),WOOD)
	box(Vector3(0,.039,0),Vector3(.635,.006,.507),Color("fff1d4"))
	for side in [-1,1]:
		box(Vector3(.33*side,.058,0),Vector3(.017,.093,.532),Color("a1744e"),WOOD)
		for j in 2:
			box(Vector3(0,.043+.036*j,.266*side),Vector3(.66,.024,.016),Color("d8a76c"),WOOD)
		for x in [-.298,-.148,.148,.298]:
			box(Vector3(x,.06,.268*side),Vector3(.019,.094,.016),SEAL,WOOD)
	for i in 4:
		for j in 2:
			if i==3 and j==0: continue
			var rot=Basis(Vector3.UP,1.5+.12*cos(i-j))
			rolls.append(pose*Transform3D(rot.scaled(Vector3.ONE*1.12),Vector3(-.229+i*.147,.0812,-.119+.238*j+.006*cos(i))))
	box(Vector3(-.018,.067,.28),Vector3(.244,.077,.013),GREEN)
	sticker(Vector3(-.018,.067,.287),.235,.06,PRINT)

func cold_rack():
	locate(Vector3(4.855,.78,-77.825))
	# A thin sliding-door cooler face in the old sloping shelf recess.
	# Backing blocks the old low-resolution printed inventory even through
	# empty slots. Do not add a new collider to the shop walk.
	box(Vector3(0,.485,.001),Vector3(4.047,.99,.018),DARK)
	for corner in [-1,1]:
		box(Vector3(2.034*corner,.494,.054),Vector3(.024,1.,.14),Color.WHITE,ZINC)
	for k in 5:
		var y=.016+k*.233
		box(Vector3(0,y,.045),Vector3(4.066,.012,.123),Color("374543"),METAL)
		box(Vector3(0,y-.009,.114),Vector3(4.078,.041,.019),Color("204942"))
		box(Vector3(0,y+.011,.115),Vector3(4.075,.005,.021),SEAL,METAL)
		if k==4: break
		for i in 9:
			var x=(i-4)*.447
			var hue=Color("f3e2bd") if (k+i)%5 else Color("f5be68")
			box(Vector3(x,y-.009,.125),Vector3(.131,.029,.002),hue)
			box(Vector3(x-.05,y-.009,.1265),Vector3(.021,.027,.002),CLAY)
			for j in 3: box(Vector3(x+.029+j*.0062,y-.008,.127),Vector3(.0031,.014,.0016),DARK)
			if ((i*17+3*k)%11)==3: continue
			for j in 4:
				if (j+3*i+2*k)%9==5: continue
				var at=Vector3(x-.145+j*.096,y+.007,.063)
				if k==1 and i%3==1:
					water.append(pose*Transform3D(Basis(Vector3.UP,cos(i+1.7*j)*.42),at+Vector3.UP*.1))
				else:
					bottle(at,(i+2*k)%5<3,j+9*i+53*k)
	for i in range(-3,4):
		box(Vector3(i*.67,.492,.13),Vector3(.018,.98,.016),Color("6c7b79"),METAL)
	for i in 7:
		for j in 4:
			var x=(i-3)*.56
			box(Vector3(x,-.054+j*.011,.091),Vector3(.51,.005,.008),INK)

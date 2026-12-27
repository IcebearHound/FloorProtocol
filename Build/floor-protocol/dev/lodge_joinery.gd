extends "res://scripts/campaign/casting_surface.gd"
## Shop drawings in metres. +Z is the public face, Y=0 the courtyard slab.
## All of this is authoring code: the game loads indexed surfaces, not a
## script, texture generator or object per tile / iron / flower.
enum { LIME=20, BRICK, MILL, SEAM, TILE, CLAY, PANE, OPAL, LEAF, FIBRE, RUBBED, CONTACT }
const CREAM=Color("ffedc9")
const OIL=Color("473930")
const ELM=Color("ca854a")
const HONEY=Color("edad63")
const SLATE=Color("364245")
const SPRUCE=Color("276054")
const JADEITE=Color("509178")
const COPING=Color("d1bda0")
const SUN=Color("f6bb5b")
const PORCH=1.78
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const STONE=preload("res://assets/fieldwork/rain_limewash.png")
const BOARDS=preload("res://assets/fieldwork/ash.png")
const PATINA=preload("res://assets/fieldwork/old_zinc.png")
const RED_BRICK=preload("res://huaiyin_v6/assets/house/BrickSmallBrown.jpg")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const SERIF=preload("res://assets/fonts/NotoSerifSC-Variable.ttf")
const Lodges=preload("res://scripts/campaign/park_lodges.gd")

var house: Node3D
var walls: StaticBody3D
var glass=[]
var bulbs=[]
var contacts=[]
var materials={}
var rng=RandomNumberGenerator.new()

func surface(finish: int) -> StandardMaterial3D:
	if materials.has(finish): return materials[finish]
	var m=super.surface(finish if finish<LIME else PAINT)
	m.resource_name="Lodge "+str(finish)
	materials[finish]=m
	match finish:
		LIME:
			grain(m,STONE,Vector3.ONE*.74,Color(1.18,1.19,1.22),.89)
			Surfaces.relief(m,Surfaces.PLASTER,.22)
		BRICK:
			grain(m,RED_BRICK,Vector3(.76,.80,.76),Color(1.12,1.12,1.16),.89)
		MILL:
			grain(m,BOARDS,Vector3(.43,1.27,.46),Color(1.64,1.67,1.74),.64)
			Surfaces.relief(m,Surfaces.OAK,.11)
		SEAM:
			grain(m,PATINA,Vector3.ONE*1.38,Color(1.05,1.07,1.1),.42)
			m.metallic=.32
		TILE:
			grain(m,STONE,Vector3.ONE*1.6,Color(1.17,1.18,1.2),.67)
			Surfaces.relief(m,Surfaces.PLASTER,.27)
		CLAY:
			grain(m,STONE,Vector3.ONE*2.92,Color(1.21,1.20,1.15),.78)
		PANE:
			m.resource_name="Horticultural glass"
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.albedo_color=Color(.68,.86,.9,.16)
			m.roughness=.21
			m.metallic_specular=.62
		OPAL:
			m.resource_name="Opal pendant"
			m.emission_enabled=true
			m.emission=Color("ffd28e")
			m.emission_energy_multiplier=.16
		LEAF:
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			m.roughness=.73
			m.metallic_specular=.24
		FIBRE:
			grain(m,LINEN,Vector3.ONE*1.8,Color(1.94,2.08,2.32),.93)
		RUBBED:
			m.roughness=.36
			m.metallic=.14
		CONTACT:
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			m.render_priority=-1 # On solids, before the window glass.
	return m

func grain(m: StandardMaterial3D,source: Texture2D,repeat: Vector3,tone: Color,rough: float):
	m.albedo_texture=source
	m.albedo_color=tone
	m.uv1_triplanar=true
	m.uv1_scale=repeat
	m.roughness=rough
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func start(parent: Node3D,title: String,origin: Vector3):
	rng.seed=71958
	house=Node3D.new(); house.name=title
	house.transform=Transform3D(Basis(UP,PI*.5),origin)
	parent.add_child(house)
	walls=StaticBody3D.new(); walls.name="Joinery"
	walls.collision_mask=0
	house.add_child(walls)

func flush(title: String,distance: float=140.,shadow: bool=true) -> MeshInstance3D:
	var node=mount(house,title,1,distance)
	node.visibility_range_end_margin=2.
	if not shadow: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sections.clear(); offsets.clear()
	tool=null; count=0; pose=Transform3D.IDENTITY
	return node

func finish():
	# Fixed props only. Short range, one batch per house; keep the table
	# underneath visible through the soft edge even without sun shadows.
	for stamp in contacts:
		pose=stamp[0]
		use(CONTACT)
		var first=count
		for i in 2:
			var r=1. if i==0 else .51
			for j in 14:
				var a=j*TAU/14.
				point(Vector3(cos(a)*stamp[1],0,sin(a)*stamp[2])*r,UP,Color(.041,.028,.012,.45 if i else 0.))
		cap(first+14,14,true)
		join(first,14)
	if not contacts.is_empty(): flush("Contact",17.,false)
	for panel in glass:
		pose=panel[0]
		var w=panel[1]*.5
		var h=panel[2]*.5
		if panel.size()==4:
			use(PANE)
			var k=count
			for p in [Vector3(-w,-h,0),UP*h,Vector3(w,-h,0)]: point(p,Z,Color.WHITE)
			tri(k,k+1,k+2)
		else:
			quad(Vector3(-w,-h,0),Vector3(-w,h,0),Vector3(w,h,0),Vector3(w,-h,0),Color.WHITE,PANE)
	flush("Glazing",80.,false)
	for bulb in bulbs:
		pose=bulb
		turn(Vector3.ZERO,[Vector2(0,-.164),Vector2(.064,-.15),Vector2(.087,-.108),Vector2(.09,.008),Vector2(.066,.039),Vector2(0,.04)],CREAM,OPAL,16)
	flush("Opal",65.,false)

func contact(at: Vector3,rx: float,rz: float):
	contacts.append([pose*Transform3D(Basis.IDENTITY,at+UP*.002),rx,rz])

func block(at: Vector3,size: Vector3,axis:=Basis.IDENTITY):
	var collider=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=size
	collider.shape=shape
	collider.transform=pose*Transform3D(axis,at)
	walls.add_child(collider,true)

func mark(key: String,at: Vector3,yaw:=0.):
	var pin=Marker3D.new()
	pin.name=key
	pin.transform=Transform3D(Basis(UP,yaw),at)
	house.add_child(pin)

func letters(key: String,at: Vector3,caption: String,height: float,dye: Color=CREAM,book:=false) -> Label3D:
	var text=Label3D.new()
	text.name=key
	if book:
		var cut=FontVariation.new()
		cut.base_font=SERIF
		cut.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):700}
		text.font=cut
	else: text.font=FONT
	text.font_size=96 if book else 56
	text.pixel_size=height/text.font_size
	text.text=caption
	text.modulate=dye
	text.outline_size=0; text.double_sided=false
	text.transform=pose*Transform3D(Basis.IDENTITY,at)
	text.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	text.visibility_range_end=65 if height>.2 else 14
	text.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	house.add_child(text)
	return text

# Thin, printed shapes. Face the visitor (+Z); rotate the drawing plane
# rather than extruding hundreds of little cylinders as ink / inlay.
func oval(at: Vector3,w: float,h: float,dye: Color,tilt:=0.,steps:=12):
	use(PAINT)
	var k=count
	var axis=Basis(Z,tilt)
	for j in steps:
		var a=-TAU*j/steps
		point(at+axis*Vector3(w*cos(a),h*sin(a),0),Z,dye)
	for j in range(1,steps-1): tri(k,k+j,k+j+1)

func print_paw(at: Vector3,span: float,dye: Color,plane: Basis):
	var saved=pose
	pose=pose*Transform3D(plane,at)
	oval(Vector3.ZERO,span*.307,span*.246,dye,0.,16)
	for s in [-1.,1.]:
		oval(span*Vector3(.218*s,-.113,0),span*.147,span*.169,dye)
		oval(span*Vector3(.37*s,.231,0),span*.111,span*.153,dye,-.51*s)
		oval(span*Vector3(.137*s,.448,0),span*.116,span*.178,dye,-.19*s)
	pose=saved

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,dye: Color,finish: int):
	use(finish)
	var start=count
	var normal=(c-a).cross(b-a).normalized()
	for p in [a,b,c,d]: point(p,normal,dye)
	tri(start,start+1,start+2)
	tri(start,start+2,start+3)

# Beam whose wide face lies in the plane of the facade.
func brace(a: Vector3,b: Vector3,width: float,depth: float,dye: Color,finish: int=MILL):
	var along=(b-a).normalized()
	box((a+b)*.5,Vector3(a.distance_to(b),width,depth),dye,finish,Basis(along,Z.cross(along),Z))

func pane(at: Vector3,w: float,h: float):
	glass.append([pose*Transform3D(Basis.IDENTITY,at),w,h])

func sash(x: float,bottom: float,w: float,h: float,z: float,lights: int,dye: Color,transom:=.34):
	pane(Vector3(x,bottom+h*.5,z),w-.025,h-.025)
	for side in [-1,1]:
		box(Vector3(x+(w-.062)*.5*side,bottom+h*.5,z),Vector3(.062,h,.097),dye,MILL)
	for l in [bottom+.031,bottom+h-.031]:
		box(Vector3(x,l,z),Vector3(w-.124,.062,.106),dye,MILL)
	for i in range(1,lights):
		box(Vector3(x+w*(float(i)/lights-.5),bottom+h*.5,z),Vector3(.032,h-.124,.06),dye,MILL)
	if transom>0.:
		box(Vector3(x,bottom+h-transom,z),Vector3(w-.124,.043,.071),dye,MILL)

func window_wall(width: float,high: float,sill: float,w: float,h: float,dye: Color,trim: Color,lights: int=4):
	# A true cut-out, deep sill, lintel and paired casements. Local outside is +Z.
	var cheek=(width-w)*.5
	box(Vector3(0,.187,0),Vector3(width,.374,.195),Color.WHITE,BRICK)
	box(Vector3(0,.387,0),Vector3(width,.048,.218),COPING,LIME)
	box(Vector3(0,(sill+.402)*.5,0),Vector3(width,sill-.402,.164),dye,LIME)
	var top=sill+h
	box(Vector3(0,(top+high)*.5,0),Vector3(width,high-top,.164),dye,LIME)
	for side in [-1.,1.]:
		box(Vector3((w+cheek)*.5*side,sill+h*.5,0),Vector3(cheek,h,.164),dye,LIME)
		box(Vector3((width*.5-.066)*side,high*.5,0),Vector3(.13,high,.214),trim,MILL)
		box(Vector3((w*.5+.034)*side,sill+h*.5,.088),Vector3(.072,h+.1,.066),trim,MILL)
	sash(0,sill,w,h,.018,lights,CREAM)
	box(Vector3(0,sill-.023,.034),Vector3(w+.26,.058,.296),COPING,LIME)
	box(Vector3(0,top+.04,.076),Vector3(w+.205,.085,.095),trim,MILL)
	block(Vector3(0,high*.5,0),Vector3(width,high,.19))

func planks(low: float,high: float,left: float,right: float,z: float,dye: Color):
	var n=ceili((right-left)/.137)
	var pitch=(right-left)/n
	box(Vector3((left+right)*.5,(low+high)*.5,z-.027),Vector3(right-left,high-low,.036),dye.darkened(.47),MILL)
	for i in n:
		box(Vector3(left+pitch*(i+.5),(low+high)*.5,z),Vector3(pitch-.006,high-low,.026),dye.darkened(rng.randf_range(0.,.083)),MILL)

func floorboards(left: float,right: float,rear: float,front: float,dye: Color):
	var courses=ceili((front-rear)/.178)
	var pitch=(front-rear)/courses
	box(Vector3((left+right)*.5,.005,(rear+front)*.5),Vector3(right-left-.002,.015,front-rear-.002),dye.darkened(.27),MILL)
	for i in courses:
		box(Vector3((left+right)*.5,.006,rear+(i+.5)*pitch),Vector3(right-left,.023,pitch-.0035),dye.darkened(rng.randf_range(.03,.19)),MILL)
	box(Vector3((left+right)*.5,.013,front),Vector3(right-left,.017,.035),COPING,SEAM)

# Level apron with staggered quarry tiles in a soldier course. Only the
# wearing faces are split; the bed and perimeter have one shared body.
func apron(left: float,right: float,z: float,front: float,field: Color,edge: Color,border:=true):
	var wide=right-left
	box(Vector3((left+right)*.5,.0005,(front+z)*.5),Vector3(wide,.013,front-z),field.darkened(.264),TILE)
	var pitch=wide/roundf(wide/.193)
	var depth=front-z-(.215 if border else 0.)
	var rows=roundi(depth/.206)
	var dz=depth/rows
	for i in rows+int(border):
		var hem=i==rows
		var width=pitch if hem else pitch*2.
		var a=z+i*dz
		var b=front if hem else a+dz
		var l=left
		var col=0
		while l<right-.001:
			var r=minf(right,l+(pitch if col==0 and not hem and i%2==1 else width))
			var d=(edge if hem else field).darkened(rng.randf_range(.0,.115))
			if hem and (col==1 or is_equal_approx(right-r,pitch)): d=COPING
			quad(Vector3(l+.006,.009,a+.006),Vector3(r-.006,.009,a+.006),Vector3(r-.006,.009,b-.006),Vector3(l+.006,.009,b-.006),d,TILE)
			l=r; col+=1
	if not border: return
	var y=front-.215
	quad(Vector3(left,.011,y-.014),Vector3(right,.011,y-.014),Vector3(right,.011,y+.014),Vector3(left,.011,y+.014),COPING,TILE)

func pier(x: float,z: float,height: float,dye: Color):
	box(Vector3(x,height*.5,z),Vector3(.128,height,.128),dye,MILL)
	for end in [.26,height-.142]:
		box(Vector3(x,end,z),Vector3(.166,.129,.166),dye,MILL)
		box(Vector3(x,end-.084,z),Vector3(.196,.042,.196),HONEY,MILL)
		box(Vector3(x,end+.079,z),Vector3(.192,.034,.192),HONEY,MILL)
	box(Vector3(x,.117,z),Vector3(.234,.234,.234),COPING,LIME)
	block(Vector3(x,height*.5,z),Vector3(.204,height,.204))

func desk(x: float,width: float,z: float,dye: Color):
	var top=Vector3(x,.906,z)
	box(top-Vector3(0,.454,0),Vector3(width-.092,.874,.555),OIL,MILL)
	planks(.067,.819,x-width*.5+.038,x+width*.5-.038,z+.29,dye)
	for side in [-1.,1.]:
		box(top+Vector3((width*.5-.062)*side,-.461,.294),Vector3(.078,.863,.045),ELM,MILL)
	for y in [.089,.818]: box(Vector3(x,y,z+.287),Vector3(width-.042,.076,.073),ELM,MILL)
	soft(top,Vector3(width+.048,.081,.73),.026,HONEY,MILL)
	box(top+Vector3(0,-.017,.366),Vector3(width-.078,.012,.005),SUN,RUBBED)
	# The working side of the counter is staff space, not a route.
	block(Vector3(x,.49,z+.33-(z+.38)*.5),Vector3(width-.04,.98,z+.38))
	# Slightly crooked clipboard, carbon slip, margin and a capped fountain pen.
	var saved=pose
	pose=pose*Transform3D(Basis(UP,.137),top+Vector3(-width*.279,.056,.063))
	soft(Vector3.ZERO,Vector3(.258,.031,.334),.012,SLATE)
	box(Vector3(.003,.016,.005),Vector3(.231,.006,.307),Color("92bab1"),PAINT,Basis(UP,-.054))
	box(UP*.021,Vector3(.226,.004,.295),CREAM)
	for i in 7:
		var line_z=.098-i*.03
		box(Vector3(.001,.0236,line_z),Vector3(.197,.0009,.0015),Color("85a19c"))
		if i<4:
			box(Vector3(-.046,.024,line_z-.012),Vector3(.061+.011*(i%3),.001,.004),SLATE,PAINT,Basis(UP,-.042))
			box(Vector3(.025,.024,line_z-.012),Vector3(.034,.001,.004),SLATE)
	for dx in [-.005,.054]:
		box(Vector3(dx,.0236,.011),Vector3(.0016,.001,.239),Color("b0563a"))
	box(Vector3(-.037,.024,-.105),Vector3(.11,.001,.012),SLATE)
	box(Vector3(.065,.024,-.099),Vector3(.043,.001,.043),Color("c14934"),PAINT,Basis(UP,.11))
	box(Vector3(.065,.025,-.099),Vector3(.034,.001,.034),CREAM,PAINT,Basis(UP,.11))
	soft(Vector3(0,.028,.135),Vector3(.101,.014,.035),.007,BRASS,RUBBED)
	rod(Vector3(-.045,.037,.149),Vector3(.045,.037,.149),.006,SUN,RUBBED)
	var a=Vector3(.078,.032,-.061)
	var pen=Vector3(.057,-.012,.157)
	rod(a,a+pen,.006,SPRUCE,RUBBED)
	rod(a-pen*.06,a+pen*.29,.007,Color("742920"),RUBBED)
	for t in [.26,.89]: rod(a+pen*t,a+pen*(t+.027),.0075,SUN,RUBBED)
	pose=saved

func fixture(at: Vector3,drop: float):
	var hinge=at+UP*drop
	rod(hinge,hinge-UP*.046,.095,SLATE,SEAM,16)
	rod(hinge-UP*.046,at,.011,OIL,SEAM,8)
	var shade=[Vector2(0,.103),Vector2(.058,.103),Vector2(.064,.061),Vector2(.107,.04),Vector2(.195,-.016),Vector2(.197,-.028)]
	shade.reverse()
	turn(at,shade,SPRUCE,RUBBED,24)
	turn(at,[Vector2(0,.054),Vector2(.048,.052),Vector2(.102,.026),Vector2(.193,-.028)],CREAM,RUBBED,24)
	rod(at-UP*.029,at-UP*.017,.201,HONEY,RUBBED,24)
	bulbs.append(pose*Transform3D(Basis.IDENTITY,at))

func lamplight(key: String,at: Vector3,radius: float):
	var lamp=OmniLight3D.new()
	lamp.name=key; lamp.position=at
	lamp.omni_range=radius; lamp.omni_attenuation=1.22
	lamp.light_specular=.25; lamp.light_color=Color("ffda9d")
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=23.; lamp.distance_fade_length=11.
	house.add_child(lamp)

func tablet(at: Vector3,width: float,dye: Color,caption: String):
	for side in [-1.,1.]:
		box(at+Vector3(side*width*.351,0,-.124),Vector3(.079,.141,.195),OIL,MILL)
	casting(at,Vector3(width+.08,.59,.09),.067,MILL,OIL)
	casting(at+Z*.048,Vector3(width,.529,.024),.052,RUBBED,SUN)
	casting(at+Z*.062,Vector3(width-.033,.496,.013),.04,RUBBED,dye)
	for x in [-1,1]:
		for y in [-1,1]: rod(at+Vector3(x*(width*.5-.067),.184*y,.068),at+Vector3(x*(width*.5-.067),.184*y,.079),.012,SUN,RUBBED)
	letters("ShopName",at+Z*.076,caption,.332,CREAM,true)

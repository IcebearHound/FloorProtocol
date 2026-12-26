extends "res://scripts/campaign/casting_surface.gd"
## Joinery in House.fbx metres. The authored fronts have handles baked
## into 199px photographs. Keep the carcase, stove notch, sinks, hinge
## pivots and collisions; fit the mouldings to the planes, not the AABB
## of the whole L (the first metre of that box is empty work space).
const OFFSET=preload("res://scripts/campaign/huaiyin_camera_layout.gd").OFFSET
const MALT=preload("res://assets/scullery/lacquer.png")
const BIRDS=11
const SWALLOWS=preload("res://assets/scullery/swallow.png")
const ROCK=preload("res://assets/scullery/gabbro.png")
const WEST=Basis(Vector3.UP,-PI*.5)
const UPPER=Color("ecebe3")
const LOWER=Color("809897")
const RECESS=Color("454843")
const WEAR=Color("b2a387")
const SLATE=Color("586368")
const CENTRE=-10.99578

static func fit(map: Node3D,visual: Node3D,layer: int):
	if visual.has_node("KitchenJoinery"): return
	var b=new()
	var palette={}
	for pair in [["upper","Cupboard_01_002"],["corner_0","Cupboard_01_003"],["base_0","Kitchen"]]:
		var rig=map.get_node("Cabinets/cabinet_housea_kitchen_"+pair[0])
		b.finish_source(visual.get_node(pair[1]),palette)
		for leaf in rig.leaves:
			for piece in leaf.node.get_children():
				if piece is MeshInstance3D: b.finish_source(piece,palette)
	# Upper presses either side of the range hood. Fit the two leaves
	# independently so the native pivots never drag a neighbour's pull.
	var upper=map.get_node("Cabinets/cabinet_housea_kitchen_upper")
	for part in [0,1]:
		var leaf=new()
		if part==0:
			leaf.pose=Transform3D(WEST,Vector3(9.16184,2.41852,-12.15160)-OFFSET)
			leaf.bank(.8474,.4401,2)
			leaf.pose=Transform3D(WEST,Vector3(9.16184,1.97842,-11.3042)-OFFSET)
			leaf.bank(CENTRE+11.3042,.8802,1)
		else:
			leaf.pose=Transform3D(WEST,Vector3(9.16184,1.97842,CENTRE)-OFFSET)
			leaf.bank(-9.8399-CENTRE,.8802,3,false,1)
		var pivot=upper.leaves[part].node
		var skin=leaf.mount(pivot,"PressedAsh",layer,16.)
		skin.global_transform=visual.global_transform
	b.pose=Transform3D(WEST,Vector3(9.16184,1.97842,-13.2557)-OFFSET)
	b.bank(1.1014,.8802,3)
	b.pose=Transform3D(Basis.IDENTITY,Vector3(8.0811,1.97842,-13.2557)-OFFSET)
	b.bank(1.0567,.8802,3)
	# Leave a corner return for the two runs to meet without coplanar paint.
	b.pose=Transform3D(WEST,Vector3(8.8156,.4032,-12.8899)-OFFSET)
	b.bank(.7555,.945,2,true)
	b.pose=Transform3D(WEST,Vector3(8.8156,.4032,-11.3457)-OFFSET)
	b.bank(1.5914,.945,4,true)
	b.pose=Transform3D(Basis.IDENTITY,Vector3(7.9114,.4032,-12.9139)-OFFSET)
	b.bank(.8802,.945,2,true)
	b.transfer()
	b.canopy()
	b.mount(visual,"KitchenJoinery",layer,16.)

func finish_source(piece: MeshInstance3D,palette: Dictionary):
	for i in piece.mesh.get_surface_count():
		var old=piece.get_active_material(i) as StandardMaterial3D
		if not old or not old.albedo_texture: continue
		var key=old.albedo_texture.resource_path.get_file()
		if key not in ["Cupboard.png","Cupboard_01.png","Marble.jpg"]: continue
		if not palette.has(key):
			var m=old.duplicate() as StandardMaterial3D
			m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.uv1_triplanar=true; m.uv1_world_triplanar=true
			m.uv1_scale=Vector3.ONE*1.08
			m.metallic=0.; m.metallic_specular=.33
			if key=="Marble.jpg":
				m.albedo_texture=ROCK
				m.albedo_color=Color(1.19,1.2,1.21)
				m.roughness=.33
				Surfaces.relief(m,Surfaces.PLASTER,.075)
			else:
				m.albedo_texture=MALT
				m.albedo_color=Color("647e82") if key=="Cupboard.png" else Color("d3d3d2")
				m.roughness=.51
			palette[key]=m
		piece.set_surface_override_material(i,palette[key])

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(GLAZE if finish==BIRDS else finish)
	if finish==BIRDS:
		m.albedo_texture=SWALLOWS
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness=.39; m.metallic_specular=.31
	if finish==PAINT:
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*1.09
		m.albedo_texture=MALT
		m.albedo_color=Color(1.,1.075,1.24)
		m.roughness=.47
		m.metallic_specular=.33
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		Surfaces.relief(m,Surfaces.OAK,.083)
	return m

func bank(w: float,h: float,n: int,base=false,offset=0):
	var width=w/n
	var low=.066 if base else .008
	var high=h-(.186 if base else .008)
	var tint=LOWER if base else UPPER
	box(Vector3(w*.5,(h+low)*.5,.001),Vector3(w-.002,h-low,.004),RECESS)
	for i in n:
		var x=width*(i+.5)
		var side=1 if (i+offset)%2==0 else -1
		var half=Vector2(width*.5-.002,(high-low)*.5-.002)
		var center=Vector3(x,(high+low)*.5,0.)
		var panel=tint.lerp(WEAR,.07 if i==0 else 0.)
		front(center,half,panel)
		var y=high-.139 if base else low+.141
		pull(Vector3(x+side*(half.x-.036),y,.023),false)
		if base and i%2==0:
			front(Vector3(x+width*.5,h-.094,0.),Vector2(width-.002,.087),panel,true)
			pull(Vector3(x+width*.5,h-.094,.023),true)
	if base:
		box(Vector3(w*.5,.034,.001),Vector3(w-.004,.068,.004),Color("3d4b4b"))
		box(Vector3(w*.5,.063,.005),Vector3(w-.004,.008,.006),SLATE)

# Rings are [inset, face height, patina]. Separate normals keep the mitres
# sharp; the bevels and recessed field react to the moving flashlight.
const CUTS=[[0.,.002,.37],[0.,.018,.73],[.0025,.023,.98],[.005,.024,1.],
	[.056,.024,.96],[.058,.021,.74],[.061,.021,.82],[.065,.023,1.],
	[.067,.023,.98],[.077,.013,.69],[.081,.013,.77],[.085,.014,.93]]
func front(at: Vector3,half: Vector2,tint: Color,drawer=false):
	use(PAINT)
	var fac=.52 if drawer else 1.
	var end: Vector2
	for j in CUTS.size()-1:
		var a=CUTS[j]; var b=CUTS[j+1]
		var rim=half-Vector2.ONE*a[0]*fac
		end=half-Vector2.ONE*b[0]*fac
		var dz=b[1]-a[1]
		var inset=(b[0]-a[0])*fac
		var c=tint*Color(a[2],a[2],a[2])
		var d=tint*Color(b[2],b[2],b[2])
		for side in 4:
			var u=Vector2(1. if side in [0,3] else -1.,1. if side>=2 else -1.)
			var v=Vector2(-u.x,u.y) if side%2==0 else Vector2(u.x,-u.y)
			var normal=Vector3((u.x+v.x)*.5*dz,(u.y+v.y)*.5*dz,inset).normalized()
			var first=count
			point(at+Vector3(u.x*rim.x,u.y*rim.y,a[1]),normal,c)
			point(at+Vector3(v.x*rim.x,v.y*rim.y,a[1]),normal,c)
			point(at+Vector3(v.x*end.x,v.y*end.y,b[1]),normal,d)
			point(at+Vector3(u.x*end.x,u.y*end.y,b[1]),normal,d)
			tri(first,first+1,first+2); tri(first,first+2,first+3)
	var first=count
	for s in [Vector2(1,-1),Vector2(-1,-1),Vector2(-1,1),Vector2(1,1)]:
		point(at+Vector3(s.x*end.x,s.y*end.y,.014),Vector3.BACK,tint*Color(.932,.928,.919))
	tri(first,first+1,first+2); tri(first,first+2,first+3)

func pull(center: Vector3,horizontal: bool):
	var axis=Vector3.RIGHT if horizontal else Vector3.UP
	var span=.092 if horizontal else .066
	var tip=center+Vector3.BACK*.038
	for signum in [-1,1]:
		var foot=center+axis*(span*signum)
		rod(foot,foot+Vector3.BACK*.005,.014,SLATE,PAINT,12)
		rod(foot+Vector3.BACK*.004,foot+Vector3.BACK*.009,.011,Color.WHITE,COPPER,12)
		rod(foot+Vector3.BACK*.008,foot+Vector3.BACK*.038,.006,Color("bbb9ac"),COPPER,10)
		var head=tip+axis*(span*signum)
		rod(head-axis*.011,head+axis*.011,.009,Color.WHITE,COPPER,12)
		rod(head-axis*.004,head+axis*.004,.0094,Color("625d56"),PAINT,12)
	rod(tip-axis*(span-.009),tip+axis*(span-.009),.008,Color("59422a"),COPPER,12)

# The transfer runs across twelve tiles. The other courses reuse the blank
# patch of glaze at the top right rather than repeating the flying birds.
func transfer():
	pose=Transform3D(WEST,Vector3(9.537,1.41,-11.728)-OFFSET)
	tile_run(-1.837,1.429,7)
	tile_run(.408,1.598,8)
	box(Vector3(0,.381,.009),Vector3(.818,.762,.015),RECESS)
	for i in 4:
		for j in 3:
			var uv=Rect2(i*.25,(2-j)/3.,.25,1./3.)
			fired(Vector2((i-1.5)*.204,.144+(j+.5)*.204),Vector2(.204,.204),uv,Color.WHITE)
	course(-.408,0.,.816,.144,4,0)
	for side in [-1,1]:
		box(Vector3(side*.41,.381,.02),Vector3(.004,.762,.008),SLATE,ZINC)

func tile_run(left: float,width: float,columns: int):
	box(Vector3(left+width*.5,.284,.009),Vector3(width,.568,.015),RECESS)
	for j in 3:
		var h=.144 if j==0 else .204
		course(left,.144+(j-1)*.204 if j else 0.,width,h,columns,j)
	box(Vector3(left+width*.5,.56,.018),Vector3(width,.017,.018),LOWER,ZINC)

func course(left: float,bottom: float,width: float,h: float,columns: int,j: int):
	for i in columns:
		var size=width/columns
		var uv=Rect2(.756,.008,.239,minf(h/.62,.315))
		if i%2: uv.position.x+=uv.size.x; uv.size.x=-uv.size.x
		if j%2: uv.position.y+=uv.size.y; uv.size.y=-uv.size.y
		var patina=Color("d3d7ce").lerp(Color("e5eef4"),float((i*7+j*5)%11)*.095)
		fired(Vector2(left+size*(i+.5),bottom+h*.5),Vector2(size,h),uv,patina)

func fired(at: Vector2,extent: Vector2,uv: Rect2,tint: Color):
	use(BIRDS)
	# Roll each rim into the grout, carrying the ink around the return.
	var k=count
	for ring in 2:
		var half=extent*.5-Vector2.ONE*(.0033 if ring else .00084)
		for dir in [Vector2(1,-1),Vector2(-1,-1),Vector2(-1,1),Vector2(1,1)]:
			var pos=at+dir*half
			tool.set_uv(uv.get_center()+uv.size*dir*Vector2(1,-1)*half/extent)
			var n=Vector3.BACK if ring else Vector3(dir.x*.57,dir.y*.57,1.).normalized()
			point(Vector3(pos.x,pos.y,.023 if ring else .018),n,tint if ring else tint*Color(.76,.73,.7))
	for side in 4:
		var v=(side+1)%4
		tri(k+side,k+v,k+v+4); tri(k+side,k+v+4,k+side+4)
	tri(k+4,k+5,k+6); tri(k+4,k+6,k+7)

func canopy():
	pose=Transform3D(WEST,Vector3(9.532,2.172,-11.728)-OFFSET)
	var ivory=Color("ded9bb")
	var green=Color("203636")
	# Folded sheet canopy with a dark filter well behind angled vanes.
	soft(Vector3(0,.192,.186),Vector3(.768,.112,.375),.023,ivory,PAINT)
	box(Vector3(0,.14,.442),Vector3(.792,.023,.224),ivory,PAINT,Basis(Vector3.RIGHT,.406))
	for side in [-1,1]:
		var x=side*.393
		box(Vector3(x,.095,.236),Vector3(.014,.153,.459),ivory,PAINT)
		box(Vector3(x,.135,.431),Vector3(.014,.038,.226),ivory,PAINT,Basis(Vector3.RIGHT,.406))
	soft(Vector3(0,.053,.296),Vector3(.818,.098,.597),.019,SLATE,ZINC)
	casting(Vector3(0,.056,.592),Vector3(.794,.086,.023),.014,PAINT,green)
	casting(Vector3(0,.034,.605),Vector3(.779,.007,.003),.002,COPPER,WEAR)
	for x in [-.376,.376]: stud(Vector3(x,.064,.605),.56)
	for i in 5:
		var x=.141+i*.041
		casting(Vector3(x,.067,.604),Vector3(.038,.034,.008),.004,PAINT,INK)
		casting(Vector3(x,.067,.611),Vector3(.032,.028,.009),.004,PAINT,Color("e57645") if not i else ivory)
		for j in (i+1 if i<4 else 1):
			var pos=x+(j-i*.5)*.004 if i<4 else x
			box(Vector3(pos,.068,.616),Vector3(.002,.009,.001),green)
	for i in 15:
		casting(Vector3(-.313+i*.015,.065,.605),Vector3(.006,.023,.004),.002,PAINT,Color("0e171b"))
	box(Vector3(0,.002,.254),Vector3(.725,.016,.392),green)
	for i in 29:
		box(Vector3(0,-.003,.082+i*.0124),Vector3(.683,.005,.009),SLATE,ZINC,Basis(Vector3.RIGHT,-.32))
	for x in [-.327,0.,.327]: box(Vector3(x,-.005,.255),Vector3(.014,.012,.375),WEAR,ZINC)
	for x in [-.242,.242]:
		soft(Vector3(x,0,.516),Vector3(.136,.015,.067),.014,green,PAINT)
		soft(Vector3(x,-.007,.516),Vector3(.119,.009,.053),.01,ivory,PAINT)
	soft(Vector3(0,-.018,.178),Vector3(.18,.028,.084),.019,Color("ba9769"),PAINT)
	soft(Vector3(0,-.029,.178),Vector3(.153,.024,.067),.014,Color("755038"),COPPER)

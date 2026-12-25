extends "res://scripts/campaign/residential_mesh.gd"
## The indexed glass on the room model stays in service. The moulding and
## speaker fascia are measured from that glass, including on the rotated set.
const EBONY=Color("27282a")
const IRON=Color("53565a")
const GRILLE=Color("101113")
const ALUMINIUM=Color("bcaf96")
const GINGER=Color("d8744a")
const UP_FACE=Basis(Vector3.RIGHT,PI*.5)

func cabinet(w: float,h: float,accent: Color):
	# The glass must remain clear right up to the programme's safe area.
	soft(Vector3(0,-.007,-.042),Vector3(2*w+.09,.079,2*h+.113),.025,EBONY,PAINT,UP_FACE,.009)
	soft(Vector3(0,-.007,-.005),Vector3(2*w+.088,.006,2*h+.111),.023,IRON,METAL,UP_FACE,.002)
	soft(Vector3(0,-.007,-.002),Vector3(2*w+.079,.003,2*h+.102),.02,EBONY,PAINT,UP_FACE,.001)
	for side in [-1,1]:
		pose=Transform3D(Basis.IDENTITY,Vector3(side*(w+.018),0,.004))
		box(Vector3.ZERO,Vector3(.034,.023+2*h,.011),EBONY)
		box(Vector3(-side*.016,0,.005),Vector3(.003,2*h+.019,.002),IRON,METAL)
		# A brush-finished rail turns around the outside return.
		box(Vector3(side*.015,0,.006),Vector3(.002,2*h+.022,.001),accent,METAL)
		for i in 25:
			box(Vector3(side*.027,.017*i-.2,-.04),Vector3(.002,.006,.049),GRILLE)
	pose=Transform3D.IDENTITY
	soft(Vector3(0,h+.018,.004),Vector3(2*w+.068,.011,.034),.01,EBONY,PAINT,UP_FACE)
	soft(Vector3(0,-h-.025,.004),Vector3(2*w+.068,.011,.048),.01,EBONY,PAINT,UP_FACE)
	box(Vector3(0,-h-.007,.01),Vector3(2*w+.042,.0018,.001),IRON,METAL)
	box(Vector3(0,-h-.046,.0085),Vector3(2*w+.043,.002,.0015),accent,METAL)
	for side in [-1,1]:
		var band=w*.56
		var mid=side*w*.51
		var count_slits=int(band/.006)
		soft(Vector3(mid,-h-.025,.0102),Vector3(band+.006,.0022,.022),.004,GRILLE,PAINT,UP_FACE)
		for k in count_slits:
			box(Vector3(mid+band*((k+.5)/count_slits-.5),-h-.025,.0116),Vector3(.002,.018,.0009),IRON,METAL)
	# Enamel badge: the two roofs in the estate's aerial ident.
	for side in [-1,1]:
		for pitch in [-1,1]:
			box(Vector3(.013*side+.006*pitch,-h-.025,.011),Vector3(.016,.003,.003),accent,METAL,Basis(Vector3.BACK,-.6*pitch))
	box(Vector3(0,-h-.033,.011),Vector3(.04,.0017,.002),accent,METAL)
	for i in 4:
		rod(Vector3(-w+.018+i*.023,-h-.026,.009),Vector3(-w+.018+i*.023,-h-.026,.012),.0066,IRON,METAL,14)
	soft(Vector3(w-.047,-h-.026,.0095),Vector3(.078,.004,.019),.006,GRILLE,GLAZE,UP_FACE)
	rod(Vector3(w-.065,-h-.026,.011),Vector3(w-.065,-h-.026,.012),.004,IRON,GLAZE,16)

static func fit(node: MeshInstance3D,glass: AABB,front: Vector3) -> MeshInstance3D:
	var origin=node.to_global(glass.get_center())
	var basis=Basis(Vector3.UP.cross(front).normalized(),Vector3.UP,front)
	var local=Transform3D(basis,origin)
	var span: AABB=local.affine_inverse()*node.global_transform*glass
	var b=new()
	var family=ALUMINIUM if node.name in [&"TV_03",&"TV_03_001"] else Color("b6c9c3")
	b.cabinet(span.size.x*.5,span.size.y*.5,family)
	var bezel=b.mount(node,"TunedReceiver",node.layers,17.)
	bezel.global_transform=local
	var diode=MeshInstance3D.new()
	diode.layers=node.layers; diode.name="StatusWindow"
	var lens=BoxMesh.new(); lens.size=Vector3(.018,.005,.002)
	diode.mesh=lens
	var lamp=StandardMaterial3D.new()
	lamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	diode.material_override=lamp
	diode.visibility_range_end=15.
	bezel.add_child(diode)
	diode.position=Vector3(.5*span.size.x-.03,-.5*span.size.y-.026,.012)
	return bezel

static func pilot(bezel: MeshInstance3D,tuned: bool):
	var light=bezel.get_node("StatusWindow")
	light.visible=tuned
	if tuned: light.material_override.albedo_color=Color("a3f1cb")

func handset():
	soft(Vector3(0,.011,0),Vector3(.071,.022,.226),.017,EBONY,PAINT,Basis.IDENTITY,.007)
	soft(Vector3(0,.019,0),Vector3(.072,.004,.227),.017,IRON,METAL)
	soft(Vector3(0,.023,0),Vector3(.071,.007,.226),.017,EBONY,PAINT)
	soft(Vector3(0,.016,-.112),Vector3(.028,.009,.006),.003,GRILLE,GLAZE)
	# Ridged rocker, two banks of concave keys and the scarlet power stud.
	for bank in 2:
		for i in 3:
			for j in 3:
				var k=Vector3((j-1)*.019,.026,-.063+i*.016+bank*.119)
				soft(k,Vector3(.015,.006,.011),.003,Color("737579") if bank==0 else IRON)
				if bank==1 and i==0: box(k+Vector3.UP*.0032,Vector3(.008,.001,.002),[GINGER,Color("96cbb1"),BRASS][j])
	for side in [-1,1]:
		var key=Vector3(side*.026,.026,.011)
		soft(key,Vector3(.011,.007,.044),.005,IRON)
		for n in [-1,1]: box(key+Vector3(0,.0037,n*.011),Vector3(.005,.0007,.001),IVORY)
		box(key+Vector3(0,.0037,-.011),Vector3(.001,.0007,.005),IVORY)
	var pad=Vector3(0,.026,.011)
	turn(pad,[Vector2(.018,0),Vector2(.017,.004),Vector2(.010,.004),Vector2(.009,0)],ALUMINIUM,METAL,28)
	turn(pad,[Vector2(.008,0),Vector2(.008,.005),Vector2(0,.005)],Color("657a78"),PAINT,18)
	turn(Vector3(-.021,.026,-.09),[Vector2(.008,0),Vector2(.008,.004),Vector2(.007,.005),Vector2(0,.005)],GINGER,PAINT,16)
	for i in 2: soft(Vector3(.007+.013*i,.027,-.09),Vector3(.01,.005,.01),.004,IRON)
	box(Vector3(0,.0265,.102),Vector3(.027,.0005,.0018),ALUMINIUM,METAL)

func deck():
	soft(Vector3(0,.06,0),Vector3(.625,.098,.359),.012,EBONY,PAINT,Basis.IDENTITY,.008)
	soft(Vector3(0,.063,.181),Vector3(.623,.017,.096),.008,IRON,METAL,UP_FACE)
	for x in [-.249,.249]:
		for z in [-.109,.109]:
			rod(Vector3(x,0,z),Vector3(x,.015,z),.031,GRILLE,PAINT)
	soft(Vector3(-.044,.068,.19),Vector3(.309,.008,.04),.006,GRILLE,PAINT,UP_FACE)
	soft(Vector3(-.044,.067,.193),Vector3(.305,.005,.035),.004,IRON,METAL,UP_FACE)
	soft(Vector3(.188,.067,.19),Vector3(.121,.004,.038),.007,GRILLE,GLAZE,UP_FACE)
	rod(Vector3(-.259,.062,.19),Vector3(-.259,.062,.196),.019,ALUMINIUM,METAL,22)
	for n in 4: box(Vector3(.125+.036*n,.031,.194),Vector3(.03,.01,.009),EBONY)
	for n in 19: box(Vector3(-.155+.016*n,.109,-.093),Vector3(.006,.001,.087),GRILLE)

static func controls(home: Node3D,visual: Node3D,layer: int):
	var pad=new()
	pad.handset()
	var model=pad.bake()
	for key in [&"Control",&"Control_01",&"Control_02",&"Video_player_02"]:
		var original=visual.get_node(NodePath(str(key)))
		var bounds: AABB=home.global_transform.affine_inverse()*original.global_transform*original.mesh.get_aabb()
		var foot=bounds.get_center()
		foot.y=bounds.position.y
		# The printed cover replaces the atlas top of the west bed.
		if key==&"Control_02": foot.y=4.483
		var item=MeshInstance3D.new()
		if key==&"Video_player_02":
			var b=new(); b.deck(); item.mesh=b.bake()
		else: item.mesh=model
		item.name="HeadUnit" if key==&"Video_player_02" else "Handset_"+str(key)
		home.add_child(item)
		item.layers=layer; item.visibility_range_end=12.
		var yaw={&"Control":-1.48,&"Control_01":-2.52,&"Control_02":-.58,&"Video_player_02":-PI/2}
		item.transform=Transform3D(Basis(Vector3.UP,yaw[key]),foot)
		original.hide()
	preload("res://scripts/campaign/twin_speakers.gd").install(home,visual)

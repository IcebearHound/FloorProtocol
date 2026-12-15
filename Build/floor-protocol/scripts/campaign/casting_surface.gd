extends "res://scripts/campaign/residential_mesh.gd"
## Field castings share the same metre-scale coatings from a remote camera,
## an inspection port and a player's hand. Never tint an animated signal.
enum { IRON=5, ZINC, RUBBER, JADE, ORANGE, COPPER }
const COATS={
	IRON:[preload("res://assets/fieldwork/enamel.png"),Color("e2efef"),2.55,.52,.11],
	ZINC:[preload("res://assets/fieldwork/old_zinc.png"),Color("d4dbd5"),4.7,.39,.46],
	RUBBER:[preload("res://assets/fieldwork/vulcanite.png"),Color("708297"),5.2,.82,0.],
	JADE:[preload("res://assets/fieldwork/hammertone.png"),Color("bedeea"),2.4,.42,.13],
	ORANGE:[preload("res://assets/fieldwork/safety_orange.png"),Color("fffbec"),2.3,.51,.04],
	COPPER:[preload("res://assets/fieldwork/old_brass.png"),Color(1.17,1.23,1.38),4.4,.37,.45]
}
const FACE=Basis(Vector3.RIGHT,PI*.5)
const AXLE=Basis(Vector3.FORWARD,PI*.5)
const LIGHT=Color("fff7df")
const SHADE=Color("acb2b4")
const BELT=Color("ffba4f")

static func coat(m: StandardMaterial3D,finish: int):
	var recipe=COATS[finish]
	m.albedo_texture=recipe[0]
	m.albedo_color=recipe[1]
	m.uv1_triplanar=true
	m.uv1_scale=Vector3.ONE*recipe[2]
	m.roughness=recipe[3]; m.metallic=recipe[4]
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func surface(finish: int) -> StandardMaterial3D:
	if not COATS.has(finish): return super.surface(finish)
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true; m.vertex_color_is_srgb=true
	coat(m,finish)
	return m

# A single indexed mesh per moving assembly, including its ribs, nuts,
# washers, enamel and machined returns. Lamps remain separate live materials.
func attach(parent: Node3D,key: String) -> MeshInstance3D:
	var node=mount(parent,key,1,0.)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func casting(at: Vector3,extent: Vector3,r: float,finish: int,col:=Color.WHITE):
	soft(at,Vector3(extent.x,extent.z,extent.y),r,col,finish,FACE,minf(.007,extent.z*.28))

func stud(at: Vector3,scale_by:=1.,plane:=FACE):
	var up=plane.y
	var s=scale_by
	rod(at,at+up*.0025*s,.014*s,SHADE,ZINC,14)
	turn(at,[Vector2(.010,.002)*s,Vector2(.011,.004)*s,Vector2(.011,.008)*s,Vector2(.009,.010)*s,Vector2(0,.010)*s],Color.WHITE,ZINC,6,plane)
	box(at+up*.0101*s,Vector3(.012,.0006,.0025)*s,Color.WHITE,RUBBER,plane*Basis(Vector3.UP,.49))

func spares():
	# The same 16 cm pocket tin in the first-person palm and on the floor.
	# Leave the open centre of each washer visible over the foam padding.
	soft(Vector3(0,-.009,0),Vector3(.163,.02,.112),.008,Color.WHITE,IRON)
	soft(Vector3(0,.001,0),Vector3(.158,.007,.108),.006,Color.WHITE,RUBBER)
	for side in [-1,1]:
		soft(Vector3(0,0,side*.054),Vector3(.162,.035,.004),.002,Color.WHITE,ZINC)
		rod(Vector3(-.078,.016,side*.054),Vector3(.078,.016,side*.054),.0025,Color.WHITE,ZINC,12)
	for x in [-.08,.08,-.02]:
		soft(Vector3(x,0,0),Vector3(.004,.036,.109),.002,Color.WHITE,ZINC)
		rod(Vector3(x,.016,-.053),Vector3(x,.016,.053),.0025,Color.WHITE,ZINC,12)
	for z in [-.035,-.012,.011,.034]:
		var at=Vector3(-.009,.01,z)
		turn(at,[Vector2(0,0),Vector2(.008,0),Vector2(.009,.001),Vector2(.009,.008),Vector2(.008,.01),Vector2(0,.01)],LIGHT,ZINC,6,AXLE)
		rod(at+Vector3(.009,0,0),at+Vector3(.073,0,0),.0042,SHADE,ZINC,12)
		for i in 11:
			var along=at+Vector3(.046+.0025*i,0,0)
			rod(along,along+Vector3(.0016,0,0),.0051,LIGHT,ZINC,12)
	for side in [-1,1]:
		var at=Vector3(-.049,0,side*.023)
		var lip=[Vector2(.009,.005),Vector2(.018,.005),Vector2(.02,.007),Vector2(.02,.014),Vector2(.018,.016),Vector2(.01,.016),Vector2(.009,.015),Vector2(.009,.005)]
		turn(at,lip,Color.WHITE,ORANGE if side<0 else COPPER,28)
		turn(at,[Vector2(.019,.008),Vector2(.0201,.008),Vector2(.0201,.011)],SHADE,RUBBER,28)

func head(shutter: bool):
	# Recessed number plate, brass lamp bezel and separate five-cell bezel.
	casting(Vector3(0,-.084,-.126),Vector3(.36,.46,.22),.026,IRON)
	casting(Vector3(0,-.035,-.004),Vector3(.356,.231,.045),.022,RUBBER)
	casting(Vector3(.022,.003,.022),Vector3(.273,.119,.013),.011,ORANGE if shutter else JADE,Color("955236") if shutter else Color.WHITE)
	casting(Vector3(-.133,0,.023),Vector3(.047,.124,.014),.016,COPPER)
	casting(Vector3(-.133,0,.031),Vector3(.035,.110,.005),.009,RUBBER)
	for x in [-.156,.156]:
		stud(Vector3(x,.060,.019),.78)
		stud(Vector3(x,-.067,.019),.78)
	for i in 5:
		casting(Vector3(.061*(i-2),-.108,.018),Vector3(.058,.039,.011),.008,ZINC,SHADE)
	# A folded lip and airway slots read from above at chest height.
	soft(Vector3(0,.145,-.121),Vector3(.362,.012,.199),.018,Color.WHITE,IRON)
	for i in 6:
		soft(Vector3((i-2.5)*.043,.151,-.119),Vector3(.015,.004,.088),.006,Color.WHITE,RUBBER)
	for side in [-1,1]:
		for i in 4:
			box(Vector3(side*.18,-.031*i,-.119),Vector3(.004,.013,.093),Color.WHITE,RUBBER)

func front_bed():
	casting(Vector3(0,-.265,-.072),Vector3(.289,.766,.142),.033,IRON)
	casting(Vector3(0,-.263,.008),Vector3(.14,.698,.023),.014,RUBBER)
	# The bolt slides over a fixed spindle; it stays captive at full drop.
	rod(Vector3(0,-.225,.059),Vector3(0,.075,.059),.017,Color.WHITE,ZINC,18)
	rod(Vector3(0,-.005,.059),Vector3(0,.019,.059),.038,Color.WHITE,RUBBER,20)
	for y in [.059,-.334]:
		casting(Vector3(0,y,.024),Vector3(.256,.091,.05),.013,JADE)
		soft(Vector3(0,y,.069),Vector3(.166,.093,.102),.028,Color.WHITE,JADE,Basis.IDENTITY,.008)
		for side in [-1,1]:
			stud(Vector3(side*.104,y,.049))
			rod(Vector3(0,y+.041*side,.059),Vector3(0,y+.051*side,.059),.044,Color.WHITE,COPPER,20)
	for side in [-1,1]:
		rod(Vector3(.13*side,-.31,.006),Vector3(.13*side,.011,.006),.006,Color.WHITE,ZINC)
		for y in [-.6,.095]: stud(Vector3(side*.109,y,0))
		for i in 3:
			box(Vector3(.097*side,-.13-.043*i,.002),Vector3(.049,.014,.006),BELT,PAINT,Basis(Vector3.BACK,side*.55))
	# Keep the floor shoe in the original doorway, with two load gussets.
	soft(Vector3(0,-.915,-.015),Vector3(.35,.035,.35),.031,Color.WHITE,IRON)
	casting(Vector3(0,-.808,-.028),Vector3(.216,.181,.21),.026,IRON)
	soft(Vector3(0,-.711,.025),Vector3(.22,.082,.209),.026,Color.WHITE,JADE)
	rod(Vector3(0,-.682,.059),Vector3(0,-.663,.059),.052,SHADE,RUBBER,20)
	for side in [-1,1]:
		stud(Vector3(side*.14,-.897,.09),1.12,Basis.IDENTITY)
		stud(Vector3(side*.14,-.897,-.122),1.12,Basis.IDENTITY)
		box(Vector3(.087*side,-.83,.085),Vector3(.02,.132,.024),Color.WHITE,IRON,Basis(Vector3.RIGHT,-.55))

func knurl(x: float,z: float,half: float):
	# Narrow tread and shoulders, kept on the same transform as the palm.
	var start=Vector3(x,0,z)
	var ring=[Vector2(0,-half-.004),Vector2(.027,-half-.004),Vector2(.034,-half)]
	var n=maxi(4,roundi(half/.006))
	for i in range(1,n):
		var at=lerpf(-half,half,float(i)/n)
		ring.append_array([Vector2(.034,at-.002),Vector2(.032,at),Vector2(.034,at+.002)])
	ring.append_array([Vector2(.034,half),Vector2(.027,half+.004),Vector2(0,half+.004)])
	turn(start,ring,Color.WHITE,RUBBER,18,AXLE)

func bolt():
	rod(Vector3(0,.085,.059),Vector3(0,.103,.059),.037,Color.WHITE,COPPER,20)
	rod(Vector3(0,.099,.059),Vector3(0,.108,.059),.028,SHADE,RUBBER,20)
	turn(Vector3(0,0,.059),[Vector2(0,-.484),Vector2(.027,-.484),Vector2(.034,-.473),Vector2(.034,.095),Vector2(.03,.104),Vector2(0,.104)],Color.WHITE,ZINC,24)
	turn(Vector3(0,0,.059),[Vector2(.031,-.026),Vector2(.046,-.018),Vector2(.046,.018),Vector2(.031,.026)],Color.WHITE,IRON,20)
	rod(Vector3(0,0,.084),Vector3(0,0,.189),.027,Color.WHITE,IRON,20)
	turn(Vector3(0,0,.195),[Vector2(0,-.178),Vector2(.026,-.178),Vector2(.032,-.172),Vector2(.032,.172),Vector2(.026,.178),Vector2(0,.178)],Color.WHITE,ORANGE,24,AXLE)
	for side in [-1,1]:
		knurl(side*.146,.195,.023)
		rod(Vector3(side*.106,0,.195),Vector3(side*.118,0,.195),.0335,BELT,PAINT,24)
		rod(Vector3(side*.013,0,.195),Vector3(side*.026,0,.195),.034,Color.WHITE,COPPER,24)
	stud(Vector3(0,0,.226),.79)

func garage_bed():
	casting(Vector3(0,-.127,-.122),Vector3(1.38,.1,.12),.018,IRON)
	for side in [-1,1]:
		var shoe=Vector3(.52*side,-.12,0)
		casting(shoe+Vector3(0,0,-.055),Vector3(.18,.33,.122),.023,RUBBER)
		casting(shoe+Vector3(0,-.104,.07),Vector3(.173,.067,.2),.018,IRON)
		casting(shoe+Vector3(0,-.046,.162),Vector3(.152,.19,.044),.029,JADE)
		rod(shoe+Vector3(0,0,.183),shoe+Vector3(0,0,.196),.041,SHADE,COPPER,24)
		stud(shoe+Vector3(0,0,.196),1.7)
		for x in [-.052,.052]:
			stud(shoe+Vector3(x,.118,.006))
			stud(shoe+Vector3(x,-.105,.184),.8)

func rail():
	casting(Vector3(.567,0,0),Vector3(1.25,.122,.08),.016,ORANGE)
	for i in 9:
		box(Vector3(.138+.1*i,0,.041),Vector3(.044,.11,.004),Color.WHITE,RUBBER,Basis(Vector3.BACK,-.48))
	for side in [-1,1]:
		var x=.56+side*.115
		rod(Vector3(x,0,.039),Vector3(x,0,.071),.032,Color.WHITE,IRON,18)
		rod(Vector3(x,0,.065),Vector3(x,0,.151),.019,Color.WHITE,ZINC,20)
		rod(Vector3(x-.017,0,.15),Vector3(x+.017,0,.15),.031,Color.WHITE,COPPER,18)
		stud(Vector3(x,0,.18),.83)
	for x in [.026,1.16]: stud(Vector3(x,0,.04))
	knurl(.56,.15,.095)

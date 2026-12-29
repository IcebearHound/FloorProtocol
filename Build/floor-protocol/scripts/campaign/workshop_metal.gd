extends "res://scripts/campaign/residential_mesh.gd"
## Same physical parts on the counter, in the pack and in either player's
## hand. Share only the solids. The charge label belongs to each instance.
const ZINC=preload("res://assets/fieldwork/old_zinc.png")
const ENAMEL=preload("res://assets/fieldwork/enamel.png")
const FACE=Basis(Vector3.RIGHT,PI*.5)
const ALLOY=Color("c1c7c3")
const DARK=Color("373631")
const BOOT=Color("302e2b")
const BELLY=.0145 # shell sits on a separate molded rubber base
const AMBER=Color("f7a942")
const INLET=Vector3(.195,.269,-.013)
static var meshes={}

static func build(key: String) -> ArrayMesh:
	if not meshes.has(key):
		var b=new()
		if key=="repair_stock": b.bracket()
		elif key=="station_base": b.baseplate()
		else: b.station()
		meshes[key]=b.bake()
	return meshes[key]

static func fit(model: Node3D):
	# Replace the authored blockout before it enters the tree. Keep Charge,
	# BatteryLabel, and their exact pivots for the existing live readout.
	for part in model.get_children():
		if part is MeshInstance3D: part.free()
	var housing=MeshInstance3D.new(); housing.name="BatteryHousing"
	housing.mesh=build("portable_power")
	model.add_child(housing)
	var base=MeshInstance3D.new(); base.name="RubberFeet"
	base.mesh=build("station_base")
	model.add_child(base)
	# The same scrap follows the real loan pack from tray to inspector
	# and charging rail. Leave the display, vents and inlet unobstructed.
	var note=model.get_node("BatteryLabel").duplicate() as Label3D
	note.name="BellWarning"; note.text="铃一响，就别出脚步声。"
	note.font_size=48; note.pixel_size=.016/48.; note.outline_size=0; note.modulate=Color("472417")
	note.double_sided=false
	note.transform=Transform3D(Basis(Vector3.UP,PI-.038)*Basis(Vector3.RIGHT,-PI*.5),Vector3(0,.3179,-.06))
	model.add_child(note)

static func kit(holder: Node3D):
	var part=MeshInstance3D.new(); part.name="SpringKit"
	part.mesh=build("repair_stock")
	holder.add_child(part)

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(finish)
	mat.uv1_triplanar=true
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if finish==PAINT:
		mat.albedo_texture=ENAMEL; mat.roughness=.45
		mat.albedo_color=Color(1.34,1.77,1.59); mat.uv1_scale=Vector3.ONE*2.6
	elif finish==METAL:
		mat.albedo_texture=ZINC; mat.roughness=.36; mat.metallic=.41
		mat.albedo_color=Color(1.44,1.41,1.36); mat.uv1_scale=Vector3.ONE*5.2
	else:
		mat.albedo_texture=ZINC; mat.albedo_color=Color(1.41,1.36,1.28)
		mat.roughness=.71; mat.uv1_scale=Vector3.ONE*9.
	return mat

func bracket():
	# 164 x 78 mm folded mounting plate. Wrap the cloth band around both
	# returns, so there is no orange stripe floating behind an exposed edge.
	soft(Vector3.ZERO,Vector3(.164,.006,.078),.007,Color("899294"),METAL,FACE,.0016)
	soft(Vector3(0,-.036,.014),Vector3(.164,.006,.034),.005,ALLOY,METAL,Basis.IDENTITY,.0014)
	soft(Vector3(.079,0,.014),Vector3(.032,.006,.076),.006,Color("979d97"),METAL,Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP),.001)
	for x in [-.009,.041]:
		var base=Vector3(x,.002,.003)
		turn(base,[Vector2(.017,0),Vector2(.017,.001),Vector2(.015,.003),Vector2(.008,.003)],ALLOY,METAL,28,FACE)
		turn(base,[Vector2(.012,.0028),Vector2(.0135,.004),Vector2(.0135,.011),Vector2(.011,.013),Vector2(0,.013)],Color("e7e6dc"),METAL,6,FACE)
		rod(base-Vector3.BACK*.006,base-Vector3.BACK*.019,.005,ALLOY,METAL,12)
		for i in 5:
			var p=base-Vector3.BACK*(.009+i*.0019)
			rod(p,p-Vector3.BACK*.00085,.0054,Color("8d8d86"),METAL,12)
	for strip in [[-.049,.019,.0005,AMBER],[-.046,.002,.00077,DARK],[-.051,.002,.00077,DARK]]:
		var x=strip[0]; var w=strip[1]; var d=strip[2]; var color=strip[3]
		for sign in [-1,1]:
			box(Vector3(x,.003,(.003+d)*sign),Vector3(w,.073,.00055),color,GLAZE)
			box(Vector3(x,-.036+(.003+d)*sign,.014),Vector3(w,.00055,.035),color,GLAZE)
		box(Vector3(x,.039+d,0),Vector3(w,.00055,.008),color,GLAZE)
		box(Vector3(x,-.036,.031+d),Vector3(w,.008,.00055),color,GLAZE)
	# A loaded return spring actually sitting on a captive axle. Both
	# cheeks run into the folded foot, clear of the threaded ends.
	var centre=Vector3(0,-.022,.016)
	rod(centre-Vector3.RIGHT*.036,centre+Vector3.RIGHT*.071,.0036,DARK,METAL,12)
	for x in [-.028,.063]:
		var a=centre+Vector3.RIGHT*x
		soft(a-Vector3.UP*.002,Vector3(.021,.008,.021),.005,Color("426363"),PAINT,Basis(Vector3.BACK,PI*.5),.0012)
		rod(a-Vector3.RIGHT*.005,a+Vector3.RIGHT*.005,.0067,BRASS,METAL,16)
	var path=PackedVector3Array()
	for j in 133:
		var angle=TAU*j/12.
		path.append(centre+Vector3(-.021+.077*j/132.,cos(angle)*.0085,sin(angle)*.0085))
	sweep(path,.00158,Color("e9ce86"),METAL)
	for x in [-.009,.041]:
		var top=Vector3(x,.002,.016)
		turn(top,[Vector2(.006,-.001),Vector2(.006,.001),Vector2(0,.001)],Color("5f5545"),METAL,6,FACE)
		box(top+Vector3.BACK*.0012,Vector3(.009,.0017,.0005),DARK,METAL,Basis(Vector3.BACK,x*50.))
	for x in [-.069,.068]:
		for y in [-.021,.024]:
			turn(Vector3(x,y,.003),[Vector2(.006,0),Vector2(.005,.001),Vector2(.004,.001),Vector2(.004,0)],ALLOY,METAL,12,FACE)
			turn(Vector3(x,y,.003),[Vector2(.004,.0001),Vector2(0,.0001)],DARK,METAL,12,FACE)

func baseplate():
	# The flat tread between the four corner boots is the real contact
	# surface. It keeps the powered unit level on the desk and on a palm.
	soft(Vector3(0,BELLY*.5,0),Vector3(.267,BELLY,.17),.013,BOOT,GLAZE,Basis.IDENTITY,.002)
	for side in [-1,1]:
		soft(Vector3(0,.011,side*.097),Vector3(.235,.011,.03),.005,DARK,GLAZE)
		for i in 9:
			box(Vector3((i-4)*.021,.009,side*.111),Vector3(.009,.012,.004),BOOT,GLAZE)
		for z in [-.092,.092]:
			soft(Vector3(side*.151,.031,z),Vector3(.061,.062,.065),.015,BOOT,GLAZE,Basis.IDENTITY,.009)

func station():
	# Front is -Z on the original metre-scale asset.
	pose.basis=Basis(Vector3.UP,PI)
	soft(Vector3(0,BELLY+.1405,0),Vector3(.342,.281,.224),.023,Color("f7b6ae"),PAINT,Basis.IDENTITY,.011)
	soft(Vector3(0,.281,0),Vector3(.345,.019,.227),.019,DARK,GLAZE)
	soft(Vector3(0,.299,0),Vector3(.35,.033,.232),.021,Color("faa5a0"),PAINT,Basis.IDENTITY,.008)
	# Recessed readout, glass, engraved ID plate and cooling fins.
	front(Vector3(.053,.217,.115),.159,.094,.013,.012,BOOT,GLAZE)
	front(Vector3(.053,.217,.122),.147,.083,.011,.009,Color("717878"),METAL)
	front(Vector3(.053,.217,.128),.129,.065,.006,.006,Color("132528"),GLAZE)
	for x in [-.016,.122]:
		for y in [.183,.251]: screw(Vector3(x,y,.127),x*13.+y*7.)
	for i in 4:
		front(Vector3(-.087,.161+i*.021,.113),.093,.012,.005,.006,Color("151718"),GLAZE)
		box(Vector3(-.087,.156+i*.021,.116),Vector3(.085,.0015,.001),Color("808885"),METAL)
	for side in [-1,1]:
		upright(side)
		port(.081*side)
	box(Vector3(0,.3163,.06),Vector3(.235,.0014,.038),Color("ffedbe"),GLAZE,Basis(Vector3.UP,-.038))
	# Dedicated side input, separate from the two capped output sockets.
	# Station geometry faces the opposite way on the asset's local Y axis.
	var face=Basis(Vector3.BACK,PI*.5)
	var seat=pose.basis.inverse()*INLET
	turn(seat,[Vector2(.039,-.026),Vector2(.041,-.018),Vector2(.041,-.013),Vector2(.037,-.008),Vector2(.023,-.008),Vector2(0,-.008)],DARK,GLAZE,28,face)
	turn(seat,[Vector2(.037,-.011),Vector2(.037,-.004),Vector2(.035,0),Vector2(.031,0),Vector2(.030,-.009)],AMBER,METAL,28,face)
	for side in [-1,1]:
		var pin=seat+Vector3(0,0,.011*side)
		turn(pin,[Vector2(.009,-.009),Vector2(.009,-.005),Vector2(.006,-.004),Vector2(.006,-.008)],BRASS,METAL,16,face)
	# Carrying arch, molded rubber grip with finger grooves.
	var path=[Vector3(-.11,.321,0),Vector3(-.101,.353,0),Vector3(-.091,.364,0),Vector3(.091,.364,0),Vector3(.101,.353,0),Vector3(.11,.321,0)]
	tube(path,.012,BOOT,GLAZE)
	rod(Vector3(-.086,.364,0),Vector3(.086,.364,0),.019,AMBER,GLAZE,20)
	for i in 9:
		var x=-.08+.02*i
		rod(Vector3(x-.0015,.364,0),Vector3(x+.0015,.364,0),.0196,Color("d98632"),GLAZE,20)

func front(at: Vector3,w: float,h: float,depth: float,r: float,color: Color,finish: int):
	soft(at,Vector3(w,depth,h),r,color,finish,FACE,minf(.0025,depth*.29))

func screw(at: Vector3,angle: float):
	rod(at,at+Vector3.BACK*.002,.0033,ALLOY,METAL,10)
	box(at+Vector3.BACK*.0021,Vector3(.0055,.001,.0003),INK,GLAZE,Basis(Vector3.BACK,angle))

func upright(side: int):
	soft(Vector3(side*.11,.317,0),Vector3(.052,.015,.059),.007,BOOT,GLAZE)
	for z in [-.092,.092]:
		soft(Vector3(side*.156,.292,z),Vector3(.051,.052,.063),.014,BOOT,GLAZE,Basis.IDENTITY,.009)
		box(Vector3(side*.165,.168,z),Vector3(.021,.234,.044),Color("282929"),GLAZE)
	soft(Vector3(.153*side,.255,.116),Vector3(.043,.011,.034),.006,AMBER,GLAZE,FACE)
	for i in 3:
		box(Vector3(side*(.14+.012*i),.255,.122),Vector3(.003,.018,.002),Color("c27b31"),GLAZE,Basis(Vector3.BACK,.32*side))
	for i in 4:
		soft(Vector3(side*.171,.167,-.055+.036*i),Vector3(.016,.167,.02),.006,Color("a4c9bf"),PAINT)
	for z in [-.06,.06]:
		soft(Vector3(0,.314,z),Vector3(.193,.012,.026),.009,Color("acd4ce"),PAINT)

func port(x: float):
	var at=Vector3(x,.078,.115)
	front(at,.09,.084,.012,.008,Color("949790"),METAL)
	for dx in [-.037,.037]:
		for dy in [-.034,.034]: screw(at+Vector3(dx,dy,.006),dx*8.+dy*21.)
	turn(at,[Vector2(.033,.006),Vector2(.033,.012),Vector2(.03,.016),Vector2(0,.016)],BOOT,GLAZE,28,FACE)
	front(at+Vector3(0,-.031,.015),.016,.014,.006,.003,DARK,GLAZE)
	rod(at+Vector3(-.018,.031,.01),at+Vector3(.018,.031,.01),.006,DARK,GLAZE,12)

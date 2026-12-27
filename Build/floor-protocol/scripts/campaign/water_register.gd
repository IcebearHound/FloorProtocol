extends "res://scripts/campaign/residential_mesh.gd"
## Cast-iron body, compression fittings and a porcelain face. Built in the
## porch's local coordinates, so scene relayouts move the whole assembly.
const Paper=preload("res://scripts/campaign/meter_record.gd")
const Type=preload("res://scripts/registry_skin.gd")
const PATINA=preload("res://assets/fieldwork/old_brass.png")
const OIL=preload("res://assets/fieldwork/foyer_oil.png")
const FACE=Basis(Vector3.RIGHT,PI*.5)
# The siding is at 5.251 m. Seat the compression collars against it;
# the backboard, seals and pipe clamps must sit outside that plane.
const MOUNT=Vector3(-2.593,1.339,5.341)
const RUST=Color("be4a30")
const COAT=Color("579c94")
const BLACK=Color("1a2224")
const ALLOY=Color("ffe8c5")
const ZINC=Color("d2dbce")
const DARK=Color("52534f")
var assembly: Node3D
var impeller: MeshInstance3D
var number: Label3D
var decimal: Label3D

func surface(finish: int) -> StandardMaterial3D:
	var m=super.surface(finish)
	if finish in [METAL,PAINT]:
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*(4.75 if finish==METAL else 2.)
		m.albedo_texture=PATINA if finish==METAL else OIL
		m.albedo_color=Color(1.25,1.53,1.92) if finish==METAL else Color(2.21,1.47,1.28)
		m.roughness=.42 if finish==METAL else .54
		m.metallic=.49 if finish==METAL else .22
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func install(home: Node3D):
	assembly=Node3D.new()
	assembly.name="A02WaterRegister"; home.add_child(assembly)
	assembly.position=MOUNT
	for sign_x in [-1.,1.]: union_pipe(sign_x)
	housing()
	hand_wheel(Vector3(-.251,-.287,.04))
	var shell=mount(assembly,"Foundry",1,28)
	shell.set_meta("home_exterior",true)
	var small=preload("res://scripts/campaign/residential_mesh.gd").new()
	for blade in 8:
		var spin=Basis(Vector3.BACK,TAU*blade/8.)
		small.box(spin*Vector3(.009,0.,0.),Vector3(.014,.004,.0035),RUST,GLAZE,spin.rotated(Vector3.BACK,.21))
	small.rod(Vector3.ZERO,Vector3.BACK*.0031,.005,BLACK,GLAZE,14)
	impeller=small.mount(assembly,"FlowStar",1,7.5)
	impeller.position=Vector3(-.024,-.045,.113)
	impeller.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	number=print_face("BlackRollers","",Vector2(-.015,.01),.00077,42,Color("fbf5e2"))
	decimal=print_face("RedRoller","",Vector2(.058,.01),.00077,42,Color.WHITE)
	print_face("District","槐 荫 水 务",Vector2(.0,.052),.00037,32,Color("1f4542"),true)
	print_face("Unit","m³",Vector2(.027,-.046),.00063,32,BLACK)
	rotate_counter(0.)

func print_face(key: String,caption: String,at: Vector2,scale_px: float,pt: int,tint: Color,body=false) -> Label3D:
	var glyph=Label3D.new()
	glyph.text=caption; glyph.name=key
	glyph.font=Type.BODY if body else Type.INDEX
	glyph.pixel_size=scale_px
	glyph.font_size=pt; glyph.modulate=tint
	glyph.outline_size=0; glyph.shaded=true
	glyph.alpha_cut=Label3D.ALPHA_CUT_DISCARD
	glyph.position=Vector3(at.x,at.y,.114)
	glyph.visibility_range_end=6.5
	glyph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	assembly.add_child(glyph)
	return glyph

func read(view: Dictionary):
	if not is_instance_valid(number): return
	var seq=Paper.digits(view)
	number.text="%s  %s  %s  %s"%[seq[0],seq[1],seq[2],seq[3]]
	decimal.text=str(Paper.tenth(view))

func rotate_counter(t: float):
	# An intermittent tell: the red indicator rocks, but the register stays put.
	if is_instance_valid(impeller): impeller.rotation.z=.41+.88*sin(.7*t)+.06*sin(5.1*t)

func screw(at: Vector3,angle: float):
	rod(at,at+Vector3.BACK*.003,.005,ALLOY,METAL,10)
	box(at+Vector3.BACK*.0031,Vector3(.007,.00092,.0007),BLACK,GLAZE,Basis(Vector3.BACK,angle))

func housing():
	# A backboard against the siding, paint rim and through-bolts.
	soft(Vector3(0.,0.,-.063),Vector3(.397,.101,.411),.037,Color("4e625d"),PAINT,FACE)
	soft(Vector3(0.,0.,-.009),Vector3(.376,.01,.395),.029,Color("769e94"),PAINT,FACE)
	for x in [-.158,.158]:
		for y in [-.167,.167]:
			screw(Vector3(x,y,-.004),x*5.+y)
	turn(Vector3.ZERO,[Vector2(.0,-.071),Vector2(.124,-.071),Vector2(.14,-.057),Vector2(.144,.019),Vector2(.14,.06),Vector2(.133,.072),Vector2(.125,.075),Vector2(.12,.077),Vector2(.12,.0)],COAT,PAINT,48,FACE)
	turn(Vector3.ZERO,[Vector2(.141,.017),Vector2(.148,.027),Vector2(.148,.033),Vector2(.141,.035)],ZINC,METAL,48,FACE)
	turn(Vector3.ZERO,[Vector2(.117,.065),Vector2(.145,.068),Vector2(.15,.074),Vector2(.15,.09),Vector2(.145,.098),Vector2(.136,.098),Vector2(.133,.083)],DARK,PAINT,48,FACE)
	turn(Vector3.ZERO,[Vector2(.124,.091),Vector2(.14,.096),Vector2(.137,.11),Vector2(.133,.118),Vector2(.123,.122),Vector2(.113,.121),Vector2(.108,.117),Vector2(.108,.109)],ALLOY,METAL,56,FACE)
	turn(Vector3.ZERO,[Vector2(.116,.105),Vector2(.109,.116),Vector2(.106,.116),Vector2(.104,.109),Vector2(.08,.106)],BLACK,GLAZE,56,FACE)
	rod(Vector3.BACK*.103,Vector3.BACK*.109,.107,Color("ece3c9"),GLAZE,56)
	for i in 60:
		var spin=Basis(Vector3.BACK,-TAU*i/60.)
		var bold=i%5==0
		var center=spin*Vector3(0.,.095-.0025*int(bold),.1093)
		box(center,Vector3(.0026 if bold else .0012,.012 if bold else .006,.0004),BLACK,GLAZE,spin)
		if i%15==0: screw(spin*Vector3(0.,.127,.121),i*.23)
	soft(Vector3(0,.01,.110),Vector3(.154,.004,.045),.004,Color("967950"),METAL,FACE,.001)
	box(Vector3(-.014,.01,.112),Vector3(.114,.037,.002),Color("192022"),GLAZE)
	box(Vector3(.058,.01,.112),Vector3(.025,.037,.002),Color("ae3626"),GLAZE)
	box(Vector3(-.014,.025,.1132),Vector3(.114,.001,.0003),Color("5e6666"),GLAZE)
	rod(Vector3(-.024,-.045,.109),Vector3(-.024,-.045,.111),.018,Color("a99072"),METAL,24)
	# Frangible crimped lead tag hangs from the wire, not from the dial.
	sweep(PackedVector3Array([Vector3(.12,-.062,.077),Vector3(.158,-.1,.072),Vector3(.158,-.155,.055),Vector3(.143,-.171,.046),Vector3(.137,-.169,.046),Vector3(.171,-.108,.063),Vector3(.188,-.039,.018)]),.0017,RUST,GLAZE,7)
	rod(Vector3(.143,-.17,.037),Vector3(.143,-.17,.051),.016,ZINC,METAL,16)
	box(Vector3(.143,-.17,.052),Vector3(.014,.004,.001),DARK,GLAZE,Basis(Vector3.BACK,-.54))

func union_pipe(dir: float):
	var x=.251*dir
	var bend=PackedVector3Array([Vector3(.129*dir,0.,0.),Vector3(.2*dir,0.,0.)])
	for i in 7:
		var t=PI*.5*i/6.
		bend.append(Vector3((.216+.035*sin(t))*dir,.035*(cos(t)-1.),0.))
	for i in 7:
		var t=PI*.5*i/6.
		bend.append(Vector3(x,-.658-.048*sin(t),-.048*(1.-cos(t))))
	bend.append(Vector3(x,-.706,-.156))
	sweep(bend,.023,Color("62827b"),PAINT,14)
	rod(Vector3(x,-.706,-.101),Vector3(x,-.706,-.012),.042,DARK,METAL,20)
	rod(Vector3(x,-.706,-.02),Vector3(x,-.706,-.014),.045,ALLOY,METAL,20)
	var axis=Basis(Vector3.BACK,-PI*.5*dir)
	for j in 2:
		turn(Vector3(dir*(.143+.055*j),0,0),[Vector2(.022,0),Vector2(.039,.003),Vector2(.043,.008),Vector2(.043,.022),Vector2(.036,.027),Vector2(.022,.027)],ALLOY,METAL,6,axis)
	turn(Vector3(.158*dir,0.,0.),[Vector2(.033,0),Vector2(.036,.004),Vector2(.036,.034),Vector2(.033,.044)],COAT,PAINT,18,axis)
	for i in 5:
		var d=.17+i*.0049
		rod(Vector3(dir*d,0.,0.),Vector3(dir*(d+.0021),0.,0.),.037,ALLOY,METAL,16)
	for y in [-.093,-.438,-.612]:
		box(Vector3(x,y,-.045),Vector3(.092,.021,.117),Color("464b47"),METAL)
		rod(Vector3(x,y-.012,0.),Vector3(x,y+.012,0.),.031,ALLOY,METAL,16)
		for side in [-.036,.036]: screw(Vector3(x+side,y,.0138),y*7.)

func hand_wheel(at: Vector3):
	rod(at-Vector3.BACK*.04,at+Vector3.BACK*.083,.018,ALLOY,METAL)
	rod(at-Vector3.BACK*.008,at+Vector3.BACK*.035,.029,ALLOY,METAL,6)
	var hub=at+Vector3.BACK*.064
	var shape=PackedVector3Array()
	for i in 49:
		var a=i*TAU/48.
		var arm=Vector3(cos(a),sin(a),0.)
		shape.append(hub+arm*(.073+.005*cos(6.*a)))
		if i<48 and i%12==0: rod(hub,hub+arm*.073,.0056,RUST,GLAZE)
	sweep(shape,.009,RUST,GLAZE,9)
	rod(hub,hub+Vector3.BACK*.015,.013,ALLOY,METAL,6)

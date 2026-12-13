extends RefCounted
## +Z is the reading side. The mount plane is 25 mm below the interaction
## anchor. The centre rest clears the rear camera island on the actual phone.
const Craft=preload("res://scripts/campaign/residential_mesh.gd")
const LAYER=preload("res://scripts/campaign/home_lighting.gd").LAYER
const PHONE_Y=.01525
const GRAPHITE=Color("30393a")
const BRONZE=Color("d4af7e")
const RUBBER=Color("1d2628")

static func body():
	var b=Craft.new()
	b.turn(Vector3.ZERO,[Vector2(0,-.025),Vector2(.111,-.025),Vector2(.116,-.021),Vector2(.116,-.017)],RUBBER,b.PAINT,64)
	b.turn(Vector3.ZERO,[Vector2(.11,-.019),Vector2(.126,-.016),Vector2(.13,-.012),Vector2(.13,-.004),Vector2(.125,.003),Vector2(.116,.005),Vector2(0,.005)],GRAPHITE,b.METAL,80)
	b.turn(Vector3.ZERO,[Vector2(.1302,-.01),Vector2(.1302,-.007)],BRONZE,b.METAL,80)
	b.turn(Vector3.ZERO,[Vector2(.098,.004),Vector2(.096,.007),Vector2(0,.007)],Color("849094"),b.CLOTH,64)
	b.turn(Vector3.ZERO,[Vector2(.052,.007),Vector2(.05,.012),Vector2(0,.012)],RUBBER,b.PAINT,48)
	# Flush brass induction mark and an inset for the status display.
	b.soft(Vector3(0,-.006,.126),Vector3(.087,.021,.016),.005,RUBBER)
	for side in [-1,1]:
		b.rod(Vector3(side*.036,-.006,.133),Vector3(side*.036,-.006,.1344),.0016,BRONZE)
	b.turn(Vector3.ZERO,[Vector2(.043,.0123),Vector2(.041,.0123)],BRONZE,b.METAL,48)
	b.use(b.METAL)
	var start=b.count
	for p in [Vector2(.009,-.028),Vector2(-.019,.003),Vector2(-.002,.003),Vector2(.019,-.004),Vector2(.002,-.004),Vector2(-.01,.028)]:
		b.point(Vector3(p.x,.0124,p.y),Vector3.UP,b.IVORY)
	b.tri(start,start+2,start+1); b.tri(start,start+4,start+2)
	b.tri(start+4,start+3,start+2); b.tri(start+3,start+5,start+2)
	for i in 48:
		if i in [0,1,2,46,47]: continue
		var rot=Basis(Vector3.UP,TAU*i/48)
		b.box(rot*Vector3(0,.0052,.102),Vector3(.0016,.00055,.007 if i%4==0 else .003),BRONZE,b.METAL,rot)
	# Keyed rear plug, strain relief and cable through a lined eyelet.
	b.soft(Vector3(0,-.010,-.138),Vector3(.022,.012,.03),.004,RUBBER)
	b.rod(Vector3(0,-.010,-.148),Vector3(0,-.010,-.164),.006,GRAPHITE,b.PAINT)
	for z in [-.151,-.155,-.159]: b.rod(Vector3(0,-.01,z),Vector3(0,-.01,z-.002),.0066,BRONZE)
	b.tube([Vector3(0,-.01,-.163),Vector3(0,-.01,-.174),Vector3(.005,-.013,-.184),Vector3(.014,-.018,-.19),Vector3(.019,-.025,-.191)],.0036,RUBBER,b.PAINT)
	b.turn(Vector3(.019,-.025,-.191),[Vector2(.012,0),Vector2(.01,.002),Vector2(.004,.002)],BRONZE,b.METAL)
	return b.bake()

static func mount():
	var b=Craft.new()
	# A radiused extension on a pair of gussets, clear of the top drawer.
	b.soft(Vector3(0,-.043,.006),Vector3(.344,.036,.303),.031,Color("efb27b"),b.WOOD)
	b.soft(Vector3(0,-.063,.006),Vector3(.332,.006,.29),.028,BRONZE,b.METAL)
	for side in [-1,1]:
		var x=side*.122
		b.box(Vector3(x,-.075,-.009),Vector3(.018,.018,.245),GRAPHITE,b.METAL)
		b.rod(Vector3(x,-.080,.067),Vector3(x,-.184,-.132),.009,BRONZE)
		b.box(Vector3(x,-.131,-.13),Vector3(.025,.146,.012),GRAPHITE,b.METAL)
	return b.bake()

static func setup(dock: Area3D,index: int,disc: Mesh,shelf: Mesh) -> Dictionary:
	var surface=MeshInstance3D.new()
	surface.mesh=disc; surface.name="InductionPad"; surface.layers=LAYER
	dock.add_child(surface)
	if index!=3:
		var support=MeshInstance3D.new()
		support.name="BedsideWing"; support.mesh=shelf; support.layers=LAYER
		dock.add_child(support)
	var ring=MeshInstance3D.new()
	var torus=TorusMesh.new()
	torus.inner_radius=.110; torus.outer_radius=.115; torus.rings=64; torus.ring_segments=8
	ring.mesh=torus; ring.position.y=.0048; ring.name="LightPipe"; ring.layers=LAYER
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override=mat; dock.add_child(ring)
	var label=Label3D.new()
	label.name="Readout"; label.font_size=48; label.pixel_size=.00031
	label.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf"); label.outline_size=0
	label.visibility_range_end=3.; label.double_sided=false; label.layers=LAYER
	label.position=Vector3(0,-.006,.1346)
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dock.add_child(label)
	return {"node":dock,"ring":ring,"label":label}

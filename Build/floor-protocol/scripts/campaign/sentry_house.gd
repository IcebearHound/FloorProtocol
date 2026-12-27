extends "res://scripts/campaign/casting_surface.gd"
## A09: the outside queue faces -Z. Keep the original glazing, swing,
## floor and navigation; build in the gatekeeper's local frame (V6 / V8).
const TILE=preload("res://assets/sentry/ceramic.png")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const VENEER=11
const FOREST=Color("234546")
const INSIDE=Color("324043")
const PORCELAIN=Color("fef3ca")
const PAPER=Vector3(.087,1.64,-2.775)
const SIZE=Vector2(.656,.984)
const FRONT=Basis(Vector3.UP,PI)
var letters=SurfaceTool.new()

static func install(booth: Node3D):
	if booth.has_node("SentryTrim"): return
	var group=new()
	group.letters.begin(Mesh.PRIMITIVE_TRIANGLES)
	group.fascia()
	group.windows()
	group.apron()
	var trim=group.mount(booth,"SentryTrim",1,64.)
	var paint=StandardMaterial3D.new()
	paint.albedo_color=PORCELAIN
	paint.roughness=.39
	paint.emission_enabled=true
	paint.emission=Color("f2cd86")
	paint.emission_energy_multiplier=.24
	group.letters.set_material(paint)
	group.letters.commit(trim.mesh)
	var counter=new()
	counter.late_shift()
	counter.noticeboard()
	counter.mount(booth,"LastWatch",1,19.)
	var leaf=booth.get_node_or_null("ServiceDoor/SideLeaf")
	if leaf:
		var grip=new()
		grip.push_bars()
		grip.mount(leaf,"Escutcheons",1,16.)

func surface(finish: int) -> StandardMaterial3D:
	if finish!=VENEER: return super.surface(finish)
	var m=StandardMaterial3D.new()
	m.albedo_texture=TILE
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.34
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	return m

func lift_letters(at: Vector3,word: String,height: float,depth: float):
	var glyph=TextMesh.new()
	glyph.font=FONT
	glyph.font_size=56
	glyph.pixel_size=height/56.
	glyph.depth=depth
	glyph.text=word
	letters.append_from(glyph,0,pose*Transform3D(Basis.IDENTITY,at-glyph.get_aabb().get_center()))

func fascia():
	# Two setbacks in the source: a zinc drip lip on the higher roof
	# and the projecting canopy towards the actual side door.
	pose=Transform3D(FRONT,Vector3(.6905,3.225,-3.216))
	casting(Vector3(0,0,.031),Vector3(5.17,.46,.079),.028,ZINC,SHADE)
	casting(Vector3(0,0,.075),Vector3(5.114,.412,.028),.021,PAINT,FOREST)
	for side in [-1,1]:
		box(Vector3(0,side*.17,.09),Vector3(4.986,.008,.005),PORCELAIN)
		for x in [1.22,1.30]:
			box(Vector3(x*side,0,.091),Vector3(.011,.22,.007),LIGHT,COPPER)
		for x in [1.868,2.02,2.175]:
			box(Vector3(x*side,0,.094),Vector3(.055,.148,.015),LIGHT,ZINC,Basis(Vector3.BACK,-.39))
	for i in 3:
		lift_letters(Vector3(-.893+.43*i,0,.112),"槐荫里"[i],.267,.042)
	lift_letters(Vector3(.583,0,.11),"南 门",.215,.036)
	box(Vector3(.138,0,.091),Vector3(.011,.213,.009),PORCELAIN)
	pose=Transform3D(FRONT,Vector3(-2.024,2.80,-3.488))
	casting(Vector3(0,0,.019),Vector3(3.395,.401,.06),.023,ZINC)
	casting(Vector3(0,0,.051),Vector3(3.347,.361,.029),.014,PAINT,INSIDE)
	for i in 3:
		lift_letters(Vector3(-.508+.287*i,0,.079),"值班室"[i],.191,.03)
	box(Vector3(.462,0,.079),Vector3(.258,.024,.028),PORCELAIN)
	for s in [-1,1]:
		box(Vector3(.568,.045*s,.079),Vector3(.145,.024,.028),PORCELAIN,PAINT,Basis(Vector3.BACK,-.72*s))
	for i in 2:
		box(Vector3(0,.155*(1-i*2),.066),Vector3(3.19,.006,.005),PORCELAIN)
	# Folded soffit and baffles. The stripe is recessed rather than painted.
	pose=Transform3D(FRONT,Vector3(.693,2.994,-2.981))
	box(Vector3.ZERO,Vector3(3.76,.024,.414),INSIDE)
	for i in 22:
		box(Vector3(-1.81+.172*i,-.025,0),Vector3(.047,.04,.39),SHADE,ZINC)
	pose=Transform3D.IDENTITY

func windows():
	# The front has two recesses, 900 and 1500 mm, with fixed glass 200 mm
	# behind the stone. Leave a clear eye line across the booth.
	for span in [Vector2(-.985,.9),Vector2(1.263,1.5)]:
		var w=span.y
		pose=Transform3D(FRONT,Vector3(span.x,0,-2.631))
		box(Vector3(0,2.788,0),Vector3(w,.418,.161),INSIDE)
		for i in 6:
			box(Vector3(0,2.626+i*.061,.085),Vector3(w-.028,.019,.063),SHADE,ZINC,Basis(Vector3.RIGHT,.514))
		for side in [-1,1]:
			var jamb=Vector3(side*(w*.5-.027),1.704,0)
			box(jamb,Vector3(.054,1.763,.134),INSIDE)
			box(jamb+Vector3(0,0,.067),Vector3(.035,1.757,.016),LIGHT,ZINC)
		for y in [.861,2.243,2.56]:
			box(Vector3(0,y,0),Vector3(w-.106,.056,.126),INSIDE)
			box(Vector3(0,y,.065),Vector3(w-.109,.024,.012),LIGHT,ZINC)
		if w>1.:
			box(Vector3(0,1.554,0),Vector3(.058,1.347,.116),FOREST)
			box(Vector3(0,1.554,.058),Vector3(.027,1.347,.017),LIGHT,ZINC)
			for i in 6:
				var drag=i*.036
				box(Vector3(0,2.464-drag,-.126),Vector3(w-.08,.012,.055),PORCELAIN,PAINT,Basis(Vector3.RIGHT,.72))
		# Stool inside the reveals and a projecting, sloped rain sill.
		soft(Vector3(0,.808,.027),Vector3(w+.054,.068,.29),.014,IVORY,ZINC,Basis(Vector3.RIGHT,.038))
		box(Vector3(0,.754,.126),Vector3(w,.034,.022),INSIDE)
	pose=Transform3D.IDENTITY

func apron():
	# Level against the public path, not the local grade of the office.
	# Do not bridge across the projecting south pier or the side entrance.
	skirting(Vector3(1.239,0,-2.75),3.148,PI)
	skirting(Vector3(-1.211,0,-2.75),1.352,PI)
	skirting(Vector3(-.435,0,-3.489),.205,PI)
	for side in [-1,1]:
		skirting(Vector3(-.435+side*.101,0,-3.119),.741,side*PI*.5)
	skirting(Vector3(-1.887,0,-1.297),2.903,-PI*.5)
	skirting(Vector3(2.813,0,-1.253),2.993,PI*.5)
	# A downpipe held away from the return, with pressed two-piece clips.
	pose=Transform3D(FRONT,Vector3(2.645,0,-2.826))
	rod(Vector3(0,.122,0),Vector3(0,3.09,0),.042,LIGHT,ZINC,14)
	for h in [.225,1.24,2.73]:
		rod(Vector3(0,h,0),Vector3(0,h+.046,0),.051,INSIDE,PAINT,14)
		box(Vector3(0,h+.023,-.044),Vector3(.187,.038,.076),INSIDE)
		for s in [-1,1]:
			rod(Vector3(.074*s,h+.023,-.012),Vector3(.074*s,h+.023,.001),.011,LIGHT,ZINC,6)
	pose=Transform3D.IDENTITY

func skirting(at: Vector3,width: float,yaw: float):
	pose=Transform3D(Basis(Vector3.UP,yaw),at)
	box(Vector3(0,.44,-.006),Vector3(width,.671,.04),FOREST)
	box(Vector3(0,.119,.007),Vector3(width,.071,.051),INSIDE)
	box(Vector3(0,.769,.019),Vector3(width,.032,.062),SHADE,ZINC)
	use(VENEER)
	var k=count
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2.RIGHT,Vector2.ONE]:
		tool.set_uv(Vector2(uv.x*width/.703,.007+uv.y*.88))
		point(Vector3((uv.x-.5)*width,.755-uv.y*.602,.015),Vector3.BACK,Color.WHITE)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func late_shift():
	pose=Transform3D(FRONT,Vector3(1.263,.846,-2.443))
	soft(Vector3(0,-.025,0),Vector3(1.48,.05,.21),.012,Color("98774f"),WOOD)
	# The lid of the enamel mug was set down with the tea still in it.
	var cup=Vector3(-.387,.0,.006)
	turn(cup,[Vector2(0,0),Vector2(.051,0),Vector2(.055,.006),Vector2(.057,.117),
		Vector2(.054,.121),Vector2(.051,.115),Vector2(.049,.015),Vector2(0,.015)],IVORY,GLAZE)
	turn(cup,[Vector2(.056,.114),Vector2(.059,.118),Vector2(.058,.122),Vector2(.052,.124),Vector2(.051,.116)],FOREST)
	turn(cup,[Vector2(0,.088),Vector2(.052,.088)],Color("633519"),GLAZE)
	var arc=PackedVector3Array()
	for i in 15:
		var a=PI*(i/14.-.5)
		arc.append(cup+Vector3(.054+.041*cos(a),.061+.041*sin(a),0))
	sweep(arc,.007,IVORY,GLAZE,8)
	var lid=cup+Vector3(-.146,0,-.013)
	turn(lid,[Vector2(.064,0),Vector2(.064,.008),Vector2(.046,.019),Vector2(.008,.021),
		Vector2(.009,.029),Vector2(.018,.033),Vector2(.018,.04),Vector2(0,.04)],IVORY,GLAZE)
	var logbook=Basis(Vector3.UP,.104)
	soft(Vector3(.18,.021,0),Vector3(.289,.04,.172),.005,IVORY,PAINT,logbook)
	soft(Vector3(.18,.043,0),Vector3(.294,.005,.177),.004,Color("894332"),PAINT,logbook)
	box(Vector3(.18,.0465,.014),Vector3(.128,.002,.074),IVORY,PAINT,logbook)
	rod(Vector3(.103,.052,-.07),Vector3(.221,.052,.065),.006,INSIDE)
	pose=Transform3D.IDENTITY

func noticeboard():
	pose=Transform3D(FRONT,PAPER)
	casting(Vector3(0,0,-.015),Vector3(.742,1.066,.03),.024,ZINC)
	casting(Vector3(0,0,-.003),Vector3(.701,1.027,.006),.012,PAINT,FOREST)
	for side in [-1,1]:
		for top in [-1,1]:
			stud(Vector3(side*.351,top*.513,0),.72)
	pose=Transform3D.IDENTITY

func push_bars():
	# Sleeve the two original square pulls. Everything follows the operable
	# leaf, even when the jamb stays interactive on its second hit shape.
	for side in [-1,1]:
		for y in [1.077,1.483]:
			rod(Vector3(1.2,y,.024*side),Vector3(1.2,y,.041*side),.045,SHADE,ZINC,18)
			rod(Vector3(1.2,y,.04*side),Vector3(1.2,y,.101*side),.018,LIGHT,ZINC,14)
		rod(Vector3(1.2,1.02,.10*side),Vector3(1.2,1.54,.10*side),.03,SHADE,ZINC,18)
		rod(Vector3(1.2,1.143,.10*side),Vector3(1.2,1.417,.10*side),.032,FOREST,PAINT,18)
		for y in [1.135,1.417]:
			rod(Vector3(1.2,y,.10*side),Vector3(1.2,y+.008,.10*side),.033,LIGHT,COPPER,18)

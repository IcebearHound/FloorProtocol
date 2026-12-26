extends "res://scripts/campaign/casting_surface.gd"
## A01, public side of the actual 101 hinge. Looking at the door, +X goes
## toward the lift; +Z goes into the hall. Nothing here owns an interaction.
const SEA=Color("39766d")
const SEAL=Color("a93325")
const IVORY_GLAZE=Color("eee1bd")
const WIRE=Color("654836")
const FOLIAGE=preload("res://scripts/campaign/ink_bay.gd")
const STONE=preload("res://shaders/landing_stone.gdshader")
enum { PORCELAIN=11, SWALLOW, LABEL, PATINA, STAMP }
const PRINTS={
	PORCELAIN:preload("res://assets/fieldwork/jade_porcelain.png"),
	SWALLOW:preload("res://assets/fieldwork/returning_swallow.png"),
	LABEL:preload("res://assets/fieldwork/waybill.png"),
	PATINA:preload("res://assets/fieldwork/old_zinc.png"),
	STAMP:preload("res://assets/fieldwork/river_editions.png")
}

# Let the existing loading curtain yield between the heaviest mesh jobs.
# Until final assembly the builders are just data, so a cancelled load
# cannot leave a partly fitted frame or unparented nodes.
static func steps(frame: Node3D) -> Array:
	var fittings=new()
	var plant=FOLIAGE.new()
	var keepsake=new()
	var jobs=[]
	for work in [fittings.waist,fittings.mat,fittings.supply,fittings.rack,
		fittings.shoots.bind(plant),keepsake.knot]:
		jobs.append(fittings.build.bind(work))
	# Object-method callables hold only an ID. This final closure keeps
	# all three builders alive through the preceding budget boundaries.
	jobs.append(func(): fittings.install(frame,plant,keepsake))
	return jobs

var slices=PackedFloat32Array()

func build(work: Callable):
	var start=Time.get_ticks_usec()
	work.call()
	slices.append((Time.get_ticks_usec()-start)/1000.)

func install(frame: Node3D,plant,keepsake):
	var start=Time.get_ticks_usec()
	var layer=Node3D.new()
	layer.name="ReturnLanding"
	frame.add_child(layer)
	layer.position=Vector3(.75,0,0)
	# Plaster, lining and floor sit a few mm proud of the original surfaces.
	# Their batches, the working leaf, door number and clear width are intact.
	var walls=new()
	walls.stonework(layer)
	opal(layer)
	mount(layer,"DryingRack",1,18.)
	var stems=plant.mount(layer,"Cuttings",1,12.)
	for i in stems.mesh.get_surface_count():
		var dye=stems.mesh.surface_get_material(i)
		if dye.albedo_texture: dye.albedo_color=Color(1.71,1.58,1.24)
	keepsake.mount(frame.get_node("Door"),"SwallowKnot",1,14.)
	slices.append((Time.get_ticks_usec()-start)/1000.)
	layer.set_meta("fit_ms",slices)

func surface(finish: int) -> StandardMaterial3D:
	if finish<PORCELAIN: return super.surface(finish)
	var m=super.surface(PAINT)
	m.albedo_texture=PRINTS[finish]
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness=.32 if finish in [PORCELAIN,SWALLOW] else .85
	m.metallic_specular=.34
	if finish==LABEL: m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if finish==PATINA:
		m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*3.9
		m.albedo_color=Color(1.57,1.54,1.61); m.roughness=.52
	return m

func panel(at: Vector3,span: Vector2,finish: int,angle:=Basis.IDENTITY,crop:=Rect2(0,0,1,1),tint:=Color.WHITE):
	use(finish)
	var k=count
	for d in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
		tool.set_uv(crop.get_center()+d*crop.size*Vector2(.5,-.5))
		point(at+angle.x*span.x*.5*d.x+angle.y*span.y*.5*d.y,angle.z,tint)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func stonework(layer: Node3D):
	panel(Vector3(-2.22,2.40,.084),Vector2(2.84,2.71),PAINT)
	panel(Vector3(1.88,2.40,.084),Vector2(2.16,2.71),PAINT)
	panel(Vector3(0,3.166,.084),Vector2(1.60,1.178),PAINT)
	# Stop before the perpendicular unit. The brass landing strips and
	# original rubber mat stand above the 2 mm aggregate skim.
	panel(Vector3(-.332,.022,1.656),Vector2(6.596,3.148),METAL,Basis(Vector3.RIGHT,-PI*.5))
	var render=mount(layer,"Terrazzo",1,22.)
	render.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for face in 2:
		var finish=ShaderMaterial.new()
		finish.shader=STONE
		finish.set_shader_parameter("mineral",preload("res://assets/library/residential_surfaces/Concrete033_2K_Color.jpg"))
		finish.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
		finish.set_shader_parameter("oxide",preload("res://assets/fieldwork/old_zinc.png"))
		finish.set_shader_parameter("paving",face==1)
		render.mesh.surface_set_material(face,finish)

func tiles(start: Vector3,right: Vector3,span: float,n: int):
	var step_x=span/n
	var out=right.cross(Vector3.UP)
	var rot=Basis(right,Vector3.UP,out)
	for row in 5:
		for i in n:
			var u=absi(hash(Vector3i(i,row,n)))
			var slot=u%8+(8 if row<3 else 0)
			if slot==2 and u%3: slot=4
			var cell=Rect2((slot%4)*.25+.001,(slot>>2)*.25+.001,.248,.248)
			var at=start+right*(i+.5)*step_x+Vector3.UP*(.195+row*.19)
			var value=.986-(u%7)*.012-(.105 if row==0 else 0.)
			panel(at,Vector2(step_x,.19),PORCELAIN,rot,cell,Color(value,value,value))
	var middle=start+right*span*.5
	for y in [.098,.67,1.053]:
		box(middle+Vector3.UP*y,Vector3(span,.023,.017),SEA,GLAZE,rot)
		box(middle+Vector3.UP*(y+.004)+out*.0115,Vector3(span,.006,.006),Color("ac9570"),PAINT,rot)
	box(middle+Vector3.UP*.06,Vector3(span,.079,.012),Color("314841"),GLAZE,rot)

func waist():
	tiles(Vector3(-3.637,0,.104),Vector3.RIGHT,2.801,15)
	tiles(Vector3(.836,0,.104),Vector3.RIGHT,2.132,11)
	# The last segment follows the existing lift pocket, stopping short of
	# the call area and the opening; no false wall across the doors.
	tiles(Vector3(2.968,0,.104),Vector3.BACK,2.073,11)
	for x in [-3.634,-.836,.836,2.963]:
		box(Vector3(x,.571,.104),Vector3(.018,.97,.022),SEA,GLAZE)
	box(Vector3(2.969,.571,2.175),Vector3(.023,.97,.016),SEA,GLAZE)

func mat():
	# The old ridged rubber base carries a thin red-bordered jute insert.
	var at=Vector3(0,.038,.432)
	soft(at,Vector3(1.013,.006,.48),.024,Color("a57b57"),CLOTH)
	for side in [-1.,1.]:
		for stripe in 2:
			var gap=.023+stripe*.024
			var width=.018-.011*stripe
			var dye=SEAL if stripe==0 else IVORY_GLAZE
			box(at+Vector3((.502-gap)*side,.004,0),Vector3(width,.002,.466-gap*2),dye,CLOTH)
			box(at+Vector3(0,.004,(.233-gap)*side),Vector3(1.004-gap*2+width,.002,width),dye,CLOTH)
		for i in 26:
			var ends=Vector3(side*.513,.001,.426*(i/25.-.5))
			box(at+ends,Vector3(.043+.014*sin(i*3.98),.004,.009),Color("ccc19c"),CLOTH)

func supply():
	# The two painted risers disappear into the ceiling, clear of the
	# elevator plaque. Clips sit against the actual wall, not the wires.
	for x in [2.621,2.746]:
		var r=.033 if x<2.7 else .042
		var axis=Vector3(x,0,.178)
		rod(axis+Vector3.UP*.022,axis+Vector3.UP*3.76,r,Color("92977e"),PAINT,14)
		for y in [.135,.936,1.114,2.834,3.623]:
			var p=axis+Vector3.UP*y
			rod(p-Vector3.UP*.026,p+Vector3.UP*.026,r+.009,Color("778578"),ZINC,14)
			rod(p-Vector3.UP*.017,p+Vector3.UP*.017,r+.012,Color("adc1b1"),ZINC,14)
			box(p-Vector3.BACK*.03,Vector3(.048,.032,.128),WIRE,ZINC)
	var at=Vector3(2.054,2.193,.127)
	casting(at,Vector3(.379,.49,.09),.011,IRON)
	casting(at+Vector3.BACK*.053,Vector3(.377,.484,.026),.012,JADE,Color("e2e8cc"))
	for side in [-1.,1.]:
		stud(at+Vector3(.147*side,.194,.066))
		rod(at+Vector3(.085*side,.23,0),at+Vector3(.085*side,1.565,0),.016,SHADE,ZINC)
		for j in 4:
			var vent=at+Vector3(.069*side,-.169+.021*j,.067)
			box(vent,Vector3(.108,.009,.005),INK)
			box(vent+Vector3(0,.007,.003),Vector3(.113,.008,.008),SEA)
	casting(at+Vector3(.132,-.029,.07),Vector3(.042,.063,.018),.004,ZINC)
	rod(at+Vector3(.132,-.029,.069),at+Vector3(.132,-.029,.088),.012,LIGHT,COPPER,12)
	sweep(PackedVector3Array([Vector3(2.054,2.416,.106),Vector3(2.054,3.058,.106),
		Vector3(2.02,3.105,.106),Vector3(1.98,3.121,.106),Vector3(-1.175,3.121,.106),
		Vector3(-1.224,3.104,.106),Vector3(-1.245,3.056,.106),Vector3(-1.245,2.649,.106)]),.013,LIGHT,ZINC)
	for x in [-.875,.28,1.649]:
		box(Vector3(x,3.121,.102),Vector3(.037,.092,.033),SHADE,ZINC)
		stud(Vector3(x,3.15,.119),.72)

# A failed hallway circuit can dim the light without changing its visibility.
class BracketLight extends SpotLight3D:
	var shade: StandardMaterial3D
	var last=-1.
	func _process(_dt: float):
		var power=light_energy if is_visible_in_tree() else 0.
		if power==last: return
		last=power
		shade.emission_energy_multiplier=power*2.84

func opal(layer: Node3D):
	var at=Vector3(-1.245,2.628,.391)
	var upright=Vector3(at.x,at.y,.094)
	rod(upright,upright+Vector3.BACK*.043,.119,SHADE,IRON,24)
	rod(upright,upright+Vector3.BACK*.048,.081,SHADE,COPPER,24)
	sweep(PackedVector3Array([upright,upright+Vector3.BACK*.119,at+Vector3(0,0,-.046),at+Vector3(0,-.012,-.011),at-Vector3.UP*.04]),.022,LIGHT,ZINC)
	turn(at,[Vector2(.035,-.118),Vector2(.152,-.144),Vector2(.161,-.163),
		Vector2(.167,-.163),Vector2(.169,-.154),Vector2(.154,-.135),Vector2(.055,-.105),
		Vector2(.048,-.031),Vector2(.019,-.027)],LIGHT,JADE,28)
	rod(at-Vector3.UP*.165,at-Vector3.UP*.154,.165,LIGHT,COPPER,28)
	var bulb=new()
	bulb.turn(at,[Vector2(0,-.343),Vector2(.061,-.331),Vector2(.094,-.288),
		Vector2(.097,-.189),Vector2(.087,-.151)],IVORY_GLAZE,GLAZE,24)
	var globe=bulb.mount(layer,"MilkGlass")
	globe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 6:
		var r=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6.)
		sweep(PackedVector3Array([at+r*.12-Vector3.UP*.153,at+r*.119-Vector3.UP*.271,
			at+r*.096-Vector3.UP*.318,at+r*.056-Vector3.UP*.349,at-Vector3.UP*.354]),.004,SHADE,ZINC,6)
	rod(at-Vector3.UP*.354,at-Vector3.UP*.376,.034,SHADE,COPPER,12)
	var lamp=BracketLight.new()
	lamp.name="LandingLight"
	lamp.set_meta("circuit","hallway")
	lamp.shade=globe.mesh.surface_get_material(0)
	lamp.shade.emission_enabled=true
	lamp.shade.emission=Color("ffcc84")
	# Cast from just beyond the diffuser. Inside the cage the base nut
	# would project a much larger hard-edged silhouette onto the wall.
	lamp.position=at+Vector3(0,-.401,.063)
	lamp.basis=Basis.looking_at(Vector3(.10,-1.,-.12),Vector3.UP)
	lamp.spot_range=3.62; lamp.spot_angle=73.; lamp.spot_angle_attenuation=.53
	lamp.spot_attenuation=1.36; lamp.light_color=Color("ffd19e")
	lamp.light_energy=.55; lamp.light_specular=.37; lamp.light_size=.095; lamp.shadow_blur=1.52
	lamp.shadow_enabled=true; lamp.shadow_bias=.027; lamp.shadow_normal_bias=.57
	lamp.light_bake_mode=Light3D.BAKE_DISABLED
	lamp.distance_fade_enabled=true; lamp.distance_fade_begin=10.
	lamp.distance_fade_shadow=8.; lamp.distance_fade_length=4.
	layer.add_child(lamp)

func slip(at: Vector3,yaw: float,curl: float,inverted:=false):
	# The most recent slip was hurriedly put in upside down. Bend the
	# exposed end back toward the wall; these are old copies, not targets.
	use(LABEL)
	var rot=Basis(Vector3.BACK,yaw)
	for i in 8:
		var t=i/7.
		var n=rot*Vector3(0,2.*t*curl/.202,1.).normalized()
		for side in [1.,-1.]:
			var local=Vector3(side*.143,.196*(t-.5),-curl*t*t)
			var uv=Vector2(.5+.497*side,1.-t)
			tool.set_uv(Vector2.ONE-uv if inverted else uv)
			point(at+rot*local,n,IVORY_GLAZE)
		if i: join(count-4,2,false)

func envelope(at: Vector3):
	# Reuse one small local print as a postage stamp. The two broken rings
	# of the postmark cross from the ink onto the actual envelope.
	var saved=pose
	pose=Transform3D(Basis(Vector3.BACK,.115),at)
	panel(Vector3.ZERO,Vector2(.28,.24),LABEL,Basis.IDENTITY,Rect2(.13,.337,.85,.412),Color("ffefc4"))
	var seal=Vector3(.092,.078,.002)
	box(seal,Vector3(.056,.071,.002),IVORY)
	panel(seal+Vector3.BACK*.002,Vector2(.051,.066),STAMP,Basis.IDENTITY,Rect2(.502,.002,.494,.99))
	var ink=Color("644539")
	for r in [.023,.028]:
		var center=Vector3(.052,.076,.005)
		use(PAINT)
		for i in 33:
			var radial=Vector2.from_angle(TAU*i/32.+.05)
			for shift in [-.00072,.00072]:
				point(center+Vector3(radial.x,radial.y,0)*(r+shift),Vector3.BACK,ink)
			if i and i!=17 and i!=25:
				var k=count-4
				tri(k,k+2,k+1); tri(k+1,k+2,k+3)
	for y in [.071,.081]:
		box(Vector3(.052,y,.005),Vector3(.043,.0014,.0007),ink)
	for i in 6:
		var center=Vector3(-.115+i*.018,.094,.002)
		for side in [-1.,1.]:
			box(center+Vector3(.006*side,0,0),Vector3(.0015,.014,.0008),SEAL)
			box(center+Vector3(0,.007*side,0),Vector3(.013,.0015,.0008),SEAL)
	pose=saved

func rack():
	var at=Vector3(-1.678,1.412,.103)
	casting(at,Vector3(1.014,.32,.042),.022,ZINC,SHADE)
	casting(at+Vector3.BACK*.024,Vector3(.987,.295,.019),.021,IRON,Color("d0e6dd"))
	for side in [-1.,1.]:
		for y in [-.116,.116]: stud(at+Vector3(.464*side,y,.033))
	# A bent lip and three rows of round wire leave the mismatched old
	# waybills visible. None duplicates the current parcel number.
	var q=at+Vector3(.209,-.103,.035)
	casting(q+Vector3(0,0,.043),Vector3(.405,.019,.092),.009,ZINC)
	for row in 3:
		var line=q+Vector3.UP*(row*.036+.024)
		sweep(PackedVector3Array([line+Vector3(-.203,0,0),line+Vector3(-.203,0,.069),
			line+Vector3(-.19,0,.082),line+Vector3(.19,0,.082),
			line+Vector3(.203,0,.069),line+Vector3(.203,0,0)]),.005,LIGHT,COPPER)
	for i in 7:
		var pt=q+Vector3((i-3)*.059,.003,.085)
		rod(pt,pt+Vector3.UP*.094,.0037,LIGHT,ZINC,6)
	slip(q+Vector3(-.037,.127,.027),-.195,.019)
	envelope(q+Vector3(.039,.139,.045))
	slip(q+Vector3(-.015,.112,.068),-.063,.009,true)
	# A chipped tea tin, kept in service by two copper hoops.
	var tin=at+Vector3(-.231,-.091,.135)
	turn(tin,[Vector2(0,0),Vector2(.095,0),Vector2(.098,.179),Vector2(.093,.182),
		Vector2(.091,.163),Vector2(0,.163)],Color("b96048"),PATINA,24)
	for y in [.011,.056,.142,.181]:
		turn(tin,[Vector2(.097,y-.006),Vector2(.102,y),Vector2(.097,y+.006)],LIGHT,COPPER,24)
	rod(tin+Vector3.UP*.16,tin+Vector3.UP*.165,.092,Color("372719"),PAINT,20)
	use(SWALLOW)
	for i in 9:
		var radial=Vector3.BACK.rotated(Vector3.UP,(i-4)*.084)
		for sign_y in [-1.,1.]:
			tool.set_uv(Vector2(.009+i*.06,.249-sign_y*.24))
			point(tin+radial*.099+Vector3.UP*(.10+.033*sign_y),radial,IVORY)
		if i: join(count-4,2,false)
	for x in [-.067,.067]:
		rod(tin+Vector3(x,.045,-.066),tin+Vector3(x,.045,-.122),.013,SHADE,ZINC)
	var ring=at+Vector3(.312,-.14,.054)
	sweep(PackedVector3Array([ring-Vector3.BACK*.028,ring,ring+Vector3(.0,-.077,.02),ring+Vector3(.0,-.088,.043),
		ring+Vector3(.0,-.068,.069)]),.007,LIGHT,COPPER)
	braid(ring+Vector3(.0,-.075,.041))

func shoots(plant):
	var root=Vector3(-1.909,1.485,.238)
	for stem in 3:
		var here=root
		for i in 7:
			var a=i/6.
			var arch=Vector3(-.45*a,.72*a-.84*a*a,.045*sin(a*3.)) if stem==0 else Vector3(.187*a,.429*a,.021) if stem==1 else Vector3(-.244*a,.642*a-.20*a*a,-.023)
			var q=root+arch+Vector3(.011*cos(i*4.2+stem),.02,.015*sin(i*3.2))
			plant.rod(here,q,.005,Color("596233"),plant.PAINT,6)
			var sign_x=1 if i%2 else -1
			var aim=Basis(Vector3.UP,.175 if sign_x==1 else PI+.21)*Basis(Vector3.BACK,.89-.12*i)*Basis(Vector3.RIGHT,.91*sign_x)
			plant.leaf(q,aim,.178-.033*a,.052,.12-.027*a,Color("819744"))
			here=q

func braid(at: Vector3):
	var end=at+Vector3(-.027,-.466,.005)
	sweep(PackedVector3Array([at,at+Vector3(0,-.052,.013),end]),.006,Color("bb8a58"),PAINT)
	for i in 19:
		var p=at.lerp(end,.137+i*.045)
		var lean=.47+.28*sin(i*.94)
		# Flatten the peppers on the back of the string against the tile.
		if sin(i*2.42)<0: lean=minf(.26,lean)
		var rot=Basis(Vector3.UP,i*2.42)*Basis(Vector3.BACK,lean)
		var c=Color("b63121").lerp(Color("842717"),.45+.4*sin(i*9.1))
		var anchor=p-rot.y*.043
		rod(p,anchor,.006,Color("95814c"),PAINT,6)
		var size=.77+.18*cos(i*2.58)
		# Creases taper down to a curled tip rather than a turned cone.
		use(PATINA)
		for j in 8:
			var t=j/7.
			var radius=[.002,.010,.014,.017,.021,.024,.023,.004][j]
			var origin=Vector3(-.029*pow(1.-t,3),-.182*(1.-t),.012*cos(t*2.8+i)*(1.-t))
			for k in 8:
				var angle=k*TAU/8.
				var dir=Vector3(cos(angle),0,sin(angle))
				var r=radius*(1.+.17*sin(k*3.+j*.53+i))
				var norm=Vector3(dir.x,.55 if j>5 else -.18,dir.z)
				point(anchor+rot*(origin+dir*r)*size,rot*norm,c.darkened(.18*absf(cos(k*2.+i))))
			if j: join(count-16,8)

func knot():
	# This small embroidered hoop goes with the leaf. Its hook is above
	# the peephole, not across the jamb. Two swallows, one on the tea tin.
	var a=Vector3(.75,2.021,.075)
	var top=a+Vector3(0,.247,-.009)
	stud(top-Vector3.BACK*.022,1.8)
	for side in [-1.,1.]:
		var k=a+Vector3(.096*side,.133,-.011)
		rod(top,k,.004,SEAL,PAINT,7)
	var bottom=a-Vector3.UP*.168
	rod(bottom,bottom-Vector3.UP*.105,.005,SEAL,PAINT,8)
	for j in 2:
		turn(bottom-Vector3.UP*(.022+.059*j),[Vector2(.002,-.014),Vector2(.014,-.008),Vector2(.015,.006),Vector2(.004,.015)],SEAL if j else LIGHT,PAINT if j else COPPER,12)
	for i in 12:
		var v=Vector3(cos(TAU*i/12.),0,sin(TAU*i/12.))
		rod(bottom+v*.006-Vector3.UP*.092,bottom+v*.017-Vector3.UP*(.208+.008*cos(i)),.003,SEAL,PAINT,5)
	turn(a,[Vector2(.153,-.018),Vector2(.164,-.018),Vector2(.173,-.011),
		Vector2(.173,.004),Vector2(.164,.008),Vector2(.152,.004),Vector2(.152,-.018)],SEAL,PAINT,40,FACE)
	turn(a,[Vector2(.159,.006),Vector2(.157,.006),Vector2(.153,.004)],LIGHT,COPPER,40,FACE)
	use(SWALLOW)
	for i in 41:
		var uv=Vector2.from_angle(i*TAU/40.)
		tool.set_uv(Vector2(.75,.25)+uv*Vector2(.246,-.246))
		point(a+Vector3(uv.x,uv.y,0)*.155,Vector3.BACK,IVORY_GLAZE)
	cap(count-41,41,false)

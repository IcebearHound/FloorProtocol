extends "res://scripts/campaign/casting_surface.gd"
## The porch was once an employee house. Keep the small green-and-brass
## joinery on the window rack, water fittings and two repaired knee braces.
## All dimensions use HouseA's floor datum, not the origin of imported A02.
const BOARDS=preload("res://shaders/river_clapboard.gdshader")
const STONE=preload("res://shaders/threshold.gdshader")
const Bay=preload("res://scripts/campaign/ink_bay.gd")
const TEAL=Color("62998e")
const SALT=Color("cdd2bc")
const BRONZE=Color("e4c292")
const CLAY=Color("e49664")
const RUB=Color("825e49")
const DARK=Color("302e2b")

static func install(home: Node3D,visual: Node3D):
	if home.has_node("RainGallery"): return
	var kit=new()
	kit.preserve_cladding(home,visual)
	kit.rainwater()
	kit.portico()
	kit.shelves()
	var shell=kit.mount(home,"RainGallery",1,44.)
	shell.set_meta("home_exterior",true)
	shell.set_meta("optical_only",true)
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plant=Bay.new()
	kit.window_box(plant)
	var vines=plant.mount(shell,"WinterVine",1,26.)
	vines.set_meta("optical_only",true)
	vines.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func preserve_cladding(home: Node3D,visual: Node3D,quarters=false):
	# HomeLighting has already separated the outside from the plaster.
	# Override only these two scans. Never edit the shared street prefab.
	var coatings={}
	var parts=["Home_016/OutdoorShell","Home_004/OutdoorShell","Home_001","Home_005","Home_016","Home","Home/OutdoorShell"]
	if quarters: parts.append("Home_004")
	for name in parts:
		var part=visual.get_node_or_null(name) as MeshInstance3D
		if not part or not part.mesh: continue
		for index in part.mesh.get_surface_count():
			var raw=part.get_active_material(index) as StandardMaterial3D
			if not raw or not raw.albedo_texture: continue
			var file=raw.albedo_texture.resource_path
			var landing=name=="Home_016" and file=="res://huaiyin_v6/assets/house/ConcreteBare.jpg"
			if not landing and file!="res://huaiyin_v6/assets/house/WoodPlanks.jpg": continue
			if not coatings.has(file):
				var skin=ShaderMaterial.new()
				skin.resource_name=raw.resource_name
				skin.shader=STONE if landing else BOARDS
				skin.set_shader_parameter("home",home.global_position)
				if landing:
					skin.set_shader_parameter("cast_stone",raw.albedo_texture)
					skin.set_shader_parameter("roughcast",Surfaces.PLASTER)
					skin.set_shader_parameter("chips",preload("res://assets/forecourt/concrete.png"))
					skin.set_shader_parameter("salts",preload("res://assets/fieldwork/old_zinc.png"))
				else:
					skin.set_shader_parameter("boards",raw.albedo_texture)
					skin.set_shader_parameter("ash",preload("res://assets/fieldwork/ash.png"))
					skin.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
					skin.set_shader_parameter("fibres",Surfaces.OAK)
					if quarters:
						skin.set_shader_parameter("lodgings",true)
						skin.set_shader_parameter("stamp",preload("res://assets/threshold_lane/river_press.res"))
				coatings[file]=skin
			part.set_surface_override_material(index,coatings[file])
	home.set_meta("rain_finishes",coatings.values())

func rainwater():
	# Garage eaves fall 22 mm towards the left hopper.
	sweep(PackedVector3Array([Vector3(-7.938,3.644,5.535),Vector3(-2.809,3.666,5.535)]),.081,SALT,ZINC,14)
	for lip in [-1.,1.]:
		var offset=Vector3(.0,.033,.071*lip)
		rod(Vector3(-7.947,3.644,5.535)+offset,Vector3(-2.804,3.666,5.535)+offset,.013,BRONZE,COPPER)
	for i in 7:
		var a=Vector3(-7.866+.819*i,3.644+.00345*i,5.535)
		rod(a-Vector3.RIGHT*.023,a+Vector3.RIGHT*.023,.09,TEAL,ZINC,16)
		box(a+Vector3(0,-.015,-.087),Vector3(.029,.06,.163),TEAL,ZINC)
	# Both elbows lead to existing eaves. Stop at the paving; there is no
	# new collider or interactive drain in the path of the garage release.
	var left=Vector3(-7.56,0,5.354)
	var right=Vector3(5.79,0,7.635)
	for foot in [left,right]:
		var side=-1. if foot==left else 1.
		var throat=Vector3(0,3.563,.18) if side<0 else Vector3(.425,3.672,.061)
		var axis=Basis.IDENTITY if side<0 else Basis(Vector3.UP,.44)
		var path=PackedVector3Array([foot+Vector3.UP*.192+axis*Vector3.BACK*.119,
			foot+Vector3.UP*.257+axis*Vector3.BACK*.032,foot+Vector3.UP*.318,
			foot+Vector3.UP*3.153,foot+Vector3.UP*3.205+throat*Vector3(.14,0,.14),
			foot+Vector3.UP*3.432+throat*Vector3(.9,0,.9),foot+throat])
		sweep(path,.051,SALT,ZINC,16)
		for y in [.321,1.754,3.112]:
			var at=foot+Vector3.UP*y
			rod(at-Vector3.UP*.027,at+Vector3.UP*.027,.061,BRONZE,COPPER,16)
			box(at+Vector3.FORWARD*.066,Vector3(.212,.038,.074),TEAL,ZINC)
			for dx in [-.087,.087]: stud(at+Vector3(dx,0,-.028),.85)
		turn(foot+throat,[Vector2(.054,-.143),Vector2(.062,-.13),Vector2(.062,-.091),Vector2(.095,.008),Vector2(.099,.022),Vector2(.099,.058)],TEAL,ZINC,14)
		var mouth=path[0]
		var forward=mouth.direction_to(path[1])
		rod(mouth-.008*forward,mouth+.022*forward,.058,SALT,ZINC,16)
		rod(mouth-.011*forward,mouth-.009*forward,.048,DARK,RUBBER,16)
	# The low-voltage feed terminates behind the foyer camera.
	sweep(PackedVector3Array([Vector3(-5.318,3.22,5.24),Vector3(-5.318,3.223,5.302),
		Vector3(-5.27,3.316,5.31),Vector3(-4.85,3.326,5.31),Vector3(-3.43,3.308,5.312),
		Vector3(-2.71,3.329,5.31),Vector3(-2.18,3.315,5.31),Vector3(-1.778,3.32,5.327)]),.012,IVORY,RUBBER)
	for x in [-5.245,-4.25,-3.7,-3.21,-2.727,-2.21]:
		box(Vector3(x,3.319,5.288),Vector3(.024,.054,.084),SALT,ZINC)
		stud(Vector3(x,3.319,5.331),.64)
	casting(Vector3(-3.309,3.315,5.302),Vector3(.262,.194,.11),.018,ZINC)
	casting(Vector3(-3.309,3.315,5.36),Vector3(.279,.209,.017),.019,JADE)
	for i in 5: box(Vector3(-3.31,3.344-.013*i,5.371),Vector3(.117,.004,.009),BRONZE,ZINC)
	for side in [-1.,1.]:
		for y in [3.239,3.391]: stud(Vector3(-3.309+.112*side,y,5.371),.62)

func portico():
	var canopy=Vector3(-1.631,3.703,8.658)
	box(canopy,Vector3(2.395,.089,.03),TEAL,ZINC)
	box(canopy+Vector3(0,.044,.017),Vector3(2.407,.017,.018),BRONZE,COPPER)
	for x in [-2.393,-.668]:
		var side=1. if x< -1. else -1.
		var heel=Vector3(x,3.49,8.169)
		box(heel+Vector3(0,-.188,.097),Vector3(.126,.343,.023),TEAL,ZINC)
		var arch=PackedVector3Array()
		for i in 11:
			var angle=i*PI*.05
			arch.append(heel+Vector3(side*(.519-.433*cos(angle)),.041-.537*(1.-sin(angle)),.026))
		sweep(arch,.028,TEAL,ZINC,10)
		sweep(PackedVector3Array([heel+Vector3(side*.073,-.335,.026),heel+Vector3(side*.37,.047,.026)]),.018,BRONZE,COPPER)
		for y in [3.431,3.174,.657]:
			var at=Vector3(x,y,8.278)
			rod(at,at+Vector3.BACK*.009,.024,BRONZE,COPPER,10)
			stud(at+Vector3.BACK*.01,.91)
		for i in 3: box(Vector3(x,.814-.046*i,8.269),Vector3(.128,.014,.012),TEAL,ZINC)
	for point in [Vector2(.476,8.322),Vector2(.319,8.623),Vector2(.161,8.93)]:
		var at=Vector3(-1.5295,point.x-.025,point.y+.004)
		box(at,Vector3(1.927,.042,.008),TEAL,ZINC)
		box(at+Vector3(0,.017,.004),Vector3(1.93,.009,.007),BRONZE,COPPER)
		for x in [-.89,-.35,.35,.89]: stud(at+Vector3(x,0,.004),.67)

func shelves():
	# Set the drip throats below the actual recesses, outside the glass.
	for row in [Vector4(.731,.938,7.536,1.102),Vector4(2.628,.938,7.536,2.106),
				Vector4(4.499,.938,7.536,1.102),Vector4(1.736,4.687,7.532,2.194),
				Vector4(-5.308,4.687,5.236,2.039)]:
		var foot=Vector3(row.x,row.y-.032,row.z)
		box(foot,Vector3(row.w,.059,.216),SALT,ZINC,Basis(Vector3.RIGHT,.031))
		box(foot+Vector3(0,-.028,.109),Vector3(row.w+.01,.049,.026),TEAL,ZINC)
		for side in [-1.,1.]:
			var edge=foot+Vector3((row.w*.5-.032)*side,.013,.059)
			box(edge,Vector3(.063,.061,.152),SALT,ZINC)
			stud(edge+Vector3.BACK*.077,.78)
	# Perforated zinc trough with two brass cleats, reused as a herb bed.
	var center=Vector3(2.63,.716,7.699)
	for x in [-.715,.715]:
		var brace=center+Vector3(x,-.118,-.15)
		box(brace+Vector3(0,-.114,0),Vector3(.081,.311,.036),TEAL,ZINC)
		box(brace+Vector3(-.003,0,.166),Vector3(.083,.042,.365),TEAL,ZINC)
		rod(brace+Vector3(0,-.215,.0),brace+Vector3(0,0,.313),.021,BRONZE,COPPER)
		stud(brace+Vector3(0,-.244,.021),.93)
	soft(center,Vector3(1.841,.197,.304),.052,TEAL,ZINC)
	for y in [-.074,.057,.099]:
		soft(center+Vector3.UP*y,Vector3(1.865,.019,.319),.052,BRONZE if y>.08 else SALT,ZINC)
	soft(center+Vector3.UP*.107,Vector3(1.77,.022,.26),.049,RUB,RUBBER)
	for x in [-.776,0.,.776]:
		box(center+Vector3(x,.0,.156),Vector3(.049,.205,.023),BRONZE,COPPER)
		for y in [-.062,.064]: stud(center+Vector3(x,y,.168),.73)
	for i in 26:
		var at=center+Vector3(-.85+.068*i,-.032,.151)
		rod(at,at+Vector3.BACK*.006,.009,DARK,RUBBER,8)

func window_box(herbs):
	# Tendrils fall over the front lip rather than growing through the wall.
	for i in 7:
		var base=Vector3(1.879+i*.248,.829,7.713+.055*cos(i*1.6))
		var hang=i in [0,1,4,6]
		var path=PackedVector3Array()
		for j in 8:
			var q=j/7.
			var roll=i*4.03+j*2.46
			var drop=.061*i if i!=0 else .321
			var branch=Vector3(.089*sin(q*3.61+roll*.04),sin(PI*q)*.159-q*q*drop,.035+.163*sin(q*1.67)) if hang else Vector3(.057*sin(PI*q*1.66+i),q*(.26+.11*cos(i)),q*.091)
			var at=base+branch
			path.append(at)
			if j==0: continue
			var turn_leaf=Basis(Vector3.UP,roll)*Basis(Vector3.BACK,.65-.82*q)*Basis(Vector3.RIGHT,.21*sin(roll))
			herbs.leaf(at,turn_leaf,.097+.038*cos(i+j),.034+.009*sin(roll),.052+.026*q,CLAY if j==7 and i%2==0 else Color("5c9e44"))
		herbs.sweep(path,.0049,Color("634a29"),herbs.PAINT,6)

extends "res://scripts/campaign/casting_surface.gd"
## The pegboard and every suspended tool have independent depth. Positive
## local Z faces into the room, +X runs toward the rear shutter.
const RACK=Basis(Vector3.UP,PI*.5)
const WALNUT=Color("ca8749")
const PALE=Color("e1b378")
const SLATE=Color("30484a")
const TOOL=Color("b0c2c0")
const RAW=Color("da6532")
const RED=Color("b54b32")
const FACE_Y=.889

static func fit(home: Node3D,visual: Node3D,layer: int):
	for key in ["Tool_Table","Tool_Table_01","Table_01"]: visual.get_node(key).hide()
	var station=Node3D.new(); station.name="BenchWorks"
	station.transform=Transform3D(RACK,Vector3(-7.478,0,-3.507))
	home.add_child(station)
	var b=new()
	b.table()
	b.hanging(station,layer)
	b.vice()
	b.brackets()
	b.mount(station,"FittedTools",layer,18)

func table():
	for s in [-1,1]:
		for z in [.109,.723]:
			var ground=preload("res://scripts/campaign/garden_rack.gd").DECK
			var bottom=ground+.061
			var leg=Vector3(.74*s,(.816+bottom)*.5,z)
			soft(leg,Vector3(.088,.816-bottom,.092),.006,WALNUT,WOOD)
			soft(Vector3(leg.x,ground+.0455,z),Vector3(.102,.091,.107),.008,Color.WHITE,IRON)
			for y in [.245,.746]: stud(Vector3(.74*s,y,z+.048),1.39)
			box(Vector3(.574*s,.589,z),Vector3(.084,.447,.062),WALNUT,WOOD,Basis(Vector3.BACK,s*.84))
		box(Vector3(.74*s,.728,.416),Vector3(.067,.142,.587),PALE,WOOD)
	for z in [.109,.723]:
		for y in [.235,.764]: box(Vector3(0,y,z),Vector3(1.411,.083,.078),WALNUT,WOOD)
		soft(Vector3(0,.818,z),Vector3(1.584,.035,.087),.009,Color.WHITE,ZINC)
	for j in 7:
		soft(Vector3(0,FACE_Y-.028,.088+j*.111),Vector3(1.662,.056,.11),.007,PALE.lerp(WALNUT,.16*(j%3)),WOOD)
	for side in [-1,1]:
		soft(Vector3(.815*side,.863,.421),Vector3(.049,.062,.819),.006,Color.WHITE,IRON)
		for z in [.091,.392,.751]: stud(Vector3(.815*side,.895,z),.79,Basis.IDENTITY)
	for i in 5:
		var x=-.54+i*.228
		rod(Vector3(x,.888,.706),Vector3(x,.89,.706),.011,INK,PAINT,14)

func hanging(parent: Node3D,layer: int):
	var at=Vector3(0,1.512,.023)
	box(at,Vector3(1.586,.999,.047),SLATE)
	var hooks=MeshInstance3D.new(); hooks.name="Perforated"
	hooks.mesh=QuadMesh.new(); hooks.mesh.size=Vector2(1.556,.969); hooks.position=at+Vector3.BACK*.024
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/pegboard.gdshader")
	m.set_shader_parameter("coat",preload("res://assets/fieldwork/hammertone.png"))
	hooks.material_override=m; hooks.layers=layer
	hooks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(hooks)
	for side in [-1,1]:
		casting(at+Vector3(.777*side,0,.025),Vector3(.04,1.024,.039),.009,IRON)
		casting(at+Vector3(0,side*.492,.025),Vector3(1.587,.041,.041),.009,IRON)
		for y in [-.476,0,.476]: stud(at+Vector3(.779*side,y,.041),.89)
	# Each ring hangs on its own pin. They graduate rather than repeat.
	for j in 9:
		spanner(Vector3(-.122+j*.098,1.894-j*.029,.09),1.08-.047*j)
	for j in 2:
		var x=-.626+.263*j
		var col=WALNUT if j else PALE
		for s in [-1,1]:
			hook(Vector3(x+.039*s,1.787,.061))
		rod(Vector3(x,1.356,.099),Vector3(x,1.867,.099),.023,col,WOOD)
		rod(Vector3(x,1.362,.099),Vector3(x,1.506,.099),.027,Color.WHITE,RUBBER)
		rod(Vector3(x,1.377,.099),Vector3(x,1.39,.099),.028,RAW,GLAZE)
		var head=Vector3(x,1.834,.099)
		if j:
			casting(head,Vector3(.192,.078,.075),.014,ZINC)
			casting(head+Vector3.LEFT*.08,Vector3(.062,.105,.088),.007,ZINC)
			rod(head,head+Vector3.RIGHT*.124,.028,TOOL)
		else:
			rod(head+Vector3.LEFT*.1,head+Vector3.RIGHT*.1,.049,Color.WHITE,RUBBER,20)
			for s in [-1,1]:
				rod(head+Vector3.RIGHT*s*.091,head+Vector3.RIGHT*s*.102,.049,IVORY)
	# Combination square and burnished rulers.
	casting(Vector3(-.372,1.145,.075),Vector3(.621,.059,.009),.003,ZINC)
	casting(Vector3(-.659,1.227,.082),Vector3(.051,.226,.029),.005,JADE)
	for i in 31:
		var length=.029 if i%5==0 else .014
		box(Vector3(-.612+.0176*i,1.173-length*.5,.081),Vector3(.002,length,.002),INK)
	hook(Vector3(-.29,1.103,.064))
	hook(Vector3(-.633,1.103,.064))
	# Slips and tips project below the retaining rail.
	soft(Vector3(.335,1.196,.095),Vector3(.632,.029,.119),.009,SLATE,GLAZE)
	for j in 7:
		var x=.068+.09*j
		var tip=Vector3(x,1.17,.1)
		rod(tip-Vector3.UP*(.103+.015*(j%3)),tip+Vector3.UP*.064,.007,TOOL)
		var sleeve=[Color("bb3929"),Color("c49954"),Color("2d5d63")][j%3]
		turn(tip,[Vector2(.023,.04),Vector2(.027,.052),Vector2(.019,.077),Vector2(.024,.11),Vector2(.023,.178),Vector2(.015,.191),Vector2(0,.191)],sleeve,GLAZE,12)
		rod(tip+Vector3.UP*.043,tip+Vector3.UP*.055,.0275,Color.WHITE,RUBBER)
	# Short row of deep well sockets over the cabinet.
	var strip=Vector3(-1.435,1.785,.015)
	casting(strip,Vector3(.708,.413,.031),.012,IRON)
	for j in 6:
		var x=strip+Vector3(.262-j*.101,.048,.075)
		var r=.022+j*.0027
		rod(x+Vector3.DOWN*.106,x+Vector3.DOWN*.024,r,Color.WHITE,COPPER,12)
		turn(x,[Vector2(r,-.024),Vector2(r,.062),Vector2(r*.71,.062),Vector2(r*.69,.029),Vector2(0,.029)],Color.WHITE,ZINC,12)
	box(strip+Vector3(0,-.062,.066),Vector3(.638,.031,.136),RAW)
	for side in [-1,1]: stud(strip+Vector3(.307*side,.161,.015),1.1)

func hook(at: Vector3):
	rod(at+Vector3.FORWARD*.024,at+Vector3.BACK*.064,.008,TOOL)
	rod(at+Vector3.BACK*.064,at+Vector3(0,.023,.07),.008,TOOL)

func spanner(at: Vector3,k: float):
	hook(at+Vector3(0,.009*k,-.03))
	turn(at,[Vector2(.033*k,-.006),Vector2(.033*k,.006),Vector2(.029*k,.01),Vector2(.019*k,.01),Vector2(.019*k,-.006),Vector2(.033*k,-.006)],TOOL,METAL,12,FACE)
	var end=at+Vector3.DOWN*.27*k
	box(at.lerp(end,.52),Vector3(.031*k,.229*k,.014),TOOL,METAL)
	box(at.lerp(end,.5)+Vector3.BACK*.008,Vector3(.014*k,.16*k,.002),Color.WHITE,ZINC)
	rod(end+Vector3.UP*.014,end+Vector3.UP*.027,.028*k,TOOL,METAL,10)
	for s in [-1,1]:
		var offset=Vector3(.025*s,-.005,0)*k
		var head=end+offset
		box(head,Vector3(.018,.057,.019)*k,TOOL,METAL,Basis(Vector3.BACK,s*.109))
		box(head-Vector3.UP*.022*k,Vector3(.021,.013,.021)*k,Color.WHITE,ZINC)

func vice():
	var a=Vector3(.526,FACE_Y,.653)
	turn(a,[Vector2(.128,0),Vector2(.129,.017),Vector2(.114,.023),Vector2(.104,.048),Vector2(0,.05)],Color.WHITE,JADE,28)
	for i in 4:
		var rim=Vector3(.121,0,0).rotated(Vector3.UP,PI*.5*i+.69)
		stud(a+rim+Vector3.UP*.018,1.,Basis.IDENTITY)
	soft(a+Vector3(0,.094,.003),Vector3(.128,.105,.271),.021,Color.WHITE,JADE)
	rod(a+Vector3(0,.091,-.14),a+Vector3(0,.091,.212),.036,TOOL,METAL,24)
	for i in 10:
		var root=a+Vector3(0,.091,.152+i*.005)
		rod(root,root+Vector3.BACK*.003,.037,Color.WHITE,ZINC)
	for side in [-1,1]:
		var root=a+Vector3(0,.111,.058+.049*side)
		casting(root,Vector3(.165,.128,.052),.008,JADE)
		casting(root+Vector3.UP*.056,Vector3(.198,.049,.056),.007,ZINC)
		box(root+Vector3(0,.056,-.028*side),Vector3(.194,.046,.013),SLATE,METAL)
	var boss=a+Vector3(0,.091,.227)
	rod(boss-Vector3.BACK*.037,boss+Vector3.BACK*.025,.046,Color.WHITE,IRON,20)
	var u=Vector3(.931,.365,0)
	rod(boss-u*.225,boss+u*.079,.012,TOOL,METAL,12)
	for end in [-.224,.079]:
		rod(boss+u*end,boss+u*(end+.017),.023,Color.WHITE,COPPER,16)

func brackets():
	# Fluorescent reflector clears the instrument wall. Both cantilevers
	# and the feed meet the plaster rather than ending in thin air.
	for s in [-1.,1.]:
		casting(Vector3(.538*s,2.149,.018),Vector3(.067,.191,.04),.009,ZINC)
		for y in [2.093,2.197]: stud(Vector3(.538*s,y,.039),.91)
		rod(Vector3(.538*s,2.154,.019),Vector3(.538*s,2.212,.361),.014,SHADE,ZINC)
		rod(Vector3(.538*s,2.09,.039),Vector3(.538*s,2.182,.212),.011,SHADE,ZINC)
		casting(Vector3(.641*s,2.129,.35),Vector3(.06,.088,.217),.013,IRON)
		box(Vector3(0,2.137,.35+s*.102),Vector3(1.26,.079,.014),SLATE,IRON,Basis(Vector3.RIGHT,-s*.31))
	soft(Vector3(0,2.179,.35),Vector3(1.321,.051,.207),.014,LIGHT,ZINC)
	sweep(PackedVector3Array([Vector3(.628,2.169,.303),Vector3(.672,2.226,.282),Vector3(.722,2.237,.183),Vector3(.738,2.257,.061),Vector3(.728,2.279,.017),Vector3(.733,2.346,.012),Vector3(.733,2.71,.012)]),.008,INK,IRON)
	casting(Vector3(.733,2.713,.025),Vector3(.127,.151,.062),.015,ZINC)
	for y in [2.407,2.558]: casting(Vector3(.733,y,.015),Vector3(.055,.02,.038),.004,ZINC)

# The lamp belongs to the switched garage circuit, not the permanent
# geometry. Rebuilding HomeLighting also frees the emitter & its material.
static func strip(holder: Node3D,layer: int) -> Dictionary:
	var lamp=Node3D.new(); lamp.name="BenchLight"
	lamp.transform=Transform3D(RACK,Vector3(-7.128,2.108,-3.507))
	holder.add_child(lamp)
	var tube=MeshInstance3D.new()
	var lens=CylinderMesh.new()
	lens.top_radius=.023; lens.bottom_radius=.023; lens.height=1.23
	lens.radial_segments=16
	tube.mesh=lens; tube.layers=layer; tube.rotation.z=PI*.5
	tube.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass=StandardMaterial3D.new()
	glass.albedo_color=Color("d8dfd9"); glass.roughness=.31
	glass.emission_enabled=true; glass.emission=Color("e3fff3")
	glass.emission_energy_multiplier=0.
	tube.material_override=glass; lamp.add_child(tube)
	var beam=SpotLight3D.new()
	lamp.add_child(beam)
	beam.rotation.x=-1.36; beam.position.z=.062
	beam.light_color=Color("e5f9f2")
	beam.spot_angle=66.; beam.spot_attenuation=.82
	beam.spot_range=1.82; beam.light_specular=.39
	beam.light_bake_mode=Light3D.BAKE_DISABLED
	beam.light_cull_mask=layer|4
	beam.light_energy=0.; beam.hide()
	return {"tube":glass,"beam":beam}

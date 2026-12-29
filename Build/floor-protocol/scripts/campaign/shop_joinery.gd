extends "res://scripts/campaign/residential_mesh.gd"
## Six original lots, in the final street frame (after the B04 and B07
## turns and the B06 move). Never refinish an entire multi-use mesh.
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const COAT=preload("res://shaders/shop_masonry.gdshader")
const TWO_SIDED=preload("res://shaders/shop_returns.gdshader")
const LIME=preload("res://assets/fieldwork/rain_limewash.png")
const ZINC=preload("res://assets/fieldwork/old_zinc.png")
const FIRED=preload("res://assets/cast_detail/registry/clay.res")
const JOINT=preload("res://assets/cast_detail/registry/mortar.res")
const JASPER=Color("275249")
const EDEN=Color("547673")
const PUTTY=Color("c7c1ad")
const NICKEL=Color("858f8d")
const GOLD=Color("bc9253")
const OXIDE=Color("80443a")
const STONE=Color("ad946d")
enum { CLAY, LIMEWASH, CAST, PANEL, HANGAR, ARCH }
# Shell, west/east/back/front planes, foot/head heights, material slots.
const LOTS={
	"B02":[
		["6twelve",Vector4(-121.097,-108.461,1.208,15.694),Vector2(.12,4.02),{"Concrete":[CAST,"bbb5a5"]}],
		["Bathrooms",Vector4(-98.29,-93.78,8.21,15.91),Vector2(.12,3.46),{"Brick":[CLAY,"965f48"]}]
	],
	"B03":[["DINER",Vector4(-103.592,-81.369,-95.89,-73.633),Vector2(.19,4.08),
		{"Metal":[PANEL,"d5e2de"],"Brick":[CLAY,"925943"]}]],
	"B04":[["Laundry_building",Vector4(-53.491,-39.14,-78.989,-68.911),Vector2(.1344,3.50),
		{"BrickSmallPainted":[LIMEWASH,"d1b889"],"RooftilesMetal":[PANEL,"e7f6f1"]}]],
	"B05":[
		["6twelve",Vector4(.523,23.052,-91.606,-73.652),Vector2(.15,6.17),
			{"Bricks":[CLAY,"9b624b"],"Concrete_01":[CAST,"aaa89a"],"Concrete":[CAST,"c9beaa"],"Metal_02":[PANEL,"a7dad0"]}],
		["Wall",Vector4(-1.172,30.67,-95.48,-78.25),Vector2(.15,2.77),{"Bricks":[CLAY,"845846"]}]
	],
	"B06":[["building_01_001",Vector4(57.46,67.108,-81.12,-61.833),Vector2(.03,10.82),
		{"building_01":[ARCH,"fffdf7"],"brick_modern_06":[LIMEWASH,"c7ad84"]}]],
	"B07":[["Hangar1",Vector4(-43.015,-33.015,64.76,72.76),Vector2(.15,4.09),{"Houses":[HANGAR,"e2e9e1"]}]]
}

static func steps(map: Node3D) -> Array:
	var jobs=[]
	for key in LOTS:
		var lot=map.get_node_or_null("Buildings/"+key)
		if lot and not lot.has_node("StreetFlashings"): jobs.append(fit.bind(map,lot,key))
	return jobs

static func coat(node: MeshInstance3D,pose_in_street: Transform3D,info: Array,grade: bool,skins: Array):
	for slot in node.mesh.get_surface_count():
		var source=node.get_active_material(slot) as StandardMaterial3D
		if not source or not source.albedo_texture or not info[3].has(source.resource_name): continue
		var spec=info[3][source.resource_name]
		var mat=ShaderMaterial.new()
		mat.resource_name=source.resource_name
		mat.shader=TWO_SIDED if source.cull_mode==BaseMaterial3D.CULL_DISABLED else COAT
		mat.set_shader_parameter("source_sheet",source.albedo_texture)
		mat.set_shader_parameter("street_from_mesh",pose_in_street)
		mat.set_shader_parameter("plan",info[1])
		mat.set_shader_parameter("levels",info[2])
		mat.set_shader_parameter("finish",spec[0])
		mat.set_shader_parameter("colour",Color(spec[1]))
		mat.set_shader_parameter("rising_walk",grade)
		mat.set_shader_parameter("lime",LIME)
		mat.set_shader_parameter("zinc",ZINC)
		if spec[0] in [CLAY,LIMEWASH]:
			mat.set_shader_parameter("clay",FIRED)
			mat.set_shader_parameter("pointing",JOINT)
		node.set_surface_override_material(slot,mat)
		skins.append(mat)

static func fit(map: Node3D,lot: Node3D,key: String):
	var coatings=lot.get_meta("rain_finishes",[])
	for info in LOTS[key]:
		var node=lot.get_node(info[0])
		coat(node,Frame.relative(map,node),info,key=="B05" and info[0]=="6twelve",coatings)
	lot.set_meta("rain_finishes",coatings)
	var b=new()
	match key:
		"B02": b.fuel()
		"B03": b.diner()
		"B04": b.laundry()
		"B05": b.market()
		"B07": b.dispatch()
	var trim: GeometryInstance3D
	var skin: StandardMaterial3D
	if key=="B06":
		var arches=b.terrace(lot)
		trim=arches
		skin=arches.multimesh.mesh.surface_get_material(0)
	else:
		var hardware=b.mount(lot,"StreetFlashings")
		trim=hardware
		skin=hardware.get_active_material(0)
	trim.transform=Frame.relative(map,lot).affine_inverse()
	trim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trim.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	trim.set_meta("optical_only",true)
	Street.detail(trim,82. if key=="B06" else 62.)
	skin.albedo_texture=ZINC
	skin.albedo_color=Color(1.68,1.59,1.55)
	skin.uv1_triplanar=true
	skin.uv1_scale=Vector3.ONE*.92
	skin.metallic=.086
	skin.roughness=.612

# End caps, drip, back-turned joints and keeper. Sit just outside the
# existing casing. No crossbar over a display, a live hatch or a sightline.
func surround(w: float,low: float,head: float,colour: Color):
	var middle=(low+head)*.5
	box(Vector3(0,low-.027,.045),Vector3(w+.212,.067,.18),colour,PAINT,Basis(Vector3.RIGHT,.074))
	box(Vector3(0,low-.059,.131),Vector3(w+.222,.044,.025),PUTTY)
	box(Vector3(0,head+.021,.051),Vector3(w+.194,.084,.164),colour)
	box(Vector3(0,head+.057,.127),Vector3(w+.208,.025,.031),NICKEL)
	for s in [-1.,1.]:
		var x=s*(w*.5+.018)
		box(Vector3(x,middle,.031),Vector3(.071,head-low,.091),colour)
		box(Vector3(x-.027*s,middle,.079),Vector3(.011,head-low,.016),PUTTY)
		for h in [low+.096,head-.096]:
			var at=Vector3(x,h,.076)
			rod(at,at+Vector3.BACK*.011,.011,GOLD,PAINT,6)

func drain(x: float,foot: float,top: float,paint: Color):
	var low=Vector3(x,foot+.174,.098)
	var high=Vector3(x,top-.178,.098)
	rod(low,high,.054,paint,PAINT,10)
	for h in [low.y+.056,low.y+.59,lerpf(low.y,high.y,.56),high.y-.27]:
		var at=Vector3(x,h,.098)
		rod(at,at+Vector3.UP*.054,.062,NICKEL,PAINT,10)
		box(at+Vector3(0,.027,-.063),Vector3(.142,.048,.091),INK)
	box(high+Vector3.UP*.064,Vector3(.235,.241,.212),paint)
	box(high+Vector3.UP*.172,Vector3(.267,.054,.234),NICKEL)
	sweep(PackedVector3Array([low+Vector3.UP*.018,low,low+Vector3(0,-.062,.046),low+Vector3(0,-.095,.133)]),.051,paint,PAINT)

func fuel():
	# West window alone. Leave the customer hatch, counter, projecting
	# petrol sign and the two moving door leaves on their own mounts.
	pose.origin=Vector3(-116.632,0,15.694)
	surround(5.502,1.211,2.882,OXIDE)
	drain(-4.127,.12,4.016,NICKEL)
	box(Vector3(0,3.079,.124),Vector3(5.941,.058,.304),PUTTY,PAINT,Basis(Vector3.RIGHT,.11))
	box(Vector3(0,3.032,.278),Vector3(5.952,.053,.052),OXIDE)

func diner():
	for x in [-101.321,-96.368,-88.729,-83.702]:
		pose.origin=Vector3(x,0,-77.143 if x< -94. else -73.633)
		surround(3.783,1.534,2.937,NICKEL)
		box(Vector3(0,1.396,.021),Vector3(3.793,.076,.09),OXIDE)
		box(Vector3(0,1.364,.069),Vector3(3.801,.022,.018),PUTTY)
	pose=Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-103.592,0,-84.693))
	surround(3.783,1.534,2.937,NICKEL)
	drain(-9.98,.15,4.08,EDEN)

func laundry():
	pose.origin=Vector3(-50.709,0,-68.911)
	surround(2.463,1.131,3.156,EDEN)
	pose.origin=Vector3(-43.333,0,-68.911)
	surround(5.558,.707,3.156,EDEN)
	pose.origin=Vector3(-46.3155,0,-68.911)
	box(Vector3(0,3.42,.034),Vector3(14.379,.148,.125),JASPER)
	box(Vector3(0,3.353,.102),Vector3(14.401,.027,.026),PUTTY)
	for s in [-1.,1.]:
		drain(6.898*s,.1344,3.413,EDEN)
		for y in [.604,2.83]:
			box(Vector3(6.43*s,y,.015),Vector3(.216,.116,.044),PUTTY)
			for h in [-.058,0.,.058]: box(Vector3(6.43*s+h,y,.043),Vector3(.016,.081,.023),JASPER)

func market():
	for x in [7.325,16.25]:
		pose.origin=Vector3(x,0,-73.652)
		surround(4.205,.721,3.867,JASPER)
		# Folded liner returns right to the recessed grocery glass.
		for s in [-1.,1.]:
			box(Vector3(s*2.096,2.294,-.087),Vector3(.038,3.132,.199),EDEN)
			box(Vector3(s*2.061,2.294,-.176),Vector3(.048,3.132,.046),GOLD)
		box(Vector3(0,.734,-.086),Vector3(4.173,.052,.219),EDEN)
	pose.origin=Vector3(11.7875,0,-73.652)
	# Green rolled soffit just below the original fascia. There are no
	# posts or hanging pieces between the two insets or on the west walk.
	box(Vector3(0,3.901,1.855),Vector3(18.287,.128,.089),JASPER)
	box(Vector3(0,3.842,1.902),Vector3(18.297,.018,.019),GOLD)
	for i in range(-7,8):
		var x=1.198*i
		box(Vector3(x,3.881,.881),Vector3(.037,.041,1.792),NICKEL)
	for s in [-1.,1.]:
		drain(10.921*s,.697,6.119,JASPER)
		for x in [2.025,7.74]:
			var root=Vector3(x*s,3.221,.026)
			box(root+Vector3.UP*.296,Vector3(.121,.741,.088),JASPER)
			rod(root,Vector3(x*s,3.879,1.463),.039,EDEN,PAINT,8)

func dispatch():
	# The parcel hall faces north after the site rotation. Pin the straps
	# and shoes to the existing jambs; the 2.76 m opening stays untouched.
	pose=Transform3D(Basis(Vector3.UP,PI),Vector3(-38.8,0,64.76))
	for s in [-1.,1.]:
		var x=s*1.454
		box(Vector3(x,1.47,.304),Vector3(.064,2.802,.041),EDEN)
		for h in [.324,.401,2.396,2.797]:
			box(Vector3(x,h,.31),Vector3(.14,.043,.061),NICKEL)
		rod(Vector3(x,2.512,.309),Vector3(x,3.046,1.037),.032,EDEN,PAINT,8)
		box(Vector3(x,2.862,.332),Vector3(.152,.034,.068),GOLD)
	for i in range(-5,6):
		box(Vector3(.338*i,3.037,.647),Vector3(.036,.057,1.099),NICKEL)
	box(Vector3(0,3.029,1.147),Vector3(3.6,.089,.065),JASPER)
	box(Vector3(0,2.991,1.182),Vector3(3.616,.026,.023),GOLD)

# Radial cuts leave a fine shadow line between the stones without the
# overlapping fronts of tangent boxes. The backs die inside the wall.
func stone_face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,colour: Color):
	var normal=(c-a).cross(b-a).normalized()
	var first=count
	for q in [a,b,c,d]: point(q,normal,colour)
	tri(first,first+1,first+2); tri(first,first+2,first+3)

func archivolt():
	var base=Vector3(0,9.303,0)
	use(PAINT)
	for i in 13:
		var a=(i-6.5)*PI/13.+.004
		var b=(i-5.5)*PI/13.-.004
		var left=Vector3(sin(a),cos(a),0)
		var right=Vector3(sin(b),cos(b),0)
		var outer=.982 if i==6 else .921
		var inner=.739 if i==6 else .788
		var shape=[left*inner,left*outer,right*outer,right*inner]
		var stone=STONE.lerp(PUTTY,.63 if i==6 else .19+.09*(i%3))
		var front=base+Vector3.BACK*(.144 if i==6 else .107)
		var back=base+Vector3.FORWARD*.009
		stone_face(front+shape[0],front+shape[1],front+shape[2],front+shape[3],stone)
		for j in 4:
			var p: Vector3=shape[j]
			var q: Vector3=shape[(j+1)%4]
			stone_face(front+q,front+p,back+p,back+q,stone.darkened(.173))
	for s in [-1.,1.]:
		box(base+Vector3(s*.863,-.032,.063),Vector3(.316,.109,.157),PUTTY)
		box(Vector3(.475*s,8.464,.022),Vector3(.069,1.734,.081),STONE)
	box(Vector3(0,7.522,.077),Vector3(1.246,.132,.242),PUTTY)
	box(Vector3(0,7.429,.022),Vector3(1.162,.064,.109),STONE)
	box(Vector3(0,6.336,.067),Vector3(1.357,.126,.214),PUTTY)
	box(Vector3(0,6.244,.041),Vector3(1.209,.065,.134),STONE)
	box(Vector3(0,4.397,.048),Vector3(1.174,.077,.166),STONE)

func terrace(lot: Node3D) -> MultiMeshInstance3D:
	# One shared pair of storeys, at the measured centres of the four
	# windows on each atlas repeat. The source brickwork stays at distance.
	archivolt()
	var locations=[]
	for x in [58.916,61.113,63.511,65.784]:
		locations.append(Transform3D(Basis.IDENTITY,Vector3(x,0,-61.833)))
		locations.append(Transform3D(Basis(Vector3.UP,PI),Vector3(x,0,-81.12)))
	for z in [-79.673,-77.476,-75.078,-72.805,-70.025,-67.828,-65.43,-63.157]:
		for s in [-1.,1.]:
			locations.append(Transform3D(Basis(Vector3.UP,s*PI/2),Vector3(67.108 if s>0. else 57.46,0,z)))
	var pieces=MultiMesh.new()
	pieces.transform_format=MultiMesh.TRANSFORM_3D
	pieces.mesh=bake()
	pieces.instance_count=locations.size()
	for i in locations.size(): pieces.set_instance_transform(i,locations[i])
	var node=MultiMeshInstance3D.new()
	node.name="StreetFlashings"; node.multimesh=pieces
	lot.add_child(node)
	return node

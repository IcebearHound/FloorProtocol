extends "res://scripts/campaign/residential_mesh.gd"
## A02 and the retired workers' house have the same five slate pieces.
## Profiles are in the original house's metre frame. No new penetration of
## the sloped bedroom ceilings, and no edits to the repaired roof meshes.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const SLATE=preload("res://shaders/river_slate.gdshader")
const SHEETS=["Home_001","Home_002","Home_003","Home_005","Home","Home/OutdoorShell"]
const ZINC=Color("697876",0.)
const OXIDE=Color("466660",0.)
const BRONZE=Color("b69366",0.)
const LEAD=Color("545d61",0.)
const PUTTY=Color("d6d2b9",0.)
const SHADOW=Color("2e3333",0.)
const SHALE=Color("404a4d",0.)
const SOUTH=Vector3(1.823,9.018,8.362)
const NORTH=Vector3(1.823,9.018,-7.198)
const KNOT=Vector3(1.643,8.813,-.878)
const GABLE=Vector3(-5.316,8.718,5.439)
const EAST=Vector3(6.293,8.715,.794)

static func install(home: Node3D,house: Node3D,other: Node3D):
	var metal=new().fabricate()
	fit(home,house,metal,false)
	if other and other.get_meta("decorative_only",false): fit(other,other,metal,true)

static func fit(owner_node: Node3D,house: Node3D,metal: ArrayMesh,quarters: bool):
	if house.has_node("SlateWork"): return
	var skin=ShaderMaterial.new()
	skin.shader=SLATE
	skin.resource_name="RooftilesSlate"
	skin.set_shader_parameter("home",owner_node.global_position)
	skin.set_shader_parameter("lodgings",quarters)
	skin.set_shader_parameter("zinc",preload("res://assets/fieldwork/old_zinc.png"))
	skin.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
	# On the playable house only the lean-to has a mixed receiving layer.
	# Select its outside child or its intact source, never the room ceiling.
	for path in SHEETS:
		var part=house.get_node_or_null(path) as MeshInstance3D
		if not part: continue
		for i in part.mesh.get_surface_count():
			var mat=part.get_active_material(i) as StandardMaterial3D
			if not mat or mat.resource_name!="RooftilesSlate": continue
			skin.set_shader_parameter("slate",mat.albedo_texture)
			part.set_surface_override_material(i,skin)
			Street.landmark(part)
	var finish=owner_node.get_meta("rain_finishes",[])
	finish.append(skin)
	owner_node.set_meta("rain_finishes",finish)
	var work=MeshInstance3D.new()
	work.name="SlateWork"; work.mesh=metal; work.material_override=skin
	work.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	work.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	work.set_meta("optical_only",true)
	work.set_meta("home_exterior",true)
	house.add_child(work)
	Street.detail(work,84.)

func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tone: Color):
	var start=count
	var n=(c-a).cross(b-a).normalized()
	for v in [a,b,c,d]: point(v,n,tone)
	tri(start,start+1,start+2); tri(start,start+2,start+3)

func ridge(a: Vector3,b: Vector3,left: float,right: float):
	var along=a.direction_to(b)
	var across=Vector3.UP.cross(along)
	# Rolled kerbs meet the unequal pitches at either side of the crown.
	var run=[Vector2(-.162,-.162*left-.008),Vector2(-.172,-.172*left+.036),
		Vector2(-.048,.058),Vector2(0,.076),Vector2(.048,.058),
		Vector2(.172,-.172*right+.036),Vector2(.162,-.162*right-.008)]
	var tones=[OXIDE,ZINC,LEAD,ZINC,OXIDE,LEAD]
	for i in run.size()-1:
		var u=across*run[i].x+Vector3.UP*run[i].y
		var v=across*run[i+1].x+Vector3.UP*run[i+1].y
		face(a+u,a+v,b+v,b+u,tones[i])
	# The folded end return closes the hollow roll above the bargeboard.
	for end in [a,b]:
		var side=1. if end==b else -1.
		var normal=along*side
		var start=count
		for p in run: point(end+across*p.x+Vector3.UP*p.y,normal,OXIDE)
		for j in range(1,run.size()-1):
			if side>0.: tri(start,start+j,start+j+1)
			else: tri(start,start+j+1,start+j)

func valley(a: Vector3,b: Vector3,near_slope: Vector3,far_slope: Vector3):
	var along=a.direction_to(b)
	var low=a+Vector3.UP*.033
	var high=b+Vector3.UP*.033
	for slope in [near_slope,far_slope]:
		var flap=slope.cross(along).normalized()
		if flap.y<0.: flap=-flap
		var p=flap*.144+Vector3.UP*.014
		if along.cross(flap).y>0.: face(low,low+p,high+p,high,LEAD)
		else: face(low,high,high+p,low+p,ZINC)

func rake(a: Vector3,b: Vector3):
	# Vertical mitres at the gable, with the lower lip set proud.
	for line in [[.042,.213,.034,OXIDE],[.057,.083,.043,BRONZE],[.206,.238,.046,PUTTY]]:
		var head=Vector3(0,-line[0],line[2])
		var foot=Vector3(0,-line[1],line[2])
		face(a+foot,a+head,b+head,b+foot,line[3])
		if line[3]==OXIDE:
			face(a+head,a+head-Vector3.BACK*.054,b+head-Vector3.BACK*.054,b+head,LEAD)
			face(a+foot,b+foot,b+foot-Vector3.BACK*.054,a+foot-Vector3.BACK*.054,SHALE)

func vent(at: Vector3,r: float):
	# Two small attic vents, independent of the occupied windows. The dark
	# disc stays in the cheaper index level when the blades are subpixel.
	rod(at-Vector3.BACK*.008,at+Vector3.BACK*.048,r*.854,SHADOW,PAINT,20)
	var spin=Basis(Vector3.RIGHT,PI*.5)
	turn(at,[Vector2(r,-.009),Vector2(r,.067),Vector2(.944*r,.093),Vector2(.817*r,.093),
		Vector2(.792*r,.079),Vector2(.792*r,.046)],PUTTY,PAINT,20,spin)

func blades(at: Vector3,r: float):
	for i in range(-3,4):
		var y=i*.198*r
		var w=2.*r*sqrt(.795*.795-y*y/(r*r))
		box(at+Vector3(0,y,.071),Vector3(w,.123*r,.077),OXIDE if i%2 else ZINC,PAINT,Basis(Vector3.RIGHT,.34))

func fabricate() -> ArrayMesh:
	use(PAINT)
	ridge(NORTH-Vector3.BACK*.065,SOUTH+Vector3.BACK*.065,1.114,1.162)
	ridge(Vector3(-8.156,8.813,-.878),KNOT,.756,.777)
	ridge(Vector3(-5.316,8.718,-.713),GABLE+Vector3.BACK*.059,1.106,1.106)
	ridge(Vector3(2.107,8.715,.794),EAST+Vector3.RIGHT*.042,.759,.759)
	rake(Vector3(-2.85,3.815,8.362),SOUTH)
	rake(SOUTH,Vector3(6.302,3.811,8.362))
	rake(Vector3(-6.983,6.873,5.439),GABLE)
	rake(GABLE,Vector3(-3.648,6.873,5.439))
	var large=Vector3(1.836,7.49,7.532)
	var small=Vector3(-5.316,7.364,5.236)
	vent(large,.412)
	vent(small,.256)
	var outline=count
	blades(large,.412)
	blades(small,.256)
	valley(Vector3(-2.794,3.877,5.469),KNOT,Vector3(-.744,.668,0),Vector3(.013,.785,.619))
	valley(Vector3(-2.794,3.877,-7.291),KNOT,Vector3(-.744,.668,.001),Vector3(0,.792,-.61))
	for s in [-1.,1.]:
		valley(Vector3(-5.316+1.668*s,6.873,1.615),Vector3(-5.316,8.718,-.757),
			Vector3(.742*s,.67,0),Vector3(0,.787,.619))
		valley(Vector3(3.784,6.659,.794+2.71*s),Vector3(2.016,8.715,.794),
			Vector3(0,.797,.604*s),Vector3(.758,.652,0))
	# Sheet-metal apron at the joint with the single-storey rear return.
	box(Vector3(1.848,4.133,-7.04),Vector3(8.828,.136,.077),OXIDE)
	box(Vector3(1.848,4.094,-7.147),Vector3(8.834,.044,.209),ZINC,PAINT,Basis(Vector3.RIGHT,-.153))
	var data=tool.commit_to_arrays()
	var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var limit=indices.find(outline)
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.038:indices.slice(0,limit)})
	return mesh

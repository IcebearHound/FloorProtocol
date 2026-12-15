extends Node3D
## A closed, two-tone duty office. The CRT's screen, case, antenna and
## calibration space move together; its video and actual ray picks stay 1:1.
const PLASTER=preload("res://assets/ui/registry/duty/plaster.png")
const RACK=preload("res://assets/ui/registry/duty/keys.png")
const IRON=preload("res://assets/menu_registry/TRAPPED/textures/chair_color.png")
const DESK_AT=Vector3(-.673,0,.015)
const DESK_ANGLE=-.164
const DRAWERS=Vector3(-2.84,0,-.19)
const TV_AT=Vector3(-2.256,1.138,-1.459)
const SIGN_AT=Vector3(2.492,2.535,-2.59)
const PAPER=preload("res://assets/menu_registry/ArchivePaper/Redacted_Dossier.png")
const CARDBOARD=preload("res://assets/menu_registry/ArchiveCardboard/CardboardPlain.jpg")
const DOOR_AT=Vector3(-.36,0,-1.934)
const RACK_AT=Vector3(.685,1.84,-1.926)
var steel=finish("69716c",.49,.43)
var black=finish("231e1a",.31)
var wire=finish("181715",.07)
var brass=finish("bf955a",.62,.32)
var enamel=finish("33413e",.39,.56)
var back: MeshInstance3D
var corner: MeshInstance3D
var rack: Node3D
var hooks: MeshInstance3D
var tube: StandardMaterial3D
var tab: Node3D
var bank: OmniLight3D

static func finish(tint: String,metal: float=0.,roughness: float=.76) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(tint); mat.metallic=metal; mat.roughness=roughness
	return mat

static func surface(parent: Node3D,mesh: Mesh,at: Vector3,mat: Material) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh; part.position=at; part.material_override=mat
	parent.add_child(part)
	return part

static func box(parent: Node3D,at: Vector3,span: Vector3,mat: Material) -> MeshInstance3D:
	var mesh=BoxMesh.new(); mesh.size=span
	return surface(parent,mesh,at,mat)

static func front(parent: Node3D,at: Vector3,span: Vector2,mat: Material) -> MeshInstance3D:
	var mesh=QuadMesh.new(); mesh.size=span
	var face=surface(parent,mesh,at,mat)
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return face

static func pipe(parent: Node3D,a: Vector3,b: Vector3,r: float,mat: Material) -> MeshInstance3D:
	var mesh=CylinderMesh.new()
	mesh.top_radius=r; mesh.bottom_radius=r
	mesh.height=a.distance_to(b); mesh.radial_segments=12; mesh.rings=1
	var part=surface(parent,mesh,(a+b)*.5,mat)
	part.quaternion=Quaternion(Vector3.UP,a.direction_to(b))
	return part

func build(scene: Node3D):
	name="DutyOffice"
	for mat in [steel,enamel]:
		mat.albedo_texture=IRON; mat.uv1_triplanar=true
	_walls(scene)
	_monitor(scene.get_node("TRAPPEDDressing"))
	_archive()
	_key_rack()
	_conduit()

func _walls(scene: Node3D):
	# Leave a real recess behind the hinged leaf. Only the uncut backstop
	# is used for the existing architecture's picking mesh.
	var wall=finish("afb4ab")
	wall.albedo_texture=PLASTER
	var rear=scene.get_node("BackWall")
	rear.position.z=-3.38
	rear.material_override=black
	for child in ["LowerWall","Skirting","WallMoulding"]:
		scene.get_node(child).hide()
	for patch in ["Static_TRAPPED_crack","Static_TRAPPED_peel","Static_TRAPPED_dirt","Static_TRAPPED_bare","Static_UpperWallDamp"]:
		scene.get_node("TRAPPEDDressing/"+patch).hide()
	for key in ["CorridorEnd","LeftWall","CorridorRight","CorridorLeft"]:
		var side=wall.duplicate()
		side.uv1_scale.x=2. if key=="CorridorRight" else 1.
		scene.get_node(key).material_override=side
	# One continuous UV field across the lintel and both jambs. BoxMesh
	# atlas coordinates would repeat and brighten the plaster at each cut.
	var plaster=SurfaceTool.new()
	plaster.begin(Mesh.PRIMITIVE_TRIANGLES)
	for limits in [Vector2(-3.8,-.96),Vector2(.24,1.08)]:
		var a=limits.x; var b=limits.y
		_wall_piece(plaster,a,b,0.,3.32)
		box(self,Vector3((a+b)*.5,.07,-1.974),Vector3(b-a,.14,.056),black)
	_wall_piece(plaster,-.96,.24,2.47,3.32)
	back=surface(self,plaster.commit(),Vector3(0,0,-2.),wall)
	back.name="RearPlaster"
	corner=box(self,Vector3(1.034,1.66,-2.043),Vector3(.092,3.32,.27),enamel)
	for z in [-2.72,-4.52,-6.32]:
		# Deep jambs break up the long, east exit wall.
		box(self,Vector3(3.27,1.61,z),Vector3(.12,3.22,.10),steel)
		box(self,Vector3(2.2,3.1,z),Vector3(2.24,.25,.13),enamel)
	# The exit signal is suspended under the first beam, not painted
	# on the far wall. Its own mesh and collider travel together.
	scene.get_node("Baked_Label3D_2").position=SIGN_AT
	scene.get_node("ExitGlow").position=SIGN_AT+Vector3(0,.03,.18)
	box(self,SIGN_AT+Vector3(0,0,-.073),Vector3(.85,.453,.127),black)
	for side in [-1,1]:
		var post=SIGN_AT+Vector3(side*.302,.214,-.073)
		pipe(self,post,post+Vector3.UP*.32,.017,steel)
	for x in [1.51,2.89]:
		box(self,Vector3(x,1.05,-6.847),Vector3(.08,2.1,.085),black)
	box(self,Vector3(2.2,2.13,-6.847),Vector3(1.46,.08,.088),black)
	box(self,Vector3(2.2,1.05,-6.881),Vector3(1.31,2.09,.025),enamel)
	box(self,Vector3(2.2,1.05,-6.862),Vector3(.013,2.1,.027),black)
	for x in [2.14,2.26]:
		pipe(self,Vector3(x,.87,-6.81),Vector3(x,1.21,-6.81),.021,steel)

func _wall_piece(mesh: SurfaceTool,left: float,right: float,low: float,high: float):
	var corners=[Vector2(left,high),Vector2(right,high),Vector2(right,low),Vector2(left,low)]
	for index in [0,1,2,2,3,0]:
		var point=corners[index]
		mesh.set_uv(Vector2((point.x+3.8)/4.88,1.-point.y/3.32))
		mesh.set_normal(Vector3.BACK)
		mesh.add_vertex(Vector3(point.x,point.y,0.))

func _monitor(dressing: Node3D):
	var origin=dressing.get_node("TRAPPED_CRT")
	var relocation=Transform3D(Basis(Vector3.UP,.28).scaled(Vector3.ONE*1.494),TV_AT)*origin.transform.affine_inverse()
	for piece in ["TRAPPED_CRT","Static_TRAPPED_CRT_WornCase","Static_"]:
		var part=dressing.get_node(piece)
		part.transform=relocation*part.transform
	# The old wall bracket, plug wire and shelf are pre-combined meshes.
	for piece in ["Static_TRAPPED_Cable","Static_TRAPPED_Door","Static_TRAPPED_OxidizedIron"]:
		dressing.get_node(piece).hide()
	var spill=dressing.get_node("CRTSpill")
	spill.position=origin.transform*Vector3(-.05,.25,.285)
	spill.look_at(to_global(Vector3(-1.44,.65,.24)))
	box(origin,Vector3(-.052,.232,.203),Vector3(.468,.365,.032),wire)
	var veneer=dressing.get_node("Static_TRAPPED_Door").material_override
	box(origin,Vector3(.249,.23,.202),Vector3(.112,.365,.023),veneer)
	for y in [.193,.321]:
		pipe(origin,Vector3(.249,y,.213),Vector3(.249,y,.245),.035,black)
		pipe(origin,Vector3(.249,y,.245),Vector3(.249,y,.247),.026,steel)
		box(origin,Vector3(.25,y,.248),Vector3(.004,.035,.002),brass).rotation.z=.704 if y>.2 else -.218
	for i in 7: box(origin,Vector3(.249,.064+i*.011,.215),Vector3(.084,.004,.006),wire)
	for side in [-1,1]:
		pipe(origin,Vector3(-.19,.46,-.095),Vector3(-.19+side*.134,.65,-.132),.003,steel)
	var pilot=finish("bd3715")
	pilot.emission_enabled=true; pilot.emission=Color("ed4415"); pilot.emission_energy_multiplier=1.95
	pipe(origin,Vector3(.25,.384,.21),Vector3(.25,.384,.217),.008,pilot)

func _archive():
	var cabinet=preload("res://assets/menu_registry/FileCabinetTall/FileCabinetTall.obj")
	var metal=finish("80847d",.16,.81)
	metal.albedo_texture=preload("res://assets/menu_registry/FileCabinetTall/FileCabinetTall_Base_Color.png")
	for i in 4:
		var unit=surface(self,cabinet,Vector3(-3.34+.63*i,.01,-1.498),metal)
		unit.scale=Vector3(1.35,1.071,1.43)
	box(self,Vector3(-2.38,TV_AT.y-.017,-1.49),Vector3(2.62,.034,.951),black)
	for i in 3:
		var unit=surface(self,cabinet,Vector3(2.944,.013,.75-.64*i),metal)
		unit.scale=Vector3(1.365,1.06,1.14)
		unit.rotation.y=-PI*.5
	box(self,Vector3(2.94,1.11,.11),Vector3(.75,.043,1.97),black)
	var paper=finish("b9a789")
	var binder=finish("6b4831")
	for i in 7:
		var x=-3.55+i*.11
		var top=TV_AT.y+.365+.027*(i%3)
		var folder=box(self,Vector3(x,(top+TV_AT.y)*.5,-1.47),Vector3(.104,top-TV_AT.y,.34),binder if i%3 else enamel)
		box(folder,Vector3(0,.023,.173),Vector3(.074,.15,.006),paper)
		pipe(folder,Vector3(0,-.108,.168),Vector3(0,-.108,.18),.018,black)
		if i==6: folder.rotation.z=-.14; folder.position.x+=.027

	# Brown transfer cartons break the long line of drawers. The numbered
	# pockets and red tie match the sealed file on the table.
	var card=finish("957857"); card.albedo_texture=CARDBOARD
	var stiff=finish("a38862"); stiff.albedo_texture=CARDBOARD
	var red=finish("602317")
	for pile in [Vector3(2.963,1.132,-.465),Vector3(2.934,1.132,.199),Vector3(2.93,1.44,-.465)]:
		var root=box(self,pile+Vector3.UP*.146,Vector3(.58,.292,.459),card)
		root.rotation.y=-1.35 if pile.y>1.2 else -1.61
		box(root,Vector3(0,.128,0),Vector3(.602,.06,.48),stiff)
		box(root,Vector3(-.16,-.014,.23),Vector3(.029,.258,.004),red)
		box(root,Vector3(.046,-.018,.232),Vector3(.22,.101,.006),paper)
		box(root,Vector3(.046,-.018,.237),Vector3(.161,.027,.006),wire)
	# A bundle of shift reports waiting for its red tie.
	var report=finish("cbbeaa"); report.albedo_texture=PAPER
	for i in 3:
		var bundle=box(self,Vector3(-1.324,TV_AT.y+.021+.043*i,-1.516),Vector3(.317,.042,.406),stiff if i%2 else card)
		bundle.rotation.y=.23*sin(i*4.122)
		box(bundle,Vector3(0,0,.204),Vector3(.034,.045,.003),red)
		if i==2:
			front(bundle,Vector3(0,.024,0),Vector2(.304,.394),report).rotation.x=-PI*.5
			box(bundle,Vector3(0,.025,0),Vector3(.034,.002,.408),red)

func _key_rack():
	rack=Node3D.new(); rack.name="KeyRack"; rack.position=RACK_AT; add_child(rack)
	box(rack,Vector3.ZERO,Vector3(.727,.841,.107),black)
	var surface_mat=finish("fff9eb",.07)
	surface_mat.albedo_texture=RACK
	surface_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# A cool reading light catches the brass rather than flattening the
	# dark board with an emissive layer.
	var bounce=SpotLight3D.new()
	bounce.position=Vector3(.32,.44,.872); bounce.light_color=Color("cfe5de")
	bounce.spot_angle=39.; bounce.spot_range=1.82; bounce.light_energy=1.42
	bounce.light_specular=.33
	rack.add_child(bounce); bounce.look_at(rack.global_position)
	hooks=front(rack,Vector3(0,0,.055),Vector2(.676,.788),surface_mat)
	# The one loose fob hangs from the empty 709 hook, off the backing.
	tab=Node3D.new(); tab.position=Vector3(-.041,.174,.072); rack.add_child(tab)
	pipe(tab,Vector3.ZERO,Vector3(0,-.037,.006),.004,brass)
	var fob=box(tab,Vector3(0,-.076,.006),Vector3(.052,.096,.009),finish("f1210d",.08))
	box(fob,Vector3(0,-.024,.005),Vector3(.039,.017,.002),brass)
	pipe(fob,Vector3(0,.035,.004),Vector3(0,.035,.01),.006,brass)
	for x in [-.365,.365]:
		box(rack,Vector3(x,0,.045),Vector3(.024,.854,.042),steel)

func _conduit():
	pipe(self,Vector3(-3.75,2.895,-1.861),Vector3(1.02,2.895,-1.861),.022,steel)
	for x in [-3.31,-2.35,-1.15,.65]:
		pipe(self,Vector3(x-.018,2.895,-1.861),Vector3(x+.018,2.895,-1.861),.036,black)
	pipe(self,Vector3(-3.24,.04,-1.877),Vector3(-3.24,3.29,-1.877),.048,steel)
	box(self,Vector3(-2.925,2.10,-1.87),Vector3(.39,.5,.2),enamel)
	var label=finish("ad8752")
	box(self,Vector3(-2.925,2.013,-1.765),Vector3(.198,.092,.021),label)
	pipe(self,Vector3(-2.908,2.013,-1.752),Vector3(-2.908,2.013,-1.74),.032,wire)
	for i in 4:
		box(self,Vector3(-2.925,2.224-i*.024,-1.761),Vector3(.214,.009,.02),black)
	for span in [Vector3(-3.24,-1.2,.43),Vector3(-3.24,-2.23,1.089),Vector3(-1.18,.70,.092)]:
		_cable(Vector3(span.x,2.895,-1.845),Vector3(span.y,2.895,-1.864),span.z)
	_cable(Vector3(-3.021,1.857,-1.784),Vector3(-2.312,1.45,-1.642),.53)
	var top=Vector3(-1.984,2.672,-1.76)
	box(self,top,Vector3(1.37,.076,.291),enamel)
	tube=finish("adc8c4"); tube.emission_enabled=true; tube.emission=Color("b9ffe5")
	pipe(self,top+Vector3(-.637,-.067,.069),top+Vector3(.637,-.067,.069),.028,tube)
	bank=OmniLight3D.new(); bank.name="ArchiveTube"
	bank.position=top+Vector3(0,-.18,.18); bank.light_color=Color("74cec6")
	bank.omni_range=2.58; bank.light_energy=1.85; bank.light_specular=.32; add_child(bank)

func _cable(a: Vector3,b: Vector3,sag: float):
	# Bake the slack once. No running path follower, joints or CSG.
	var strand=SurfaceTool.new()
	strand.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start=a
	for i in range(1,17):
		var t=i/16.
		var end=a.lerp(b,t)+Vector3(0,-sag,.10)*sin(t*PI)
		var mesh=CylinderMesh.new()
		mesh.top_radius=.009; mesh.bottom_radius=.009; mesh.radial_segments=6; mesh.rings=0
		mesh.cap_top=false; mesh.cap_bottom=false; mesh.height=end.distance_to(start)*1.035
		var basis=Basis(Quaternion(Vector3.UP,start.direction_to(end)))
		strand.append_from(mesh,0,Transform3D(basis,(start+end)*.5))
		start=end
	surface(self,strand.commit(),Vector3.ZERO,wire)

func update(at: float,voltage: float,impulse: float):
	tube.emission_energy_multiplier=2.3*voltage
	bank.light_energy=.86*voltage
	tab.rotation.z=.08*sin(at*2.11)+impulse*.62

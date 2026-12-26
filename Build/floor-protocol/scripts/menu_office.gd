extends Node3D
## A duty desk between the rain gallery and the service corridor. The CRT's screen, case, antenna and
## calibration space move together; its video and actual ray picks stay 1:1.
const PLASTER=preload("res://assets/ui/registry/duty/plaster.png")
const RACK=preload("res://assets/ui/registry/duty/keys.png")
const IRON=preload("res://assets/menu_registry/TRAPPED/textures/chair_color.png")
const DESK_AT=Vector3(-.673,0,.015)
const DESK_ANGLE=-.164
const DRAWERS=Vector3(-2.84,0,-.19)
const TV_AT=Vector3(-3.136,1.138,-1.101)
const SIGN_AT=Vector3(1.53,2.535,-2.59)
const TRAIL=[Vector3(1.395,.003,-2.53),Vector3(1.501,.003,-1.84),Vector3(1.273,.003,-1.267)]
const PAPER=preload("res://assets/menu_registry/ArchivePaper/Redacted_Dossier.png")
const CARDBOARD=preload("res://assets/menu_registry/ArchiveCardboard/CardboardPlain.jpg")
const DOOR_AT=Vector3(2.565,0,-1.253)
const DOOR_ANGLE=-.398
const RACK_AT=Vector3(-3.498,2.429,-.791)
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
	for step in build_steps(scene): step.call()

func build_steps(scene: Node3D) -> Array:
	name="DutyOffice"
	for mat in [steel,enamel]:
		mat.albedo_texture=IRON; mat.uv1_triplanar=true
	return [_walls.bind(scene),_monitor.bind(scene.get_node("TRAPPEDDressing")),_archive,_key_rack,_conduit]

func _walls(scene: Node3D):
	# Keep the architectural backstop behind the rain gallery and its trim.
	var wall=finish("afb4ab")
	wall.albedo_texture=PLASTER
	var rear=scene.get_node("BackWall")
	rear.position.z=-2.125
	rear.material_override=black
	for child in ["LowerWall","Skirting","WallMoulding"]:
		scene.get_node(child).hide()
	for patch in ["Static_TRAPPED_crack","Static_TRAPPED_peel","Static_TRAPPED_dirt","Static_TRAPPED_bare","Static_UpperWallDamp"]:
		scene.get_node("TRAPPEDDressing/"+patch).hide()
	for key in ["CorridorEnd","LeftWall","CorridorRight","CorridorLeft"]:
		var side=wall.duplicate()
		side.uv1_scale.x=2. if key=="CorridorRight" else 1.
		scene.get_node(key).material_override=side
	back=front(self,Vector3(-1.36,1.66,-2.),Vector2(4.88,3.32),wall)
	box(self,Vector3(-1.36,.07,-1.974),Vector3(4.88,.14,.056),black)
	back.name="RearPlaster"
	corner=box(self,Vector3(1.034,1.66,-2.043),Vector3(.092,3.32,.27),enamel)
	for z in [-2.72,-4.52,-6.32]:
		# Deep jambs break up the long, east exit wall.
		box(self,Vector3(3.27,1.61,z),Vector3(.12,3.22,.10),steel)
		box(self,Vector3(2.2,3.1,z),Vector3(2.24,.25,.13),enamel)
	# The exit signal is suspended under the first beam, not painted
	# on the far wall. Its own mesh and collider travel together.
	box(self,Vector3(1.712,2.684,-3.138),Vector3(1.30,1.264,.211),wall)
	var sign=scene.get_node("Baked_Label3D_2")
	sign.position=SIGN_AT; sign.scale*=.796
	scene.get_node("ExitGlow").position=SIGN_AT+Vector3(0,.03,.18)
	box(self,SIGN_AT+Vector3(0,0,-.073),Vector3(.677,.361,.127),black)
	for side in [-1,1]:
		var post=SIGN_AT+Vector3(side*.248,.17,-.073)
		pipe(self,post,post+Vector3.UP*.375,.017,steel)
	for x in [1.51,2.89]:
		box(self,Vector3(x,1.05,-6.847),Vector3(.08,2.1,.085),black)
	box(self,Vector3(2.2,2.13,-6.847),Vector3(1.46,.08,.088),black)
	box(self,Vector3(2.2,1.05,-6.881),Vector3(1.31,2.09,.025),enamel)
	box(self,Vector3(2.2,1.05,-6.862),Vector3(.013,2.1,.027),black)
	for x in [2.14,2.26]:
		pipe(self,Vector3(x,.87,-6.81),Vector3(x,1.21,-6.81),.021,steel)

func _monitor(dressing: Node3D):
	var origin=dressing.get_node("TRAPPED_CRT")
	var relocation=Transform3D(Basis(Vector3.UP,.798).scaled(Vector3.ONE*1.37),TV_AT)*origin.transform.affine_inverse()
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
	for i in 2:
		var unit=surface(self,cabinet,Vector3(-3.39+.63*i,.01,-1.264),metal)
		unit.scale=Vector3(1.35,1.071,1.43)
	box(self,Vector3(-3.08,TV_AT.y-.017,-1.241),Vector3(1.36,.034,1.19),black)
	for i in 3:
		var unit=surface(self,cabinet,Vector3(2.964,.013,1.938-.64*i),metal)
		unit.scale=Vector3(1.365,1.06,1.14)
		unit.rotation.y=-PI*.5
	box(self,Vector3(2.96,1.11,1.298),Vector3(.75,.043,1.97),black)
	var paper=finish("b9a789")
	# Brown transfer cartons break the long line of drawers. The numbered
	# pockets and red tie match the sealed file on the table.
	var card=finish("957857"); card.albedo_texture=CARDBOARD
	var stiff=finish("a38862"); stiff.albedo_texture=CARDBOARD
	var red=finish("602317")
	for pile in [Vector3(2.963,1.132,.649),Vector3(2.934,1.132,1.31),Vector3(2.93,1.44,1.31)]:
		var root=box(self,pile+Vector3.UP*.146,Vector3(.58,.292,.459),card)
		root.rotation.y=-1.35 if pile.y>1.2 else -1.61
		box(root,Vector3(0,.128,0),Vector3(.602,.06,.48),stiff)
		box(root,Vector3(-.16,-.014,.23),Vector3(.029,.258,.004),red)
		box(root,Vector3(.046,-.018,.232),Vector3(.22,.101,.006),paper)
		box(root,Vector3(.046,-.018,.237),Vector3(.161,.027,.006),wire)
	# A bundle of shift reports waiting for its red tie.
	var report=finish("cbbeaa"); report.albedo_texture=PAPER
	for i in 3:
		var bundle=box(self,Vector3(2.926,1.461+.043*i,.649),Vector3(.317,.042,.406),stiff if i%2 else card)
		bundle.rotation.y=-1.54+.23*sin(i*4.122)
		box(bundle,Vector3(0,0,.204),Vector3(.034,.045,.003),red)
		if i==2:
			front(bundle,Vector3(0,.024,0),Vector2(.304,.394),report).rotation.x=-PI*.5
			box(bundle,Vector3(0,.025,0),Vector3(.034,.002,.408),red)

func _key_rack():
	rack=Node3D.new(); rack.name="KeyRack"; rack.position=RACK_AT; add_child(rack)
	rack.rotation.y=1.142
	# A corner mounting, above the set and clear of the glass.
	for x in [-.303,.303]:
		var pin=rack.transform*Vector3(x,0.,0.)
		box(self,Vector3((pin.x-3.8)*.5,pin.y,pin.z),Vector3(pin.x+3.8,.732,.061),enamel)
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
	pipe(self,Vector3(-3.74,3.247,-1.864),Vector3(1.02,3.247,-1.864),.022,steel)
	for x in [-3.31,-2.35,-1.15,.65]:
		pipe(self,Vector3(x-.018,3.247,-1.864),Vector3(x+.018,3.247,-1.864),.036,black)
	pipe(self,Vector3(-3.57,.04,-1.877),Vector3(-3.57,3.29,-1.877),.048,steel)
	_cable(Vector3(-3.57,3.247,-1.845),Vector3(-3.185,1.486,-1.145),.44)
	_cable(Vector3(-3.57,3.247,-1.845),Vector3(-2.64,3.245,-1.854),.29)
	var top=Vector3(0,.608,.067)
	box(rack,top,Vector3(.917,.076,.242),enamel)
	box(rack,top+Vector3(0,-.051,.126),Vector3(.916,.063,.023),black)
	for x in [-.31,.31]:
		pipe(rack,top+Vector3(x,0,0),top+Vector3(x,.283,0),.012,steel)
	tube=finish("adc8c4"); tube.emission_enabled=true; tube.emission=Color("b9ffe5")
	pipe(rack,top+Vector3(-.41,-.067,.069),top+Vector3(.41,-.067,.069),.028,tube)
	bank=OmniLight3D.new(); bank.name="ArchiveTube"
	bank.position=top+Vector3(0,-.18,.18); bank.light_color=Color("74cec6")
	bank.omni_range=2.58; bank.light_energy=.86; bank.light_specular=.32; rack.add_child(bank)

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

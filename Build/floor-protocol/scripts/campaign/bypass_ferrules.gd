extends "res://scripts/campaign/casting_surface.gd"
## Cradle hardware shared between the module in the drawer, in the palm,
## and under the pack lens. It never supplies a second transfer or code.
static var die: ArrayMesh
const BLUE=Color("668dae")
const SHELL=Color("90afc3")

static func fit(model: Node3D):
	var relief=model.get_node_or_null("Detail")
	if not relief:
		relief=MeshInstance3D.new(); relief.name="Detail"; model.add_child(relief)
	if not die:
		var stock=new()
		stock.crimp()
		die=stock.bake()
	relief.mesh=die
	var shell=StandardMaterial3D.new()
	preload("res://scripts/campaign/casting_surface.gd").coat(shell,IRON)
	shell.albedo_color=Color("96badd")
	shell.uv1_scale=Vector3.ONE*5.2
	model.get_node("InsulatedHousing").material_override=shell
	var latch=model.get_node("ReleaseTab")
	latch.mesh=latch.mesh.duplicate()
	latch.mesh.size=Vector3(.034,.017,.024)
	latch.position.y=.046
	latch.material_override=shell

func crimp():
	# Finger relief is kept below the chamfer carrying ModuleID.
	casting(Vector3(0,.042,.0848),Vector3(.098,.034,.005),.006,RUBBER)
	casting(Vector3(0,.043,.088),Vector3(.051,.026,.008),.004,ZINC)
	casting(Vector3(0,.046,.101),Vector3(.038,.021,.018),.005,ORANGE)
	for n in 3:
		box(Vector3(0,.04+n*.0056,.1104),Vector3(.025,.002,.001),LIGHT,PAINT)
	for sign_x in [-1,1]:
		stud(Vector3(sign_x*.039,.042,.087),.42)
		# Tongue and groove. The socket is 122 mm wide; the slide at
		# its widest is 118 mm, rather than clipping its guide rails.
		soft(Vector3(sign_x*.055,.017,0),Vector3(.008,.024,.167),.003,LIGHT,RUBBER)
		soft(Vector3(sign_x*.055,.054,-.02),Vector3(.005,.05,.114),.002,LIGHT,IRON)
		soft(Vector3(sign_x*.051,.088,-.015),Vector3(.014,.011,.137),.004,SHELL,IRON)
		for z in [-.069,.04]:
			stud(Vector3(sign_x*.051,.093,z),.35,Basis.IDENTITY)
		for z in 8:
			var at=Vector3(sign_x*.057,.056,-.064+.012*z)
			box(at,Vector3(.003,.037,.005),BLUE,IRON,Basis(Vector3.RIGHT,-.28))
	soft(Vector3(0,.09,-.028),Vector3(.084,.004,.092),.009,Color.WHITE,RUBBER)
	for n in 8:
		var z=-.066+.011*n
		soft(Vector3(0,.093,z),Vector3(.075,.004,.006),.003,SHELL,IRON,Basis(Vector3.RIGHT,-.21),.001)
	for n in 4:
		box(Vector3(-.029+.014*n,.0907,.035),Vector3(.007,.0014,.022),BELT,PAINT,Basis(Vector3.UP,.42))
	# Conductive ferrules meet the four actual blades. Nothing projects
	# below the insulated base on which the skinned hand is tested.
	casting(Vector3(0,.046,-.085),Vector3(.093,.039,.005),.006,RUBBER)
	for n in 4:
		casting(Vector3(-.027+.018*n,.044,-.088),Vector3(.013,.024,.004),.002,COPPER)

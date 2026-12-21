extends "res://scripts/campaign/casting_surface.gd"
## A captive threaded shank through each plate. The same sockets are used
## at first installation and when the forced latch hangs from its top edge.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const TRAVEL=.012
const FRONT=Vector3(-13.362,1.5,-19.1701)
const REAR=Vector3(-8.155,1.2,-31.0024)
const RAILS=[Vector3(-18.262,.3,-19.2163),Vector3(-14.77,.3,-19.2163)]

static func screw() -> ArrayMesh:
	var tool=new()
	# Head with a captive brass washer; the first two turns are visible.
	tool.rod(Vector3(0,0,-.021),Vector3(0,0,.003),.0043,LIGHT,ZINC,10)
	for i in 8:
		var z=-.013+.00165*i
		tool.turn(Vector3.ZERO,[Vector2(.0042,z),Vector2(.0052,z+.0007),Vector2(.0042,z+.0013)],SHADE,ZINC,10,FACE)
	tool.turn(Vector3.ZERO,[Vector2(.004,0),Vector2(.0105,0),Vector2(.0105,.002),
		Vector2(.0095,.0035),Vector2(.005,.0035)],LIGHT,COPPER,16,FACE)
	tool.turn(Vector3.ZERO,[Vector2(.004,.003),Vector2(.0085,.003),Vector2(.0085,.01),
		Vector2(.007,.0115),Vector2(0,.0115)],Color.WHITE,ZINC,6,FACE)
	tool.box(Vector3(.0,0,.01155),Vector3(.011,.002,.00043),INK,PAINT)
	return tool.bake()

static func pin(ports: Array,base: Node3D,model: ArrayMesh,at: Vector3):
	var pin_head=MeshInstance3D.new()
	pin_head.name="Hex"+str(ports.size())
	pin_head.mesh=model
	pin_head.position=at
	base.add_child(pin_head)
	pin_head.hide()
	ports.append({"node":pin_head,"at":at})

static func seat(row: Dictionary,fraction: float):
	var position=row.at+Vector3.BACK*TRAVEL*(1.-fraction)
	var facing=Basis(Vector3.BACK,TAU*2*fraction)
	if row.node.position!=position:row.node.position=position
	if row.node.basis!=facing:row.node.basis=facing

static func face(base: MeshInstance3D,size: Vector2,with_stop: bool):
	var fixed=new()
	fixed.casting(Vector3(0,0,.001),Vector3(size.x,size.y,.008),.008,ZINC)
	fixed.casting(Vector3(0,0,.005),Vector3(size.x-.006,size.y-.009,.005),.007,IRON)
	if with_stop:
		for side in [-1.,1.]:
			fixed.casting(Vector3(.018*side,-.037,.017),Vector3(.009,.046,.033),.004,ZINC)
		fixed.rod(Vector3(-.026,-.037,.022),Vector3(.026,-.037,.022),.008,LIGHT,COPPER,12)
		fixed.casting(Vector3(0,.015,.008),Vector3(.035,.016,.004),.004,ORANGE)
	else:
		fixed.casting(Vector3(.005,0,.009),Vector3(.05,.083,.01),.01,ZINC)
		fixed.casting(Vector3(.009,0,.013),Vector3(.042,.061,.009),.006,RUBBER)
		fixed.casting(Vector3(.008,0,.018),Vector3(.024,.052,.005),.004,COPPER)
		fixed.casting(Vector3(.012,0,.022),Vector3(.019,.041,.004),.004,RUBBER)
	base.material_override=null
	for i in base.get_surface_override_material_count():base.set_surface_override_material(i,null)
	base.mesh=fixed.bake()

static func attach_all(work):
	var model=screw()
	var front=work.drivers.front.ears
	for i in 2:
		var at=FRONT if i==0 else Vector3(-12.358,FRONT.y,FRONT.z)
		front[i].position=Space.point(work.c,"A02",at)+Vector3.FORWARD*.024
		front[i].rotation.y=PI
		var right=work.hardware.shutter[i]
		right.position=Space.point(work.c,"A02",RAILS[i])
		lever(right)
		face(right.get_node("Mount"),Vector2(.055,.154),true)
		for old in right.get_children():
			if str(old.name).begins_with("MountBolt"): old.free()
	# Facing out from the garage: right, left. Preserve that order for the
	# D4 repair stage, where only one side can turn at a time.
	for y in [1.,-1.]:
		for i in 2:
			pin(work.bolts.front,front[i],model,Vector3(0,.04*y,-.002))
			pin(work.bolts.shutter,work.hardware.shutter[i].get_node("Mount"),model,Vector3(0,.061*y,.0075))
	for key in ["inner","back"]:
		var body=work.hardware[key][0]
		var plate=body.get_node("LatchBase")
		for old in body.get_children():
			if str(old.name).begins_with("LatchBaseBolt"): old.free()
		if key=="back":
			# Narrow edge of the stationary pane, not the sliding glass.
			body.scale=Vector3.ONE
			body.position=Space.point(work.c,"A02",REAR)+Vector3.BACK*.003
			plate.position=Vector3.ZERO
			face(plate,Vector2(.049,.166),false)
			for y in [.068,-.068,.049,-.049]:
				pin(work.bolts.back,plate,model,Vector3(0,y,.0075))
		else:
			for y in [.032,-.032]:
				for x in [.082,-.082]:
					pin(work.bolts.inner,plate,model,Vector3(x,y,.003))

static func close_arm(node: Node3D,amount: float):
	var arm=node.get_node("StopArm")
	var shoe=node.get_node("RubberShoe")
	var angle=-.7*(1.-amount)
	if absf(arm.rotation.x-angle)<.00003:return
	var motion=Basis(Vector3.RIGHT,angle)
	var pivot=Vector3(0,.033,.022)
	arm.transform=Transform3D(motion,pivot+motion*Vector3(0,0,.023))
	shoe.transform=Transform3D(motion,pivot+motion*Vector3(0,0,.073))

static func new_cap(node: MeshInstance3D,part):
	node.material_override=null
	for i in node.get_surface_override_material_count():node.set_surface_override_material(i,null)
	node.mesh=part.bake()

static func lever(node: Node3D):
	var shaft=new()
	shaft.soft(Vector3(0,0,.014),Vector3(.028,.033,.085),.009,Color.WHITE,IRON)
	shaft.rod(Vector3(-.014,0,-.023),Vector3(.014,0,-.023),.019,SHADE,ZINC,18)
	for sign_x in [-1.,1.]:
		shaft.rod(Vector3(.014*sign_x,0,-.023),Vector3(.019*sign_x,0,-.023),.009,LIGHT,COPPER,12)
	shaft.box(Vector3(0,.016,.02),Vector3(.018,.003,.033),LIGHT,ORANGE)
	new_cap(node.get_node("StopArm"),shaft)
	var shoe=new()
	shoe.casting(Vector3.ZERO,Vector3(.098,.052,.026),.009,RUBBER)
	shoe.casting(Vector3(0,0,-.011),Vector3(.096,.046,.006),.006,ZINC)
	for i in 8:
		shoe.casting(Vector3((i-3.5)*.011,0,.013),Vector3(.007,.04,.005),.002,RUBBER,SHADE)
	new_cap(node.get_node("RubberShoe"),shoe)

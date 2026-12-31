extends "res://scripts/campaign/casting_surface.gd"
## Stationary ironwork. +Z is the only boarding face. The square bore is
## measured to the inside of the steel, not the centre of a wall or rail.
const BORE=1.08
const HALF=BORE*.5
const WALL=.06
const HEAD=2.38
const PARK_DROP=2.55
const LEAF=BORE-.012
const LID_DEPTH=.044
const STEEL=Color("b0c4dc")
const SLATE=Color("52647d")
const DARK=Color("303847")

static func build(well) -> Node3D:
	var frame=StaticBody3D.new()
	frame.name="GuideTower"
	frame.position=Vector3(well.CENTER.x,well.BANK,well.CENTER.z)
	well.root.add_child(frame)
	var rise=well.CENTER.y-well.BANK
	var tower=new()
	tower.structure(well,frame,rise)
	tower.mount(frame,"ShaftIronwork",1,0.)
	var rim=new()
	rim.collar(well,frame,rise)
	rim.mount(frame,"DrainCollar",1,0.)
	return hatch(well)

func structure(well,frame: StaticBody3D,rise: float):
	# The legs continue through the vault to the coping. Above the head
	# beam a continuous liner closes the view into the back of the map.
	var center=HALF+WALL*.5
	for side in 4:
		var rot=Basis(Vector3.UP,side*PI*.5)
		pose=Transform3D(rot,rot*Vector3(0,0,center))
		var low=HEAD if side==0 else 0.
		var height=rise-.06-low
		var size=Vector3(BORE,height,WALL)
		var local=Vector3(0,low+height*.5,0)
		well.body_shape(frame,pose*local,size if side%2==0 else Vector3(size.z,size.y,size.x))
		box(Vector3(0,(rise+HEAD-.06)*.5,0),Vector3(BORE,rise-HEAD-.06,WALL),SLATE,IRON)
		for x in [-.375,.375]:
			box(Vector3(x,(rise+HEAD-.06)*.5,.042),Vector3(.056,rise-HEAD-.06,.033),STEEL,ZINC)
		var y=HEAD+.82
		while y<rise-.12:
			box(Vector3(0,y,.048),Vector3(1.22,.086,.064),DARK,IRON)
			for x in [-.43,0.,.43]: stud(Vector3(x,y,.08),1.1)
			y+=.96
		if side==0: continue
		# Open guard screens below the vault, with tension braces and a
		# kick plate. The two polished running faces stand inside the guards.
		box(Vector3(0,.14,0),Vector3(BORE,.28,WALL),SLATE,IRON)
		for j in 13:
			var x=(j-6)*.079
			box(Vector3(x,1.31,0),Vector3(.014,2.1,.019),STEEL,ZINC)
		for h in [.28,1.31,2.34]:
			box(Vector3(0,h,.014),Vector3(BORE,.058,.058),DARK,IRON)
		for sign_ in [-1,1]:
			box(Vector3(0,1.31,.05),Vector3(.046,2.29,.015),STEEL,ZINC,Basis(Vector3.BACK,sign_*.463))
		stud(Vector3(0,1.31,.058),1.5)
		if side%2:
			box(Vector3(0,(rise-.06)*.5,-.039),Vector3(.125,rise-.06,.054),DARK,IRON)
			box(Vector3(0,(rise-.06)*.5,-.068),Vector3(.059,rise-.06,.008),Color.WHITE,ZINC)
			well.body_shape(frame,pose*Vector3(0,(rise-.06)*.5,-.051),Vector3(.042,rise-.06,.125))
	pose=Transform3D.IDENTITY
	for sx in [-1,1]:
		for sz in [-1,1]:
			var foot=Vector3(sx*(HALF+.05),0,sz*(HALF+.05))
			box(foot+Vector3.UP*(rise-.06)*.5,Vector3(.10,rise-.06,.10),DARK,IRON)
			box(foot+Vector3.UP*.035,Vector3(.20,.07,.20),STEEL,ZINC)
			for x in [-.077,.077]: stud(foot+Vector3(x,.07,.074*sz),1.2,Basis.IDENTITY)
			well.body_shape(frame,foot+Vector3.UP*(rise-.06)*.5,Vector3(.10,rise-.06,.10))
		for y in [.46,1.89]:
			casting(Vector3(sx*.59,y,.644),Vector3(.089,.44,.022),.008,ORANGE)
			for h in [-.18,.18]: stud(Vector3(sx*.59,y+h,.655))
	# The lintel is supported by both uprights, with the existing bank
	# light recessed behind a caged, warm opal lens.
	casting(Vector3(0,HEAD+.115,.621),Vector3(1.34,.23,.11),.016,IRON,DARK)
	for x in [-.575,.575]:
		casting(Vector3(x,HEAD+.10,.68),Vector3(.14,.26,.018),.011,ZINC,STEEL)
		for y in [.015,.185]: stud(Vector3(x,HEAD+y,.689),1.35)
	casting(Vector3(0,HEAD+.11,.68),Vector3(.58,.136,.066),.026,RUBBER)
	var lens=StandardMaterial3D.new()
	lens.albedo_color=Color("ffd496"); lens.emission_enabled=true
	lens.emission=Color("ffb967"); lens.emission_energy_multiplier=1.65
	var light=MeshInstance3D.new()
	var glass=CapsuleMesh.new()
	glass.radius=.035; glass.height=.49; glass.material=lens
	light.name="LandingLamp"; light.mesh=glass; light.rotation.z=PI*.5
	light.position=Vector3(0,HEAD+.11,.709); frame.add_child(light)
	for j in 7:
		var x=(j-3)*.075
		sweep(PackedVector3Array([Vector3(x,HEAD+.05,.708),Vector3(x,HEAD+.075,.75),Vector3(x,HEAD+.145,.75),Vector3(x,HEAD+.17,.708)]),.006,STEEL,ZINC)

func collar(well,frame: StaticBody3D,rise: float):
	# Flush load-bearing seat. No membrane or round infill over the corners.
	for i in 4:
		var rot=Basis(Vector3.UP,i*PI*.5)
		pose=Transform3D(rot,Vector3.UP*rise)
		var length=BORE+.20 if i%2==0 else BORE
		var at=Vector3(0,-.03,HALF+.05)
		var size=Vector3(length,.06,.10)
		box(at,size,SLATE,IRON)
		well.body_shape(frame,pose*at,size if i%2==0 else Vector3(size.z,size.y,size.x))
		box(Vector3(0,.001,HALF+.026),Vector3(length-.004,.003,.014),BELT,PAINT)
		for j in 7:
			stud(Vector3((j-3)*.151,0,HALF+.066),.84,Basis.IDENTITY)
	pose=Transform3D.IDENTITY
	for x in [-.345,.345]:
		var pin=Vector3(x,rise,-HALF)
		rod(pin-Vector3.RIGHT*.112,pin+Vector3.RIGHT*.112,.017,Color.WHITE,ZINC,16)
		for end in [-1,1]:
			var at=pin+Vector3.RIGHT*.089*end
			rod(at-Vector3.RIGHT*.018,at+Vector3.RIGHT*.018,.023,DARK,IRON,16)

static func hatch(well) -> Node3D:
	# Local X swings upward around the back edge. The underside including
	# the ribs is 44 mm deep, so even upright it clears the car's back.
	var hinge=Node3D.new()
	hinge.name="CoverHinge"; hinge.set_meta("open_angle",PI*.5)
	hinge.position=well.CENTER+Vector3.FORWARD*HALF
	hinge.rotation.y=-PI*.5; well.root.add_child(hinge)
	var lid=AnimatableBody3D.new()
	lid.name="HingedDeck"; lid.sync_to_physics=false
	hinge.add_child(lid)
	lid.position.x=HALF
	var plate=new()
	plate.soft(Vector3(0,-.014,0),Vector3(LEAF,.028,LEAF),.018,STEEL,IRON)
	for side in [-1,1]:
		plate.soft(Vector3(0,.002,side*.479),Vector3(.92,.005,.058),.012,SLATE,ZINC)
		plate.box(Vector3(0,-.036,side*.328),Vector3(1.,.016,.063),STEEL,ZINC)
		for x in [-.448,-.28,0.,.28,.448]: plate.stud(Vector3(x,.004,side*.479),.84,Basis.IDENTITY)
		for i in 15:
			plate.box(Vector3(.47*side,.002,(i-7)*.056),Vector3(.064,.004,.014),STEEL,ZINC,Basis(Vector3.UP,.48*side))
		var pull=Vector3(.422,.001,.254*side)
		plate.soft(pull,Vector3(.068,.007,.175),.018,Color.WHITE,RUBBER)
		plate.rod(pull+Vector3(0,.005,-.072),pull+Vector3(0,.005,.072),.008,Color.WHITE,ZINC)
	plate.mount(lid,"InspectionHatch",1,0.)
	well.body_shape(lid,Vector3(0,-LID_DEPTH*.5,0),Vector3(LEAF,LID_DEPTH,LEAF))
	preload("res://scripts/campaign/huaiyin_manhole_paint.gd").apply_cover(hinge,"ServiceWell")
	return hinge

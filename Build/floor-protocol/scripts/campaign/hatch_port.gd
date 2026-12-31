extends Node3D
## A sealed sight glass in the back plank, between lock 01 and the far treadle.
## The main hinge owns the whole fitting. Only the dust cap can turn separately.
const Castings=preload("res://scripts/campaign/casting_surface.gd")
const Enamel=preload("res://scripts/campaign/refuge_enamel.gd")
const OFFSET=Vector3(-.084,0,-.392)
const AXIS=Vector3(0,.020,.088)
const TRAVEL=1.76
const SECONDS=.28
var cap: Node3D
var travel=0.

func fit(leaf: Node3D,seat: Vector3):
	name="HatchInspectionPort"
	leaf.add_child(self)
	position=seat
	var bezel=Castings.new()
	bezel.turn(Vector3.ZERO,[Vector2(.108,-.005),Vector2(.108,.004),Vector2(.102,.009),Vector2(.075,.009),Vector2(.072,.003),Vector2(.072,-.005)],Color.WHITE,Castings.ZINC,48)
	bezel.turn(Vector3.ZERO,[Vector2(.078,.008),Vector2(.078,.012),Vector2(.073,.013),Vector2(.066,.013),Vector2(.064,.005)],Color.WHITE,Castings.RUBBER,48)
	for i in 6:
		var angle=i*TAU/6.
		bezel.stud(Vector3(cos(angle)*.093,.009,sin(angle)*.093),.54,Basis.IDENTITY)
	# A captive hinge with a fixed pin and two outer knuckles.
	bezel.rod(AXIS+Vector3.LEFT*.055,AXIS+Vector3.RIGHT*.055,.005,Color.WHITE,Castings.COPPER,16)
	for side in [-1,1]:
		bezel.rod(AXIS+Vector3.RIGHT*.029*side,AXIS+Vector3.RIGHT*.051*side,.010,Color.WHITE,Castings.ZINC,16)
		bezel.soft(Vector3(.04*side,.012,.084),Vector3(.022,.018,.03),.004,Color.WHITE,Castings.ZINC)
	bezel.attach(self,"CountersunkBezel")
	var glass=MeshInstance3D.new()
	glass.name="SightGlass"
	var disk=CylinderMesh.new()
	disk.top_radius=.067; disk.bottom_radius=.067; disk.height=.004
	var tint=StandardMaterial3D.new()
	tint.albedo_color=Color("192b41"); tint.roughness=.13; tint.metallic=.47
	disk.material=tint
	glass.mesh=disk; glass.position.y=.005
	add_child(glass)

	cap=Node3D.new(); cap.name="DustCap"; add_child(cap)
	cap.position=AXIS
	var shell=Castings.new()
	var center=Vector3.FORWARD*AXIS.z
	shell.turn(center,[Vector2(0,-.006),Vector2(.077,-.006),Vector2(.082,-.003),Vector2(.082,.004),Vector2(.078,.008),Vector2(0,.008)],Color.WHITE,Castings.COPPER,48)
	shell.rod(Vector3.LEFT*.027,Vector3.RIGHT*.027,.010,Color.WHITE,Castings.COPPER,16)
	shell.soft(Vector3(0,0,-.018),Vector3(.052,.013,.036),.006,Color.WHITE,Castings.COPPER)
	shell.soft(center+Vector3.FORWARD*.089,Vector3(.048,.011,.033),.007,Color.WHITE,Castings.COPPER)
	for i in 3:
		var rib=center+Vector3(0,.006,-.085-.006*i)
		shell.rod(rib+Vector3.LEFT*.017,rib+Vector3.RIGHT*.017,.002,Color.WHITE,Castings.ZINC)
	shell.attach(cap,"BrassCover")
	Enamel.fit(cap,"InspectionEye",Enamel.HATCH,center+Vector3.UP*.0085,Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP),Vector2(.159,.159),Enamel.EYE)

func swing(opening: bool,delta: float):
	var goal=1. if opening else 0.
	if travel==goal: return
	travel=move_toward(travel,goal,delta/SECONDS)
	cap.rotation.x=TRAVEL*smoothstep(0.,1.,travel)

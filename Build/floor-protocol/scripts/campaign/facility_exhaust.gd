extends "res://scripts/campaign/safe07_joinery.gd"
## The north return is now two parallel aisles: a noisy intake on the old
## line and the blind inspection side of the machinery below the archive.
const BANK=Vector3(-11.35,0,-60.58)
const Graph=preload("res://scripts/campaign/residential_mesh.gd")
const BLUE=Color("315562")
const BLACK=Color("182528")

class Belt extends Node3D:
	var game
	var rpm=0.
	var wheels: Array[MeshInstance3D]=[]
	func _process(delta):
		if not is_visible_in_tree(): return
		var live=game.state.get("power_done",false)
		if not live and rpm==0.: return
		rpm=move_toward(rpm,48. if live else 0.,delta*(17. if live else 8.))
		for wheel in wheels: wheel.rotate_z(-delta*rpm*TAU/60.)

func wheel_mesh() -> ArrayMesh:
	var blades=Graph.new()
	for i in 6:
		var a=Basis(Vector3.BACK,TAU*i/6.)
		var tilt=a*Basis(Vector3.RIGHT,-.274)*Basis(Vector3.BACK,.21)
		blades.soft(a*Vector3(.441,.016,0),Vector3(.546,.055,.218),.082,SAGE if i%2 else ALLOY,METAL,tilt*FACE)
		blades.box(a*Vector3(.662,.06,0),Vector3(.039,.058,.172),GOLD,METAL,tilt*FACE)
	blades.rod(Vector3.FORWARD*.101,Vector3.BACK*.122,.224,OXIDE,METAL,24)
	blades.rod(Vector3.BACK*.119,Vector3.BACK*.14,.134,ALLOY,METAL,16)
	blades.rod(Vector3.BACK*.137,Vector3.BACK*.163,.078,BLACK,METAL,6)
	return blades.bake()

func fan_walk(game):
	var belt=Belt.new()
	belt.name="Extractors"
	belt.game=game
	room.add_child(belt)
	var mesh=wheel_mesh()
	locate(BANK,PI)
	solid(Vector3(0,1.6,0),Vector3(6.72,3.2,1.688),"machine")
	# North faces the original straight. Set the motors well behind the
	# wire guard so the vanes have room to spin through a full turn.
	box(Vector3(0,1.501,-.245),Vector3(6.592,2.388,1.019),BLACK)
	box(Vector3(0,.183,0),Vector3(6.711,.366,1.677),OXIDE,BRUSH)
	box(Vector3(0,2.886,0),Vector3(6.71,.635,1.616),BLUE,SHEET)
	for i in 4:
		var x=(i-1.5)*2.173
		box(Vector3(x,1.474,0),Vector3(.182,2.332,1.591),BLUE,SHEET)
		box(Vector3(x,1.461,.809),Vector3(.079,2.171,.036),ALLOY,BRUSH)
		for y in [.371,2.559]:
			box(Vector3(x,y,.804),Vector3(.255,.198,.074),OXIDE,GLAZED)
			for side in [-1.,1.]:
				rod(Vector3(x+side*.071,y,.839),Vector3(x+side*.071,y,.858),.028,BRASS,BRUSH,6)
	for y in [.35,2.603,3.112]:
		box(Vector3(0,y,.822),Vector3(6.703,.045,.041),BRASS,BRUSH)
	for i in 3:
		var center=Vector3((i-1)*2.173,1.477,0)
		var wheel=MeshInstance3D.new()
		wheel.mesh=mesh
		wheel.visibility_range_end=28.
		wheel.transform=pose*Transform3D(Basis(Vector3.BACK,.13*i),center+Vector3.BACK*.498)
		belt.add_child(wheel)
		belt.wheels.append(wheel)
		turn(center,[Vector2(.951,.415),Vector2(.951,.684),Vector2(.918,.765),Vector2(.844,.794),Vector2(.808,.757),Vector2(.801,.258)],SAGE,BRUSH,36,FACE)
		for r in [.293,.525,.718,.831]:
			turn(center,[Vector2(r+.012,.772),Vector2(r+.012,.804),Vector2(r-.012,.804),Vector2(r-.012,.772)],ALLOY,BRUSH,32,FACE)
		for j in 12:
			var d=Vector3.RIGHT.rotated(Vector3.BACK,TAU*j/12.)
			rod(center+Vector3.BACK*.79,center+Vector3.BACK*.79+d*.874,.013,OXIDE,BRUSH,6)
		for j in 9:
			box(center+Vector3((j-4)*.163,1.374,.819),Vector3(.094,.202,.041),BLACK)
	# A separate back face: folded inspection doors with handles and
	# cable troughs, not another set of identical fan fronts.
	locate(BANK)
	for i in 6:
		var x=(i-2.5)*1.085
		var p=Vector3(x,1.452,.77)
		box(p,Vector3(1.042,2.19,.077),SAGE if i%2 else MOSS,SHEET)
		var side=1. if i%2 else -1.
		for j in 7:
			box(p+Vector3(0,.514+j*.063,.055),Vector3(.697,.041,.051),OXIDE,BRUSH,Basis(Vector3.RIGHT,-.43))
		var knob=p+Vector3(side*.403,-.122,.087)
		tube([knob+Vector3.FORWARD*.044,knob,knob+Vector3.UP*.266,knob+Vector3(0,.266,-.044)],.016,BRASS,BRUSH)
		for h in [-.803,.836]: box(p+Vector3(side*-.498,h,.047),Vector3(.086,.171,.028),ALLOY,BRUSH)
	for end in [-1.,1.]:
		for z in [-.568,.568]:
			var p=Vector3(end*3.351,.047,z)
			rod(p,p+Vector3.UP*2.94,.049,GOLD,BRUSH)
			for y in [.18,1.093,2.777]:
				rod(p+Vector3.UP*y,p+Vector3.UP*(y+.11),.072,OXIDE,BRUSH)
	# Ceiling catch channels and drain grilles follow the new aisle,
	# leaving the overhead on the existing through route untouched.
	for z in [1.36,3.19]:
		box(Vector3(.34,.004,z),Vector3(11.845,.007,.137),BLUE,BRUSH)
		for i in 61:
			box(Vector3(-5.495+i*.194,.009,z),Vector3(.026,.005,.113),ALLOY,BRUSH)
	for x in [-4.132,-1.088,1.088,4.132]:
		box(Vector3(x,3.105,2.208),Vector3(.134,.189,3.117),BLUE,BRUSH)
		box(Vector3(x,3.016,2.208),Vector3(.194,.039,3.117),ALLOY,BRUSH)
	locate(Vector3(-4.448,0,-58.637),PI*.5)
	box(Vector3(0,2.678,0),Vector3(2.535,.289,.155),BLUE,SHEET)
	enamel(Vector3(0,2.678,.082),2.062,.254,"维护廊")
	for side in [-1.,1.]:
		rod(Vector3(side,2.812,0),Vector3(side,2.966,0),.024,ALLOY,BRUSH)

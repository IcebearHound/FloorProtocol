extends Node3D
## A fixed socket on the active hardware, a moving handle at the end.
## One per work site: a different operator can turn each door's ratchet.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const Sound=preload("res://scripts/world_interaction_audio.gd")
const GRASP=Vector3(-.159,0,.071)
var lever=MeshInstance3D.new()
var grip=Marker3D.new()
var contact: Node3D
var operator_id=0
var stroke=-1
var part=-1
var ears=[]

static func driver_mesh() -> ArrayMesh:
	var m=Cast.new()
	# Hollow square-drive socket, stamped teardrop head and reverse catch.
	m.turn(Vector3.ZERO,[Vector2(.009,0),Vector2(.014,0),Vector2(.015,.002),Vector2(.015,.021),Vector2(.013,.025),Vector2(.013,.061),Vector2(0,.061)],Cast.LIGHT,Cast.ZINC,20,Cast.FACE)
	m.turn(Vector3.ZERO,[Vector2(.014,.016),Vector2(.0156,.016),Vector2(.0156,.021),Vector2(.013,.021)],Cast.SHADE,Cast.RUBBER,20,Cast.FACE)
	m.turn(Vector3.ZERO,[Vector2(0,.056),Vector2(.024,.056),Vector2(.027,.058),Vector2(.027,.079),Vector2(.024,.081),Vector2(0,.081)],Color.WHITE,Cast.ZINC,28,Cast.FACE)
	m.turn(Vector3.ZERO,[Vector2(.019,.081),Vector2(.019,.083),Vector2(0,.083)],Cast.SHADE,Cast.RUBBER,24,Cast.FACE)
	m.turn(Vector3.ZERO,[Vector2(.012,.082),Vector2(.012,.085),Vector2(.009,.087),Vector2(0,.087)],Cast.LIGHT,Cast.ZINC,20,Cast.FACE)
	m.soft(Vector3(-.057,0,.07),Vector3(.102,.016,.034),.012,Cast.LIGHT,Cast.ZINC,Cast.FACE,.003)
	m.soft(Vector3(-.054,0,.078),Vector3(.053,.001,.012),.006,Cast.SHADE,Cast.IRON,Cast.FACE,.0004)
	m.box(Vector3(-.029,.005,.082),Vector3(.012,.017,.008),Color.WHITE,Cast.ORANGE, Basis(Vector3.BACK,-.3))
	for i in 3:
		m.box(Vector3(-.073+i*.005,0,.079),Vector3(.002,.008,.0009),Color.WHITE,Cast.ZINC)
	m.turn(Vector3(0,0,.071),[Vector2(.011,.086),Vector2(.017,.088),Vector2(.020,.104),Vector2(.018,.117),Vector2(.019,.183),Vector2(.021,.207),Vector2(.018,.223),Vector2(.014,.227),Vector2(0,.227)],Color.WHITE,Cast.RUBBER,18,Basis(Vector3.BACK,PI*.5))
	for x in [.099,.108,.206,.214]:
		m.rod(Vector3(-x,0,.071),Vector3(-x-.005,0,.071),.021,Color.WHITE,Cast.ORANGE,18)
	for i in 8:
		var x=.121+.01*i
		m.rod(Vector3(-x,0,.071),Vector3(-x-.003,0,.071),.0198,Cast.SHADE,Cast.RUBBER,18)
	return m.bake()

static func cheek_mesh() -> ArrayMesh:
	var m=Cast.new()
	m.casting(Vector3(0,0,-.013),Vector3(.053,.118,.022),.007,Cast.ZINC)
	m.turn(Vector3.ZERO,[Vector2(.012,-.002),Vector2(.014,.004),Vector2(0,.004)],Cast.SHADE,Cast.RUBBER,18,Cast.FACE)
	m.turn(Vector3.ZERO,[Vector2(.010,.003),Vector2(.010,.013),Vector2(.009,.014),Vector2(0,.014)],Cast.LIGHT,Cast.ZINC,6,Cast.FACE)
	m.box(Vector3(0,0,.014),Vector3(.014,.003,.001),Color.WHITE,Cast.RUBBER)
	return m.bake()

func install(parent: Node3D,model: ArrayMesh,key: String):
	name="SocketTool_"+key
	parent.add_child(self)
	lever.mesh=model
	add_child(lever)
	lever.add_child(grip)
	grip.position=GRASP
	hide()
	if key=="front":
		var cheek=cheek_mesh()
		for i in 2:
			var node=MeshInstance3D.new()
			node.name="Receiver"+str(i+1)
			node.mesh=cheek
			parent.add_child(node)
			node.hide()
			ears.append(node)

func sync(doors,key: String,work: Dictionary,progress: float):
	if key=="front":
		for side in 2: ears[side].visible=progress*2.>side
	var f=doors.c.public.five_day
	var hold=f.holds.get(key+"_fit",{})
	var stage=int(work.get("stage",0))
	var elapsed=float(work.get("elapsed",0))
	var peer=int(work.get("actor",0))
	contact=null; operator_id=0
	if f.event!="D3-05" or stage>=doors.WORK_COUNTS[key] or peer<=0 or elapsed<=0. or hold.get("released",false) or int(hold.get("actor",0))!=peer:
		hide()
		return
	operator_id=peer
	if key=="inner" and stage==1:
		# The second task slides the real bolt, never another screw.
		hide()
		contact=doors.hardware.inner[0].get_node("ReleaseHandle")
		return
	# Contact follows axial travel, but the pawl can ratchet back without
	# unwinding the bolt. The screw's parent is the actual pressed plate.
	var receiver=doors.bolts[key][stage if key in ["front","shutter"] else 0].node
	global_transform=Transform3D(receiver.get_parent().global_basis.orthonormalized(),receiver.to_global(Vector3(0,0,.0035)))
	var time=clampf(elapsed/float(doors.WORK_SECONDS[key]),0.,1.)
	# Two tightening strokes with a shorter free return. Replicated elapsed
	# time, not local keyboard time, sets the actual position of the handle.
	var cycle=int(time>=.50)
	var phase=time*2.-cycle
	var torque=smoothstep(.04,.57,phase)-smoothstep(.67,.98,phase)
	lever.rotation.z=lerpf(-.26,.54,torque)
	var tooth=cycle*2+int(phase>=.57)
	if (part!=stage or tooth>stroke) and tooth%2==1:
		Sound.play(doors.c,self,"ratchet",.0,1.02 if cycle else .94)
	stroke=tooth; part=stage
	show()
	contact=grip

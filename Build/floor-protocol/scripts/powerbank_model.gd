extends RefCounted
## One die-cast extrusion and both routed end caps. Build in centimetres
## with the handset's chamfer tool, then cache the one indexed surface.
const Metal=preload("res://scripts/campaign/handset_mesh.gd")
const Finish=preload("res://shaders/bank_brush.gdshader")
const CUT=Color("d8cdbc")
const SHELL=Color("b5b3ae")
const PORT=Color("161813")
const TRIM=Color("414140")
static var mesh: ArrayMesh

# Share the machined mesh, never the connected peer's lamp state.
# A sealed unit has both charges. While the second one is transferring
# this same shell reads empty even when the next unit is still in the bag.
static var glass={}
static func readout(bank: Node3D,power,id: int) -> bool:
	var profile=power.state(id)
	var left=clampi(int(profile.get("bank_uses",0)),0,2)
	if left==0 and profile.get("source","")!="bank": left=2
	return show_charge(bank,left)

# A dropped unit belongs to its ground record, not the viewer's phone.
static func show_charge(bank: Node3D,left: int) -> bool:
	var cell=bank.get_node("Aluminium")
	if cell.get_meta("bars",2)==left: return false
	if not glass.has(left):
		var m=mesh.surface_get_material(0).duplicate()
		m.set_shader_parameter("bars",float(left))
		glass[left]=m
	cell.material_override=glass[left]
	cell.set_meta("bars",left)
	return true

static func create() -> Node3D:
	if not mesh: mesh=machine()
	var root=Node3D.new(); root.name="PowerBank"
	var unit=MeshInstance3D.new(); unit.name="Aluminium"; unit.mesh=mesh
	unit.scale=Vector3.ONE*.01
	root.add_child(unit)
	return root

static func machine() -> ArrayMesh:
	var die=Metal.new()
	var axis=Basis(Vector3.RIGHT,-PI*.5)
	die.shell(Vector3.ZERO,7.6,2.42,1.14,13.55,.12,SHELL,axis)
	for side in [-1,1]:
		die.shell(Vector3(0,6.784*side,0),7.49,2.31,1.08,.073,.031,CUT,axis)
		die.shell(Vector3(0,6.836*side,0),7.38,2.20,1.03,.060,.026,PORT,axis)
		die.shell(Vector3(0,6.885*side,0),7.25,2.09,.98,.095,.043,Color("777673"),axis)
		for x in [-2.95,2.95]:
			die.dot(Vector3(x,6.939*side,0),.212,.033,TRIM,axis)
			die.shell(Vector3(x,6.959*side,0),.155,.034,.012,.021,.007,PORT,axis)
	# Full-size USB socket with a tongue and four separate contacts.
	die.shell(Vector3(-1.36,6.941,0),1.76,.84,.143,.10,.043,CUT,axis)
	die.shell(Vector3(-1.36,6.995,0),1.55,.665,.083,.07,.029,PORT,axis)
	die.shell(Vector3(-1.36,7.049,-.124),1.15,.17,.041,.06,.019,Color("8e8778"),axis)
	for i in 4: die.shell(Vector3(-1.77+.27*i,7.079,-.084),.1,.065,.027,.02,.009,Color("b58a43"),axis)
	die.shell(Vector3(1.49,6.947,0),1.27,.52,.255,.092,.045,CUT,axis)
	die.shell(Vector3(1.49,7.002,0),1.09,.38,.18,.052,.021,PORT,axis)
	die.shell(Vector3(1.49,7.041,0),.71,.079,.033,.043,.02,Color("7d7466"),axis)
	var edge=Basis(Vector3.UP,PI*.5)
	die.shell(Vector3(3.81,3.08,0),.91,2.06,.445,.10,.046,TRIM,edge)
	die.shell(Vector3(3.89,3.08,0),.71,1.91,.35,.16,.07,CUT,edge)
	# Two individual glass slots: each corresponds to one full transfer,
	# not a decorative approximation of the phone's charge percentage.
	var face=Vector3(0,4.15,1.215)
	die.shell(face,4.84,1.586,.59,.056,.022,TRIM)
	die.shell(face+Vector3.BACK*.031,4.64,1.39,.528,.024,.011,PORT)
	for i in [-1.,1.]:
		var bulb=face+Vector3(i*1.005,0,.051)
		die.shell(bulb,1.617,.754,.22,.031,.012,Color("455458"))
		die.shell(bulb+Vector3.BACK*.014,1.426,.548,.147,.028,.009,Color("54eaba"))
		# A return on the end cap remains visible when the handset is on top.
		die.dot(Vector3(i*.303,6.957,0),.248,.055,TRIM,axis)
		die.dot(Vector3(i*.303,6.995,0),.17,.029,Color("54eaba"),axis)
	# Recessed copper collar and porcelain power glyph on the satin shell.
	die.dot(Vector3(0,1.283,1.213),2.429,.047,TRIM)
	die.dot(Vector3(0,1.283,1.242),2.19,.033,Color("cb7a35"))
	for s in [-1.,1.]:
		die.shell(Vector3(.13*s,1.285+.372*s,1.267),.294,1.097,.031,.015,.006,Color("f9efdc"),Basis(Vector3.BACK,-.567))
	die.shell(Vector3(0,1.285,1.274),.934,.185,.04,.013,.005,Color("f9efdc"),Basis(Vector3.BACK,.16))
	# Ribbed grip stops short of both rolled sides and of the key.
	for i in 12:
		var y=-5.81+.315*i
		var stroke=4.588-absf(5.5-i)*.186
		die.shell(Vector3(0,y,1.218),stroke,.117,.057,.036,.017,Color("6b6962"))
	# Reverse: an insulating data strip, two cavities and a recessed seam.
	var back=Basis(Vector3.UP,PI)
	die.shell(Vector3(0,-4.093,-1.219),4.36,3.749,.286,.039,.016,TRIM,back)
	for i in 7:
		var width=[3.4,2.1,1.6,3.4,3.4,3.2,2.7][i]
		die.shell(Vector3(1.7-width*.5,-3.083-i*.361,-1.243),width,.088,.014,.013,.005,CUT,back)
	for s in [-1.,1.]:
		die.shell(Vector3(s*.778,3.262,-1.217),.325,2.55,.158,.04,.017,TRIM,back)
	var data=[]; data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=die.points; data[Mesh.ARRAY_NORMAL]=die.normals
	data[Mesh.ARRAY_COLOR]=die.colors; data[Mesh.ARRAY_INDEX]=die.faces
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var finish=ShaderMaterial.new(); finish.shader=Finish
	finish.set_shader_parameter("bars",2.)
	finish.set_shader_parameter("brush",preload("res://assets/fieldwork/old_zinc.png"))
	result.surface_set_material(0,finish)
	return result

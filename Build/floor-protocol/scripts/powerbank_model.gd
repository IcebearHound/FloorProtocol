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
	for i in 3:
		var x=(i-1)*1.06
		die.dot(Vector3(x,4.34,1.211),.348,.063,TRIM)
		die.dot(Vector3(x,4.34,1.247),.206,.042,Color("60edb1"))
	var data=[]; data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=die.points; data[Mesh.ARRAY_NORMAL]=die.normals
	data[Mesh.ARRAY_COLOR]=die.colors; data[Mesh.ARRAY_INDEX]=die.faces
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var finish=ShaderMaterial.new(); finish.shader=Finish
	finish.set_shader_parameter("brush",preload("res://assets/fieldwork/old_zinc.png"))
	result.surface_set_material(0,finish)
	return result

extends RefCounted
## The original pallet kit seen close up, in hand and behind the broken pane.
## Keep the live edge of Pallet.002 and its six actual scene instances.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const Fold=preload("res://scripts/campaign/folding_screen.gd")
const INWARD=Basis(Vector3.RIGHT,-PI*.5)
var closed: ArrayMesh
var clips: ArrayMesh

# Pallet.002 was meant to lie against other boards. Its 40 triangles
# face inwards and there is no back. Close the matching sawn outline;
# a double-sided rendering of the far face leaves a 35 mm hollow shell.
static func finish(source: Mesh) -> ArrayMesh:
	var a=source.surface_get_arrays(0)
	var points=a[Mesh.ARRAY_VERTEX]
	var indices=a[Mesh.ARRAY_INDEX]
	var normals=a[Mesh.ARRAY_NORMAL]
	var rear=source.get_aabb().position.z
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,indices.size(),3):
		for j in [0,2,1]:
			var n=indices[i+j]
			tool.set_normal(-normals[n])
			# Plane the hidden face flush before capping it; the original
			# lower lip varied by 2.8 mm along this edge.
			var at=points[n]
			if at.z<0.: at.z=rear
			tool.add_vertex(at)
		if normals[indices[i]].z>-.99: continue
		for j in 3:
			var v=points[indices[i+j]]
			tool.set_normal(Vector3.FORWARD)
			tool.add_vertex(Vector3(v.x,v.y,rear))
	tool.index()
	return tool.commit()

static func grain(bounds: AABB,row: int) -> ShaderMaterial:
	var wood=ShaderMaterial.new()
	wood.shader=Fold.Timber
	wood.set_shader_parameter("ash",Fold.Ash)
	# The local plank has 3 m of grain; scale to the opening only once
	# in the parent transform. Stagger both faces along the same ash scan.
	var dx=(.87 if row%2==0 else -.87)/bounds.size.x
	var offset=.19+fmod(.382*row,.68)
	wood.set_shader_parameter("mapping",Vector4(dx,-.46,.5,offset))
	wood.set_shader_parameter("half_board",Vector2(bounds.size.x,bounds.size.y)*.5)
	wood.set_shader_parameter("cut",float(row+3))
	return wood

# Thin orange wraps mark the grip side of the kit. A different number
# of breaks on the upper edge can be read from above the stack.
static func paint(holder: Node3D,row: int):
	var wrap=Cast.new()
	var x=-.115
	var width=.074
	wrap.box(Vector3(x,0.,-.0179),Vector3(width,.2805,.0011),Color.WHITE,Cast.ORANGE)
	for edge in [-1,1]: wrap.box(Vector3(x,.1402*edge,0),Vector3(width,.001,.036),Color.WHITE,Cast.ORANGE)
	wrap.box(Vector3(x,0.,.0179),Vector3(width,.2805,.0011),Color.WHITE,Cast.ORANGE)
	wrap.box(Vector3(x,.071,-.0187),Vector3(width,.012,.0006),Cast.LIGHT,Cast.ZINC)
	for i in row+1:
		var pos=x-.025+i*.010
		wrap.box(Vector3(pos,.141,0),Vector3(.005,.0007,.022),Color("343238"),Cast.ZINC)
		wrap.box(Vector3(pos,.116,-.0187),Vector3(.005,.034,.0006),Color("28262a"),Cast.ZINC)
	wrap.attach(holder,"StockBand")

static func lugs(width: float) -> ArrayMesh:
	var fixture=Cast.new()
	for sign_x in [-1,1]:
		var toe=Vector3(sign_x*(width*.5-.026),.012,-.019)
		# Bend the tab back around the edge into the fixed jamb socket.
		fixture.box(Vector3(sign_x*(width*.5+.002),.012,.005),Vector3(.005,.083,.049),Cast.SHADE,Cast.ZINC)
		fixture.box(Vector3(sign_x*(width*.5-.017),.012,.022),Vector3(.043,.077,.010),Cast.SHADE,Cast.ZINC)
		fixture.soft(toe,Vector3(.063,.006,.094),.008,Color.WHITE,Cast.ZINC,INWARD,.0015)
		for side in [-1,1]:
			fixture.stud(toe+Vector3(0,side*.024,-.0026),.83,INWARD)
	return fixture.bake()

func prepare(holder: Node3D,model: Node3D,width: float,row: int):
	var shell=model.find_children("*","MeshInstance3D",true,false)[0]
	if not closed:
		closed=finish(shell.mesh)
		clips=lugs(width)
	shell.mesh=closed
	shell.material_override=grain(closed.get_aabb(),row)
	paint(holder,row)
	var screws=MeshInstance3D.new()
	screws.name="FrameFasteners"
	screws.mesh=clips
	screws.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(screws)
	if row==2:
		var knuckle=Marker3D.new()
		knuckle.name="OutsideTap"
		knuckle.position=Vector3(0,0,.285)
		holder.add_child(knuckle)
		resonator=shell.material_override
		skin=holder.get_node("StockBand")
		depth=closed.get_aabb().size.z/.035

var resonator: ShaderMaterial
var skin: MeshInstance3D
var depth=1.0

func flex(metres: float):
	if not is_instance_valid(skin): return
	skin.position.z=-metres
	resonator.set_shader_parameter("flex",depth*metres)

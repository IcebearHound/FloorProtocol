extends "res://scripts/campaign/residential_mesh.gd"
## Local +Z points into the lobby. This fitting has no collision and never
## changes the original leaf, lock, visitor trigger or peephole frustum.
const Record=preload("res://scripts/campaign/meter_record.gd")
const Type=preload("res://scripts/registry_skin.gd")
const FORM=preload("res://shaders/carbon_copy.gdshader")
const FACE=Basis(Vector3.RIGHT,PI*.5)
const TARNISH=Color("b18155")
const COPPER=Color("ebac6a")
const SKIN=preload("res://shaders/waterlogged.gdshader")
var fitting: Node3D
var flap: MeshInstance3D
var sheet: MeshInstance3D
var label: Label3D
var fingers: Node3D
var installed: MeshInstance3D
var paper=ShaderMaterial.new()
var seeded=false
var state=""
var amount=0.
var current=0.
var cast=1
var pressed=false

func install(pivot: Node3D):
	var door=pivot.get_node("Door")
	var bounds=door.transform*door.get_aabb()
	var hardware=pivot.get_node_or_null("HallBrass")
	if hardware: cast=hardware.layers
	fitting=Node3D.new(); fitting.name="InsideCarbon"; pivot.add_child(fitting)
	fitting.transform=Transform3D(Basis(Vector3.UP,PI),Vector3(bounds.get_center().x,1.024,-bounds.size.z*.5-.016))
	var throat=preload("res://scripts/campaign/residential_mesh.gd").new()
	throat.soft(Vector3.ZERO,Vector3(.235,.002,.034),.002,Color("0c1111"),GLAZE,FACE)
	for x in [-.108,.108]:
		throat.rod(Vector3(x-.009,.019,.003),Vector3(x+.009,.019,.003),.0035,TARNISH,METAL,10)
	throat.mount(fitting,"Opening",cast,9.)
	var lid=preload("res://scripts/campaign/residential_mesh.gd").new()
	lid.soft(Vector3(0.,-.016,.004),Vector3(.227,.004,.032),.002,Color("e3c89b"),METAL,FACE)
	lid.rod(Vector3(-.095,-.031,.007),Vector3(.095,-.031,.007),.0011,TARNISH,METAL)
	flap=lid.mount(fitting,"Visor",cast,10.)
	flap.position=Vector3(0,.018,.002)
	var backing=preload("res://scripts/campaign/residential_mesh.gd").new()
	backing.soft(Vector3(0.,-.025,.002),Vector3(.243,.009,.019),.006,COPPER,METAL,FACE)
	for x in [-.112,.112]:
		backing.rod(Vector3(x,-.024,.004),Vector3(x,-.024,.01),.005,INK,GLAZE,8)
		backing.box(Vector3(x,-.024,.011),Vector3(.007,.001,.001),BRASS,METAL,Basis(Vector3.BACK,x*7))
	installed=backing.mount(fitting,"Shim",cast,12.)
	installed.hide()
	create_letter()
	create_hand()
	fitting.hide()

func create_letter():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Broad curve at the throat, crease at a third, curled torn edge.
	var profile=[Vector2(.003,-.003),Vector2(.027,0.),Vector2(.041,.005),Vector2(.052,.018),Vector2(.057,.026),Vector2(.059,.041),Vector2(.059,.082),Vector2(.064,.12),Vector2(.072,.139)]
	var stride=17
	for row in profile.size():
		var p=profile[row]
		for i in stride:
			var u=i/16.
			var v=(p.y+p.x*.57)/.18
			var x=(u-.5)*.174-v*.009
			var z=p.x+.004*(u-.5)*v
			var edge=.0014*sin(i*6.9) if row==profile.size()-1 else 0.
			st.set_uv(Vector2(u,v)); st.add_vertex(Vector3(x,-p.y-edge,z))
			if row==0 or i==0: continue
			var j=row*stride+i
			for index in [j-stride-1,j-stride,j,j-stride-1,j,j-1]:
				st.add_index(index)
	st.generate_normals()
	paper.shader=FORM
	sheet=MeshInstance3D.new()
	sheet.mesh=st.commit()
	sheet.name="CarbonCopy"; sheet.layers=cast; sheet.material_override=paper
	sheet.visibility_range_end=12.
	fitting.add_child(sheet)
	label=Label3D.new()
	label.font=Type.DISPLAY; label.font_size=42; label.outline_size=0
	label.pixel_size=.00037; label.shaded=true
	label.alpha_cut=Label3D.ALPHA_CUT_DISCARD
	label.modulate=Color("152e2c")
	label.layers=cast; label.visibility_range_end=4.5
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position=Vector3(-.003,-.061,.063)
	label.rotation.x=-.11
	sheet.add_child(label)

func create_hand():
	fingers=Node3D.new()
	fingers.name="Knuckles"
	fitting.add_child(fingers)
	# Distal joints curl over the moving edge; none can be seen at rest.
	for i in 4:
		var b=preload("res://scripts/campaign/residential_mesh.gd").new()
		var length=[.052,.071,.061,.042][i]
		var root=Vector3(-.052+i*.021,-.007,.003)
		var tip=Vector3(0.,-length,.075)
		var joints=PackedVector3Array([Vector3.ZERO,Vector3(0,.009,.037),Vector3(0,.008,.05),Vector3(0,.004,.061),Vector3(0,-.003,.069),Vector3(0,-.011,.074),tip+Vector3(0,.024,-.001),tip+Vector3(0,.018,.002),tip+Vector3(0,.013,.001),tip+Vector3(0,.008,.0),tip,tip+Vector3(0,-.004,-.001),tip+Vector3(0,-.006,-.002)])
		var radii=[.010,.009,.0096,.010,.0098,.0088,.0073,.0089,.0079,.0075,.0077,.006,.0027]
		b.use(PAINT)
		for j in joints.size():
			var tangent=(joints[mini(j+1,joints.size()-1)]-joints[maxi(j-1,0)]).normalized()
			var back=Vector3.RIGHT.cross(tangent)
			for k in 14:
				var r=Vector2.from_angle(TAU*k/14.)
				var n=Vector3.RIGHT*r.x+back*r.y
				var delta=Vector3.RIGHT*r.x+back*r.y*.88
				b.point(joints[j]+delta*radii[j],n,Color.WHITE)
			if j>0: b.join(b.count-28,14)
		b.cap(b.count-14,14,true)
		b.soft(tip+Vector3(0.,.004,.00655),Vector3(.0097,.0021,.016),.0038,Color.BLACK,PAINT,FACE,.00084)
		var finger=b.mount(fingers,"Finger"+str(i),cast,7.5)
		var skin=ShaderMaterial.new()
		skin.shader=SKIN; skin.set_shader_parameter("length_m",length)
		finger.material_override=skin
		finger.position=root
		finger.rotation.z=.086*(i-1.)
		finger.rotation.y=.053*(i-1.4)
	fingers.hide()

func update(next: String,t: float,age: float,delta: float,near: bool):
	if not is_instance_valid(fitting): return
	if next!=state:
		state=next
		current=-1.
		installed.visible=state=="sealed"
		label.text="槐 荫 水 务" if state=="letter" else "水 工 回 联" if state=="listen" else "空 户 留 存"
		paper.set_shader_parameter("paper",Color("fdebba") if state=="letter" else Color("c2dfd8") if state=="listen" else Color("f2d7cb"))
		if not seeded:
			seeded=true; amount=1. if Record.place(state)==Record.DOOR else 0.
		if state=="listen": paper.set_shader_parameter("wet",0.)
		else: paper.set_shader_parameter("wet",.43 if state=="decide" else 0.)
	var goal=1. if Record.place(state)==Record.DOOR else 0.
	if amount!=goal: amount=move_toward(amount,goal,delta*(1.67 if goal>0. else 5.5))
	var motion=age>=0. and next=="listen" and near
	var idle=goal==amount and not motion and not pressed and current==amount
	var active=amount>.001 or installed.visible
	if fitting.visible!=active: fitting.visible=active
	if not active:
		current=0.; pressed=false
		return
	if idle: return
	var pull=0.
	var beat=0.
	if motion:
		pull=smoothstep(2.69,4.74,age)*(1.-smoothstep(5.91,6.08,age))
		for mark in Record.TAPS:
			if age>=mark: beat=maxf(beat,exp(-14.*(age-mark)))
		fingers.visible=pull>.001
		if fingers.visible:
			for i in 4:
				var digit=fingers.get_child(i)
				var extent=smoothstep(.082*i,.71+.074*i,pull)
				digit.visible=extent>.005
				digit.scale=Vector3(1.,maxf(.008,extent),maxf(.008,extent))
				digit.rotation.x=.12*beat-.055*sin(t*5.4+i)
		paper.set_shader_parameter("flex",beat*.005-.0023*pull)
		paper.set_shader_parameter("wet",smoothstep(3.4,5.8,age))
	elif pressed:
		fingers.hide()
		paper.set_shader_parameter("flex",0.)
		if state=="listen": paper.set_shader_parameter("wet",0.)
	pressed=motion
	current=amount
	var rise=smoothstep(0.,1.,amount)
	sheet.visible=amount>.001
	sheet.scale=Vector3(1.,maxf(.001,rise),.3+.7*rise)
	sheet.position.z=-.027*(1.-rise)
	flap.rotation.x=-1.09*rise-.32*pull-.135*beat

extends RefCounted
## Distinct primary, covert and tail feathers sit on the indexed hen.
## Each feather is cupped around its shaft, with a nick in one edge.
const PLUMAGE=preload("res://shaders/hen_plumage.gdshader")
const CHEST=Color("b76938")
const BUFF=Color("df9a56")
const CHAR=Color("503025")
const TAIL=Color("382828")
var paper=SurfaceTool.new()
var index=0
var coated=[]
var floor_curve=PackedFloat32Array()

func _init():
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)

func feather(start: Vector3,tip: Vector3,bow: Vector3,across: Vector3,width: float,dye: Color,slit=10):
	var forward=(tip-start).normalized()
	var axis=across.slide(forward).normalized()
	var normal=forward.cross(axis).normalized()
	const SHAPE=[.055,.18,.34,.52,.68,.77,.87,.94,.985,1.,.966,.934,.88,.757,.582,.341,.028]
	for i in SHAPE.size():
		var t=i/16.
		var spine=start.lerp(tip,t)+bow*(t*(1.-t)*4.)
		for j in 7:
			var x=(j-3)/3.
			var nib=.58 if i==slit and j==0 or i==slit-4 and j==6 else 1.
			var radius=width*SHAPE[i]
			var y=.169*(1.-pow(absf(x),1.36))+.041*sin(t*13.2+x)*x
			var v=spine+axis*x*radius*nib+normal*radius*y+forward*radius*.29*x*x
			var ink=dye.lerp(BUFF,.1*absf(x)).darkened(.12*(1.-t))
			paper.set_uv(Vector2(.5+.5*x,t))
			paper.set_color(ink.srgb_to_linear())
			paper.add_vertex(v)
			if i and j:
				for k in [-8,-7,-1,-7,0,-1]: paper.add_index(index+k)
			index+=1

func layer(parent: Node3D,wild: bool) -> MeshInstance3D:
	paper.generate_normals()
	var mesh=MeshInstance3D.new()
	mesh.name="FoldedVanes" if wild else "ShedFlightFeathers"
	var mat=ShaderMaterial.new(); mat.shader=PLUMAGE
	mat.set_shader_parameter("quills",true)
	mat.set_shader_parameter("shed",not wild)
	paper.set_material(mat); mesh.mesh=paper.commit()
	parent.add_child(mesh)
	if wild: coated.append(mesh)
	return mesh

func mantle(holder: Node3D):
	for s in [-1.,1.]:
		var lateral=Vector3(s,0,0)
		# Long flight feathers fold over the back of the existing wings.
		for j in 9:
			var t=j/8.
			var start=Vector3(.065*s,.191+.038*t,-.052+.024*t)
			var tip=Vector3(s*(.063-.028*t),.132+.107*t,.082+.064*t)
			var ink=CHAR.lerp(CHEST,.12+.66*t)
			feather(start,tip,lateral*.029+Vector3.UP*.008,Vector3.UP,.018,ink,9+j%4)
		for row in 3:
			for j in 7:
				var t=j/6.
				var start=Vector3(s*(.065-.009*row),.205+.033*t+.009*row,-.073+.069*t-.013*row)
				var end=Vector3(s*(.093-.017*absf(t-.5)),.145+.065*t+.02*row+.008*cos(j*19.8+row*1.6),.015+.065*t-.029*row+.007*sin(j+row))
				var ink=CHEST.lerp(BUFF,.35*t+.12*row).darkened(.11+.11*sin(j*3.8+row))
				feather(start,end,lateral*.014,Vector3(0,1.,.15),.016,ink,9+(j+row)%6)
		# Sickle tips are a little asymmetrical, even at rest.
		for j in 5:
			var t=j*.25
			var end=Vector3(s*(.061-.05*t),.255+.091*t+.004*s,.183+.031*t+.007*sin(6.*t))
			var shade=TAIL.lerp(CHAR,t*.92)
			feather(Vector3(s*.021,.225+.014*t,.072),end,Vector3(s*.009,.032,-.018),Vector3(s,.72,0),.021,shade,10+j)
		# A ruff follows the lower neck down toward the breast.
		for j in 9:
			var t=j*.125
			var a=t*PI
			var start=Vector3(s*.032*sin(a),.327+.006*sin(21.*t),-.096-.036*cos(a))
			var end=Vector3(s*.074*sin(a),.248+.025*t+.006*sin(j*2.),-.067-.074*cos(a))
			var normal=Vector3(s*sin(a),.05,-cos(a))
			feather(start,end,normal*.011,normal.cross(Vector3.UP),.015,BUFF.lerp(CHEST,t),12)
	layer(holder,true)

func scatter() -> Node3D:
	var root=Node3D.new(); root.name="ShedCoverts"
	var data=[
		[Vector2(.17,-.128),-1.37,.106,BUFF],
		[Vector2(.126,.126),2.24,.073,CHEST],
		[Vector2(-.107,.117),1.05,.132,CHAR],
		[Vector2(-.161,-.111),.5,.088,Color("bfa681")],
		[Vector2(-.243,-.044),1.81,.062,BUFF],
		[Vector2(.22,.066),.96,.068,CHAR]]
	for f in data:
		var v=Vector3(f[0].x,.004,f[0].y)
		var spine=Vector3(cos(f[1]),0,sin(f[1]))
		var side=Vector3.UP.cross(spine)
		feather(v-spine*.022,v+spine*float(f[2]),Vector3.UP*.007+side*.012,side,.014,f[3],12)
	layer(root,false)
	return root

func fit(hen: Node3D):
	var shape=PackedVector2Array()
	for node in hen.find_children("*","MeshInstance3D",true,false):
		if not node.mesh: continue
		var transform=hen.global_transform.affine_inverse()*node.global_transform
		for layer_id in node.mesh.get_surface_count():
			var original=node.get_active_material(layer_id)
			if not original is BaseMaterial3D: continue
			var coat=ShaderMaterial.new(); coat.shader=PLUMAGE
			coat.set_shader_parameter("to_hen",transform)
			coat.set_shader_parameter("to_mesh",transform.affine_inverse())
			coat.set_shader_parameter("source",original.albedo_texture)
			coat.set_shader_parameter("down",original.albedo_color)
			coat.set_shader_parameter("coloured",original.vertex_color_use_as_albedo)
			node.set_surface_override_material(layer_id,coat)
			for v in node.mesh.surface_get_arrays(layer_id)[Mesh.ARRAY_VERTEX]:
				var p=transform*v
				if p.x<=0. or p.y<.01: shape.append(Vector2(p.x,p.y))
		node.extra_cull_margin=.12
		coated.append(node)
	mantle(hen)
	# The rolling silhouette rests first on a toe and then a wing. Cache
	# the support heights from the existing mesh rather than fixing its Y.
	for i in 22:
		var rad=i*PI/42.
		var normal=Vector2(sin(rad),cos(rad))
		var low=0.
		for p in shape: low=maxf(low,-p.dot(normal))
		floor_curve.append(low+.006*smoothstep(17.,21.,i))

func move(hen: Node3D,time: float,travel: float,step_size: float,fall: float):
	var live=1.-smoothstep(.01,.77,fall)
	var pulse=Vector4(travel,step_size*live,fmod(time,120.),live)
	for m in coated: m.set_instance_shader_parameter("gait",pulse)
	var amount=clampf(fall,0.,1.)*21.
	var start=mini(20,floori(amount))
	hen.rotation=Vector3(0.,.043*sin(time*5.)*live,fall*PI*.5)
	hen.position.y=lerpf(floor_curve[start],floor_curve[start+1],amount-start)

static func transfer() -> Node3D:
	# One wet mark and broken drag, fixed at the landing point. No decal
	# follows the live bird, and the debris leaves with the sealed bag.
	var root=Node3D.new(); root.name="DoorTrace"
	var trace=SurfaceTool.new()
	trace.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wax=StandardMaterial3D.new()
	wax.vertex_color_use_as_albedo=true
	wax.vertex_color_is_srgb=true
	wax.roughness=.68
	wax.metallic_specular=.12
	wax.cull_mode=BaseMaterial3D.CULL_DISABLED
	trace.set_material(wax)
	var mark=MeshInstance3D.new(); mark.name="Scuff"
	var first=0
	for i in 21:
		var at=Vector3(-.042,.002,-.106)
		var r=Vector2(.086,.056)
		if i:
			var t=i/20.
			at+=Vector3(-.245*t,.00014*i,sin(16.*i)*(.022+.059*t))
			r*=.05+.32*pow(1.-t,2.)
			r.y*=.58+absf(sin(i))
		trace.set_color(Color("431b15"))
		trace.add_vertex(at)
		for j in 81:
			var a=TAU*j/80.
			var radius=.95+.08*cos(7.*a+i)+.11*sin(5.*a-i)+.044*sin(13.*a)+.025*cos(31.*a+i)
			trace.set_color(Color("79261b").darkened(.11+.12*sin(4.*a)))
			trace.add_vertex(at+Vector3(r.x*sin(a),0.,r.y*cos(a))*radius)
			if j:
				for q in [first,first+j,first+j+1]: trace.add_index(q)
		first+=82
	trace.generate_normals()
	mark.mesh=trace.commit()
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mark)
	return root

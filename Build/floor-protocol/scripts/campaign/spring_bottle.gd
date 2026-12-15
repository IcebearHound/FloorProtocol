extends RefCounted
## One reusable bottle for the bag, skinned hand, water point and care stock.
## Dimensions in mm until the final mesh; preserve the 20 cm grip and lip.
const LABEL=preload("res://assets/fieldwork/spring_label.png")
const DEW=preload("res://assets/fieldwork/dew_height.png")
const PET=preload("res://shaders/clear_pet.gdshader")
const SEA=Color("10488e")
const CLEAR=Color("b4d4dc")
const PATH="WaterBottle2/WaterBottle"
enum { BODY, BAND, CAP, PLAIN }
static var sealed: ArrayMesh
static var opened: ArrayMesh
static var neck: ArrayMesh

static func make(open: bool=false) -> Node3D:
	if not sealed: cast_bottle()
	var holder=Node3D.new(); holder.name="Held_water"
	holder.set_meta("spring_bottle",true)
	var model=Node3D.new(); model.name="WaterBottle2"; holder.add_child(model)
	var body=MeshInstance3D.new(); body.name="WaterBottle"
	body.mesh=opened if open else sealed; model.add_child(body)
	var mouth=MeshInstance3D.new(); mouth.name="OpenSpout"
	mouth.mesh=neck; mouth.visible=open; holder.add_child(mouth)
	return holder

static func uncork(holder: Node3D,open: bool):
	var mouth=holder.get_node("OpenSpout")
	if mouth.visible==open:return
	var body=holder.get_node(PATH)
	body.mesh=opened if open else sealed
	mouth.visible=open
	if not open: body.set_instance_shader_parameter("water_fill",1.)

static func level(holder: Node3D,value: float):
	holder.get_node(PATH).set_instance_shader_parameter("water_fill",clampf(value,0.,1.))

static func after_sip(t: float) -> float:
	return 1.-.94*smoothstep(.76,1.18,t)

static func resin(tint: Color,roughness: float) -> StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=tint; m.roughness=roughness; m.metallic_specular=.46
	m.vertex_color_use_as_albedo=true; m.vertex_color_is_srgb=true
	return m

static func cast_bottle():
	var plastic=ShaderMaterial.new(); plastic.shader=PET; plastic.set_shader_parameter("dew",DEW)
	var print_mat=resin(Color.WHITE,.45)
	print_mat.albedo_texture=LABEL
	print_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var profile=[
		[0,-88],[8,-91],[16,-97],[20,-100],[24,-100],[28.4,-97],[30,-91],
		[30,-85],[29.7,-82],[28.7,-80.8],[29.8,-79],[30,-76]]
	# A pinched waist and five rounded grip channels, with a shallow twist.
	for i in 5:
		var h=-74+i*10
		var r=29.7-1.18*sin(i*PI*.25)
		profile.append_array([[r,h],[r-1.6,h+2.2],[r-1.7,h+3.1],[r-.3,h+5.3],[r,h+7.2]])
	profile.append_array([[30,-23],[30,-18],[29.35,-16.8],[28.8,-16.3],
		[28.8,39],[29.7,40],[30,41.2],[29.8,44],[28.7,46],[29.25,48],
		[29.3,50.2],[28.4,54.8],[27.6,56.2],[26.3,57],[26.7,58.8],
		[24.3,64],[19.1,69],[13.6,73.8],[11.8,77],[11.45,81.5],[11.45,84]])
	opened=ArrayMesh.new()
	section(opened,profile,48,BODY,plastic)
	section(opened,[[29.32,-16.36],[29.32,39.4]],48,BAND,print_mat)
	var collar=resin(Color.WHITE,.29)
	section(opened,[[11.3,78.3,CLEAR],[14.6,78.55,CLEAR],[14.6,79.6,Color.WHITE],[11.4,80,CLEAR],
		[11.4,81,SEA],[12.6,81.15,SEA],[12.6,84.65,Color("2476c0")],[10.8,84.75,SEA]],40,PLAIN,collar)
	# Swap one mesh at the tamper ring. Each copy owns only its instance
	# state; uncapping a drink cannot unseal any other bottle.
	sealed=opened.duplicate()
	section(sealed,[[0,84.75],[12.8,84.75],[13.25,85.2],[13.3,86.5],[13.3,87.1],
		[13.35,98.2],[13.05,99.3],[12.4,100],[11.1,100],[10.7,99.66],[0,99.66]],
		96,CAP,resin(Color("165597"),.36))
	neck=ArrayMesh.new()
	var threads=[[11.,83.,CLEAR],[11.,87.6,CLEAR]]
	for i in 3:
		var h=87.9+3.1*i
		threads.append_array([[11.9,h,CLEAR],[12.15,h+.55,Color("e1f6fa")],[11.,h+1.3,CLEAR],[11.,h+2.66,Color("87adba")]])
	threads.append_array([[11.,99.,CLEAR],[10.8,100.,Color.WHITE],[9.3,100.,CLEAR],[9.,99.,Color("789ba7")],[9.,88.,Color("23445c")],[0,88.,Color("162b36")]])
	section(neck,threads,36,PLAIN,collar)

static func contour(row: Array,sector: int,steps: int,pattern: int) -> Vector3:
	var r=float(row[0]); var y=float(row[1])
	var a=TAU*posmod(sector,steps)/steps
	if pattern==BAND:a+=PI-.59
	var elliptic=smoothstep(14.,26.,r)
	if pattern==BODY:
		if y< -85.:
			var groove=(.5+.5*cos(6.*a))*smoothstep(5.,18.,r)
			y+=groove*6.5*(1.-smoothstep(-96.,-85.,y))
			r-=groove*3.2*(1.-smoothstep(-97.,-85.,y))
		elif y< -20.:
			y+=1.4*sin(2.*a+.026*y)
		elif y>50.:
			r+=.48*cos(9.*a+.078*y)*smoothstep(50.,56.,y)*(1.-smoothstep(63.,72.,y))
	if pattern==CAP and y>87. and y<99. and sector%3==1: r-=.52
	return Vector3(sin(a)*r*(1.-.069*elliptic),y,cos(a)*r*(1.+.071*elliptic))*.001

static func section(mesh: ArrayMesh,profile: Array,steps: int,pattern: int,m: Material):
	var data=[]; data.resize(Mesh.ARRAY_MAX)
	var pos=PackedVector3Array(); var normal=PackedVector3Array()
	var tangent=PackedFloat32Array(); var tex=PackedVector2Array()
	var tint=PackedColorArray(); var indices=PackedInt32Array()
	for i in profile.size():
		var row=profile[i]
		for j in steps+1:
			var at=contour(row,j,steps,pattern)
			var across=contour(row,j+1,steps,pattern)-contour(row,j-1,steps,pattern)
			if across.is_zero_approx():across=Vector3.RIGHT
			across=across.normalized()
			var rise=contour(profile[mini(i+1,profile.size()-1)],j,steps,pattern)-contour(profile[maxi(0,i-1)],j,steps,pattern)
			var n=across.cross(rise).normalized()
			if is_zero_approx(float(row[0])):n=Vector3.DOWN if i==0 else Vector3.UP
			pos.append(at); normal.append(n)
			tangent.append_array(PackedFloat32Array([across.x,across.y,across.z,-1.]))
			tex.append(Vector2(float(j)/steps,1.-i if pattern==BAND else .5-at.y*5.))
			tint.append(row[2] if row.size()>2 else Color.WHITE)
			if i and j:
				var k=pos.size()-1
				if not is_zero_approx(float(profile[i-1][0])): indices.append_array(PackedInt32Array([k-steps-2,k-1,k-steps-1]))
				if not is_zero_approx(float(row[0])): indices.append_array(PackedInt32Array([k-1,k,k-steps-1]))
	data[Mesh.ARRAY_VERTEX]=pos; data[Mesh.ARRAY_NORMAL]=normal; data[Mesh.ARRAY_TANGENT]=tangent
	data[Mesh.ARRAY_TEX_UV]=tex; data[Mesh.ARRAY_COLOR]=tint; data[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(mesh.get_surface_count()-1,m)

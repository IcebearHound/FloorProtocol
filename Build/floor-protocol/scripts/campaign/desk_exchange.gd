extends RefCounted
## One set of shared castings. Ink and index stay put when the wheel winds.
const Cast=preload("res://scripts/campaign/exchange_cast.gd")
const PIN=preload("res://assets/fonts/Oswald-Variable.ttf")
const FLEX=preload("res://shaders/extension_cord.gdshader")
const HALL="five_hall_set"
const BED="five_bed_set"
const SETS={HALL:"HallTelephone",BED:"BedsideTelephone"}
const ORIGIN=Transform3D(Basis.IDENTITY,Cast.SET)

static func numerals() -> ArrayMesh:
	var ink=StandardMaterial3D.new()
	ink.albedo_color=Color("261c17"); ink.roughness=.82
	var print_face=SurfaceTool.new()
	print_face.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis=Basis(Vector3.RIGHT,-PI*.5)
	for i in 10:
		var digit=TextMesh.new()
		digit.font=PIN; digit.font_size=72; digit.pixel_size=.000223
		digit.text=str((i+1)%10); digit.depth=.00011
		var p=Cast.direction(i)*.0784+Vector3.UP*.00088
		var center=digit.get_aabb().get_center()
		print_face.append_from(digit,0,Cast.DIAL*Transform3D(axis,p-axis*center))
	print_face.set_material(ink)
	return print_face.commit()

static func curl() -> ArrayMesh:
	var builder=Cast.new()
	var path=PackedVector3Array()
	const N=280
	var a=Cast.PLUG-Vector3(.01,0,0)
	var d=ORIGIN*Cast.JACK
	var b=Vector3(-.196,.001,.036)
	var c=Vector3(-.21,.013,-.032)
	var u=Vector3.UP
	for j in N+1:
		var t=j/float(N)
		var dir=a.bezier_derivative(b,c,d,t).normalized()
		var v=dir.cross(u).normalized()
		u=v.cross(dir)
		var angle=t*TAU*22.
		var r=.0063*smoothstep(0.,.07,t)*smoothstep(0.,.09,1.-t)
		path.append(a.bezier_interpolate(b,c,d,t)+(u*cos(angle)+v*sin(angle))*r)
	builder.sweep(path,.00225,Color.WHITE,Cast.PAINT,7)
	var mesh=builder.bake()
	var arrays=mesh.surface_get_arrays(0)
	var uv=PackedVector2Array()
	for index in arrays[Mesh.ARRAY_VERTEX].size():
		var j=floori(index/7.)
		uv.append(Vector2((j if j<=N else (0 if j==N+1 else N))/float(N),0.))
	arrays[Mesh.ARRAY_TEX_UV]=uv
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.custom_aabb=AABB(Vector3(-2.,-.18,-2.),Vector3(4.,2.3,4.))
	return mesh

static func mount(parent: Node3D,key: String,mesh: Mesh,layer: int,range_end=16.) -> MeshInstance3D:
	var n=MeshInstance3D.new()
	n.name=key; n.mesh=mesh; n.layers=layer
	n.visibility_range_end=range_end
	parent.add_child(n)
	return n

static func draw_parts() -> Array:
	var body=Cast.new(); body.casing()
	var cradle=Cast.new(); cradle.plungers()
	var wheel=Cast.new(); wheel.finger_plate()
	var handle=Cast.new(); handle.receiver()
	return [body.cut_pattern(),cradle.cut_pattern(),wheel.cut_pattern(),handle.cut_pattern()]

static func install(home: Node3D,visual: Node3D,layer: int,drawings: Array=[]):
	if drawings.is_empty(): drawings=draw_parts()
	var builder=Cast.new()
	var parts=[]
	for faces in drawings: parts.append(builder.pattern_mesh(faces))
	parts.append(numerals()); parts.append(curl())
	for key in SETS:
		var up=key==BED
		visual.get_node("Phone_01" if up else "Phone").hide()
		var n=mount(home,SETS[key],parts[0],layer)
		n.position=Vector3(-6.969,4.699,-.696) if up else Vector3(1.383,1.354,1.519)
		n.rotation.y=PI*.5+(-.066 if up else .08)
		n.scale=Vector3.ONE*(.94 if up else 1.27)
		mount(n,"Fork",parts[1],layer,6.)
		mount(n,"Wheel",parts[2],layer).transform=Cast.DIAL
		mount(n,"Receiver",parts[3],layer).transform=ORIGIN
		mount(n,"Digits",parts[4],layer,6.).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cord=mount(n,"Flex",parts[5],layer,7.)
		cord.material_override=ShaderMaterial.new()
		cord.material_override.shader=FLEX
		cord.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func raise_handset(n: Node3D,lift: float,at: Transform3D):
	var t=smoothstep(0.,1.,lift)
	var handset=ORIGIN.interpolate_with(at,t)
	handset.origin.y+=.086*sin(PI*t)
	n.get_node("Receiver").transform=handset
	n.get_node("Fork").position.y=.008*smoothstep(0.,.16,lift)
	var flex=n.get_node("Flex").material_override
	flex.set_shader_parameter("takeup",handset*Cast.JACK-ORIGIN*Cast.JACK)
	flex.set_shader_parameter("raised",t)

static func rotate_wheel(n: Node3D,angle: float):
	n.get_node("Wheel").transform=Cast.DIAL*Transform3D(Basis(Vector3.UP,-angle),Vector3.ZERO)

static func wind_time(i: int) -> float:
	return .17+.032*i

static func return_time(i: int) -> float:
	return .12+.074*(i+1)

static func wheel_angle(i: int,elapsed: float) -> float:
	var start=wind_time(i)
	var end=return_time(i)
	var rewind=clampf((elapsed-start-.052)/(end-.052),0.,1.)
	return Cast.travel(i)*smoothstep(0.,start,elapsed)*(1.-rewind)

extends RefCounted
## A carbon counterfoil in the interior shutter. Build once per registration.
## Its own arc runs through the mouth: neither the stock nor the type scales.
const STOCK=preload("res://assets/night_round/ferry_stock.png")
const INDEX=preload("res://assets/fonts/Oswald-Variable.ttf")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const LENGTH=.228
const HALF=.228
const THICK=.0011
const RADIUS=1.64
const MOUTH=Vector3(0,-.055,.041)
const PAPER=Color("fff6df")
const EDGE=Color("b38b65")
const INK=Color("312220")
const AXIS=Vector2(-.077,.006)
enum { STOCK_PASS, PRINT_PASS, INK_PASS }
var counts=[0,0,0]
var dies=[SurfaceTool.new(),SurfaceTool.new(),SurfaceTool.new()]

static func install(parent: Node3D,cache: Dictionary,code: String) -> MeshInstance3D:
	var nameplate="S-"+code
	var key="Breakfast13/"+nameplate
	if not cache.has(key): cache[key]=new().print_sheet(nameplate)
	var stub=MeshInstance3D.new()
	stub.name="BreakfastThirteen"
	stub.mesh=cache[key]
	stub.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(stub)
	return stub

# Distances measured down the stock, not down the wall.
static func arc(s: float) -> Vector3:
	var a=s/RADIUS
	return Vector3(0,-RADIUS*sin(a),RADIUS*(1.-cos(a)))

static func feed(fall: float) -> Transform3D:
	# At first the unissued end is inside the solid leaf. The tip pitches
	# out with the kick of the shutter, then hangs almost vertically.
	var remaining=(1.-fall)*LENGTH
	var pitch=.154+.311*(1.-fall)+.13*sin(PI*fall)
	var basis=Basis(Vector3.RIGHT,remaining/RADIUS-pitch)*Basis(Vector3.BACK,-.021*fall)
	return Transform3D(basis,MOUTH-basis*arc(remaining))

# One pressed seam between the red queue number and the carbon serial.
static func stock(p: Vector2,h: float) -> Vector3:
	var crease=maxf(0.,1.-absf(p.x-AXIS.x)/AXIS.y)
	var rise=.00082*crease*(1.-smoothstep(.16,.192,p.y))
	# Only the torn, free corner lifts. The perforated strip stays flat.
	rise+=.0048*smoothstep(.158,HALF,p.x)*smoothstep(.21,LENGTH,p.y)
	var a=p.y/RADIUS
	return arc(p.y)+Vector3.RIGHT*p.x+Vector3(0,sin(a),cos(a))*(h+rise)

func vertex(pass_id: int,p: Vector2,h: float,c: Color,edge:=Vector3.ZERO):
	var st=dies[pass_id]
	var a=p.y/RADIUS
	st.set_uv(Vector2(.5+p.x/(2.*HALF),p.y/LENGTH))
	st.set_color(c)
	var n=Vector3(0,sin(a),cos(a))
	if p.y>.21: n=(n+Vector3.UP*.284*smoothstep(.158,HALF,p.x)).normalized()
	st.set_normal(edge if edge!=Vector3.ZERO else (-n if h<0. else n))
	st.add_vertex(stock(p,h))
	counts[pass_id]+=1

# Clockwise in printed coordinates (+y down). Reverse on the verso.
func face(q: Array,tint: Color,layer: int,depth: float):
	var st=dies[layer]
	var first=counts[layer]
	for p in q: vertex(layer,p,depth,tint)
	for i in [0,1,2,0,2,3] if depth>0. else [0,2,1,0,3,2]: st.add_index(first+i)

func sheet(q: Array):
	face(q,Color.WHITE,PRINT_PASS,THICK*.5)
	face(q,Color("e6c595"),STOCK_PASS,-THICK*.5)

func edge(a: Vector2,b: Vector2):
	var st=dies[STOCK_PASS]
	var first=counts[STOCK_PASS]
	var n=Vector3(b.y-a.y,b.x-a.x,0).normalized()
	for pair in [[a,1.],[a,-1.],[b,-1.],[b,1.]]:
		vertex(STOCK_PASS,pair[0],pair[1]*THICK*.5,EDGE,n)
	for i in [0,1,2,0,2,3]: st.add_index(first+i)

func blank():
	var cols=[-HALF,-.218,-.088,-.083,-.077,-.071,HALF]
	for row in 12:
		var top=.016*row; var end=top+.016
		for i in cols.size()-1:
			var l=cols[i]; var r=cols[i+1]
			sheet([Vector2(l,top),Vector2(r,top),Vector2(r,end),Vector2(l,end)])
		edge(Vector2(HALF,top),Vector2(HALF,end))
		edge(Vector2(-HALF,end),Vector2(-HALF,top))
	edge(Vector2(-HALF,0),Vector2(HALF,0))
	# Eleven genuine oval feed holes rather than a row of dark boxes.
	for i in 11:
		var c=Vector2(-.037+.022*i,.201)
		var outside=[]; var hole=[]
		for j in 8:
			var d=Vector2.from_angle(j*PI*.25)
			outside.append(c+d/d.abs()[d.abs().max_axis_index()]*Vector2(.011,.009))
			hole.append(c+d*Vector2(.0054,.00225))
		for j in 8:
			sheet([outside[j-1],outside[j],hole[j],hole[j-1]])
			edge(hole[j],hole[j-1])
	for band in [[-HALF,-.048],[.194,HALF]]:
		var l=band[0]; var r=band[1]
		sheet([Vector2(l,.192),Vector2(r,.192),Vector2(r,.210),Vector2(l,.210)])
	edge(Vector2(HALF,.192),Vector2(HALF,.21))
	edge(Vector2(-HALF,.21),Vector2(-HALF,.192))
	# A few paper fibres pull away with the lower strip.
	var tear=Vector2(-HALF,LENGTH-.0036)
	edge(tear,Vector2(-HALF,.21))
	for j in range(1,65):
		var next=Vector2(lerpf(-HALF,HALF,j/64.),LENGTH-.0015*(1.+sin(j*14.21))-.0027*float(j%11==0))
		sheet([Vector2(tear.x,.210),Vector2(next.x,.210),next,tear])
		edge(next,tear)
		tear=next
	edge(Vector2(HALF,.21),tear)

func stamp(serial: String):
	var die=TextMesh.new()
	die.font=INDEX; die.font_size=72; die.pixel_size=.001
	die.curve_step=3.; die.depth=0.; die.text=serial
	var box=die.get_aabb()
	var scale_by=minf(.066/box.size.y,.242/box.size.x)
	var st=dies[INK_PASS]
	var data=die.surface_get_arrays(0)
	for p in data[Mesh.ARRAY_VERTEX]:
		var delta=p-box.get_center()
		vertex(INK_PASS,Vector2(.07,.14)+Vector2(delta.x,-delta.y)*scale_by,.0008,INK)
	for i in data[Mesh.ARRAY_INDEX]: st.add_index(i)

func print_sheet(serial: String) -> ArrayMesh:
	for st in dies: st.begin(Mesh.PRIMITIVE_TRIANGLES)
	blank()
	stamp(serial)
	var mesh=ArrayMesh.new()
	for layer in dies.size():
		var mat=StandardMaterial3D.new()
		mat.albedo_texture=STOCK
		if layer==PRINT_PASS:
			# Bend the whole print with the actual paper; the open feed holes,
			# torn edge and stock on the back remain in the same three passes.
			mat.albedo_texture=load(Press.STOCK%Print.STOCK)
			var sheet_size=mat.albedo_texture.get_size()
			var start=(Vector2(Print.BREAKFAST.position)+Vector2(.5,.5))/sheet_size
			var span=(Vector2(Print.BREAKFAST.size)-Vector2.ONE)/sheet_size
			mat.uv1_offset=Vector3(start.x,start.y,0)
			mat.uv1_scale=Vector3(span.x,span.y,1)
			mat.texture_repeat=false
		mat.vertex_color_use_as_albedo=true; mat.vertex_color_is_srgb=true
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness=.9; mat.metallic_specular=.16
		if layer!=INK_PASS:
			# Dim stock return. Never wash out the black carbon lettering.
			mat.emission_enabled=true; mat.emission_texture=mat.albedo_texture
			mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
			mat.emission=Color.WHITE if layer==PRINT_PASS else PAPER
			mat.emission_energy_multiplier=.235
		dies[layer].set_material(mat)
		dies[layer].commit(mesh)
	mesh.surface_set_name(INK_PASS,serial)
	return mesh

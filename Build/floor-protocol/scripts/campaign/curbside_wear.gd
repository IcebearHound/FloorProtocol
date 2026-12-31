extends RefCounted
## A single feathered ribbon per pull-in. Coordinates are local to each
## original parking root: +Z towards the bonnet and X across the axles.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const LIFT=.0013 # above the grade, below the 3 and 5 mm contact shadows
const HALF=1.44
var coat=ShaderMaterial.new()
var meadow=ShaderMaterial.new()
var strip: SurfaceTool
var gauge: Vector2
var bay: int
var count: int

func _init():
	coat.shader=preload("res://shaders/curbside_wear.gdshader")
	# The two garden scans are already resident on this street.
	coat.set_shader_parameter("earth",preload("res://assets/threshold_lane/loam.png"))
	coat.set_shader_parameter("straw",preload("res://assets/threshold_lane/couchgrass.png"))
	coat.render_priority=-2
	meadow.shader=preload("res://shaders/curbside_meadow.gdshader")
	for key in ["earth","straw"]: meadow.set_shader_parameter(key,coat.get_shader_parameter(key))
	meadow.render_priority=coat.render_priority

func station(at: Vector2,across: Vector2,run: float,pressure: float,grass: float,rise:=0.,bend:=0.):
	for side in [-1.,1.]:
		var p=at+across*HALF*side
		strip.set_normal(Vector3.UP)
		strip.set_uv(Vector2(HALF*side,run))
		strip.set_uv2(gauge)
		strip.set_color(Color(pressure,grass,1. if bay==3 else bend,bay*.137))
		strip.add_vertex(Vector3(p.x,rise+LIFT,p.y))
	if count:
		for i in [-2,-1,1,-2,1,0]: strip.add_index(count+i)
	count+=2

func line(z: float,pressure: float,grass: float,rise:=0.):
	station(Vector2(0,z),Vector2.RIGHT,z,pressure,grass,rise)

func behind_tower(feet: Vector3):
	# The wagon pulled in from the west, on the soil beyond the pizza
	# shop return. Bend onto the rear axle, not through the two trees.
	# The inward sweep starts under the car. A straight extension of
	# both tracks behind its rear axle would run into the other bumper.
	var radius=3.42
	var turn=feet.y+.60
	var start=turn-radius*PI*.5
	station(Vector2(-10.,turn-radius),Vector2.UP,start-10.+radius,0.,.45)
	station(Vector2(-6.6,turn-radius),Vector2.UP,start-6.6+radius,.68,.73)
	for j in range(10,-1,-1):
		var a=j*PI/20.
		var axis=Vector2(cos(a),-sin(a))
		station(Vector2(-radius,turn)+radius*axis,axis,turn-radius*a,.81,.88,0.,sin(2.*a))
	line(-.37,.96,.94)
	line(feet.z,.99,1.)
	line(2.04,.68,.83)
	line(2.63,0.,.4)

func back_lane(origin: Vector3):
	# T05 and T06 leave a 3 m opening centred at x=91.06. The second
	# saloon faces out along the return, inside the tree at (88.35,-81.43).
	line(-3.04,0.,.48)
	line(-1.98,.78,.85)
	line(1.53,.98,.91)
	var east=91.06-origin.x
	var radius=4.62
	var start=east-radius
	for j in 13:
		var a=j*PI/24.
		var axis=Vector2(cos(a),sin(a))
		station(Vector2(-radius,start)+radius*axis,axis,start+radius*a,.83,.79,0.,sin(2.*a))
	# Follow the exact grade break in StreetGrades/BlockCourts. Leave
	# the raised public walk untouched; only dust carries onto the ramp.
	for z in [-78.,-72.,-65.,-61.64,-60.13,-59.05]:
		var rise=.31*maxf(0.,z+61.64)/3.18
		var run=start+radius*PI*.5+z-origin.z-radius
		var turf=1.-smoothstep(-65.,-61.64,z)
		station(Vector2(origin.z-z,east),Vector2.DOWN,run,.79*(1.-smoothstep(-63.,-59.05,z)),turf,rise)

func service_yard():
	# A bowed sweep from the open service court. Stop short of the
	# eastern planting edge at x=-38.8 and the transformer steps.
	station(Vector2(1.34,-3.77),Vector2(.77,.638),-4.33,0.,0.)
	station(Vector2(.67,-3.24),Vector2(.86,.51),-3.44,.73,0.)
	station(Vector2(.14,-2.28),Vector2(.977,.213),-2.31,.92,0.)
	line(-1.36,1.,0.)
	line(1.88,1.,0.)
	line(2.31,0.,0.)

func plaza(origin: Vector3):
	# On the back court the car reversed in. Stop the short rub on the
	# level brick, before the shop wall, not at the old northern ramp.
	if origin.z>79.76:
		line(-3.89,0.,0.)
		line(-2.41,.34,0.)
	else:
		line(62.26-origin.z,0.,0.,.15)
		line(64.76-origin.z,.49,0.)
	line(-1.6,.71,0.)
	line(1.23,.58,0.)
	line(2.35,0.,0.)

func forecourt_edge(origin: Vector3):
	# The front axle is on the verge; the rear overhang reaches the
	# 2.27 m bevel of FuelApron. The two ends differ by 16 cm.
	line(-92.56-origin.x,0.,0.,.16)
	line(-90.29-origin.x,.94,.84)
	line(-.55,.99,1.)
	line(1.51,.92,.96)
	line(2.37,0.,.68)

func fit(slot: Node3D,number: int,origin: Vector3,feet: Vector3,layer: int):
	strip=SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	bay=number
	count=0
	gauge=Vector2(feet.x,feet.z)
	match number:
		2: behind_tower(feet)
		3: service_yard()
		4: plaza(origin)
		5: forecourt_edge(origin)
		6: back_lane(origin)
	var patch=MeshInstance3D.new()
	patch.name="WheelRun"
	patch.layers=layer
	patch.mesh=strip.commit()
	patch.material_override=meadow if number in [2,6] else coat
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	patch.set_meta(&"optical_only",true)
	Street.detail(patch,55. if number==6 else 42.)
	slot.add_child(patch)
	if number==2: verge(slot,origin,layer)

# A single mesh for the sheltered T05 wall and the skirts of the two
# existing tree wells between 2 and 6. Only on level ground outside the
# door swings and the sweep of both turns. X, Z, diameter, bearing.
const POCKETS=[
	Vector4(76.45,-79.48,1.04,.7), Vector4(78.06,-79.29,.78,-1.6),
	Vector4(83.36,-81.57,.83,2.4), Vector4(84.84,-82.13,.97,-.27),
	Vector4(87.41,-81.65,.81,-2.1), Vector4(88.33,-82.33,.77,1.25),
	Vector4(89.23,-81.35,.66,-.55), Vector4(89.53,-79.47,.64,2.65)
]

func verge(slot: Node3D,origin: Vector3,layer: int):
	var litter=meadow.duplicate()
	litter.set_shader_parameter("windfall",preload("res://assets/forecourt/sophora.png"))
	litter.set_shader_parameter("tree_edge",true)
	var scatter=SurfaceTool.new()
	scatter.begin(Mesh.PRIMITIVE_TRIANGLES)
	scatter.set_material(litter)
	var bases=[]
	for spot in POCKETS:
		var base=Vector3(spot.x-origin.x,0.,spot.y-origin.z)
		bases.append(base)
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var d=(uv-Vector2(.5,.5)).rotated(spot.w)*spot.z
			scatter.set_uv(uv)
			scatter.set_normal(Vector3.UP)
			scatter.add_vertex(base+Vector3(d.x,.002,d.y))
	var mesh=scatter.commit()
	# Share a single street tuft across the pockets, including its wind
	# response. Distribute complete blades, not eight duplicate rings.
	var tuft=preload("res://scripts/campaign/avenue_fittings.gd").new().tuft(1)
	var source=tuft.surface_get_arrays(0)
	var points=source[Mesh.ARRAY_VERTEX]
	var blades=SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	blades.set_material(tuft.surface_get_material(0))
	for i in range(0,points.size(),3):
		var k=i%bases.size()
		for j in range(i,i+3):
			blades.set_normal(source[Mesh.ARRAY_NORMAL][j])
			blades.set_uv(source[Mesh.ARRAY_TEX_UV][j]*Vector2(1.,.74))
			blades.add_vertex(bases[k]+points[j]*Vector3(.42*POCKETS[k].z,.69,.31))
	blades.commit(mesh)
	var part=MeshInstance3D.new()
	part.name="BackCourtVerge"
	part.mesh=mesh
	part.layers=layer
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.set_meta(&"optical_only",true)
	Street.detail(part,27.)
	slot.add_child(part)

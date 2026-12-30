extends RefCounted
## A single feathered ribbon per pull-in. Coordinates are local to each
## original parking root: +Z towards the bonnet and X across the axles.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const LIFT=.0013 # above the grade, below the 3 and 5 mm contact shadows
const HALF=1.44
var coat=ShaderMaterial.new()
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

func station(at: Vector2,across: Vector2,run: float,pressure: float,grass: float,rise:=0.):
	for side in [-1.,1.]:
		var p=at+across*HALF*side
		strip.set_normal(Vector3.UP)
		strip.set_uv(Vector2(HALF*side,run))
		strip.set_uv2(gauge)
		strip.set_color(Color(pressure,grass,1. if bay==3 else 0.,bay*.137))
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
		station(Vector2(-radius,turn)+radius*axis,axis,turn-radius*a,.81,.88)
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
		station(Vector2(-radius,start)+radius*axis,axis,start+radius*a,.83,.79)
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
	# Existing sloped entrance of the old station. The stone stays visible.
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
	patch.material_override=coat
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	patch.set_meta(&"optical_only",true)
	Street.detail(patch,55. if number==6 else 42.)
	slot.add_child(patch)

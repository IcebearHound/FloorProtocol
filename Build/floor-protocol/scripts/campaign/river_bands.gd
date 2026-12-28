extends MeshInstance3D
## Advertising cassettes over the long benches. The printing travels on
## the evacuation train's clock; the standing service has no chapter state.
const Loops=preload("res://scripts/campaign/grab_loop.gd")
const WIDTH=1.854
const HEIGHT=WIDTH/6.
const REEL=Color("475954")
const FRAME=Color("b7aa8e")
const SLOT=Color("1c2525")
var ink:ShaderMaterial
var settings=Vector3.ZERO

static func spindle(bay:Array,side:int,leaf:int) -> Transform3D:
	var wall=Basis(Vector3.UP,PI if side>0 else 0.)
	var at=Vector3(bay[0]+leaf*.977,2.579,side*1.398)
	return Transform3D(wall*Basis(Vector3.RIGHT,.699),at)

func mount(frame:Node3D,rails):
	name="FourCrossings"
	frame.add_child(self)
	visibility_range_end=25.
	# The flanges share the fixed rail surfaces. One extra draw for the
	# eight exposed rectangles, no translucent glass on top of them.
	var paper=SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	var home=rails.pose
	var k=0
	for side in [-1,1]:
		for i in [1,2]:
			for leaf in [-1,1]:
				var local=spindle(Loops.BAYS[i],side,leaf)
				rails.pose=home*local
				cassette(rails)
				var index=(i-1)*2+(leaf+1)/2
				if side>0: index=3-index
				var window=.5 if index==1 else 1. if index==2 else 0.
				for uv in [Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE]:
					paper.set_color(Color(float(index)/3.,window if side<0 else 0.,0.))
					paper.set_normal(local.basis.z)
					paper.set_uv(uv)
					paper.add_vertex(local*Vector3((uv.x-.5)*WIDTH,(.5-uv.y)*HEIGHT,0.))
				for j in [0,1,2,0,2,3]: paper.add_index(k+j)
				k+=4
	rails.pose=home
	transform=home
	mesh=paper.commit()
	ink=ShaderMaterial.new()
	ink.shader=preload("res://shaders/river_bands.gdshader")
	ink.set_shader_parameter("scenes",preload("res://assets/after_hours/river_bands.png"))
	material_override=ink

func cassette(b):
	# Along the pitched return of the roof, clear of the window rubber
	# and pole brackets. The spine laps behind the lining at the top.
	b.box(Vector3(0,0,-.032),Vector3(1.93,.379,.059),REEL)
	b.box(Vector3(0,.143,-.067),Vector3(1.888,.073,.098),SLOT)
	b.box(Vector3(0,0,-.004),Vector3(1.891,.332,.007),SLOT)
	for end in [-1.,1.]:
		b.box(Vector3(0,.164*end,.003),Vector3(1.891,.015,.012),FRAME,b.METAL)
		b.rod(Vector3(-.959,.183*end,0),Vector3(.959,.183*end,0),.008,b.STEEL,b.METAL,8)
		b.box(Vector3(.94*end,0,.001),Vector3(.021,.348,.018),FRAME,b.METAL)
		for side in [-1.,1.]:
			var at=Vector3(.94*end,.139*side,.009)
			b.rod(at,at+Vector3.BACK*.005,.007,b.BRASS,b.METAL,8)
		for i in 4:
			b.box(Vector3(.956*end,.026*i-.039,-.001),Vector3(.009,.016,.007),SLOT)

func set_roll(value: Vector3):
	if value==settings: return
	settings=value
	ink.set_shader_parameter("roll",value)

func journey(t:float,nearby:bool,gone:float,shade:float):
	# Only the panel over the occupied loop slips. Ignore him and the
	# jetty stays empty. Hold his gaze and the strip winds back to dawn.
	var slip=.047*(smoothstep(7.36,7.53,t)-smoothstep(7.53,7.91,t))
	var start=2. if nearby else 1.
	var frame=lerpf(start+slip,3.,smoothstep(8.06,9.55,t))
	if gone>=0.: frame*=1.-smoothstep(gone,gone+1.46,t)
	set_roll(Vector3(1. if nearby else .5,frame,shade))

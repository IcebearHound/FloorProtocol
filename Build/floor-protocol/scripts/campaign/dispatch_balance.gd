extends RefCounted
## Local spring mechanism only. No animation timer, duplicated parcel, or
## simulated physics body: E hands custody over, T takes weight off the pan.
const CENTER=Vector3(-.7,0,.05)
const REST=.024
const ZERO=-1.19
const SWEEP=2.38
const FACE=Basis(Vector3.RIGHT,-.322)
const DIAL=Vector3(-.049,.098,.227)
const AXIS=DIAL+FACE*Vector3(0,-.042,.008)
const DAMP=.82
const Rail=preload("res://scripts/campaign/casting_surface.gd")
enum { EMPTY, AUNT, SUPPLEMENT, BREAD }
var pan: MeshInstance3D
var pointer: MeshInstance3D
var reading=0.
var load_kind=-1
var elapsed=DAMP
var advance=-1.
var former=0.
var rails: MeshInstance3D
var extension=0.

func bind(counter: Node3D):
	pan=counter.get_node_or_null("WeighPlaten")
	pointer=counter.get_node_or_null("PostalNeedle")
	rails=counter.get_node_or_null("PlatenRunners")
	load_kind=-1
	advance=-1.

# Runner channels sit on the two spring pistons and slide under the
# original steel platen. No change in load, collision or pointer height.
func extend(metres: float,seat: Vector3):
	if not is_instance_valid(pan): return
	if metres==extension: return
	extension=metres
	pan.position.z=CENTER.z+metres
	pan.set_instance_shader_parameter(&"delivery",seat if metres>0. else Vector3.ZERO)
	if not is_instance_valid(rails):
		var metal=Rail.new()
		for side in [-1.,1.]:
			var at=Vector3(.131*side,0.,0.)
			metal.soft(at,Vector3(.089,.019,.437),.008,Rail.SHADE,Rail.ZINC)
			for edge in [-1.,1.]:
				metal.box(at+Vector3(.037*edge,.01,0.),Vector3(.009,.009,.421),Rail.LIGHT,Rail.ZINC)
			for end in [-1.,1.]:
				metal.stud(at+Vector3(0,.009,.198*end),.61,Basis.IDENTITY)
		rails=metal.mount(pan.get_parent(),"PlatenRunners",1,17.)
	rails.position=CENTER+Vector3(0,.193,metres*.5)
	rails.visible=metres>0.

func indicate(value: float):
	reading=value
	pointer.basis=FACE*Basis(Vector3.FORWARD,ZERO+SWEEP*value)

func weigh(kind: int,slide: float,delta: float):
	if not is_instance_valid(pan): return
	if load_kind!=kind:
		var returned=load_kind>EMPTY and kind==EMPTY
		load_kind=kind
		former=reading
		elapsed=0. if returned else DAMP
		if not returned:
			pan.position.y=REST if kind==EMPTY else 0.
			indicate([0.,.665,.418,.208][kind])
		advance=-1.
	if advance!=slide:
		advance=slide
		pan.set_instance_shader_parameter(&"waybill",Vector2(2. if kind==BREAD else (0. if kind==EMPTY else 1.),advance))
	if elapsed>=DAMP: return
	elapsed=minf(DAMP,elapsed+delta)
	# Dashpot under the platter; the lighter pointer kicks against the stop
	# and bounces twice. Closed form also preserves the response at low FPS.
	var t=maxf(elapsed-.036,0.)
	var decay=exp(-8.1*t)*(1.-smoothstep(.51,.755,t))
	var swing=cos(22.*t)+.368*sin(22.*t)
	pan.position.y=REST*(1.-decay*swing)
	indicate(former*decay*maxf(swing,-.52*swing-.12))

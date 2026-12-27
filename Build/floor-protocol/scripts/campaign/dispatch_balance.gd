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
enum { EMPTY, AUNT, SUPPLEMENT, BREAD }
var pan: MeshInstance3D
var pointer: MeshInstance3D
var reading=0.
var load_kind=-1
var elapsed=DAMP
var advance=-1.
var former=0.

func bind(counter: Node3D):
	pan=counter.get_node_or_null("WeighPlaten")
	pointer=counter.get_node_or_null("PostalNeedle")
	load_kind=-1
	advance=-1.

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

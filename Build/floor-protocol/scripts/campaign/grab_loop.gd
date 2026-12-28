extends MultiMeshInstance3D
## The two rows share a mechanical master, not the chapter clock. Local X
## runs down the car; in the facility this is -Z in platform coordinates.
const Trip=preload("res://scripts/campaign/five_day_train_departure.gd")
# Centre, span and number of places, measured from the original cushions.
const BAYS=[[-8.851,1.55,2],[-3.533,4.647,6],[3.441,4.647,6],[8.85,1.55,2]]
const FAR=-2.49
const NEAR_SIDE=2.11
var ink:ShaderMaterial
var motion=Vector3.ZERO
var pull=Vector3.ZERO

static func rail(bay:Array,side:int) -> Vector3:
	return Vector3(bay[0],2.395,side*.883)

static func fittings() -> Array:
	var places=[]
	for side in [-1,1]:
		for bay in BAYS:
			var length=bay[1]-.106
			for i in bay[2]:
				var p=rail(bay,side)+Vector3.RIGHT*(length*((i+.5)/bay[2]-.5))
				var tint=1. if i==0 or i==bay[2]-1 else 0.
				var reach=0.
				if side==-1:
					if absf(p.x-FAR)<.36: reach=.5
					elif absf(p.x-NEAR_SIDE)<.36: reach=1.
				var stamp=Color(tint,float(side>0),fmod(.153+.618*places.size(),1.),reach)
				places.append([p,stamp])
	return places

func install(frame:Node3D,center:Vector3,yaw:float):
	name="GrabLoops"
	frame.add_child(self)
	transform=Transform3D(Basis(Vector3.UP,yaw),center)
	visibility_range_end=25.
	extra_cull_margin=.24
	var row=MultiMesh.new()
	row.transform_format=MultiMesh.TRANSFORM_3D
	row.use_custom_data=true
	row.mesh=preload("res://assets/after_hours/car_grip.res")
	var places=fittings()
	row.instance_count=places.size()
	for i in places.size():
		row.set_instance_transform(i,Transform3D(Basis.IDENTITY,places[i][0]))
		row.set_instance_custom_data(i,places[i][1])
	multimesh=row
	ink=ShaderMaterial.new()
	ink.shader=preload("res://shaders/grab_loop.gdshader")
	material_override=ink

func swing(value:Vector3,print_at=Vector3.ZERO):
	if value!=motion:
		motion=value
		ink.set_shader_parameter("travel",motion)
	if print_at!=pull:
		pull=print_at
		ink.set_shader_parameter("catch_at",pull)

func passage(t:float,nearby:bool,stain:float,end:float):
	if t<=Trip.CLOSE_SECONDS or t>=Trip.DURATION:
		swing(Vector3.ZERO)
		return
	var acceleration=(Trip.speed(t+.08)-Trip.speed(t-.08))/.16
	var track=Vector3(-atan(acceleration/9.81),Trip.displacement(t)*TAU/2.7,Trip.speed(t)/Trip.SPEED)
	# Two knocks on the glass. A single grip stops turning against its
	# neighbours, then springs free when their uncounted rider lets go.
	var hold=stain
	var ring=Vector3.ZERO
	if t>=7.36 and t<end+1.:
		var release=t-end
		if release>0.:
			hold=cos(10.*release)*exp(-4.7*release)*(1.-smoothstep(.78,1.,release))
		ring=Vector3(1. if nearby else .5,hold,stain*(1.-smoothstep(0.,.45,release)))
	swing(track,ring)

func platform(stage:String,seconds:float,displacement:float):
	# The train's motion is specified in station Z; its local X is
	# reversed. A little overshoot on the springs as the doors unlock.
	if stage=="arriving":
		swing(Vector3(.166,displacement*TAU/4.6,clampf(1.-seconds/7.,0.,1.)))
	elif stage=="departing":
		swing(Vector3(.242*smoothstep(0.,.58,seconds),displacement*TAU/4.6,minf(seconds,1.)))
	elif stage=="docked" and seconds<2.2:
		swing(Vector3(.166*exp(-2.15*seconds)*cos(seconds*6.3)*(1.-smoothstep(1.8,2.2,seconds)),0.,0.))
	else: swing(Vector3.ZERO)

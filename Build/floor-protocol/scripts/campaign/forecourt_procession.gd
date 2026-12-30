extends Node3D
## One pair of batches per level of detail, including the inverted reflection.
## Ring one shares two slots with the fully articulated cars on the road.
const Stamp=preload("res://scripts/campaign/forecourt_stamp.gd")
const Film=preload("res://shaders/forecourt_copies.gdshader")
const RINGS=24
const SECTORS=8
const DURATION=8.36
const HEIGHT=3.69
const WIDTH=6.4
const HORIZON=400.
var skin=ShaderMaterial.new()
var proxy_skin: ShaderMaterial
var blocks=[]
var revealed=0

# Keep these cues in sync with dev/cast/forecourt.py. The same edge crosses
# the asphalt and the lake; tiny offsets within each ring separate syllables.
static func arrival(n: int,i: int) -> float:
	return DURATION*pow(float(n)/RINGS,.78)+.084*fposmod(i*.618034+n*.37,1.)

static func radius(n: float) -> float:
	var gap=maxf(0.,n-1.)
	return WIDTH*n+.32*gap*gap

static func front(seconds: float) -> float:
	return radius(RINGS*pow(maxf(0.,seconds)/DURATION,1./.78))

static func bearing(n: int,i: int) -> Vector3:
	var angle=(float(i)+.5-.5*n)*TAU/(SECTORS*n)
	return Vector3(cos(angle),0.,sin(angle))

static func altitude(r: float) -> float:
	var far=maxf(r-14.,0.)
	return HEIGHT+.00118*far*far

# The 24 rings have fixed physical radii. Budget the pair of images
# together: 44 foreground, 288 intermediate, 4464 distant silhouettes.
func prepare(saloon: Node3D):
	skin.shader=Film
	skin.set_shader_parameter("car_atlas",Stamp.Print.BAYS)
	if saloon:
		# Reuse only the one-surface proxy. No doors, body instances or
		# individual lights in the rings. The roof lantern and checkers
		# share the proxy's exact transforms, cue times and ripple.
		var distant=saloon.get_node("Distant")
		proxy_skin=ShaderMaterial.new()
		proxy_skin.shader=Film
		proxy_skin.set_shader_parameter("factory",true)
		proxy_skin.set_shader_parameter("car_atlas",distant.get_active_material(0).get_shader_parameter("atlas"))
		proxy_skin.set_shader_parameter("fit",saloon.transform*distant.transform)
		# Diligence has symmetric axles. Retain the original mesh and
		# its atlas; only this batch retires the baked-in proxy tyres.
		proxy_skin.set_shader_parameter("axle",saloon.get_node("FL").position.abs())
		var hubs=PackedVector3Array()
		for key in ["FL","FR","RL","RR"]:
			hubs.append(saloon.transform*saloon.get_node(key).position)
		batch(1,2,distant.mesh,"NearFleet",proxy_skin)
		batch(1,2,Stamp.new().lanterns(hubs),"CabLamps",skin)
	else:
		batch(1,2,Stamp.new().casting(2),"NearFleet",skin)
	batch(3,6,Stamp.new().casting(1),"MiddleFleet",skin)
	batch(7,RINGS,Stamp.new().casting(0),"HorizonFleet",skin)

func batch(first: int,last: int,mesh: Mesh,key: String,coat: ShaderMaterial):
	var count=0
	var ends=[]
	for n in range(first,last+1):
		count+=2*(n*SECTORS-(2 if n==1 else 0))
		ends.append(count)
	var field=MultiMesh.new()
	field.transform_format=MultiMesh.TRANSFORM_3D
	field.use_custom_data=true
	field.mesh=mesh
	field.instance_count=count
	var index=0
	for n in range(first,last+1):
		var r=radius(n)
		for i in n*SECTORS:
			if n==1 and i in [0,4]: continue
			var radial=bearing(n,i)
			var seed=fposmod(n*.381+i*.718,1.)
			var aim=Basis(Vector3.UP,atan2(-radial.x,-radial.z)+(seed-.5)*.43)
			var incline=atan2(altitude(r)-HEIGHT,r)
			for sign_y in [1.,-1.]:
				var raised=altitude(r)+(.32+.004*r)*sin(i*4.1+n*.73)
				var yaw=aim*Basis(Vector3.RIGHT,incline*sign_y)*Basis(Vector3.BACK,PI if sign_y>0 else 0.)
				var at=radial*r+Vector3.UP*raised*sign_y
				field.set_instance_transform(index,Transform3D(yaw,at))
				field.set_instance_custom_data(index,Color(arrival(n,i)/10.,r/HORIZON,seed,1. if sign_y>0 else 0.))
				index+=1
	field.visible_instance_count=0
	var fleet=MultiMeshInstance3D.new()
	fleet.name=key
	fleet.multimesh=field
	fleet.custom_aabb=AABB(Vector3(-350,-150,-350),Vector3(700,300,700))
	fleet.material_override=coat
	fleet.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	fleet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fleet.set_meta("optical_only",true)
	add_child(fleet)
	blocks.append({"field":field,"first":first,"ends":ends})

func spread(t: float,arrival_weight: float):
	skin.set_shader_parameter("elapsed",t)
	skin.set_shader_parameter("presence",arrival_weight)
	if proxy_skin:
		proxy_skin.set_shader_parameter("elapsed",t)
		proxy_skin.set_shader_parameter("presence",arrival_weight)
	var reach=0
	while reach<RINGS and t>=DURATION*pow((reach+1.)/RINGS,.78)-.16: reach+=1
	if reach==revealed: return
	revealed=reach
	for group in blocks:
		var count=clampi(reach-group.first+1,0,group.ends.size())
		group.field.visible_instance_count=group.ends[count-1] if count else 0

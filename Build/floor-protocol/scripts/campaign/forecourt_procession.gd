extends Node3D
## One pair of batches per level of detail, including the inverted reflection.
## Ring one shares two slots with the fully articulated cars on the road.
const Meshwork=preload("res://scripts/campaign/residential_mesh.gd")
const Film=preload("res://shaders/forecourt_copies.gdshader")
const RINGS=24
const SECTORS=8
const DURATION=8.36
const HEIGHT=3.69
const WIDTH=6.4
const HORIZON=400.
const LACQUER=Color("d68b26")
const METAL=Color("999c98")
const TYRE=Color("212933")
const PANE=Color("244053")
const LAMP=Color(1.,.89,.64,.28)
const TAIL=Color(1.,.13,.018,.28)
var skin=ShaderMaterial.new()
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

# Stamped bonnet, sloped glass, lit taxi box, pillars, tyres and two
# independent colours of glass. No textures or per-vehicle light nodes.
func casting(detail: bool) -> ArrayMesh:
	var b=Meshwork.new()
	b.box(Vector3(0,.474,0),Vector3(1.59,.52,4.21),LACQUER)
	b.box(Vector3(0,1.215,-.17),Vector3(1.34,.115,1.61),LACQUER)
	b.box(Vector3(0,.95,-.17),Vector3(1.36,.47,1.65),PANE)
	for end in [-1.,1.]:
		var slope=Basis(Vector3.RIGHT,-end*.78)
		b.box(Vector3(0,.961,-.17+end*1.027),Vector3(1.37,.72,.07),PANE,b.PAINT,slope)
		b.box(Vector3(0,.294,2.109*end),Vector3(1.56,.076,.048),METAL)
		for side in [-1.,1.]:
			b.box(Vector3(.508*side,.538,2.12*end),Vector3(.401,.16,.056),LAMP if end>0 else TAIL)
			if not detail: continue
			b.box(Vector3(.686*side,.96,-.17+end*1.03),Vector3(.071,.715,.083),LACQUER,b.PAINT,slope)
			b.turn(Vector3(.728*side,.265,end*1.226),[Vector2(0.,-.109),Vector2(.267,-.109),Vector2(.267,.109),Vector2(0.,.109)],TYRE,b.PAINT,10,Basis(Vector3.BACK,PI*.5))
			b.box(Vector3(.837*side,.268,end*1.226),Vector3(.012,.213,.213),METAL)
	if detail:
		b.box(Vector3(0,1.343,-.14),Vector3(.485,.15,.22),LAMP)
		b.box(Vector3(0,.494,2.118),Vector3(.526,.178,.03),TYRE)
		b.box(Vector3(0,.332,2.139),Vector3(.39,.108,.035),METAL)
		for side in [-1.,1.]:
			b.box(Vector3(.687*side,.956,-.16),Vector3(.074,.492,.104),TYRE)
			b.box(Vector3(.774*side,.776,.671),Vector3(.293,.111,.165),LACQUER)
			b.box(Vector3(.802*side,.618,-.18),Vector3(.022,.049,2.46),METAL)
			# A dark pair of palms pressed against the inside of the windscreen.
			b.box(Vector3(.375*side,1.02,.88),Vector3(.13,.177,.059),TYRE,b.PAINT,Basis(Vector3.RIGHT,-.78))
	return b.bake()

func prepare():
	skin.shader=Film
	batch(1,6,true)
	batch(7,RINGS,false)

func batch(first: int,last: int,detail: bool):
	var count=0
	var ends=[]
	for n in range(first,last+1):
		count+=2*(n*SECTORS-(2 if n==1 else 0))
		ends.append(count)
	var field=MultiMesh.new()
	field.transform_format=MultiMesh.TRANSFORM_3D
	field.use_custom_data=true
	field.mesh=casting(detail)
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
	fleet.name="NearFleet" if detail else "HorizonFleet"
	fleet.multimesh=field
	fleet.custom_aabb=AABB(Vector3(-350,-150,-350),Vector3(700,300,700))
	fleet.material_override=skin
	fleet.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	fleet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fleet.set_meta("optical_only",true)
	add_child(fleet)
	blocks.append({"field":field,"first":first,"ends":ends})

func spread(t: float,arrival_weight: float):
	skin.set_shader_parameter("elapsed",t)
	skin.set_shader_parameter("presence",arrival_weight)
	var reach=0
	while reach<RINGS and t>=DURATION*pow((reach+1.)/RINGS,.78)-.16: reach+=1
	if reach==revealed: return
	revealed=reach
	for group in blocks:
		var count=clampi(reach-group.first+1,0,group.ends.size())
		group.field.visible_instance_count=group.ends[count-1] if count else 0

extends MultiMeshInstance3D
## All positions are relative to the prop, not the observer. The first three
## drops land on the actual damp stitches; the rest shed from those threads.
## Upload the four seeds once. The shared event clock drives both surfaces.
const Lens=preload("res://shaders/oil_leak.gdshader")
const STITCHES=[Vector2(-.45,-.51),Vector2(.24,.46),Vector2(.74,-.23)]
const BED_COUNT=63
const BAY_COUNT=405
var lens=ShaderMaterial.new()
var lift=0.
var fuel=false

func prepare(count: int,box: AABB):
	name="Counterflow"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	set_meta("optical_only",true)
	custom_aabb=box
	var card=QuadMesh.new()
	card.size=Vector2(2.,2.)
	lens.shader=Lens
	card.material=lens
	var field=MultiMesh.new()
	field.transform_format=MultiMesh.TRANSFORM_3D
	field.use_custom_data=true
	field.mesh=card
	field.instance_count=count
	multimesh=field

func linen(room: int,span: Vector2,base: float,top: float,cloth: ShaderMaterial):
	lift=top-base
	prepare(BED_COUNT,AABB(Vector3(-1.56,base-.15,-1.29),Vector3(3.12,lift+1.29,2.58)))
	var rng=RandomNumberGenerator.new()
	rng.seed=44701+room*83
	var direction=-1. if room==1 else 1.
	for j in STITCHES.size(): cloth.set_shader_parameter("stitch_"+str(j),STITCHES[j])
	for i in BED_COUNT:
		var pin=STITCHES[i%3]
		var point: Vector2=pin
		var seed=Color(rng.randf(),rng.randf(),rng.randf(),rng.randf_range(.08,1.))
		if i<3:
			seed=Color(.29*i,.5,1.,0.)
		else:
			var angle=rng.randf()*TAU
			var spread=rng.randf_range(.015,.18) if i%4 else rng.randf_range(.18,.51)
			point=(point+Vector2.from_angle(angle)*spread).clamp(Vector2(-.92,-.93),Vector2(.92,.93))
		point*=span*direction
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(point.x,base,-point.y)))
		multimesh.set_instance_custom_data(i,seed)

func forecourt():
	fuel=true
	lift=4.97
	prepare(BAY_COUNT,AABB(Vector3(-5.1,-.22,-5.),Vector3(10.2,5.53,11.)))
	var rng=RandomNumberGenerator.new()
	rng.seed=1930101
	for i in BAY_COUNT:
		var circle=Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*4.63
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(circle.x,.017,circle.y+.73)))
		multimesh.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf_range(.08,1.)))

func ascend(clock: float,weight: float,extra_height:=0.):
	visible=weight>.008
	if visible: lens.set_shader_parameter("flow",Vector4(clock,weight,lift+extra_height,1. if fuel else 0.))

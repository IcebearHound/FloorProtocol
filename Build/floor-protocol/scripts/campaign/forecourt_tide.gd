extends "res://scripts/campaign/guest_stage.gd"
## Forecourt 03. Overhead traffic runs on the wrong surface of the rain.
## Progress is the actual box travel and grille height, never a second timer
## in place of the cooperative physical operation.
const Vehicle=preload("res://scripts/asset_library.gd")
const Tarmac=preload("res://assets/library/services/Gas_station/AsphaltDamaged.jpg")
const Slick=preload("res://shaders/oil_highway.gdshader")
const Drops=preload("res://shaders/oil_leak.gdshader")
const Eclipse=preload("res://shaders/forecourt_eclipse.gdshader")
const LANES=[Vector3(-.99,4.7,0),Vector3(-3.49,4.84,3.42),Vector3(2.45,4.77,3.57)]
var mirror=ShaderMaterial.new()
var leaking=ShaderMaterial.new()
var eclipse=ShaderMaterial.new()
var traffic=[]
var tide=0.
var asphalt: MeshInstance3D
var drizzle: MultiMeshInstance3D
var was_open=false
var tag_called=false
var witness=0.

static func active(f) -> bool:
	return f.done.has("register") and not f.done.has("isolate") and f.world.has("fuel")

static func travel(w,s) -> float:
	return clampf(1.-w.fuel.remaining(s)/w.fuel.CART_START.distance_to(w.fuel.CART_END),0.,1.)

func tick(w,dt: float):
	var c=w.c
	var f=c.model.data.five_day
	if shared.is_empty(): shared={"at":f.event_seconds}
	if not f.done.has("tag") or c.model.has_fact("five_highway"): return
	var above=w.fuel.inspection_point()+Vector3(-.8,2.18,0)
	for p in c.game.players.values():
		if sees(c,p,above,14.,.977):
			witness+=dt
			if witness>.49:
				remember(w,"highway","加油站 · 三号位","检修位上没有车。它们排着队挂在我们头顶，雨水从地上往车里流。三辆车的牌照都是 101。")
			return
	witness=0.

func rainfall():
	var bead=BoxMesh.new()
	bead.size=Vector3(.008,.146,.008)
	leaking.shader=Drops
	bead.material=leaking
	var drops=MultiMesh.new()
	drops.transform_format=MultiMesh.TRANSFORM_3D
	drops.use_custom_data=true
	drops.mesh=bead
	drops.instance_count=509
	var rng=RandomNumberGenerator.new()
	rng.seed=1930101
	for i in drops.instance_count:
		var circle=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.21,4.63)
		drops.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(circle.x,.017,circle.y+.73)))
		drops.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1.))
	drizzle=MultiMeshInstance3D.new()
	drizzle.multimesh=drops
	drizzle.custom_aabb=AABB(Vector3(-5.1,-.22,-5.),Vector3(10.2,5.43,11.))
	drizzle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drizzle)

func caravan(library,slot: int):
	var roof=branch(self,LANES[slot])
	var hull=branch(roof,Vector3.ZERO)
	hull.rotation.z=PI
	hull.scale=Vector3.ONE*1.154
	var suv=library.instantiate("district/suv",true)
	hull.add_child(suv)
	var wheels=[]
	for part in suv.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if "Wheel" in part.name: wheels.append(part)
		var source=part.get_active_material(0)
		if source is StandardMaterial3D:
			var paint=source.duplicate()
			paint.albedo_color=[Color("756d69"),Color("75878d"),Color("59332f")][slot]
			paint.roughness=.38
			paint.metallic=.24
			part.material_override=paint
	var kit=Fit.new()
	var plate=Meshwork.new()
	var lamp=Meshwork.new()
	var red=Color("8b1206")
	var ink=Color("2c2826")
	plate.soft(Vector3(0,.383,1.602),Vector3(.55,.184,.025),.019,Color("eedbad"))
	for s in [-1,1]:
		var at=Vector3(s*.434,.575,1.562)
		plate.soft(at,Vector3(.35,.182,.115),.037,ink)
		for j in 2:
			lamp.soft(at+Vector3((j-.5)*.142,0,.062),Vector3(.125,.119,.024),.019,Color.WHITE)
		plate.soft(Vector3(s*.474,.612,-1.43),Vector3(.186,.165,.052),.014,red)
	for j in 4:
		plate.box(Vector3(0,.51+j*.046,1.606),Vector3(.534,.014,.032),ink,plate.METAL)
	prop(plate,hull,"Fittings",29.)
	var beam=prop(lamp,hull,"BrakeGlass",29.)
	var lens=StandardMaterial3D.new()
	beam.material_override=lens
	lens.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var label=kit.print_on(hull,Vector3(0,.387,1.618),"槐 · 101",.126,red)
	label.rotation.z=PI
	var back=kit.light(hull,Vector3(0,.61,-1.41),Color("fe2317"),1.6,3.91)
	var glow=kit.light(hull,Vector3(0,1.31,1.921),Color("ffb579"),1.83,5.79)
	kit.free()
	var grips=[]
	for j in [-1,1]:
		var rubber=Meshwork.new()
		for i in 7:
			var seed_angle=TAU*i/7.
			var shaft=Vector3(.035*cos(seed_angle),0,.035*sin(seed_angle))
			var run=PackedVector3Array()
			for k in 11:
				var t=k*.1
				var base=Vector3(j*(.57+.182*sin(t*PI*.75)),.688+.577*t,.36+t*.039)
				run.append(base+shaft.rotated(Vector3.UP,t*6.7)+Vector3(.016*sin(t*9.+i),0.,0.))
			rubber.sweep(run,.029,Color("160f12") if i%2==0 else Color("47221f"),rubber.GLAZE,7)
		prop(rubber,hull,"Siphon",29.)
		var hand=Hand.new()
		hull.add_child(hand)
		hand.position=Vector3(.697*j,1.31,.397)
		hand.scale=Vector3(j*1.94,2.4,1.91)
		hand.rotation=Vector3(.38,-j*.146,-j*.132)
		hand.flesh.set_shader_parameter("ambient",.22)
		hand.flesh.set_shader_parameter("cuff",-.107)
		grips.append(hand)
	traffic.append({"roof":roof,"tires":wheels,"front":glow,"rear":back,"lens":lens,"grips":grips})

func mount(w):
	position=w.fuel.inspection_point()-w.c.ORIGIN-Vector3.UP*1.2
	asphalt=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(15.,15.)
	plane.subdivide_depth=39
	plane.subdivide_width=39
	asphalt.mesh=plane
	asphalt.position=Vector3(-.76,4.992,1.36)
	mirror.shader=Slick
	mirror.set_shader_parameter("road",Tarmac)
	asphalt.material_override=mirror
	asphalt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(asphalt)
	var veil=MeshInstance3D.new()
	veil.mesh=QuadMesh.new()
	veil.mesh.size=Vector2(2.,2.)
	veil.ignore_occlusion_culling=true
	veil.extra_cull_margin=80.
	veil.set_meta("optical_only",true)
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eclipse.shader=Eclipse
	eclipse.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY+1
	eclipse.set_shader_parameter("bay",global_position)
	eclipse.set_shader_parameter("concrete",Tarmac)
	veil.material_override=eclipse
	add_child(veil)
	rainfall()
	var library=Vehicle.new()
	for i in LANES.size(): caravan(library,i)

func sample(w,state: Dictionary,dt: float):
	var f=w.c.public.five_day
	var fuel=f.world.fuel
	var now=time-state.at
	var push=travel(w,fuel)
	var closing=smoothstep(.03,.98,fuel.gate)
	tide=smoothstep(.015,.67,push)*(1.-closing)
	if tide<.001 or w.c.game.local_player.global_position.distance_squared_to(global_position)>40.*40.:
		hide()
		return
	var sound=w.c.game.sound
	if not was_open and tide>.37:
		sound.spatial("other_axle",global_position+Vector3(-3.,3.,1.),-11)
		was_open=true
	if f.done.has("tag") and not tag_called:
		tag_called=true
		sound.spatial("other_convoy",global_position,-10)
	var beacon=fposmod(now,5.61)
	var pulse=smoothstep(0.,.12,beacon)*(1.-smoothstep(.42,.72,beacon))
	var roll=now*1.41
	mirror.set_shader_parameter("flood",Vector3(now,tide,1.71))
	eclipse.set_shader_parameter("surge",Vector2(now,tide))
	leaking.set_shader_parameter("speed",Vector2(now,tide))
	drizzle.visible=tide>.49
	for i in traffic.size():
		var lane=traffic[i]
		var out=smoothstep(.17+i*.247,.47+i*.22,tide)
		var body=lane.roof
		body.visible=out>.015
		if not body.visible: continue
		var stride=roll+i*1.19
		body.scale=Vector3.ONE*out
		body.rotation=Vector3(.081*sin(stride),-1.89+.29*sin(stride*.39),.077*cos(stride*.75))
		body.position=LANES[i]+Vector3((1.-out)*1.36+.42*cos(stride*.31),.17*cos(stride)-closing*.76+(1.-out)*.16,.16*sin(stride*.62))
		for tire in lane.tires: tire.rotation.x=now*3.4+push*18.7
		lane.front.light_energy=(1.94+pulse*1.62)*out
		lane.rear.light_energy=(.89+.24*sin(stride))*out
		lane.lens.albedo_color=Color("ffbb80").lerp(Color("fffeda"),.46+pulse*.51)
		for j in 2:
			var hand=lane.grips[j]
			var grasp=.5+.5*sin(stride*2.41+PI*j)
			hand.rotation.x=.4+.38*grasp-.55*closing
			hand.scale.y=1.7+.95*grasp+closing*.88
			hand.reach(now+i+j,.18+.63*grasp,.99)

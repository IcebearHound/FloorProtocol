extends "res://scripts/campaign/guest_stage.gd"
## Forecourt 03. Overhead traffic runs on the wrong surface of the rain.
## Progress is the actual box travel and grille height, never a second timer
## in place of the cooperative physical operation.
const Fleet=preload("res://scripts/campaign/ceiling_motorcade.gd")
const Tarmac=preload("res://assets/library/services/Gas_station/AsphaltDamaged.jpg")
const Slick=preload("res://shaders/oil_highway.gdshader")
const Beads=preload("res://scripts/campaign/reverse_beads.gd")
const Eclipse=preload("res://shaders/forecourt_eclipse.gdshader")
const LANES=[Vector3(-.99,4.985,0),Vector3(-3.49,4.99,3.42),Vector3(2.45,4.98,3.57)]
const LIGHTS=[&"head_0",&"head_1",&"head_2"]
var mirror=ShaderMaterial.new()
var eclipse=ShaderMaterial.new()
var lens: StandardMaterial3D
var traffic=[]
var tide=0.
var asphalt: MeshInstance3D
var drizzle: Beads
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
	if float(f.event_seconds)-float(f.world.fuel.get("echo_started",-INF))<.7: return
	var above=c.ORIGIN+w.fuel.GATE_AT+Vector3(-.8,3.38,-2.6)
	for p in c.game.players.values():
		if sees(c,p,above,14.,.977):
			witness+=dt
			if witness>.49:
				remember(w,"highway","加油站 · 三号位","黄出租少了一个轮子。抬头，三辆车倒挂着从它上面开过去。雨水往上淌。三块牌照都写着 101。")
			return
	witness=0.

func caravan(fleet,body,tyre,glass,slot: int):
	var roof=branch(self,LANES[slot])
	var hull=branch(roof,Vector3.ZERO)
	hull.rotation.z=PI
	var wheels=fleet.assemble(hull,body,tyre,glass,slot)
	var kit=Fit.new()
	for end in [-1,1]:
		var label=kit.print_on(hull,Vector3(0,.286,2.163*end),"槐 · 101",.101,Color("fff1c8"))
		label.rotation=Vector3(0.,PI if end<0 else 0.,PI)
		label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.visibility_range_end=19.
	var glow=kit.light(hull,Vector3(0,.83,2.34),Color("ffc08b"),1.6,4.9)
	glow.shadow_enabled=false
	glow.light_cull_mask=1
	kit.free()
	var grips=[]
	for j in [-1,1]:
		var hand=Hand.new()
		hull.add_child(hand)
		hand.position=Vector3(.697*j,1.31,.397)
		hand.scale=Vector3(j*1.94,2.4,1.91)
		hand.rotation=Vector3(.38,-j*.146,-j*.132)
		hand.flesh.set_shader_parameter("ambient",.22)
		hand.flesh.set_shader_parameter("cuff",-.107)
		grips.append(hand)
	traffic.append({"roof":roof,"tires":wheels,"front":glow,"grips":grips})

func mount(w):
	position=w.fuel.GATE_AT-Vector3(0,0,2.6)
	asphalt=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(15.,15.)
	plane.subdivide_depth=39
	plane.subdivide_width=39
	asphalt.mesh=plane
	asphalt.position=Vector3(-.76,4.992,1.36)
	mirror.shader=Slick
	mirror.set_shader_parameter("road",Tarmac)
	mirror.set_shader_parameter("offset_xz",Vector2(asphalt.position.x,asphalt.position.z))
	asphalt.material_override=mirror
	asphalt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	asphalt.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	asphalt.extra_cull_margin=.13
	asphalt.set_meta("optical_only",true)
	add_child(asphalt)
	var veil=MeshInstance3D.new()
	veil.mesh=QuadMesh.new()
	veil.mesh.size=Vector2(2.,2.)
	veil.ignore_occlusion_culling=true
	veil.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	veil.extra_cull_margin=80.
	veil.set_meta("optical_only",true)
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eclipse.shader=Eclipse
	eclipse.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY+1
	eclipse.set_shader_parameter("bay",global_position)
	eclipse.set_shader_parameter("concrete",Tarmac)
	veil.material_override=eclipse
	add_child(veil)
	drizzle=Beads.new()
	add_child(drizzle)
	drizzle.forecourt()
	var fleet=Fleet.new()
	var body=fleet.coachwork()
	var tyre=Fleet.wheel()
	var glass=Fleet.lenses()
	lens=glass.surface_get_material(0)
	for i in LANES.size(): caravan(fleet,body,tyre,glass,i)

func sample(w,state: Dictionary,dt: float):
	var f=w.c.public.five_day
	var fuel=f.world.fuel
	var now=time-state.at
	var push=travel(w,fuel)
	var closing=smoothstep(.03,.98,fuel.gate)
	# No patch of road hanging in clear daylight. Let the player see an
	# ordinary stranded motorist before the disconnected radio brings his
	# earlier arrival back over the same patch of road.
	var echo=0.
	if f.done.has("tag") or f.done.has("empty"):
		echo=smoothstep(.06,1.24,time-float(fuel.get("echo_started",-INF)))
	tide=smoothstep(.015,.87,push)*echo*(1.-closing)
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
	lens.albedo_color=Color("ffc58e").lerp(Color("fffeda"),.37+pulse*.58)
	mirror.set_shader_parameter("flood",Vector3(now,tide,1.71))
	eclipse.set_shader_parameter("surge",Vector3(now,tide,pulse))
	drizzle.ascend(now,smoothstep(.31,.82,tide))
	for i in traffic.size():
		var lane=traffic[i]
		var out=smoothstep(.17+i*.247,.47+i*.22,tide)
		var body=lane.roof
		body.visible=out>.015
		if not body.visible:
			mirror.set_shader_parameter(LIGHTS[i],Vector4.ZERO)
			eclipse.set_shader_parameter(LIGHTS[i],Vector4.ZERO)
			continue
		var stride=roll+i*1.19
		body.scale=Vector3.ONE*out
		body.rotation=Vector3(.015*sin(stride),-1.79+.19*sin(stride*.39),.022*cos(stride*.75))
		body.position=LANES[i]+Vector3((1.-out)*1.36+.42*cos(stride*.31),.021*cos(stride)-closing*.46+(1.-out)*.16,.16*sin(stride*.62))
		# The wet road, the puddle and the actual headlights agree on
		# location and yaw. No secondary camera or per-wheel light.
		var at=body.position
		var dir=body.basis.z
		var centre=Vector4(at.x,at.z,dir.x,dir.z)
		mirror.set_shader_parameter(LIGHTS[i],centre)
		eclipse.set_shader_parameter(LIGHTS[i],centre)
		for j in lane.tires.size(): lane.tires[j].rotation.x=(now*6.48+push*18.7)*(-1. if j<2 else 1.)
		lane.front.light_energy=(1.54+pulse*1.32)*out
		for j in 2:
			var hand=lane.grips[j]
			var grasp=.5+.5*sin(stride*2.41+PI*j)
			hand.rotation.x=.4+.38*grasp-.55*closing
			hand.scale.y=1.7+.95*grasp+closing*.88
			hand.reach(now+i+j,.18+.63*grasp,.99)

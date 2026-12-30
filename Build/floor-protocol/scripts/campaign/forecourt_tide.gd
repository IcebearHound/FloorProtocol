extends "res://scripts/campaign/guest_stage.gd"
## Bay 03. The wrong side of the rain becomes an endless road. Pre-warm
## its meshes during the trolley push, not at the instant someone turns.
const Shift=preload("res://scripts/campaign/forecourt_shift.gd")
const Procession=preload("res://scripts/campaign/forecourt_procession.gd")
const Echoes=preload("res://scripts/campaign/forecourt_chorus.gd")
const Shroud=preload("res://shaders/forecourt_smoke.gdshader")
const Banks=preload("res://shaders/forecourt_banks.gdshader")
const Sign=preload("res://scripts/campaign/forecourt_garage.gd")
const Stock=preload("res://scripts/campaign/street_coachwork.gd")
const Fleet=preload("res://scripts/campaign/ceiling_motorcade.gd")
const Tarmac=preload("res://assets/library/services/Gas_station/AsphaltDamaged.jpg")
const Slick=preload("res://shaders/oil_highway.gdshader")
const Beads=preload("res://scripts/campaign/reverse_beads.gd")
const Eclipse=preload("res://shaders/forecourt_eclipse.gdshader")
const LANES=[Vector3(0,Procession.HEIGHT,0),Vector3(-Procession.WIDTH,Procession.HEIGHT,0),Vector3(Procession.WIDTH,Procession.HEIGHT,0)]
const LIGHTS=[&"head_0",&"head_1",&"head_2"]
var mirror=ShaderMaterial.new()
var eclipse=ShaderMaterial.new()
var lens: StandardMaterial3D
var traffic=[]
var procession: Procession
var chorus: Echoes
var wrap: CanvasLayer
var highway: Node3D
var under: Node3D
var clouds: MultiMeshInstance3D
var contact_count={}
var prints=PackedVector3Array()
var next_print=0
var smoke=ShaderMaterial.new()
var ash=NoiseTexture2D.new()
var visible_car=false
var first_sight=-1.
var asphalt: MeshInstance3D
var drizzle: Beads
var was_open=false
var toll=false

static func active(f) -> bool:
	return f.done.has("register") and not f.done.has("empty") and f.world.has("fuel")

func tick(w,_dt: float):
	var c=w.c
	var f=c.model.data.five_day
	if shared.is_empty(): shared={"at":f.event_seconds}
	var road=f.world.fuel.get("road",{})
	if road.is_empty() or road.wave<0. or c.model.has_fact("five_highway"): return
	if f.event_seconds-road.wave<1.12: return
	var above=w.fuel.passage.centre+Vector3.UP*2.68
	for p in c.game.players.values():
		if sees(c,p,above,30.,.72):
			remember(w,"highway","加油站 · 三号位","雨水倒着爬回公路。第一辆黄出租喊了声「来个人」。水纹每过一圈，就多一圈车。最近的三块车牌，都是 101。")
			return

func caravan(line: Stock,fleet,body,tyre,glass,slot: int):
	var roof=branch(highway,LANES[slot])
	var hull=branch(roof,Vector3.ZERO)
	hull.rotation.z=PI
	var above=line.mount(hull,Fleet.FINISH[slot],1,false,true)
	var wheels=[]
	if above:
		for key in Stock.WHEELS: wheels.append(above.get_node(key))
		var cuffs=Fleet.new()
		cuffs.conduits()
		Fleet.part(hull,cuffs.bake(),"WindowSeals")
	else: wheels=fleet.assemble(hull,body,tyre,glass,slot)
	var kit=Fit.new()
	var meter=Sign.new()
	meter.taximeter()
	var badge=meter.attach(hull,"Cab03")
	# The inverted body, wheel hubs and roof sign reflect in the lake.
	# The hands do not. Share the castings, never a second camera or lights.
	var waterline=branch(under,LANES[slot])
	var below=branch(waterline,Vector3.ZERO)
	below.rotation.z=PI
	var reflection=line.mount(below,Fleet.FINISH[slot],1,false,true)
	var wet_wheels=[]
	if reflection:
		for key in Stock.WHEELS: wet_wheels.append(reflection.get_node(key))
	else: wet_wheels=fleet.assemble(below,body,tyre,glass,slot)
	Fleet.part(below,badge.mesh,"Cab03")
	Stock.meter(hull,above!=null,true)
	Stock.meter(below,above!=null,true)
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
	traffic.append({"roof":roof,"tires":wheels,"front":glow,"grips":grips,"reflection":waterline,"wet_wheels":wet_wheels,"above":above,"below":reflection})

func mount(w):
	position=w.fuel.passage.centre-w.c.ORIGIN
	highway=branch(self,Vector3.ZERO)
	highway.set_meta(&"optical_only",true)
	under=branch(highway,Vector3.ZERO)
	under.scale.y=-1.
	var noise=FastNoiseLite.new()
	noise.seed=57216
	noise.frequency=.011
	noise.fractal_octaves=5
	ash.noise=noise
	ash.seamless=true
	ash.width=512; ash.height=512
	wrap=CanvasLayer.new()
	wrap.layer=w.c.ui.layer-1
	wrap.hide()
	add_child(wrap)
	var iris=ColorRect.new()
	iris.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wrap.add_child(iris)
	iris.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	smoke.shader=Shroud
	smoke.set_shader_parameter("ash",ash)
	iris.material=smoke
	clouds=MultiMeshInstance3D.new()
	var bank=ShaderMaterial.new()
	bank.shader=Banks
	bank.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY+5
	bank.set_shader_parameter("ash",ash)
	clouds.material_override=bank
	clouds.multimesh=MultiMesh.new()
	clouds.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	clouds.multimesh.mesh=QuadMesh.new()
	clouds.multimesh.mesh.size=Vector2(2.,2.)
	clouds.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	clouds.set_meta("optical_only",true)
	clouds.extra_cull_margin=6.
	add_child(clouds)
	asphalt=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(770.,2.*Procession.HALF_ROAD)
	plane.subdivide_depth=12
	plane.subdivide_width=511
	asphalt.mesh=plane
	asphalt.position=Vector3.UP*Procession.HEIGHT
	mirror.shader=Slick
	mirror.set_shader_parameter("profile",Procession.PROFILE)
	mirror.set_shader_parameter("road",Tarmac)
	asphalt.material_override=mirror
	asphalt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	asphalt.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	asphalt.custom_aabb=AABB(Vector3(-386.,-.25,-5.5),Vector3(772.,165.,11.))
	asphalt.set_meta("optical_only",true)
	highway.add_child(asphalt)
	under.add_child(asphalt.duplicate())
	# The district's transparent roofs and window decals render AFTER the
	# water, outside its screen-texture read. Stop their depth tests behind
	# the reflected road, without hiding the street from a second camera.
	var bed=MeshInstance3D.new()
	bed.name="LakeBed"
	var basin=PlaneMesh.new()
	basin.size=Vector2(800.,800.)
	basin.subdivide_width=63; basin.subdivide_depth=63
	bed.mesh=basin
	var seal=ShaderMaterial.new()
	seal.shader=preload("res://shaders/forecourt_depth.gdshader")
	bed.material_override=seal
	bed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bed.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	bed.custom_aabb=AABB(Vector3(-400.,-451.,-400.),Vector3(800.,442.,800.))
	bed.set_meta("optical_only",true)
	highway.add_child(bed)
	var veil=MeshInstance3D.new()
	veil.mesh=QuadMesh.new()
	veil.mesh.size=Vector2(2.,2.)
	veil.ignore_occlusion_culling=true
	veil.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	veil.extra_cull_margin=80.
	veil.set_meta("optical_only",true)
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eclipse.shader=Eclipse
	eclipse.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY+3
	eclipse.set_shader_parameter("bay",global_position)
	eclipse.set_shader_parameter("concrete",Tarmac)
	eclipse.set_shader_parameter("ash",ash)
	prints.resize(6)
	prints.fill(Vector3(0.,0.,-10.))
	eclipse.set_shader_parameter("prints",prints)
	veil.material_override=eclipse
	highway.add_child(veil)
	drizzle=Beads.new()
	highway.add_child(drizzle)
	drizzle.forecourt()
	var fleet=Fleet.new()
	var line=Stock.new()
	var body=fleet.coachwork() if not line.scene else null
	var tyre=Fleet.wheel() if not line.scene else null
	var glass=Fleet.lenses() if not line.scene else null
	if glass: lens=glass.surface_get_material(0)
	for i in LANES.size(): caravan(line,fleet,body,tyre,glass,i)
	procession=Procession.new()
	highway.add_child(procession)
	procession.prepare(traffic[0].above,ash)
	chorus=Echoes.new()
	add_child(chorus)
	chorus.prepare(w.c)

func retire():
	if is_instance_valid(wrap): wrap.hide()
	if is_instance_valid(chorus): chorus.silence()

func cover(c,p,passage,elapsed: float,wave: float,here: bool):
	# Never uncover a client still waiting for the reliable crossing. A
	# late arrival gets a local out-breath, not a flash of the wrong sky.
	var back=wave>=Shift.CALL_OUT
	var density: float
	if back:
		density=smoothstep(Shift.CALL_OUT+.32,Shift.BACK-.14,wave)
		if not here: density*=1.-smoothstep(Shift.BACK+.08,Shift.AWAKE-.09,wave)
	else:
		density=smoothstep(0.,.265,elapsed)
		if here: density*=1.-smoothstep(Shift.CROSS+.105,1.16,elapsed)
	if passage.last_cross>=0:
		var since=(Time.get_ticks_msec()-passage.last_cross)*.001
		density=maxf(density,1.-smoothstep(.054,.44,since))
	if not here and (p.captured or p.restrained()): density*=1.-smoothstep(.42,1.42,elapsed)
	wrap.visible=density>.001
	clouds.visible=wrap.visible
	if wrap.visible:
		smoke.set_shader_parameter("breath",Vector4(density,elapsed,sin(p.yaw),p.pitch))
		smoke.set_shader_parameter("retreat",1. if back else 0.)
		clouds.material_override.set_shader_parameter("breath",Vector3(density,elapsed,-1. if back else 1.))
		var field=clouds.multimesh
		const COPIES=14
		if field.instance_count<c.game.players.size()*COPIES: field.instance_count=c.game.players.size()*COPIES
		var index=0
		for peer in c.game.players.values():
			if not is_instance_valid(peer) or peer.global_position.distance_squared_to(p.global_position)>42.*42.: continue
			var pivot=Transform3D(Basis.IDENTITY,clouds.to_local(peer.global_position))
			for i in COPIES:
				field.set_instance_transform(index,pivot)
				index+=1
		field.visible_instance_count=index

func footfalls(c,passage,elapsed: float):
	# Listen to the same contact serial the sole audio uses. Neither a
	# blocked step nor the change of floor should stamp the water.
	var changed=false
	for p in c.game.players.values():
		if not is_instance_valid(p) or not passage.inside(p.global_position): continue
		var count=p.soles.contacts
		var previous=contact_count.get(p.peer_id,count)
		contact_count[p.peer_id]=count
		if count==previous or p.soles.recent!="water": continue
		var at=to_local(p.global_position)+p.global_basis.x*(.107 if count%2 else -.107)
		prints[next_print]=Vector3(at.x,at.z,elapsed)
		next_print=(next_print+1)%prints.size()
		changed=true
	if changed: eclipse.set_shader_parameter("prints",prints)

func sample(w,_state: Dictionary,_dt: float):
	var c=w.c
	var f=c.public.five_day
	var road=f.world.fuel.get("road",{})
	var p=c.game.local_player
	var passage=w.fuel.passage
	var here=passage.inside(p.global_position)
	if road.is_empty():
		wrap.hide()
		hide()
		return
	var now=maxf(0.,time-road.opened)
	var t=time-road.wave if road.wave>=0. else -1.
	cover(c,p,passage,now,t,here)
	highway.visible=here
	visible=here or wrap.visible
	if not here:
		if t>=Shift.BACK and chorus.previous>=0.: chorus.silence()
		return
	var sound=c.game.sound
	if not was_open:
		sound.spatial("other_axle",global_position+Vector3(-3.,3.,1.),-11)
		was_open=true
	# No forced camera cut. Observers see the taxi as the smoke parts;
	# everyone else discovers it as their own view sweeps back across 03.
	# Latch before the car enters the edge of the horizontal field of view.
	if not visible_car:
		var bearing=global_position-p.global_position
		bearing.y=0.
		visible_car=p.peer_id in road.get("witnesses",[]) or bearing.length_squared()<2.25 or Vector3.FORWARD.rotated(Vector3.UP,p.yaw).dot(bearing.normalized())>.20
		if visible_car: first_sight=now
	if t>=0. and not toll:
		if t<.5: sound.spatial("other_convoy",global_position,-13)
		toll=true
	footfalls(c,passage,now)
	chorus.play_wave(t,p,now)
	# A player who turns late joins the current ring. Bring its peripheral
	# copies out of the fog, without restarting the shared clock or sound.
	var arrival=smoothstep(0.,.27,now-first_sight) if visible_car else 0.
	procession.visible=visible_car
	var pressure=smoothstep(.02,7.8,t)*(1.-smoothstep(8.64,9.97,t))
	procession.spread(t,arrival,Vector2(now,pressure))
	var crest=Procession.front(t) if t>=0. else -1.
	var echo=Procession.front(t-.68) if t>=.68 else -1.
	var tail=Procession.front(t-2.17) if t>=2.17 else -1.
	var beacon=fposmod(now,3.83)
	var pulse=smoothstep(.0,.135,beacon)*(1.-smoothstep(.35,.69,beacon))
	if t>=0.: pulse=1.-smoothstep(.16,.66,t)
	var hush=smoothstep(9.1,9.32,t)
	var roll=now*1.41+maxf(0.,t)*maxf(0.,t)*.089
	if lens: lens.albedo_color=Color("ffb875").lerp(Color("fffeda"),.33+pulse*.56).lerp(Color("241914"),hush)
	mirror.set_shader_parameter("flood",Vector3(roll,pressure,1.21))
	mirror.set_shader_parameter("crest",crest)
	mirror.set_shader_parameter("surge",pressure)
	eclipse.set_shader_parameter("surge",Vector3(now,pressure,pulse))
	eclipse.set_shader_parameter("presence",arrival)
	eclipse.set_shader_parameter("wave",Vector4(t,crest,echo,tail))
	drizzle.ascend(roll,.79+.21*pressure,Procession.HEIGHT-drizzle.lift)
	for i in traffic.size():
		var lane=traffic[i]
		var age=t-Procession.arrival(1,4 if i==1 else 0)
		var out=1. if i==0 else smoothstep(-.107,.21,age)*arrival
		var body=lane.roof
		body.visible=visible_car and out>.012
		lane.reflection.visible=body.visible
		if not body.visible:
			mirror.set_shader_parameter(LIGHTS[i],Vector4.ZERO)
			eclipse.set_shader_parameter(LIGHTS[i],Vector4.ZERO)
			continue
		var stride=roll+i*1.19
		body.scale=Vector3.ONE*out
		var facing=PI*.5 if i==1 else -PI*.5
		body.rotation=Vector3(.012*sin(stride),facing+.084*sin(stride*.39),.019*cos(stride*.75))
		var recoil=pulse if i==0 else smoothstep(-.02,.086,age)*(1.-smoothstep(.23,.56,age))
		body.position=LANES[i]+Vector3(.058*cos(stride*.31),.021*cos(stride)-recoil*.077+(1.-out)*.19,.064*sin(stride*.62))
		lane.reflection.transform=body.transform
		var at=body.position
		var dir=body.basis.z*(1.-hush)
		var source=Vector4(at.x,at.z,dir.x,dir.z)
		mirror.set_shader_parameter(LIGHTS[i],source)
		eclipse.set_shader_parameter(LIGHTS[i],source)
		if lane.above:
			var bulbs=Vector2(1.15+pulse*2.13,.48+recoil*1.21)*out*(1.-hush)
			Stock.lamps(lane.above,bulbs)
			Stock.lamps(lane.below,bulbs)
		for j in lane.tires.size():
			# Factory wheels all share +X. The old castings used
			# outward-facing hubs, mirrored on the driver's side.
			lane.tires[j].rotation.x=roll*5.62*(-1. if lane.above or j<2 else 1.)
			lane.wet_wheels[j].rotation.x=lane.tires[j].rotation.x
		lane.front.light_energy=(1.22+recoil*2.34)*out*(1.-hush)
		for j in 2:
			var hand=lane.grips[j]
			var grasp=.5+.5*sin(stride*2.41+PI*j)
			hand.rotation.x=.4+.38*grasp-.55*hush
			hand.scale.y=1.7+.95*grasp+hush*.88
			hand.reach(now+i+j,.18+.63*grasp,.99)

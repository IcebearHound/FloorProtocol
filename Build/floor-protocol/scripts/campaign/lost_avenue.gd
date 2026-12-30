extends RefCounted
## Private street dressing. A single set of materials and die-cast props is
## shared across the bends. Only the traveller's path owns these light cues.
const Corner=preload("res://scripts/campaign/lost_corner.gd")
const Stop=preload("res://scripts/campaign/lost_shelter.gd")
const Path=Corner.Path
const Coach=preload("res://scripts/campaign/lost_coach.gd")
const Light=preload("res://scripts/campaign/night_masks.gd")
const HAZE=preload("res://shaders/lost_mist.gdshader")
const LENS=preload("res://shaders/lost_street_lens.gdshader")
const LAMP=Color("ffc47f")
const CANOPY=Color("baf8ea")
const ARC=Color("84cbd6")
const BRAKE=Color("ff3c21")
var skins: Array[ShaderMaterial]=[]
var signal_glow: ShaderMaterial
var beacon: StandardMaterial3D
var lit=false
var last_beam=0.
var riders=[]
var hubs=[]

static func air(stage):
	var env=stage.eye.environment
	env.ambient_light_color=Color("7b9cbc")
	env.ambient_light_energy=.217
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.28
	env.tonemap_white=4.16
	env.fog_light_color=Color("345666")
	env.fog_light_energy=.216
	env.fog_density=.042
	env.fog_sky_affect=.27
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.radiance_size=Sky.RADIANCE_SIZE_64
	var sky=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("0a1826")
	sky.sky_horizon_color=Color("425d6d")
	sky.sky_curve=.46
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.ground_bottom_color=Color("0d1114")
	env.sky.sky_material=sky
	match_quality(stage)
	stage.lens.shader=LENS

static func match_quality(stage):
	var env=stage.eye.environment
	var main=stage.get_tree().root
	stage.room.msaa_3d=main.msaa_3d
	stage.room.anisotropic_filtering_level=main.anisotropic_filtering_level
	stage.room.positional_shadow_atlas_size=mini(2048,main.positional_shadow_atlas_size)
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		var settings=main.find_world_3d().environment
		stage.room.screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA
		env.ssao_enabled=not settings or settings.ssao_enabled
		env.ssao_radius=.5
		env.ssao_intensity=1.6
		env.ssao_detail=.69
		env.ssao_light_affect=.39
		env.glow_enabled=not settings or settings.glow_enabled
		env.glow_intensity=.8
		env.glow_strength=.86
		env.glow_bloom=.052
		env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE

static func haze(tint: Color,amount: float) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=HAZE
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("intensity",amount)
	return mat

static func put(cell: Node3D,mesh: Mesh,name: String,paint: Material=null) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.name=name
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	if paint: part.material_override=paint
	cell.add_child(part)
	return part

func install(stage,kit):
	air(stage)
	stage.bus=Node3D.new()
	stage.room.add_child(stage.bus)
	stage.bus.hide()
	riders=await Coach.assemble(stage,kit,haze(Color("ffdf9b"),.83),hubs)
	var surface=ShaderMaterial.new()
	surface.shader=preload("res://shaders/lost_road.gdshader")
	surface.set_shader_parameter("stone",preload("res://huaiyin_v6/assets/downtown/T_Concrete_Asphalt_BaseColor.png"))
	surface.set_shader_parameter("relief",preload("res://huaiyin_v6/assets/downtown/T_Concrete_Normal.png"))
	surface.set_shader_parameter("binder",Corner.ZINC)
	surface.set_shader_parameter("lamp",Corner.LANTERN)
	surface.set_shader_parameter("tube",Stop.TUBE_AT)
	surface.set_shader_parameter("flag",Stop.FACE)
	surface.set_shader_parameter("signal_at",Stop.SIGNAL_AT)
	var blueprints=[]
	for hand in [1,-1]:
		await stage.split()
		var bend=Corner.new()
		bend.bend(hand)
		await stage.split()
		var crossing=Corner.curve(hand,Corner.STRAIGHT+6.)*Vector3(0.,4.13,0.)
		var road=surface.duplicate()
		road.set_shader_parameter("crossing",crossing)
		var end=Corner.curve(hand,Path.BLOCK).origin
		road.set_shader_parameter("turn_end",Vector2(end.x,end.z))
		skins.append(road)
		blueprints.append({"pavement":Corner.paving(hand,road),"arc":bend.bake(),"tiled":Corner.tenement(1,hand),"brick":Corner.tenement(-1,hand),"centre":crossing})
	var base=Corner.new()
	await base.straight(stage)
	await stage.split()
	var street=base.bake()
	await stage.split()
	var shade=Stop.new()
	shade.canopy()
	var shelter=shade.bake()
	await stage.split()
	var canopy=Stop.new()
	canopy.umbrella()
	var silk=canopy.bake()
	var leaf=ShaderMaterial.new()
	leaf.shader=preload("res://shaders/street_sophora.gdshader")
	var bounds=Corner.LEAVES.get_aabb()
	var scale=Vector3(7.47,5.5,7.31)/bounds.size
	var lamp_fog=haze(LAMP,.38)
	var cool_fog=haze(CANOPY,.112)
	var tunnel_fog=haze(ARC,.18)
	signal_glow=haze(BRAKE,0.)
	var ordinary=Stop.print_stock(Stop.PLAIN,Vector2(.5,.5),Color("e1d5b9"))
	var warning=Stop.print_stock(Stop.OTHER,Vector2(.5,.5),Color("e1d5b9"))
	var shop=Stop.print_stock(Stop.LAUNDRY,Vector2(1.,.5),Color("877963"))
	shop.uv1_offset=Vector3(0.,.5,0.)
	beacon=StandardMaterial3D.new()
	beacon.albedo_color=Color("822817")
	beacon.emission=Color("ff2314")
	beacon.emission_enabled=true
	beacon.emission_energy_multiplier=0.
	var signal_lens=SphereMesh.new()
	signal_lens.radius=.089; signal_lens.height=.178
	signal_lens.radial_segments=20; signal_lens.rings=8
	var glass=StandardMaterial3D.new()
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color=Color("77939853")
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	glass.roughness=.287
	glass.metallic=.179
	glass.normal_enabled=true
	glass.normal_texture=preload("res://assets/library/residential_surfaces/Concrete033_2K_Normal.jpg")
	glass.normal_scale=.113
	# An even ring keeps every casting on the correct side of the road
	# when recycled. The fourth section is always beyond the return wall.
	for index in range(-2,2):
		await stage.split()
		var plan=blueprints[posmod(index,2)]
		var cell=Node3D.new()
		cell.transform=Corner.start(index)
		stage.room.add_child(cell)
		# Only the first section has to build all the material pipelines.
		# Keep each new family off the frame that registers the next one.
		var first=stage.cells.is_empty()
		put(cell,plan.pavement,"Macadam")
		if first: await stage.split()
		put(cell,plan.arc,"PipeBridge")
		put(cell,plan.tiled,"Courts")
		put(cell,plan.brick,"WalkUp")
		if first: await stage.split()
		put(cell,street,"ClosedShops").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		put(cell,shelter,"NightService").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var crown=put(cell,Corner.LEAVES,"ScholarTree",leaf)
		crown.scale=scale
		crown.position=Corner.TREE+Vector3(-.89,5.58,.04)-bounds.get_center()*scale
		Stop.lettering(kit,cell)
		if first: await stage.split()
		Corner.clearance(kit,cell,1 if posmod(index,2)==0 else -1)
		var guest=Coach.Guest.new()
		cell.add_child(guest)
		guest.build(1)
		guest.slip.hide()
		guest.hide()
		var umbrella=put(guest,silk,"DoubleSwallow")
		umbrella.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if first: await stage.split()
		var advert=Stop.panel(cell,"DoubleSwallow",Stop.POSTER+Vector3.BACK*.081,Vector2(1.207,1.811),ordinary)
		Stop.panel(cell,"Closed",Vector3(-4.703,2.941,-6.58),Vector2(3.31,.929),shop,PI*.5)
		if first: await stage.split()
		Stop.panel(cell,"Windbreak",Vector3(4.727,1.406,-Path.STOP),Vector2(4.956,1.855),glass,-PI*.5)
		for s in [-1,1]:
			Stop.panel(cell,"Wind",Vector3(3.619,1.393,-Path.STOP+s*2.479),Vector2(2.228,1.816),glass)
		if first: await stage.split()
		put(cell,signal_lens,"LastService",beacon).position=Stop.SIGNAL_AT-Vector3.RIGHT*.068
		Stop.panel(cell,"BeaconGlow",Stop.SIGNAL_AT-Vector3.RIGHT*.128,Vector2.ONE*1.97,signal_glow)
		Stop.panel(cell,"LampMist",Corner.LANTERN-Vector3.UP*.101,Vector2(5.8,4.79),lamp_fog)
		Stop.panel(cell,"ShelterHaze",Stop.TUBE_AT-Vector3.UP*.171,Vector2(4.12,2.85),cool_fog)
		Stop.panel(cell,"BridgeHaze",plan.centre,Vector2(7.64,4.73),tunnel_fog)
		var lamps=[
			Light.cone(cell,Corner.LANTERN-Vector3.UP*.273,Vector3(-1.5,0.,-8.14),LAMP,10.48,11.22,68.),
			kit.light(cell,Stop.TUBE_AT-Vector3.UP*.317,CANOPY,2.01,5.59),
			kit.light(cell,Vector3(-4.38,.25,-6.81),Color("5bc9b1"),.397,3.3),
			kit.light(cell,plan.centre,ARC,5.12,9.53),
			kit.light(cell,Vector3(1.55,3.98,-11.84),Color("efae66"),2.364,8.42)]
		var energy=PackedFloat32Array()
		for bulb in lamps:
			bulb.light_specular=0. if bulb==lamps[2] else .203
			energy.append(bulb.light_energy)
		stage.cells.append({"node":cell,"index":index,"lamps":lamps,"energy":energy,"gain":-1.,
				"advert":advert,"ordinary":ordinary,"warning":warning,"guest":guest,"silk":umbrella})

func mark(value: bool):
	if value==lit: return
	lit=value
	beacon.emission_energy_multiplier=3.12 if lit else 0.
	signal_glow.set_shader_parameter("intensity",.634 if lit else 0.)
	for skin in skins: skin.set_shader_parameter("stop_lit",1. if lit else 0.)

# The change is already there when the corner opens, not a texture
# swapped in front of a player crossing the distance threshold.
static func dress(stage,cell,at: float,seen: bool,t: float):
	var station=(cell.index+stage.base_section)*Path.BLOCK+Path.STOP
	var printed=seen or absf(station)>=Path.BLOCK
	var art=cell.warning if printed else cell.ordinary
	if cell.advert.material_override!=art: cell.advert.material_override=art
	var shadow=cell.guest
	# Adjacent stops can be visible at the same time when looking back
	# under the bridge. Never slide one passenger across that gap.
	var active=printed and absf(station-at)<27.
	if shadow.visible!=active: shadow.visible=active
	if not active: return
	var foot=Vector3(4.031,Corner.TREAD-.034,-Path.STOP-1.943)
	var gaze=cell.node.to_local(stage.eye.global_position)-foot
	var close=1.-smoothstep(1.803,4.33,gaze.length())
	var facing=atan2(minf(gaze.x,-.43),gaze.z)
	shadow.transform=Transform3D(Basis(Vector3.UP,facing).scaled(Vector3.ONE*.904),foot)
	shadow.pose(t,.012+close*.135,close*.46+stage.response*.267,0.)
	# Fix one wrist to the shaft. A slow lift at the edge of the shelter
	# lets the viewer see under the red brim without turning their camera.
	var arm=shadow.arms[0]
	arm.upper.rotation=Vector3(-.143,0.,-.125)
	arm.lower.rotation=Vector3(-1.836,0.,.391)
	arm.hand.rotation=Vector3(.66,0.,0.)
	arm.hand.reach(t,.92,.07)
	var handle=shadow.to_local(arm.hand.global_position)+Vector3(-.022,.046,.064)
	var umbrella=cell.silk
	umbrella.rotation=Vector3(.282-.47*close,0.,.045)
	umbrella.position=handle+umbrella.basis.y*(.548+.154*close)

func wait_for_bus(stage,row,t: float,index: int,phase: float):
	mark(row.seen)
	var wait=Path.stop_offset(phase)
	var distance=absf(wait)
	var stop=Corner.track(index,phase-wait)
	var at=(index+stage.base_section)*Path.BLOCK+phase
	for cell in stage.cells: dress(stage,cell,at,row.seen,t)
	stage.key_light.position=stage.eye.position+Vector3(0,.27,-.89)
	stage.key_light.light_color=CANOPY.lerp(LAMP,stage.light)
	stage.key_light.light_energy=.183+stage.light*1.81
	stage.far_light.global_position=stop*Vector3(1.83,2.263,-.63)
	stage.far_light.light_energy=(1.09+.12*sin(t*2.7))*(1.-smoothstep(7.,12.,distance)) if lit else 0.

func drive(stage,index: int,phase: float,passing: float):
	var moving=passing>0.
	if stage.bus.visible!=moving:
		stage.bus.visible=moving
		for skin in skins: skin.set_shader_parameter("moving",moving)
	if not moving: return
	# Let both headlights clear the corner before the car straightens.
	var beam=passing*(1.-smoothstep(.05,.59,stage.departure))
	# Drive the axle centres around the same bend. A rigid tangent at
	# the midpoint would swing both bumpers through the outer pavement.
	var at=lerpf(Path.BLOCK+5.65,phase+1.3,passing)-stage.departure*stage.departure*9.
	var first=Corner.track(index,at-Coach.AXLE)*Vector3(-.18,0.,0.)
	var last=Corner.track(index,at+Coach.AXLE)*Vector3(-.18,0.,0.)
	var axis=Basis.looking_at(last-first,Vector3.UP)
	stage.bus.transform=Transform3D(axis,(first+last)*.5)
	# Single distance clock: a late join and a full stop both preserve wheel phase.
	for pivot in hubs: pivot.rotation.x=(Path.BLOCK+5.65-at)/Coach.RADIUS
	Coach.turn_to_window(riders,stage.bus.to_local(stage.eye.global_position),passing)
	for head in stage.headlights: head.light_energy=passing*1.46
	for skin in skins:
		skin.set_shader_parameter("car",stage.bus.position)
		skin.set_shader_parameter("front",axis.z)
		skin.set_shader_parameter("head_a",stage.headlights[0].global_position)
		skin.set_shader_parameter("head_b",stage.headlights[1].global_position)
	if beam!=last_beam:
		for skin in skins: skin.set_shader_parameter("passing",beam)
		last_beam=beam

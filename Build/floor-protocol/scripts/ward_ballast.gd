extends Node3D
## The original circuit remains authoritative. A bulb that loses power
## must go dark in the scene as well as on the walls around it.
var circuits=[]
var gl=false
var view_at=Vector3.INF
var desired=[]
var changing=false
var maximum=3
var selection=0.

class Fitting extends "res://scripts/campaign/residential_mesh.gd":
	const ENAMEL=Color("d5d3ce")
	const TARNISH=Color("534c46")
	const PORCELAIN=Color("e5d8c3")
	func surface(finish: int) -> StandardMaterial3D:
		var m=StandardMaterial3D.new()
		if finish==METAL:
			m.vertex_color_use_as_albedo=true
			m.vertex_color_is_srgb=true
			m.albedo_texture=preload("res://assets/fieldwork/old_zinc.png")
			m.albedo_color=Color(1.27,1.32,1.29)
			m.uv1_triplanar=true
			m.uv1_scale=Vector3.ONE*2.15
			m.metallic=.28; m.roughness=.41
		else:
			m.albedo_color=Color("b9b9ba")
			m.emission_enabled=true
		return m

	func iron() -> ArrayMesh:
		# Angled baffle with ceramic lamp ends and wire guards.
		box(Vector3(0,.263,0),Vector3(1.25,.072,.154),ENAMEL,METAL)
		box(Vector3(0,.221,0),Vector3(1.265,.013,.176),PORCELAIN,METAL)
		for side in [-1.,1.]:
			box(Vector3(0,.194,side*.114),Vector3(1.275,.084,.018),ENAMEL,METAL,Basis(Vector3.RIGHT,-side*.722))
			box(Vector3(0,.161,side*.143),Vector3(1.275,.013,.021),TARNISH,METAL)
			box(Vector3(.622*side,.179,0),Vector3(.027,.098,.28),TARNISH,METAL)
			for d in [-1.,1.]:
				box(Vector3(.591*side,.189,d*.059),Vector3(.034,.072,.069),PORCELAIN,METAL)
		for x in [-.549,-.323,0.,.323,.549]:
			rod(Vector3(x,.119,-.09),Vector3(x,.119,.09),.004,TARNISH,METAL,5)
			for d in [-1.,1.]:
				rod(Vector3(x,.16,.145*d),Vector3(x,.119,.09*d),.004,TARNISH,METAL,5)
		for d in [-1.,1.]:
			rod(Vector3(-.575,.168,d*.059),Vector3(.575,.168,d*.059),.0208,Color.WHITE,GLAZE,12)
		return bake()

static func hang(map: Node3D,world):
	var bank=new()
	bank.name="WardBallasts"
	bank.gl=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	bank.maximum=2 if bank.gl else 3
	var body=Fitting.new().iron()
	# Only replace the old library lamp and its floating luminous quad.
	# The suspension rods meet the back of the new reflector.
	for area in map.get_node("Areas").get_children():
		var props=area.get_node_or_null("Props")
		if not props: continue
		for holder in props.get_children():
			if holder.name.begins_with("haunted_tube_light"):
				holder.hide()
			elif holder is MeshInstance3D and holder.position.y>2.3 and holder.get_aabb().size.is_equal_approx(Vector3(.85,.015,.09)):
				holder.hide()
	map.add_child(bank)
	for fixture in world.fixtures:
		var mount=MeshInstance3D.new()
		mount.name="TwinTube"
		mount.mesh=body
		mount.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var phosphor=body.surface_get_material(1).duplicate()
		mount.set_surface_override_material(1,phosphor)
		fixture.light.add_child(mount)
		fixture.light.shadow_opacity=.78
		bank.circuits.append({"fixture":fixture,"bulb":phosphor,"last":Color(0,0,0,-1),"score":0.})
	bank.follow()

func follow():
	for item in circuits:
		var lamp=item.fixture.light
		var color=lamp.light_color
		color.a=lamp.light_energy
		if item.last==color: continue
		item.last=color
		var f=clampf(lamp.light_energy/maxf(.01,item.fixture.base),0.,2.2)
		item.bulb.emission=lamp.light_color
		# Leave the wires against the glass visible at night. No glowing
		# white quads or very bright bloom through a 14% emergency state.
		item.bulb.emission_energy_multiplier=(1.02 if gl else 2.21)*f

func allocate(eye: Vector3):
	view_at=eye
	var nearby=[]
	for item in circuits:
		var lamp=item.fixture.light
		var distance=lamp.global_position.distance_squared_to(eye)
		item.score=(distance+2.)/(.74+minf(2.,item.fixture.base)*.41)
		if lamp.shadow_enabled: item.score*=.79
		if distance<108.: nearby.append(item)
	nearby.sort_custom(func(a,b):return a.score<b.score)
	var selected=[]
	for item in nearby.slice(0,maximum):
		selected.append(item.fixture.light)
	if selected==desired: return
	changing=true
	if desired.is_empty():
		for item in circuits:
			var lamp=item.fixture.light
			lamp.shadow_enabled=lamp in selected
	desired=selected

func crossfade(delta: float):
	# Never turn on a fourth atlas slot to smooth the hand-off.
	var available=maximum
	changing=false
	for item in circuits:
		var lamp=item.fixture.light
		if not lamp.shadow_enabled: continue
		if not lamp in desired:
			lamp.shadow_opacity=move_toward(lamp.shadow_opacity,0.,delta*3.9)
			lamp.shadow_enabled=lamp.shadow_opacity>.005
			changing=true
		if lamp.shadow_enabled: available-=1
	for lamp in desired:
		if not lamp.shadow_enabled and available>0:
			available-=1
			lamp.shadow_opacity=0.
			lamp.shadow_enabled=true
		if lamp.shadow_enabled and lamp.shadow_opacity<.775:
			lamp.shadow_opacity=move_toward(lamp.shadow_opacity,.78,delta*3.28)
			changing=true

func _process(delta):
	if not is_visible_in_tree(): return
	follow()
	if changing: crossfade(delta)
	selection-=delta
	if selection>0.: return
	selection=.166
	var eye=get_viewport().get_camera_3d()
	if is_instance_valid(eye) and eye.global_position.distance_squared_to(view_at)>.64:
		allocate(eye.global_position)

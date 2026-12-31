extends RefCounted
## The public feed drives the poles, lanterns and park lodges. The three
## scripted alley lamps and the convenience store generator are separate.
const HALO=preload("res://shaders/lamp_halo.gdshader")
const STREET_GLASS="Lights_01"
const STREET_EMISSION=2.35
var road: Array[OmniLight3D]=[]
var garden: Array[OmniLight3D]=[]
var lodges: Array[OmniLight3D]=[]
var opal: StandardMaterial3D
var lenses: Dictionary={}
var halos: MultiMeshInstance3D
var towers: Array[MeshInstance3D]=[]
var residences: Array[ShaderMaterial]=[]
var brick_windows: Array[ShaderMaterial]=[]
var skyline: ShaderMaterial
var flats:=ShaderMaterial.new()
var previous=-1.0
var blackout=false
var adverts: Array[ShaderMaterial]=[]

func _init():
	flats.shader=preload("res://shaders/tenement_light.gdshader")

func install(map: Node3D,indoor_layer: int):
	# The two-sided cases have separate prints. Never overwrite their
	# local backlights: those still follow each shop or landing circuit.
	for key in ["DistrictScreens","StreetAds"]:
		var cases=map.get_node_or_null(key)
		if not cases: continue
		for box in cases.get_children():
			adverts.append(box.get_node("Enamel").material_override)
	var mounts: Array[Transform3D]=[]
	var centers={}
	for node in map.get_node("StreetLights").get_children():
		if node is OmniLight3D:
			road.append(node)
		elif node is MeshInstance3D:
			bind_lens(map,node,STREET_GLASS,3.2,mounts,centers)
	var grounds=map.get_node("Ground/GardenLandscape")
	for post in grounds.find_children("Lantern_*","Node3D",false,false):
		for light in post.find_children("*","OmniLight3D",true,false): garden.append(light)
		for mesh in post.find_children("*","MeshInstance3D",true,false):
			bind_lens(map,mesh,"lantern_lightMAT",1.85,mounts,centers)
	configure(road,indoor_layer,Color("ffcc8d"))
	configure(garden,indoor_layer,Color("ffdcaa"))
	var park=map.get_node_or_null("Buildings/ParkLodges")
	if park:
		for lamp in park.find_children("*","OmniLight3D",true,false): lodges.append(lamp)
		configure(lodges,indoor_layer,Color("ffda9d"))
		# One local glass material per map. Porch lights have no street halo.
		for bulbs in park.find_children("Opal","MeshInstance3D",true,false):
			if not opal: opal=bulbs.get_active_material(0).duplicate()
			bulbs.set_surface_override_material(0,opal)
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	var quad=QuadMesh.new(); quad.size=Vector2.ONE
	batch.mesh=quad; batch.instance_count=mounts.size()
	for i in mounts.size(): batch.set_instance_transform(i,mounts[i])
	halos=MultiMeshInstance3D.new()
	halos.name="Lamplight"; halos.multimesh=batch
	halos.material_override=ShaderMaterial.new(); halos.material_override.shader=HALO
	halos.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halos.set_meta("optical_only",true)
	map.get_node("Atmosphere").add_child(halos)
	# The T blocks are sealed scenery. Never project a false window onto
	# HouseA, A01's walkable apartments or the shops on the blackout circuit.
	var roof=preload("res://scripts/campaign/tenement_roof.gd").new()
	for block in map.get_node("Buildings").get_children():
		if not str(block.get_meta("building_id","")).begins_with("T"): continue
		for facade in block.find_children("flat_*","MeshInstance3D",false,false):
			roof.fit(facade,int(str(block.get_meta("building_id")).trim_prefix("T")))
			if facade.has_node("RainGoods"): block.set_meta("rain_finishes",[facade.material_override])
			towers.append(facade)
	# The five upgraded families resolve the air and curtains in their
	# opaque material. Untouched families retain the old atlas/veil pair.
	var fitted: Dictionary=map.get_meta("walkup_facades",{})
	brick_windows.assign(map.get_meta("brick_facades",[]))
	# The original 1100 x 500 m ellipse passed through the northern and
	# southern blocks. Clear even the outermost lot (r = 972.23 m) and
	# draw behind the window glass, on the original 288 strips.
	var ring=map.get_node("Backdrop/DistantCity")
	ring.scale.z=1100./500.
	skyline=ShaderMaterial.new()
	skyline.shader=preload("res://shaders/walkup_skyline.gdshader")
	skyline.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-2
	ring.material_override=skyline
	for haze in map.get_node("Backdrop").get_meta("distance_materials",[]):
		var atlas=haze.get_shader_parameter("alpha_texture")
		if atlas and atlas.resource_path.ends_with("_houses.png"):
			var facade=fitted.get(atlas.resource_path,haze)
			facade.set_shader_parameter("map_origin",map.global_position)
			residences.append(facade)

func windows(hour: float,night: bool,level: float=1.):
	var fraction=0.
	if night:
		fraction=lerpf(.23,.065,smoothstep(19.,24.,hour)) if hour>=18. else .045
		fraction*=level
	for facade in towers:
		if night==(facade.material_overlay==flats): continue
		facade.material_overlay=flats if night else null
		if night:
			var skin=facade.material_override
			var plan=Vector3(skin.get_shader_parameter("block"),skin.get_shader_parameter("height"),float(skin.get_shader_parameter("elbow")))
			facade.set_instance_shader_parameter("floor_plan",plan)
	flats.set_shader_parameter("lit_fraction",fraction)
	if skyline: skyline.set_shader_parameter("lit_fraction",fraction)
	for haze in residences: haze.set_shader_parameter("lit_fraction",fraction)
	for face in brick_windows: face.set_shader_parameter("lit_fraction",fraction)

func configure(lamps: Array[OmniLight3D],indoor_layer: int,tint: Color):
	for lamp in lamps:
		lamp.light_cull_mask&=~indoor_layer
		lamp.light_specular=.24
		lamp.light_color=tint

static func socket(mesh: Mesh,surface: int) -> Vector3:
	var vertices: PackedVector3Array=mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var bounds=AABB(vertices[0],Vector3.ZERO)
	for v in vertices: bounds=bounds.expand(v)
	return bounds.get_center()

func bind_lens(map: Node3D,node: MeshInstance3D,key: String,diameter: float,mounts: Array[Transform3D],centers: Dictionary):
	for surface in node.mesh.get_surface_count():
		var original=node.get_active_material(surface) as BaseMaterial3D
		if not original or original.resource_name!=key: continue
		# Don't switch the source material shared by shops, distant buildings
		# and the separate alley puzzle. One local lens per fixture design.
		if not lenses.has(key): lenses[key]=original.duplicate()
		node.set_surface_override_material(surface,lenses[key])
		# The arm and lamp glass are offset from the pole, sometimes by
		# more than a metre. Cache the actual light surface in mesh space.
		if not centers.has(node.mesh): centers[node.mesh]=socket(node.mesh,surface)
		var at=map.to_local(node.to_global(centers[node.mesh]))
		mounts.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*diameter),at))
		break

func dim(lamps: Array[OmniLight3D],energy: float):
	for lamp in lamps:
		lamp.light_energy=energy
		lamp.visible=energy>0.

func set_level(level: float,outage: bool=false):
	if is_equal_approx(previous,level) and blackout==outage: return
	if previous<0. or blackout!=outage:
		blackout=outage
		for face in adverts: face.set_shader_parameter("blackout",blackout)
	previous=level
	dim(road,level*1.42)
	dim(garden,level*.74)
	dim(lodges,0. if blackout else lerpf(.52,1.58,level))
	if opal: opal.emission_energy_multiplier=0. if blackout else lerpf(.16,2.7,level)
	for key in lenses:
		lenses[key].emission_energy_multiplier=level*(STREET_EMISSION if key==STREET_GLASS else 1.65)
	halos.visible=level>0.
	halos.material_override.set_shader_parameter("strength",level*.19)

extends Node3D
## The rain belongs to the street, not the player's screen. All optical
## cameras see the same moving field and the same lamp positions. The
## listener is the player, even when looking at a remote camera.
const FIELD=Vector2(420,300)
const CENTRE=FIELD*.5
const DROPS=preload("res://shaders/eaves_rain.gdshader")
const EAVES=preload("res://assets/audio/registry_rain/eaves.ogg")
const Glass=preload("res://scripts/campaign/huaiyin_building_glass.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
# Stagger the samples so they cross a straight eave one at a time.
const SKY_SAMPLES=[Vector3.ZERO,Vector3(1.6,0,.65),Vector3(-.65,0,1.6),Vector3(-1.6,0,-.65),Vector3(.65,0,-1.6)]
# Rain intensity and residual surface water, in story time.
const FRONT={
	"D1-05":Vector2(.53,.81),
	"D2-01":Vector2(0.,.74),
	"D2-02":Vector2(0.,.37),
	"D2-04":Vector2(.94,1.),
	"D3-01":Vector2(0.,.59),
	"D3-02":Vector2(0.,.39),
	"D3-04":Vector2(.32,.47),
	"D3-05":Vector2(.76,1.),
	"D3-06":Vector2(.53,.93),
	"D4-01":Vector2(0.,.82),
	"D4-02":Vector2(0.,.34),
	"D4-04":Vector2(.32,.48),
	"D5-01":Vector2(0.,.58),
	"E-01":Vector2(.37,.91),
	"E-02":Vector2(.37,.91)
}
var c
var batch: MultiMeshInstance3D
var patter: AudioStreamPlayer
var exposed: Image
var surface: Texture2D
var pools: Texture2D
var paving=[]
var outdoors=[]
var cladding=[]
var last_wall_wet=-1.
var glazing: Array[ShaderMaterial]=[]
var reflections: Array[ShaderMaterial]=[]
var lanterns: Texture2D
var lamp_height=0.
var rain=0.
var grade=-1
var drop_count=0
var grid_ms=0.
var cover=0.
var probe_wait=0.
var origin=Vector3.ZERO
var cloud_seconds:=0.0

# One clock for the player and all optical views, including dry weather.
# Changing the sky material itself would invalidate the radiance map.
func _process(delta: float):
	cloud_seconds+=delta
	RenderingServer.global_shader_parameter_set(&"fp_cloud_seconds",cloud_seconds)

func mount(chapter):
	c=chapter
	name="PassingShower"
	c.map.get_node("Atmosphere").add_child(self)
	origin=c.map.global_position
	paving=c.map.get_meta("paving_materials",[]).duplicate()
	cladding.append_array(c.map.get_meta("walkup_facades",{}).values())
	cladding.append_array(c.map.get_meta("brick_facades",[]))
	for place in c.map.get_node("Buildings").get_children():
		if place.has_meta("rain_finishes"): cladding.append_array(place.get_meta("rain_finishes"))
	for pane in Glass.street_windows(c.map):
		if pane not in cladding: cladding.append(pane)
	# Include fitted storefronts already in rain_finishes. The station
	# panes sharing the same glass stay dry below the street datum.
	for finish in cladding:
		if not finish is ShaderMaterial or finish.shader!=Glass.WINDOW: continue
		finish.set_shader_parameter("district_origin",origin)
		finish.set_shader_parameter("zinc",preload("res://assets/fieldwork/old_zinc.png"))
		finish.set_shader_parameter("street",true)
		reflections.append(finish)
	var garden=c.map.get_node_or_null("Ground/GardenLandscape")
	if garden: preload("res://scripts/campaign/courtyard_sedge.gd").in_season(garden,cladding)
	# Prepared pages may have distinct copies. Resolve each source sheet
	# once, including the intact but hidden original for the breakable bay.
	for key in ["A02","A03","HouseA/Door_garden_door_left"]:
		var house=c.map.get_node_or_null("Buildings/"+key)
		if not house: continue
		for mesh in house.get_children():
			if not mesh is MeshInstance3D or not mesh.mesh: continue
			if not str(mesh.name).begins_with("Glass") and not str(mesh.name).begins_with("garden_gate"): continue
			for i in mesh.mesh.get_surface_count():
				var skin=mesh.get_active_material(i) as ShaderMaterial
				if not skin or skin.shader!=preload("res://shaders/house_window.gdshader"): continue
				Street.landmark(mesh)
				if skin in glazing: continue
				glazing.append(skin)
				reflections.append(skin)
				skin.set_shader_parameter("map_origin",origin)
	# LevelPaving and the visible copy cut around the service shaft
	# share this material, including on cached map pages.
	var level=c.map.get_node_or_null("Ground/GardenLandscape/LevelPaving")
	if level and level.material_override is ShaderMaterial and level.material_override.shader==preload("res://shaders/courtyard_slab.gdshader"):
		paving.append(level.material_override)
	for tile in paving:
		tile.set_shader_parameter("aggregate",preload("res://assets/forecourt/concrete.png"))
		tile.set_shader_parameter("relief",load("res://huaiyin_v6/assets/downtown/T_MetalConcrete_Normal.png"))
		tile.set_shader_parameter("mineral",load("res://huaiyin_v6/assets/downtown/T_MetalConcrete_ORM.png"))
	outdoors=paving+c.map.get_meta("hardscape_materials",[])
	for tile in outdoors:
		tile.set_shader_parameter("flecks",load("res://assets/fieldwork/old_zinc.png"))
		tile.set_shader_parameter("map_origin",origin)
		tile.set_shader_parameter("dressed",true)
		tile.set_shader_parameter("wetness",0.)
	set_physics_process(false)

func forecast() -> Vector2:
	return FRONT.get(c.public.get("five_day",{}).get("event",""),Vector2.ZERO)

func mark(sheet: Image,rect: Rect2,tint: Color,scale_factor: float):
	var start=Vector2i(((rect.position+CENTRE)*scale_factor).floor())
	var end=Vector2i(((rect.end+CENTRE)*scale_factor).ceil())
	var region=Rect2i(start,end-start).intersection(Rect2i(Vector2i.ZERO,sheet.get_size()))
	if region.has_area(): sheet.fill_rect(region,tint)

func shelter(box: AABB):
	if not box.has_surface() or box.end.y<1.92 or box.size.x<.85 or box.size.z<.85: return
	var rect=Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
	mark(exposed,rect.grow(.17),Color.BLACK,2.)

func rooflines():
	# Conservative silhouettes: sloping roofs and canopies should keep
	# their edges dry too. Do not trace raindrops per frame or per camera.
	for place in c.map.get_node("Buildings").get_children():
		if not place is Node3D: continue
		if place.has_meta("home_bounds"):
			shelter(place.transform*place.get_meta("home_bounds"))
		for node in place.find_children("*","MeshInstance3D",true,false):
			if not node.mesh: continue
			# A few upright faces in the same mesh as the parking surface,
			# and an L-shaped wall, are not roofs over the adjoining lots.
			if place.name==&"B03" and node.name==&"Asphalt": continue
			if place.name==&"B05" and node.name==&"Wall": continue
			var box=node.global_transform*node.get_aabb()
			box.position-=origin
			shelter(box)

func install(air: ShaderMaterial,lights):
	var start=Time.get_ticks_usec()
	exposed=Image.create(int(FIELD.x)*2,int(FIELD.y)*2,false,Image.FORMAT_R8)
	exposed.fill(Color(.24,0,0))
	var roads=c.map.get_meta("road_bounds",[])
	for strip in roads: mark(exposed,strip.grow(2.42),Color(.79,0,0),2.)
	for strip in roads: mark(exposed,strip,Color.WHITE,2.)
	rooflines()
	surface=ImageTexture.create_from_image(exposed)
	air.set_shader_parameter("pavement",surface)
	# Fine grain from the zinc plate breaks up the glints, not a colour overlay.
	air.set_shader_parameter("tooth",load("res://assets/fieldwork/old_zinc.png"))
	air.set_shader_parameter("district_origin",origin)
	# The real bulb is offset from its pole. Encode the aligned positions
	# instead of a row of screen-space highlights or an extra mirror camera.
	var bulbs=Image.create(int(FIELD.x),int(FIELD.y),false,Image.FORMAT_RGBAH)
	bulbs.fill(Color(0.,0.,0.,0.))
	for lamp in lights.road:
		var point=lamp.global_position-origin
		lamp_height+=point.y
		mark(bulbs,Rect2(point.x,point.z,0.,0.).grow(5.),Color(point.x,point.z,point.y,1.),1.)
	lamp_height/=maxi(1,lights.road.size())
	pools=ImageTexture.create_from_image(bulbs)
	air.set_shader_parameter("posts",pools)
	air.set_shader_parameter("lamp_height",lamp_height)
	# The low court lights and tall road poles sit at different heights.
	# Store the former only on the concrete, never mirror them in the turf.
	if not outdoors.is_empty() and not lights.garden.is_empty():
		bulbs.fill(Color(0.,0.,0.,0.))
		var height=0.
		for lamp in lights.garden:
			var point=lamp.global_position-origin
			height+=point.y
			mark(bulbs,Rect2(point.x,point.z,0.,0.).grow(4.),Color(point.x,point.z,point.y,1.),1.)
		lanterns=ImageTexture.create_from_image(bulbs)
		for tile in outdoors:
			tile.set_shader_parameter("exposed",surface)
			tile.set_shader_parameter("posts",lanterns)
			tile.set_shader_parameter("lantern_height",height/lights.garden.size())
	grid_ms=(Time.get_ticks_usec()-start)*.001

func make_rain():
	var mesh=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	var sheet=QuadMesh.new()
	sheet.size=Vector2.ONE
	mesh.mesh=sheet
	mesh.instance_count=3420
	var dice=RandomNumberGenerator.new()
	dice.seed=737213
	for i in mesh.instance_count:
		mesh.set_instance_transform(i,Transform3D.IDENTITY)
		mesh.set_instance_custom_data(i,Color(dice.randf(),dice.randf(),dice.randf(),dice.randf()))
	mesh.custom_aabb=AABB(Vector3(-220,-1,-160),Vector3(440,55,320))
	batch=MultiMeshInstance3D.new()
	batch.name="Shower"
	batch.multimesh=mesh
	batch.ignore_occlusion_culling=true
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.set_meta("optical_only",true)
	var drops=ShaderMaterial.new()
	drops.shader=DROPS
	drops.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY+2
	drops.set_shader_parameter("exposed",surface)
	drops.set_shader_parameter("district_origin",origin)
	batch.material_override=drops
	add_child(batch)
	patter=AudioStreamPlayer.new()
	patter.name="Eaves"
	patter.bus="SFX"
	patter.stream=EAVES
	patter.volume_db=-70.
	add_child(patter)

func set_front(air: ShaderMaterial,lights,conditions: Vector2,street: float,evening: float=-1.):
	# A dead lamp has no reflection. Rain and glass still see a night sky.
	if evening<0.: evening=street
	if not surface and conditions.y>0.: install(air,lights)
	air.set_shader_parameter("wetness",conditions.y)
	air.set_shader_parameter("intensity",conditions.x)
	air.set_shader_parameter("lamp_power",street)
	if not is_equal_approx(last_wall_wet,conditions.y):
		last_wall_wet=conditions.y
		for finish in cladding: finish.set_shader_parameter("wetness",conditions.y)
	for skin in glazing: skin.set_shader_parameter("storm",Vector3(conditions.x,conditions.y,evening))
	c.map.set_meta("wall_wet",conditions.y)
	if c.map.has_meta("kiln_wall"): c.map.get_meta("kiln_wall").set_shader_parameter("wetness",conditions.y)
	for tile in outdoors:
		tile.set_shader_parameter("wetness",conditions.y)
		tile.set_shader_parameter("shower",conditions.x)
		tile.set_shader_parameter("street",street)
	rain=conditions.x
	if rain>0. and not is_instance_valid(batch): make_rain()
	if not is_instance_valid(batch): return
	batch.visible=rain>0.
	if not batch.visible:
		patter.stop()
		patter.volume_db=-70.
		probe_wait=0.
		set_physics_process(false)
		return
	grade=-1
	set_budget()
	batch.material_override.set_shader_parameter("evening",evening)
	if not patter.playing: patter.play()
	set_physics_process(true)

func set_budget():
	var value=clampi(int(c.game.graphics_quality),0,2)
	if grade==value: return
	grade=value
	drop_count=roundi([1350,2520,3420][grade]*rain)
	batch.multimesh.visible_instance_count=drop_count

func outside(at: Vector3) -> bool:
	if not exposed or at.y-origin.y<-.6: return false
	var cell=Vector2i(((Vector2(at.x-origin.x,at.z-origin.z)+CENTRE)*2.).floor())
	return Rect2i(Vector2i.ZERO,exposed.get_size()).has_point(cell) and exposed.get_pixelv(cell).r>.1

func overhead_cover(at: Vector3) -> float:
	# The visual mask includes whole garden meshes. Only solid overhead
	# surfaces muffle the loop; one branch or a wall beside us is negligible.
	var space=get_world_3d().direct_space_state
	var ray=PhysicsRayQueryParameters3D.new()
	ray.collision_mask=9
	var hits=0
	for offset in SKY_SAMPLES:
		ray.from=at+Vector3.UP*1.45+offset
		ray.to=ray.from+Vector3.UP*14.
		if not space.intersect_ray(ray).is_empty(): hits+=1
	return smoothstep(.2,1.,float(hits)/SKY_SAMPLES.size())

func _physics_process(delta):
	if not is_instance_valid(c) or not is_instance_valid(c.game.local_player): return
	set_budget()
	var at=c.game.local_player.global_position
	var depth=origin.y-at.y
	var target=-70.
	probe_wait-=delta
	if not c.paused and not c.failure and c.map_kind=="home" and depth<1.7:
		if probe_wait<=0.:
			cover=overhead_cover(at)
			probe_wait=.12
		var level=lerpf(-30.,-23.,rain)-6.*cover
		target=lerpf(level,-70.,smoothstep(.6,1.7,depth))
	patter.volume_db=lerpf(patter.volume_db,target,1.-exp(-2.2*delta))

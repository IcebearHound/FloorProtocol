extends RefCounted
## Switch state belongs to the host's saved flags; light/glass are presentation.
const LAYER=preload("res://scripts/render_layers.gd").HOME_INTERIOR
const PREFIX="home_light_"
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const StableMesh=preload("res://scripts/campaign/foliage_stability.gd")
const PatioReceivers=preload("res://scripts/campaign/home_patio_receivers.gd")
const Finish=preload("res://scripts/campaign/residential_finish.gd")
const Surface=preload("res://scripts/campaign/surface_finish.gd")
const Moving=preload("res://scripts/campaign/moving_receivers.gd")
const Held=preload("res://scripts/held_lighting.gd")
const GLOW=.7
# Desktop GL links new materials synchronously. Reveal each dense set in
# smaller draws behind the curtain. Limits are FOV (degrees), far (metres).
const GL_ROOM_PROBES=[Vector2(4.,1.5),Vector2(16.,4.),Vector2(30.,6.),Vector2(42.,12.),Vector2(54.,18.)]
const GL_BATH_PROBES=[Vector2(28.,5.),Vector2(56.,11.)]
const GL_ENTRY_PROBES=[Vector2(INF,38.),Vector2(INF,56.)]
const WARM_VIEWS=[
	[Vector3(-.25,2.15,4.6),Vector3(4,1.45,1.3)],
	[Vector3(4.3,2.15,-5.7),Vector3(1.8,1.5,-2)],
	[Vector3(-1.4,2.15,-5.5),Vector3(-.2,1.5,-4)],
	[Vector3(-4.2,5.38,2.8),Vector3(-6.8,4.9,-.7)],
	[Vector3(1.4,5.38,-5.8),Vector3(3.5,4.9,-3.5)],
	[Vector3(.2,5.38,6.3),Vector3(2,4.9,4.2)],
	[Vector3(4.6,5.38,.8),Vector3(3.2,4.9,.7)],
	[Vector3(-5,2.0,1),Vector3(-5,1.0,4.5)]
]
const ROOMS=[
	["living","客厅",Vector3(2.4,3.35,4.5)],
	["kitchen","厨房",Vector3(3.8,3.35,-3.6)],
	["bath","一楼卫生间",Vector3(-1.0,3.35,-4.3)],
	["bedroom0","西卧室",Vector3(-4.8,6.65,.5)],
	["bedroom1","北卧室",Vector3(1.8,6.65,-4.5)],
	["bedroom2","南卧室",Vector3(1.4,6.65,4.5)],
	["upper_bath","二楼卫生间",Vector3(4.4,6.65,.5)],
	["garage","车库",Vector3(-5,3.35,0)]
]
const Wall=preload("res://scripts/campaign/wall_rocker.gd")
const PANEL_ROOMS={
	"Light_switch":"living","Light_switch_001":"living","Light_switch_003":"living",
	"Light_switch_004":"kitchen","Light_switch_005":"kitchen",
	"Light_switch_006":"bath","Light_switch_007":"garage","Light_switch_008":"garage",
	"Light_switch_009":"bedroom0","Light_switch_010":"bedroom0","Light_switch_011":"bedroom1",
	"Light_switch_012":"upper_bath","Light_switch_013":"bedroom2","Light_switch_014":"upper_bath"
}
# Each of the two ground-floor bays has three frames behind a single screen.
# Keys are the physical work sites in FiveDayBoarding, not room circuits.
const WINDOW_SCREENS={
	"Window_frame":"north","Window_frame_002":"north","Window_frame_003":"north",
	"Window_frame_001":"east","Window_frame_005":"east","Window_frame_007":"east",
	"Window_frame_004":"entry_side","Window_frame_006":"south","Window_frame_008":"west_front",
	"Window_frame_009":"bath","Window_frame_010":"west","Window_frame_011":"north_room"
}
var c
var map_id=0
var fixtures={}
var windows=[]
var memory: Node3D
var dial=Clock.new()
var receivers: Moving
var environment_signature=[]
var contact_mode=-1
var circuit_signature=[]
var shadow_signature=[]
var shadow_order=[]
var warming=false
var warmed_map_id=0
var entry_pending=false
var warmup_draws=0
var reused_views=0
# A disk hit still requires real entrance probes and every pair through
# the last observed compilation. It never marks a map as warmed on its own.
var completed_profile=[]
var archive_key=""
var archive_through=0
var required_views=0
var reuse_source="cold"
var archive_confirmed=false
var prepared_bulbs=0
var lifecycle_epoch=0
var warmup_generation=0
var tree_reference: WeakRef

static func station(key: String) -> bool:
	return key.begins_with(PREFIX) and not key.trim_prefix(PREFIX).is_empty()

static func powered(view: Dictionary) -> bool:
	# The first low-voltage fault also cuts the house circuit. An evening
	# on its own is not an outage: keep the later working nights playable.
	var event=view.get("five_day",{}).get("event","")
	if event=="D1-05": return false
	if event=="" and int(view.get("day",1))==1 and view.get("home_tasks",{}).get("evening_blackout",false): return false
	return int(view.get("day",1))<4 or float(view.get("power",0))>0

static func switched(view: Dictionary,key: String) -> bool:
	return bool(view.get("flags",{}).get("home_lights",{}).get(key,false))

func begin_setup(chapter) -> bool:
	if not is_instance_valid(chapter) or not Layout.active(chapter) or chapter.map.get_meta("layout_revision","")!="huaiyin-v6":
		reset(); return false
	if c==chapter and map_id==chapter.map.get_instance_id(): return false
	reset()
	c=chapter
	map_id=c.map.get_instance_id(); fixtures.clear(); windows.clear(); environment_signature=[]
	shadow_signature=[]; shadow_order=[]; warmed_map_id=0; warmup_draws=0
	contact_mode=-1
	var home=c.map.get_node("Buildings/HouseA")
	var visual=c.map.get_node("Buildings/A02")
	var holder=Node3D.new(); holder.name="HomeLighting"; home.add_child(holder)
	return true

func surface_groups() -> Array:
	var groups=[[c.map.get_node("Buildings/HouseA"),false],[c.map.get_node("Buildings/A02"),true]]
	var cabinets=c.map.get_node_or_null("Cabinets")
	if cabinets:
		for rig in cabinets.get_children():
			var key=str(rig.get_meta("cabinet_key",""))
			if key.begins_with("cabinet_housea_") or key in ["wardrobe","bath_storage"]: groups.append([rig,false])
	return groups

func setup(chapter):
	if not begin_setup(chapter): return
	var materials={}; var meshes={}
	for group in surface_groups(): prepare_surfaces(group[0],materials,meshes,group[1])
	# Direct co-op entry may bind the paged street without setup_async.
	var loading=c.game.campaign_loading
	var patterns=loading.fitting_patterns if loading.pattern_task<0 else {}
	var drawings=Finish.take_drawings(patterns)
	for job in Finish.steps(c.map,LAYER,patterns,drawings): job.call()
	for job in fixture_steps(drawings): job.call()

func setup_async(chapter,loading,ticket: int,patterns: Dictionary={}) -> bool:
	if not begin_setup(chapter): return c==chapter and is_instance_valid(c) and map_id==c.map.get_instance_id()
	var epoch=lifecycle_epoch; var instance=map_id
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("home_fit")
	var materials={}; var meshes={}; var clock=Time.get_ticks_usec()
	for group in surface_groups():
		for mesh in group[0].find_children("*","MeshInstance3D",true,false):
			prepare_surface(mesh,materials,meshes,group[1])
			if Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
				await loading.next_work_frame(ticket)
				if ticket!=loading.generation or lifecycle_epoch!=epoch or c!=chapter or not is_instance_valid(c.map) or c.map.get_instance_id()!=instance: return false
				clock=Time.get_ticks_usec()
	trace.mark("receivers")
	# Keep authored fittings in their original order. The last lighting
	# operations used to run in a single callback outside the frame budget.
	var drawings=Finish.take_drawings(patterns)
	for phase in ["fittings","fixtures"]:
		loading.queue_surfaces()
		var submitted=Time.get_ticks_usec()
		var fitting=phase=="fittings"
		var jobs=Finish.steps(c.map,LAYER,patterns,drawings) if fitting else fixture_steps(drawings)
		var label="槐荫里 · 布置街区" if fitting else "槐荫里 · 住户灯光"
		# The source-layout fitting pass spans many frames. A slow present
		# (including our own empty SurfacePass) builds no new materials.
		# On a claimed discrete-GPU load, pace intermediate warmups by work
		# alone. Keep the first/last submissions and the pre-room drain.
		var by_work=(fitting and loading.foreground_claimed and loading.startup_package_path.is_empty()
			and loading.background_pipelines() and RenderingServer.get_video_adapter_type()==RenderingDevice.DEVICE_TYPE_DISCRETE_GPU)
		var work=0; var peak=0; var slowest=-1
		var last_work=0; var intermediate=0
		for i in jobs.size():
			var start=Time.get_ticks_usec() if trace.enabled or by_work else 0
			jobs[i].call()
			var now=Time.get_ticks_usec()
			if trace.enabled or by_work: work+=now-start
			if trace.enabled and now-start>peak: peak=now-start; slowest=i
			if now-clock>=loading.FRAME_BUDGET_US:
				loading.caption.text="%s  %d / %d"%[label,i+1,jobs.size()]
				var fraction=float(i+1)/jobs.size()
				loading.progress.value=maxf(loading.progress.value,92.+(.8*fraction if fitting else .8+.2*fraction))
				# Submit new fittings during construction, not in a burst
				# on the last frame before the first room view.
				# Feed an idle integrated GPU earlier, but don't keep
				# redrawing empty passes on an already saturated queue.
				var elapsed=work-last_work if by_work else now-submitted
				if elapsed>=200000 or (loading.integrated_pipelines and elapsed>=50000 and int(RenderingServer.call("get_pending_mesh_pipelines"))==0):
					loading.queue_surfaces()
					submitted=now; last_work=work; intermediate+=1
				await loading.next_work_frame(ticket)
				if ticket!=loading.generation or lifecycle_epoch!=epoch or c!=chapter or not is_instance_valid(c.map) or c.map.get_instance_id()!=instance: return false
				clock=Time.get_ticks_usec()
		trace.mark(phase)
		if trace.enabled and slowest>=0:
			print("HOME_FIT_WORK phase=",phase," jobs=",jobs.size()," callbacks_ms=",work/1000.,
				" peak_ms=",peak/1000.," index=",slowest," method=",jobs[slowest].get_method(),
				" by_work=",by_work," intermediate_requests=",intermediate)
	return ticket==loading.generation

func fixture_steps(drawings: Dictionary={}) -> Array:
	var home=c.map.get_node("Buildings/HouseA"); var visual=c.map.get_node("Buildings/A02")
	var holder=home.get_node("HomeLighting")
	return [fit_ceilings.bind(holder,visual),bind_authored_bulbs.bind(holder,home,visual),
		fit_controls.bind(holder,home,visual),fit_receivers.bind(holder,home,visual,drawings.get("windows",{}))]

func fit_ceilings(holder: Node3D,visual: Node3D):
	circuit_signature=[]
	preload("res://scripts/campaign/washing_up.gd").fit(c,visual,LAYER)
	# Retire the two permanent fill lights: they previously survived all switches.
	for light in visual.find_children("*","Light3D",true,false): light.hide()
	for row in ROOMS: ceiling(holder,row)

func fit_controls(holder: Node3D,home: Node3D,visual: Node3D):
	fixtures[PREFIX+"garage"].bench=preload("res://scripts/campaign/bench_wall.gd").strip(holder,LAYER)
	bind_wall_switches(holder,home,visual)
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		# Joinery, sink, china and water are fitted after the original
		# receiver pass. Set visibility before shadow groups inherit it.
		if mesh.layers & LAYER and not mesh.ignore_occlusion_culling:
			keep_visible(mesh)
		var name=str(mesh.get_meta("source_node",mesh.name))
		if name.begins_with("Desk_lamp") or name=="Lamp_01": desk(holder,home,mesh,name)
		if name.begins_with("Window_frame"):
			var box: AABB=home.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
			window_light(holder,box,WINDOW_SCREENS[name])

func fit_receivers(holder: Node3D,home: Node3D,visual: Node3D,windows_drawn: Dictionary={}):
	memory=preload("res://scripts/campaign/home_memory.gd").new()
	memory.name="HomeMemory"; holder.add_child(memory)
	# The garage is a step below the house. Limit the continuous driveway
	# to the space between the actual roller doors.
	var slab=visual.get_node("ConcreteBare")
	var garage: AABB=home.global_transform.affine_inverse()*slab.global_transform*slab.get_aabb()
	var bounds: AABB=home.get_meta("home_bounds")
	var front=home.get_node("Door_garage_front")
	garage.position.z=home.get_node("Door_garage_rear").position.z
	garage.end=Vector3(garage.end.x,bounds.position.y,front.position.z)
	memory.install(LAYER,visual,front,garage,windows_drawn)
	receivers=Moving.new()
	receivers.install(c,home,LAYER,garage)
	for lamp in c.map.find_children("*","Light3D",true,false): Held.register(lamp,c.map)
	refresh_cameras()
	var tree=c.get_tree(); tree_reference=weakref(tree)
	if not tree.node_added.is_connected(camera_added): tree.node_added.connect(camera_added)
	preload("res://scripts/campaign/gl_exterior_sun_proxy.gd").install(c.map,LAYER)

func prepare_surfaces(node: Node,materials: Dictionary,meshes: Dictionary,separate_outside=false):
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		prepare_surface(mesh,materials,meshes,separate_outside)

func prepare_surface(mesh: MeshInstance3D,materials: Dictionary,meshes: Dictionary,separate_outside: bool):
	if not mesh.mesh: return
	if PatioReceivers.panel(mesh): PatioReceivers.split(mesh,c.map.get_node("Buildings/HouseA"),LAYER)
	# The plaster and cladding use different receiving layers. Through
	# a reveal the shadow lens sees the back of the plaster, not its
	# street-facing cladding. Keep the visible material single-sided.
	if str(mesh.get_meta("source_node",mesh.name)).begins_with("Home"):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var outside=outdoor_portal(mesh)
	if separate_outside and not outside and not mesh.has_meta("home_portal_side"): outside=separate_shell(mesh,materials)
	if outside:
		preload("res://scripts/render_layers.gd").set_mask(mesh,(mesh.layers & ~LAYER)|1)
		mesh.set_meta("home_exterior",true)
	else: prepare_receiver(mesh,meshes)
	if mesh.material_override is BaseMaterial3D:
		mesh.material_override=non_emissive(mesh.material_override,materials)
	else:
		for i in mesh.mesh.get_surface_count():
			var source=mesh.get_active_material(i)
			if not source is BaseMaterial3D: continue
			if source.resource_name=="Glass" and str(mesh.get_meta("source_node",mesh.name)) in ["Blender_Vaso","Coffee_maker_cup"]:
				mesh.set_surface_override_material(i,Surface.vessel(source,materials))
			else: mesh.set_surface_override_material(i,non_emissive(source,materials))

func outdoor_portal(mesh: MeshInstance3D) -> bool:
	if mesh.has_meta("home_portal_side"): return mesh.get_meta("home_portal_side")=="outside"
	# Garage shutters and entrance leaves retain their outdoor sunlight.
	# Patio faces are separated; its indoor frame/boarding must exclude sun.
	var world_map=c.map if is_instance_valid(c) and is_instance_valid(c.map) else null
	var parent=mesh.get_parent()
	while parent and parent!=world_map:
		if str(parent.get_meta("door_key","")) in ["front","entry","garage_front","garage_rear"]: return true
		parent=parent.get_parent()
	return false

func separate_shell(mesh: MeshInstance3D,materials: Dictionary) -> bool:
	# The imported Home meshes mix outdoor cladding with indoor plaster/floors.
	# Keep the authored surface arrays/materials and collision node; only split
	# receiving layers so sunlight cannot brighten rooms through a closed roof.
	var home=c.map.get_node("Buildings/HouseA")
	var box: AABB=home.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
	var bounds: AABB=home.get_meta("home_bounds")
	var name=str(mesh.get_meta("source_node",mesh.name))
	if not bounds.has_point(box.get_center()) or name.begins_with("Tree") or name.begins_with("Hedges") or name.begins_with("NaturePlants") or name.begins_with("Fence"):
		return true
	if not name.begins_with("Home") or not mesh.mesh is ArrayMesh: return false
	var exterior=[]; var interior=[]
	for s in mesh.mesh.get_surface_count():
		var mat=mesh.get_active_material(s)
		if mat and mat.resource_name in ["WoodPlanks","RooftilesSlate"]: exterior.append(s)
		else: interior.append(s)
	if exterior.is_empty(): return false
	if interior.is_empty(): return true
	var source=mesh.mesh; var inside=ArrayMesh.new(); var outside=ArrayMesh.new()
	for s in source.get_surface_count():
		var target=outside if s in exterior else inside
		target.add_surface_from_arrays(source.surface_get_primitive_type(s),source.surface_get_arrays(s))
		var material=mesh.get_active_material(s)
		if target==outside and material is BaseMaterial3D: material=non_emissive(material,materials)
		target.surface_set_material(target.get_surface_count()-1,material)
		target.surface_set_name(target.get_surface_count()-1,source.surface_get_name(s))
	var skin=MeshInstance3D.new(); skin.name="OutdoorShell"; skin.mesh=outside
	skin.layers=(mesh.layers & ~LAYER)|1; skin.cast_shadow=mesh.cast_shadow
	skin.set_meta("home_exterior",true); skin.set_meta("source_node",name)
	mesh.add_child(skin)
	mesh.material_override=null; mesh.mesh=inside
	for s in inside.get_surface_count(): mesh.set_surface_override_material(s,null)
	return false

func prepare_camera(node: Node3D,key: String):
	if key in ["living","room0","room1","room2","garage"] or key=="entry" and not c.State.FiveDay.active(c.public):
		prepare_surfaces(node,{},{})

func keep_visible(mesh: MeshInstance3D):
	# Close interior views and optical cameras retain full authored geometry.
	mesh.visibility_range_begin=0; mesh.visibility_range_end=0
	mesh.visibility_range_begin_margin=0; mesh.visibility_range_end_margin=0
	mesh.ignore_occlusion_culling=true

func prepare_receiver(mesh: MeshInstance3D,meshes: Dictionary):
	keep_visible(mesh)
	if mesh.mesh is ArrayMesh and not mesh.skin and mesh.mesh.get_blend_shape_count()==0 and (not mesh.has_meta("home_receiver_mesh") or mesh.get_meta("home_receiver_mesh")!=mesh.mesh):
		var source=mesh.mesh
		if not meshes.has(source): meshes[source]=StableMesh.without_lods(source)
		if meshes[source]!=source:
			var overrides=[]
			for s in source.get_surface_count(): overrides.append(mesh.get_surface_override_material(s))
			mesh.mesh=meshes[source]
			for s in overrides.size(): mesh.set_surface_override_material(s,overrides[s])
		# The prepared package keeps this exact resource identity. Re-reading
		# all GPU surface buffers just to discover there are no LODs stalls the
		# menu's renderer, especially while another viewport is drawing.
		mesh.set_meta("home_receiver_mesh",mesh.mesh)
	# This layer excludes the shadowless outdoor sun, including movable fronts.
	preload("res://scripts/render_layers.gd").set_mask(mesh,(mesh.layers & ~1)|LAYER)

func non_emissive(source: BaseMaterial3D,materials: Dictionary) -> BaseMaterial3D:
	if not materials.has(source):
		var material=source.duplicate(); material.emission_enabled=false; material.emission_energy_multiplier=0
		Surface.furnishing(material)
		materials[source]=material
	return materials[source]

func mesh_part(parent: Node3D,name: String,mesh: Mesh,at: Vector3,material: Material) -> MeshInstance3D:
	var part=MeshInstance3D.new(); part.name=name; part.mesh=mesh; part.position=at
	part.material_override=material; part.layers=LAYER; parent.add_child(part)
	return part

func matte(color: Color) -> StandardMaterial3D:
	var material=StandardMaterial3D.new(); material.albedo_color=color; material.roughness=.75
	return material

func illumination(downward: bool,distance: float) -> Light3D:
	# Compatibility admits Omni and Spot lights into separate native pools.
	# Test real downward desk/CFL emitters without removing bulbs or circuits.
	var light: Light3D
	if downward and RenderingServer.get_current_rendering_method()=="gl_compatibility":
		var spot=SpotLight3D.new(); spot.spot_range=distance
		spot.spot_attenuation=1.34; spot.spot_angle=70; spot.spot_angle_attenuation=.28
		spot.rotation.x=-PI/2; light=spot
	else:
		var omni=OmniLight3D.new(); omni.omni_range=distance
		omni.omni_attenuation=1.34 if downward else 1.06
		omni.shadow_opacity=.91
		light=omni
	light.name="Illumination"; light.light_color=Color("ffe8c9"); light.light_energy=0
	light.light_specular=.2; light.light_cull_mask=LAYER|5; light.light_bake_mode=Light3D.BAKE_DISABLED
	light.shadow_bias=.025; light.shadow_normal_bias=.6
	light.light_size=.12; light.distance_fade_enabled=false
	return light

func fixture(holder: Node3D,key: String,title: String,at: Vector3,radius: float,energy: float) -> Dictionary:
	var rig=Node3D.new(); rig.name=key.trim_prefix(PREFIX); rig.position=at; holder.add_child(rig)
	var glass=matte(Color("c9c4b2")); glass.emission=Color("ffe4bc"); glass.emission_enabled=true; glass.emission_energy_multiplier=0
	var sphere=SphereMesh.new(); sphere.radius=radius; sphere.height=radius*2; sphere.radial_segments=16; sphere.rings=8
	var bulb=mesh_part(rig,"Bulb",sphere,Vector3.ZERO,glass)
	bulb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light=illumination(radius<.06,4.0 if radius<.06 else 5.2); rig.add_child(light)
	var row={"rig":rig,"light":light,"bulb":bulb,"glass":glass,"energy":energy,"title":title,"circuit":key,"target":null,"sources":[],"lights":[light],"materials":[glass],"on":null}
	fixtures[key]=row
	return row

func target(parent: Node3D,key: String,title: String,at: Vector3,size: Vector3) -> Area3D:
	var area=Area3D.new(); area.name="Switch"; area.position=at; area.collision_layer=4; area.collision_mask=0; parent.add_child(area)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=size; area.add_child(shape)
	area.set_meta("campaign_target",key); area.set_meta("title",title+" / 灯光开关")
	return area

func ceiling(holder: Node3D,data: Array):
	var key=PREFIX+data[0]; var row=fixture(holder,key,data[1],data[2],.115,.35)
	# Broad return off the plaster, separate from the CFL shadow budget.
	# Place it over the occupied part of each room. The short cone ends
	# before the next storey; the ceiling itself stays in the bulb's light.
	var bounce=SpotLight3D.new(); bounce.name="Return_"+data[0]
	bounce.position=data[2]-Vector3.UP*.26
	bounce.rotation.x=-PI/2
	if data[0]=="living":
		bounce.position=Vector3(2.64,3.14,3.36)
		bounce.rotation.x=-1.08
	elif data[0]=="garage":
		bounce.position=Vector3(-5.14,3.15,1.55)
		bounce.rotation.x=-2.08
	bounce.light_color=Color("ffd7ab"); bounce.light_specular=.03
	bounce.spot_angle=69; bounce.spot_angle_attenuation=1.18
	bounce.spot_range=3.64; bounce.spot_attenuation=.52
	bounce.light_bake_mode=Light3D.BAKE_DISABLED
	bounce.light_cull_mask=LAYER|4; bounce.light_energy=0.; bounce.hide()
	holder.add_child(bounce); row.bounce=bounce
	# A powered but open circuit has a small locator on its wall panels.
	var pilot=matte(Color("475454"))
	pilot.emission_enabled=true; pilot.emission=Color("94e4cd")
	pilot.emission_energy_multiplier=0.
	row.pilot=pilot
	row.rockers=[]; row.latched=null
	var mount=CylinderMesh.new(); mount.top_radius=.17; mount.bottom_radius=.17; mount.height=.04
	mesh_part(row.rig,"CeilingRose",mount,Vector3(0,.19,0),matte(Color("413b31")))
	var socket=CylinderMesh.new(); socket.top_radius=.055; socket.bottom_radius=.055; socket.height=.11
	mesh_part(row.rig,"Socket",socket,Vector3(0,.12,0),matte(Color("d6d0bd")))

func nearest_room(at: Vector3) -> String:
	var best=""; var distance=INF
	for data in ROOMS:
		if absf(data[2].y-at.y)>1.5: continue
		var next=Vector2(data[2].x-at.x,data[2].z-at.z).length_squared()
		if next<distance: distance=next; best=PREFIX+data[0]
	return best

func peer(row: Dictionary,area: Area3D):
	area.set_meta("door_secondary",true)
	var paths=row.target.get_meta("interaction_peers",[])
	paths.append(row.target.get_path_to(area)); row.target.set_meta("interaction_peers",paths)

func bulb_input(mesh: MeshInstance3D) -> Array:
	var key=[mesh.mesh]
	for i in mesh.mesh.get_surface_count():
		var material=mesh.get_active_material(i)
		key.append(material.emission_texture if material is BaseMaterial3D else null)
	return key

func bulb_center(mesh: MeshInstance3D,home: Node3D,cache: Dictionary,record: bool=false) -> Vector3:
	# The imported fixture includes the ceiling rose and socket. Locate the
	# emitting geometry in mesh space so rotated fixtures use the same rule.
	var key=bulb_input(mesh)
	var saved=mesh.get_meta("startup_bulb",{})
	if saved.get("inputs")==key:
		prepared_bulbs+=1
		return home.to_local(mesh.to_global(saved.center))
	if not cache.has(key):
		var bounds=AABB(); var found=false
		for surface in mesh.mesh.get_surface_count():
			var texture=key[surface+1]
			if not texture: continue
			var image=texture.get_image()
			if image==null or (image.is_compressed() and image.decompress()!=OK): continue
			var arrays=mesh.mesh.surface_get_arrays(surface)
			var vertices=arrays[Mesh.ARRAY_VERTEX]; var uvs=arrays[Mesh.ARRAY_TEX_UV]
			if vertices==null or uvs==null or vertices.size()!=uvs.size(): continue
			for i in vertices.size():
				var uv: Vector2=uvs[i]
				var x=clampi(int(uv.x*image.get_width()),0,image.get_width()-1)
				var y=clampi(int(uv.y*image.get_height()),0,image.get_height()-1)
				if image.get_pixel(x,y).r<.5: continue
				bounds=AABB(vertices[i],Vector3.ZERO) if not found else bounds.expand(vertices[i]); found=true
		# Only bake an actual match. A failed read must not turn the
		# fallback centre into a permanent measurement.
		if not found: return home.to_local(mesh.to_global(mesh.get_aabb().get_center()))
		cache[key]=bounds.get_center()
	if record: mesh.set_meta("startup_bulb",{"inputs":key,"center":cache[key]})
	return home.to_local(mesh.to_global(cache[key]))

# Only the authored fixture candidates are static. Resolve each against
# this map; materials, circuits and moving receivers remain instance-local.
func fixture_candidates(visual: Node3D,key: StringName) -> Array:
	if visual.has_meta(key):
		var nodes=[]
		for path in visual.get_meta(key):
			var mesh=visual.get_node_or_null(path)
			if not mesh is MeshInstance3D: return visual.find_children("*","MeshInstance3D",true,false)
			nodes.append(mesh)
		return nodes
	return visual.find_children("*","MeshInstance3D",true,false)

func bind_authored_bulbs(holder: Node3D,home: Node3D,visual: Node3D):
	prepared_bulbs=0
	var groups={}; var centers={}; var casings={}
	for mesh in fixture_candidates(visual,"startup_bulbs"):
		if not mesh.mesh or not str(mesh.get_meta("source_node",mesh.name)).begins_with("Focus_"): continue
		var box: AABB=home.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		if box.position.z< -7.1: continue
		var key=nearest_room(box.get_center())
		if key.is_empty(): continue
		if not groups.has(key): groups[key]=[]
		groups[key].append({"mesh":mesh,"box":box,"center":bulb_center(mesh,home,centers)})
	for key in groups:
		var row=fixtures[key]; var entries=groups[key]; var anchor=row.rig.position
		entries.sort_custom(func(a,b):return a.box.get_center().distance_squared_to(anchor)<b.box.get_center().distance_squared_to(anchor))
		row.rig.position=entries[0].center
		# Retain original CFL geometry and its emission mask, without a second bulb.
		row.bulb.hide(); row.rig.get_node("CeilingRose").hide(); row.rig.get_node("Socket").hide()
		row.materials.clear()
		for i in entries.size():
			var entry=entries[i]; var mesh=entry.mesh; row.sources.append(mesh)
			# The glass coil must not block the light placed inside its own bulb.
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in mesh.mesh.get_surface_count():
				var source=mesh.get_active_material(s)
				if not source is BaseMaterial3D: continue
				var material=source.duplicate(); material.emission=Color("ffe4bc")
				# Keep the shader feature constant; a switch changes uniforms only.
				material.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY; material.emission_enabled=true; material.emission_energy_multiplier=0
				mesh.set_surface_override_material(s,material); row.materials.append(material)
			preload("res://scripts/campaign/opal_housing.gd").fit(holder,LAYER,row,entry,casings)
			if i>0:
				var light: Light3D
				if RenderingServer.get_current_rendering_method()=="gl_compatibility": light=illumination(true,3.3)
				else:
					var omni=row.light.duplicate(); omni.omni_range=3.3; light=omni
				holder.add_child(light); light.position=entry.center
				row.lights.append(light)
		row.glass=row.materials[0]

func bind_wall_switches(holder: Node3D,home: Node3D,visual: Node3D):
	var designs=Wall.parts()
	for mesh in fixture_candidates(visual,"startup_panels"):
		var name=str(mesh.get_meta("source_node",mesh.name))
		if not name.begins_with("Light_switch"): continue
		var box: AABB=home.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		# Authored doorway panels can be nearer the next room across a partition.
		# Bind the v6 panels explicitly instead of guessing from room centres.
		var room=str(PANEL_ROOMS.get(name,""))
		if room.is_empty(): continue
		var key=PREFIX+room
		var row=fixtures[key]
		var area=target(holder,key,row.title,box.get_center(),box.size+Vector3.ONE*.12)
		var outward=Wall.side_of(mesh,home,box)
		var paddle=Wall.fit(holder,name,designs,row.pilot,LAYER,box.get_center(),outward)
		row.rockers.append(paddle)
		mesh.hide()
		area.set_meta("authored_wall_switch",true)
		area.set_meta("authored_switch_source",mesh.get_path())
		if row.target==null: row.target=area
		else: peer(row,area)
		for body in mesh.find_children("*","StaticBody3D",true,false): body.set_meta("campaign_target",key)

func desk(holder: Node3D,home: Node3D,mesh: MeshInstance3D,name: String):
	var box: AABB=home.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
	var center=box.get_center(); var at=Vector3(center.x,box.position.y+box.size.y*.72,center.z)
	var key=PREFIX+name.to_lower(); var row=fixture(holder,key,"台灯",at,.045,.2)
	row.light.light_color=Color("ffca8d")
	if row.light is OmniLight3D: row.light.omni_range=2.7
	else: row.light.spot_range=2.7
	# Desk lamps share the room's original wall panel; the lamp itself is not a switch.
	var room_at=center; room_at.y=3.35 if center.y<3.5 else 6.65
	row.circuit=nearest_room(room_at)
	row.target=fixtures[row.circuit].target
	if name.begins_with("Desk_lamp"):
		mesh.hide() # Keep the source/anchor and collision for the bedside view.
		var tint=Color("56736b") if center.x<0 else Color("b57247")
		preload("res://scripts/campaign/home_tabletop.gd").lamp(row,LAYER,box.size,tint)

func window_light(holder: Node3D,box: AABB,screen: String):
	var home=holder.get_parent(); var center=box.get_center(); var inward=Vector3.ZERO
	if box.size.x<box.size.z: inward=Vector3.LEFT if center.x>0 else Vector3.RIGHT
	else: inward=Vector3.FORWARD if center.z>0 else Vector3.BACK
	var light=SpotLight3D.new(); light.name="WindowDaylight"; holder.add_child(light)
	light.position=center+inward*.22
	light.look_at(home.to_global(center+inward*3+Vector3.DOWN*.75),Vector3.UP)
	light.set_meta("screen",screen)
	light.spot_range=4.3; light.spot_angle=80; light.spot_angle_attenuation=.86; light.spot_attenuation=1.38
	light.light_specular=.1
	light.light_color=Color("cbd8e7"); light.light_cull_mask=LAYER|5
	light.light_bake_mode=Light3D.BAKE_DISABLED; light.light_energy=0
	windows.append(light)

func refresh_cameras():
	for camera in c.game.find_children("*","Camera3D",true,false):
		if camera==c.game.preview_camera: continue
		if not camera.cull_mask & LAYER: camera.cull_mask|=LAYER
	var sun=c.map.get_node("Sun")
	if sun.light_cull_mask & LAYER: sun.light_cull_mask&=~LAYER
	for player in c.game.players.values(): include_player_flashlight(player)

func include_player_flashlight(player):
	if is_instance_valid(player.lamp): player.lamp.light_cull_mask|=LAYER

func camera_added(node: Node):
	if node is Camera3D: include_home.call_deferred(weakref(node),lifecycle_epoch)
	elif node is MeshInstance3D: include_cabinet.call_deferred(weakref(node),lifecycle_epoch)
	elif node is Light3D and is_instance_valid(c.map): Held.register(node,c.map)

func include_cabinet(reference: WeakRef,epoch: int=-1):
	if epoch>=0 and epoch!=lifecycle_epoch: return
	var mesh=reference.get_ref()
	if not is_instance_valid(mesh) or not is_instance_valid(c) or not is_instance_valid(c.map) or c.map.get_instance_id()!=map_id: return
	var cabinets=c.map.get_node_or_null("Cabinets")
	if not cabinets: return
	var rig=mesh.get_parent()
	while rig and rig.get_parent()!=cabinets:
		if rig.has_meta("sheltered_body"):
			Moving.receive(mesh,true,LAYER)
			return
		rig=rig.get_parent()
	if not rig: return
	var key=str(rig.get_meta("cabinet_key",""))
	if key.begins_with("cabinet_housea_") or key in ["wardrobe","bath_storage"]:
		# Story props are added after cabinet assembly. Preserve intentional
		# device LEDs while their cases/contents follow the same receiving layer.
		prepare_receiver(mesh,{})

func include_home(reference: WeakRef,epoch: int=-1):
	if epoch>=0 and epoch!=lifecycle_epoch: return
	if not is_instance_valid(c) or not is_instance_valid(c.map) or c.map.get_instance_id()!=map_id: return
	var camera=reference.get_ref()
	if not is_instance_valid(camera) or camera==c.game.preview_camera: return
	camera.cull_mask|=LAYER
	# A staged home can finish before the local player's camera and torch
	# exist. The deferred camera callback sees the completed player rig.
	var player=c.game.local_player
	if is_instance_valid(player) and camera==player.camera: include_player_flashlight(player)

func tick():
	if warming or not is_instance_valid(c) or not Layout.active(c) or c.map.get_instance_id()!=map_id: return
	dial.observe(c.public)
	var night=dial.night_now(c.public)
	var minute=dial.minute_now()
	var supply=powered(c.public)
	var signature=[minute,night,supply,c.environment.get_instance_id() if c.environment else 0]
	if signature!=environment_signature:
		environment_signature=signature
		# Same-day time changes don't need another city-wide quality pass.
		if c.environment: c.neighborhood_environment.sync_clock(c,minute,night)
	# Release all daylight slots after sunset, including on Compatibility.
	if is_instance_valid(memory):
		var native_ao=c.environment!=null and c.environment.ssao_enabled
		var mode=c.game.graphics_quality+int(native_ao)*3
		if mode!=contact_mode:
			memory.apertures.sync_contacts(c.game.graphics_quality,native_ao)
			contact_mode=mode
		memory.sync(c.public,minute,night,supply,windows,c.game.local_player,c.game.graphics_quality,dial)
	# Clocks, shutter and flashlight above stay live. Only a change to the
	# switches or supply affects the fixed paddles, pilots, bulbs and shadows.
	var circuits=[supply,c.public.get("flags",{}).get("home_lights",{})]
	if circuits==circuit_signature: return
	circuit_signature=circuits.duplicate(true)
	var active=[]
	for key in fixtures:
		if not operable(key): continue
		var closed=switched(c.public,key)
		if closed and supply: active.append(key)
		# A blackout extinguishes the shared locator, not the switch position.
		var panel=fixtures[key]
		if panel.latched!=closed:
			panel.latched=closed
			for paddle in panel.rockers: paddle.rotation.x=-Wall.LATCH if closed else Wall.LATCH
		var pilot=panel.pilot
		var energy=.36 if supply and not closed else 0.
		if not is_equal_approx(pilot.emission_energy_multiplier,energy): pilot.emission_energy_multiplier=energy
	if active!=shadow_signature:
		# Allocate on switch/power changes, never on camera or player movement.
		shadow_order=shadow_order.filter(func(key):return key in active)
		for key in active:
			if key not in shadow_signature: shadow_order.push_front(key)
		shadow_signature=active.duplicate()
		set_shadows(shadow_order.slice(0,3))
	for key in fixtures:
		var row=fixtures[key]; var on=switched(c.public,row.circuit) and supply
		if row.on!=on:
			row.on=on
			present(row,on)

func present(row: Dictionary,on: bool):
	if row.has("bench"):
		row.bench.beam.visible=on
		row.bench.beam.light_energy=.89 if on else 0.
		row.bench.tube.emission_energy_multiplier=2.4 if on else 0.
	for light in row.lights:
		light.visible=on; light.light_energy=row.energy if on else 0.0
	if row.has("bounce"):
		row.bounce.visible=on
		row.bounce.light_energy=.16 if on else 0.
	for material in row.materials: material.emission_energy_multiplier=GLOW if on else 0.0

func set_shadows(circuits: Array):
	var selected=[]
	for key in circuits: selected.append(fixtures[key].light)
	# A single room may contain several authored CFLs. Fill unused slots with
	# those stationary bulbs, keeping the same allocation while anyone moves.
	for key in circuits:
		for light in fixtures[key].lights.slice(1):
			if selected.size()>=3: break
			selected.append(light)
	for key in fixtures:
		var row=fixtures[key]
		for light in row.lights:
			var enabled=light in selected
			if light.shadow_enabled!=enabled: light.shadow_enabled=enabled

func reset():
	# Invalidate suspended work before releasing references. The captured tree
	# stays weak and remains usable for disconnect after chapter leaves it.
	lifecycle_epoch+=1; warmup_generation+=1
	var tree=tree_reference.get_ref() if tree_reference else null
	if is_instance_valid(tree) and tree.node_added.is_connected(camera_added): tree.node_added.disconnect(camera_added)
	tree_reference=null
	if is_instance_valid(receivers): receivers.free()
	receivers=null
	fixtures.clear(); windows.clear(); memory=null; c=null; map_id=0
	dial=Clock.new()
	environment_signature=[]; circuit_signature=[]; shadow_signature=[]; shadow_order=[]
	warming=false; warmed_map_id=0; entry_pending=false; warmup_draws=0; reused_views=0; prepared_bulbs=0
	archive_key=""; reuse_source="cold"; archive_confirmed=false
	archive_through=0; required_views=0

func _warmup_owned(ctx,tree,world_map,instance_id: int,epoch: int,run_id: int) -> bool:
	return lifecycle_epoch==epoch and warmup_generation==run_id and c==ctx and is_instance_valid(ctx) and not ctx.is_queued_for_deletion() and ctx.is_inside_tree() and is_instance_valid(tree) and ctx.get_tree()==tree and is_instance_valid(world_map) and not world_map.is_queued_for_deletion() and world_map.is_inside_tree() and ctx.map==world_map and world_map.get_instance_id()==instance_id and map_id==instance_id

func _warmup_loading(loading) -> bool:
	# Preserve the generation-ticket contract for real loaders and existing callers.
	return loading is Dictionary or (loading is Object and is_instance_valid(loading))

func _warmup_current(ctx,tree,world_map,instance_id: int,epoch: int,run_id: int,loading,ticket: int) -> bool:
	return _warmup_owned(ctx,tree,world_map,instance_id,epoch,run_id) and _warmup_loading(loading) and ticket==loading.generation

func room_profile(loading,view: SubViewport) -> Array:
	if not is_instance_valid(view) or not loading is CanvasLayer or not loading.has_method("background_pipelines"): return []
	if not RenderingServer.render_loop_enabled or not loading.background_pipelines() or loading.Cache.recording or loading.startup_package_path.is_empty(): return []
	var game=loading.game
	var index=loading.resources.get(loading.startup_package_path)
	if not is_instance_valid(index): return []
	return [index.get_instance_id(),game.graphics_quality,game.graphics_detail.duplicate(),
		game.neighborhood_shadows,view.msaa_3d,view.use_occlusion_culling,fixtures.size(),
		view.screen_space_aa,view.use_taa,view.scaling_3d_mode,view.use_debanding]

func disk_key(loading,profile: Array) -> String:
	if profile.is_empty() or not loading.Cache.valid: return ""
	# Slot zero is the live index's ObjectID; never write it to disk.
	return loading.room_archive.signature(loading.Cache.result.get("view_revision",""),profile.slice(1))

func confirm_entry(loading):
	# A preloaded map can be cancelled, superseded, or never entered at all.
	if archive_key.is_empty() or entry_pending or warming or warmed_map_id!=map_id or warmup_draws+reused_views!=8: return
	if not is_instance_valid(c) or not is_instance_valid(c.map) or c.map.get_instance_id()!=map_id: return
	archive_confirmed=loading.room_archive.commit(archive_key,archive_through)
	if "--profile-loading" in OS.get_cmdline_user_args():
		print("ROOM_ARCHIVE committed=",archive_confirmed)

func pipeline_counts() -> Array:
	return [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
		Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)]

func warmup(loading,ticket: int,background_view: SubViewport=null,report: Callable=Callable()) -> bool:
	var ctx=c
	if not is_instance_valid(ctx) or not ctx.is_inside_tree() or not is_instance_valid(ctx.map): return false
	if not _warmup_loading(loading) or ticket!=loading.generation: return false
	if DisplayServer.get_name()=="headless" or fixtures.is_empty() or warmed_map_id==map_id: return true
	if entry_pending and is_instance_valid(background_view): return true
	var tree=ctx.get_tree(); var world_map=ctx.map; var instance_id=map_id
	var epoch=lifecycle_epoch
	warmup_generation+=1
	var run_id=warmup_generation
	if not _warmup_current(ctx,tree,world_map,instance_id,epoch,run_id,loading,ticket): return false
	var home=world_map.get_node("Buildings/HouseA")
	var main_view=background_view if is_instance_valid(background_view) else ctx.game.get_viewport()
	var previous_camera=main_view.get_camera_3d()
	var previous_disable=main_view.disable_3d
	var previous_update_mode=background_view.render_target_update_mode if is_instance_valid(background_view) else SubViewport.UPDATE_DISABLED
	var gl=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	var stage_gl=gl and is_instance_valid(background_view)
	var camera=Camera3D.new(); camera.environment=ctx.environment
	if gl:
		camera.near=.06
		if stage_gl:
			# The chapter has not bound its sky yet. GLES specializes room
			# materials for the sky and for shadowed window and bulb light
			# together, not just for a room bulb in an empty environment.
			var world=world_map.get_node("Atmosphere/WorldEnvironment")
			camera.environment=load("res://scripts/campaign/neighborhood_environment.gd").surface_environment(world.environment)
			# Activation changes imported texture samplers. Warm the room
			# materials with that same filter, without walking the whole city.
			if not load("res://scripts/campaign/startup_scene_cache.gd").recording:
				for group in surface_groups():
					ctx.game.RenderQuality.scene(group[0],ctx.game.graphics_quality,ctx.game.graphics_detail)
			tick()
	var previous_shadow_signature=shadow_signature.duplicate()
	var previous_shadow_order=shadow_order.duplicate()
	main_view.add_child(camera); camera.current=true
	# This invocation only restores shared draw state while it owns its tokens.
	main_view.disable_3d=false
	var circuits=[]
	for data in ROOMS: circuits.append(PREFIX+data[0])
	var samples=[]
	# Light permutations are shared by circuit, not by wall panel. Cover
	# the arrival, tiled, garage and upper-floor materials in both states.
	# Rendering both sides of all 14 switches kept the whole city alive for
	# 88 frames before the player could move.
	# GLES specializes the first switched light against the active map's
	# receivers and full-size shadow atlas. Reserve just that view for the
	# handoff under the curtain. A direct join still runs all eight here.
	var total_draws=0
	for i in [0,2,3,7]:
		var states=[false,true]
		if entry_pending:
			if i!=0: continue
			states=[false]
		elif stage_gl and i==0: states=[true]
		for all_on in states:
			var probes=[]
			if RenderingServer.render_loop_enabled:
				if gl and entry_pending: probes=GL_ENTRY_PROBES
				elif stage_gl and i==0: probes=GL_ROOM_PROBES
				elif stage_gl and i==2 and not all_on: probes=GL_BATH_PROBES
			samples.append({"room":i,"all_on":all_on,"probes":probes})
			total_draws+=1+probes.size()
	var glyphs=Label.new(); glyphs.position=Vector2(32,32); glyphs.size=Vector2(900,120)
	if is_instance_valid(ctx.notice):
		glyphs.add_theme_font_override("font",ctx.notice.get_theme_font("font"))
		glyphs.add_theme_font_size_override("font_size",18)
	for data in ROOMS: glyphs.text+=data[1]+"灯打开关闭"
	glyphs.text+="停电了。"
	if is_instance_valid(background_view): background_view.add_child(glyphs)
	else: ctx.ui.add_child(glyphs)
	if is_instance_valid(background_view): background_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	warming=true
	var complete=true
	var drawn=0
	var profile=room_profile(loading,background_view)
	var key=disk_key(loading,profile)
	reuse_source="cold"; required_views=0
	var sweep=preload("res://scripts/campaign/room_view_cache.gd").Sweep.new()
	if not profile.is_empty():
		if profile==completed_profile:
			reuse_source="process"; required_views=2
		elif not key.is_empty():
			required_views=loading.room_archive.required_views(key)
			if required_views>0: reuse_source="disk"
		sweep.begin(required_views,pipeline_counts(),int(RenderingServer.call("get_pending_mesh_pipelines")))
	archive_key=""; archive_confirmed=false; archive_through=0
	# A cancelled or superseded draw must not certify a later attempt.
	completed_profile=[]
	reused_views=0
	for sample in samples:
		if not _warmup_current(ctx,tree,world_map,instance_id,epoch,run_id,loading,ticket) or not is_instance_valid(camera) or not is_instance_valid(home):
			complete=false; break
		var circuit=circuits[sample.room]
		var eye=home.to_global(WARM_VIEWS[sample.room][0])
		var look=home.to_global(WARM_VIEWS[sample.room][1])
		camera.far=18.; camera.cull_mask=LAYER|1
		if gl: camera.fov=ctx.game.walking_fov
		# Stand within reach on the accessible side of the entry panel.
		# The all-on sweep still covers the far side of the living room.
		if gl and not sample.all_on and circuit==circuits[0]:
			if is_instance_valid(previous_camera):
				camera.far=previous_camera.far
				camera.cull_mask=previous_camera.cull_mask|LAYER
			# A small head turn or a step towards the panel reveals the
			# neighbouring trim. Include those materials in the same draw.
			camera.fov=minf(110.,camera.fov+16.)
			var flange=fixtures[circuit].rockers[0].get_parent()
			look=flange.global_position
			eye=look+flange.global_basis.z*.7+Vector3.UP*.36
		camera.global_position=eye
		camera.look_at(look)
		var active=circuits if sample.all_on else [circuit]
		set_shadows(active.slice(0,3))
		for row in fixtures.values(): present(row,row.circuit in active)
		# Only the final, unmodified projection counts toward the eight views.
		var full=Vector2(camera.fov,camera.far)
		var count=sample.probes.size()
		for step in count+1:
			if is_instance_valid(background_view) and loading.hold_background_read():
				background_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
				await loading.next_work_frame(ticket)
				if not _warmup_current(ctx,tree,world_map,instance_id,epoch,run_id,loading,ticket) or not is_instance_valid(camera) or not is_instance_valid(main_view):
					complete=false; break
			if count:
				var lens=full.min(sample.probes[step]) if step<count else full
				camera.fov=lens.x; camera.far=lens.y
			if RenderingServer.render_loop_enabled:
				if is_instance_valid(background_view): background_view.render_target_update_mode=SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
			else:
				await tree.process_frame
			if not _warmup_current(ctx,tree,world_map,instance_id,epoch,run_id,loading,ticket) or not is_instance_valid(camera) or not is_instance_valid(main_view):
				complete=false; break
			if not RenderingServer.render_loop_enabled: RenderingServer.force_draw(false)
			# force_draw emits callbacks which may also reset this lifecycle.
			if not _warmup_current(ctx,tree,world_map,instance_id,epoch,run_id,loading,ticket):
				complete=false; break
			if step==count: warmup_draws+=1
			drawn+=1
			if report.is_valid():
				report.call(drawn,total_draws)
				if not _warmup_current(ctx,tree,world_map,instance_id,epoch,run_id,loading,ticket) or not is_instance_valid(camera) or not is_instance_valid(main_view):
					complete=false; break
		if not complete: break
		if not profile.is_empty():
			if profile!=room_profile(loading,background_view):
				profile=[] # Changed settings cannot certify either combination.
			elif sweep.observe(drawn,pipeline_counts(),int(RenderingServer.call("get_pending_mesh_pipelines"))):
				reused_views=total_draws-drawn
				break
	var restore_camera=is_instance_valid(camera) and is_instance_valid(main_view) and main_view.get_camera_3d()==camera
	# Even stale work owns these two local temporary nodes, never new caches.
	if is_instance_valid(glyphs): glyphs.free()
	if is_instance_valid(camera): camera.free()
	if not _warmup_owned(ctx,tree,world_map,instance_id,epoch,run_id): return false
	var ticket_current=_warmup_loading(loading) and ticket==loading.generation
	# cancel() resumes its main viewport and may retain an already handed-off
	# live map. Restore this run's lights even then, never a newer epoch/run.
	var loader_idle=loading is Object and is_instance_valid(loading) and not loading.busy and not loading.preloading and not loading.background_paused
	if restore_camera and is_instance_valid(previous_camera): previous_camera.make_current()
	if is_instance_valid(main_view):
		if ticket_current: main_view.disable_3d=previous_disable
		elif loader_idle and main_view==ctx.game.get_viewport():
			# The old loading panel's paused value can be true; cancellation has
			# already resumed to the loader's captured pre-pause value instead.
			main_view.disable_3d=loading.previous_disable_3d
	if is_instance_valid(background_view) and not background_view.is_queued_for_deletion() and (ticket_current or loader_idle):
		background_view.render_target_update_mode=previous_update_mode
	warming=false
	shadow_signature=previous_shadow_signature; shadow_order=previous_shadow_order
	set_shadows(shadow_order.slice(0,3))
	for row in fixtures.values(): row.on=null
	circuit_signature=[]
	tick()
	if complete and _warmup_current(ctx,tree,world_map,instance_id,epoch,run_id,loading,ticket):
		entry_pending=stage_gl
		if not entry_pending: warmed_map_id=instance_id
		if not profile.is_empty() and drawn+reused_views==8 and profile==room_profile(loading,background_view):
			completed_profile=profile
			# A partial sweep can extend the stored prefix, never shorten it.
			if drawn==8 or (reuse_source=="disk" and sweep.through>required_views):
				archive_key=key; archive_through=sweep.through
		if "--profile-loading" in OS.get_cmdline_user_args():
			print("ROOM_VIEWS drawn=",drawn," reused=",reused_views," deferred=",entry_pending," candidate=",reuse_source," required=",required_views," through=",archive_through)
	return complete and ticket_current

func operable(key: String) -> bool:
	return fixtures.has(key) and fixtures[key].circuit==key and is_instance_valid(fixtures[key].target) and fixtures[key].target.get_meta("authored_wall_switch",false)

func hint(key: String) -> String:
	if not operable(key): return ""
	return "[ E ] "+("关闭" if switched(c.public,key) else "打开")+fixtures[key].title+"灯"

# Empty means the switch moved. An outage must not queue a change for later.
func toggle(model,key: String) -> String:
	if not operable(key) or model.data.stage not in ["home"]: return "现在无法操作这盏灯。"
	if not powered(model.data): return "停电了。"
	if not model.data.flags.has("home_lights"): model.data.flags.home_lights={}
	model.data.flags.home_lights[key]=not switched(model.data,key)
	return ""

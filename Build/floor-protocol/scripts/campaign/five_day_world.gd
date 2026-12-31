extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
class UndergroundOcclusionGroup extends Node3D:
	var original_ranges=[]
	var station: Node3D
	var sky: DirectionalLight3D
	var enclosed=false

	func _process(_delta):
		var eye=get_viewport().get_camera_3d()
		var inside=false
		if is_instance_valid(eye) and not eye.get_cull_mask_value(3):
			var at=station.to_local(eye.global_position)
			# Sealed halls, both platform tracks and the departure bore. Keep
			# daylight on the street stair, open wells and all upper floors.
			inside=at.y < -3.8 and at.z < -66 and at.z > -84 and at.x > -33 and at.x < 270
		if inside==enclosed: return
		enclosed=inside
		# Layer 3 is the exterior/third-person view (also every home CCTV).
		# Do not switch off the Sun for remote footage filmed on the surface.
		preload("res://scripts/render_layers.gd").set_mask(sky,4 if enclosed else 1)

	func _exit_tree():
		if enclosed and is_instance_valid(sky) and sky.layers==4:
			preload("res://scripts/render_layers.gd").set_mask(sky,1)
		for row in original_ranges:
			var source=row[0].get_ref()
			if is_instance_valid(source): source.visibility_range_end=row[1]; source.visibility_range_end_margin=row[2]

	# Share the ancestor walk between siblings, but scope the result to
	# this build: the next visit can have different doors and train parts.
	func moving_branch(node: Node,blocked: Dictionary) -> bool:
		if blocked.has(node): return blocked[node]
		var tag=str(node.name).to_lower()
		var moving=node.get_script()!=null or node.get_meta("hinge",false) or node is CharacterBody3D or node is RigidBody3D \
			or "door" in tag or "gate" in tag or "shutter" in tag or "hatch" in tag or "cover" in tag or "train" in tag or "subway" in tag
		if not moving: moving=moving_branch(node.get_parent(),blocked)
		blocked[node]=moving
		return moving

	func build(map: Node3D,excluded: Array):
		station=map
		sky=map.get_node_or_null("Sun") as DirectionalLight3D
		set_process(sky!=null and sky.layers==1 and map.has_node("Underground/MetroEnclosure"))
		var source=map.get_node_or_null("Underground")
		if source==null: return
		var groups={}; var inverse=global_transform.affine_inverse()
		var blocked={}
		for node in excluded: blocked[node]=true
		blocked[map]=false
		var platform=source.get_node_or_null("B10")
		for mesh in source.find_children("*","MeshInstance3D",true,false):
			if not mesh.mesh or mesh.skin or not mesh.is_visible_in_tree() or (mesh.layers&1)==0: continue
			if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			if mesh.transparency!=0 or mesh.visibility_range_begin!=0:
				continue
			var pose: Transform3D=inverse*mesh.global_transform
			# The imported B10 shell uses reflected coordinates. Only the fixed
			# double-sided station tiles are safe; St_02 opens a real passage,
			# and the shadow-only copies include the train before it moves.
			var determinant=pose.basis.determinant()
			var mirror=determinant<0.
			if is_zero_approx(determinant): continue
			if mirror and (mesh.get_parent()!=platform or str(mesh.name) not in ["St","St_01","St_03","Stairs_01"]): continue
			var bounds: AABB=pose*mesh.mesh.get_aabb()
			if bounds.size.length()<3 or moving_branch(mesh,blocked): continue
			var cell=(bounds.get_center()/Vector3(16,4,16)).floor()
			var triangles=PackedVector3Array()
			var threshold: float=.00000001 if mirror else 1.
			for surface in mesh.mesh.get_surface_count():
				var mat=mesh.get_active_material(surface)
				# These two double-sided, fully opaque finishes only shade the
				# source triangles. Keep their roof and walls as occluders; do
				# not opt other shaders (glass, cutouts or motion) into the bake.
				if mat is ShaderMaterial:
					if mat.shader not in [preload("res://shaders/station_enamel.gdshader"),preload("res://shaders/yellow_line.gdshader")]: continue
				else:
					if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.no_depth_test or mat.cull_mode==BaseMaterial3D.CULL_FRONT: continue
					if mirror and mat.cull_mode!=BaseMaterial3D.CULL_DISABLED: continue
					if mat.grow or mat.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED or mat.proximity_fade_enabled or mat.distance_fade_mode!=BaseMaterial3D.DISTANCE_FADE_DISABLED: continue
				# Transform each vertex once, keep winding and rejection thresholds
				# identical, and append to the cell once per mesh, not per triangle.
				var arrays=mesh.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array=pose*arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
				if indices.is_empty(): indices=PackedInt32Array(range(vertices.size()))
				for index in range(0,indices.size()-2,3):
					var a=vertices[indices[index]]; var b=vertices[indices[index+1]]; var d=vertices[indices[index+2]]
					if (b-a).cross(d-a).length_squared()<threshold: continue
					triangles.append(a)
					triangles.append(d if mirror else b)
					triangles.append(b if mirror else d)
			if not triangles.is_empty():
				if groups.has(cell): groups[cell].append_array(triangles)
				else: groups[cell]=triangles
				# Real opaque enclosure geometry must remain available wherever its
				# exact triangles can occlude. Never leave a distance-hidden wall's
				# invisible occluder active. Restore the source policy when removed.
				original_ranges.append([weakref(mesh),mesh.visibility_range_end,mesh.visibility_range_end_margin])
				mesh.visibility_range_end=0; mesh.visibility_range_end_margin=0
		for vertices in groups.values():
			var resource=ArrayOccluder3D.new(); resource.set_arrays(vertices,PackedInt32Array(range(vertices.size())))
			var instance=OccluderInstance3D.new(); instance.occluder=resource; add_child(instance)

const Carton=preload("res://scripts/campaign/post_carton.gd")
const Grip=preload("res://scripts/campaign/parcel_hold.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Physical adapter. Host validates target reach, active peers, live input and
## scene outcomes. Rules is the only owner of narrative transitions.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const DoorTalk=preload("res://scripts/campaign/door_conversation.gd")
const Hunt=preload("res://scripts/campaign/door_hunt.gd")
const Actor=preload("res://scripts/campaign/five_day_actor.gd")
const VisitingClothes=preload("res://scripts/campaign/visiting_clothes.gd")
const Assets=preload("res://scripts/campaign/five_day_assets.gd")
const BINDINGS={"router":"five_router","visitor":"visitor","home_door":"home_door","phone":"phone","parcel_desk":"parcel_desk","aunt_junction":"five_aunt","aunt_threshold":"door_302","parcel_shelf":"five_parcel_shelf","side_window":"five_side_window","phone_shop":"phone","phone_map":"phone","shop":"shop","shop_window":"five_shop_window","shop_register":"five_shop_register","pantry":"pantry","kitchen_charge":"five_kitchen_charge","bed":"bed","camera_entry":"camera_entry","camera_backyard":"camera_backyard"}
var c
var phone_intro=preload("res://scripts/campaign/five_day_phone_intro.gd").new()
var root: Node3D
var map_id=0
var physical_sources={}
var actors={}
const Fare=preload("res://scripts/campaign/river_fare.gd")
const RainWalk=preload("res://scripts/campaign/rain_walk.gd")
var rain: RainWalk
var chase_lanes={}
var inputs={}
var local_hold=""
var hold_event=""
var pulse=0.0
var hold_attempt={}
var hold_attempt_nonce=""
var hold_attempt_serial=0
var hold_feedback_sent={}
var last_hold_ticket=""
var last_event=""
var last_message=""
var parcel: Node3D
var counter_box: CollisionShape3D
var dispatch=preload("res://scripts/campaign/counter_handover.gd").new()
var counter_pickup=preload("res://scripts/campaign/counter_pickup.gd").new()
var moving_parcel: Area3D
var actor_accumulator=0.0
var window=preload("res://scripts/campaign/five_day_window.gd").new()
var phone=preload("res://scripts/campaign/five_day_phone.gd").new()
var visitors=preload("res://scripts/campaign/five_day_visitors.gd").new()
var delivery=preload("res://scripts/campaign/five_day_delivery.gd").new()
var clinks=preload("res://scripts/campaign/bottle_cast.gd").new()
var carbon=preload("res://scripts/campaign/carbon_story.gd").new()
var laundry=preload("res://scripts/campaign/five_day_laundry.gd").new()
var air=preload("res://scripts/campaign/borrowed_air.gd").new()
var fuel=preload("res://scripts/campaign/five_day_fuel.gd").new()
var alley=preload("res://scripts/campaign/five_day_alley.gd").new()
var seventh=preload("res://scripts/campaign/seventh_hall.gd").new()
var hospital=preload("res://scripts/campaign/five_day_hospital.gd").new()
var clinic=preload("res://scripts/campaign/five_day_clinic.gd").new()
var pizza=preload("res://scripts/campaign/five_day_pizza.gd").new()
var camp=preload("res://scripts/campaign/five_day_camp.gd").new()
var reinforcement=preload("res://scripts/campaign/five_day_reinforcement.gd").new()
var night=preload("res://scripts/campaign/five_day_night.gd").new()
var group_visit=preload("res://scripts/campaign/five_day_group.gd").new()
var preparation=preload("res://scripts/campaign/five_day_preparation.gd").new()
var lure=preload("res://scripts/campaign/five_day_lure.gd").new()
var intrusion=preload("res://scripts/campaign/five_day_intrusion.gd").new()
var tv=preload("res://scripts/campaign/five_day_tv.gd").new()
var siege=preload("res://scripts/campaign/five_day_siege.gd").new()
var underground=preload("res://scripts/campaign/five_day_underground.gd").new()
var refuge=preload("res://scripts/campaign/five_day_refuge_pressure.gd").new()
var refuge_radio=preload("res://scripts/campaign/five_day_refuge_radio.gd").new()
var false_platform=preload("res://scripts/campaign/five_day_false_platform.gd").new()
var hatch_struggle=preload("res://scripts/campaign/five_day_hatch_struggle.gd").new()
var medical_care=preload("res://scripts/campaign/five_day_medical_care.gd").new()
var evacuation=preload("res://scripts/campaign/five_day_evacuation.gd").new()
# Per-body stride samplers, never part of the saved/public world.
var foot_clocks={}
var media=preload("res://scripts/campaign/five_day_media.gd").new()
var wound_visuals=preload("res://scripts/campaign/five_day_wound_visuals.gd").new()
var interaction=preload("res://scripts/campaign/five_day_interaction.gd").new()
var skill_checks=preload("res://scripts/campaign/five_day_skill_input.gd").new()
var invitation=preload("res://scripts/campaign/five_day_invitation.gd").new()
var repair_tool=preload("res://scripts/campaign/five_day_repair_tool.gd").new()
var exchange=preload("res://scripts/campaign/exchange_line.gd").new()
var community_call=preload("res://scripts/campaign/five_day_community_call.gd").new()

# Aim, task focus and the notebook all translate the same authored names.
# Fold immutable tables once, in their original first-match order. Event
# overrides and moving targets still use the live public view below.
var fixed_stations=station_bindings()

func station_bindings() -> Dictionary:
	var keys={}
	for bindings in [underground.repair.BINDINGS,underground.BINDINGS,{"living_window":"five_siege_window"},
			BINDINGS,laundry.BINDINGS,fuel.BINDINGS,alley.BINDINGS,hospital.BINDINGS,clinic.BINDINGS,
			pizza.BINDINGS,camp.BINDINGS,reinforcement.BINDINGS,night.BINDINGS,preparation.BINDINGS]:
		keys.merge(bindings)
	keys.make_read_only()
	return keys

func enabled() -> bool: return c!=null and Rules.active(c.public)

var prepared_structure=false
func prepared_for(scene: Node3D) -> bool:
	return prepared_structure and is_instance_valid(scene) and map_id==scene.get_instance_id() and is_instance_valid(root)

func begin_structure(chapter):
	c=chapter; reset(); map_id=c.map.get_instance_id()
	root=Node3D.new(); root.name="FiveDayStory"; c.map.add_child(root)
	rain=RainWalk.new()
	rain.install(self)

func structure_steps() -> Array:
	return [interaction.setup.bind(self),skill_checks.setup.bind(self),prepare_anchors,
		laundry.setup.bind(self),fuel.setup.bind(self),alley.setup.bind(self),hospital.setup.bind(self),
		clinic.setup.bind(self),pizza.setup.bind(self),camp.setup.bind(self),reinforcement.setup.bind(self),
		night.setup.bind(self),group_visit.setup.bind(self),preparation.setup.bind(self),intrusion.setup.bind(self),
		lure.setup.bind(self),tv.setup.bind(self),siege.setup.bind(self),underground.setup.bind(self),
		refuge.setup.bind(self),refuge_radio.setup.bind(self),false_platform.setup.bind(self),
		hatch_struggle.setup.bind(self),medical_care.setup.bind(self),evacuation.setup.bind(self),
		media.setup.bind(self),wound_visuals.setup.bind(self),seventh.setup.bind(self),prepare_resident_policy]
func finishing_steps() -> Array:
	return [invitation.setup.bind(self),exchange.setup.bind(self),community_call.setup.bind(self),prepare_window,visitors.setup.bind(self),delivery.setup.bind(self),carbon.setup.bind(self)]

func prepare_anchors():
	# Keep the map pin, but only the rotary set can be used at the hall table.
	if c.targets.has("phone"): c.targets.phone.collision_layer=0
	setup_router()
	anchor("five_aunt","回家路口",Space.point(c,"A01",Vector3(-42.0,1.45,-21.0)),Space.point(c,"A01",Vector3(-40.8,.19,-21.0)))
	# Stand beside the original storage corner; the former approach was inside
	# A02's native Trash_can_01_002 collider and projected away on navigation.
	# Use the free corner opposite the charging pad, clear of the bowl.
	anchor("five_parcel_shelf","餐桌",Space.point(c,"A02",Vector3(-8.15,1.51,-23.77)),Space.point(c,"A02",Vector3(-8.15,.57,-22.91)))
	anchor("five_side_window","侧窗",Space.point(c,"A02",Vector3(-5.28,1.9,-25.0)),Space.point(c,"A02",Vector3(-6.25,.57,-25.0)))
	anchor("five_shop_window","便利店玻璃外的顾客",Space.point(c,"B05",Vector3(6.36,1.96,-74.08)),Space.point(c,"B05",Vector3(6.36,.66,-75.92)))
	anchor("five_shop_register","便利店收银记录",Space.point(c,"B05",preload("res://scripts/campaign/till_ribbon.gd").EYE),Space.point(c,"B05",Vector3(5.92,.66,-77.47)))

func prepare_resident_policy():
	# All source actors remain ordinary neighbours; the day's visitors are owned
	# by this adapter so one aunt cannot appear simultaneously at two places.
	for node in c.map.get_children():
		if node.has_meta("resident_index"):
			node.set_meta("five_day_ordinary",true)
			if int(node.get_meta("resident_index")) in [0,2]: node.hide()
			var conversation=node.get_node_or_null("Conversation")
			if conversation: conversation.collision_layer=0

func prepare_window():
	window.setup(c,root)
	var side=window.frame_bounds.get_center()+Vector3(0,0,.38)
	c.targets.five_side_window.position=side+Vector3(-.18,0,0)
	c.targets.five_side_window.set_meta("approach",Vector3(side.x-1,.57,side.z))

func initialize_structure():
	intrusion.bind_leaves()
	if c.game.authority:
		if not c.model.data.five_day.has("world"): c.model.data.five_day.world={"actors":{},"cargo":{},"serial":0}
		for row in c.model.data.five_day.world.get("actors",{}).values(): row.erase("tell")
		initialize_event()
		group_visit.resume_arrival()
		c.public=c.model.public_view()

func setup(chapter):
	c=chapter
	if not enabled() or not is_instance_valid(c.map) or c.map_kind!="home": return
	if map_id==c.map.get_instance_id() and is_instance_valid(root):
		if prepared_structure:
			prepared_structure=false; initialize_structure(); update_visuals(0)
		prepare_underground_occlusion()
		return
	begin_structure(chapter)
	for step in structure_steps(): step.call()
	initialize_structure()
	for step in finishing_steps(): step.call()
	update_visuals(0)
	prepare_underground_occlusion()

func prepare_underground_occlusion():
	# This runs after static_scene_prepared and the real event adapters, so
	# source cuts/portals have their final geometry. No static bake is changed.
	if not is_instance_valid(root) or root.has_node("OriginalUndergroundOcclusion"): return
	if RenderingServer.get_current_rendering_method() not in ["forward_plus","gl_compatibility"] or not root.get_viewport().use_occlusion_culling: return
	var excluded=[]
	for row in false_platform.train+evacuation.train_parts+evacuation.door_records:
		var node=row.get("node",row.get("source"))
		if is_instance_valid(node): excluded.append(node)
	for node in [false_platform.portal_original.get("node"),evacuation.train_source]:
		if is_instance_valid(node): excluded.append(node)
	var group=UndergroundOcclusionGroup.new(); group.name="OriginalUndergroundOcclusion"; root.add_child(group)
	group.build(c.map,excluded)

func prepare(chapter,loading,ticket: int) -> bool:
	c=chapter
	if not enabled() or not is_instance_valid(c.map) or c.map_kind!="home": return false
	begin_structure(chapter)
	var instance_id=map_id
	var steps=structure_steps()+finishing_steps()
	var slice=0
	for i in steps.size():
		var owner=steps[i].get_object()
		var setup_step=steps[i].get_method()==&"setup"
		var jobs=[steps[i]]
		if setup_step and (owner==false_platform or owner==evacuation):
			jobs=owner.setup_steps(self)
		for job in jobs:
			# Spend one budget across small tasks rather than an entire
			# presentation frame per task. Heavy groups yield between actors.
			if slice==0 or Time.get_ticks_usec()-slice>=loading.FRAME_BUDGET_US:
				await loading.next_work_frame(ticket)
				if ticket!=loading.generation or not is_instance_valid(c.map) or c.map.get_instance_id()!=instance_id: return false
				slice=Time.get_ticks_usec()
				loading.caption.text="槐荫里 · 住处与街坊"
			var trace=preload("res://scripts/campaign/loading_trace.gd").new("startup_entities")
			if setup_step and owner==underground:
				if not await underground.setup_async(self,loading,ticket): return false
				slice=0
			elif setup_step and owner==fuel:
				if not await fuel.setup_async(self,loading,ticket): return false
				slice=0
			else: job.call()
			if trace.enabled: trace.mark(str(i+1) if jobs.size()==1 else "%d:%s"%[i+1,job.get_method()])
			if ticket!=loading.generation: return false
		loading.progress.value=maxf(loading.progress.value,90.+2.*(i+1)/steps.size())
	prepared_structure=true
	return ticket==loading.generation

func reset():
	clear_hold_attempt(); hold_feedback_sent={}; last_hold_ticket=""
	physical_sources.clear()
	foot_clocks.clear()
	chase_lanes.clear()
	prepared_structure=false
	clinks.restore()
	carbon.restore()
	delivery.restore()
	invitation.restore()
	repair_tool.restore()
	exchange.restore()
	community_call.restore()
	interaction.reset()
	skill_checks.reset()
	media.restore()
	wound_visuals.restore()
	evacuation.restore()
	hatch_struggle.restore()
	medical_care.restore()
	air.reset()
	laundry.restore()
	fuel.restore()
	alley.restore()
	seventh.restore()
	hospital.restore()
	clinic.restore()
	pizza.restore()
	camp.restore()
	reinforcement.restore()
	night.restore()
	group_visit.restore()
	preparation.reserve.packing.clear()
	if c!=null and c.has_meta("physical_pickup"): c.remove_meta("physical_pickup")
	preparation.restore()
	intrusion.restore()
	lure.restore()
	tv.restore()
	siege.restore()
	underground.restore()
	refuge.restore()
	refuge_radio.restore()
	false_platform.restore()
	window.restore()
	if is_instance_valid(root):
		for key in c.targets.keys():
			if not is_instance_valid(c.targets[key]) or root.is_ancestor_of(c.targets[key]): c.targets.erase(key)
		root.queue_free()
	remove_counter_box()
	dispatch.reset()
	rain=null
	counter_pickup.sent_until=0
	root=null; actors={}; inputs={}; map_id=0; local_hold=""; hold_event=""; last_event=""; parcel=null; moving_parcel=null

func anchor(key: String,title: String,at: Vector3,approach: Vector3,asset: String=""):
	var area=Area3D.new(); area.name=key; area.position=at; area.collision_layer=4; area.collision_mask=0
	area.set_meta("campaign_target",key); area.set_meta("title",title); area.set_meta("approach",approach)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.45,.42,.22); area.add_child(shape)
	root.add_child(area); c.targets[key]=area
	if not asset.is_empty():
		var visual=Assets.instantiate(asset); root.add_child(visual); visual.position=at

# Keep authored sites for route landings, prop placement, audio and records.
# A shared object has exactly one ray target, including its moving leaves.
func bind_leaf(site: String,leaf: String):
	var marker=c.targets[site]
	marker.set_meta("door_proxy",leaf)
	marker.collision_layer=0

func action_key(station: String) -> String:
	var key=physical_key(station)
	var marker=c.targets.get(key)
	return str(marker.get_meta("door_proxy",key)) if is_instance_valid(marker) else key

func action_target(station: String) -> Node3D:
	return c.targets.get(action_key(station))

func station_target(station: String) -> Node3D:
	return c.targets.get(physical_key(station))

func setup_router():
	var rig=c.wardrobe.cabinets.rig("cabinet_housea_side")
	if not is_instance_valid(rig): return
	preload("res://scripts/campaign/cabinet_policy.gd").apply(rig)
	var at=rig.to_global(Vector3(0,.65,-rig.size.z*.6))-c.ORIGIN
	anchor("five_router","弱电柜内 · 网络线路",at,rig.exit_position()-c.ORIGIN)
	c.targets.five_router.set_meta("cabinet_proxy",rig.key)
	c.targets.five_router.get_child(0).shape.size=Vector3(.26,.14,.14)
	repair_tool.setup(self,at+Vector3(.12,-.13,.10))

func conversation(key: String) -> bool:
	if not enabled(): return false
	if key=="parcel_desk" and counter_pickup.settled(c): return false
	var tasks=tasks_for(key)
	# These are one-time invitations. Their old interaction volumes can
	# still be in the aiming ray when the visitor has turned hostile.
	if key in ["five_aunt","door_302","five_group_visitor","shop","diner_service"] and tasks.is_empty(): return false
	if not tasks.is_empty() and tasks.all(func(task): return interaction.automatic(str(c.public.five_day.event),task) or interaction.door_action(str(c.public.five_day.event),task)): return key=="visitor"
	# A shared counter can first host dialogue, then a real latch or repair.
	# Its physical work must keep E instead of reopening an empty choice menu.
	if not tasks.is_empty() and not tasks.any(func(task): return task.mode=="interact" and not interaction.automatic(str(c.public.five_day.event),task)): return false
	return key in ["visitor","five_aunt","door_302","parcel_desk","shop","five_laundry_counter","five_clinic_nurse","five_hospital_visitor","five_group_visitor","five_evac_receiver","diner_service"]

func dialogue_options(key: String):
	if delivery.panel(key): return
	for task in Rules.tasks(c.public):
		if task.mode!="interact": continue
		if task.station in phone.STATIONS: continue
		if interaction.automatic(str(c.public.five_day.event),task) or interaction.door_action(str(c.public.five_day.event),task): continue
		if action_key(task.station)==key or key=="visitor" and task.station=="home_door":
			var id=c.public.five_day.event+"/"+task.id
			c.option(DoorTalk.WORDS.get(id,task.title),"five_act",id,task.station)
			if DoorTalk.OTHER.has(id):
				var other=DoorTalk.OTHER[id]
				c.option(DoorTalk.WORDS[other],"five_act",other,task.station)
	if key=="visitor":
		for topic in DoorTalk.available(c.public.five_day):
			c.option(DoorTalk.WORDS[topic],DoorTalk.FOLLOW_UP,topic,key)

func route_waypoints(key: String,start: Vector3) -> Array:
	var stops=fuel.route_waypoints(key,start)
	stops.append_array(clinic.route_waypoints(key,start))
	stops.append_array(preparation.boarding.route_waypoints(key,start))
	stops.append_array(evacuation.route_waypoints(key,start))
	return stops

func navigation_goal(key: String,start: Vector3,destination: Vector3) -> Vector3:
	return preparation.boarding.navigation_goal(key,start,destination)

func physical_key(station: String) -> String:
	if station=="repairer": return repair_tool.WORKER
	if station=="delivered_parcel": return "five_delivered_parcel"
	var f=c.public.five_day
	match f.event:
		"D3-06":
			if station in night.LEAVES: return night.LEAVES[station]
		"D3-04":
			if station=="compound_gate" and f.done.has("close"): return "five_camp_latch"
		"D5-05":
			if false_platform.BINDINGS.has(station): return false_platform.BINDINGS[station]
			if refuge_radio.BINDINGS.has(station): return refuge_radio.BINDINGS[station]
		"D5-06":
			if hatch_struggle.BINDINGS.has(station): return hatch_struggle.BINDINGS[station]
		"D5-07":
			if medical_care.BINDINGS.has(station): return medical_care.BINDINGS[station]
		"E-01","E-02":
			if station in ["radio","portable_radio"]: return "pipe"
			if evacuation.BINDINGS.has(station): return evacuation.BINDINGS[station]
	return fixed_stations.get(station,station)

func approach(station: String) -> Vector3:
	# Route to the stationary landing, never to the centre of a moving leaf.
	if c.public.five_day.event=="D3-06" and station in night.LEAVES:
		var frame=c.targets[reinforcement.BINDINGS[station]]
		return frame.get_parent().to_global(frame.get_meta("approach"))
	if station in ["home_door","visitor"]: return c.Layout.home_point(c,"EntryInside")
	var target=station_target(station)
	return target.get_parent().to_global(target.get_meta("approach",target.position)) if is_instance_valid(target) else c.ORIGIN

func tasks_for(key: String) -> Array:
	var list=[]
	# Empty aim is not a wildcard here: every physical task has a station.
	if key.is_empty() or not enabled(): return list
	if (c.public.five_day.event in preparation.sleep.NIGHTS or c.public.five_day.event=="D4-03") and key in preparation.sleep.BEDS: key="bed"
	for task in Rules.available_rows(c.public):
		if task.station in phone.STATIONS: continue
		if task.id=="coat" and c.public.five_day.event=="D2-02":
			if not is_instance_valid(c.game.local_player) or air.drawing_id()!=0 or laundry.Rhythm.claimed(c.public,c.game.local_player.peer_id): continue
		if c.public.five_day.event=="D5-04" and task.id=="bar":
			var brace=c.public.five_day.world.get("hatch_brace",{})
			if brace.get("mode","")!="carried" or int(brace.holder)!=c.game.local_player.peer_id: continue
		if action_key(task.station)==key: list.append(Rules.resolve_task(c.public,task))
	return list

func narrative_station(key: String) -> bool:
	return key.begins_with("five_") or key in ["phone","visitor","parcel_desk","door_302","shop"] or key in laundry.BINDINGS.values()

func owns(key: String) -> bool:
	if key=="home_door" and not Rules.repair_passage(c.public).is_empty(): return true
	if tv.available(key): return true
	if key=="garden_door_left" and preparation.Plan.seated(c.public.five_day,key): return true
	if enabled() and reinforcement.rear_photo_offered(c.public,key): return true
	# The receiver stays usable between programmes even when the only
	# pending objective is the hatch. Its reader, not a task, owns E and left click.
	if key=="bath" and enabled() and c.public.five_day.event=="D5-07": return true
	if key=="pipe" and enabled() and (c.public.five_day.event in ["D5-05","E-01"] or refuge_radio.ringing(c.public)): return true
	if enabled() and (key=="spider_dock" or preparation.robot.at_shutter(key)): return true
	if key=="home_door" and c.public.five_day.event=="D4-01" and not c.public.five_day.done.has("open"): return true
	return (key=="pantry" and c.public.five_day.world.get("preparation",{}).get("backup_connected",false)) or not preparation.surveillance.hint(key).is_empty() or not tasks_for(key).is_empty() or narrative_station(key)

func panel(key: String) -> bool:
	if enabled() and key==carbon.MODAL: carbon.panel(); return true
	if enabled() and delivery.panel(key): return true
	if enabled() and evacuation.panel(key): return true
	if enabled() and medical_care.panel(key): return true
	if enabled() and false_platform.panel(key): return true
	if enabled() and refuge_radio.panel(key): return true
	if enabled() and underground.aid.panel(key): return true
	if enabled() and underground.panel(key): return true
	if enabled() and tv.panel(key): return true
	if enabled() and intrusion.panel(key): return true
	if enabled() and key=="five_lower_stock": preparation.reserve.panel(); return true
	if enabled() and group_visit.panel(key): return true
	if not enabled() or not narrative_station(key): return false
	if key=="visitor":
		c.build_peephole()
		dialogue_options(key)
	return true

func hint(key: String) -> String:
	if c.targets.has(key) and c.targets[key].has_meta("door_proxy"): return ""
	if key.begins_with("five_seventh_"): return seventh.hint(key)
	if key in preparation.sleep.BEDS:
		if Rules.hall_night(c.public.five_day): return seventh.bed_hint()
		var bedtime=c.furniture.bed_hint(key)
		if not bedtime.is_empty(): return bedtime
	if key==camp.second_handle.KEY: return "[ E ] 取下护腕和纸牌" if camp.second_handle.available(c.public) else ""
	if key==alley.PAD: return alley.pad_hint()
	if key=="parcel_desk" and counter_pickup.settled(c):
		return "[ E ] 抱起包裹" if counter_pickup.can_draw(self) else ""
	if key in exchange.Desk.SETS: return exchange.hint(key)
	if key==Fare.KEY: return "[ E ] 抽出返程票"
	if key=="five_warm_print": return "[ 左键 ] 查看掌印余温"
	if is_instance_valid(evacuation.transfer):
		var tip=evacuation.transfer.hint(key)
		if not tip.is_empty() or key=="five_evac_phone" or (key in evacuation.transfer.KEYS and evacuation.transfer.on_site()): return tip
	if key=="pipe" and c.public.five_day.event=="D5-07" and refuge_radio.ringing(c.public):
		return "[ E ] 接夏禾的电话"
	var hint_text=_interaction_hint(key)
	if key=="pipe" and c.public.five_day.event=="D5-05" and refuge_radio.ringing(c.public):
		# The live call strip already carries R; the receiver has its own F
		# jack. Never add a third chip beside tuning and accelerated waiting.
		if not refuge_radio.Band.can_wait(c.public.five_day) and Time.get_ticks_msec()>=refuge_radio.ring_until:
			hint_text+="  [ R ] 接夏禾"
	if c.public.five_day.event=="D4-04":
		var job=interaction.primary(key)
		if job.get("id","") in ["patch_back","patch_side"] and c.game.local_player.inventory.equipped!="parts":
			return "先拿出维修材料 · 一楼卫生间有储备"
	if c.public.five_day.event=="D4-02":
		var extra=preparation.Plan.offer(self,c.public,key)
		if not extra.is_empty(): return (hint_text+"\n"+extra.hint).strip_edges()
	return hint_text

# Only the kitchen wall socket has this custody-aware preflight.
# Read the same synced custody on host and client; host rules still own E.
func charge_blocker_hint(task: Dictionary) -> String:
	if c.public.five_day.event!="D2-03" or task.get("id","")!="charge": return ""
	var p=c.game.local_player
	var items=c.public.get("physical_items",{})
	var bags=items.get("bags",{}); var members=items.get("members",{})
	if int(bags.get(str(members.get(str(p.peer_id),"")),{}).get("portable_power",0))>0:
		if p.inventory.equipped!="portable_power": return "[ E ] 拿出便携电源"
		if p.inventory.bag_open or p.monitor or p.inventory.busy(p): return "拿稳便携电源后再充电"
		return ""
	var source=preload("res://scripts/campaign/physical_items.gd").custody_hint(c.public,p.peer_id,"portable_power","便携电源")
	if not source.is_empty(): return source
	return "身上没有便携电源 · 先取回电源再充电"

func _interaction_hint(key: String) -> String:
	if tv.available(key):
		return "[ E ] 看直播\n[ 左键 ] 电视回放" if tv.live() else "[ E ] 电视回放"
	if key=="spider_dock": return preparation.robot.dock_hint()
	if preparation.robot.at_shutter(key):
		if not c.public.flags.get("garage_front_open",false): return "[ E ] 升起卷帘"
		if c.public.five_day.done.has("lure"): return "[ E ] 降下卷帘"
		return "[ E ] 降下卷帘"+("  [ R ] 接入机器狗" if preparation.robot.link_ready() else "")
	var survey=underground.field_hint(key)
	if not survey.is_empty(): return survey
	if key=="five_lower_stock": return preparation.reserve.hint()
	if key=="five_night_chicken" and Rules.bundle_lost(c.public.five_day): return "[ E ] 接手污染包裹"
	if key=="five_night_window" and c.public.five_day.event=="D3-06" and c.public.five_day.done.has("rest"):
		if night.at_window(c.public) or c.game.local_player.effective_flashlight(): return ""
		return "[ E ] 凑近窗户"
	if key.begins_with("five_fuel_") and c.public.five_day.event=="D2-03":
		if fuel.Shift.panel(key): return fuel.call_hint(key)
		if key=="five_fuel_counter":
			var pickup=c.public.five_day.done.has("isolate")
			var tip=fuel.counter_hint(c.game.local_player,pickup)
			if not tip.is_empty(): return tip
			if c.public.five_day.done.has("empty") and not c.public.five_day.done.has("manager"): return "[ E ] 问店长刚才是谁在喊"
			return "[ E ] 从托盘领取" if pickup else "[ E ] 核对社区预约"
		if key in ["five_fuel_cart","five_fuel_gate"]:
			var grip=fuel.grip_hint(key,c.game.local_player)
			if not grip.is_empty(): return grip
	if key.begins_with("five_laundry_"):
		if key==laundry.Rhythm.GLASS and laundry.Rhythm.running(c.public): return laundry.hint(key)
		var local_hint=laundry.hint(key)
		if not local_hint.is_empty(): return local_hint
	var board_hint=window.emergency.hint(key)
	if not board_hint.is_empty(): return board_hint
	var tool_hint=repair_tool.hint(key)
	if key==repair_tool.WORKER or not tool_hint.is_empty(): return tool_hint
	var extra_hint=delivery.hint(key)
	if not extra_hint.is_empty(): return extra_hint
	if c.public.five_day.event=="E-01" and is_instance_valid(evacuation.lane):
		var inspect=evacuation.lane.hint(key)
		if key=="five_evac_steps" or not inspect.is_empty(): return inspect
	var evacuation_hint=evacuation.route.hint(key)
	if key=="five_evac_support" or not evacuation_hint.is_empty(): return evacuation_hint
	if c.public.five_day.event=="E-01" and key=="pipe":
		var missing=refuge_radio.recovery(c.public,c.game.local_player.peer_id)
		if not missing.is_empty(): return missing.title
		return "[ 左键 ] 重听广播   [ E ] 收起收音机" if c.public.five_day.done.has("radio") else "[ E ] 听清晨广播，核对通行信息"
	if key=="five_hatch" and evacuation.active(c.public) and underground.hatch_open(c.public.five_day):
		if c.public.five_day.event=="E-01" and c.access.shafts.has(underground.SHAFT): return ""
		return c.access.hint(underground.DESCENT,"沿梯道下行 · W / S 攀爬")
	var pressure_hint=hatch_struggle.hint(key)
	if not pressure_hint.is_empty() or key in hatch_struggle.edges: return pressure_hint
	if key=="five_final_pin" and c.public.five_day.world.get("hatch_struggle",{}).get("grabbed",false): return ""
	if c.public.five_day.event=="D5-07" and key=="five_medical_card" and medical_care.wants_card():
		return "[ E ] 拿起图示卡   [ 左键 ] 看图示"
	var supplies_hint=medical_care.supplies.hint(key)
	if not supplies_hint.is_empty(): return supplies_hint
	if c.public.five_day.event=="D5-07" and c.Layout.base_key(key)=="bath":
		return medical_care.rest.hint()
	if c.public.five_day.event=="D5-05":
		if key in ["five_gate_metro_near","five_gate_metro_far"]: return "[ E ] 开关通往车站的铁门"
		if key=="five_hatch":
			var f=c.public.five_day
			if not f.world.get("false_platform",{}).get("opened",false):
				if not f.done.has("wire"): return "先听洗衣机上方的红牌喇叭"
				if f.done.has("correction"): return "盖板已锁好 · 留意脚下"
				if f.branches.has("broadcast_choice"): return "盖板已锁好 · 去蓝牌处听更正" if f.correction_published else "盖板已锁好 · 在蓝牌处等通知"
				return "[ E ] 打开盖板，去看站台"
			if false_platform.can_close(): return "[ E ] 关好盖板"
			var ladder=c.access.hint(underground.DESCENT,"沿梯道下行 · W / S 攀爬")
			var back=false_platform.return_step() if Rules.refuge_goal(f)=="back" else {}
			return ladder if back.is_empty() else str(back.title)+"\n"+ladder
		if key=="five_wired_speaker":
			var f=c.public.five_day
			if not f.done.has("wire") and f.correction_published: return "[ E ] 补看有线通知"
			var paired=f.done.has("wire") and refuge_radio.Film.Media.matches(f.codes)
			return "[ E ] 听有线广播  [ 左键 ] "+("对照录音" if paired else "白天通告")
		if key=="pipe":
			var f=c.public.five_day
			if not refuge_radio.powered(c.public): return refuge_radio.recovery(c.public,c.game.local_player.peer_id).title
			if f.correction_published: return "[ E ] 收听更正通告"
			if refuge_radio.Band.can_wait(f):
				var tuner=not refuge_radio.Band.can_watch(f)
				return ("[ E ] 调台听人声" if tuner else "[ E ] 听待命记录")+"  [ 左键 ] 加速等待"
			if refuge_radio.Band.open_line(f): return "[ E ] 调台听人声"
			return "[ E ] 核对收音机频道"
	if key=="computer" and interaction.primary(key).get("id","")=="camera":
		return c.actions.hints(key)+"  [ 左键 ] 运动物体识别"
	var camera_hint=preparation.surveillance.hint(key)
	if not camera_hint.is_empty(): return camera_hint
	if not operable_door(key).is_empty(): return door_hint(key)
	var lines=[]
	var physical_task=interaction.primary(key)
	if not physical_task.is_empty():
		var charge_block=charge_blocker_hint(physical_task)
		if not charge_block.is_empty(): return charge_block
		var path=str(c.public.five_day.event)+"/"+str(physical_task.id)
		# The available board gesture is already owned by emergency.hint.
		# Leave the broken pane clear until someone brings the bundle.
		if path=="D1-03/board": return ""
		var physical=preload("res://scripts/campaign/physical_items.gd")
		if path=="D1-05/flashlight":
			if c.game.local_player.inventory.amount("flashlight",c.game.local_player)>0: return "[ E ] 试亮手电"
			var quote=Rules.night_quote(c.public,"flashlight",int(c.social.money()))
			if quote.cover==0: return "[ E ] 买手电 · ¥39"
			return "[ E ] 凭单领手电" if quote.due==0 else "[ E ] 手电 · 自付 ¥%d　社区补 ¥%d"%[quote.due,quote.cover]
		if path in ["D2-01/entry_camera","D2-01/side_camera"]:
			c.camera_install.c=c
			return c.camera_install.offer()
		if path=="D5-03/breaker": return "[ 按住 E ] 合上断路器"
		if path=="D5-03/crank": return "[ 按住 E ] 转动手轮，落闸锁紧"
		if path=="D5-03/rubbing": return "[ E ] 拓下路段编号"
		if path=="D3-04/survivor": return "[ 按住 E ] 拉她起来"
		if path in ["D3-03/gather","D3-03/share"]: return "[ E ] 坐下吃" if path.ends_with("gather") else "[ E ] 接着吃"
		if path=="D3-03/pack": return "[ E ] 接过披萨盒"
		if path=="D3-02/extension": return "[ E ] 打院内电话"
		if path=="D3-02/visit_note": return "[ E ] 翻看照片和留言"
		if path=="D3-02/visit_line": return "[ E ] 接病房电话"
		if path in ["D3-02/surface","D3-02/supplies","D3-02/record"]: return "[ 按住 左键 ] 看林护士示范"
		if path.begins_with("D4-02/board_"):
			if path.ends_with("_release"): return "[ 按住 E ] 更换锁罩"
			if path.ends_with("_latch"): return "[ 按住 E ] 扣紧后门锁片"
			var count=Rules.Work.count_left(c.public.five_day,path.get_slice("/",1))
			return "[ 按住 E ] 一起拉下 %d 扇木帘"%count if count>1 else "[ 按住 E ] 拉下木帘"
		if path=="D1-02/parcel": return "[ 按住 E ] 核对取件码，签交接单"
		if path=="D4-02/pickup":
			return "[ 按住 E ] 签交接单 · "+Rules.Run.pickup_text(c.public,c.game.players.size())
		if path=="D4-02/food":
			var quote=Rules.Run.quote(c.public,"food",c.game.players.size(),int(c.social.money()))
			return "[ E ] 买"+quote.items+"　"+quote.price if not quote.goods.is_empty() else ""
		if path=="D3-02/kit":
			if c.public.five_day.done.has("record"): return "[ E ] 接过应急包"
			return "[ E ] 接过应急包　[ 按住 左键 ] 看示范"
		if path=="D3-02/cargo": return "[ E ] 扣紧绑带"
		if path=="D3-02/trolley" and c.public.five_day.world.clinic.get("crate_loaded",false): return "[ 按住 E ] 推车"
		if path=="D3-01/place":
			var p=c.game.local_player
			if physical.Freight.aboard(c.public.physical_items,"cloth"): return "帆布在无人机上 · 飞到绿箱上方按 F"
			if int(physical.owned(c.public,p.peer_id).get("cloth",0))==0:
				var source=physical.custody_hint(c.public,p.peer_id,"cloth","干净帆布")
				return source if not source.is_empty() else "先取回洗衣房领的干净帆布"
			return "[ E ] 把帆布放进箱子" if p.inventory.equipped=="cloth" else "[ E ] 拿出帆布"
		if path in ["D2-04/module","D2-04/wedge"]:
			var part=physical.REQUIRED[path]
			if int(physical.owned(c.public,c.game.local_player.peer_id).get(part,0))==0:
				if part=="wedge": return ""
				var source=physical.custody_hint(c.public,c.game.local_player.peer_id,part,"备用模块")
				return source if not source.is_empty() else "先取回备用线路模块"
			if part=="wedge":
				var runner=c.game.local_player
				if runner.global_position.z-c.ORIGIN.z<alley.GATE.z+1:
					return "[ Alt ] 按住回望" if runner.shoulder.cue(runner) else ""
				var warning=alley.gate_warning(c.public.five_day.world.actors)
				if not warning.is_empty(): return warning
				if runner.inventory.busy(runner): return ""
				return "[ E ] 拉绳关门 · 用一枚门楔"
			return "[ 按住 E ] 换上备用模块"
		if path=="D3-06/dispose" and not night.carrying(c.game.local_player.peer_id):
			return "先捡回包好的死鸡" if Rules.bundle_lost(c.public.five_day) else "让抱着包裹的同伴来"
		if path in physical.READY_HERE:
			var part=physical.REQUIRED[path]
			var p=c.game.local_player
			if int(physical.owned(c.public,p.peer_id).get(part,0))<=0:
				var title=c.campaign_inventory.receipt_title(part)
				if path in ["D2-01/glass","D3-02/trolley","D4-02/power","D4-02/alarm"]:
					var source=physical.custody_hint(c.public,p.peer_id,part,title)
					if not source.is_empty(): return source
				return "需要"+title
			if p.inventory.equipped!=part: return "[ E ] 拿出"+c.campaign_inventory.receipt_title(part)
			if path=="D3-02/trolley": return "[ E ] 把医疗箱放上车"
			if path=="D4-02/power": return "[ E ] 接上电源"
		if physical.GRANTS.has(path) or physical.REQUIRED.has(path): return ("[ 按住 E ] " if physical_task.mode=="hold" else "[ E ] ")+Rules.action_words(c.public,physical_task)
	if conversation(key):
		return "[ 左键 ] 猫眼 / 隔门询问" if key=="visitor" else "[ E ] 交谈"
	if key=="five_patient" and c.public.five_day.event=="D5-07" and c.public.five_day.done.has("kit") and not c.public.five_day.done.has("dress"):
		return medical_care.dress_hint()
	if medical_care.supports_panel(key):
		lines.append(("[ R ] " if key=="five_patient" else "[ 左键 ] ")+str({"five_patient":"照看伤者","five_medical_lamp":"检查手电","five_medical_card":"看伤情卡","five_medical_surface":"检查台面"}.get(key,"查看")))
	var medical_hint=medical_care.hint(key)
	if key=="five_patient" and not medical_hint.is_empty(): return medical_hint
	if not medical_hint.is_empty(): lines.push_front(medical_hint)
	if key=="five_medical_power": return "[ E ] 看分电器" if c.public.five_day.branches.has("power_priority") else "[ E ] 切换供电"
	var task=interaction.primary(key)
	if not task.is_empty() and medical_hint.is_empty(): lines.push_front(("[ 按住 E ] " if task.mode=="hold" else "[ E ] ")+Rules.action_words(c.public,task))
	var observation_hint=interaction.hint(key)
	if not observation_hint.is_empty(): lines.push_front(observation_hint)
	if key=="five_siege_window" and siege.available(): lines.append("[ 左键 ] 看窗外")
	if key==underground.brace.KEY and underground.brace.available(c.public.five_day): lines.append("[ E ] 取横杆")
	if key=="five_router" and interaction.primary(key).is_empty():
		var repairing_connector=c.public.five_day.event=="D1-01" and c.public.five_day.world.get("repair_tool",{}).get("mode","")=="repairing"
		if repairing_connector:
			var cabinet_open=c.public.flags.get("cabinets",{}).get(repair_tool.CABINET,{}).get("open",false)
			lines.append("[ E ] 关弱电柜门" if cabinet_open else "[ E ] 打开弱电柜门")
		else: lines.append("[ E ] 关弱电柜门")
	if key in ["five_fixed_alarm","pantry"]:
		var offer=preparation.offer(key)
		if not offer.is_empty(): lines.append(offer.hint)
	if key=="five_fixed_alarm" and c.public.five_day.event=="D5-04":
		var outer=c.public.five_day.world.well_aid.alarm_on
		var charge=ceili(c.public.five_day.world.preparation.alarm_energy)
		var power="[ E ] "+("关闭外墙喇叭" if outer else "打开外墙喇叭") if charge>0 else ""
		return (refuge.monitor_hint(key)+"  "+power+"  [ 左键 ] 电池  %d%%"%charge).strip_edges()
	if key in refuge.targets.values(): return refuge.hint(refuge.targets.find_key(key))
	if key=="five_fixed_alarm" and c.public.five_day.event=="D4-02" and c.public.five_day.done.has("alarm"):
		lines.append("[ 左键 ] 关闭外墙喇叭" if c.public.five_day.world.get("well_aid",{}).get("alarm_on",false) else "[ 左键 ] 测试外墙喇叭 3 秒")
	return "\n".join(lines)

func operable_door(key: String) -> String:
	return key if is_instance_valid(c.door_pivot(key)) else ""

func door_hint(key: String) -> String:
	var f=c.public.five_day
	if key=="home_door" and f.event=="D1-01":
		var passage=Rules.repair_passage(c.public)
		if not passage.is_empty(): return passage if c.public.flags.get("home_door_open",false) else "[ E ] "+passage
	if refuge.stopped(key):
		return "[ 左键 ] 看猫眼" if key=="home_door" and c.near_peephole() else ""
	if key=="home_door" and f.event=="D4-01" and not f.done.has("open"):
		var option=Rules.find_task(c.public,"open")
		if Rules.available(c.public,option):
			return "[ E ] 让三人进屋"+("  [ 左键 ] 看猫眼" if c.near_peephole() else "")
		return "[ 左键 ] 看猫眼" if c.near_peephole() else ""
	# Native locks, obstructions, peepholes and window transfers own their keys.
	var label=c.actions.hints(key)
	if not label.begins_with("[ E ]") or c.ExitGate.locked(c.public,key) or c.door_pivot(key).get_meta("door_obstructed",false): return label
	var opened=c.public.flags.get(key+"_open",false)
	var verb=("降下卷帘门" if opened else "升起卷帘门") if key=="garage_front" else ("关门" if opened else "开门")
	label=label.replace("开关门",verb)
	if f.event=="D4-04" and key in reinforcement.DOORS.values():
		var frame=reinforcement.DOORS.find_key(key)
		var name=Rules.Work.DOOR_NAMES[frame]
		if Rules.Work.sealing(f):
			if opened: return "[ E ] "+Rules.Work.CLOSE[frame]
			if reinforcement.opening(frame)>.025: return name+"正在合拢"
			return name+"已关严  [ E ] 开门" if frame=="inner" else name+"已关严"
	if reinforcement.rear_photo_offered(c.public,key): return label+"  "+reinforcement.REAR_PHOTO_HINT
	var task=interaction.primary(key)
	if task.is_empty():
		var note=interaction.hint(key)
		if f.event=="D3-06" and key in ["garden_door_left","hall_door"] and not note.is_empty():
			return "[ E ] "+note if opened else note
		return label if note.is_empty() else label+"\n"+note
	if f.event=="D3-05" and str(task.id).ends_with("_fit"):
		var frame=str(task.id).get_slice("_",0)
		var block=reinforcement.fitting_block(frame)
		if not block.is_empty(): return label+"\n"+block
	var action=Rules.action_words(c.public,task)
	match str(f.event)+"/"+str(task.id):
		"D2-02/latch": action="推上门闩"
		"D3-05/weakness": return label+"  "+reinforcement.REAR_PHOTO_HINT
		"D3-06/glass": action="封堵玻璃"
		"D3-06/bolt": action="补插销"
		"D4-02/board_latch": action="扣紧锁片"
		"D4-02/board_bath": action="拉下木帘"
		"D4-04/repair_shutter","D4-04/repair_inner":
			var block=lure.recovery.work.blocked(task.id)
			if not block.is_empty(): return label+"\n"+block
			action=lure.recovery.work.repair_action(task.id)
		"D4-04/patch_back": action="修补后门封板"
	var button=FieldInput.caption(work_button(key))
	return label+"  [ "+("按住 " if task.mode=="hold" else "")+button+" ] "+action

func input(event: InputEvent) -> bool:
	if enabled() and tv.cinema.input(event): return true
	if enabled() and siege.input(event): return true
	if not enabled() or c.failure or c.paused or not c.game.pointer.gameplay() or c.game.ui_block: return false
	if night.view_input(event): return true
	if window.emergency.input(event): return true
	if skill_checks.input(event): return true
	if delivery.input(event): return true
	if refuge_radio.input(event): return true
	if false_platform.input(event): return true
	if evacuation.input(event): return true
	if hatch_struggle.input(event): return true
	if medical_care.rest.input(event): return true
	if medical_care.input(event): return true
	var code=FieldInput.pressed(event)
	if code!=KEY_NONE:
		if code==KEY_ESCAPE and c.aim()==underground.CABINET and underground.drawer_ready() and not c.public.five_day.items.get("blueprint",false):
			c.request("cabinet","toggle",underground.CABINET); return true
		if code==KEY_J and not event.alt_pressed and not event.is_command_or_control_pressed(): return carbon.open()
		if code not in [KEY_E,MOUSE_BUTTON_LEFT,KEY_C,KEY_R,KEY_SPACE]: return false
		if code==KEY_R and c.public.five_day.event=="D4-02" and preparation.Plan.press(self,c.aim()): return true
		if code==KEY_E and c.aim().begins_with("five_seventh_"):
			seventh.press(c.aim()); return true
		if code==KEY_E and c.aim() in [clinic.Visit.NOTE,clinic.Visit.KEY]:
			clinic.open_visit(c.aim()); return true
		if code==KEY_E and c.aim()=="five_medical_phone" and clinic.line_live():
			clinic.open_extension(); return true
		if code==KEY_E and c.aim() in exchange.Desk.SETS:
			exchange.begin(c.aim()); return true
		if code==KEY_E and c.aim()==Fare.KEY:
			c.request(Fare.ACTION,"take",Fare.KEY); return true
		if code==MOUSE_BUTTON_LEFT and c.aim()=="five_warm_print":
			c.handbook.open("print_camera"); return true
		if code==(KEY_R if c.aim()=="five_patient" else MOUSE_BUTTON_LEFT) and medical_care.supports_panel(c.aim()): c.open_panel(c.aim()); return true
		if code==KEY_E and c.aim()==camp.second_handle.KEY:
			c.request(camp.second_handle.ACTION,"take",camp.second_handle.KEY); return true
		if code==KEY_E and c.aim()==underground.brace.KEY: c.request("five_hatch_brace","take",""); return true
		if c.public.five_day.event=="D5-04":
			if code==KEY_R and refuge.open_monitor(c.aim()): return true
			if c.aim()=="five_fixed_alarm" and code==KEY_E: c.request("five_refuge","alarm",""); return true
			if c.aim()=="five_fixed_alarm" and code==MOUSE_BUTTON_LEFT: c.open_panel("five_fixed_alarm"); return true
			if code==KEY_E and c.aim() in refuge.targets.values(): c.request("five_refuge",str(refuge.targets.find_key(c.aim())),""); return true
		if code in [KEY_E,MOUSE_BUTTON_LEFT,KEY_R] and underground.field_input(c.aim(),code): return true
		if code==MOUSE_BUTTON_LEFT and c.aim()=="five_siege_window" and siege.available(): siege.open_peek(); return true
		if code in [KEY_E,MOUSE_BUTTON_LEFT] and tv.available(c.aim()) and (code==KEY_E or tv.live()):
			if code==KEY_E and tv.live(): tv.cinema.start(c.aim())
			else: tv.open_record()
			return true
		if code==MOUSE_BUTTON_LEFT and c.aim()=="five_lower_stock": c.open_panel("five_lower_stock"); return true
		if code==MOUSE_BUTTON_LEFT and preparation.press_cell(c.aim()): return true
		if code==MOUSE_BUTTON_LEFT and c.aim()=="five_fixed_alarm" and c.public.five_day.event=="D4-02" and c.public.five_day.done.has("alarm"): c.request("five_well_aid","preview",""); return true
		if c.aim()=="five_camera_console" and preparation.surveillance.available(c.aim()):
			if code==MOUSE_BUTTON_LEFT and preparation.surveillance.installing() and preparation.surveillance.required().any(func(site):return not c.public.cameras.has(site)):
				preparation.surveillance.mark_next(); return true
			if code==KEY_R and not c.public.cameras.is_empty(): c.handbook.open("monitor"); return true
		var socket=c.aim()
		if socket.begins_with("camera_") and preparation.surveillance.operate(socket,code): return true
		if code==KEY_R and (c.aim() in ["spider_dock","spiderbot"] or (preparation.robot.at_shutter(c.aim()) and not c.public.five_day.done.has("lure") and c.public.flags.get("garage_front_open",false))):
			if preparation.robot.link_ready(): c.request("spider","connect","")
			elif preparation.robot.flat():
				var outage=c.aim()=="spider_dock" and not c.phone_power.chargers_powered(c.public)
				c.message("底座停电了，机器狗需要换电池。" if outage else "机器狗没电了。",2.5,"activity")
			return true
		if code==KEY_E and c.aim()=="five_night_chicken" and Rules.bundle_lost(c.public.five_day): c.request("five_night_cargo","pickup"); return true
		var aimed=c.aim()
		if code==KEY_E and aimed.begins_with("five_fuel_") and fuel.press(aimed): return true
		if code==MOUSE_BUTTON_LEFT and reinforcement.rear_photo_offered(c.public,aimed):
			c.request("five_rear_photo","D3-05","back_door"); return true
		if code==KEY_E and aimed=="parcel_desk" and counter_pickup.settled(c):
			counter_pickup.draw(self)
			return true
		if code==KEY_E and aimed==repair_tool.WORKER:
			if c.game.local_player.inventory.equipped!="repair_pliers":
				c.campaign_inventory.equip("repair_pliers"); return true
		# The ordinary interaction operates the real leaf and its linked frame.
		if code==KEY_E and not operable_door(aimed).is_empty():
			if not night.crossing(c.public,aimed): c.request_door(aimed)
			return true
		if code==KEY_E and aimed=="five_medical_power": c.open_panel(aimed); return true
		var item_task=interaction.primary(aimed)
		if code==MOUSE_BUTTON_LEFT and aimed=="five_medical_nurse":
			for lesson in tasks_for(aimed):
				if lesson.mode=="hold":
					item_task=lesson
					break
		var physical=preload("res://scripts/campaign/physical_items.gd")
		var item_path=str(c.public.five_day.event)+"/"+str(item_task.get("id",""))
		if code==KEY_E and c.Layout.base_key(aimed)=="visitor": return true
		if code==KEY_E and conversation(aimed) and not physical.GRANTS.has(item_path) and not physical.REQUIRED.has(item_path): c.actions.begin(aimed); return true
		if code==KEY_E and c.aim()=="five_cargo": c.request("five_cargo","pickup"); return true
		var task=item_task
		if task.is_empty():
			if code!=KEY_E: return false
			if aimed=="five_router": c.request("cabinet","toggle",str(c.targets.five_router.get_meta("cabinet_proxy"))); return true
			return narrative_station(aimed)
		if code!=work_button(aimed,task.id): return false
		if item_path in c.signatures.PICKUPS:
			c.signatures.press(c,"five_act",item_path,task.station)
			return true
		if task.id in ["entry_camera","side_camera"]:
			c.camera_install.c=c; c.camera_install.begin(task.station); return true
		if task.mode=="hold":
			if c.public.five_day.event=="D4-04" and lure.recovery.work.owns(task.id):
				if lure.recovery.work.prepare(task.id):
					local_hold=task.id; hold_event="D4-04"; pulse=0
				return true
			if c.public.five_day.event=="D3-05" and str(task.id).ends_with("_fit"):
				if reinforcement.prepare(task): return true
			# The physical inventory gets first refusal for drawing or
			# mounting parts. Don't also request work with empty hands.
			if preload("res://scripts/campaign/physical_items.gd").before_hold(c.public,c.game.local_player,task): return true
			local_hold=task.id; hold_event=str(c.public.five_day.event); pulse=0
			c.request("five_hold",hold_request_value(aimed),task.station)
		else: c.request("five_act",c.public.five_day.event+"/"+task.id,task.station)
		return true
	return false

func request_context(id: int,station: String) -> Dictionary:
	return station_context(id,station,c.Reach.RANGE)

func station_context(id: int,station: String,reach: float) -> Dictionary:
	var target=action_target(station); var p=c.game.players.get(id)
	if station=="hatch_edge" and hatch_struggle.pressers.has(id): target=c.targets.get(hatch_struggle.pressers[id].key)
	if station=="bed" and (c.model.data.five_day.event in preparation.sleep.NIGHTS or c.model.data.five_day.event=="D4-03"): target=preparation.sleep.target(id)
	if not is_instance_valid(target) or not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return {}
	if not c.Reach.accessible(p,target,reach): return {}
	var f=c.model.data.five_day
	if f.event=="D3-04" and (station=="compound_track" or station=="compound_gate" and f.done.has("track")):
		if not camp.reach_hint(p,station).is_empty(): return {}
	var all_here=true
	for ally in c.game.players.values():
		if ally.downed: all_here=false
		elif station=="bed": all_here=all_here and c.residential_space.inside_home(c,ally.global_position)
		else: all_here=all_here and ally.global_position.distance_to(target.global_position)<5.0
	# The far corner of the last booth is over five metres from the first
	# pie. Only the player starting dinner needs to be within hand reach.
	if station=="pizza_table": all_here=pizza.together()
	if station=="compound_gate": all_here=camp.all_inner()
	if station=="garage_inner" and c.model.data.five_day.event=="D3-06": all_here=night.safe_group()
	if station=="bed" and c.model.data.five_day.event in preparation.sleep.NIGHTS: all_here=preparation.sleep.ready()
	if station=="train_interior" and c.model.data.five_day.event=="E-02": all_here=evacuation.all_aboard()
	var who={"id":id,"online":c.game.players.keys(),"station":station,"all_here":all_here,"token":c.member_tokens.get(id,"")}
	who["owns_flashlight"]=p.inventory.amount("flashlight",p)>0
	return hatch_struggle.context(id,who) if c.model.data.five_day.event=="D5-06" else who

func record_map_pin(id: int,at: Vector2):
	if not c.game.authority or c.model.data.five_day.event!="D1-05": return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or c.phone_power.level_for(id)<=0: return
	var world=c.model.data.five_day.world
	if not world.has("map_places"): world["map_places"]=[]
	var key=""
	if c.Layout.contains_home(c,c.map.to_global(Vector3(at.x,.6,at.y))): key="home"
	elif c.targets.has("shop"):
		var shop=c.map.to_local(c.targets.shop.global_position)
		if at.distance_to(Vector2(shop.x,shop.z))<=10: key="shop"
	if not key.is_empty() and key not in world.map_places:
		world.map_places.append(key); commit()

func tracked_hold(event: String,task: Dictionary) -> bool:
	return task.get("mode","")=="hold" and not (event=="D5-06" and str(task.id) in ["press","release"]) and not (event=="D5-07" and str(task.id)=="rest")

func clear_hold_attempt(): hold_attempt={}

# Only the latest attempt from this peer can renew its pulse. Old clients
# send just event/task and still rely on the ordered, reliable channel.
func current_hold_pulse(id: int,event: String,task: String,attempt: String) -> bool:
	var last=hold_feedback_sent.get(id,[])
	if last.is_empty() or attempt.is_empty(): return true
	var previous=str(last[2])
	if previous==attempt: return last[0]==event and last[1]==task and last[3]!="stopped"
	return previous.get_slice("-",0)!=attempt.get_slice("-",0) or previous.get_slice("-",1).to_int()<attempt.get_slice("-",1).to_int()

func stop_hold(id: int,path: String,ticket: String=""):
	var last=hold_feedback_sent.get(id,[])
	if not last.is_empty() and path==last[0]+"/"+last[1]:
		if not ticket.is_empty() and last[2]!=ticket: return
		last[3]="stopped"
	var pending=inputs.get(id,{})
	if pending.is_empty() or path!=pending.event+"/"+pending.task: return
	inputs.erase(id)
	var f=c.model.data.five_day
	if pending.event!=f.event or not Rules.shared_work(f.event,pending.task): return
	var hold=f.holds.get(pending.task,{})
	if int(hold.get("actor",0))==id: hold.released=true

func cancel_local_hold(keep_intent: bool=false):
	if not local_hold.is_empty() and (not keep_intent or not last_hold_ticket.is_empty()):
		var path=hold_event+"/"+local_hold
		if c.game.authority: stop_hold(c.game.multiplayer.get_unique_id(),path,last_hold_ticket)
		else: c.request("five_hold_stop",path,last_hold_ticket)
	if not keep_intent: local_hold=""; hold_event=""
	last_hold_ticket=""; pulse=0.; clear_hold_attempt()

func suspend_holds():
	cancel_local_hold()
	if not c.game.authority: return
	for id in inputs.keys():
		stop_hold(id,inputs[id].event+"/"+inputs[id].task)

func invalidate_hold_attempt() -> String:
	# Retain only the wire id if an existing heartbeat outlives local control.
	if not hold_attempt.is_empty(): hold_attempt.live=false; hold_attempt.state=""; hold_attempt.reason=""
	return ""

func next_hold_attempt() -> String:
	if hold_attempt_nonce.is_empty(): hold_attempt_nonce=Crypto.new().generate_random_bytes(8).hex_encode()
	hold_attempt_serial+=1
	return hold_attempt_nonce+"-"+str(hold_attempt_serial)

# E always operates the leaf. The front door already uses left click for its peephole.
func work_button(key: String,task: String="") -> int:
	if key=="five_medical_nurse" and task in ["surface","supplies","record"]: return MOUSE_BUTTON_LEFT
	if key=="home_door": return KEY_R
	return MOUSE_BUTTON_LEFT if key=="computer" or not operable_door(key).is_empty() else KEY_E

func hold_key(event: String,task: String) -> int:
	if task.is_empty() or event!=c.public.five_day.event: return KEY_E
	var job=Rules.find_task(c.public,task)
	return KEY_E if job.is_empty() else work_button(action_key(job.station),task)

func holding_task() -> bool:
	return FieldInput.held(hold_key(hold_event,local_hold))

func refresh_hold_attempt(key: String) -> String:
	if c==null or not enabled() or not c.active or c.game.phase!="playing" or c.paused or c.failure or c.game.ui_block or c.panel.visible or not c.actions.talking.is_empty() or not c.game.pointer.gameplay() or not holding_task(): return invalidate_hold_attempt()
	if not c.game.authority and (not c.game.multiplayer.has_multiplayer_peer() or c.game.multiplayer.multiplayer_peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED): return invalidate_hold_attempt()
	var p=c.game.local_player
	if not is_instance_valid(p) or p.hidden or p.downed or p.captured or p.traversing or p.revive_target!=0 or p.monitor or p.lift_riding or p.death_until>c.game.state.get("elapsed",0): return invalidate_hold_attempt()
	var task=Rules.find_task(c.public,local_hold)
	if hold_event!=str(c.public.five_day.event) or not tracked_hold(hold_event,task) or not Rules.available(c.public,task) or action_key(str(task.station))!=key: return invalidate_hold_attempt()
	var scope=[p.peer_id,hold_event,local_hold,key,p.inventory.equipped,p.inventory.serial,p.inventory.busy(p),p.inventory.bag_open,p.monitor]
	if not hold_attempt.get("live",false) or hold_attempt.get("scope",[])!=scope:
		hold_attempt={"id":next_hold_attempt(),"live":true,"actor":p.peer_id,"event":hold_event,"task":local_hold,"scope":scope,"state":"requested","reason":""}
	return str(hold_attempt.id)

func hold_request_value(key: String) -> String:
	var value=hold_event+"/"+local_hold; var task=Rules.find_task(c.public,local_hold)
	last_hold_ticket=""
	if not tracked_hold(hold_event,task): return value
	refresh_hold_attempt(key)
	if hold_attempt.is_empty(): hold_attempt={"id":next_hold_attempt(),"live":false}
	last_hold_ticket=str(hold_attempt.id)
	return value+"/"+last_hold_ticket

# One bottom notice per live attempt, not on aim or every progress tick.
func explain_hold(data: Dictionary):
	if not hold_attempt.get("live",false) or hold_attempt.task!=data.id or hold_attempt.event!=data.event: return
	if data.status not in ["blocked","waiting"]: return
	var why=data.get("status_text","同伴正在操作")
	if data.status=="blocked" and not data.get("tip","").is_empty(): why=data.tip
	if hold_attempt.get("explained","")==why: return
	hold_attempt["explained"]=why
	c.message(why,2.5,"activity")

func receive_hold_feedback(text: String,kind: String) -> bool:
	if not kind.begins_with("five_hold_feedback/"): return false
	var parts=kind.split("/",true)
	if c==null or parts.size()!=5 or parts[4] not in ["accepted","rejected"]: return true
	refresh_hold_attempt(c.presentation_aim())
	if not hold_attempt.get("live",false) or int(hold_attempt.get("actor",0))!=c.game.multiplayer.get_unique_id() or str(hold_attempt.get("event",""))!=parts[1] or str(hold_attempt.get("task",""))!=parts[2] or str(hold_attempt.get("id",""))!=parts[3]: return true
	var new_rejection=parts[4]=="rejected" and (hold_attempt.get("state","")!="rejected" or hold_attempt.get("reason","")!=text)
	hold_attempt.state=parts[4]; hold_attempt.reason=text if parts[4]=="rejected" else ""
	if new_rejection: c.game.sound.ui("error")
	return true

func hold_feedback_attempt(action: String,value: String) -> String:
	if action!="five_hold" or value.count("/")!=2: return ""
	var attempt=value.get_slice("/",2); var bits=attempt.split("-",true)
	if attempt.length()>64 or bits.size()!=2 or bits[0].length()!=16 or not bits[0].is_valid_hex_number(false) or not bits[1].is_valid_int() or bits[1].to_int()<=0: return ""
	return attempt

func send_hold_feedback(id: int,event: String,task: String,attempt: String,state: String,reason: String=""):
	var feedback=[event,task,attempt,state,reason]
	if hold_feedback_sent.get(id,[])==feedback: return
	hold_feedback_sent[id]=feedback
	c.send_message(id,reason,"five_hold_feedback/"+event+"/"+task+"/"+attempt+"/"+state)

func task_refusal(id: int,action: String,event: String,task: String,attempt: String,text: String,kind: String=""):
	if action=="five_hold" and not attempt.is_empty(): send_hold_feedback(id,event,task,attempt,"rejected",text)
	else: c.send_message(id,text,kind)

func transact(id: int,action: String,value: String,station: String):
	if not enabled() or not c.game.authority: return
	if action=="five_hold_stop":
		stop_hold(id,value,station)
		return
	if c.failure or c.paused: return
	if action==preparation.Plan.ACTION:
		preparation.Plan.request(self,id,value,station)
		return
	if action==Rules.Rite.ACTION:
		seventh.request(id,value,station)
		return
	if action=="five_cast":
		if value.is_empty() and station.is_empty(): clinks.request(self,id)
		return
	if action==carbon.ACTION:
		carbon.request(id,value,station)
		return
	if action==exchange.ACTION:
		exchange.request(id,value,station)
		return
	if action=="five_line":
		var actor=c.game.players.get(id)
		if station!="phone" or value.count(":")!=1 or not is_instance_valid(actor): return
		if not c.phone_power.can_operate(id) or actor.captured or actor.monitor or actor.lift_riding: return
		var battery=c.phone_power.ensure(id)
		if battery.is_empty() or c.phone_power.docked(id): return
		var denial=Rules.Tape.restore(c.model,battery,value.get_slice(":",0),value.get_slice(":",1))
		if not denial.is_empty(): c.send_message(id,denial); return
		c.phone_power.publish()
		commit()
		return
	if action=="five_rear_photo":
		if value=="D3-05" and reinforcement.take_rear_photo(id,station):
			commit()
		return
	if action=="five_call_skip":
		if station=="phone": community_call.skip_line(id,value)
		return
	if action=="five_knock":
		if value.is_empty() and station==laundry.Rhythm.GLASS: laundry.knock(id)
		return
	if action=="five_skill_check": skill_checks.request(id,value,station); return
	if action=="five_window_boards": window.emergency.request(id,value); return
	if action=="five_delivery": delivery.request(id,value,station); return
	if action=="five_delivery_peek": visitors.peek.request(id,value,station); return
	if action=="five_reserve": preparation.reserve.request(id,value); return
	if action=="five_lure": lure.request(id,value); return
	if action=="five_broadcast": tv.request(id,value,station); return
	if action=="five_refuge_radio": refuge_radio.request(id,value,station); return
	if action=="five_false_platform": false_platform.request(id,value,station); return
	if action==refuge.breach.ACTION: refuge.breach.request(id,value,station); return
	if action=="five_hatch_pressure": hatch_struggle.request(id,value); return
	if action=="five_hatch_escape": hatch_struggle.escape.request(id,value); return
	if action=="five_medical": medical_care.request(id,value); return
	if action=="five_evac_route": evacuation.route.request(id,value,station); return
	if action=="five_evac_observe": evacuation.observation.request(id,value); return
	if action=="five_evac_register": evacuation.Call.request(evacuation,id,"register"); return
	if action=="five_evac_line" and station=="station_phone": evacuation.Call.request(evacuation,id,value); return
	if action=="five_siege": siege.request(id,value); return
	if action=="five_archive": underground.request(id,value); return
	if action=="five_well_aid":
		if value=="phone_on": underground.aid.start_from_phone(id,station)
		else: underground.aid.request(id,value)
		return
	if action==Fare.ACTION:
		if station==Fare.KEY and value=="take" and is_instance_valid(preparation.boarding.ferry): preparation.boarding.ferry.take(self,id)
		return
	if action==camp.second_handle.ACTION:
		if station==camp.second_handle.KEY and value=="take": camp.second_handle.take(self,id)
		return
	if action=="five_hatch_brace": underground.brace.request(id); return
	if action=="five_refuge":
		if value=="alarm": refuge.alarm(id)
		else: refuge.door_action(id,value)
		return
	if action=="five_intrusion_view":
		var player=c.game.players.get(id)
		var f=c.model.data.five_day
		if value!="start" or f.event!="D4-03" or not f.done.has("wake") or f.done.has("record") or station!="phone": return
		if not is_instance_valid(player) or player.downed or player.hidden or player.traversing: return
		if not c.phone_power.carried(id) or c.phone_power.level_for(id)<=0: return
		if not intrusion.Evidence.recordable(f.world.intrusion): return
		intrusion.replay_sessions[id]={"at":float(c.model.data.total_time),"token":c.member_tokens.get(id,""),"station":station}
		return
	if action=="five_group_view":
		var player=c.game.players.get(id)
		var day=c.model.data.five_day
		if value!="start" or day.event!="D4-01" or day.world.group_visit.frames.size()<group_visit.Motion.MIN_SAMPLES: return
		if not Rules.available(c.model.data,Rules.find_task(c.model.data,"camera")): return
		if not is_instance_valid(player) or player.downed or player.hidden or player.traversing: return
		if station=="computer":
			if request_context(id,station).is_empty(): return
		elif station!="phone" or not c.phone_power.carried(id) or c.phone_power.level_for(id)<=0: return
		group_visit.replay_sessions[id]={"token":c.member_tokens.get(id,""),"station":station}
		return
	if action=="five_view": preparation.surveillance.viewed(id,value,station); return
	if action=="five_backup" and value=="recharge": preparation.surveillance.recharge(id); return
	if action=="five_meal_cancel": pizza.cancel(id); return
	if action=="five_meal_toast": pizza.toast(id); return
	if action=="five_night_cargo": night.cargo(id,value); return
	if action=="five_cargo":
		if value=="drop": drop_cargo(id)
		elif value=="pickup": pickup_cargo(id)
		commit(); return
	if action=="five_phone_intro": phone_intro.request(id,value); return
	var event=value.get_slice("/",0); var task=value.get_slice("/",1)
	# Several players may finish listening to the same handset in one frame.
	if value=="E-02/answer" and c.model.data.five_day.event==event and c.model.data.five_day.done.has(task): return
	# Handheld tasks cannot be completed through a world interaction request.
	if action in ["five_act","five_hold"] and station in phone.STATIONS: return
	var attempt=hold_feedback_attempt(action,value)
	if action=="five_hold":
		if attempt.is_empty() and value.count("/")!=1: return
		if not current_hold_pulse(id,event,task,attempt): return
	if event=="D1-01" and task in phone_intro.STEPS: return
	if event=="D1-01" and task=="network" and action!="five_network_view": return
	if event=="D1-01" and task=="network" and not c.phone_power.wifi_online(id): return
	if event=="D1-02" and task=="sms" and action!="five_sms_read": return
	# 04 and 05 are engaged. 07 can be heard but has no nurse.
	# Only the physical 06 contact invokes the ordinary guarded action.
	if event=="D3-02" and task=="extension":
		if action!="five_act" or station!="hospital_phone" or value!="D3-02/extension/06": return
	var who=request_context(id,station)
	if action in ["five_phone","five_network_view","five_sms_read","five_intrusion_confirm","five_group_confirm"] and station in phone.STATIONS:
		if not c.phone_power.can_operate(id) or c.phone_power.level_for(id)<=0: return
		who={"id":id,"online":c.game.players.keys(),"station":station,"all_here":false,"token":c.member_tokens.get(id,"")}
	if who.is_empty(): task_refusal(id,action,event,task,attempt,"请到现场，在无遮挡的操作位置继续。"); return
	if action==DoorTalk.FOLLOW_UP:
		# A follow-up is conversation, not another task completion. Recheck
		# both the physical visitor and the shared, unspent topic on the host.
		var f=c.model.data.five_day
		if station!="visitor" or value not in DoorTalk.available(f): return
		if not world_guard(event,"ask",who).is_empty(): return
		f.world.door_topics.erase(value)
		preload("res://scripts/campaign/five_day_story_feedback.gd").record(c.model,event,value.trim_prefix(event+"/"),"",who,station)
		commit()
		return
	if DoorTalk.OTHER.has(event+"/"+task):
		if action!="five_act" or value not in [event+"/"+task,DoorTalk.OTHER[event+"/"+task]]: return
		who["door_line"]=value
	# The morning incident is a single measured hit. Only the separate
	# night investigation can file a second, optional comparison.
	if action=="five_group_confirm":
		if event!="D4-01" or task!="camera" or c.model.data.five_day.done.has("camera"): return
		if station=="phone" and not c.phone_power.carried(id): return
	if action=="five_intrusion_confirm" and event=="D4-03" and task=="record" and c.model.data.five_day.event==event and c.model.data.five_day.done.has(task):
		var saved=c.model.data.five_day.world.intrusion
		if not saved.has("pair") and verify_replay(intrusion.replay_sessions.get(id,{}),value,who,false) and who.has("optical_pair"):
			saved["pair"]=who.optical_pair
			commit()
		return
	if action=="five_phone" and value==alley.ONSITE and station=="phone":
		alley.call_from_box(who); return
	if event=="D5-07" and task=="rest" and action in ["five_hold","five_act"]: medical_care.rest.request(id,true); return
	var rule_check=Rules.guard(c.model,event,task,who)
	if not rule_check.ok: task_refusal(id,action,event,task,attempt,rule_check.text); return
	if event+"/"+task in c.signatures.PICKUPS:
		if action!="five_act" or value!=event+"/"+task or station!="parcel_desk": return
		var ledger=c.model.data.five_day
		var serial=str(ledger.codes.parcel if task=="parcel" else ledger.local_order.number)
		if not c.signatures.authorize(c,id,action,value,station,serial): return
	if event=="D3-02":
		if task=="visit_note" and (action!="five_act" or value!="D3-02/visit_note/read"): return
		if task=="visit_line" and (action!="five_act" or not clinic.visit_request(who,value)): return
	if event=="D2-02" and task=="coat":
		if action=="five_act": laundry.take_coat(who)
		return
	if event=="D2-03" and task=="rollcall":
		if action!="five_act" or not fuel.count_crew(who,value): return
	if event=="D1-04" and task=="checkout":
		if action!="five_phone" or value.count("/")>2: return
		if value.count("/")==2:
			var slip=value.get_slice("/",2)
			if slip.is_empty(): return
			who["counterfoil"]=slip
	if event=="D1-04" and task in ["incoming","callback"] and action=="five_phone":
		community_call.request(id,task,who); return
	if event=="D1-01" and task=="pliers":
		if action=="five_act": repair_tool.handoff(id)
		return
	if event=="D3-05" and (task.ends_with("_test") or task in reinforcement.DOORS): return
	if action=="five_hold":
		if event=="D2-03" and task in ["cart","isolate"]:
			var reason=fuel.grip_hint(physical_key(station),c.game.players[id])
			if not reason.is_empty(): task_refusal(id,action,event,task,attempt,reason); return
		var physical_reason=preload("res://scripts/campaign/physical_items.gd").task_guard(self,event,task,id)
		if not physical_reason.is_empty(): task_refusal(id,action,event,task,attempt,physical_reason,"activity"); return
		if event=="D1-03" and task=="board":
			var reason=window.emergency.guard(id)
			if not reason.is_empty(): task_refusal(id,action,event,task,attempt,reason); return
		if event in ["D5-06","D5-07"] or (event=="D2-02" and task=="latch") or (event=="D3-06" and task in ["glass","bolt"]):
			var reason=world_guard(event,task,who)
			if not reason.is_empty(): task_refusal(id,action,event,task,attempt,reason); return
		if event=="D5-04" and task=="bar" and not underground.brace.guard(id).is_empty(): task_refusal(id,action,event,task,attempt,underground.brace.guard(id)); return
		if event=="D5-03":
			var reason=underground.repair.guard(task,id)
			if not reason.is_empty():
				task_refusal(id,action,event,task,attempt,reason)
				return
		if event=="D4-02" and task in ["board_bath","board_latch"]:
			var reason=preparation.boarding.guard(task)
			if not reason.is_empty(): task_refusal(id,action,event,task,attempt,reason); return
		if event=="D4-04":
			var reason=lure.recovery.work_guard(task,id)
			if not reason.is_empty(): task_refusal(id,action,event,task,attempt,reason); return
		camp.claim_close(event,task,who)
		reinforcement.claim_work(event,task,who)
		group_visit.claim_work(event,task,who)
		preparation.claim_work(event,task,who)
		alley.prepare_hold(event,task,who)
		clinic.prepare_hold(event,task,who)
		lure.recovery.claim_work(event,task,who)
		var started=Rules.start_hold(c.model,event,task,who)
		var joined=started.ok or camp.assist_eligible(event,task,who)
		if not attempt.is_empty(): send_hold_feedback(id,event,task,attempt,"accepted" if joined else "rejected","" if joined else str(started.text))
		if joined: inputs[id]={"task":task,"event":event,"station":station,"held":true,"at":float(c.model.data.total_time)}
		return
	if action not in ["five_act","five_phone","five_network_view","five_sms_read","five_group_confirm","five_intrusion_confirm"]: return
	if interaction.automatic(event,Rules.find_task(c.model.data,task)):
		c.send_message(id,interaction.hint(action_key(station))); return
	if event=="D4-03" and task=="record":
		if action!="five_intrusion_confirm":
			if id==c.game.multiplayer.get_unique_id(): intrusion.open_replay()
			elif c.game.multiplayer.has_multiplayer_peer(): c._five_intrusion_replay.rpc_id(id)
			return
		var replay=intrusion.replay_sessions.get(id,{})
		if not verify_replay(replay,value,who,false): return
	if event=="D4-01" and task=="camera" and action!="five_group_confirm":
		if id==c.game.multiplayer.get_unique_id(): group_visit.open_replay()
		elif c.game.multiplayer.has_multiplayer_peer(): c._five_group_replay.rpc_id(id)
		return
	if event=="D4-01" and task=="camera":
		var replay=group_visit.replay_sessions.get(id,{})
		if not verify_replay(replay,value,who,true): return
	if event=="D3-03" and task=="share": pizza.start(who); return
	if event=="D3-06" and task=="face": night.begin_face(who); return
	if event in preparation.sleep.NIGHTS and task=="rest":
		if action=="five_act": preparation.sleep.join(id)
		return
	if event=="D4-01" and task=="open": c.remember_members(); c.model._checkpoint()
	finish_task(event,task,who)

func verify_replay(session: Dictionary,value: String,who: Dictionary,group: bool) -> bool:
	if session.get("token","!")!=c.member_tokens.get(int(who.id),"") or session.get("station","")!=who.station: return false
	var rows=c.model.data.five_day.world["group_visit" if group else "intrusion"].frames
	if group:
		if not value.begins_with("D4-01/camera/") or value.count("/")!=2: return false
		var scan=group_visit.Motion.verify(rows,value.get_slice("/",2))
		if scan.is_empty(): return false
		who["motion_scan"]=scan
		return true
	var entry=intrusion.Evidence.entry_index(rows)
	if entry>=0 and value=="D4-03/record/entry:"+str(entry): return true
	if entry>=0 and value.count("/")==1: return false
	if value.count("/")==1:
		return float(c.model.data.total_time)-float(session.at)>=maxf(6,1.5*rows.size())
	if value.count("/")!=2: return false
	# A pair is a separate, active investigation of two distinct viewpoints.
	var pair=preload("res://scripts/campaign/optical_evidence.gd").validate(rows,value.get_slice("/",2),false)
	if pair.is_empty(): return false
	if not c.model.data.five_day.done.has("record"):
		var crossing=intrusion.Evidence.entry_index(rows)
		if crossing>=0 and crossing not in [pair[0][0],pair[1][0]]: return false
	who["optical_pair"]=pair
	return true

func finish_task(event: String,task: String,who: Dictionary):
	# Only the host's checked air handoff can replace the hand at this box.
	# Conversation, callback, choice, retreat and door checks still apply.
	if who.get("airlift",false):
		var craft=c.aircraft.fleet(c.model.data).get(c.member_tokens.get(int(who.id),""),{})
		if event!="D3-01" or task!="place" or craft.get("phase")!="manual" or craft.load!="cloth": return
	else:
		var physical_reason=preload("res://scripts/campaign/physical_items.gd").task_guard(self,event,task,int(who.id))
		if not physical_reason.is_empty(): c.send_message(int(who.id),physical_reason,"activity"); return
	var why=world_guard(event,task,who)
	if not why.is_empty():
		c.send_message(int(who.id),why)
		return
	# Automatic completions run outside chapter.perform's transaction scope.
	var owns_wallet=c.model.wallet_actor.is_empty()
	if owns_wallet:
		var witness=str(c.member_tokens.get(int(who.id),""))
		c.model.begin_wallet(Rules.task_wallet(c.model.data,event,task,witness))
	var response=Rules.act(c.model,event,task,who)
	# A timed pickup may publish/save while applying its effect. Keep the
	# receiving resident bound through that publish, not just Rules.act().
	if response.ok: publish_finished_task(event,task,who,response)
	if owns_wallet: c.model.end_wallet()
	if not response.ok: c.send_message(int(who.id),response.text)

func settle_rear_photo():
	if not c.game.authority or c.paused or c.failure: return
	var response=Rules.settle_rear_photo(c.model)
	if not response.is_empty():
		publish_finished_task("D3-05","weakness",{"id":0,"station":"back_door"},response)

func publish_finished_task(event: String,task: String,who: Dictionary,_response: Dictionary):
	if task=="rest" and not preparation.sleep.pending().is_empty():
		c.model.data.five_day.world.preparation.sleep={}
	if who.has("optical_pair"):
		c.model.data.five_day.world.intrusion["pair"]=who.optical_pair
	if who.has("motion_scan"):
		c.model.data.five_day.world.group_visit["scan"]=who.motion_scan
		group_visit.replay_sessions.clear()
	# A late arrival reopens pickup, not the introduction to the whole kit.
	# The handoff below consumes the pending supplement.
	var refill=event=="D4-02" and task=="pickup" and c.model.data.five_day.world.get("preparation",{}).has("supplement")
	apply_world_effect(event,task,who)
	var actor=int(who.id)
	if who.get("airlift",false):
		c.aircraft.fleet(c.model.data)[c.member_tokens[actor]].load=""
		c.send_message(actor,"帆布已放进绿箱 · 回屋关好前门")
	elif actor>0: preload("res://scripts/campaign/physical_items.gd").effect(self,event,task,actor)
	var line="" if refill else dialogue(event,task)
	var feedback=preload("res://scripts/campaign/five_day_story_feedback.gd")
	if (refill or task=="seventh" or event in ["D5-01","D5-02","D5-03","D5-04","D5-06","D5-07","E-01"]
		or event+"/"+task in ["D4-02/cache","D4-04/cache","D4-02/windows","D4-02/cameras","D4-02/power","D4-02/alarm"]
		or (event=="D4-02" and task.begins_with("board_"))
		or (event=="D3-05" and task not in ["weakness","release"])):
		# The fitting and latch already have a physical cue and a HUD receipt.
		c.model.data.five_day["last_line"]=""
		c.model.data.five_day["last_line_kind"]="activity"
	elif feedback.handles(event,task):
		var routed=feedback.record(c.model,event,task,line,who,physical_key(str(who.station)))
		c.model.data.five_day["last_line"]=str(routed.activity)
		c.model.data.five_day["last_line_kind"]="activity"
		# Feedback belongs to the scene. A second seven-second toast would
		# follow the player across the cut, on top of the next instruction.
	else:
		c.model.data.five_day["last_line"]=line
		c.model.data.five_day["last_line_kind"]="dialogue" if not line.is_empty() else "activity"
		if not line.is_empty():
			c.model.record_dialogue(speaker(event),line,int(who.id),physical_key(str(who.station))); c.send_message(int(who.id),line)
	initialize_event()
	if event in ["D5-06","D5-07"] and c.model.data.five_day.event!=event:
		c.remember_members(); c.model._checkpoint()
	# Automatic train selection happens after crossing the doorway. Give
	# the original carrier their case back when their card changes hands,
	# before the platform checkpoint or a look at the map.
	if event=="E-02" and task=="medical" and evacuation.route.carrying(c.model.data,actor):
		var carrier=c.game.players.get(actor)
		if is_instance_valid(carrier) and carrier.inventory.equipped=="none":
			c.equip_owned_item(actor,"evac_toolbox",true)
	if event=="E-02" and task=="medical" and evacuation.Release.wait_checkpoint(c.model.data):
		# The nurse has the original card and all passengers are still on
		# the platform. Never checkpoint a decoy, a seat or a divided party.
		c.remember_members(false)
		c.model._checkpoint()
	commit()
	if event=="D5-06" and task=="bar": c.equip_owned_item(actor,"hatch_bar")
	# A previous platform save can still have a phone or drawing out.
	if event=="E-02" and task=="train" and evacuation.Checks.boarding_cleared(c.model.data.five_day):
		var p=c.game.players.get(actor)
		if is_instance_valid(p) and p.inventory.equipped in ["none","phone","blueprint","plate_rubbing","medical_record"] and evacuation.route.carrying(c.model.data,actor):
			c.equip_owned_item(actor,"evac_toolbox")

func world_guard(event: String,task: String,who: Dictionary) -> String:
	var f=c.model.data.five_day; var world=f.world
	if task=="seventh": return "" if seventh.returned() else "还有人没从门里回来。"
	if task=="rest" and Rules.hall_night(f): return "楼梯转角还有一扇门。"
	if event=="D1-04" and task in ["incoming","callback"]: return community_call.guard(task)
	if event=="D1-05" and task=="map" and not ["home","shop"].all(func(key): return key in world.get("map_places",[])): return "在手机地图上分别标记便利店和住所。"
	if event=="D1-05" and task=="store":
		if int(c.model.data.supplies.get("flashlight",0))<1: return "把手电带回家。"
		if not c.game.players.values().all(func(p): return c.residential_space.inside_home(c,p.global_position)): return "等队友回到屋内。"
		if not interaction.closed("home_door"): return "关好前门。"
	if event in ["E-01","E-02"]: return evacuation.guard(event,task,int(who.id))
	if event=="D5-06": return hatch_struggle.guard(task,int(who.id))
	if event=="D5-07": return medical_care.guard(task,int(who.id))
	if event=="D5-05":
		var reason=false_platform.guard(task,int(who.id))
		return reason if not reason.is_empty() else refuge_radio.guard(task,int(who.id))
	if event=="D5-01" and task=="broadcast": return tv.guard()
	if event=="D5-01" and task=="siege": return siege.guard(int(who.id))
	if event=="D5-02": return underground.guard(task,int(who.id))
	if event=="D5-03": return underground.repair.guard(task,int(who.id))
	if event=="D5-04" and task=="gather" and not refuge.breach.resolved(): return "等大家进卫生间，守过门外这一阵。"
	if event=="D5-04" and task=="delay": return refuge.guard(task)
	if event=="D5-04" and task=="bar" and not underground.brace.guard(int(who.id)).is_empty(): return underground.brace.guard(int(who.id))
	if event=="D1-01":
		var repair=world.actors.get("repair",{})
		var tool_reason=repair_tool.guard(task)
		if not tool_reason.is_empty(): return tool_reason
		if task in ["ask","slip"] and repair.get("phase","")!="waiting": return "周师傅正沿门外小路走来。"
		if task in ["pliers","network"] and repair.get("phase","")!="repairing": return "请让周师傅走到弱电柜旁。"
		if task=="network" and not c.phone_power.wifi_online(int(who.id)): return "回家连上 Wi-Fi，再看网络状态。"
		if task=="close" and repair.get("phase","")!="left": return "周师傅正在收工具离开，请留出门口。"
	if event=="D1-02":
		var invitation_reason=invitation.guard(task,int(who.id))
		if not invitation_reason.is_empty(): return invitation_reason
		if task=="store" and not carrying(c.model.data,int(who.id)): return "包裹需要实际抱到家里。掉落的包裹仍可接手。"
		if task in ["question","excuse","accuse","speaker","threshold"] and not f.items.get("parcel",false): return "先到驿站核对面单并取件。"
		if task=="escape":
			if not c.game.players.values().all(func(p): return sheltered_inside_home(p)): return "等同伴都回家。"
			if c.model.flag("home_door_open"): return "先关好前门。"
			if not isolated(): return "先与追逐者拉开距离，用关闭的门隔断追击。"
	if event=="D1-03":
		if task=="ask" and world.actors.get("aunt",{}).get("phase","")!="waiting": return "门外脚步正从侧路靠近。"
		if task=="isolate" and world.actors.aunt.chasing: return "甩开它的视线，躲好十秒。"
		if task=="window" and world.actors.aunt.phase!="crouched": return "屋外脚步正在移向侧院，留意窗边的动静。"
		if task=="board": return window.emergency.guard(int(who.id))
	var visitor_reason=visitors.guard(event,task,who)
	if not visitor_reason.is_empty(): return visitor_reason
	var laundry_reason=laundry.guard(event,task,who)
	if not laundry_reason.is_empty(): return laundry_reason
	var fuel_reason=fuel.guard(event,task,who)
	if not fuel_reason.is_empty(): return fuel_reason
	var alley_reason=alley.guard(event,task,who)
	if not alley_reason.is_empty(): return alley_reason
	var hospital_reason=hospital.guard(event,task,who)
	if not hospital_reason.is_empty(): return hospital_reason
	var clinic_reason=clinic.guard(event,task,who)
	if not clinic_reason.is_empty(): return clinic_reason
	var pizza_reason=pizza.guard(event,task,who)
	if not pizza_reason.is_empty(): return pizza_reason
	var camp_reason=camp.guard(event,task,who)
	if not camp_reason.is_empty(): return camp_reason
	var reinforcement_reason=reinforcement.guard(event,task,who)
	if not reinforcement_reason.is_empty(): return reinforcement_reason
	var night_reason=night.guard(event,task,who)
	if not night_reason.is_empty(): return night_reason
	var group_reason=group_visit.guard(event,task,who)
	if not group_reason.is_empty(): return group_reason
	if event=="D4-04":
		var finished=lure.recovery.finish_guard(task)
		if not finished.is_empty(): return finished
	var lure_reason=lure.guard(event,task,who)
	if not lure_reason.is_empty(): return lure_reason
	var intrusion_reason=intrusion.guard(event,task,who)
	return intrusion_reason if not intrusion_reason.is_empty() else preparation.guard(event,task,who)

func door_intercept(id: int,key: String) -> bool:
	if c.ExitGate.locked(c.model.data,key):
		c.send_message(id,c.ExitGate.refusal(c.model.data,key),"unavailable"); return true
	if enabled() and refuge.door_intercept(id,key): return true
	if Rules.refuge_door_locked(c.model.data,key):
		c.send_message(id,"卫生间内门已反锁。保持室内避险，通过收音机核对撤离安排。"); return true
	if enabled() and intrusion.door_intercept(id,key): return true
	if enabled() and preparation.boarding.door_intercept(id,key): return true
	if enabled() and reinforcement.door_intercept(id,key): return true
	if enabled() and night.door_intercept(id,key): return true
	if enabled() and laundry.door_intercept(id,key): return true
	if enabled() and hospital.door_intercept(id,key): return true
	if enabled() and clinic.door_intercept(id,key): return true
	if not enabled(): return false
	if key=="home_door" and c.model.flag("home_door_open"):
		var passage=Rules.repair_passage(c.model.data)
		if not passage.is_empty():
			c.send_message(id,passage,"activity")
			return true
	var task=visitor_gate(c.model.data,key)
	if task.is_empty(): return false
	if task=="rejected": return true
	var day=c.model.data.five_day
	if Rules.available(c.model.data,Rules.find_task(c.model.data,task)):
		transact(id,"five_act",day.event+"/"+task,"home_door")
	elif task=="admit":
		c.send_message(id,"先在手机里完成联网设置并给周师傅发短信。" if not day.done.has("repair_sms") else "先隔门询问、查看维修单，并回拨原登记号码核对预约。",c.actions.LATCH_NOTICE+key)
	else:
		c.send_message(id,"先隔门回应这次来访；决定后可以操作门锁。",c.actions.LATCH_NOTICE+key)
	return true

# Only the next legal action may be advertised, even between two calls.
func visitor_gate(view: Dictionary,key: String) -> String:
	if key!="home_door" or view.flags.get("home_door_open",false): return ""
	var day=view.five_day
	if day.event=="D1-01" and not day.done.has("admit"): return "admit"
	if day.event not in ["D1-03","D2-01","D4-01"] or day.done.has("open"): return ""
	if day.event=="D2-01" and day.done.has("real_label") and day.world.actors.get("fake_courier",{}).get("phase","")=="left": return ""
	if day.event=="D4-01" and day.done.has("reject"): return "rejected"
	return "open"

func latch_held(view: Dictionary,key: String) -> bool:
	var task=visitor_gate(view,key)
	return not task.is_empty() and (task=="rejected" or not Rules.available(view,Rules.find_task(view,task)))

func commit():
	c.model.data.revision=int(c.model.data.get("revision",0))+1
	# Failure suspends subsequent fixed ticks. The final reliable packet
	# must include the failure flag; the motion stream may never run again.
	if c.model.data.five_day.failed: c.failure=true
	if c.failure and not air.drums.is_empty(): air.clear_drums()
	if not air.storm.front.is_empty() and (c.failure or c.model.data.five_day.event!="D3-02"):
		air.storm.reset()
	if not air.lost.paths.is_empty() and (c.failure or c.model.data.five_day.event!=air.lost.event):
		air.lost.clear()
	c.public=c.model.public_view()
	# Reception allocates the live roster and beds in setup(). The first
	# reliable arrival packet must include them and the landing poses;
	# movement updates don't carry reception state.
	var arrival=c.public.stage=="intake"
	if arrival:
		c.update_stage()
		c.remember_members()
	c.model.save_game()
	c.sync_state()
	if c.model.data.five_day.failed: c.open_panel("failure")
	if not arrival: c.update_stage()

func initialize_event():
	phone_intro.w=self; phone_intro.migrate()
	var f=c.model.data.five_day; var event=str(f.event)
	# Preserve an already accepted sleep in an older fourth-night save.
	if event=="D4-04" and f.world.get("preparation",{}).get("sleep",{}).get("event","")=="D4-04": f.done.seventh=true
	fuel.charge_panel.migrate_hold(c.model.data)
	laundry.migrate(f)
	refuge.c=c; refuge._world=weakref(self); refuge.initialize()
	refuge_radio.c=c; refuge_radio._world=weakref(self); refuge_radio.initialize()
	underground.initialize()
	false_platform.c=c; false_platform._world=weakref(self); false_platform.initialize()
	hatch_struggle.c=c; hatch_struggle._world=weakref(self); hatch_struggle.initialize()
	medical_care.c=c; medical_care._world=weakref(self); medical_care.initialize()
	evacuation.c=c; evacuation._world=weakref(self); evacuation.initialize()
	if str(f.world.get("event",""))==event:
		if event=="D2-03": fuel.align_unused_cart(f)
		if event=="D5-01" and not f.world.has("broadcast"): tv.initialize(event)
		if event=="D5-01": siege.initialize(event)
		if event=="D4-04": lure.loss.initialize()
		if event=="D4-04" and not f.world.has("lure"):
			lure.initialize(event)
			for task in ["fixed","clear"]: f.done.erase(task)
		if event=="D4-03" and not f.world.has("intrusion"):
			intrusion.initialize(event)
			for task in ["wake","record","live"]: f.done.erase(task)
			c.model._checkpoint()
		return
	f.world.event=event
	match event:
		"D1-01":
			if f.done.has("repair_sms") and not f.world.actors.has("repair"):
				spawn_actor("repair",2,c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,4),"arriving")
		"D1-02":
			spawn_actor("aunt",0,Space.point(c,"A01",Vector3(-42,.19,-21)),"inviting")
		"D1-03":
			if not f.world.actors.has("aunt"): spawn_actor("aunt",0,Space.point(c,"A01",Vector3(-42,.19,-21)),"arriving")
			f.world.actors.aunt.phase="arriving"
			f.world.actors.aunt.chasing=false
			f.world.actors.aunt["front_path"]=false
		"D1-05":
			f.world["shop_visitor_spawned"]=false
	if event=="D2-01":
		# Setup also runs for a freshly loaded checkpoint before props exist.
		visitors.w=self; visitors.c=c; visitors.initialize(event)
	laundry.initialize(event)
	fuel.initialize(event)
	alley.initialize(event)
	hospital.initialize(event)
	clinic.initialize(event)
	pizza.initialize(event)
	camp.initialize(event)
	reinforcement.initialize(event)
	night.initialize(event)
	group_visit.initialize(event)
	preparation.initialize(event)
	intrusion.initialize(event)
	lure.initialize(event)
	tv.initialize(event)
	siege.initialize(event)
	# Enter() snapshots rules before this adapter is run. Include the initial
	# physical state in the same checkpoint so retry never inherits a chase.
	if event in ["D5-03","D5-04","D5-05"]: c.remember_members()
	c.model._checkpoint()

func spawn_actor(key: String,person: int,at: Vector3,phase: String):
	c.model.data.five_day.world.actors[key]={"skin":c.RESIDENT_SKINS[person],"position":[at.x,at.y,at.z],"yaw":PI,"phase":phase,"moving":false,"chasing":false,"target":0,"hit_at":-100.0,"until":0.0}

func actor_node(key: String,state: Dictionary) -> CharacterBody3D:
	if not is_instance_valid(actors.get(key)):
		var retreat=camp.Retreat
		var runner=retreat.STREET[retreat.index(key)] if key.begins_with(retreat.PREFIX) else {}
		var actor=Actor.new(); actor.name="Story_"+key; root.add_child(actor); actor.build_resident(state.skin,runner)
		if group_visit.owns_actor(key): VisitingClothes.silhouette(actor.avatar,VisitingClothes.PORCH)
		elif intrusion.owns_actor(key): VisitingClothes.silhouette(actor.avatar,VisitingClothes.LANDING)
		if Space.active(c): actor.precise_steps=true; actor.max_step=.36
		actor.position=Vector3(state.position[0],state.position[1],state.position[2]); actors[key]=actor
		actor.rotation.y=float(state.yaw)
	return actors[key]

func tick(delta: float,chapter_owns_snapshot: bool=false):
	if not enabled(): return
	var local_snapshot_needed=true
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if c.loading_trace_ticks>0 else null
	setup(c)
	preparation.robot.show_cradle((c.model.data if c.game.authority else c.public).get("spiderbot",{}).get("owned",false))
	visitors.peek.local_tick(delta)
	exchange.tick(delta)
	if trace: trace.mark("world/setup_peek")
	if c.paused or c.failure:
		suspend_holds()
		tv.cinema.finish(); siege.close_peek(); return
	clinks.tick(self,delta)
	air.lost.local_tick(c,delta)
	if not c.game.authority: air.storm.guest_tick(air.weather(c),delta)
	evacuation.ride.aisle.local_tick(evacuation,delta)
	evacuation.journey.local_tick(delta)
	hatch_struggle.local_tick(delta)
	var pressing=c.game.pointer.gameplay() and not c.game.ui_block and holding_task()
	# One uninterrupted demonstration, three separately validated stages.
	# Only the operator who finished a step can flow straight into the next.
	if pressing and hold_event=="D3-02" and local_hold in ["surface","supplies"]:
		var story=c.public.five_day
		if story.event==hold_event and story.done.has(local_hold) and int(story.world.clinic.get("demo_operator",0))==c.game.multiplayer.get_unique_id() and c.presentation_aim()=="five_medical_nurse":
			local_hold="supplies" if local_hold=="surface" else "record"
			clear_hold_attempt(); pulse=0
	var held_task=Rules.find_task(c.public,local_hold)
	if not pressing:
		cancel_local_hold()
	elif hold_event=="D4-04" and lure.recovery.work.owns(local_hold) and (c.game.local_player.inventory.equipped!="parts" or c.game.local_player.inventory.busy(c.game.local_player)):
		pulse=0 # Wait for this operator's draw to reach the host.
	elif hold_event=="D3-05" and local_hold.ends_with("_fit") and is_instance_valid(c.game.local_player) and c.game.local_player.inventory.busy(c.game.local_player):
		pulse=0 # Equip animation must finish before submitting validated work pulses.
	elif hold_event==str(c.public.five_day.event) and not held_task.is_empty() and Rules.available(c.public,held_task) and action_key(held_task.station)==c.presentation_aim():
		pulse-=delta
		if pulse<=0:
			pulse=.1
			c.request("five_hold",hold_request_value(c.presentation_aim()),held_task.station)
	elif not last_hold_ticket.is_empty():
		# Aim moved off the fixture. Let the server stop now instead of
		# granting another 0.3 s; a held key can still resume on re-aim.
		cancel_local_hold(true)
	if trace: trace.mark("world/local_hold")
	if c.game.authority:
		for id in hold_feedback_sent.keys():
			if not c.game.players.has(id): hold_feedback_sent.erase(id)
		window.emergency.tick()
		if not carbon.watch.is_empty(): carbon.tick()
		seventh.tick(delta)
		hatch_struggle.tick(delta)
		medical_care.tick(delta)
		evacuation.tick(delta)
		if trace: trace.mark("world/emergency_medical_evacuation")
		if not enabled(): return
		var valid_inputs={}
		for id in inputs.keys():
			var input=inputs[id]
			if not c.game.players.has(id) or float(c.model.data.total_time)-float(input.at)>.3: inputs.erase(id); continue
			var who=request_context(id,input.station)
			if who.is_empty() or input.event!=c.model.data.five_day.event: continue
			if Rules.shared_work(input.event,input.task):
				var work=c.model.data.five_day.holds.get(input.task,{})
				if int(work.get("actor",0))!=int(id) or work.get("released",false) or c.game.players[id].get("focus_blocked")==true: continue
				if not preload("res://scripts/campaign/physical_items.gd").task_guard(self,input.event,input.task,id).is_empty(): continue
			if input.event=="D3-04" and input.task=="close" and int(c.model.data.five_day.holds.get("close",{}).get("actor",0))!=int(id) and not camp.assist_eligible(input.event,input.task,who): continue
			if input.event=="D1-03" and input.task=="board" and not window.emergency.guard(int(id)).is_empty(): continue
			if input.event=="D2-02" and input.task=="latch" and not laundry.can_slide(who): continue
			if input.event in ["D5-06","D5-07"] and not world_guard(input.event,input.task,who).is_empty(): continue
			if input.event=="D5-07" and input.task=="record" and not preload("res://scripts/campaign/physical_items.gd").task_guard(self,input.event,input.task,id).is_empty(): continue
			if input.event=="D4-02" and input.task in ["board_bath","board_latch"] and not preparation.boarding.guard(input.task).is_empty(): continue
			if input.event=="D4-04" and not lure.recovery.work_guard(input.task,int(id)).is_empty(): continue
			if input.event=="D5-03" and not underground.repair.guard(input.task,int(id)).is_empty(): continue
			if input.event=="D5-04" and input.task=="bar" and not underground.brace.guard(int(id)).is_empty(): continue
			if Rules.SkillCheck.selected(str(input.event),str(input.task)) and not skill_checks.working(int(id),Rules.find_task(c.model.data,str(input.task))): continue
			who.task=input.task; who.held=true; valid_inputs[id]=who
		fuel.inputs(delta,valid_inputs)
		clinic.inputs(delta,valid_inputs)
		camp.inputs(delta,valid_inputs)
		reinforcement.inputs(delta,valid_inputs)
		night.inputs(delta,valid_inputs)
		group_visit.inputs(delta,valid_inputs)
		preparation.inputs(delta,valid_inputs)
		lure.recovery.inputs(delta,valid_inputs)
		Rules.hold_tick(c.model,delta,valid_inputs)
		if trace: trace.mark("world/validated_hold_inputs")
		for id in valid_inputs:
			var who=valid_inputs[id]; var task=Rules.find_task(c.model.data,who.task)
			var hold=c.model.data.five_day.holds.get(who.task,{})
			if not task.is_empty() and float(hold.get("progress",0))>=float(task.get("seconds",1)):
				# Closing the shade changes this hold into an observation.
				# The last visitor leaving, not another E, receipts the task.
				if c.model.data.five_day.event!="D4-01" or who.task!="slit":
					finish_task(c.model.data.five_day.event,who.task,who)
				inputs.erase(id)
		var pressure_members=hatch_struggle.participants() if c.model.data.five_day.event=="D5-06" else c.game.players.keys()
		var waiting=c.model.data.five_day.event=="D5-06" and hatch_struggle.awaiting_crew()
		Rules.tick(c.model,0. if waiting else delta,pressure_members,hatch_struggle.count())
		if trace: trace.mark("world/rules")
		if c.model.data.five_day.failed:
			if c.model.data.five_day.failure=="camp":
				camp.tick(delta); update_visuals(delta); return
			commit(); update_visuals(delta); return
		Hunt.tick(self,delta)
		if c.model.data.five_day.event=="D5-04":
			refuge.breach.tick(delta)
			if c.failure: return
		move_actors(delta)
		rain.tick(minf(delta,.1))
		air.tick(self,delta)
		if trace: trace.mark("world/move_actors")
		repair_tool.tick(delta)
		community_call.tick(delta)
		invitation.tick(delta)
		if trace: trace.mark("world/repair_call_invitation")
		refuge.tick(delta)
		refuge_radio.tick(delta)
		false_platform.tick(delta)
		visitors.tick()
		if trace: trace.mark("world/refuge_visitors")
		delivery.tick(delta)
		laundry.tick(delta)
		alley.tick(delta)
		if trace: trace.mark("world/delivery_laundry_alley")
		clinic.tick(delta)
		pizza.tick(delta)
		camp.tick(delta)
		if trace: trace.mark("world/clinic_pizza_camp")
		night.tick(delta)
		group_visit.tick(delta)
		preparation.tick(delta)
		intrusion.tick(delta)
		if trace: trace.mark("world/night_group_preparation_intrusion")
		lure.tick(delta)
		tv.tick(delta)
		siege.tick(delta)
		if trace: trace.mark("world/lure_tv_siege")
		underground.tick(delta)
		if trace: trace.mark("world/underground")
		update_cargo(delta)
		interaction.tick(delta)
		lure.tick_doors(delta)
		if c.model.data.five_day.event=="D3-05": settle_rear_photo()
		if trace: trace.mark("world/cargo_interaction")
		# The chapter publishes a fresh authoritative view after clock/vitals.
		# Only an active local hold or sleep needs an earlier snapshot here.
		# Direct callers keep the original complete-public-view contract.
		var scene=c.model.data.get("sleep_scene",{})
		var age=float(c.model.data.total_time)-float(scene.get("started",-100))
		var sleep_active=not scene.is_empty() and age>=0 and age<float(scene.get("duration",0))
		# Only a timed skill check consumes the early hold snapshot. Other
		# holds get the same authoritative projection later in this tick.
		var meter=not local_hold.is_empty() and skill_checks.Check.selected(hold_event,local_hold)
		local_snapshot_needed=not chapter_owns_snapshot or meter or c.life_view.sleeping or sleep_active
		if local_snapshot_needed: c.public=c.model.public_view()
		if trace: trace.mark("world/public_view" if local_snapshot_needed else "world/public_view_deferred_to_chapter")
	if local_snapshot_needed:
		skill_checks.tick()
		c.life_view.tick(delta)
	if trace: trace.mark("world/skill_life_view")
	# The chapter presents the final state once per rendered frame. Repeating
	# every visual adapter during physics catch-up dirties the same hierarchy
	# several times before a single image can be displayed.

func move_actors(delta: float):
	var f=c.model.data.five_day
	siege.street.scan(self)
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if c.loading_trace_ticks>0 else null
	for key in f.world.actors:
		var state=f.world.actors[key]
		if state.phase=="left":
			# Departed actors keep their durable identity and pose. They must not
			# pathfind, collide or strike while their presentation is hidden.
			var retired=actors.get(key)
			if is_instance_valid(retired): retired.velocity=Vector3.ZERO; retired.moving=false; retired.hopping=false
			if state.has("tell") or state.chasing:
				state.erase("tell"); state.erase("listening"); state.chasing=false
				if is_instance_valid(retired): retired.pursuit.reset()
			state.moving=false; state.hopping=false
			if trace: trace.mark("actors/"+str(key)+"/left")
			continue
		var body=actor_node(key,state)
		body.can_jump=bool(state.chasing)
		var destination=body.global_position
		if refuge.breach.owns(key):
			# This resident is already on the host's continuous door-to-door
			# path. Never run the exterior return or a second strike on it.
			state.position=[body.position.x,body.position.y,body.position.z]
			state.yaw=body.rotation.y; state.moving=body.moving; state.hopping=false
			continue
		if state.has("door_hunt"):
			if state.chasing: chase(key,body,state,delta)
			else: Hunt.move_inside(self,body,state,delta)
		elif Hunt.returning(self,body,state,delta): pass
		elif invitation.move(key,body,state,delta): pass
		elif refuge.move(key,body,state,delta): pass
		elif (siege.owns(key) or key==underground.aid.ACTOR) and siege.street.pursue(self,key,body,state,delta): pass
		elif state.chasing:
			chase(key,body,state,delta)
		# This disjoint crowd prefix need not visit every task actor predicate.
		# Invitation/refuge ownership and exposed pursuit retain their priority.
		elif siege.owns(key): siege.move(body,state,delta)
		elif key==delivery.ACTOR: delivery.move(body,state,delta)
		elif key=="repair":
			if state.phase=="arriving": destination=c.Layout.home_point(c,"Visitor")
			elif state.phase=="entering": destination=c.wardrobe.cabinets.rig("cabinet_housea_side").exit_position()
			elif state.phase=="leaving": destination=c.Layout.home_point(c,"Visitor")+Vector3(0,0,3)
			body.travel_speed=1.35
			if Space.active(c) and state.phase in ["entering","leaving"]:
				var pivot=c.door_pivot("home_door")
				# Wait on the safe side if the player closed up during work.
				# An old closed angle of zero is not a completed opening.
				var swing=float(c.model.data.flags.get("home_door_angle",pivot.get_meta("open_angle",PI*.52)))
				if absf(swing)<.1: swing=PI*.52
				if not c.model.flag("home_door_open") or absf(pivot.rotation.y-(float(pivot.get_meta("closed_angle",0))+swing))>.05:
					body.moving=false
					continue
				# Explicit doorway legs cross the actual open leaf before asking
				# the baked room island for a route. Movement remains swept.
				var legs=[c.Layout.home_point(c,"EntryInside"),destination] if state.phase=="entering" else [c.Layout.home_point(c,"EntryInside"),c.Layout.home_point(c,"Visitor"),destination]
				if state.phase=="leaving" and state.has("entry_trail"):
					var trail=state.entry_trail.duplicate(); trail.reverse(); legs=[]
					for point_ in trail: legs.append(c.ORIGIN+Vector3(point_[0],point_[1],point_[2]))
					legs.append(c.Layout.home_point(c,"Visitor")); legs.append(destination)
				var leg=int(state.get("door_leg",0))
				if leg<legs.size():
					body.move_direct(legs[leg],delta)
					if state.phase=="entering":
						if not state.has("entry_trail"): state.entry_trail=[]
						var at=body.global_position-c.ORIGIN; var trail=state.entry_trail
						if trail.is_empty() or at.distance_to(Vector3(trail[-1][0],trail[-1][1],trail[-1][2]))>.22: trail.append([at.x,at.y,at.z])
					var diff=body.global_position-legs[leg]; diff.y=0
					if diff.length()<.2: state.door_leg=leg+1
			else: body.travel(c,destination,delta)
			var remaining=body.global_position-destination
			if Vector2(remaining.x,remaining.z).length()<.35 and absf(remaining.y)<.75:
				if state.phase=="arriving": state.phase="waiting"; c.game.sound.spatial("door",body.global_position,-25)
				elif state.phase=="entering":
					state.phase="repairing"
				elif state.phase=="leaving": state.phase="left"
		elif key=="aunt":
			if state.phase=="inviting": invitation.face_parcel(body,delta)
			elif state.phase=="arriving":
				destination=c.Layout.home_point(c,"Visitor")
				body.travel_speed=1.7
				if not state.get("front_path",false):
					var path=destination+Vector3(0,0,3)
					body.travel(c,path,delta)
					if body.near(path,.5): state.front_path=true
				else: body.move_direct(destination,delta)
				if body.near(destination,.4): state.phase="waiting"; c.game.sound.spatial("door",body.global_position,-23)
			elif state.phase=="leaving" and c.model.data.five_day.world.get("window",{}).get("face",false):
				leave_window(body,state,delta)
			elif state.phase=="leaving":
				body.travel_speed=2; body.travel(c,c.ORIGIN+Space.point(c,"A02",Vector3(-22,.2,-13)),delta)
				if body.near(c.ORIGIN+Space.point(c,"A02",Vector3(-22,.2,-13)),.5): state.phase="left"
			elif state.phase in ["handle","knocking","sidewalk","window_approach","crouched","rising"]: window_actor(body,state,delta)
		elif laundry.owns_actor(key): laundry.move(key,body,state,delta)
		elif fuel.owns_actor(key): fuel.move(key,body,state,delta)
		elif alley.owns_actor(key): alley.move(key,body,state,delta)
		elif hospital.owns_actor(key): hospital.move(key,body,state,delta)
		elif camp.owns_actor(key): camp.move(key,body,state,delta)
		elif group_visit.owns_actor(key): group_visit.move(key,body,state,delta)
		elif intrusion.owns_actor(key):
			if not lure.move(key,body,state,delta): intrusion.move(key,body,state,delta)
		elif lure.loss.owns(key): lure.loss.move(body,state,delta)
		elif key==underground.aid.ACTOR: underground.aid.move(body,state,delta)
		else: visitors.move(key,body,state,delta)
		body.pursuit.resolve(self,key,body,state)
		state.position=[body.position.x,body.position.y,body.position.z]; state.yaw=body.rotation.y; state.moving=body.moving; state.hopping=body.hopping
		if trace: trace.mark("actors/"+str(key)+"/"+str(state.phase))

func leave_window(body: CharacterBody3D,state: Dictionary,delta: float):
	# The nearest nav face at the broken pane is the sill, 75 cm above
	# her shoes. Follow the same paved strip used on approach instead.
	# She takes one step backwards without looking away, then turns north.
	var frame=window.frame_bounds
	var strip=c.ORIGIN+Vector3(frame.position.x+1.26,.13,frame.get_center().z+.38)
	var offset=body.global_position-strip
	if offset.x<-.09 and absf(offset.z)<.65:
		body.travel_speed=.93
		body.move_direct(strip,delta)
		body.rotation.y=-PI*.5
		return
	var far=strip-Vector3(0,0,9.6)
	body.travel_speed=2.12
	body.move_direct(far,delta)
	if body.near(far,.21):
		body.moving=false
		state.phase="left"

func window_actor(body: CharacterBody3D,state: Dictionary,delta: float):
	var w=c.model.data.five_day.world.window
	w.elapsed=float(w.get("elapsed",0))+delta
	body.moving=false
	match str(state.phase):
		"handle":
			if float(w.elapsed)>2.8: state.phase="knocking"; w.elapsed=0.0
		"knocking":
			w.hits=mini(3,1+int(float(w.elapsed)/1.3))
			if float(w.elapsed)>4.8: state.phase="sidewalk"; w.elapsed=0.0
		"sidewalk":
			var goal=c.ORIGIN+Vector3(window.frame_bounds.position.x+.95,.2,window.frame_bounds.get_center().z+.38)
			body.travel_speed=1.8; body.travel(c,goal,delta)
			if body.near(goal,.5):
				state.phase="window_approach"
		"window_approach":
			var goal=c.ORIGIN+Vector3(window.frame_bounds.position.x+.46,.2,window.frame_bounds.get_center().z+.38)
			body.travel_speed=1.2; body.move_direct(goal,delta)
			if body.near(goal,.15):
				state.phase="crouched"; w.broken=true; w.elapsed=0.0; body.rotation.y=-PI*.5
		"rising":
			if float(w.elapsed)>.9: state.phase="leaving"

var silhouette
func window_pose(body: CharacterBody3D,state: Dictionary):
	var waiting=state.phase in ["crouched","rising"]
	if waiting:
		body.avatar.locomotion="idle"
		if not is_instance_valid(silhouette) and is_instance_valid(body.avatar.skeleton):
			silhouette=preload("res://scripts/campaign/against_the_pane.gd").new()
			silhouette.attach(body.avatar)
	if is_instance_valid(silhouette) and (waiting or silhouette.active):
		var w=c.public.five_day.world.get("window",{})
		silhouette.cue(state.phase,float(w.get("elapsed",0.)),c.map.to_global(window.frame_bounds.get_center()))

func chase_door_segment(body,start: Vector3,end: Vector3) -> bool:
	# Lift the probe off coplanar floor triangles; actual motion still uses the
	# original capsule and controller. The whole route needs continuous floor.
	var pose=body.global_transform; pose.origin=start
	pose.origin.y+=.02
	if body.test_move(pose,end-start): return false
	var samples=maxi(1,ceili(start.distance_to(end)/.10))
	for sample in range(samples+1):
		if not body.step_guard.supported(body,start.lerp(end,float(sample)/samples)): return false
	return true

func leaf_clearance_segment(body,start: Vector3,end: Vector3,pivot: Node3D) -> bool:
	# Native recovery can report an escaping sweep as clear while its initial
	# capsule still touches a leaf. Do not steer further into that clearance.
	var radius=capsule_radius(body)+.02
	for shape in pivot.find_children("*","CollisionShape3D",true,false):
		if shape.disabled or not shape.get_parent() is PhysicsBody3D: continue
		var points=physical_leaf_points(shape.shape)
		if points.is_empty(): continue
		var bounds=AABB(points[0],Vector3.ZERO)
		for point in points: bounds=bounds.expand(point)
		var margin=Vector2(radius/shape.global_basis.x.length(),radius/shape.global_basis.z.length())
		var rect=Rect2(Vector2(bounds.position.x,bounds.position.z)-margin,Vector2(bounds.size.x,bounds.size.z)+margin*2)
		var local_start=shape.to_local(start); var local_end=shape.to_local(end)
		var a=Vector2(local_start.x,local_start.z); var b=Vector2(local_end.x,local_end.z)
		if rect.has_point(b): return false
		if rect.has_point(a):
			var distances=[a.x-rect.position.x,rect.end.x-a.x,a.y-rect.position.y,rect.end.y-a.y]
			var nearest=0
			for side in range(1,4):
				if distances[side]<distances[nearest]: nearest=side
			if (b-a).dot([Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN][nearest])<=.0001: return false
		else:
			var corners=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
			for side in 4:
				if Geometry2D.segment_intersects_segment(a,b,corners[side],corners[(side+1)%4])!=null: return false
	return true

func chase_door_route(body,goal: Vector3,pivot: Node3D) -> Array:
	# A baked navigation corner does not include a door's current open leaf.
	# Route around its real shape, expanded by the original capsule radius.
	var nodes=[body.global_position,Vector3(goal.x,body.global_position.y,goal.z)]
	var clearance=capsule_radius(body)+.08
	if clearance<.08: return []
	# The invitation table can stand beside the moving leaf. Include its real
	# collision corners so a grounded visitor can go around both obstacles.
	for obstacle in [pivot,c.five_day.root.get_node_or_null("InvitationTeaTableCollision")]:
		if not is_instance_valid(obstacle) or obstacle.global_position.distance_to(body.global_position)>6: continue
		for shape in obstacle.find_children("*","CollisionShape3D",true,false):
			if shape.disabled or not shape.get_parent() is PhysicsBody3D: continue
			var points=physical_leaf_points(shape.shape)
			if points.is_empty(): continue
			var bounds=AABB(points[0],Vector3.ZERO)
			for at in points: bounds=bounds.expand(at)
			var margin=Vector3(clearance/shape.global_basis.x.length(),0,clearance/shape.global_basis.z.length())
			for x in [bounds.position.x-margin.x,bounds.end.x+margin.x]:
				for z in [bounds.position.z-margin.z,bounds.end.z+margin.z]:
					var corner=shape.to_global(Vector3(x,0,z)); corner.y=body.global_position.y
					nodes.append(corner)
	var costs=[]; var previous=[]; var visited=[]
	for i in nodes.size():
		costs.append(0.0 if i==0 else INF); previous.append(-1); visited.append(false)
	for iteration in nodes.size():
		var nearest=-1
		for i in nodes.size():
			if not visited[i] and (nearest<0 or costs[i]<costs[nearest]): nearest=i
		if nearest<0 or not is_finite(costs[nearest]): return []
		if nearest==1: break
		visited[nearest]=true
		for j in nodes.size():
			if visited[j]: continue
			var cost=costs[nearest]+nodes[nearest].distance_to(nodes[j])
			if cost>=costs[j]: continue
			# Certify only useful outgoing edges of a reachable node. Escaping
			# an initial contact never certifies the reverse entry direction.
			if leaf_clearance_segment(body,nodes[nearest],nodes[j],pivot) and chase_door_segment(body,nodes[nearest],nodes[j]):
				costs[j]=cost; previous[j]=nearest
	if not is_finite(costs[1]): return []
	var route=[]; var at=1
	while at>0:
		route.push_front(nodes[at]); at=previous[at]
	return route

func open_leaf_pivot(collider) -> Node3D:
	var node=collider as Node
	while is_instance_valid(node):
		if node is Node3D:
			if node.has_meta("closed_angle"):
				return node if absf(node.rotation.y-float(node.get_meta("closed_angle",0)))>=.7 else null
			var cabinet=node.get_parent()
			if node.name in ["LeftDoor","RightDoor"] and is_instance_valid(cabinet) and cabinet.get_script()==preload("res://scripts/cabinet_rig.gd"):
				return node if absf(node.rotation.y)>=.7 else null
		node=node.get_parent()
	return null

func chase_door_waypoint(body,goal: Vector3) -> Vector3:
	if body.hopping or absf(goal.y-body.global_position.y)>.35: return Vector3.INF
	# A real floor can still support a capsule after a wall uses all slide
	# iterations. Certify support without changing the controller's flags.
	if not body.is_on_floor() and not body.step_guard.supported(body,body.global_position): return Vector3.INF
	var key=body.get_instance_id(); var cached=chase_lanes.get(key,{})
	if not cached.is_empty():
		var pivot=cached.pivot.get_ref()
		if is_instance_valid(pivot) and pivot.global_transform==cached.pose and cached.goal.distance_to(goal)<.4:
			# Only leave a clearance corner when the next segment is clear from
			# the actual body pose. A broad arrival radius can cut the leaf edge.
			while not cached.route.is_empty() and body.near(cached.route[0],.02):
				if cached.route.size()>1 and (not leaf_clearance_segment(body,body.global_position,cached.route[1],pivot) or not chase_door_segment(body,body.global_position,cached.route[1])): break
				cached.route.pop_front()
			if not cached.route.is_empty() and leaf_clearance_segment(body,body.global_position,cached.route[0],pivot) and chase_door_segment(body,body.global_position,cached.route[0]): return cached.route[0]
		chase_lanes.erase(key)
	if body.global_position.distance_to(goal)>=6: return Vector3.INF
	var motion=goal-body.global_position; motion.y=0
	var pivots=[]
	# Motion queries can ignore their initial overlap. Include real nearby
	# leaf contacts before asking the route graph for an outward first leg.
	for contact in body.get_world_3d().direct_space_state.intersect_shape(body.step_guard.query(body.global_position,body),8):
		var pivot=open_leaf_pivot(contact.collider)
		if is_instance_valid(pivot) and pivot not in pivots: pivots.append(pivot)
	for lift in [.24,1.15]:
		var pose=body.global_transform; pose.origin.y+=lift
		var hit=KinematicCollision3D.new()
		if not body.test_move(pose,motion,hit) or hit.get_collision_count()==0: continue
		var pivot=open_leaf_pivot(hit.get_collider())
		if is_instance_valid(pivot) and pivot not in pivots: pivots.append(pivot)
	for pivot in pivots:
		var route=chase_door_route(body,goal,pivot)
		if route.is_empty(): continue
		chase_lanes[key]={"pivot":weakref(pivot),"pose":pivot.global_transform,"goal":goal,"route":route}
		return route[0]
	return Vector3.INF

# Captions for sounds audible from inside the cabinet. Never reveal a
# direction, a distant visitor, or a guarantee that the way out is safe.
func closet_sound(p) -> String:
	if not enabled(): return ""
	var steps=false
	var rows=c.public.five_day.get("world",{}).get("actors",{})
	for key in rows:
		var row=rows[key]
		if not row.chasing or row.phase=="left": continue
		var body=actors.get(key)
		if not is_instance_valid(body) or body.global_position.distance_squared_to(p.global_position)>20.25: continue
		if body.moving: steps=true
		elif body.pursuit.listening and body.pursuit.scrape_until>float(c.public.total_time): return "鞋底蹭过地板。"
	return "近处有脚步声。" if steps else ""

func watched_at_closet(p) -> bool:
	if not enabled() or not c.game.authority: return false
	var rows=c.model.data.five_day.get("world",{}).get("actors",{})
	for key in rows:
		var body=actors.get(key)
		if not rows[key].has("door_hunt") and is_instance_valid(body) and body.pursuit.watching(c,body,p,rows[key]): return true
	return false

func chase(key: String,body: CharacterBody3D,state: Dictionary,delta: float):
	if key=="fake_courier" and state.get("printing",false):
		air.delivery.print_label(self,body,state,delta)
	if state.has("door_hunt") and c.wardrobe.cabinets.intercept(key,body,state,delta): return
	body.can_jump=true
	# The garage step fits the guard's normal stride. Vaulting it at
	# pursuit speed would carry the guard over the person at the handle.
	if state.get("door_hunt","")=="hall_door" and body.global_position.x<c.door_pivot("hall_door").global_position.x:
		body.max_step=.48; body.can_jump=false
	body.pursuit.follow(self,body,state,delta)

func chase_travel(body: CharacterBody3D,goal: Vector3,delta: float):
	var door_waypoint=chase_door_waypoint(body,goal)
	if door_waypoint.is_finite():
		body.move_direct(door_waypoint,delta); c.compound_gates.contact(body)
	else:
		# A clear eye ray may graze a door while the original capsule cannot.
		# Use the normal navigation path for that frame, keeping furniture vaults.
		var allow_jump=body.can_jump
		if body.global_position.distance_to(goal)<6:
			var motion=goal-body.global_position; motion.y=0
			var obstruction=KinematicCollision3D.new()
			if body.test_move(body.global_transform,motion,obstruction) and obstruction.get_collision_count()>0:
				var barrier=obstruction.get_collider() as Node
				while is_instance_valid(barrier):
					if barrier.has_meta("closed_angle"):
						body.can_jump=false; break
					barrier=barrier.get_parent()
		body.travel(c,goal,delta)
		body.can_jump=allow_jump

func front_entry_geometry(at: Vector3) -> Dictionary:
	# The home AABB includes the exterior steps. Resolve this one doorway
	# from its real closed leaf and authored inside/outside anchors instead.
	if not c.Layout.active(c) or not interaction.closed("home_door"): return {}
	var house=c.Layout.house_node(c)
	var target=c.targets.get("home_door")
	var pivot=c.door_pivot("home_door")
	if not is_instance_valid(house) or not is_instance_valid(target) or not is_instance_valid(pivot): return {}
	if not house.has_node("Gameplay/EntryInside") or not house.has_node("Gameplay/Visitor"): return {}
	var inside=c.Layout.home_point(c,"EntryInside")
	var outward=c.Layout.home_point(c,"Visitor")-inside; outward.y=0
	if outward.length_squared()<.01: return {}
	outward=outward.normalized(); var side=Vector3(outward.z,0,-outward.x)
	for shape in target.find_children("*","CollisionShape3D",true,false):
		if not shape.shape is BoxShape3D or shape.disabled: continue
		var half=shape.shape.size*.5; var basis=shape.global_basis
		var width=absf(side.dot(basis.x))*half.x+absf(side.dot(basis.y))*half.y+absf(side.dot(basis.z))*half.z
		var depth=absf(outward.dot(basis.x))*half.x+absf(outward.dot(basis.y))*half.y+absf(outward.dot(basis.z))*half.z
		var height=absf(basis.x.y)*half.x+absf(basis.y.y)*half.y+absf(basis.z.y)*half.z
		var relative=at-shape.global_position
		var outer=-INF
		for leaf in pivot.find_children("*","CollisionShape3D",true,false):
			if leaf.disabled or not leaf.get_parent() is PhysicsBody3D or leaf.get_parent().get_meta("campaign_target","")!="home_door": continue
			for vertex in physical_leaf_points(leaf.shape):
				outer=maxf(outer,(leaf.to_global(vertex)-shape.global_position).dot(outward))
		if not is_finite(outer): return {}
		return {"inside":inside,"pivot":pivot,"distance":relative.dot(outward),"side":absf(relative.dot(side)),"width":width,"depth":depth,"outer":outer,"same_level":absf(relative.y+1.0)<height}
	return {}

func physical_leaf_points(shape: Shape3D) -> PackedVector3Array:
	if shape is ConcavePolygonShape3D: return shape.get_faces()
	if shape is ConvexPolygonShape3D: return shape.points
	var points=PackedVector3Array()
	if shape is BoxShape3D:
		for x in [-1,1]:
			for y in [-1,1]:
				for z in [-1,1]: points.append(Vector3(x,y,z)*shape.size*.5)
	return points

func capsule_radius(body) -> float:
	var radius=-1.0
	for shape in body.find_children("*","CollisionShape3D",false,false):
		if shape.shape is CapsuleShape3D and not shape.disabled:
			radius=maxf(radius,shape.shape.radius*maxf(shape.global_basis.x.length(),shape.global_basis.z.length()))
	return radius

func outside_closed_front_entry(actor) -> bool:
	var at=actor.global_position; var entry=front_entry_geometry(at)
	var radius=capsule_radius(actor)
	if entry.is_empty() or radius<0 or not entry.same_level or entry.side>entry.width: return false
	# Include the entire swept body. The actual physical face avoids treating
	# interaction padding as a wall; the native collision skin admits contact.
	if entry.distance<entry.outer+radius-actor.safe_margin: return false
	var ray=PhysicsRayQueryParameters3D.create(at+Vector3.UP,entry.inside+Vector3.UP,9)
	var hit=c.game.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.collider.get_meta("campaign_target","")=="home_door" and entry.pivot.is_ancestor_of(hit.collider)

func sheltered_inside_home(player) -> bool:
	if not c.residential_space.inside_home(c,player.global_position): return false
	if not c.Layout.active(c): return true
	var entry=front_entry_geometry(player.global_position)
	if entry.is_empty(): return false
	var radius=capsule_radius(player)
	if radius<0: return false
	if entry.same_level and entry.side<=entry.width+radius:
		return entry.distance< -(entry.depth+radius+player.safe_margin)
	return true

func isolated() -> bool:
	var world=c.model.data.five_day.world
	for key in world.actors:
		var state=world.actors[key]
		if state.has("door_hunt"): return false
		if not state.chasing: continue
		var actor=actors.get(key)
		if not is_instance_valid(actor): return false
		if c.residential_space.inside_home(c,actor.global_position) and not outside_closed_front_entry(actor): return false
		if c.model.flag("home_door_open"): return false
		for p in c.game.players.values():
			if not sheltered_inside_home(p): return false
			if c.game.clear_line(actor.global_position+Vector3.UP,p.global_position+Vector3.UP): return false
	return true

func apply_world_effect(event: String,task: String,who: Dictionary):
	if task=="seventh": return
	if event in ["E-01","E-02"]: evacuation.effect(event,task,int(who.id))
	var f=c.model.data.five_day; var world=f.world; var id=int(who.id)
	if event+"/"+task in ["D1-05/paper_map","D2-03/power"]: rain.collect(event,id)
	if event=="D5-06": hatch_struggle.effect(task,who)
	if event=="D5-07": medical_care.effect(task,who)
	if event=="D5-05": false_platform.effect(task,who)
	if event=="D5-03": underground.repair.effect(task,id)
	if event=="D5-04" and task=="bar": underground.brace.effect()
	match event+"/"+task:
		"D1-01/pliers": repair_tool.effect(task)
		"D1-01/admit":
			set_door("home_door",true,id); world.actors.repair.phase="entering"
			repair_tool.initialize(); repair_tool.state().operator=id; repair_tool.state().operator_token=c.member_tokens.get(id,"")
		"D1-01/network": world.actors.repair.phase="leaving"; world.actors.repair.door_leg=0
		"D1-01/close": set_door("home_door",false)
		"D1-02/parcel":
			var at=c.game.players[id].position-c.ORIGIN
			world.cargo={"holder":id,"token":c.member_tokens.get(id,""),"position":[at.x,at.y,at.z],"stored":false}
			# Retry starts after collection, with the real carrier and member poses.
			c.remember_members(); c.model._checkpoint()
		"D1-02/accuse","D1-02/speaker","D1-02/enter":
			world.actors.aunt.chasing=true; world.actors.aunt.target=id; world.actors.aunt.until=float(c.model.data.total_time)+1.0
		"D1-03/open": Hunt.admit(self,["aunt"],id)
		"D1-02/escape","D1-03/isolate": world.actors.aunt.chasing=false; world.actors.aunt.phase="waiting" if event=="D1-02" else "leaving"
		"D1-02/store": world.cargo.holder=0; world.cargo.token=""; world.cargo.stored=true
		"D1-03/refuse":
			world.actors.aunt.phase="handle"; world.window={"broken":false,"boarded":false,"hits":0,"elapsed":0.0,"face":false}; set_door("home_door",false)
		"D1-03/window": world.actors.aunt.phase="rising"; world.window.elapsed=0.0; world.window.face=true
		"D1-03/board": window.emergency.install(id)
		"D1-03/measure":
			world.window["measurement"]=[snappedf(window.frame_bounds.size.z,.01),snappedf(window.frame_bounds.size.y,.01)]
		"D2-01/shards": world.window.clean=true
	if event=="D1-02" and task!="parcel": invitation.effect(task,who)
	visitors.effect(event,task,who)
	laundry.effect(event,task,who)
	fuel.effect(event,task,who)
	alley.effect(event,task,who)
	if c.game.authority and event=="D2-04" and task=="escape" and f.done.has("escape") and world.get("alley",{}).get("escaped",false):
		Rules.publish_story_sms(c.model,"D2-04/zhou_four_doors","周师傅 · 通讯录","四道门的配件，明天放你车库。\n前门、后门，车库的卷帘和内门，都得检查加固。\n关严听见咔哒一声，就别再拉开试了。")
	hospital.effect(event,task,who)
	clinic.effect(event,task,who)
	pizza.effect(event,task,who)
	if event=="D5-02" and task=="folder":
		var cabinets=c.wardrobe.cabinets
		var drawer=cabinets.state(underground.CABINET)
		drawer.open=false
		cabinets.write_state(underground.CABINET,drawer)
	camp.effect(event,task,who)
	reinforcement.effect(event,task,who)
	night.effect(event,task,who)
	group_visit.effect(event,task,who)
	preparation.effect(event,task,who)
	lure.effect(event,task,who)

func set_door(key: String,opened: bool,actor_id: int=0):
	c.model.data.flags[key+"_open"]=opened
	var pivot=c.door_pivot(key)
	if not is_instance_valid(pivot): return
	var angle=float(pivot.get_meta("open_angle",PI*.5))
	var actor=c.game.players.get(actor_id)
	if opened and is_instance_valid(actor) and pivot.get_meta("door_motion","") not in ["overhead","shutter","sliding","bath_window"]:
		angle=preload("res://scripts/campaign/door_swing.gd").opening_angle(pivot,c.targets[key],actor.global_position)
	c.model.data.flags[key+"_angle"]=angle

static func carrying(view: Dictionary,id: int) -> bool:
	var cargo=view.get("five_day",{}).get("world",{}).get("cargo",{})
	return not cargo.get("stored",false) and int(cargo.get("holder",0))==id

func can_set_down_parcel() -> bool:
	var player=c.game.local_player
	return is_instance_valid(player) and not c.game.ui_block and player.inventory.equipped=="parcel" and carrying(c.public,player.peer_id)

func remove_counter_box():
	if not is_instance_valid(counter_box): return
	counter_box.disabled=true
	counter_box.queue_free()
	counter_box=null

func drop_cargo(id: int):
	window.emergency.release(id,c.model.data)
	if not carrying(c.model.data,id): return
	var cargo=c.model.data.five_day.world.cargo; var p=c.game.players.get(id)
	cargo.holder=0; cargo.token=""
	if is_instance_valid(p):
		var at=p.position-c.ORIGIN
		cargo.position=[at.x,at.y+.15,at.z]
		cargo["yaw"]=p.yaw

func pickup_cargo(id: int):
	var cargo=c.model.data.five_day.world.cargo; var p=c.game.players.get(id)
	if cargo.is_empty() or cargo.get("stored",false) or int(cargo.get("holder",0))!=0 or not is_instance_valid(p): return
	# Pickup enters before the director's generic incapacitation guard. Use the
	# same live identity, physical context and free-hand checks as other props.
	var token=str(c.member_tokens.get(id,""))
	if id<=0 or int(p.peer_id)!=id or not c.game.roster.has(id) or token.length()!=64: return
	if request_context(id,"five_cargo").is_empty() or p.captured or p.death_until>c.game.state.get("elapsed",0) or p.revive_target!=0: return
	if p.inventory.bag_open or p.inventory.busy(p) or p.monitor: return
	if p.carrying_cargo(): return
	if is_instance_valid(moving_parcel) and c.Reach.accessible(p,moving_parcel,2.2):
		cargo.holder=id; cargo.token=token

func update_cargo(_delta: float):
	var cargo=c.model.data.five_day.world.cargo
	if cargo.is_empty() or cargo.get("stored",false): return
	var holder=int(cargo.get("holder",0))
	if holder>0:
		var p=c.game.players.get(holder)
		if not is_instance_valid(p) or (not str(cargo.get("token","")).is_empty() and cargo.token!=c.member_tokens.get(holder,"!")):
			cargo.holder=0; cargo.token=""; return
		var at=p.position-c.ORIGIN; cargo.position=[at.x,at.y+.7,at.z]
	elif float(cargo.position[1])< -5:
		var at=station_target("parcel_desk").global_position-c.ORIGIN
		cargo.position=[at.x,at.y,at.z]
		c.model.fact("five_parcel_recovered","快递站回收通知","关键包裹掉落在不可达位置，已收回原驿站，可重新领取。")

func update_visuals(delta: float):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("first_tick") if c.get_meta("profile_presentation",false) else null
	seventh.present(delta)
	preload("res://scripts/campaign/physical_items.gd").sources(self)
	invitation.visuals()
	repair_tool.visuals()
	carbon.visuals(delta)
	var world=c.public.five_day.get("world",{})
	rain.present(c.public.five_day,delta)
	window.update()
	if trace: trace.mark("visuals/physical_sources_window")
	var performer=refuge.breach.view().get("actor","")
	for key in world.get("actors",{}):
		var state=world.actors[key]
		var departed=state.phase=="left"
		# Keep the saved identity without building an avatar just to hide it on resume.
		if departed and not is_instance_valid(actors.get(key)): continue
		var body=actor_node(key,state)
		if key==performer: continue
		if not c.game.authority and body.street_motion:
			body.street_motion.follow(body,state,c.public.total_time,delta)
		elif not c.game.authority:
			body.position=body.position.lerp(Vector3(state.position[0],state.position[1],state.position[2]),minf(1,delta*15))
			body.rotation.y=lerp_angle(body.rotation.y,float(state.yaw),minf(1,delta*15)); body.moving=state.moving
			if state.chasing: body.avatar.locomotion="jump" if state.get("hopping",false) else "run" if state.moving else "idle"
		# The alley sprint has its own host phase, not the roaming AI's
		# chasing flag. Both peers should see and hear running feet.
		var rush=key=="alley_figure" and state.phase in ["rush","pursuit"]
		if key=="alley_figure": body.avatar.locomotion="run" if rush and state.moving else "idle"
		body.pursuit.present(c,body,state)
		if state.has("door_hunt") or body.has_meta("closet_grip") or body.has_meta("hunt_face"):
			c.wardrobe.cabinets.Pull.present(c,body,key,state)
		body.visible=not departed
		var layer=2 if body.visible else 0
		if body.collision_layer!=layer: body.collision_layer=layer
		if key=="aunt":
			window_pose(body,state)
			invitation.doorstep(body)
		if body.street_motion:
			camp.Retreat.present(c,key,body)
			# The shot has its own stereo approach and pass-by, including
			# the other streets. Resume positional feet after the cut.
			if pizza.SignalTime.running(c.public.five_day): continue
		c.game.sound.treads.resident(c,body,key,state,rush,foot_clocks)
	if trace: trace.mark("visuals/story_actors")
	visitors.visuals()
	if trace: trace.mark("visuals/visitors")
	delivery.visuals()
	if trace: trace.mark("visuals/delivery")
	laundry.visuals(delta)
	air.present(self,delta)
	if trace: trace.mark("visuals/laundry")
	fuel.visuals()
	if trace: trace.mark("visuals/fuel")
	alley.visuals()
	if trace: trace.mark("visuals/alley")
	hospital.visuals(delta)
	if trace: trace.mark("visuals/hospital")
	clinic.visuals(delta)
	if trace: trace.mark("visuals/clinic")
	pizza.visuals(delta)
	if trace: trace.mark("visuals/pizza")
	camp.visuals(delta)
	if trace: trace.mark("visuals/camp")
	reinforcement.visuals()
	if trace: trace.mark("visuals/reinforcement")
	night.visuals()
	if trace: trace.mark("visuals/night")
	group_visit.visuals(delta)
	if trace: trace.mark("visuals/group_visit")
	preparation.visuals()
	air.after_blinds(self,delta)
	if trace: trace.mark("visuals/preparation")
	intrusion.visuals(delta)
	if trace: trace.mark("visuals/intrusion")
	lure.visuals()
	if trace: trace.mark("visuals/lure")
	tv.visuals()
	if trace: trace.mark("visuals/tv")
	siege.visuals()
	if trace: trace.mark("visuals/siege")
	underground.visuals(delta)
	if trace: trace.mark("visuals/underground")
	refuge.visuals()
	refuge.breach.present(delta)
	if trace: trace.mark("visuals/refuge")
	refuge_radio.visuals()
	if trace: trace.mark("visuals/refuge_radio")
	false_platform.visuals()
	if trace: trace.mark("visuals/false_platform")
	hatch_struggle.visuals(delta)
	if trace: trace.mark("visuals/hatch_struggle")
	medical_care.visuals()
	if trace: trace.mark("visuals/medical_care")
	media.visuals()
	if trace: trace.mark("visuals/media")
	wound_visuals.visuals()
	if trace: trace.mark("visuals/wound_visuals")
	evacuation.visuals(delta)
	if trace: trace.mark("visuals/evacuation")
	var cargo=world.get("cargo",{})
	# Same visible object from the scale to the table, even when a peer
	# picks it up or an interrupted hand-off resumes with a different holder.
	var on_scale=cargo.is_empty() and c.public.five_day.event=="D1-02"
	dispatch.sync(c,on_scale,cargo,delta)
	if dispatch.pending==0: counter_pickup.sent_until=0
	if not on_scale: remove_counter_box()
	if not cargo.is_empty() or on_scale:
		if not is_instance_valid(parcel):
			parcel=Carton.aunt()
			root.add_child(parcel)
		if on_scale:
			var desk=station_target("parcel_desk")
			parcel.position=desk.global_position-c.ORIGIN+Carton.SCALE_CENTER+Vector3.UP*Carton.HEIGHT
			parcel.rotation.y=PI
			# Looking straight at the carton and looking at the collection
			# sheet must resolve to the same authoritative hand-off.
			if not is_instance_valid(counter_box):
				counter_box=CollisionShape3D.new()
				counter_box.shape=BoxShape3D.new()
				counter_box.shape.size=Vector3(.50,Carton.HEIGHT*2,.36)
				counter_box.transform=desk.global_transform.affine_inverse()*parcel.global_transform
				desk.add_child(counter_box)
			return
		if not is_instance_valid(moving_parcel):
			moving_parcel=Area3D.new(); moving_parcel.name="ParcelPickup"; moving_parcel.collision_layer=4; moving_parcel.collision_mask=0; root.add_child(moving_parcel)
			moving_parcel.set_meta("campaign_target","five_cargo"); moving_parcel.set_meta("title","张阿姨的包裹 / 接手")
			var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.65,.55,.55); moving_parcel.add_child(shape); c.targets.five_cargo=moving_parcel
		var at=Vector3(cargo.position[0],cargo.position[1],cargo.position[2])
		var owner=c.game.players.get(int(cargo.holder))
		var stored=cargo.get("stored",false)
		var dropped=int(cargo.holder)==0 and not stored
		parcel.visible=not is_instance_valid(owner) or owner.inventory.equipped=="parcel"
		if is_instance_valid(owner):
			parcel.transform=Grip.carry_pose(owner)
			at=parcel.position
			dispatch.handoff(parcel,owner,c)
		elif dropped:
			parcel.transform=dispatch.floor_pose(c,parcel,at,cargo)
			at=parcel.position
			moving_parcel.set_meta("approach",dispatch.approach)
		else:
			if stored: at=station_target("parcel_shelf").global_position-c.ORIGIN
			parcel.position=at
			parcel.rotation=Vector3(0,-.054 if stored else float(cargo.get("yaw",0.)),0)
		moving_parcel.position=at
		moving_parcel.collision_layer=4 if dropped else 0
		dispatch.floor_transfer(c,parcel,cargo,delta)

func speaker(event: String) -> String:
	if event=="D1-01": return "周师傅 · 103"
	if event in ["D1-02","D1-03"]: return "张阿姨？"
	if event=="D1-04": return "社区值班员"
	if event=="D1-05": return "便利店 · 许店长"
	if event=="D2-01": return "门外的声音"
	if event=="D2-02": return "洗衣房 · 管理员"
	if event=="D2-03": return "加油站 · 值班员"
	if event=="D2-04": return "周师傅 · 电话指导"
	if event=="D3-01": return "门外的男人"
	if event=="D3-02": return "林护士 · 社区医院"
	return "现场记录"

func dialogue(event: String,task: String) -> String:
	if event=="D2-02": return laundry.dialogue(task)
	if event=="D2-03": return fuel.dialogue(task)
	if event=="D2-04": return alley.dialogue(task)
	if event=="D3-01": return hospital.dialogue(task)
	if event=="D3-02": return clinic.dialogue(task)
	if event=="D3-03": return pizza.dialogue(task)
	if event=="D3-04": return camp.dialogue(task)
	if event=="D3-05": return reinforcement.dialogue(task)
	if event=="D3-06": return night.dialogue(task)
	if event=="D4-01": return group_visit.dialogue(task)
	if event=="D4-02": return preparation.dialogue(task)
	if event=="D4-04": return lure.recovery.dialogue(task)
	var codes=c.model.data.five_day.codes
	var feedback=preload("res://scripts/campaign/five_day_story_feedback.gd")
	match event+"/"+task:
		"D1-01/ask": return feedback.SPOKEN["D1-01/ask"][0][1]
		"D1-01/slip": return feedback.Sequences.sentence("repair_slip",str(codes.repair))
		"D1-01/callback": return feedback.Sequences.sentence("repair_callback",str(codes.repair))
		"D1-01/pliers": return "钳子已交给周师傅，接头重新卡牢。"
		"D1-01/network": return "行了。有事再找我。"
		"D1-02/sms": return "张阿姨：在家吗？帮阿姨拿个快递，我还在城西，今天回不去了。\n取件码 "+codes.parcel+"。\n先放你家啊，别搁我门口。谢谢啦。"
		"D1-02/parcel": return "快递员：取件码对，101面单。箱子有点大，你用两只手抱好。"
		"D1-02/question": return "回来了呀。来，阿姨给你开门。拿回来啦？放我家，进来喝杯茶，歇会儿。"
		"D1-02/excuse": return "有什么急事？喝口水再走……那你一会儿过来啊。"
		"D1-02/private_call": return "原通讯录拨通。电话里的张阿姨：拿到了？先放你那儿啊，我今天肯定回不来。"
		"D1-03/ask": return "是我。你拿回来那个快递，给我吧。我都过来了。开一下门，就拿个东西。"
		"D1-03/measure":
			var dimensions=c.model.data.five_day.world.window.measurement
			return "窗框实测 %s × %s 米，已保存到玻璃订单。应急板今晚保留，等新玻璃安装后拆除。"%dimensions
		"D1-04/incoming": return "喂，张阿姨让你帮忙拿快递，是吧？我是社区值班的。家里人都在吧？有没有伤着？你用原来存的那个号，挂了打过来，今天我值班。"
		"D1-04/callback": return "张阿姨还在城西。那边有她的登记，我刚跟她通完电话，人没回来。没有摄像头的话装两个吧，一个照门口，一个照侧边窗户。"
		"D1-04/checkout": return "首单已支付，单号尾号 "+codes.order+"。新住户首单免费送到门口；次日早上送达，仍需核对包装和原站点记录。"
		"D1-05/flashlight": return "电池装好了，你按一下。"
		"D1-05/bag": return "门外：老板，手电坏的，给我换一个。\n灯光照清了他手里的两节散装电池，没有手电筒。"
		"D1-05/receipt": return "许店长翻过收银记录：今天只卖了一支手电，就是刚给你的这一支。电池单独卖过两节。"
		"D1-05/refuse": return "许店长：我问他话，他怎么一直盯着你？\n门外的人看向你，随后离开窗前，沿街走远。"
		"D1-05/paper_map": return "认得回去的路吧？这个拿着。纸质街区简图已放入随身记录，手机没电也能看。"
		"D2-01/ask": return "快递。开下门。摄像头，两个。"+("还有块玻璃，都这儿了。" if c.model.data.five_day.order.glass else "都这儿了。")
		"D2-01/label": return "旧食品面单：速冻披萨。"
		"D2-01/station": return feedback.Sequences.sentence("order_callback",str(codes.order))
		"D2-01/real_label": return "台阶上的灰纸箱，尾号 "+codes.order+"。昨晚的订单上也是这个号。"
		"D2-01/receive": return "配送箱已收好，摄像头与订购物资已入库。"
	return ""

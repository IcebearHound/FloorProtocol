extends RefCounted
## Reuse authored sewer, shaft and lift pieces. Original map surfaces are restored
## when the five-day world is torn down; no source resource is overwritten.
const Cut=preload("res://scripts/campaign/vent_geometry_cut.gd")
const Library=preload("res://scripts/asset_library.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Sewer=preload("res://scripts/campaign/huaiyin_sewer_layout.gd")
var CENTER:
	get: return Space.point(c,"A02",Vector3(-20.4,.175,-27.93884))
var BANK:
	get: return -10.0 if Space.active(c) else -9.305532
var BOTTOM:
	get: return BANK+.025
var PARKED:
	get: return CENTER.y-2.55
var c
var root: Node3D
var cabin: AnimatableBody3D
var door: AnimatableBody3D
var cover: Node3D
var handwheel: Node3D
var depth: Node3D
var shutter=preload("res://scripts/campaign/five_day_well_shutter.gd").new()
var original_surfaces=[]
var original_shapes=[]
var original_cap: Node3D
var cap_position=Vector3.ZERO

func navigation_path(parameters: NavigationPathQueryParameters3D) -> PackedVector3Array:
	var maintenance=maintenance_path(parameters.start_position,parameters.target_position)
	if not maintenance.is_empty(): return maintenance
	var result=NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(parameters,result)
	var path=result.path
	if path.size()<2 or not is_instance_valid(cabin) or absf(cabin.position.y-CENTER.y)>2.4: return path
	var center=c.ORIGIN+CENTER
	# Preserve the well's own approach; this detour is for passers-by only.
	if Vector2(parameters.target_position.x-center.x,parameters.target_position.z-center.z).length()<1: return path
	var current=parameters.start_position-center
	if absf(current.y)<1 and current.x>.72 and current.x<1.4 and absf(current.z)<1.6:
		# While already in the narrow bypass, do not snap back into the cabin
		# when the HUD replans against the old mesh every 750 ms.
		var side=-1.0 if parameters.target_position.z<center.z else 1.0
		var exit=center+Vector3(0,0,side*1.6)
		var tail_parameters=NavigationPathQueryParameters3D.new(); tail_parameters.map=parameters.map; tail_parameters.navigation_layers=parameters.navigation_layers; tail_parameters.path_search_max_polygons=parameters.path_search_max_polygons
		tail_parameters.start_position=exit; tail_parameters.target_position=parameters.target_position
		var tail=NavigationPathQueryResult3D.new(); NavigationServer3D.query_path(tail_parameters,tail)
		if tail.path.is_empty() or tail.path[-1].distance_to(parameters.target_position)>.65: return PackedVector3Array()
		var corridor=PackedVector3Array([parameters.start_position,center+Vector3(1.0,0,side*1.5),exit]); corridor.append_array(tail.path); return corridor
	var bounds=Rect2(Vector2(center.x-.82,center.z-.82),Vector2(1.64,1.64))
	var blocked=-1
	for i in range(1,path.size()):
		if absf(path[i].y-center.y)>1 or absf(path[i-1].y-center.y)>1: continue
		var a=Vector2(path[i-1].x,path[i-1].z); var b=Vector2(path[i].x,path[i].z)
		var corners=[bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)]
		var crosses=bounds.has_point(a) or bounds.has_point(b)
		for side in 4:
			if Geometry2D.segment_intersects_segment(a,b,corners[side],corners[(side+1)%4])!=null: crosses=true
		if crosses: blocked=i; break
	if blocked<0: return path
	var direction=1.0 if path[blocked-1].z>=center.z else -1.0
	var entry=center+Vector3(0,0,direction*1.6)
	var exit=center+Vector3(0,0,-direction*1.6)
	var query=NavigationPathQueryParameters3D.new(); query.map=parameters.map; query.navigation_layers=parameters.navigation_layers; query.path_search_max_polygons=parameters.path_search_max_polygons
	query.start_position=parameters.start_position; query.target_position=entry
	var first=NavigationPathQueryResult3D.new(); NavigationServer3D.query_path(query,first)
	query.start_position=exit; query.target_position=parameters.target_position
	var last=NavigationPathQueryResult3D.new(); NavigationServer3D.query_path(query,last)
	if first.path.is_empty() or last.path.is_empty() or first.path[-1].distance_to(entry)>.65 or last.path[-1].distance_to(parameters.target_position)>.65: return PackedVector3Array()
	# The surveyed pavement east of the cabin is absent from the old bake.
	# Keep its explicit centreline between native approaches; all collisions stay.
	var routed=first.path
	for at in [entry,center+Vector3(1.0,0,direction*1.5),center+Vector3(1.0,0,-direction*1.5),exit]: routed.append(at)
	routed.append_array(last.path)
	return routed

func maintenance_path(start: Vector3,destination: Vector3) -> PackedVector3Array:
	# The original navigation bake ends before the extended maintenance bank.
	# Route only within this authored lower corridor, on its floor and along
	# the clear front of the physical workbench. Surface routes remain native.
	if Space.active(c): return PackedVector3Array()
	var a=start-c.ORIGIN; var b=destination-c.ORIGIN
	for at in [a,b]:
		if absf(at.y-BANK)>.7 or at.x<CENTER.x-.55 or at.x> -15.1 or at.z<CENTER.z-.2 or at.z> -24.9: return PackedVector3Array()
	var lane=-26.4
	return PackedVector3Array([start,c.ORIGIN+Vector3(a.x,BANK+.04,lane),c.ORIGIN+Vector3(b.x,BANK+.04,lane),destination])

func setup_steps(world) -> Array:
	c=world.c
	root=Node3D.new(); root.name="ServiceMaintenanceWell"; world.root.add_child(root)
	var steps=[]
	if not Space.active(c): steps.append(extend_legacy_branch)
	var opening=AABB(c.ORIGIN+Vector3(CENTER.x-.54,-.4,CENTER.z-.54),Vector3(1.08,1.0,1.08))
	for mesh in c.map.get_node("Ground").find_children("*","MeshInstance3D",true,false):
		if mesh.mesh and (mesh.global_transform*mesh.mesh.get_aabb()).intersects(opening): steps.append(replace_cut.bind(mesh,opening))
	for mesh in c.map.get_node("Buildings/A02").find_children("*","MeshInstance3D",true,false):
		if mesh.mesh and (mesh.global_transform*mesh.mesh.get_aabb()).intersects(opening): steps.append(replace_cut.bind(mesh,opening))
	steps.append(cut_paving.bind(opening)); steps.append(build_shaft); steps.append(build_cabin); steps.append(finish_setup)
	return steps

func setup(world):
	for step in setup_steps(world): step.call()

func setup_async(world,loading,ticket: int) -> bool:
	var clock=Time.get_ticks_usec()
	for step in setup_steps(world):
		if Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await world.c.get_tree().process_frame
			if ticket!=loading.generation: return false
			clock=Time.get_ticks_usec()
		step.call()
	return ticket==loading.generation

func build_shaft():
	# The existing outdoor shaft supplies lining, cover and authored materials.
	var source_shaft=c.map.get_node("AccessShafts/H")
	var source_at=c.map.get_node("Entrances/H").get_meta("shaft_center")
	var offset=CENTER-source_at
	for child in source_shaft.get_children():
		if str(child.name).begins_with("ShaftLining") or str(child.name)=="CoverHinge":
			var copy=child.duplicate(); root.add_child(copy); copy.global_transform=child.global_transform; copy.position+=offset
			if str(child.name)=="CoverHinge":
				cover=copy
				# Fit the reused lid to this single-person shaft. Its source cap
				# is wider and otherwise protrudes across the pedestrian bypass.
				var bounds=Library.new().bounds(cover,cover.transform.affine_inverse())
				var factor=.98/maxf(bounds.size.x,bounds.size.z)
				for part in cover.get_children():
					if part is Node3D: part.position-=Vector3(bounds.position.x,bounds.position.y,bounds.get_center().z)
				cover.scale*=factor
				cover.position=CENTER+Vector3(0,.015,-.49); cover.rotation.y=-PI/2; cover.rotation.z=0.0
				# Fitting changes child offsets; reproject in this smaller lid's frame.
				preload("res://scripts/campaign/huaiyin_manhole_paint.gd").apply_cover(cover,"ServiceWell",true)

# The recut branch and the original corridor share a single wall skin.
# Never edit the imported material: some pieces also carry concrete.
var unlined=[]
func line_gallery():
	var wall=ShaderMaterial.new()
	wall.shader=preload("res://shaders/service_lime.gdshader")
	wall.set_shader_parameter("courses",preload("res://assets/library/residential_surfaces/T_RedBrick_BaseColor.png"))
	wall.set_shader_parameter("relief",preload("res://assets/library/residential_surfaces/T_RedBrick_Normal.png"))
	wall.set_shader_parameter("pores",preload("res://assets/library/residential_surfaces/T_RedBrick_ORM.png"))
	wall.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
	wall.set_shader_parameter("datum",c.ORIGIN+Vector3(0,BANK,0))
	for area in [c.map.get_node("Underground"),root]:
		for part in area.find_children("*","MeshInstance3D",true,false):
			if not part.mesh: continue
			for i in part.mesh.get_surface_count():
				var material=part.get_active_material(i)
				if not material is StandardMaterial3D or not material.albedo_texture: continue
				if material.albedo_texture.resource_path!="res://huaiyin_v6/assets/sewer/sewer_brick_modern_01.jpg": continue
				if part.material_override:
					unlined.append([part,-1,part.material_override])
					part.material_override=wall
					break
				unlined.append([part,i,part.get_surface_override_material(i)])
				part.set_surface_override_material(i,wall)

func finish_setup():
	line_gallery()
	preload("res://scripts/campaign/line_fittings.gd").well_rim(root,CENTER)
	var light=OmniLight3D.new(); root.add_child(light); light.position=Vector3(CENTER.x,BOTTOM+2.5,CENTER.z); light.light_energy=.9; light.omni_range=5

func extend_legacy_branch():
	var branch=c.map.get_node("Underground/HouseBathroomBranches")
	original_cap=branch.get_node("ServiceEndWall_3"); cap_position=original_cap.position
	original_cap.position.x=-22.45
	for extension in preload("res://scripts/campaign/huaiyin_underground_grades.gd").well_extension(c.map,root,branch):
		for node in extension.find_children("*","Node",true,false): node.owner=null
		cut_mesh(extension,AABB(c.ORIGIN+CENTER+Vector3(-.54,BOTTOM-CENTER.y+2.4,-.54),Vector3(1.08,CENTER.y-BOTTOM,1.08)))

func collision_for(mesh: MeshInstance3D):
	var body=StaticBody3D.new(); body.collision_layer=1; body.collision_mask=2; mesh.add_child(body)
	var shape=CollisionShape3D.new()
	shape.shape=paving_shape(mesh.mesh) if mesh.name==&"LevelPaving" and mesh.mesh is ArrayMesh else mesh.mesh.create_trimesh_shape()
	body.add_child(shape)

func paving_shape(surface: ArrayMesh) -> ConcavePolygonShape3D:
	# The cut cache already has this exact, unindexed triangle stream on
	# the CPU. Avoid reading the mesh back and building a second, render-side
	# TriangleMesh BVH just to extract faces for the physics tree.
	var data=Cut.mesh_data.get(surface.get_instance_id())
	if (data==null or surface.get_surface_count()!=1
			or surface.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES
			or (surface.surface_get_format(0)&Mesh.ARRAY_FORMAT_INDEX)!=0):
		return surface.create_trimesh_shape()
	var faces: PackedVector3Array=data.arrays[0][Mesh.ARRAY_VERTEX].duplicate()
	# Match TriangleMesh::create in the pinned engine. Keep the original
	# order and winding, and never snap the visible mesh or the cached array.
	for i in faces.size(): faces[i]=faces[i].snappedf(.0001)
	var shape=ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return shape

func cut_mesh(node: Node,box: AABB):
	for child in node.get_children(): cut_mesh(child,box)
	if node is MeshInstance3D and node.mesh: Cut.cut(self,node,box,false,true)

func replace_cut(mesh: MeshInstance3D,box: AABB):
	var stored={"node":mesh,"visible":mesh.visible,"layers":{}}
	for body in mesh.find_children("*","PhysicsBody3D",true,false): stored.layers[body]=body.collision_layer; body.collision_layer=0
	var copy=mesh.duplicate(); root.add_child(copy); copy.global_transform=mesh.global_transform
	for child in copy.get_children(): child.free()
	mesh.hide(); original_surfaces.append(stored)
	# Both playable layouts live at x=3000. Clip in map-local coordinates so
	# coplanar paving fragments do not acquire false collision lips in v6.
	var pose=copy.global_transform; var clip_box=box
	copy.global_position-=c.ORIGIN; clip_box.position-=c.ORIGIN
	Cut.cut(self,copy,clip_box,false,true)
	if is_instance_valid(copy) and copy.mesh==mesh.mesh:
		# An intersecting AABB does not prove any triangle meets the shaft.
		# Keep the source's authored collider in that case. Rebuilding an
		# untouched tree as a trimesh turns its canopy into an invisible wall.
		mesh.visible=stored.visible
		for body in stored.layers:
			if is_instance_valid(body): body.collision_layer=stored.layers[body]
		original_surfaces.erase(stored); copy.free(); return
	if is_instance_valid(copy):
		copy.global_transform=pose

func body_shape(parent: Node3D,at: Vector3,size: Vector3):
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=size; shape.position=at; parent.add_child(shape)

func cut_paving(hole: AABB):
	if not c.map.has_node("Ground/PavingCollision"): return
	for shape in c.map.get_node("Ground/PavingCollision").get_children():
		if not shape is CollisionShape3D or not shape.shape is BoxShape3D: continue
		var bounds=shape.global_transform*AABB(-shape.shape.size*.5,shape.shape.size)
		if not bounds.intersects(hole): continue
		original_shapes.append({"node":shape,"disabled":shape.disabled}); shape.disabled=true
		var b=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
		var h=b.intersection(Rect2(Vector2(hole.position.x,hole.position.z),Vector2(hole.size.x,hole.size.z)))
		var pieces=[Rect2(b.position,Vector2(h.position.x-b.position.x,b.size.y)),Rect2(Vector2(h.end.x,b.position.y),Vector2(b.end.x-h.end.x,b.size.y)),Rect2(Vector2(h.position.x,b.position.y),Vector2(h.size.x,h.position.y-b.position.y)),Rect2(Vector2(h.position.x,h.end.y),Vector2(h.size.x,b.end.y-h.end.y))]
		for rect in pieces:
			if rect.size.x<.001 or rect.size.y<.001: continue
			var body=StaticBody3D.new(); root.add_child(body)
			body_shape(body,Vector3(rect.get_center().x,bounds.get_center().y,rect.get_center().y)-c.ORIGIN,Vector3(rect.size.x,bounds.size.y,rect.size.y))

func fitted(source: Node3D,parent: Node3D,size: Vector3,at: Vector3):
	return fit_instance(source.duplicate(),parent,source.global_transform,size,at)

func fit_instance(model: Node3D,parent: Node3D,frame: Transform3D,size: Vector3,at: Vector3) -> Node3D:
	parent.add_child(model); model.transform=frame
	for child in model.find_children("*","PhysicsBody3D",true,false): child.free()
	var box=Library.new().bounds(model)
	var stretch=size/box.size; model.transform=Transform3D(Basis.from_scale(stretch),at-box.position*stretch)*model.transform
	return model

func build_landing(asset: Node3D):
	var deck=StaticBody3D.new(); deck.name="MaintenanceLanding"; root.add_child(deck)
	if not Space.active(c):
		# The bottom slice of the cabin includes its wall lips. Its walking
		# face sat 57 mm below the box. Seat one plate on the actual shoulders.
		var size=Vector3(2.2,.06,2*Sewer.SHOULDER)
		var plate=MeshInstance3D.new(); plate.name="SteelDeck"; deck.add_child(plate)
		var block=BoxMesh.new(); block.size=size
		var steel=StandardMaterial3D.new()
		steel.albedo_texture=preload("res://assets/fieldwork/old_zinc.png")
		steel.uv1_triplanar=true; steel.uv1_scale=Vector3.ONE*.6; steel.roughness=.72
		block.material=steel; plate.mesh=block; plate.position=Vector3(CENTER.x,BANK-.03,CENTER.z)
		body_shape(deck,plate.position,size)
		return
	var landing=asset.find_child("cabin",true,false).duplicate(); root.add_child(landing); landing.global_transform=asset.find_child("cabin",true,false).global_transform
	var landing_bounds=Library.new().bounds(landing,landing.get_parent().global_transform)
	var slab=landing_bounds; slab.size.y=.06; Cut.cut(self,landing,slab,true,false)
	if is_instance_valid(landing):
		fitted(landing,deck,Vector3(2.2,.06,2.4),Vector3(CENTER.x-1.1,BANK-.06,CENTER.z-1.2))
		body_shape(deck,Vector3(CENTER.x,BANK-.03,CENTER.z),Vector3(2.2,.06,2.4)); landing.free()

func build_cabin():
	var asset=Library.new().instantiate("neighborhood/elevator"); root.add_child(asset)
	cabin=AnimatableBody3D.new(); cabin.name="SinglePersonCabin"; cabin.sync_to_physics=false; cabin.collision_layer=1; cabin.collision_mask=2; root.add_child(cabin)
	# Source parts are normalized in their asset coordinate space, not map space.
	asset.global_transform=Transform3D.IDENTITY
	build_landing(asset)
	fitted(asset.find_child("cabin",true,false),cabin,Vector3(.96,2.3,.96),Vector3(-.48,-.012,-.48))
	for row in [[Vector3(0,-.025,0),Vector3(.96,.05,.96)],[Vector3(-.455,1.13,0),Vector3(.05,2.3,.96)],[Vector3(.455,1.13,0),Vector3(.05,2.3,.96)],[Vector3(0,1.13,-.455),Vector3(.96,2.3,.05)],[Vector3(0,2.275,0),Vector3(.96,.05,.96)]]: body_shape(cabin,row[0],row[1])
	door=shutter.construct(self,asset.find_child("door",true,false))
	depth=preload("res://scripts/campaign/well_depth.gd").new(); cabin.add_child(depth); depth.build(self)
	cabin.position=Vector3(CENTER.x,PARKED,CENTER.z); asset.free()

func pose(height: float,opening: float):
	# The shutter can move while the cage is parked. Don't dirty the
	# whole cabin (including its collision bodies) to move just the slats.
	var at=cabin.position
	at.y=height
	if cabin.position!=at: cabin.position=at
	shutter.pose(opening)
	var drop=CENTER.y-height
	if depth.previous_drop==drop: return
	handwheel.rotation.z=-drop*PI
	depth.sync(drop)
	# Lid stays up while the cabin intersects ground, then closes over the hole.
	var fraction=clampf((2.55-drop)/.25,0,1)
	cover.rotation.z=float(cover.get_meta("open_angle"))*fraction

func restore():
	for entry in unlined:
		if not is_instance_valid(entry[0]): continue
		if entry[1]<0: entry[0].material_override=entry[2]
		else: entry[0].set_surface_override_material(entry[1],entry[2])
	unlined.clear()
	for stored in original_surfaces:
		if is_instance_valid(stored.node): stored.node.visible=stored.visible
		for body in stored.layers:
			if is_instance_valid(body): body.collision_layer=stored.layers[body]
	if is_instance_valid(original_cap): original_cap.position=cap_position
	for stored in original_shapes:
		if is_instance_valid(stored.node): stored.node.disabled=stored.disabled
	original_surfaces=[]; original_shapes=[]; original_cap=null; cabin=null; door=null; cover=null; handwheel=null; depth=null; root=null; shutter.release()

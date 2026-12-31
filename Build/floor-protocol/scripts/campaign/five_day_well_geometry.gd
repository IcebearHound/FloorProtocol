extends RefCounted
## The shaft, moving car and map cuts use the same service-well datum.
## All original map surfaces are restored when the five-day world is torn down.
const Cut=preload("res://scripts/campaign/vent_geometry_cut.gd")
const Library=preload("res://scripts/asset_library.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Sewer=preload("res://scripts/campaign/huaiyin_sewer_layout.gd")
const Hoist=preload("res://scripts/campaign/service_hoist.gd")
const Car=preload("res://scripts/campaign/brake_car.gd")
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Metro=preload("res://scripts/campaign/huaiyin_metro_layout.gd")
const LID_CLEAR_DROP=Car.HEIGHT+Hoist.LID_DEPTH+.021
var CENTER:
	get: return Space.point(c,"A02",Vector3(-20.4,.175,-27.93884))
var BANK:
	get: return -10.0 if Space.active(c) else -9.305532
var BOTTOM:
	get: return BANK+.025
var PARKED:
	get: return CENTER.y-Hoist.PARK_DROP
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
var original_batches={}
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

func bore(low: float,high: float) -> AABB:
	return AABB(c.ORIGIN+Vector3(CENTER.x-Hoist.HALF,low,CENTER.z-Hoist.HALF),Vector3(Hoist.BORE,high-low,Hoist.BORE))

func setup_steps(world) -> Array:
	c=world.c
	root=Node3D.new(); root.name="ServiceMaintenanceWell"; world.root.add_child(root)
	var steps=[]
	var vault=bore(BANK+Hoist.HEAD,CENTER.y)
	if Space.active(c):
		queue_cuts(steps,c.map.get_node("Underground/CompactV8Passages"),vault)
	else:
		steps.append(extend_legacy_branch.bind(vault))
	var opening=bore(-.4,.6)
	var ground=c.map.get_node("Ground")
	queue_cuts(steps,ground,opening)
	queue_cuts(steps,c.map.get_node("Buildings/A02"),opening)
	# Ground tiles below LevelPaving are instanced, not MeshInstance3Ds.
	# Cover both the full GL batch and the Forward+ spatial cells.
	for node in ground.find_children("*","MultiMeshInstance3D",true,false):
		var path=str(node.get_meta("spatial_chunk_source",str(c.map.get_path_to(node))))
		if not path.contains("Ground_") or not node.multimesh or not node.multimesh.mesh: continue
		if (node.global_transform*node.get_aabb()).intersects(opening): steps.append(cut_batch.bind(node,opening))
	steps.append(cut_paving.bind(opening)); steps.append(build_shaft); steps.append(build_cabin); steps.append(finish_setup)
	return steps

func queue_cuts(steps: Array,group: Node,opening: AABB):
	for mesh in group.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh and (mesh.global_transform*mesh.mesh.get_aabb()).intersects(opening):
			steps.append(replace_cut.bind(mesh,opening))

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
	build_landing()
	cover=Hoist.build(self)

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
	var light=OmniLight3D.new(); root.add_child(light)
	light.position=Vector3(CENTER.x,BANK+Hoist.HEAD+.06,CENTER.z+.91)
	light.light_color=Color("ffdcab"); light.light_energy=.9; light.omni_range=5

func extend_legacy_branch(vault: AABB):
	var branch=c.map.get_node("Underground/HouseBathroomBranches")
	original_cap=branch.get_node("ServiceEndWall_3"); cap_position=original_cap.position
	original_cap.position.x=-22.45
	for extension in preload("res://scripts/campaign/huaiyin_underground_grades.gd").well_extension(c.map,root,branch):
		for node in extension.find_children("*","Node",true,false): node.owner=null
		cut_mesh(extension,vault)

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

func cut_batch(node: MultiMeshInstance3D,hole: AABB):
	# Like the station cut, split just the affected axis-aligned tile(s).
	# Work on a private batch: the packed scene can back another live map.
	var source=node.multimesh
	var frame=Frame.relative(c.map,node)
	var inverse=frame.affine_inverse()
	var tile=source.mesh.get_aabb()
	hole.position-=c.ORIGIN
	var opening=Rect2(hole.position.x,hole.position.z,hole.size.x,hole.size.z)
	var pieces: Array[Transform3D]=[]
	var indices=PackedInt32Array()
	var changed=false
	var shown=0
	for i in source.instance_count:
		var at=source.get_instance_transform(i)
		var world=frame*at
		var bounds=world*tile
		var rect=Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)
		if not bounds.intersects(hole) or not rect.has_area():
			pieces.append(at); indices.append(i)
		else:
			changed=true
			for part in Metro.subtract(rect,opening):
				var scale_xz=Vector3(part.size.x/rect.size.x,1.,part.size.y/rect.size.y)
				var center=Vector3(part.get_center().x,bounds.get_center().y,part.get_center().y)
				var basis=Basis.from_scale(scale_xz)*world.basis
				pieces.append(inverse*Transform3D(basis,center-basis*tile.get_center()))
				indices.append(i)
		if i<source.visible_instance_count: shown=pieces.size()
	if not changed: return
	var batch=MultiMesh.new()
	batch.transform_format=source.transform_format; batch.mesh=source.mesh
	batch.custom_aabb=source.custom_aabb
	batch.use_colors=source.use_colors; batch.use_custom_data=source.use_custom_data
	batch.instance_count=pieces.size()
	if source.visible_instance_count>=0: batch.visible_instance_count=shown
	for i in pieces.size():
		batch.set_instance_transform(i,pieces[i])
		if batch.use_colors: batch.set_instance_color(i,source.get_instance_color(indices[i]))
		if batch.use_custom_data: batch.set_instance_custom_data(i,source.get_instance_custom_data(indices[i]))
	original_batches[node]={"mesh":source}
	# As with the metro cut, indices into the uncut city grid only apply
	# to the original resource, not the split replacement tiles.
	if node.has_meta("source_instance_indices"):
		original_batches[node].indices=node.get_meta("source_instance_indices")
		node.remove_meta("source_instance_indices")
	node.multimesh=batch

func cut_paving(hole: AABB):
	if not c.map.has_node("Ground/PavingCollision"): return
	for shape in c.map.get_node("Ground/PavingCollision").get_children():
		if not shape is CollisionShape3D or shape.disabled or not shape.shape is BoxShape3D: continue
		var bounds=shape.global_transform*AABB(-shape.shape.size*.5,shape.shape.size)
		if not bounds.intersects(hole): continue
		original_shapes.append({"node":shape,"disabled":shape.disabled}); shape.disabled=true
		var b=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
		var opening=Rect2(hole.position.x,hole.position.z,hole.size.x,hole.size.z)
		for rect in Metro.subtract(b,opening):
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

func build_landing():
	var deck=StaticBody3D.new(); deck.name="MaintenanceLanding"; root.add_child(deck)
	# In the compact alcove steel sits 2 mm above the concrete. In the
	# arched gallery it spans the open channel flush with both shoulders.
	var compact=Space.active(c)
	var size=Vector3(2.2,.06,2.4 if compact else 2*Sewer.SHOULDER)
	var plate=MeshInstance3D.new(); plate.name="SteelDeck"; deck.add_child(plate)
	var block=BoxMesh.new(); block.size=size
	var steel=StandardMaterial3D.new()
	steel.albedo_texture=preload("res://assets/fieldwork/old_zinc.png")
	steel.uv1_triplanar=true; steel.uv1_scale=Vector3.ONE*.6; steel.roughness=.72
	block.material=steel; plate.mesh=block
	plate.position=Vector3(CENTER.x,BANK-.03+(.002 if compact else 0.),CENTER.z)
	body_shape(deck,plate.position,size)

func build_cabin():
	cabin=AnimatableBody3D.new(); cabin.name="SinglePersonCabin"; cabin.sync_to_physics=false; cabin.collision_layer=1; cabin.collision_mask=2; root.add_child(cabin)
	Car.new().shell(self)
	door=shutter.construct(self)
	depth=preload("res://scripts/campaign/well_depth.gd").new(); cabin.add_child(depth); depth.build(self)
	cabin.position=Vector3(CENTER.x,PARKED,CENTER.z)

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
	# Clear the underside and reinforcing ribs before starting the swing.
	# Reversing travel at any point retraces the same safe arc.
	var fraction=1.-smoothstep(LID_CLEAR_DROP,Hoist.PARK_DROP,drop)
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
	for batch in original_batches:
		if not is_instance_valid(batch): continue
		var original=original_batches[batch]
		batch.multimesh=original.mesh
		if original.has("indices"): batch.set_meta("source_instance_indices",original.indices)
	original_batches.clear()
	for stored in original_shapes:
		if is_instance_valid(stored.node): stored.node.disabled=stored.disabled
	original_surfaces=[]; original_shapes=[]; original_cap=null; cabin=null; door=null; cover=null; handwheel=null; depth=null; root=null; shutter.release()

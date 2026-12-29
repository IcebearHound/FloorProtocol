extends RefCounted
## Finish the imported shop forecourt without moving the shop or its services.
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const STREET_Z=-60.9
const DOOR_Z=-73.65334
const FLOOR_Y=.697071
const PARKING_END=-71.34364
const WEST=.52047
const WEST_BED=WEST-.16
const EAST=24.94047
const KERB=EAST+.18
const SIDE_WALL=23.052
const RETURN_Z=-78.25
const STATION_X=-3.5
const WALL_X=-1.172
const TREES=28.1
const WALK=Paving.WALK

static func height_at(z: float) -> float:
	return lerpf(WALK,FLOOR_Y,clampf((z-STREET_Z)/(DOOR_Z-STREET_Z),0,1))

static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("shop_finish_revision"): return
	var shop=map.get_node("Buildings/B05")
	open_frontage(map,shop)
	var old=map.get_node_or_null("District/ShopEntryRamp")
	if old: old.free()
	var ground=Node3D.new(); ground.name="ShopForecourt"; map.get_node("Ground").add_child(ground)
	var paving=map.get_node("Ground/Sidewalks/SIDEWALK_2/ContinuousPaving").get_active_material(0)
	var walk=Paving.new()
	walk.along_z(WEST,EAST,DOOR_Z,PARKING_END,FLOOR_Y,height_at(PARKING_END))
	walk.along_z(EAST,KERB,DOOR_Z,STREET_Z,FLOOR_Y,WALK)
	# Insets of the two shop windows stop short of the doorway.
	walk.along_z(5.22,9.43,-73.866,DOOR_Z,FLOOR_Y,FLOOR_Y)
	walk.along_z(14.14,18.36,-73.884,DOOR_Z,FLOOR_Y,FLOOR_Y)
	walk.along_z(SIDE_WALL,KERB,RETURN_Z,DOOR_Z,WALK,FLOOR_Y)
	walk.along_z(30.65,30.83,-95.23,STREET_Z,WALK,WALK)
	walk.build(ground,"EntranceWalk",paving)
	station_walk(ground,paving)

	# Keep a level passage through the fuse box and gate. The tree bed, not
	# the parking bays or the alley floor, absorbs the crossfall.
	var lane=Paving.new()
	lane.along_z(30.83,35.2,-95.23,STREET_Z,WALK,WALK)
	lane.along_z(SIDE_WALL,TREES,-95.23,RETURN_Z,WALK,WALK)
	lane.along_z(WEST_BED,WEST,-95.23,RETURN_Z,WALK,WALK)
	lane.along_z(WEST,SIDE_WALL,-95.23,-91.606,WALK,WALK)
	lane.along_z(WALL_X,35.2,-96.53,-95.23,WALK,WALK)
	lane.along_z(WALL_X,35.2,-99,-96.53,Paving.BASE,WALK)
	lane.build(ground,"SideLane",map.get_node("Ground/Ground_ResidentialBrick").material_override)
	# The boundary wall itself stops above the raw lot. Continue the grade
	# under its foot and feather the outer edge into the station yard.
	var edge=Paving.new()
	edge.along_z(WALL_X,-.896,-95.23,RETURN_Z,WALK,WALK)
	edge.along_x(STATION_X,WALL_X,-96.53,RETURN_Z,Paving.BASE,WALK)
	edge.triangle(Vector3(STATION_X,Paving.BASE,-96.53),Vector3(WALL_X,Paving.BASE,-99),Vector3(WALL_X,WALK,-96.53))
	edge.build(ground,"WallFoot",map.get_node("Ground/Ground_ServiceConcrete").material_override)
	var bed=Paving.new()
	bed.along_z(-.896,WEST_BED,-95.23,RETURN_Z,WALK,WALK)
	bed.along_z(TREES,30.65,-95.23,STREET_Z,WALK,WALK)
	for end in [STREET_Z,RETURN_Z]:
		var n=minf(DOOR_Z,end); var s=maxf(DOOR_Z,end)
		var a=FLOOR_Y if n==DOOR_Z else WALK
		var b=FLOOR_Y if s==DOOR_Z else WALK
		bed.ribbon(Vector3(KERB,a,n),Vector3(TREES,WALK,n),Vector3(TREES,WALK,s),Vector3(KERB,b,s),8)
	bed.build(ground,"PlantingShoulder",map.get_node("Ground/Ground_Lawn").material_override)
	var soil=TriangleMesh.new(); soil.create_from_faces(bed.faces)
	reshape(map,shop.get_node("Parking_lot"),soil)
	Paving.lap_support(map,shop.get_node("Parking_lot"))
	reshape(map,shop.get_node("Tiles"),soil)
	Paving.lap_support(map,shop.get_node("Tiles"))
	reshape(map,shop.get_node("Grass"),soil)
	reshape(map,shop.get_node("Plants"),soil)
	reshape(map,shop.get_node("Rug_002"),soil)
	reshape(map,shop.get_node("Rug_003"),soil)
	reshape(map,shop.get_node("Rug_004"),soil)
	for child in shop.get_children():
		if str(child.name).begins_with("Dry_leaves"): reshape(map,child,soil)
	freezer_glass(shop)
	map.set_meta("shop_finish_revision",4)

static func open_frontage(map: Node3D,shop: Node3D):
	# The storefront divider and the rear service wall are one L-shaped
	# asset. Pull back only its free end, including the brick and coping UVs;
	# the alley, end cap and gate remain intact.
	shop.get_node("guard_rails").free()
	var wall=shop.get_node("Wall")
	var pose=Frame.relative(map,wall); var inverse=pose.affine_inverse()
	var front=(pose*wall.get_aabb()).end.z
	var mesh=ArrayMesh.new()
	for s in wall.mesh.get_surface_count():
		var arrays=wall.mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		for i in vertices.size():
			var at=pose*vertices[i]
			if at.z<=RETURN_Z: continue
			# Only the long faces have another vertex on the same rail.
			for j in vertices.size():
				var rear=pose*vertices[j]
				if rear.z>=RETURN_Z or normals[i].dot(normals[j])<.99: continue
				if absf(at.x-rear.x)>.001 or absf(at.y-rear.y)>.001: continue
				uv[i]=uv[i].lerp(uv[j],inverse_lerp(at.z,rear.z,RETURN_Z))
				break
			at.z=RETURN_Z
			vertices[i]=inverse*at
		arrays[Mesh.ARRAY_VERTEX]=vertices; arrays[Mesh.ARRAY_TEX_UV]=uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(s,wall.mesh.surface_get_material(s))
	wall.mesh=mesh
	Paving.align_support(map,wall,{},{front:RETURN_Z})

static func station_walk(ground: Node3D,paving: Material):
	# Start exactly on the remaining wall foot, then follow each change of
	# pitch on the station and parking sides. Nothing sits over the stairs.
	var walk=Paving.new()
	var west=Vector3(STATION_X,-.15,-74)
	var east=Vector3(WEST,lerpf(WALK,FLOOR_Y,inverse_lerp(RETURN_Z,DOOR_Z,-74)),-74)
	var mid=west.lerp(east,inverse_lerp(STATION_X,WEST,WALL_X))
	var foot=Vector3(WALL_X,WALK,RETURN_Z)
	walk.ribbon(Vector3(STATION_X,Paving.BASE,RETURN_Z),foot,mid,west,8)
	walk.ribbon(foot,Vector3(WEST,WALK,RETURN_Z),east,mid,8)
	for z in [DOOR_Z,-63.4,STREET_Z]:
		var left=Vector3(STATION_X,WALK if z==STREET_Z else -.15,z)
		var right=Vector3(WEST,height_at(z),z)
		walk.ribbon(west,east,right,left,ceili((z-west.z)/.5))
		west=left; east=right
	Paving.lap_support(ground,walk.build(ground,"StationWalk",paving))

static func reshape(map: Node3D,node: MeshInstance3D,soil: TriangleMesh):
	var pose=Frame.relative(map,node); var mesh=ArrayMesh.new()
	var planting=node.name in [&"Grass",&"Plants"]
	for s in node.mesh.get_surface_count():
		var arrays=node.mesh.surface_get_arrays(s); var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var roots={}
		if node.name=="Tiles":
			# The interior floor also contains two remnants of the old
			# divider footing. Do not lift those fragments into the passage.
			var floor_faces=PackedInt32Array()
			var source: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			for i in range(0,source.size(),3):
				if (pose*vertices[source[i]]).y>.6: floor_faces.append_array(source.slice(i,i+3))
			arrays[Mesh.ARRAY_INDEX]=floor_faces
		if planting:
			var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for i in vertices.size(): indices.append(i)
			# Each imported card is two triangles sharing opposite corners.
			# Shrink about the base of the tuft in all axes, not just height.
			for i in range(0,indices.size(),3):
				var low=Vector3.ONE*INF; var high=-low
				for j in 3:
					var p=pose*vertices[indices[i+j]]
					low=low.min(p); high=high.max(p)
				var root=(low+high)*.5; root.y=low.y
				for j in 3: roots[indices[i+j]]=root
			var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			normals.fill(Vector3.UP); arrays[Mesh.ARRAY_NORMAL]=normals
		for i in vertices.size():
			var at=pose*vertices[i]
			match str(node.name):
				"Tiles":
					at.y=FLOOR_Y
					if absf(at.z-DOOR_Z)<.01: at.z=DOOR_Z
				"Parking_lot":
					# Preserve the authored bay UVs; stretch the front row to
					# the walk instead of inserting a second, bevelled strip.
					if absf(at.x-WEST)<.01: at.x=WEST
					if absf(at.x-EAST)<.01: at.x=EAST
					at.z=PARKING_END if at.z<pose.origin.z else STREET_Z
					at.y=height_at(at.z)
				"Rug_002","Rug_003","Rug_004":
					# Six millimetres of matting, not two extra stair treads.
					at.y=height_at(at.z)+(at.y-FLOOR_Y)*.18
				"Grass","Plants":
					var center: Vector3=roots[i]
					if node.name=="Grass":
						at=center+(at-center)*.30
						at.x+=3.1
					else:
						# Keep each tuft intact in the remaining rear bed.
						at=center+(at-center)*.64
						at.x+=clampf(center.x,-.55,0)-center.x
						at.z+=remap(center.z,-94.1,-61.9,-94.1,RETURN_Z-.65)-center.z
					var support=soil.intersect_segment(Vector3(at.x,1,at.z),Vector3(at.x,0,at.z))
					at.y+=support.position.y-center.y-.008
				_:
					at=pose.origin+(at-pose.origin)*.42
					at.y=WALK+.004
			vertices[i]=at
		arrays[Mesh.ARRAY_VERTEX]=vertices
		var surface=ArrayMesh.new(); surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var st=SurfaceTool.new(); st.create_from(surface,0)
		var material=node.get_active_material(s)
		if planting:
			# Double-sided cards are authored as pairs. Cull their backs and
			# trim the diffuse fringe instead of drawing dark intersecting Xs.
			material=material.duplicate()
			material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold=.30; material.cull_mode=BaseMaterial3D.CULL_BACK
			material.roughness=1; material.metallic_specular=0; material.normal_enabled=false
			material.albedo_color=Color(.72,.76,.65)
			node.set_surface_override_material(s,material)
		else: st.generate_normals()
		st.set_material(material); st.commit(mesh)
	# Author in metres, not in the import's 100x scale. The old baked bodies
	# are in a different frame; decorative leaves and grass need no collider.
	for body in node.find_children("*","StaticBody3D",true,false): body.free()
	node.transform=Frame.relative(map,node.get_parent()).affine_inverse()
	node.mesh=mesh
	if planting: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node.name in [&"Parking_lot",&"Tiles"]: node.create_trimesh_collision()
	node.set_meta("shop_ground_conformed",true)

static func freezer_glass(shop: Node3D):
	for name in ["IceCream_Refrigerator_Door","IceCream_Refrigerator_Door_01"]:
		var node=shop.get_node(name)
		for s in node.mesh.get_surface_count():
			var source=node.get_active_material(s)
			if not source is StandardMaterial3D or source.resource_name!="Glass": continue
			var glass=source.duplicate(); glass.resource_name="Freezer clear glass"
			glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.albedo_color=Color(.80,.91,.94,.14); glass.roughness=.12; glass.metallic=0
			glass.cull_mode=BaseMaterial3D.CULL_DISABLED
			node.set_surface_override_material(s,glass)

static func prepare_navigation(map: Node3D):
	# Standalone shop previews and the full district share the same grades.
	if map.has_meta("shop_finish_revision"):
		preload("res://scripts/campaign/huaiyin_street_grades.gd").prepare_navigation(map)

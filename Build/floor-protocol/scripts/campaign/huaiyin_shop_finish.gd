extends RefCounted
## Finish the imported shop forecourt without moving the shop or its services.
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const STREET_Z=-60.9
const DOOR_Z=-73.65334
const FLOOR_Y=.697071
const PARKING_END=-71.34364
static func height_at(z: float) -> float:
	return lerpf(.15,FLOOR_Y,clampf((z-STREET_Z)/(DOOR_Z-STREET_Z),0,1))
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("shop_finish_revision"): return
	var shop=map.get_node("Buildings/B05")
	var parking=shop.get_node("Parking_lot")
	reshape(map,parking,false)
	reshape(map,shop.get_node("Grass"),true)
	reshape(map,shop.get_node("Rug_003"),false,true)
	var old=map.get_node_or_null("District/ShopEntryRamp")
	if old: old.free()
	var ground=Node3D.new(); ground.name="ShopForecourt"; map.get_node("Ground").add_child(ground)
	var paving=map.get_node("Ground/Sidewalks/SIDEWALK_2/ContinuousPaving").get_active_material(0)
	# Close the full-width gap, including the right-hand corner in the report.
	strip(ground,"EntranceWalk",.52047,24.94047,DOOR_Z,PARKING_END,paving)
	strip(ground,"StreetJoin",.52047,24.94047,-61.30364,STREET_Z,paving)
	# A planted shoulder connects the exposed parking edge to the lower site.
	var soil=StandardMaterial3D.new(); soil.albedo_color=Color("555847"); soil.roughness=1
	strip(ground,"PlantingShoulder",24.94047,28.8,DOOR_Z,STREET_Z,soil,true)
	# Return down the side of the building; do not end the new walk in a cliff.
	quad_mesh(ground,"CornerReturn",[Vector3(23.1721,-.16,DOOR_Z-4),Vector3(24.94047,-.16,DOOR_Z-4),Vector3(24.94047,FLOOR_Y,DOOR_Z),Vector3(23.1721,FLOOR_Y,DOOR_Z)],paving)
	quad_mesh(ground,"CornerShoulder",[Vector3(24.94047,-.16,DOOR_Z-4),Vector3(28.8,-.16,DOOR_Z-4),Vector3(28.8,-.16,DOOR_Z),Vector3(24.94047,FLOOR_Y,DOOR_Z)],soil)
	freezer_glass(shop)
	map.set_meta("shop_finish_revision",1)
static func reshape(map: Node3D,node: MeshInstance3D,grass: bool,rug: bool=false):
	var pose=Frame.relative(map,node); var inverse=pose.affine_inverse(); var mesh=ArrayMesh.new()
	for s in node.mesh.get_surface_count():
		var arrays=node.mesh.surface_get_arrays(s); var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var roots={}; var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		if grass:
			if indices.is_empty():
				for i in vertices.size(): indices.append(i)
			for i in range(0,indices.size(),3):
				var low=INF
				for j in 3: low=minf(low,(pose*vertices[indices[i+j]]).y)
				for j in 3:
					var index=indices[i+j]; roots[index]=minf(float(roots.get(index,INF)),low)
		for i in vertices.size():
			var at=pose*vertices[i]
			var offset=at.y-FLOOR_Y if rug else 0.0
			at.y=height_at(at.z)+(maxf(0,at.y-float(roots[i]))*.30-.008 if grass else offset)
			vertices[i]=inverse*at
		arrays[Mesh.ARRAY_VERTEX]=vertices
		var surface=ArrayMesh.new(); surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var st=SurfaceTool.new(); st.create_from(surface,0); st.generate_normals()
		st.set_material(node.get_active_material(s)); st.commit(mesh)
	node.mesh=mesh
	# Collider coordinates may be baked in the parent frame. Rebuild in mesh space.
	for body in node.find_children("*","StaticBody3D",true,false): body.free()
	if not grass: node.create_trimesh_collision()
	node.set_meta("shop_ground_conformed",true)
static func strip(parent: Node3D,label: String,x0: float,x1: float,z0: float,z1: float,material: Material,shoulder: bool=false):
	var a=Vector3(x0,height_at(z0),z0); var b=Vector3(x1,-.16 if shoulder else height_at(z0),z0)
	var c=Vector3(x1,-.16 if shoulder else height_at(z1),z1); var d=Vector3(x0,height_at(z1),z1)
	quad_mesh(parent,label,[a,b,c,d],material)
static func quad_mesh(parent: Node3D,label: String,points: Array,material: Material):
	var a: Vector3=points[0]; var b: Vector3=points[1]; var c: Vector3=points[2]; var d: Vector3=points[3]
	var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad in [[a,b,c,d],[a,a*Vector3(1,0,1)+Vector3(0,-.18,0),b*Vector3(1,0,1)+Vector3(0,-.18,0),b],[b,b*Vector3(1,0,1)+Vector3(0,-.18,0),c*Vector3(1,0,1)+Vector3(0,-.18,0),c],[c,c*Vector3(1,0,1)+Vector3(0,-.18,0),d*Vector3(1,0,1)+Vector3(0,-.18,0),d]]:
		for i in [0,1,2,0,2,3]: st.set_uv(Vector2(quad[i].x,quad[i].z)*.5); st.add_vertex(quad[i])
	st.generate_normals(); st.set_material(material)
	var node=MeshInstance3D.new(); node.name=label; node.mesh=st.commit(); parent.add_child(node); node.create_trimesh_collision()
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
	if not map.has_meta("shop_finish_revision"): return
	var region=map.get_node("Navigation")
	if region.navigation_mesh.has_meta("shop_finish_revision"): return
	# Keep the district topology and door links; fit existing forecourt routes
	# to the repaired grade using the bake's four-centimetre surface clearance.
	var nav=region.navigation_mesh.duplicate(); var vertices=nav.vertices
	for i in vertices.size():
		var at=vertices[i]
		if at.x>=.52047 and at.x<=24.94047 and at.z>=DOOR_Z and at.z<=STREET_Z and at.y>=-.3 and at.y<1.0:
			at.y=height_at(at.z)+.04; vertices[i]=at
	nav.vertices=vertices; nav.set_meta("shop_finish_revision",1); region.navigation_mesh=nav

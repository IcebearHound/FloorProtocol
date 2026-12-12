extends RefCounted
## Collision follows solid geometry; alpha-cut foliage is decoration.
static func apply(map: Node3D):
	if map.has_meta("passage_repairs"): return
	var result={"plants":0,"trees":0,"garage_floors":0,"soil_degenerate_faces":0,"house_fences":0}
	for mesh in map.find_children("*","MeshInstance3D",true,false):
		var key=str(mesh.name).to_lower()
		if key.begins_with("plants_flowers") or key.begins_with("natureplants") or key=="flowers" or key.begins_with("flowers_") or key=="grass" or (key.begins_with("grass_") and not key.begins_with("grass_soil")) or key=="bush" or key.begins_with("bush_") or key.begins_with("hedges"):
			result.plants+=remove_collision(mesh)
	for house_key in ["A02","A03"]:
		var house=map.get_node("Buildings/"+house_key)
		# Remove the authored boundary mesh together with its child colliders.
		var fence=house.get_node_or_null("Fence_003")
		if fence:
			fence.free(); result.house_fences+=1
		# The imported lawn contains collapsed triangles along its garage cutout.
		# Keep the original terrain and holes, but omit zero-area collision faces.
		for collider in house.get_node("grass_soil").find_children("*","CollisionShape3D",true,false):
			if not collider.shape is ConcavePolygonShape3D: continue
			var source=collider.shape.get_faces(); var clean=PackedVector3Array()
			for i in range(0,source.size(),3):
				var ab=source[i+1]-source[i]; var ac=source[i+2]-source[i]
				var longest=maxf(ab.length(),maxf(ac.length(),(source[i+2]-source[i+1]).length()))
				if longest<.0005 or ab.cross(ac).length()/longest<.0005:
					result.soil_degenerate_faces+=1; continue
				clean.append_array(PackedVector3Array([source[i],source[i+1],source[i+2]]))
			var repaired=collider.shape.duplicate(); repaired.set_faces(clean); collider.shape=repaired
		for mesh in house.get_children():
			if not mesh is MeshInstance3D or not mesh.mesh: continue
			if str(mesh.name).begins_with("Tree"):
				remove_collision(mesh)
				var faces=PackedVector3Array()
				for surface in mesh.mesh.get_surface_count():
					var material=mesh.mesh.surface_get_material(surface)
					# The small multi-stem shrubs contain only foliage cards.
					if material.resource_name=="Tree": continue
					var arrays=mesh.mesh.surface_get_arrays(surface)
					var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
					var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
					var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
					for i in range(0,indices.size(),3):
						var a=indices[i]; var b=indices[i+1]; var d=indices[i+2]
						# Crown quads cover the full texture width. The model's
						# actual trunk/branches use narrow, opaque bark UVs.
						if maxf(uv[a].x,maxf(uv[b].x,uv[d].x))-minf(uv[a].x,minf(uv[b].x,uv[d].x))>.8: continue
						for index in [a,b,d]: faces.append(mesh.transform*vertices[index])
				if not faces.is_empty():
					var shape=ConcavePolygonShape3D.new(); shape.set_faces(faces); shape.backface_collision=true
					add_shape(house,str(mesh.name)+"_TrunkCollision",shape,Transform3D.IDENTITY)
				result.trees+=1
		# The thin imported driveway side triangles produce metre-scale
		# penetration recovery at their shared garage edge. Use its solid slab.
		var floor_mesh=house.get_node("ConcreteBare")
		var bounds: AABB=floor_mesh.transform*floor_mesh.mesh.get_aabb()
		remove_collision(floor_mesh)
		var slab=BoxShape3D.new(); slab.size=bounds.size
		add_shape(house,"GarageFloorCollision",slab,Transform3D(Basis.IDENTITY,bounds.get_center()))
		result.garage_floors+=1
	map.set_meta("passage_repairs",result)
static func remove_collision(mesh: Node) -> int:
	var removed=0
	for body in mesh.find_children("*","StaticBody3D",true,false):
		body.collision_layer=0; body.collision_mask=0
		body.get_parent().remove_child(body); body.queue_free(); removed+=1
	return removed
static func add_shape(parent: Node3D,key: String,shape: Shape3D,pose: Transform3D):
	var body=StaticBody3D.new(); body.name=key; parent.add_child(body); body.transform=pose
	var collider=CollisionShape3D.new(); collider.shape=shape; body.add_child(collider)

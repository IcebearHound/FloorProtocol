extends RefCounted
## Replace only the standing slab's coplanar triangle contacts with one box.
## Geometry outside the measured slab, including walls/rail slopes, survives.
static func split(poly: Array,axis: int,bound: float,sign_: float) -> Array:
	var inside=[]; var outside=[]
	for i in poly.size():
		var a: Vector3=poly[i]; var b: Vector3=poly[(i+1)%poly.size()]
		var da=(a[axis]-bound)*sign_; var db=(b[axis]-bound)*sign_
		(inside if da>=0 else outside).append(a)
		if (da>=0)!=(db>=0):
			var at=a.lerp(b,da/(da-db)); inside.append(at); outside.append(at)
	return [inside,outside]
static func replace(mesh: MeshInstance3D,box: AABB) -> Array:
	var records=[]
	for node in mesh.find_children("*","CollisionShape3D",true,false):
		if not node.shape is ConcavePolygonShape3D: continue
		var original=node.shape; var source: PackedVector3Array=original.get_faces()
		var faces=PackedVector3Array(); var pose: Transform3D=node.global_transform; var inverse=pose.affine_inverse(); var changed=false
		for i in range(0,source.size(),3):
			var poly=[pose*source[i],pose*source[i+1],pose*source[i+2]]; var fragments=[]
			for axis in 3:
				for side in 2:
					if poly.size()<3: break
					var parts=split(poly,axis,box.position[axis] if side==0 else box.end[axis],1.0 if side==0 else -1.0)
					poly=parts[0]
					if parts[1].size()>=3: fragments.append(parts[1])
			if poly.size()>=3: changed=true
			for fragment in fragments:
				for j in range(1,fragment.size()-1):
					for at in [fragment[0],fragment[j],fragment[j+1]]: faces.append(inverse*at)
		if not changed: continue
		var shape=ConcavePolygonShape3D.new(); shape.backface_collision=original.backface_collision; shape.set_faces(faces)
		records.append([node,original]); node.shape=shape
	return records
static func restore(records: Array):
	for record in records:
		if is_instance_valid(record[0]): record[0].shape=record[1]

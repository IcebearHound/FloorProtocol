extends RefCounted
## Close the outside corners left by the survey's 20 cm sampling grid.
## Work on actual cuts, not plan indices: the latter also locate openings
## on the evacuation drawing and must stay on the original centrelines.
const HALF_STEP=.1001

static func fit(parent: Node3D):
	var ends=[]
	for wall in parent.get_children():
		if not wall.has_meta("wall_segment"): continue
		# Both segment_wall and the annex cutter emit wall / plinth pairs.
		var trim=parent.get_node("Skirting_"+str(wall.name).trim_prefix("Wall_")) if str(wall.name).begins_with("Wall_") else parent.get_child(wall.get_index()+1)
		var axis=wall.basis.x
		if absf(axis.x)>.001 and absf(axis.z)>.001: continue
		for side in [-1.,1.]:
			var out: Vector3=axis*side
			var tip=wall.position+out*(wall.mesh.size.x*.5)
			ends.append({"point":tip,"out":out,"wall":wall,"trim":trim,"open":true})
	ends.sort_custom(func(a,b): return a.point.x<b.point.x)
	var corners=[]
	for i in ends.size():
		var a=ends[i]
		for j in range(i+1,ends.size()):
			var b=ends[j]
			var gap: Vector3=b.point-a.point
			if gap.x>HALF_STEP: break
			if absf(gap.z)>HALF_STEP or absf(gap.y)>.001 or a.wall==b.wall: continue
			var dot=a.out.dot(b.out)
			if dot<-.999 and gap.length()<.001:
				# A continuation (including tiny survey offcuts) is not
				# a free end. Never extend through it into a T junction.
				a.open=false
				b.open=false
			elif absf(dot)<.001:
				corners.append([a,b])
	for pair in corners:
		var a=pair[0]
		var b=pair[1]
		if not a.open or not b.open: continue
		# Run the shorter piece through; butt the longer one against
		# its inside face. The 22 cm plinth overhangs the 18 cm wall.
		if a.wall.mesh.size.x>b.wall.mesh.size.x:
			a=pair[1]
			b=pair[0]
		var corner=a.point+a.out*(b.point-a.point).dot(a.out)
		for layer in ["wall","trim"]:
			resize(a[layer],a.out,corner+a.out*b[layer].mesh.size.z*.5)
			resize(b[layer],b.out,corner-b.out*a[layer].mesh.size.z*.5)
		a.open=false
		b.open=false

static func resize(part: MeshInstance3D,out: Vector3,tip: Vector3):
	var amount=(tip-part.position).dot(out)-part.mesh.size.x*.5
	if absf(amount)<.00001: return
	part.position+=out*(amount*.5)
	var box: BoxMesh=part.mesh.duplicate()
	box.size.x+=amount
	part.mesh=box
	if part.has_meta("wall_segment"):
		var col: CollisionShape3D=part.get_child(0).get_child(0)
		col.shape=col.shape.duplicate()
		col.shape.size=box.size

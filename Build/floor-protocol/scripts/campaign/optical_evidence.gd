extends RefCounted
## Saved clips use JPEG coordinates only. A live target is projected from
## its own optical camera, never the player's view or the thumbnail.
const SIZE=Vector2(384,216)

# "release" still shows someone outside under the rising shutter. "garage"
# is captured as a visitor crosses the threshold; "inner" is an empty lens.
static func entry_index(rows: Array) -> int:
	for i in rows.size():
		var row=rows[i]
		if row.get("camera")!="garage" or row.get("phase")!="garage" or str(row.get("jpeg","")).is_empty(): continue
		if not row.has("subjects") or usable(row,false): return i
	return -1

static func recordable(s: Dictionary) -> bool:
	# Older saves without an identifiable crossing retain the full-clip route.
	return entry_index(s.frames)>=0 or (s.inner_broken and s.frames.size()>=3)

static func entry_sample(s: Dictionary,at: float) -> bool:
	var index=entry_index(s.frames)
	if index<0 or not s.frames[index].has("at") or not is_finite(at): return false
	# Allow for decimal serialization of the exposure clock, not another frame.
	var start=float(s.frames[index].at)
	return at>=start-.000001 and at<=float(s.get("crossing_until",start))+.000001

# A manual hit belongs to a specific visible person. A later arrival
# cannot inherit the first person's crossing or a previous exit attempt.
static func inside(s: Dictionary,actor: Dictionary,at: float) -> bool:
	return at>=float(actor.get("entered_at",INF))-.000001 and at<=float(s.get("stairs_epoch",INF))

static func exited(actor: Dictionary,at: float) -> bool:
	return actor.get("crossed_exit",false) and at>=float(actor.get("crossed_at",INF))-.000001

static func project(view: SubViewport,actors: Dictionary,keys: Array,boxes: Array=[]) -> Array:
	var camera=view.get_node("OpticalCamera") as Camera3D
	var points=[]
	for key in keys:
		var body=actors.get(key)
		if not is_instance_valid(body) or not body.is_visible_in_tree(): continue
		var chest=body.global_position+Vector3.UP*1.07
		if not camera.is_position_in_frustum(chest): continue
		# One shoulder can be visible beside the porch post even when the
		# coarse building collider clips the centre of the coat.
		var side=camera.global_basis.x*.22
		if not (visible_to(camera,chest) or visible_to(camera,chest-side) or visible_to(camera,chest+side)): continue
		var at=camera.unproject_position(chest)*SIZE/Vector2(view.size)
		points.append([clampi(roundi(at.x),0,383),clampi(roundi(at.y),0,215)])
		var box=project_box(camera,body.global_position,Vector2(view.size))
		# Keep the save JSON-native. Each rectangle and chest point belong
		# to the same person in this exposure, even after the actor leaves.
		var start=(box.position*SIZE).floor()
		var end=(box.end*SIZE).ceil()
		boxes.append([int(start.x),int(start.y),int(end.x-start.x),int(end.y-start.y)])
	return points

static func visible_to(camera: Camera3D,at: Vector3) -> bool:
	var origin=camera.global_position
	var ray=PhysicsRayQueryParameters3D.create(origin,at,1)
	var space=camera.get_world_3d().direct_space_state
	# The installed camera looks through two colliders at its own mounting
	# point. Keep all other walls, doors and posts in the optical test.
	for i in 3:
		var hit=space.intersect_ray(ray)
		if hit.is_empty(): return true
		if origin.distance_to(hit.position)>.32 or hit.collider.get_parent().name not in ["Glass_007","Window_frame_004"]: return false
		var excluded=ray.exclude; excluded.append(hit.rid); ray.exclude=excluded
	return false

# Normalized to the video, not the whole (possibly letterboxed) control.
# The ceiling lens looks almost straight down, so include body depth too.
static func visitor_box(view: SubViewport,body: Node3D) -> Rect2:
	if not is_instance_valid(view) or not is_instance_valid(body) or not body.is_visible_in_tree(): return Rect2()
	var eye=view.get_node_or_null("OpticalCamera") as Camera3D
	if not is_instance_valid(eye): return Rect2()
	var feet=body.global_position
	var chest=feet+Vector3.UP*1.07
	var right=eye.global_basis.x
	var seen=false
	for point in [chest,feet+Vector3.UP*1.62,chest-right*.22,chest+right*.22]:
		if eye.is_position_in_frustum(point) and visible_to(eye,point):
			seen=true
			break
	if not seen: return Rect2()
	return project_box(eye,feet,Vector2(view.size))

static func project_box(eye: Camera3D,feet: Vector3,pixels: Vector2) -> Rect2:
	var right=eye.global_basis.x
	var depth=right.cross(Vector3.UP)
	var bounds=Rect2(eye.unproject_position(feet+Vector3.UP*1.07),Vector2.ZERO)
	for x in [-.35,.35]:
		for z in [-.27,.27]:
			var base=feet+right*x+depth*z
			bounds=bounds.expand(eye.unproject_position(base))
			bounds=bounds.expand(eye.unproject_position(base+Vector3.UP*1.9))
	return Rect2(bounds.position/pixels,bounds.size/pixels).intersection(Rect2(0,0,1,1))

# Older stills have only measured chest positions. Use their original
# aim tolerance, not an inferred position from today's 3D scene.
static func still_boxes(row: Dictionary,group: bool) -> Array:
	var points=row.get("subjects",[])
	var saved=row.get("boxes",[])
	var result=[]
	var radius=Vector2(13,27) if group else Vector2(21,39)
	for i in points.size():
		var p=Vector2(points[i][0],points[i][1])
		var box=Rect2(p-radius,2.*radius)
		if i<saved.size() and saved[i].size()==4:
			var b=saved[i]
			box=Rect2(b[0],b[1],b[2],b[3])
		result.append(box.intersection(Rect2(Vector2.ZERO,SIZE)))
	return result

static func hit_box(boxes: Array,at: Vector2) -> int:
	var nearest=-1
	var distance=INF
	for i in boxes.size():
		if not boxes[i].has_point(at): continue
		var d=at.distance_squared_to(boxes[i].get_center())
		if d<distance: nearest=i; distance=d
	return nearest

static func point(mark: Array) -> Vector2:
	return Vector2(mark[1],mark[2])

static func focus(row: Dictionary) -> Vector2:
	var at=Vector2.ZERO
	var points=row.get("subjects",[])
	for p in points: at+=Vector2(p[0],p[1])
	return at/maxi(1,points.size())

static func matches(row: Dictionary,at: Vector2,group: bool) -> bool:
	var points=row.get("subjects",[])
	if group and points.size()!=3: return false
	if not group and row.get("phase","") not in ["approach","shutter","release","garage"]: return false
	if not Rect2(Vector2.ZERO,SIZE).has_point(at): return false
	for p in points:
		# Allow aiming at a head or the coat as well as the projected torso.
		var gap=(at-Vector2(p[0],p[1]))/(Vector2(17,27) if group else Vector2(21,39))
		if gap.length_squared()<=1: return true
	return false

static func distinct(a: Dictionary,b: Dictionary,group: bool) -> bool:
	if group: return focus(a).distance_to(focus(b))>=16
	return a.get("camera","")!=b.get("camera","")

static func possible(rows: Array,group: bool) -> bool:
	for i in rows.size():
		var a=rows[i]
		if not usable(a,group): continue
		for j in range(i):
			if usable(rows[j],group) and distinct(a,rows[j],group): return true
	return false

static func usable(row: Dictionary,group: bool) -> bool:
	var points=row.get("subjects",[])
	return not points.is_empty() and matches(row,Vector2(points[0][0],points[0][1]),group)

static func encode(pair: Array) -> String:
	return "%d:%d:%d:%d:%d:%d"%(pair[0]+pair[1])

static func validate(rows: Array,encoded: String,group: bool) -> Array:
	if encoded.length()>25: return []
	var fields=encoded.split(":")
	if fields.size()!=6: return []
	for value in fields:
		if value.length()>3 or not value.is_valid_int(): return []
	var pair=[]
	for i in [0,3]:
		var index=int(fields[i])
		if index<0 or index>=rows.size(): return []
		var mark=[index,int(fields[i+1]),int(fields[i+2])]
		var row=rows[index]
		if str(row.get("jpeg","")).is_empty() or not matches(row,point(mark),group): return []
		pair.append(mark)
	if not distinct(rows[pair[0][0]],rows[pair[1][0]],group): return []
	if pair[0][0]>pair[1][0]: pair.reverse()
	return pair

extends RefCounted
## Point at the real print, not the interaction volume or a fixed screen slot.
## The pin carries no clue text; only the original surface can supply it.
const INK=Color("101718f5")
const GOLD=Color("ffd184")
const WHITE=Color("fff2d9")

static func project(canvas: Control,camera: Camera3D,face: Node3D,eye: CollisionObject3D=null) -> Vector2:
	if not is_instance_valid(face) or not face.is_visible_in_tree() or not camera.current: return Vector2.INF
	var surface=face.get_parent() if face is Marker3D else face
	if not surface is VisualInstance3D or (surface.layers&camera.cull_mask)==0: return Vector2.INF
	var at=face.global_position
	if not camera.is_position_in_frustum(at): return Vector2.INF
	var toward=camera.global_position-at
	if face.global_basis.z.normalized().dot(toward.normalized())<(.7 if face is Marker3D else .46): return Vector2.INF
	var ray=PhysicsRayQueryParameters3D.create(camera.global_position,at,9)
	if eye: ray.exclude=[eye.get_rid()]
	if not camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return Vector2.INF
	var local=canvas.get_global_transform_with_canvas().affine_inverse()
	var center=local*camera.unproject_position(at)
	# Follow the folded top edge even during the lens travel. A handset's
	# number marker inherits the device's model scale, not metres.
	var up=face.global_basis.y*.106 if face.has_meta("paper_waybill") else face.global_basis.y.normalized()*.091
	var edge=local*camera.unproject_position(at+up)
	var pin=Vector2(center.x,minf(edge.y,center.y-12.)-34.).round()
	if not Rect2(Vector2.ZERO,canvas.size).grow(-35.).has_point(pin): return Vector2.INF
	return pin

static func tag(pin: Vector2,words: String) -> Rect2:
	return Rect2(pin+Vector2(19,-16),Vector2(20+words.length()*18,32))

static func paint(canvas: Control,pin: Vector2,words: String,hot: bool,close:=false):
	var outline=GOLD if hot else WHITE
	var ink=INK if hot else GOLD
	var box=tag(pin,words)
	canvas.draw_rect(box,INK)
	canvas.draw_string(canvas.get_theme_default_font(),box.position+Vector2(0,22),words,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,18,outline)
	canvas.draw_colored_polygon(PackedVector2Array([pin+Vector2(-7,16),pin+Vector2(7,16),pin+Vector2(0,26)]),GOLD)
	canvas.draw_circle(pin,22.,INK,true,-1,true)
	canvas.draw_circle(pin,18.,GOLD if hot else INK,true,-1,true)
	canvas.draw_arc(pin,18.,0,TAU,48,outline,1.8,true)
	var glass=pin-Vector2(2,2)
	canvas.draw_arc(glass,8.,0,TAU,32,ink,2.,true)
	canvas.draw_line(glass+Vector2(5,5),glass+Vector2(12,12),ink,3.,true)
	canvas.draw_line(glass-Vector2(4,0),glass+Vector2(4,0),ink,1.8,true)
	if not close: canvas.draw_line(glass-Vector2(0,4),glass+Vector2(0,4),ink,1.8,true)

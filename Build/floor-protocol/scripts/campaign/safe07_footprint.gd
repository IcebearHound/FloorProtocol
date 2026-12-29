extends RefCounted
## Read the same solid geometry a character collides with. Coordinates in
## the two buildings are local metres, never campaign-world coordinates.
const INK={"wall":Color("a1baae"),"seat":Color("436763"),"counter":Color("668984")}

static func scan(root: Node3D) -> Array:
	var details=[]
	if not is_instance_valid(root): return details
	for piece in root.find_children("*","CollisionShape3D",true,false):
		if not piece.has_meta("safe07_plan"): continue
		var extent=piece.shape.size
		var box=root.global_transform.affine_inverse()*piece.global_transform*AABB(-extent*.5,extent)
		details.append([Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z),piece.get_meta("safe07_plan")])
	return details

static func draw(canvas: Control,details: Array,origin: Vector2,scale_m: float):
	for row in details:
		if row[2]!="wall" and scale_m<8.: continue
		var rect=Rect2(origin+row[0]*scale_m,(row[1]*scale_m).max(Vector2(1.6,1.6)))
		canvas.draw_rect(rect,INK[row[2]])
		if row[2]=="seat" and scale_m>15.:
			canvas.draw_rect(rect,INK.wall,false,1.)

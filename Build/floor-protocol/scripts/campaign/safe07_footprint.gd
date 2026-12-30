extends RefCounted
## Read the same solid geometry a character collides with. Coordinates in
## the two buildings are local metres, never campaign-world coordinates.
const INK={"wall":Color("aebed3"),"seat":Color("495f86"),"counter":Color("7288b1")}

static func scan(root: Node3D) -> Array:
	var details=[]
	if not is_instance_valid(root): return details
	var frame=root.global_transform.affine_inverse()
	for piece in root.find_children("*","CollisionShape3D",true,false):
		if not piece.has_meta("safe07_plan"): continue
		var extent: Vector3
		if piece.shape is CylinderShape3D:
			var diameter=piece.shape.radius*2.
			extent=Vector3(diameter,piece.shape.height,diameter)
		elif piece.shape is BoxShape3D: extent=piece.shape.size
		else: continue
		var box=frame*piece.global_transform*AABB(-extent*.5,extent)
		details.append([Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z),piece.get_meta("safe07_plan")])
	return details

static func tank(canvas: Control,at: Vector2,r: float):
	canvas.draw_circle(at,r,Color("182b4b"),true,-1.,true)
	canvas.draw_arc(at,r,0.,TAU,36,INK.wall,1.4,true)
	canvas.draw_circle(at,r*.65,Color("376399"),true,-1.,true)
	canvas.draw_arc(at,r*.65,0.,TAU,32,INK.wall,1.,true)
	for i in 6:
		var v=Vector2.UP.rotated(i*TAU/6.)
		canvas.draw_line(at+v*r*.12,at+v.rotated(.24)*r*.49,INK.wall,1.4,true)

static func draw(canvas: Control,details: Array,origin: Vector2,scale_m: float):
	for row in details:
		if row[2] in ["seat","counter"] and scale_m<8.: continue
		var rect=Rect2(origin+row[0]*scale_m,(row[1]*scale_m).max(Vector2(1.6,1.6)))
		if row[2]=="switchroom": continue # enamel and switchblock in safe07_terrace_key
		if row[2]=="vessel":
			tank(canvas,rect.get_center(),rect.size.x*.5)
			continue
		if row[2]=="conveyor":
			canvas.draw_rect(rect,Color("1f3253"))
			canvas.draw_rect(rect,INK.wall,false,1.,true)
			for i in range(1,7):
				var a=rect.position+Vector2(0.,i*rect.size.y/7.)
				canvas.draw_line(a,a+Vector2.RIGHT*rect.size.x,INK.counter,1.,true)
			continue
		if row[2] in ["well","machine"]:
			if row[2]=="well":
				canvas.draw_arc(rect.get_center(),rect.size.x*.91,PI/8.,TAU+PI/8.,9,INK.counter,1.5,true)
			canvas.draw_rect(rect,Color("132440"))
			canvas.draw_rect(rect,INK.wall,false,1.2,true)
			if row[2]=="machine":
				for i in 3:
					var axis=rect.get_center()+Vector2((i-1)*rect.size.x/3.,0.)
					canvas.draw_arc(axis,rect.size.y*.29,0.,TAU,16,INK.wall,1.,true)
			continue
		canvas.draw_rect(rect,INK[row[2]])
		if row[2]=="seat" and scale_m>15.:
			canvas.draw_rect(rect,INK.wall,false,1.)

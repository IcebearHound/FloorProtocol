extends RefCounted
## The moving spools sample the two actual hubs in the photographed master.
const SHELL="res://assets/last_bell/cassette.png"
const Serif=preload("res://assets/fonts/汇文明朝体.otf")

static func cassette(canvas: CanvasItem,shell: Texture2D,rect: Rect2,turn: float):
	canvas.draw_texture_rect(shell,Rect2(rect.position+Vector2(3,8),rect.size),false,Color("08091c9f"))
	canvas.draw_texture_rect(shell,rect,false)
	for x in [.282,.718]:
		var hub=Vector2(x,.463)
		var ring=PackedVector2Array()
		var uv=PackedVector2Array()
		for i in 48:
			var point=Vector2.RIGHT.rotated(TAU*i/48.)*rect.size.x*.071
			ring.append(point)
			uv.append(hub+point/rect.size)
		canvas.draw_set_transform(rect.position+hub*rect.size,turn)
		canvas.draw_colored_polygon(ring,Color.WHITE,uv,shell)
	canvas.draw_set_transform(Vector2.ZERO)
	if rect.size.x>250:
		canvas.draw_set_transform(rect.position+rect.size*Vector2(.123,.224),-.029)
		canvas.draw_string(Serif,Vector2.ZERO,"夏禾　／　备用绕组",HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(rect.size.x*.042),Color("372045"))
		canvas.draw_set_transform(Vector2.ZERO)

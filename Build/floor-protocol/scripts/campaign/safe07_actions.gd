extends RefCounted
## Removable keys, not a keyboard prompt permanently baked into a sign.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const STOCK=preload("res://assets/safe07/printing/actions.png")
const CAPS=preload("res://assets/safe07/printing/caps.png")
const CAP_NAMES=["1","2","E","Esc","A","B","RT","Menu","View"]
const CHOICES=["在碗底画圈","退餐，拿走票","那不是我","票还在我手里","挂断","退开"]
const SKIP=6
const SKIP_PAD=7
const PLAY=8
const STILL=9
const PENDING=10
const PAPER=11

static func plate(index: int) -> Rect2i:
	return Press.tile([0,627,1254],[0,209,418,627,836,1037,1254],index)

static func show_print(canvas: CanvasItem,box: Rect2,index: int,tint: Color=Color.WHITE):
	canvas.draw_texture_rect_region(STOCK,box,Rect2(plate(index)),tint)

static func keycap(canvas: CanvasItem,box: Rect2,key: String,tint: Color):
	var cuts=[0,418,836,1254]
	if key.begins_with("View·"):
		keycap(canvas,Rect2(box.position-Vector2(4,3),box.size*.8),"View",tint)
		box=Rect2(box.position+box.size*.33,box.size*.77)
		key=key.right(1)
	var clip=Press.tile(cuts,cuts,CAP_NAMES.find(key))
	canvas.draw_texture_rect_region(CAPS,box,Rect2(clip),tint)

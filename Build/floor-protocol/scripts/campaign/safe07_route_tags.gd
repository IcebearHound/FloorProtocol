extends RefCounted
## Room headings on the phone and the two scales on the survey sheet.
## The number on a bunk stays separate: it is assigned per guest.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Rooms=preload("res://scripts/campaign/safe07_reception_print.gd")
const STOCK=preload("res://assets/safe07/printing/route_tags.png")
const BEDS=preload("res://assets/safe07/printing/reception/tokens.png")
const ROWS=[0,176,351,524,676,822,968,1110,1254]
const TAGS=[
	"接待台","医务台","配餐台","餐桌","七号梯","寝室门","东侧医务门禁","入口值守台",
	"西寝室","东寝室","交接区","寝室","待登记","未领腕带","5 m","2 m"
]

static func region(title: String) -> Rect2:
	return Rect2(Press.tile([0,627,1254],ROWS,TAGS.find(title)))

static func tag(canvas: CanvasItem,box: Rect2,title: String):
	canvas.draw_texture_rect_region(STOCK,box,region(title))

static func emblem(canvas: CanvasItem,center: Vector2,title: String,width: float,tint: Color):
	var cell=region(title)
	var icon=Rect2(cell.position.x+23.,cell.get_center().y-60.,128.,120.)
	var box=Rect2((center-Vector2.ONE*width*.5).round(),Vector2.ONE*width)
	canvas.draw_texture_rect_region(STOCK,box,icon,tint)

static func insert(parent: Control,sheet: Texture2D,span: Vector2) -> TextureRect:
	var item=TextureRect.new()
	var crop=AtlasTexture.new()
	crop.atlas=sheet
	crop.filter_clip=true
	item.texture=crop
	item.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.custom_minimum_size=span
	item.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

static func destination(parent: Control) -> Callable:
	var sign=insert(parent,STOCK,Vector2(148,39))
	var bunk=insert(parent,BEDS,Vector2(54,39))
	return func(title: String):
		if sign.accessibility_name==title: return
		var room=title.get_slice(" · ",0)
		sign.accessibility_name=title
		sign.custom_minimum_size.x=205 if room.length()>4 else 148
		(sign.texture as AtlasTexture).region=region(room)
		bunk.visible=title!=room
		if bunk.visible:
			var index=int(title.get_slice(" · ",1).get_slice(" ",0))-1
			(bunk.texture as AtlasTexture).region=Rect2(Rooms.bedside(index))

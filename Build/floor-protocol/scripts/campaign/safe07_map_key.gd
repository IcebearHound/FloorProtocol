extends RefCounted
## The two survey sheets use the same physical metre, key and direction of
## travel. A corridor and a locked service bay should read differently even
## before their names have been printed.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Tags=preload("res://scripts/campaign/safe07_route_tags.gd")
const Signs=preload("res://scripts/campaign/safe07_signs.gd")
const KEY=preload("res://assets/safe07/printing/map_key.png")
const HALL_ART=preload("res://assets/safe07/printing/map_hall.png")
const PLANT_ART=preload("res://assets/safe07/printing/map_facility.png")
const DETAIL_ART=preload("res://assets/safe07/printing/map_detail.png")
const ANNEX_ART=preload("res://assets/safe07/printing/annex.png")
const CUTS=[0,158,314,471,628,785,940,1098,1254]
const HALL=[
	"西寝室","东寝室","盥洗","更衣","七号梯","候车","行李","休息",
	"值守","接待登记","医务检查","配餐间","门禁","餐桌","转运廊","调卷"
]
const PLANT=[
	"循环泵房","密集库","医务","配电","办公区","隔离病区","档案室","设备",
	"接待处","休息室","安保","观察厅","电梯","核验","开关柜","装卸廊"
]
const DETAIL=[
	"留观","回执","监控","清点","茶水","机组","封存","交收",
	"出库","诊疗","人事","护理","一室","二室","缓冲","泵组"
]
const Ink=preload("res://scripts/registry_skin.gd")
const PAPER=Color("eff2f6")
const GROUND=Color("0e1c34")
const FLOOR=Color("243a5d")
const PASSAGE=Color("344e77")
const STAFF=Color("192943")
const DIM=Color("b3c6df")
const GOLD=Color("ffc04b")
const AQUA=Color("75c8ff")
const ALERT=Color("ff8268")
const LEAF=Color("d2ba90")
const OPEN=Color("6aaaf3")
const BORDER=Color("526d94")

# Only the legends are printed. Survey geometry, the true north reference,
# route, moving door leaves, rescuers and metres are live on both maps.
static var keys={}

static func _static_init():
	for set_data in [[HALL,HALL_ART],[PLANT,PLANT_ART],[DETAIL,DETAIL_ART]]:
		for i in set_data[0].size():
			keys[set_data[0][i]]=[set_data[1],Rect2(Press.tile([0,627,1254],CUTS,i))]
	for i in Signs.NEW_WINGS.size():
		keys[Signs.NEW_WINGS[i]]=[ANNEX_ART,Rect2(Press.strip(Signs.ANNEX,i+3))]

static func caption(canvas: Control,bounds: Rect2,title: String,tint: Color=Color.WHITE):
	var label=keys[title]
	canvas.draw_texture_rect_region(label[0],bounds,label[1],tint)

static func custody_tag(canvas: Control,bounds: Rect2,tint: Color=Color.WHITE):
	canvas.draw_texture_rect_region(KEY,bounds,Rect2(2,629,622,622),tint)

static func key_badge(row: Control,player: bool):
	var crop=AtlasTexture.new()
	crop.atlas=KEY
	crop.region=Rect2(629,630,623,281) if player else Rect2(629,916,623,334)
	crop.filter_clip=true
	var badge=TextureRect.new()
	badge.texture=crop
	badge.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	badge.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	badge.custom_minimum_size=Vector2(104 if player else 88,43)
	badge.accessibility_name="你的位置" if player else "目的地"
	badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(badge)

static func grid(canvas: Control,origin: Vector2,m: float):
	var dims=m*(1. if m>=15. else 5.)
	if dims<=0.: return
	for i in range(floori(-origin.x/dims),ceili((canvas.size.x-origin.x)/dims)):
		var x=roundf(origin.x+i*dims)
		canvas.draw_line(Vector2(x,0),Vector2(x,canvas.size.y),Color("90b1dd21" if i%5==0 else "90b1dd10"))
	for i in range(floori(-origin.y/dims),ceili((canvas.size.y-origin.y)/dims)):
		var y=roundf(origin.y+i*dims)
		canvas.draw_line(Vector2(0,y),Vector2(canvas.size.x,y),Color("90b1dd21" if i%5==0 else "90b1dd10"))

# Chevrons are spaced on the paper, independent of how many pathfinder
# samples happen to be in the current corridor. Don't put one on a turn.
static func route(canvas: Control,path: PackedVector2Array):
	if path.size()<2: return
	canvas.draw_polyline(path,Color("081021ee"),6.6,true)
	canvas.draw_polyline(path,GOLD,3.1,true)
	var next=44.
	for i in range(1,path.size()):
		var step=path[i]-path[i-1]
		var length=step.length()
		if length<.01: continue
		var v=step/length
		while next<=length:
			var at=path[i-1]+v*next
			if i<path.size()-1 or length-next>18.:
				var leg=v.orthogonal()*4.4
				canvas.draw_polyline(PackedVector2Array([at-v*5.6-leg,at,at-v*5.6+leg]),GOLD,2.3,true)
			next+=65.
		next-=length

static func ally(canvas: Control,at: Vector2,p,caption: bool):
	var tint=ALERT if p.downed else Color("b5cff8")
	canvas.draw_circle(at,8.,GROUND,true,-1.,true)
	canvas.draw_circle(at,5.,tint,true,-1.,true)
	if caption:
		var who=str(p.name_tag).left(8)
		canvas.draw_string_outline(Ink.BODY,at-Vector2(80,12),who,HORIZONTAL_ALIGNMENT_CENTER,160,16,4,GROUND)
		canvas.draw_string(Ink.BODY,at-Vector2(80,12),who,HORIZONTAL_ALIGNMENT_CENTER,160,16,tint)

static func compass_pointer(canvas: Control,at: Vector2,v: Vector2):
	canvas.draw_circle(at,15.,Color(GROUND,.93),true,-1.,true)
	canvas.draw_arc(at,15.5,0.,TAU,44,Color(AQUA,.75),1.4,true)
	canvas.draw_colored_polygon(PackedVector2Array([at+v*12.5,at+v.rotated(2.45)*10,at-v*4,at+v.rotated(-2.45)*10]),AQUA)

static func legend(canvas: Control,upper: bool,m: float,units: int):
	canvas.draw_texture_rect_region(KEY,Rect2(6,6,69,69),Rect2(2 if upper else 629,2,622,622))
	var length=m*units
	var y=canvas.size.y-21.
	Tags.tag(canvas,Rect2(12,y-31,78,23),"%d m"%units)
	canvas.draw_line(Vector2(18,y),Vector2(18+length,y),GROUND,4.5,true)
	canvas.draw_line(Vector2(18,y),Vector2(18+length,y),DIM,1.65,true)
	for x in [18,18+length]:
		canvas.draw_line(Vector2(x,y-4),Vector2(x,y+4),DIM,1.65,true)
	canvas.draw_rect(Rect2(Vector2.ONE,canvas.size-Vector2(2,2)),BORDER,false,1.)

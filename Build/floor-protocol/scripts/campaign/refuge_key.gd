extends "res://scripts/field_key.gd"
## Enamel faces at the bathroom case and radio. The name, shortcut and
## changing state stay on the control; only the physical face is printed.
const STOCK=["乡村面包","饮水","备用电池","维修材料","医疗包","便携电源","旧检修图纸","铭牌拓印","医疗图示卡","检修工具箱","收音机","01 卫生间"]
const CASE=["避难储备","合上","存入","装箱","封箱","离开","移开视线","抄下通行信息","加速等待","停止加速","一起等待","重听"]
const RADIO=["白天通告","切回有线","收听新通告","先前记录","重播原片","停止回放","电视回放","接夏禾","查看原文","收起原文","播放","停止"]
const COMPARE=["撤离时间","进站核验","通信设备","白天电视","楼内有线"]
static var faces: Dictionary={}
var fitted:=Vector2.ZERO

static func plate(words: String) -> AtlasTexture:
	if not faces.has(words):
		if words in STOCK:
			cut(STOCK,preload("res://assets/fieldwork/refuge/stock_tabs.png"),Vector2(1536,1024),[23,196,370,540,702,855,1011])
		elif words in CASE:
			cut(CASE,preload("res://assets/fieldwork/refuge/refuge_keys.png"),Vector2(1254,1254),[15,234,448,657,860,1056,1250])
		elif words in RADIO:
			cut(RADIO,preload("res://assets/fieldwork/refuge/receiver_keys.png"),Vector2(1254,1254),[12,242,466,675,875,1065,1244])
		else:
			assert(words in COMPARE,"Missing console legend: "+words)
			cut(COMPARE,preload("res://assets/fieldwork/refuge/comparison_keys.png"),Vector2(1024,1536),[53,346,650,945,1231,1503],1,46)
	return faces[words]

static func cut(names: Array,sheet: Texture2D,extent: Vector2,rows: Array,columns:=2,inset:=0):
	# The import size cap can downsample the original. Scale both UV axes
	# from the source, including the uneven gutters between castings.
	var ratio:=sheet.get_size()/extent
	var pitch:=extent.x/float(columns)
	for i in names.size():
		var row:=floori(float(i)/columns)
		var tile:=AtlasTexture.new()
		tile.atlas=sheet; tile.filter_clip=true
		var at:=Vector2((i%columns)*pitch+inset,rows[row])
		var span:=Vector2(pitch-2*inset,rows[row+1]-rows[row])
		tile.region=Rect2(at*ratio,span*ratio)
		faces[names[i]]=tile

func rename_verb(verb: String):
	if caption==verb: return
	caption=verb; accessibility_name=caption
	if fitted!=Vector2.ZERO:
		custom_minimum_size=fitted
	else:
		var face_width:=98. if verb.length()<=2 else 158. if verb.length()>4 else 140.
		custom_minimum_size=Vector2(key_width()+8.+face_width,54)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()

func _draw():
	var hot=not disabled and (has_focus() or is_hovered())
	var box:=Rect2(Vector2.ZERO,size)
	if not legend.is_empty():
		var width:=62. if legend=="Enter" else key_width()
		draw_binding(Rect2(0,(size.y-32)*.5,width,32),hot)
		box.position.x=width+8.; box.size.x-=box.position.x
	var face:=plate(caption)
	var height:=minf(box.size.y,box.size.x*face.get_height()/float(face.get_width()))
	box.position.y=(box.size.y-height)*.5+(2. if is_pressed() else -1. if hot else 0.)
	box.size.y=height
	draw_texture_rect(face,box,false,Color("787f88") if disabled else Color.WHITE if hot else Color("e8e7e3"))
	if hot: draw_line(Vector2(box.position.x,size.y),size,ink,2.,true)

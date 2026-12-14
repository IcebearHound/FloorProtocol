extends "res://scripts/campaign/field_hardware.gd"
## Fixed enamel signs belong to the scene, not the player's compass. The
## glyphs use the same depth test and local transform as the original type.
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const CAPTIONS={
	"槐荫里站·北街入口":"metro","↑地铁检修通道":"metro","↑站厅·出口":"stairs","槐荫里站\n应急集合点":"bus",
	"地下检修间":"tools","备件·工具":"tools","槐荫公寓·住户入口":"apartment","槐荫驿站·收发入口":"parcel",
	"今日营业\n饮水配送/店内收银":"shop","推门·门卫值守":"door","保安值守·遇险求助":"guard","社区宠物照护/阿岚":"dog",
	"槐荫社区医院HUAIYINHOSPITAL":"medical","2F门诊·诊疗":"medical","3F住院·留观":"bed","楼梯STAIRS":"stairs",
	"楼梯/STAIRS":"stairs","槐荫公寓\n电梯·楼梯↑":"lift","饮水点/WATER\n请节约用水":"water",
	"西寝室":"bed","东寝室":"bed","公共餐厅":"meal","接待登记":"register","医务检查":"medical",
	"07/西寝室":"bed","07/东寝室":"bed","静默更衣柜":"lock","出楼档案":"archive",
	"07/夜班接待":"register","07/来访登记":"register","收款窗口":"payment","↑便利店20m":"shop",
	"←黄线核验区":"register","登车←":"metro","登车↑":"metro","检修区/07":"tools",
	"01/接待登记":"register","02/医务检查":"medical","03/集中配餐":"meal","医务门禁/独立记录":"lock",
	"电梯前厅":"lift","员工通道":"route","夜班接待":"register","安保值守室":"guard","员工休息室":"bed","设备仓":"parcel",
	"八角观察厅":"cctv","授权档案室":"archive","身份待核验室":"person","备用配电室":"power","医务冷链室":"medical",
	"废弃办公区":"archive","隔离病区":"bed","密集档案库":"archive","循环泵房":"water","夜间来访登记":"register",
	"06医务室":"medical","07休息室":"bed","08设备间":"tools","末班车/南出口":"metro"
}
# Left and right as seen from inside the compound. Each reverse face
# identifies the entrance rather than sending the player back out.
const GATES={
	"G-N":["NORTH GATE",0.,["laundry","洗衣店","Laundry"],["metro","地铁站","Metro"]],
	"G-S":["SOUTH GATE",PI,["bus","公交站","Bus Stop"],["parcel","槐荫驿站","Parcel Station"]],
	"G-W":["WEST GATE",0.,["fuel","加油站","Filling Station"],["medical","社区医院","Hospital"]],
	"G-E":["EAST GATE",PI,["camp","房车营地","RV Park"],["park","街角公园","Park"]]
}

static func emblem(parent: Node3D,at: Vector3,kind: String,height: float,tint: Color) -> Sprite3D:
	var mark=Sprite3D.new()
	mark.name="WayfindingIcon"
	mark.texture=Signs.icon(kind)
	mark.pixel_size=height/mark.texture.get_width()
	mark.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.modulate=tint
	mark.position=at
	mark.double_sided=false
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mark)
	return mark

static func letter(label: Label3D):
	if label.has_node("WayfindingIcon") or not label.font: return
	var text=label.text.replace(" ","").strip_edges()
	var kind=CAPTIONS.get(text,"")
	if text.ends_with("电梯/LIFT"): kind="lift"
	elif text.ends_with("/槐荫公寓") or text.begins_with("楼层索引/"): kind="apartment"
	elif text.begins_with("病房") or text.begins_with("留观室"): kind="bed"
	elif text.begins_with("诊室") or text.begins_with("检查室") or text.begins_with("换药室") or text.begins_with("处置室"): kind="medical"
	elif label.name=="Lettering" and text.length()==3 and text.is_valid_int(): kind="door"
	elif label.name=="Lettering" and ("楼梯" in text or "F→" in text or "下楼" in text): kind="stairs"
	if kind.is_empty(): return
	# Keep the overall width fixed: door numbers and the lift fascia are
	# mounted in narrow frames. Never move a physical target or its parent.
	var width=label.font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,-1,label.font_size).x
	var side=label.font_size*1.15
	var reserved=side*1.26
	if width<=0: return
	if text=="槐荫里站·北街入口": label.pixel_size*=1.32
	elif text in ["2F门诊·诊疗","3F住院·留观","楼梯STAIRS"]: label.pixel_size*=1.26
	elif text in ["西寝室","东寝室","公共餐厅","接待登记","医务检查","03/集中配餐"]: label.pixel_size*=1.12
	elif text in ["←黄线核验区","登车←","登车↑","检修区/07","07/西寝室","07/东寝室","收款窗口"]: label.pixel_size*=.97
	elif label.name=="Lettering" and text.is_valid_int():
		# The brass room-number tiles have room either side of the digits.
		label.pixel_size*=.86
	else: label.pixel_size*=width/(width+reserved)
	label.offset.x+=reserved*.5
	var mark=emblem(label,Vector3(-(width+reserved-side)*.5*label.pixel_size,0,.001),kind,side*label.pixel_size,label.modulate)
	mark.shaded=label.shaded
	mark.layers=label.layers
	mark.visibility_range_end=label.visibility_range_end

static func street(map: Node3D):
	if map.has_meta("street_signs") or map.get_meta("layout_revision","")!="huaiyin-v6": return
	map.set_meta("street_signs",true)
	for label in map.find_children("*","Label3D",true,false): letter(label)

static func passage(parent: Node3D,at: Vector3,width: float,metro: bool) -> Node3D:
	# Two fixed lintels straddle the moving grille. Only the approach face
	# names the onward direction; from the far side this is a return sign.
	var sign=new()
	sign.name="PassageDirectory"
	parent.add_child(sign)
	sign.position=at
	if not metro: sign.rotation.y=PI
	for side in [-1,1]:
		var face=sign.mount(sign,Vector3(0,0,.29*side),PI if side<0 else 0.)
		sign.plate(face,Vector3.ZERO,Vector3(width,.095,.105),CAST)
		sign.plate(face,Vector3(0,0,.059),Vector3(2.20,.434,.072),TRIM)
		sign.plate(face,Vector3(0,0,.096),Vector3(2.16,.40,.012),TEAL if metro else Color("793e23"))
		for x in [-1.,1.]:
			sign.plate(face,Vector3(x,0,.11),Vector3(.034,.034,.018),TRIM)
		var words="地铁方向 · 分隔闸" if metro else "市政方向 · 隔离栅"
		if side<0: words="地铁分隔闸" if metro else "市政隔离栅"
		emblem(face,Vector3(-.78 if side>0 else -.59,0,.108),"metro" if metro else "gate",.292,PAPER)
		sign.print_on(face,Vector3(.194 if side>0 else .112,0,.108),words,.182)
	return sign

static func gate(post: Node3D,key: String,side: int):
	var row=GATES[key]
	var sign=new()
	sign.name="StreetDirectory"
	post.add_child(sign)
	sign.rotation.y=row[1]
	var left=side<0 if row[1]==0. else side>0
	sign.directory(key,left,row[2] if left else row[3])

func directory(key: String,left: bool,place: Array):
	# The mast continues the fixed control box, never the moving scissor leaf.
	# Two bolted rails and a rolled rim carry a front and a return face.
	plate(self,Vector3(0,1.34,0),Vector3(.106,1.60,.106),CAST)
	for y in [0.65,1.47]:
		plate(self,Vector3(0,y,0),Vector3(.142,.074,.14),TRIM)
	var panel=mount(self,Vector3(0,2.12,0))
	plate(panel,Vector3.ZERO,Vector3(2.23,1.05,.124),TRIM)
	var enamel=plate(panel,Vector3.ZERO,Vector3(2.20,1.02,.131),Color("154440"))
	# A little reflected colour keeps the green enamel distinct from the
	# dark steel when the front of the post is in the building's shadow.
	var finish=enamel.material_override
	finish.emission_enabled=true
	finish.emission=Color("123532")
	finish.emission_energy_multiplier=.48
	plate(panel,Vector3(0,.16,0),Vector3(2.15,.018,.135),PAPER)
	for side in [-1,1]:
		for y in [-.436,.43]:
			plate(panel,Vector3(side*1.028,y,0),Vector3(.033,.033,.144),TRIM)
	var front=mount(panel,Vector3(0,0,.072))
	print_on(front,Vector3(-.56,.335,0),"槐荫里  "+Signs.GATES[key],.182)
	print_on(front,Vector3(.55,.33,0),GATES[key][0],.126,Color("c4dace"))
	var dir=-1 if left else 1
	var arrow=emblem(front,Vector3(.803*dir,-.166,0),"arrow",.395,GOLD)
	arrow.flip_h=left
	emblem(front,Vector3(-.79*dir,-.165,0),place[0],.378,PAPER)
	print_on(front,Vector3(0,-.092,0),place[1],.257)
	print_on(front,Vector3(0,-.338,0),place[2],.129,Color("c4dace"))
	var reverse=mount(panel,Vector3(0,0,-.072),PI)
	print_on(reverse,Vector3(0,.33,0),"槐  荫  里     /     HUAIYINLI",.159)
	emblem(reverse,Vector3(-.601,-.166,0),"gate",.398,PAPER)
	print_on(reverse,Vector3(.219,-.089,0),Signs.GATES[key],.277)
	print_on(reverse,Vector3(.219,-.342,0),GATES[key][0],.143,Color("c4dace"))

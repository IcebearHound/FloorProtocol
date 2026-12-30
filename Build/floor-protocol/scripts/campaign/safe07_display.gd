extends Node3D
## Backlit glass uses a complete photographed legend for each relay state.
## The serial and passenger count are struck separately from the live data.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const ROWS=[0,157,314,470,627,784,940,1097,1254]
const LEGENDS={
	"relay_text":[
		"请上前","等候","登记中","已登记","检查中","已检查","市电","跳闸",
		"供电","蓄能","合闸","缺相","待机","关门","已放行","收到"
	],
	"ticket_led":[
		"可呼叫","请交档","待交接","门禁失效","电梯断电","已到站","联锁跳脱","乘员超数",
		"走入轿厢","前往07","出楼档案","交接工单","备用配电/B","到站","即将关门","下行"
	],
	"cabin_led":[
		"07/内部转运","G/交接厅","07/下行","07/请进","07/调度","07/下行站台","07/交档","07/隔离区",
		"07/核验层","07地下设施","正在关门","即将下行","等候同伴","请进","07到站","请出梯"
	],
	"lift_led":[
		"↓01","上行01","↓02","上行02","↓03","上行03","↓04","上行04",
		"↓05","上行05","↓06","上行06","↓07","上行07","07","乘员"
	]
}
const SCREENS=[
	"待机\n仅限紧急呼叫","配餐口/通道03\n08:20收到录像","七号梯/已放行",
	"隔离区·在线","08:20\n新记录","08:20陈医生\n隔离区已签入"
]
const MEALS=["晚餐·本批12份","早餐·本批13份","早餐·12份撤1份"]
const LINES=["内线","来电","通话"]
# 07 is the car number. The surveyed B1 stop and recall messages are
# electronic legends, not floor numbers on the old 01..07 strip.
const LANDING=["B1/来访核验","B1/核验层","B1到站","来梯上行"]
static var frames={}

static func _static_init():
	for sheet in LEGENDS:
		var labels=LEGENDS[sheet]
		for i in labels.size():
			frames[labels[i]]=[sheet,Press.tile([0,627,1254],ROWS,i)]
	for i in SCREENS.size():
		frames[SCREENS[i]]=["screens",Press.tile([0,681,1362],[0,385,770,1155],i)]
	for i in MEALS.size():
		frames[MEALS[i]]=["service_led",Press.strip([0,273,546,819],i,1440)]
		frames[LINES[i]]=["service_led",Press.tile([0,480,960,1440],[819,1092],i)]

var face: MeshInstance3D
var number: Digits
var depth_glass: Label3D
var span: Vector2
var text: String="":
	set(value):
		if text==value: return
		text=value
		select_frame()
var modulate: Color=Color.WHITE:
	set(value):
		if modulate==value: return
		modulate=value
		if number: number.modulate=value
		if depth_glass: depth_glass.modulate=value
		if face: tint()

static func fit(host: Node3D,at: Vector3,size: Vector2,initial: String,color: Color):
	var panel=new()
	panel.position=at
	panel.span=size
	panel.modulate=color
	host.add_child(panel)
	panel.text=initial
	return panel

func tint():
	var coating=face.material_override as StandardMaterial3D
	coating.albedo_color=modulate
	coating.emission=modulate

func select_frame():
	var key=text.replace(" ","")
	var depth=key.begins_with("↓") and key.ends_with("m")
	var eta=key.ends_with("秒") and (key.begins_with("接驳梯") or key.begins_with("到站"))
	if depth or eta or key in LANDING:
		if number: number.hide()
		if face: face.hide()
		if not depth_glass:
			depth_glass=Label3D.new()
			depth_glass.name="ShaftGauge"
			depth_glass.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
			depth_glass.font_size=96
			depth_glass.outline_size=0
			depth_glass.position.z=.001
			depth_glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if face: depth_glass.layers=face.layers
			add_child(depth_glass)
		# The same glass changes from a short reading to a full stop name.
		var width=depth_glass.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,depth_glass.font_size).x
		depth_glass.pixel_size=minf(span.y/136.,span.x/maxf(426.,width*1.04))
		depth_glass.text=text
		depth_glass.modulate=modulate
		depth_glass.show()
		return
	if depth_glass: depth_glass.hide()
	var stamp=key.find("S-")
	var payload=""
	var offset=Vector3.ZERO
	var cap=span.y*.7
	if stamp>=0:
		payload=key.substr(stamp)
		key=key.left(stamp).strip_edges()
		if not key.is_empty(): # Lower window on the intercom after release.
			offset=Vector3(0,-span.y*.229,.002)
			cap=span.y*.17
	elif key.begins_with("乘员") and key.contains("/"):
		payload=key.trim_prefix("乘员")
		key="乘员"
		offset=Vector3(span.x*1.08,0,0)
		cap=span.y*.81
	if not payload.is_empty():
		if not number:
			number=Digits.put(self,offset,payload,cap,modulate)
			if face: number.layers=face.layers
		number.text=payload
		number.show()
	elif number: number.hide()
	if key.is_empty():
		if face: face.hide()
		return
	var frame=frames[key]
	if not face:
		face=Press.face(self,Vector3.ZERO,span,frame[0],frame[1],Basis.IDENTITY,1.03)
		tint()
	else:
		Press.change(face,frame[0],frame[1],1.03)
		face.show()

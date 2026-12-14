extends RefCounted
## Shared atmosphere font. Technical UI and ordinary dialogue retain the body font.
const FONT: Font = preload("res://assets/fonts/horror_font.tres")
## Authored sign roles are explicit, so cached scenes and generated scenes agree.
## Compact keys ignore decorative spaces while leaving operational labels alone.
const SCENE_SIGNS={
	"floor":["电梯前厅","员工通道","夜班接待","安保值守室","员工休息室","设备仓",
		"八角观察厅","授权档案室","身份待核验室","备用配电室","医务冷链室","废弃办公区",
		"隔离病区","密集档案库","循环泵房","低姿通行","夜间来访登记","请等待复核",
		"观察对象：空置","静默更衣柜","出楼档案","07/夜班接待","07/来访登记",
		"06医务室","07休息室","08设备间","MEDICAL","BREAKROOM","SUPPLIES",
		"07/ELEVATOR","07/RECEPTION","07/SECURITY","07/LOUNGE","07/SUPPLY","07/HUB",
		"07/ARCHIVE","07/HOLDING","07/POWER","07/MEDICAL","07/OFFICE","07/WARD",
		"07/DENSE","07/PUMP"],
	"metro":["末班车/南出口"],
	"registry":["槐荫里/夜间登记处","本层须知","FLOORPROTOCOL","先核验，再相信。",
		"灯还亮着。有人在等你。","入住登记","封存档案","联通同事","设备设置","身份档案",
		"末班时刻","离开本层","末班车\n23:17\n\n禁止滞留"],
}

static func is_scene_sign(text: String,kind: String) -> bool:
	var compact=text.replace("\r","").replace(" ","").strip_edges()
	if compact in SCENE_SIGNS.get(kind,[]): return true
	return kind=="metro" and compact.begins_with("候车须知\n")

static func apply_scene_signs(scene: Node,kind: String):
	# Applied once when an authored scene enters the tree, never during drawing.
	for label in scene.find_children("*","Label3D",true,false):
		if not is_scene_sign(label.text,kind): continue
		label.font=FONT
		if kind in ["floor","metro"]: preload("res://scripts/campaign/scene_wayfinding.gd").letter(label)

static func apply(control: Control):
	if control is RichTextLabel:
		for slot in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
			control.add_theme_font_override(slot, FONT)
	else:
		control.add_theme_font_override("font", FONT)

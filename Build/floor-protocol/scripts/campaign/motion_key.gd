extends TextureButton
## Printed faces share a single optically aligned atlas. The hit area and
## hover feedback are independent of the artwork and do not replace it.
const SHEET=preload("res://assets/fieldwork/motion_keys.png")
const FACES={
	"motion":[Rect2(70,42,1396,292),"运动物体识别"],
	"live":[Rect2(265,383,1007,258),"返回实时"],
	"previous":[Rect2(34,704,278,276),"上一帧  ←"],
	"play":[Rect2(336,704,277,276),"播放  Space"],
	"pause":[Rect2(635,704,278,276),"暂停  Space"],
	"next":[Rect2(933,704,274,276),"下一帧  →"],
	"close":[Rect2(1228,704,276,276),"关闭  Esc"]
}

func install(parent: Control,face: String,callback: Callable):
	name="Motion_"+face
	ignore_texture_size=true
	stretch_mode=STRETCH_KEEP_ASPECT_CENTERED
	size_flags_horizontal=SIZE_SHRINK_CENTER
	size_flags_vertical=SIZE_SHRINK_CENTER
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus_mode=FOCUS_NONE
	show_face(face)
	pressed.connect(callback)
	mouse_entered.connect(feedback)
	mouse_exited.connect(feedback)
	button_down.connect(feedback)
	button_up.connect(feedback)
	parent.add_child(self)

func show_face(face: String):
	var sheet=AtlasTexture.new()
	sheet.atlas=SHEET
	sheet.region=FACES[face][0]
	sheet.filter_clip=true
	texture_normal=sheet
	custom_minimum_size=Vector2(210,44) if face=="motion" else Vector2(164,42) if face=="live" else Vector2(44,44)
	tooltip_text=FACES[face][1]
	accessibility_name=tooltip_text

func feedback():
	self_modulate=Color(.69,.86,1.) if button_pressed else Color(1.21,1.29,1.34) if is_hovered() else Color.WHITE

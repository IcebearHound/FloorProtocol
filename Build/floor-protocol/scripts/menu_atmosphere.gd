extends Control
## Key legends sit outside the moving menu. V and E are also real mouse
## targets, so no interaction depends on finding a patch of bare wall.
const Visual=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
var actions: Array[Button]=[]
var row: Control
var back: Button
var version: Label
var directions: Label
var veil=ShaderMaterial.new()

var pad_legend: Control
var in_room=false

# These are real targets in cursor mode. Show the action, then the
# button under the cursor, never three conflicting "press A" captions.
class Legend extends Control:
	func _draw():
		var fg=Color("e0ded2")
		for cue in [[0.,"LS","移动光标"],[124.,"A","确认"]]:
			Pad.glyph(self,Rect2(cue[0],1,26,26),cue[1],fg)
			draw_string(Visual.BODY,Vector2(cue[0]+34,20),cue[2],HORIZONTAL_ALIGNMENT_LEFT,-1,16,fg)

class Keycap extends Button:
	var cap: String
	var caption: String
	func _draw():
		var color=Color("fff2d9") if is_hovered() else Color("d0cec1")
		var w=44. if cap.length()>1 else 26.
		var border=Color("ff936b") if is_hovered() else Color("abae9eaa")
		if is_hovered(): draw_rect(Rect2(1,8,w,25),Color("a32c1991"))
		if Pad.active:
			var at=Vector2(1.+w*.5,20.5)
			if cap=="Esc" or is_hovered():
				Pad.glyph(self,Rect2(at-Vector2(13,13),Vector2(26,26)),"B" if cap=="Esc" else "A",color,is_hovered())
			elif cap=="V":
				var eye=PackedVector2Array()
				for i in 24:
					var a=TAU*float(i)/23.
					eye.append(at+Vector2(12*cos(a),7*sin(a)*(.46+.54*absf(sin(a)))))
				draw_polyline(eye,color,1.6,true)
				draw_circle(at,3.6,color,true,-1.,true)
			elif cap=="E":
				draw_rect(Rect2(at-Vector2(11,10),Vector2(16,21)),color,false,1.6,true)
				draw_line(at+Vector2(-3,-10),at+Vector2(-3,11),color,1.3,true)
				for offset in [-1.,0.,1.]:
					draw_line(at+Vector2(8,offset*3),at+Vector2(13,offset*6),color,1.7,true)
			else:
				for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2.ONE,Vector2(-1,1)]:
					draw_polyline(PackedVector2Array([at+corner*Vector2(5,9),at+corner*Vector2(12,9),at+corner*Vector2(12,3)]),color,1.8,true)
		else:
			draw_rect(Rect2(1,8,w,25),border,false,1.15,true)
			draw_string(Visual.BODY,Vector2(1,26),cap,HORIZONTAL_ALIGNMENT_CENTER,w,15,color)
		draw_string(Visual.BODY,Vector2(w+12,26),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17,color)

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1440,900)
	var shade=ColorRect.new(); shade.size=size; shade.mouse_filter=MOUSE_FILTER_IGNORE
	veil.shader=preload("res://shaders/menu_atmosphere.gdshader")
	shade.material=veil; add_child(shade)

func build(stage):
	veil.set_shader_parameter("sheet",0.)
	row=Control.new(); row.mouse_filter=MOUSE_FILTER_IGNORE; row.z_index=2; add_child(row)
	_key(row,76,"V","环顾值班室",func(): stage.navigation.set_exploring(true))
	_key(row,229,"E","敲窗",func(): stage.choose("glass",stage.game.hud))
	_key(row,330,"F11","全屏",func():
		stage.game.display_settings.toggle(stage.get_window())
		stage.game.save_settings())
	back=_key(self,76,"Esc","返回菜单",func():
		if stage.drawer_inspecting: stage.set_drawer_inspection(false)
		else: stage.navigation.set_exploring(false))
	back.z_index=2
	directions=stage._label(self,"",Vector2(472,837),16,Color("c9c5b9"))
	directions.z_index=2
	pad_legend=Legend.new()
	pad_legend.name="PadGuide"
	pad_legend.position=Vector2(0,-3); pad_legend.size=Vector2(206,29)
	pad_legend.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pad_legend.accessibility_name="左摇杆移动光标，A 确认"
	directions.add_child(pad_legend)
	Pad.watch(legend)
	legend()
	version=stage._label(self,"v"+stage.game.VERSION,Vector2(850,839),14,Color("9da5a0"))

func _key(parent: Control,x: float,cap: String,caption: String,action: Callable) -> Button:
	var b=Keycap.new(); b.cap=cap; b.caption=caption
	b.name="Key_"+cap; b.position=Vector2(x,832)
	b.size=Vector2((63 if cap.length()>1 else 43)+17*caption.length(),42)
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND; b.focus_mode=FOCUS_NONE
	b.accessibility_name=caption
	for state in ["normal","hover","hover_pressed","pressed","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	parent.add_child(b); actions.append(b)
	b.pressed.connect(action)
	return b

func legend():
	pad_legend.visible=Pad.active
	directions.text="" if Pad.active else "方向键  选择     Enter  互动" if in_room else "↑ ↓  选择     Enter  确认"
	for b in actions: b.queue_redraw()

func explore(exploring: bool,openness: float):
	var ratio=1.6/get_viewport().get_visible_rect().size.aspect()
	veil.set_shader_parameter("rail",openness)
	version.scale.x=ratio
	directions.scale.x=ratio
	if in_room!=exploring:
		in_room=exploring
		legend()
	directions.position.x=76.+ratio*(187. if exploring else 396.)
	directions.modulate.a=1.-openness if exploring else openness
	row.scale.x=ratio; row.position.x=76.*(1.-ratio)
	back.scale.x=ratio
	row.visible=not exploring; row.modulate.a=openness
	back.visible=exploring; back.modulate.a=1.-openness

func contains(screen: Vector2) -> bool:
	for key in actions:
		if key.is_visible_in_tree() and key.get_global_rect().has_point(screen): return true
	return false

func drawer(open: bool):
	if not is_instance_valid(back): return
	back.caption="收起抽屉" if open else "返回菜单"
	back.accessibility_name=back.caption
	back.queue_redraw()

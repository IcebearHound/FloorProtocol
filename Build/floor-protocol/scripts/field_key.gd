extends Button
## One clickable verb and its real binding. Keep the action name on the
## button for assistive technology; its children only draw the key legend.
const Registry=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
var ink=Registry.WARM
var legend: String
var caption: String

func configure(key: String,verb: String,action: Callable,tint: Color=Registry.WARM):
	ink=tint; legend=key
	Pad.watch(queue_redraw)
	flat=true; mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	rename_verb(verb)
	pressed.connect(action)
	mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)

func rename_verb(verb: String):
	caption=verb; accessibility_name=caption
	custom_minimum_size=Vector2(ceilf(Registry.BODY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+key_width()+40,54)
	queue_redraw()

func key_width() -> float: return 54 if legend.length()>2 else 35

func _draw():
	var hot=has_focus() or is_hovered()
	var color=ink if hot else Registry.INK
	var k=Rect2(12,(size.y-32)*.5,key_width(),32)
	if hot: draw_rect(Rect2(Vector2.ZERO,size),Color(ink,.078))
	draw_binding(k,hot)
	draw_string(Registry.BODY,Vector2(k.end.x+12,size.y*.5+7),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19,color)

# Key glyphs change with the input device. The action face may instead be
# part of a physical console, without duplicating the cursor/pad rules.
func draw_binding(k: Rect2,hot: bool):
	draw_rect(k,ink if hot else Color("111719ed"))
	if not hot: draw_rect(k,Color(Registry.MUTED,.76),false,1.)
	var tone=Color("191918") if hot else Registry.INK
	if Pad.active and Pad.cursor:
		if hot:
			draw_circle(k.get_center(),12,tone,false,1.6,true)
			draw_string(Registry.INDEX,k.position+Vector2(0,23),"A",HORIZONTAL_ALIGNMENT_CENTER,k.size.x,19,tone)
		else:
			draw_circle(k.get_center(),4,Color(tone,.55),false,1.5,true)
	elif not Pad.draw(self,k,legend,tone,hot):
		draw_string(Registry.INDEX,k.position+Vector2(0,23),legend,HORIZONTAL_ALIGNMENT_CENTER,k.size.x,19,tone)

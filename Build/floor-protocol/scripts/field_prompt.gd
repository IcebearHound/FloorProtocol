extends Control
## One passive command in the world. No buttons in mouse-look mode.
const Ink=preload("res://scripts/registry_skin.gd")
const LIT=Color("#ffc388")
var text=""
var binding=""
var primary=false

static func key_width(key: String) -> float:
	if key=="鼠标左键": return 33.
	if key=="鼠标左键 / E": return 66.
	return maxf(33,ceilf(Ink.BODY.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+17)

static func width(key: String,verb: String) -> float:
	return ceilf(Ink.BODY.get_string_size(verb,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+key_width(key)+35

func configure(key: String,verb: String,first: bool):
	binding=key; text=verb; primary=first
	mouse_filter=Control.MOUSE_FILTER_IGNORE; focus_mode=Control.FOCUS_NONE
	custom_minimum_size=Vector2(width(key,verb),46)
	accessibility_name=key+"  "+verb

func _draw(): paint(self,Vector2.ZERO,binding,text,primary)

static func paint(surface: CanvasItem,at: Vector2,key: String,verb: String,lit=true,enabled=true):
	var tint=LIT if lit else Ink.INK
	var box=Rect2(at+Vector2(9,7),Vector2(key_width(key),32))
	surface.draw_rect(Rect2(at,Vector2(width(key,verb),46)),Color("#090c0fda"))
	if enabled and lit: surface.draw_rect(box,tint)
	else: surface.draw_rect(box,Color(Ink.MUTED,.78 if enabled else .42),false,1.)
	var fg=Color("#1b1614") if lit and enabled else Ink.INK if enabled else Ink.MUTED
	if key in ["鼠标左键","鼠标左键 / E"]:
		var icon=preload("res://scripts/action_ui.gd").glyph(&"mouse_left")
		surface.draw_texture_rect(icon,Rect2(box.position+Vector2(2,2),Vector2(28,28)),false,fg)
		surface.draw_rect(Rect2(box.position+Vector2(10,8),Vector2(6,6)),fg)
		if key=="鼠标左键 / E":
			surface.draw_string(Ink.BODY,box.position+Vector2(29,22),"/ E",HORIZONTAL_ALIGNMENT_LEFT,-1,17,fg)
	else:
		surface.draw_string(Ink.BODY,box.position+Vector2(0,22),key,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,17,fg)
	surface.draw_string(Ink.BODY,box.end+Vector2(11,-9),verb,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Ink.INK if enabled else Ink.MUTED)

static func aim(surface: CanvasItem,key: String,verb: String,y=525.):
	paint(surface,Vector2(roundf(720.-width(key,verb)*.5),y),key,verb)

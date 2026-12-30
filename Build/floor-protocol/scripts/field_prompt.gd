extends Control
## One passive command in the world. No buttons in mouse-look mode.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Ribbon=preload("res://scripts/field_ribbon.gd")
const Caption=Ribbon.Caption
const LIT=Color("#ffc388")
var text=""
var binding=""
var primary=false
var reserved_width=0.
var work_fraction=0.
var working=false

# Keep E as the action identifier for animated prompts and the gamepad.
static func legend(key: String) -> String:
	if key=="E" and not Pad.active: return "鼠标左键 / E"
	if key=="鼠标左键 / E" and Pad.active and not Pad.cursor: return "E"
	return key

static func key_width(key: String) -> float:
	key=legend(key)
	if Pad.active and Pad.label(key)!=key:
		if key.contains(" / "): return 33.+46.*key.count(" / ")
		if key.contains(" "):
			var prefix=Pad.label(key).rsplit(" ",true,1)[0]
			return ceilf(Ink.BODY.get_string_size(prefix,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+42.
		return 33.
	if key=="鼠标左键": return 33.
	if key=="鼠标左键 / E": return 66.
	return maxf(33,ceilf(Ink.BODY.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+17)

static func width(key: String,verb: String) -> float:
	return ceilf(Ink.BODY.get_string_size(verb,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+key_width(key)+35

func configure(key: String,verb: String,first: bool):
	binding=key; text=verb; primary=first
	mouse_filter=Control.MOUSE_FILTER_IGNORE; focus_mode=Control.FOCUS_NONE
	reserved_width=width(key,verb)
	custom_minimum_size=Vector2(reserved_width,46)
	accessibility_name=Pad.label(legend(key))+"  "+verb
	Pad.watch(refresh_caps)

func refresh_caps():
	# DoorKey adds a leaf miniature to the right of the original key span.
	var next=width(binding,text)
	custom_minimum_size.x+=next-reserved_width
	reserved_width=next
	accessibility_name=Pad.label(legend(binding))+"  "+text
	queue_redraw()

func show_work(fraction: float,active: bool):
	if fraction==work_fraction and active==working: return
	work_fraction=fraction; working=active; queue_redraw()

func _draw():
	paint(self,Vector2.ZERO,binding,text,primary or working)
	if work_fraction<=0.: return
	var span=reserved_width-4.
	draw_rect(Rect2(2,42,span,3),Color("#ffffff30"))
	draw_rect(Rect2(2,42,span*work_fraction,3),LIT if working else Ink.MUTED)

static func pad_key(surface: CanvasItem,box: Rect2,key: String,tint: Color,lit: bool) -> bool:
	if not Pad.active or Pad.label(key)==key: return false
	if Pad.draw(surface,box,key,tint,lit): return true
	var left=box.position
	if key.contains(" / "):
		var pair=key.split(" / ")
		for i in pair.size():
			var area=Rect2(left+Vector2(i*46.,0),Vector2(33,box.size.y))
			if i>0: surface.draw_string(Ink.BODY,area.position+Vector2(-13,22),"/",HORIZONTAL_ALIGNMENT_CENTER,13,16,tint)
			if not Pad.draw(surface,area,pair[i],tint,lit):
				surface.draw_rect(area,tint,false,1.)
				surface.draw_string(Ink.BODY,area.position+Vector2(0,22),pair[i],HORIZONTAL_ALIGNMENT_CENTER,33,17,tint)
	else:
		var prefix=Pad.label(key).rsplit(" ",true,1)[0]
		surface.draw_string(Ink.BODY,left+Vector2(0,22),prefix,HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)
		Pad.draw(surface,Rect2(left+Vector2(box.size.x-33.,0),Vector2(33,box.size.y)),key.rsplit(" ",true,1)[1],tint,lit)
	return true

static func paint(surface: CanvasItem,at: Vector2,key: String,verb,lit=true,enabled=true):
	Pad.watch(surface.queue_redraw)
	var tint=LIT if lit else Ink.INK
	var box=Rect2(at+Vector2(9,7),Vector2(key_width(key),32))
	surface.draw_rect(Rect2(at,Vector2(width(key,str(verb)),46)),Color("#090c0fda"))
	Ribbon.draw_label(surface,box.end+Vector2(11,-9),verb if enabled else str(verb),19,Ink.INK if enabled else Ink.MUTED)
	paint_key(surface,box,key,tint,lit,enabled)

static func paint_key(surface: CanvasItem,box: Rect2,key: String,tint: Color,lit: bool,enabled=true):
	key=legend(key)
	if pad_key(surface,box,key,tint if enabled else Ink.MUTED,lit and enabled): return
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

static func aim(surface: CanvasItem,key: String,verb,y=Ribbon.TOP):
	Ribbon.paint(surface,[[key,verb]],y)

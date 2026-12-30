extends RefCounted
## One sightline for world actions. The first usable key leads; an empty
## key is a stock or result message, never a disabled button.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Icons=preload("res://scripts/action_ui.gd")
const TOP=690.
const HEIGHT=34.
const EDGE=10.
const GAP=7.
const DIVIDER=21.
const LIGHT=Color("ffca91")
const PAPER=Color("fff8ee")
const SECOND=Color("dededb")
const ITEM=Color("83e4d1")
const COUNT=Color("ffcf78")
static var plate: StyleBoxFlat
static var hot: StyleBoxFlat
static var cold: StyleBoxFlat

# Keep names and counts separate at the source. A tape ID, B-07 or a
# teammate's display name must never be mistaken for a stack size.
class Caption:
	var verb: String
	var item: String
	var quantity: String
	var tail: String

	func _init(action: String,subject: String,count="",suffix=""):
		verb=action; item=subject; quantity=count; tail=suffix

	func _to_string() -> String:
		return verb+item+quantity+tail

static func draw_label(surface: CanvasItem,at: Vector2,label,px: int,tint: Color):
	if not label is Caption:
		surface.draw_string(Ink.BODY,at,str(label),HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)
		return
	var words=[label.verb,label.item,label.quantity,label.tail]
	var inks=[tint,ITEM,COUNT,tint]
	for i in words.size():
		if words[i].is_empty(): continue
		surface.draw_string(Ink.BODY,at,words[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,inks[i])
		at.x+=Ink.BODY.get_string_size(words[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

static func skin(fill: Color,radius: int,rim=Color.TRANSPARENT) -> StyleBoxFlat:
	var box=StyleBoxFlat.new()
	box.bg_color=fill
	box.set_corner_radius_all(radius)
	if rim.a>0:
		box.set_border_width_all(1)
		box.border_color=rim
	return box

static func cap_width(key: String) -> float:
	if key.is_empty(): return 0.
	if not Pad.token(key).is_empty(): return 25.
	return 46. if key=="E" else 21.

static func cap(surface: CanvasItem,at: Vector2,key: String,primary: bool):
	var tint=LIGHT if primary else SECOND
	if Pad.draw(surface,Rect2(at+Vector2(0,4),Vector2(25,25)),key,tint,primary): return
	if key=="E":
		# The LMB symbol is mostly transparent around the 12 px mouse.
		surface.draw_texture_rect(Icons.glyph(&"mouse_left"),Rect2(at+Vector2(-5,5),Vector2(24,24)),false,tint)
		surface.draw_rect(Rect2(at+Vector2(2,10),Vector2(5,5)),tint)
		surface.draw_line(at+Vector2(17,23),at+Vector2(21,11),Color(SECOND,.48),1.2,true)
		at.x+=25.
	var box=Rect2(at+Vector2(0,6),Vector2(21,22))
	surface.draw_style_box(hot if primary else cold,box)
	# Leave room for the tail of Oswald's Q inside the key edge.
	Pad.mark(surface,box.get_center()-Vector2(0,1.5),20.,key,Ink.BASE if primary else SECOND)

static func width(parts: Array) -> float:
	if parts.is_empty(): return 0.
	var span=EDGE*2.+DIVIDER*(parts.size()-1)
	var primary=true
	for part in parts:
		var action=not part[0].is_empty()
		if action: span+=cap_width(part[0])+GAP
		span+=ceilf(Ink.BODY.get_string_size(str(part[1]),HORIZONTAL_ALIGNMENT_LEFT,-1,17 if primary else 16).x)
		if action: primary=false
	return span

static func paint(surface: CanvasItem,parts: Array,top=TOP,icon: Texture2D=null):
	if parts.is_empty(): return
	Pad.watch(surface.queue_redraw)
	var span=width(parts)+(28. if icon else 0.)
	var area=Rect2(roundf(720.-span*.5),top,span,HEIGHT)
	draw_row(surface,parts,area,-1.,icon)

static func draw_row(surface: CanvasItem,parts: Array,area: Rect2,progress=-1.,icon: Texture2D=null):
	if not plate:
		plate=skin(Color("0b1015e6"),6,Color("f4ebd820"))
		plate.shadow_size=4; plate.shadow_color=Color("03060855"); plate.shadow_offset=Vector2(0,1)
		hot=skin(LIGHT,3)
		cold=skin(Color("ffffff08"),3,Color("e4e2da85"))
	surface.draw_style_box(plate,area)
	var at=area.position+Vector2(EDGE,0)
	var primary=true
	for i in parts.size():
		if i>0:
			surface.draw_rect(Rect2(at+Vector2(10,10),Vector2(1,14)),Color("fff8ee42"))
			at.x+=DIVIDER
		var key: String=parts[i][0]
		var label=parts[i][1]
		var px=17 if primary else 16
		var tint=PAPER if primary else SECOND
		if key.is_empty():
			tint=parts[i][2] if parts[i].size()>2 else LIGHT
		else:
			cap(surface,at,key,primary)
			at.x+=cap_width(key)+GAP
			primary=false
		var baseline=roundf((HEIGHT+Ink.BODY.get_ascent(px)-Ink.BODY.get_descent(px))*.5-1.5)
		draw_label(surface,at+Vector2(0,baseline),label,px,tint)
		if i+1<parts.size() or icon:
			at.x+=ceilf(Ink.BODY.get_string_size(str(label),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
	if icon:
		var dims=icon.get_size()
		dims*=24./maxf(dims.x,dims.y)
		surface.draw_texture_rect(icon,Rect2((at+Vector2(17,17)-dims*.5).round(),dims),false)
	if progress>=0.:
		var track=Rect2(area.position+Vector2(6,HEIGHT-2),Vector2(area.size.x-12,2))
		surface.draw_rect(track,Color("fff8ee40"))
		track.size.x*=clampf(progress,0.,1.)
		surface.draw_rect(track,LIGHT)

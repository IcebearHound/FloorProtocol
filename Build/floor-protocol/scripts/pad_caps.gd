extends RefCounted
## Presentation only. Keep the keyboard token on the owner: the same letter
## can mean left on a keyboard, a face button, or the back action in a menu.
const Ink=preload("res://scripts/registry_skin.gd")
const COMMON={"F":"Y","Q":"X","Tab":"LB","B":"RB"}
const WORLD={
	"E":"RT","LMB":"LT","RMB":"LT","鼠标左键":"RT","左键":"X","鼠标中键":"LT","中键":"LT","Space":"A","空格":"A",
	"Ctrl":"B","Shift":"L3","Alt":"R3","Esc":"Menu","WASD":"LS",
	"W":"LS↑","A":"LS←","S":"LS↓","D":"LS→","↑":"LS↑","←":"LS←","↓":"LS↓","→":"LS→",
	"R":"十字↑","C":"十字←","N":"十字↓","G":"十字→"
}
const POINTER={"LMB":"A","鼠标左键":"A","左键":"A","Esc":"B","RMB":"LT","滚轮":"RS","G":"十字→"}
# The offset second outline is the View key, not the X or Y face
# button. Keep the printed key legible on a 25 px interaction dial.
const BANK=["V","H","M","T","Z","J","X","K","L","U","O","P","Y","[","]","1","2","3","4","5","6","7","8","9","0"]
const DIRECTIONS={"←":Vector2.LEFT,"↑":Vector2.UP,"→":Vector2.RIGHT,"↓":Vector2.DOWN}
const BASE=Color("141719")
static var directive=RegEx.create_from_string("(?:按住|保持|按|松开|长按) (Shift|Tab|Esc|Ctrl|Alt|左键|[A-Z])(?![A-Za-z0-9_-])")
static var changes=Resource.new()
static var sight: WeakRef

# Control receives the correct local MouseEvent even when Window's system
# pointer stays outside the game. Hand-painted dials need the same position.
static func pointer_at(canvas: CanvasItem) -> Vector2:
	if active and cursor and sight:
		var desk=sight.get_ref()
		if is_instance_valid(desk) and desk.active and canvas.get_viewport()==desk.get_viewport():
			return canvas.get_global_transform_with_canvas().affine_inverse()*desk.point
	return canvas.get_local_mouse_position()

static var active=false:
	set(value):
		if active==value: return
		active=value
		changes.emit_changed()
static var cursor=false:
	set(value):
		if cursor==value: return
		cursor=value
		if active: changes.emit_changed()

# Bound Node methods disconnect automatically. No idle input polling or
# re-opening of a prompt whose original command hasn't changed.
static func watch(refresh: Callable):
	if not changes.changed.is_connected(refresh): changes.changed.connect(refresh)

static func token(key: String) -> String:
	if not active: return ""
	if not cursor and key in BANK: return "View·"+key
	return COMMON.get(key,(POINTER if cursor else WORLD).get(key,""))

static func label(key: String) -> String:
	if not active: return key
	var cap=token(key)
	if not cap.is_empty(): return cap
	if key.contains(" / "):
		var options=key.split(" / ")
		for i in options.size(): options[i]=label(options[i])
		return " / ".join(options)
	for prefix in ["按住方向键 ","按住 ","连续按住 "]:
		if key.begins_with(prefix):
			var button=token(key.trim_prefix(prefix))
			if not button.is_empty(): return ("推住 " if prefix=="按住方向键 " else prefix)+button
	return key

# Only local instructions, never dialogue, item names, network data or
# command IDs. In particular don't translate the B in B-07 as a bumper.
static func instruction(words: String) -> String:
	if not active or cursor or words.is_empty(): return words
	words=words.replace("按住 W 上行 · 按住 S 下行","左摇杆向上 / 向下推").replace("松键","松开").replace("Tab 回拨","LB 回拨").replace("空格","A")
	var matches=directive.search_all(words)
	for i in range(matches.size()-1,-1,-1):
		var item=matches[i]
		words=words.left(item.get_start(1))+label(item.get_string(1))+words.substr(item.get_end(1))
	return words

static func mark(surface: CanvasItem,at: Vector2,extent: float,text: String,ink: Color):
	# Oswald's tall, condensed capitals stay clear of the progress arc.
	var px=roundi(extent*(.78 if text.length()==1 else .72))
	var baseline=at.y+(Ink.INDEX.get_ascent(px)-Ink.INDEX.get_descent(px))*.5
	var w=Ink.INDEX.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	surface.draw_string(Ink.INDEX,Vector2(roundf(at.x-w*.5),roundf(baseline)),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

static func direction(surface: CanvasItem,at: Vector2,r: float,button: String,ink: Color):
	var to: Vector2=DIRECTIONS[button.right(1)]
	var side=to.orthogonal()
	if button.begins_with("LS"):
		var center=at-to*r*.31
		surface.draw_circle(center,r*.57,ink,false,1.4,true)
		mark(surface,center,r*1.14,"L",ink)
		surface.draw_polyline(PackedVector2Array([at+to*r*.43-side*r*.45,at+to*r*.93,at+to*r*.43+side*r*.45]),ink,maxf(2.,r*.175),true)
	else:
		# Leave the other three arms visible: not an analog-stick arrow.
		for axis in DIRECTIONS.values():
			surface.draw_line(at,at+axis*r*.91,Color(ink,ink.a*.36),r*.64,true)
		surface.draw_line(at-to*r*.1,at+to*r*.68,ink,r*.48,true)
		surface.draw_colored_polygon(PackedVector2Array([at+to*r,at+to*r*.48-side*r*.49,at+to*r*.48+side*r*.49]),ink)

# Returns false for unmapped controls so the caller can draw its original
# keyboard or mouse affordance, including custom bindings and number slots.
static func draw(surface: CanvasItem,box: Rect2,key: String,ink: Color,lit=false) -> bool:
	return glyph(surface,box,token(key),ink,lit)

static func glyph(surface: CanvasItem,box: Rect2,button: String,ink: Color,lit=false) -> bool:
	if button.is_empty(): return false
	var at=box.get_center()
	var r=minf(box.size.x,box.size.y)*.5-1.
	var fg=BASE if lit else ink
	if button.begins_with("View·"):
		var screen=Rect2(at-Vector2(.76,.76)*r,Vector2(1.63,1.74)*r)
		surface.draw_polyline(PackedVector2Array([at+Vector2(.42,-1.)*r,at-Vector2.ONE*r,at+Vector2(-1.,.56)*r]),ink,1.5,true)
		surface.draw_rect(screen,ink,lit,-1. if lit else 1.5,true)
		mark(surface,screen.get_center(),r*1.64,button.right(1),fg)
	elif DIRECTIONS.has(button.right(1)):
		if lit: surface.draw_circle(at,r,ink,true,-1.,true)
		direction(surface,at,r*(.89 if lit else 1.),button,fg)
	elif button in ["A","B","X","Y","Menu","L3","R3","LS","RS"]:
		surface.draw_circle(at,r,ink,lit,-1. if lit else 1.65,true)
		if button=="Menu":
			for i in [-1,0,1]:
				var bar=at+Vector2(0,i*r*.31)
				surface.draw_line(bar-Vector2(r*.48,0),bar+Vector2(r*.48,0),fg,1.8,true)
		else: mark(surface,at,r*1.93,button,fg)
	else:
		# Triggers taper towards the grip; bumpers have a flatter crown.
		var trigger=button.ends_with("T")
		var dx=1. if button.begins_with("R") else -1.
		var h=.92 if trigger else .73
		var outer=PackedVector2Array()
		for p in [Vector2(-.98,-.37),Vector2(-.85,-.66),Vector2(-.45,-h),Vector2(.68,-h),Vector2(.99,-.5),Vector2(.99,.53),Vector2(.74,h),Vector2(-.45 if trigger else -.77,h),Vector2(-.98,.39)]:
			outer.append(at+Vector2(p.x*dx,p.y)*r)
		if lit: surface.draw_colored_polygon(outer,ink)
		outer.append(outer[0]); surface.draw_polyline(outer,ink,1.5,true)
		mark(surface,at,r*1.93,button,fg)
	return true

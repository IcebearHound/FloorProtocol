extends Control
## The preview is the real lens; clicks and keys address the same controls.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const KEYS={KEY_Q:"Q",KEY_E:"E",KEY_ESCAPE:"Esc",KEY_ENTER:"Enter"}
const BUTTONS={KEY_Q:"LB",KEY_E:"RB",KEY_ESCAPE:"B",KEY_ENTER:"RT"}
const WHITE=Color("fcf5e9")
const GOLD=Color("ffc187")
const DARK=Color("111619")
const GLASS=Color("0b1015ed")
const GREEN=Color("90e6c4")
var site=""
var locked=false
var yaw=0
var fov=0
var hover=0

func _init():
	name="MountFinder"; mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Pad.watch(queue_redraw)

func cap(code: int) -> String:
	return (BUTTONS if Pad.active else KEYS)[code]

func present(title: String,fixed: bool,angle: float,lens: float):
	site=title; locked=fixed; yaw=roundi(angle); fov=roundi(lens)
	queue_redraw()

func rect_for(code: int) -> Rect2:
	var mid=size.x*.5
	match code:
		KEY_ENTER: return Rect2(mid-18,size.y-83,162,49)
		KEY_ESCAPE: return Rect2(mid-144,size.y-83,118,49)
		KEY_Q: return Rect2(mid-192,size.y-159,63,47)
		KEY_E: return Rect2(mid+129,size.y-159,63,47)
	return Rect2()

func target(at: Vector2) -> int:
	for code in [KEY_ENTER,KEY_ESCAPE,KEY_Q,KEY_E]:
		if locked and code in [KEY_Q,KEY_E]: continue
		if rect_for(code).has_point(at): return code
	return 0

func pointer(event: InputEventMouse) -> int:
	var over=target(get_global_transform_with_canvas().affine_inverse()*event.position)
	if hover!=over:
		hover=over; queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT: return hover
		if event.button_index==MOUSE_BUTTON_RIGHT: return KEY_ESCAPE
		if not locked:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: return KEY_E
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: return KEY_Q
	return 0

func label(words: String,center: Vector2,pt: int,tone: Color,font=Ink.BODY):
	var width=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
	draw_string(font,center+Vector2(-width*.5,pt*.36),words,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,tone)

func action(code: int,verb: String):
	var rect=rect_for(code)
	var face=GOLD if code==KEY_ENTER else GLASS
	var fg=DARK if code==KEY_ENTER else WHITE
	if hover==code: face=WHITE; fg=DARK
	draw_rect(rect,face)
	var pos=rect.position+Vector2(12,10)
	var w=56 if code==KEY_ENTER else 39
	draw_rect(Rect2(pos,Vector2(w,29)),Color(fg,.58),false,1.4)
	label(cap(code),pos+Vector2(w*.5,14),17,fg,Ink.INDEX)
	label(verb,rect.end-Vector2(46 if code==KEY_ENTER else 34,25),17,fg)

func dial():
	var center=Vector2(size.x*.5,size.y-136)
	draw_rect(Rect2(center-Vector2(124,34),Vector2(248,68)),GLASS)
	# The dial moves under a stationary centre index, one notch per press.
	for tick in range(-9,10):
		var x=center.x+tick*12
		var major=(yaw+tick*5)%30==0
		draw_line(Vector2(x,center.y+23),Vector2(x,center.y+(7 if major else 14)),GOLD if tick==0 else Color(WHITE,.85 if major else .46),3 if tick==0 else 1)
	label(str(yaw)+"°",center+Vector2(0,-12),24,GOLD,Ink.INDEX)
	for code in [KEY_Q,KEY_E]:
		var rect=rect_for(code)
		var sign=-1 if code==KEY_Q else 1
		var tint=DARK if hover==code else WHITE
		draw_rect(rect,GOLD if hover==code else GLASS)
		var at=rect.get_center()+Vector2(sign*14,0)
		draw_polyline(PackedVector2Array([at+Vector2(-sign*6,-7),at,at+Vector2(-sign*6,7)]),tint,2,true)
		label(cap(code),rect.get_center()-Vector2(sign*8,0),20,tint,Ink.INDEX)

func _draw():
	var mid=size*.5
	for sx in [-1,1]:
		for sy in [-1,1]:
			var corner=mid+(mid-Vector2(49,45))*Vector2(sx,sy)
			var mark=PackedVector2Array([corner-Vector2(40*sx,0),corner,corner-Vector2(0,40*sy)])
			draw_polyline(mark,Color(DARK,.65),5)
			draw_polyline(mark,Color(WHITE,.87),2)
	for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(mid+d*6,mid+d*18,Color(DARK,.56),4)
		draw_line(mid+d*6,mid+d*18,WHITE,1.5)
	var head=Vector2(mid.x,59)
	draw_rect(Rect2(head-Vector2(206,24),Vector2(412,48)),GLASS)
	draw_circle(head+Vector2(-186,0),4,GREEN)
	label("取景",head+Vector2(-152,-1),16,GREEN)
	draw_line(head+Vector2(-115,-10),head+Vector2(-115,10),Color(WHITE,.3))
	label(site,head+Vector2(-17,-1),19,WHITE)
	draw_line(head+Vector2(84,-10),head+Vector2(84,10),Color(WHITE,.3))
	if locked:
		# Keep the radio caption lane clear, even during the courier call.
		draw_arc(head+Vector2(109,-3),6,PI,TAU,18,GREEN,2,true)
		draw_rect(Rect2(head+Vector2(101,-3),Vector2(16,13)),GREEN)
		draw_circle(head+Vector2(109,3),2,DARK)
		label("已校准",head+Vector2(157,-1),17,GREEN)
	else:
		label("视野",head+Vector2(120,-1),16,WHITE)
		label(str(fov)+"°",head+Vector2(169,-1),19,WHITE,Ink.INDEX)
		dial()
	action(KEY_ESCAPE,"取消")
	action(KEY_ENTER,"安装")

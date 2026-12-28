extends Control
## A single fare under the handset lens. Drag the whole thing to the
## receiver, or let Q do it. A miss, mouse exit or Escape spends nothing.
signal offer
const Stub=preload("res://scripts/campaign/ferry_counterfoil.gd")
const PLATE=preload("res://assets/after_hours/crossing.png")
const Ink=preload("res://scripts/registry_skin.gd")
const FULL=Vector2(206,103)
const CUT=.78
const PUNCH=[.203,.619,1.223]
var phase=""
var drag=false
var current=Vector2.ZERO
var held=Vector2.ZERO
var from=Vector2.ZERO
var clock=0.
var slide=false

func _init():
	name="Counterfoil"
	clip_contents=true
	accessibility_name="把返程票拖到听筒上，或按 Q 递出去。"
	mouse_default_cursor_shape=Control.CURSOR_ARROW

func rest() -> Vector2: return Vector2(size.x*.661,size.y-83)
func receiver() -> Vector2: return Vector2(size.x*.38,size.y*.371)
func reached() -> bool:
	return current.distance_to(receiver())<=101. and Rect2(Vector2.ZERO,size).has_point(current)

func track(next:String,time:float):
	if phase!=next:
		slide=phase=="incoming" and next=="returned"
		from=current if drag else rest()
		phase=next
		visible=phase in ["incoming","returned"]
		mouse_filter=MOUSE_FILTER_STOP if phase=="incoming" else MOUSE_FILTER_IGNORE
		drag=false
		queue_redraw()
	clock=time
	if slide and time<1.8: queue_redraw()

func on_paper(p:Vector2) -> bool:
	return Rect2(-FULL*.5,FULL).has_point((p-rest()).rotated(.108))

func _gui_input(event:InputEvent):
	if phase!="incoming": return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed and on_paper(event.position):
			drag=true
			current=rest()
			held=event.position-current
			mouse_default_cursor_shape=Control.CURSOR_DRAG
		elif not event.pressed and drag:
			current=event.position-held
			if reached() and Rect2(Vector2.ZERO,size).has_point(event.position):
				offer.emit()
			drag=false
			mouse_default_cursor_shape=Control.CURSOR_ARROW
		else: return
		accept_event()
	elif event is InputEventMouseMotion:
		if drag and not (event.button_mask&MOUSE_BUTTON_MASK_LEFT): drag=false
		if drag: current=event.position-held
		mouse_default_cursor_shape=Control.CURSOR_DRAG if drag else Control.CURSOR_POINTING_HAND if on_paper(event.position) else Control.CURSOR_ARROW
	else: return
	queue_redraw()

func piece(u:float,span:float,p:Vector2,angle:float):
	draw_set_transform(p,angle)
	var dims=FULL*Vector2(span,1.)
	var box=Rect2(-dims*.5,dims)
	for i in 4:
		draw_rect(Rect2(box.position+Vector2(1.+i,2.+i*1.7),dims),Color("241b123c"))
	var uv=Rect2(Vector2(u,0)*PLATE.get_size(),Vector2(span,1.)*PLATE.get_size())
	draw_texture_rect_region(PLATE,box,uv)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if phase=="incoming":
		if drag:
			var col=Color("9bffca") if reached() else Color("ffd481")
			draw_circle(receiver(),79.,Color("10131088"))
			draw_arc(receiver(),80.,0.,TAU,48,col,2.4,true)
			var delta=current-receiver()
			if delta.length()>88.: draw_dashed_line(receiver()+delta.normalized()*82.,current,col,2.,6.)
		piece(0.,1.,current if drag else rest(),.036 if drag else -.108)
		if drag or on_paper(get_local_mouse_position()):
			var text="松手递票" if drag and reached() else "拖到听筒"
			draw_rect(Rect2(size.x-134,size.y-43,124,35),Color("12231ef3"))
			draw_string(Ink.BODY,Vector2(size.x-134,size.y-19),text,HORIZONTAL_ALIGNMENT_CENTER,124,18,Ink.INK)
		return
	if phase!="returned": return
	var seconds=clock if slide else 2.
	var at=from.lerp(receiver(),smoothstep(0.,.29,seconds))
	var tear=smoothstep(.32,.93,seconds)
	var curl=smoothstep(.36,.84,seconds)
	var shade=lerpf(-.108,.07,smoothstep(0.,.27,seconds))
	piece(0.,CUT,at+Vector2(-.5*FULL.x*(1.-CUT),0).rotated(shade)+Vector2(-201.,-279.)*curl,shade-.45*curl)
	var left=(at+Vector2(.5*FULL.x*CUT,0).rotated(shade)).lerp(Vector2(size.x-56,size.y-84),tear)
	var n=0
	for hit in PUNCH:
		if seconds>=hit: n+=1
	draw_set_transform(left,shade+tear*.207)
	var stub_size=FULL*Vector2(1.-CUT,1.)
	Stub.remnant(self,Rect2(-stub_size*.5,stub_size),n)
	draw_set_transform(Vector2.ZERO)

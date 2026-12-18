extends Control
## A pull towards the actual opening, not a timed button mash. The rim is
## filled only by host-observed movement while both original rigs still touch.
const Ink=preload("res://scripts/registry_skin.gd")
const Cap=preload("res://scripts/field_prompt.gd")
const PALE=Color("#ecdfcd")
const CASE=Color("#0f1012f5")
const RUST=Color("#ec8365")
const WARM=Color("#ffc388")
const CENTRE=Vector2(43,43)
var face={}
var pulse=0.

func _init():
	name="PullFree"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(228,86)

func present(data: Dictionary):
	if face==data: return
	face=data
	accessibility_name="手臂被抓住了。"+str(face.hint)
	queue_redraw()

func _process(dt: float):
	if face.is_empty(): return
	pulse=fmod(pulse+dt*4.2,TAU)
	queue_redraw()

func _draw():
	if face.is_empty(): return
	var t=float(face.fraction)
	var bearing=face.towards
	var verb="按住挣脱" if not face.cap.is_empty() else "朝门外走"
	var label=face.cap if not face.cap.is_empty() else face.direction
	var wide=Cap.key_width(label)>40.
	# Long custom bindings move onto the bar; leave the arrow unoccluded.
	var extra=Cap.key_width(label)+8 if wide else 0.
	var span=228.+extra
	if custom_minimum_size.x!=span: custom_minimum_size.x=span
	draw_rect(Rect2(43.,14.,span-43.,58.),CASE)
	draw_circle(CENTRE,42.,CASE,true,-1.,true)
	draw_arc(CENTRE,29.,0.,TAU,64,Color("635449"),2.,true)
	if t>.001: draw_arc(CENTRE,29.,-PI*.5,-PI*.5+TAU*t,64,WARM,4.,true)
	var tip=CENTRE+bearing*(38.+sin(pulse)*2.)
	var across=bearing.orthogonal()*7.
	draw_colored_polygon(PackedVector2Array([tip,tip-bearing*11.+across,tip-bearing*9.,tip-bearing*11.-across]),WARM)
	if wide:
		draw_line(CENTRE-bearing*11.,CENTRE+bearing*12.,WARM,3.,true)
		draw_polyline(PackedVector2Array([CENTRE+bearing*4.-across,CENTRE+bearing*13.,CENTRE+bearing*4.+across]),WARM,3.,true)
	var key=Rect2(Vector2(86.,27.),Vector2(extra-8.,32.)) if wide else Rect2(26.,26.,34.,34.)
	draw_rect(key,WARM if not face.down else PALE)
	draw_string(Ink.BODY,key.position+Vector2(0,22 if wide else 24),label,HORIZONTAL_ALIGNMENT_CENTER,key.size.x,17 if wide else 21,Color("#211a17"))
	draw_string(Ink.BODY,Vector2(89.+extra,50.),verb,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Ink.INK)
	# A wrist in the red cuff. The four fingers part as the arm slips out.
	draw_set_transform(Vector2(192.+extra,43.),-.24)
	draw_polyline(PackedVector2Array([Vector2(-8,21),Vector2(-7,-12),Vector2(-10,-17),Vector2(-10,-21)]),PALE,2.,true)
	draw_polyline(PackedVector2Array([Vector2(8,21),Vector2(7,-10),Vector2(10,-17),Vector2(10,-21)]),PALE,2.,true)
	draw_line(Vector2(-7,1),Vector2(-7,8),CASE,3.)
	var release=smoothstep(.04,.94,t)
	for i in 4:
		var start=Vector2(-3.+absf(i-1.3)*2.+9.*release,-8.+5.8*i+float(i-2)*release)
		var end=Vector2(14.+release*3.,start.y)
		draw_line(start,end,CASE,6.,true)
		draw_line(start,end,RUST,3.,true)
		draw_circle(start,1.5,RUST,true,-1.,true)
	draw_arc(Vector2(-4.-release*2.,4.),7.,-PI*.91,-PI*.47,12,RUST,3.,true)
	draw_set_transform(Vector2.ZERO)

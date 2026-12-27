extends SceneTree
## Isolated GUI only; no player, gathering of desktop input or game startup.
const Desk=preload("res://scripts/campaign/desk_cursor.gd")

class Trace extends Node:
	var events=[]
	func _input(event):
		if event is InputEventMouse: events.append(event)

# A phone page scrolls around a chart, but the chart consumes wheel notches
# itself. A gesture on the map must not zoom the panel behind it.
class Chart extends Control:
	var zooms=0
	var pins=0
	var held=false
	var travel=0.
	func _gui_input(e):
		if e is InputEventMouseMotion and held:
			travel+=e.relative.length()
		if not e is InputEventMouseButton: return
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed: zooms+=1
		elif e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed: travel=0.
			elif held and travel<6 and e.position.y>36: pins+=1
			held=e.pressed
		accept_event()

class Slot extends Button:
	var drops=0
	func _get_drag_data(_at): return {"item":"radio"}
	func _can_drop_data(_at,data): return data is Dictionary and data.has("item")
	func _drop_data(_at,_data): drops+=1

var checks=0
var failures=[]
var clicked=0
var other=0
var right=0
var drags=0
var ended=0

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); push_error(label)

func run():
	var view=SubViewport.new(); view.size=Vector2i(1440,900)
	view.disable_3d=true; root.add_child(view)
	var trace=Trace.new(); view.add_child(trace)
	var page=Control.new(); page.mouse_filter=Control.MOUSE_FILTER_IGNORE; page.size=Vector2(1440,900); view.add_child(page)
	var button=Button.new(); button.size=Vector2(176,64); button.position=Vector2(632,418)
	button.pressed.connect(func(): clicked+=1)
	button.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and e.pressed: right+=1)
	page.add_child(button)
	var second=Button.new(); second.size=button.size; second.position=button.position
	second.pressed.connect(func(): other+=1)
	page.add_child(second); second.hide()
	var cursor=Desk.new(); view.add_child(cursor)
	await process_frame
	cursor.enter()
	check(cursor.visible and cursor.layer==230 and view.gui_get_hovered_control()==button and button.is_hovered(),"centre hotspot hovers the real button")
	var n=trace.events.size()
	for i in 30: cursor.move(Vector2.ZERO,0.,1./60)
	check(trace.events.size()==n,"idle does not inject mouse motion")
	cursor.press(MOUSE_BUTTON_LEFT,true); cursor.press(MOUSE_BUTTON_LEFT,true)
	check(clicked==0 and button.get_draw_mode()==BaseButton.DRAW_PRESSED,"hold is not a click")
	cursor.press(MOUSE_BUTTON_LEFT,false); cursor.press(MOUSE_BUTTON_LEFT,false)
	cursor.press(MOUSE_BUTTON_RIGHT,true); cursor.press(MOUSE_BUTTON_RIGHT,false)
	check(clicked==1 and right==1,"left and right are routed exactly once")
	cursor.press(MOUSE_BUTTON_LEFT,true); second.show()
	cursor.press(MOUSE_BUTTON_LEFT,false)
	check(clicked==1 and other==0,"a newly opened page cannot accept an old release")
	second.hide()
	cursor.press(MOUSE_BUTTON_LEFT,true); cursor.leave()
	check(not cursor.visible and clicked==1 and button.get_draw_mode()!=BaseButton.DRAW_PRESSED,"focus loss cancels without a click or stuck press")
	n=trace.events.size()
	cursor.press(MOUSE_BUTTON_LEFT,false); cursor.press(MOUSE_BUTTON_LEFT,true); cursor.move(Vector2.ONE,1.,.02)
	check(trace.events.size()==n,"inactive input is silent")
	cursor.enter()
	button.button_down.connect(cursor.leave,CONNECT_ONE_SHOT)
	cursor.press(MOUSE_BUTTON_LEFT,true)
	check(not cursor.active and clicked==1 and trace.events.back().canceled,"leaving inside button_down cancels after event dispatch")
	cursor.enter()
	cursor.press(MOUSE_BUTTON_LEFT,true); cursor.press(MOUSE_BUTTON_LEFT,false)
	check(clicked==2,"capture works after cancellation")
	button.hide()
	var slider=HSlider.new(); slider.size=Vector2(500,48); slider.position=Vector2(470,426)
	slider.drag_started.connect(func(): drags+=1)
	slider.drag_ended.connect(func(_changed): ended+=1)
	page.add_child(slider)
	cursor.press(MOUSE_BUTTON_LEFT,true)
	var start=slider.value
	for i in 11: cursor.move(Vector2.RIGHT,0.,1./60)
	check(slider.value>start+10 and drags==1 and ended==0,"held left adjusts a native slider")
	check(trace.events.back() is InputEventMouseMotion and trace.events.back().button_mask==MOUSE_BUTTON_MASK_LEFT,"drag motion includes the held mask")
	cursor.leave(); cursor.enter()
	var old=slider.value
	for i in 11: cursor.move(Vector2.LEFT,0.,1./60)
	check(slider.value==old and ended==1,"leave ends dragging before the next movement")
	slider.hide()
	n=trace.events.size()
	for i in 60: cursor.move(Vector2.ZERO,1.,1./60)
	var notches=trace.events.slice(n).filter(func(e):return e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_DOWN)
	check(notches.size()==10,"non-list widgets receive discrete wheel notches")
	var scroll=ScrollContainer.new(); scroll.size=Vector2(400,280); scroll.position=Vector2(520,310)
	var list=Control.new(); list.custom_minimum_size=Vector2(320,1500)
	scroll.add_child(list); page.add_child(scroll)
	await process_frame; await process_frame
	cursor.move(Vector2(.05,0),0.,1./60)
	for i in 12: cursor.move(Vector2.ZERO,.8,1./60)
	var offset=scroll.scroll_vertical
	for i in 8: cursor.move(Vector2.ZERO,-.8,1./60)
	check(offset>0 and scroll.scroll_vertical<offset,"wheel traverses a real ScrollContainer in both directions")
	var chart=Chart.new(); chart.size=list.size; list.add_child(chart)
	scroll.scroll_vertical=630
	await process_frame
	cursor.move(Vector2(.05,0.),0.,1./60)
	check(view.gui_get_hovered_control()==chart and chart.get_global_rect().position.y<0,"scrolled chart is under the cursor")
	for i in 120: cursor.move(Vector2.ZERO,.5,1./120)
	check(chart.zooms==5 and scroll.scroll_vertical==630,"nested chart consumes discrete wheel steps, not one per rendered frame")
	cursor.press(MOUSE_BUTTON_LEFT,true)
	for i in 60: cursor.move(Vector2.ZERO,0.,1./60)
	check(chart.held and chart.pins==0,"holding on the chart does not pin early")
	cursor.press(MOUSE_BUTTON_LEFT,false)
	cursor.press(MOUSE_BUTTON_LEFT,true)
	cursor.move(Vector2.RIGHT,0.,1./60)
	cursor.press(MOUSE_BUTTON_LEFT,false)
	check(chart.pins==1 and chart.travel>6,"release pins once, panning does not")
	cursor.press(MOUSE_BUTTON_LEFT,true)
	cursor.leave()
	check(not chart.held and chart.pins==1,"unplug over scrolled content releases outside the chart")
	scroll.hide()
	var source=Slot.new(); source.size=Vector2(84,84); source.position=cursor.point-source.size*.5
	var dest=Slot.new(); dest.size=source.size; dest.position=source.position+Vector2(132,0)
	page.add_child(source); page.add_child(dest); cursor.enter()
	cursor.press(MOUSE_BUTTON_LEFT,true)
	for i in 11: cursor.move(Vector2.RIGHT,0.,1./60)
	check(view.gui_is_dragging() and view.gui_get_hovered_control()==dest,"a real item drag reaches the next slot")
	cursor.leave()
	check(not view.gui_is_dragging() and dest.drops==0,"leave cancels a pending inventory drop")
	cursor.enter()
	for i in 7: cursor.move(Vector2.LEFT,0.,1./60)
	cursor.press(MOUSE_BUTTON_LEFT,true)
	for i in 11: cursor.move(Vector2.RIGHT,0.,1./60)
	cursor.press(MOUSE_BUTTON_LEFT,false)
	check(dest.drops==1 and not view.gui_is_dragging(),"a deliberate release transfers exactly once")
	var relative=cursor.point/Vector2(view.size)
	view.size=Vector2i(960,600)
	await process_frame
	check(cursor.point.distance_to(relative*Vector2(view.size))<.1,"resize retains normalised position")
	var before=cursor.point
	cursor.move(Vector2(.1,0),0.,1./60)
	check(cursor.point.x>before.x and cursor.point.x-before.x<1.,"fine motion is subpixel")
	for i in 90: cursor.move(Vector2.ONE,0.,1./60)
	check(cursor.point==Vector2(959,599),"hotspot stays inside the last addressable pixel")
	check(trace.events.all(func(e):return e.device==19017 and e.position==e.global_position),"all local mouse events preserve their device and viewport coordinates")
	cursor.leave()
	view.free()
	print("DESK_CURSOR checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)

extends Button
## A torn slip in the inside pocket. Reflect the same live entry as the
## notebook, never another copy of its objective or an inventory action.
const Pages=preload("res://scripts/campaign/night_pages.gd")
const Type=preload("res://scripts/registry_skin.gd")
const Lining=preload("res://scripts/campaign/inventory_skin.gd")
const PEN=Color("213c43")
const SEAL=Color("823a26")
const FIBRE=Color("e0d5b9")
var phone
var assignment={}
var caption: Label
var event=""
var item=""
var until=0

func install(sheet):
	phone=sheet
	name="PackErrand"
	hide()
	focus_mode=FOCUS_ALL
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	custom_minimum_size=Vector2(0,105)
	var none=StyleBoxEmpty.new()
	for state in ["normal","pressed","hover","hover_pressed","focus"]: add_theme_stylebox_override(state,none)
	caption=Label.new()
	caption.mouse_filter=MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font",Type.BODY)
	caption.add_theme_font_size_override("font_size",18)
	caption.add_theme_color_override("font_color",Color("212c2e"))
	caption.add_theme_constant_override("line_spacing",0)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption.max_lines_visible=2
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	add_child(caption)
	caption.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	caption.offset_left=29; caption.offset_top=8; caption.offset_right=-15; caption.offset_bottom=-37
	pressed.connect(follow)

func reset():
	until=0
	assignment={}
	hide()

func display(key: String):
	var c=phone.c
	if key.is_empty() or not c.active or not c.five_day.enabled() or c.public.get("stage","")!="home":
		if not item.is_empty():
			reset(); item=""
		return
	var now=Time.get_ticks_msec()
	var id=str(c.public.five_day.event)
	if key==item and id==event and now<until: return
	event=id; item=key; until=now+450
	var work=lookup(c)
	if work==assignment: return
	assignment=work
	visible=not work.is_empty()
	if not visible: return
	caption.text=preload("res://scripts/campaign/field_instrument.gd").balance(work.title,246.,18)
	accessibility_name="值夜簿。"+work.title+"。"+action()
	tooltip_text=work.title if work.title.length()>26 else ""
	queue_redraw()

func lookup(c) -> Dictionary:
	if not c.five_day.carbon.can_read(): return {}
	for work in Pages.options(c):
		if work.gear==item and work.have and not work.busy: return work
	return {}

func action() -> String:
	if assignment.route.is_empty(): return "翻到值夜簿"
	return "取消追踪" if assignment.tracked else "沿路追踪"

func follow():
	var c=phone.c
	if not is_visible_in_tree() or c.modal_key!="handbook" or c.handbook.page!="inventory" or get_viewport().gui_is_dragging(): return
	# A peer may have finished this handoff or collected the last part since
	# the last UI tick. Never let the same click select a different errand.
	var work=lookup(c)
	if work.is_empty() or work!=assignment or c.public.five_day.event!=event or phone.selected_item!=item:
		until=0
		phone.refresh_inventory_detail()
		return
	if work.route.is_empty():
		c.five_day.carbon.open_errand(work.id)
	else:
		c.handbook.track_work(work)
		c.close_panel()

func _draw():
	if assignment.is_empty(): return
	var hover=is_hovered() or has_focus()
	var w=size.x-2.; var h=size.y-4.
	var tint=Color("cbbd9d") if button_pressed else Color("f3e9cf") if hover else FIBRE
	var edge=PackedVector2Array([Vector2(2,5),Vector2(w-14,2),Vector2(w,16),Vector2(w,h-1),Vector2(2,h)])
	draw_colored_polygon(edge,tint)
	draw_colored_polygon(PackedVector2Array([Vector2(w-14,2),Vector2(w,16),Vector2(w-14,16)]),tint.darkened(.24))
	for y in [22.,51.,80.]:
		draw_circle(Vector2(11,y),4.,Color("968566"),true,-1.,true)
		draw_circle(Vector2(11,y+1.),3.2,Color("1b221e"),true,-1.,true)
	draw_line(Vector2(21,6),Vector2(21,h-1),Color("aa534569"))
	draw_dashed_line(Vector2(30,64),Vector2(w-13,64),Color("70594099"),1.,4.)
	draw_string(Type.INDEX,Vector2(31,88),event,HORIZONTAL_ALIGNMENT_LEFT,-1,17,SEAL)
	var ink=SEAL if hover else PEN
	draw_string(Type.BODY,Vector2(85,89),action(),HORIZONTAL_ALIGNMENT_RIGHT,w-127,17,ink)
	draw_line(Vector2(w-33,82),Vector2(w-16,82),ink,1.7,true)
	draw_polyline(PackedVector2Array([Vector2(w-22,76),Vector2(w-16,82),Vector2(w-22,88)]),ink,1.7,true)
	if has_focus(): draw_style_box(Lining.slot("focus"),Rect2(Vector2.ZERO,size))

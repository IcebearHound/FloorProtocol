extends PanelContainer
## One selection model for keyboard and mouse; owners submit authoritative actions.
signal confirmed(id: String)
signal audio_feedback(key: String)
var rows=[]
var buttons=[]
var selected=-1
var scroll: ScrollContainer
var list: VBoxContainer
var dialogue: Control
# A conversation can still offer responses after its last caption fades.
# The conversation owner releases this flag when the player leaves.
var context_active=false
var signature=""
var dragging_scroll=false
var caption_layout={}
var optic: Control

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	scroll=ScrollContainer.new(); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; scroll.mouse_filter=Control.MOUSE_FILTER_IGNORE; add_child(scroll)
	list=VBoxContainer.new(); list.size_flags_horizontal=Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation",6); list.mouse_filter=Control.MOUSE_FILTER_IGNORE; scroll.add_child(list)
	position=Vector2(920,250); size=Vector2(440,0); hide()

func set_options(values: Array):
	var next=JSON.stringify(values)
	if signature==next: return
	var previous=str(rows[selected].id) if selected>=0 and selected<rows.size() else ""
	if is_instance_valid(optic) and previous=="__end": previous=""
	signature=next; rows=values.duplicate(true)
	dragging_scroll=false
	for button in buttons: list.remove_child(button); button.queue_free()
	buttons.clear(); selected=-1
	for i in rows.size():
		var button=preload("res://scripts/verb_button.gd").new()
		var key="Esc" if rows[i].id=="__end" else str(i+1) if i<9 else ""
		button.setup(str(rows[i].text),key,true)
		button.disabled=bool(rows[i].get("disabled",false))
		list.add_child(button); buttons.append(button)
		if not button.disabled and (selected<0 or str(rows[i].id)==previous): selected=i
	scroll.custom_minimum_size=Vector2(420,minf(333,rows.size()*55.0))
	size=Vector2(440,0); refresh()
	ensure_selection_visible.call_deferred()
	refresh_visibility()

func refresh_visibility():
	visible=not rows.is_empty() and is_instance_valid(dialogue) and (context_active or dialogue.is_visible_in_tree())

func refresh():
	if is_instance_valid(optic): optic.queue_redraw()
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i==selected)
		buttons[i].queue_redraw()

func select(index: int):
	if index<0 or index>=rows.size() or bool(rows[index].get("disabled",false)): return
	if selected!=index: audio_feedback.emit("hover")
	selected=index; refresh()

func move_selection(direction: int):
	var count=rows.size()
	if is_instance_valid(optic): count-=1 # Q is a separate exit, not a spoken response.
	if count<=0: return
	for step in range(1,count+1):
		var index=posmod(selected+direction*step,count)
		if not bool(rows[index].get("disabled",false)):
			select(index); ensure_selection_visible.call_deferred(); return

func ensure_selection_visible():
	if is_instance_valid(optic): return
	if selected>=0 and selected<buttons.size() and scroll.is_ancestor_of(buttons[selected]):
		scroll.ensure_control_visible(buttons[selected])

func accept():
	if selected<0 or selected>=rows.size() or bool(rows[selected].get("disabled",false)): return
	audio_feedback.emit("confirm")
	confirmed.emit(str(rows[selected].id))

func hit(point: Vector2) -> int:
	var local=scroll.get_global_transform_with_canvas().affine_inverse()*point
	if not Rect2(Vector2.ZERO,scroll.size).has_point(local): return -1
	for i in buttons.size():
		local=buttons[i].get_global_transform_with_canvas().affine_inverse()*point
		if Rect2(Vector2.ZERO,buttons[i].size).has_point(local): return i
	return -1

func over_scrollbar(point: Vector2) -> bool:
	var bar=scroll.get_v_scroll_bar()
	return bar.is_visible_in_tree() and Rect2(Vector2.ZERO,bar.size).has_point(bar.get_global_transform_with_canvas().affine_inverse()*point)

func drag_scroll(point: Vector2):
	var bar=scroll.get_v_scroll_bar(); var local=bar.get_global_transform_with_canvas().affine_inverse()*point
	bar.value=clampf(local.y/maxf(1,bar.size.y),0,1)*maxf(0,bar.max_value-bar.page)

func input(event: InputEvent) -> bool:
	if not is_visible_in_tree(): return false
	if is_instance_valid(optic) and optic.input(event): return true
	if event is InputEventKey and event.pressed:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key>=KEY_1 and key<=KEY_9 and not event.is_command_or_control_pressed() and not event.alt_pressed:
			var index=key-KEY_1
			# Never fall through to the last selection when a slot is locked.
			if not event.echo and index<rows.size() and str(rows[index].id)!="__end" and not buttons[index].disabled:
				select(index); accept()
			return true
		if key in [KEY_UP,KEY_DOWN]: move_selection(-1 if key==KEY_UP else 1); return true
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_E]:
			if not event.echo: accept()
			return true
	if event is InputEventMouseMotion:
		if dragging_scroll: drag_scroll(event.position); return true
		select(hit(event.position)); return true
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if not event.pressed: dragging_scroll=false; return true
			if over_scrollbar(event.position): dragging_scroll=true; drag_scroll(event.position); return true
			if event.pressed:
				var index=hit(event.position)
				if index>=0 and not buttons[index].disabled: select(index); accept()
			return true
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			scroll.scroll_vertical+=-60 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 60
			return true
	return false

func _process(_delta):
	if not is_instance_valid(dialogue): queue_free(); return
	refresh_visibility()
	layout_conversation()

func layout_conversation():
	if not is_visible_in_tree() or is_instance_valid(optic):
		if not caption_layout.is_empty():
			dialogue.position.x=caption_layout.x; dialogue.size.x=caption_layout.width
			dialogue.bottom_limit=caption_layout.bottom; caption_layout={}
			dialogue.stage_replies(0)
		return
	if caption_layout.is_empty():
		caption_layout={"x":dialogue.position.x,"width":dialogue.size.x,"bottom":dialogue.bottom_limit}
	# Both panels share the bottom edge. Reserve a separate column so replies
	# never cover the caption, including long text and scrollable choice lists.
	var extent=get_parent().size if get_parent() is Control else Vector2(1440,900)
	if extent.x<=0 or extent.y<=0: extent=Vector2(1440,900)
	var bottom=minf(float(caption_layout.bottom) if caption_layout.bottom>0 else extent.y-35,extent.y-35)
	scroll.custom_minimum_size.y=clampf(list.get_combined_minimum_size().y,49,333)
	size.x=clampf(extent.x*.34,420,550); size.y=get_combined_minimum_size().y
	position=Vector2(extent.x-36-size.x,bottom-size.y)
	dialogue.position.x=36; dialogue.size.x=position.x-60
	dialogue.bottom_limit=bottom
	dialogue.stage_replies(size.y)

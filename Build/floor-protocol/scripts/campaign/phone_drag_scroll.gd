extends Node
## Mouse-grab scrolling for phone content; native wheel/scrollbar still work.
## Presses on controls keep their normal click until the drag threshold.
const THRESHOLD=7.0
var pressed=false
var dragging=false
var origin=Vector2.ZERO
var initial_scroll=0
var pressed_button: BaseButton
var restore_mode=BaseButton.ACTION_MODE_BUTTON_RELEASE
var scroll_position=0.0
var velocity=0.0
var last_msec=0
var scroll: ScrollContainer
func setup(target: ScrollContainer):
	scroll=target
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter=Control.MOUSE_FILTER_STOP
func point_at(position: Vector2) -> Vector2:
	return scroll.get_global_transform_with_canvas().affine_inverse()*position
func over_content(position: Vector2) -> bool:
	var bar=scroll.get_v_scroll_bar()
	if bar.max_value<=bar.page: return false
	return Rect2(Vector2.ZERO,scroll.size).has_point(point_at(position)) and not (bar.visible and bar.get_global_rect().has_point(position))
func restore_button():
	if is_instance_valid(pressed_button) and pressed_button.action_mode==BaseButton.ACTION_MODE_BUTTON_PRESS and restore_mode!=pressed_button.action_mode:
		pressed_button.action_mode=restore_mode
		pressed_button.disabled=false
	pressed_button=null
func cancel():
	pressed=false; dragging=false; velocity=0; restore_button()
func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: cancel()
func _exit_tree(): restore_button()
func _input(event):
	if not is_instance_valid(scroll) or not scroll.is_visible_in_tree(): cancel(); return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: velocity=0; return
		if event.button_index!=MOUSE_BUTTON_LEFT: return
		if event.pressed:
			if not over_content(event.position): return
			var hovered=get_viewport().gui_get_hovered_control()
			# Neither a second scroller nor a sheet over the app should
			# start a second drag on the page below it.
			var node=hovered
			while node!=scroll:
				if not node or node is LineEdit or node is TextEdit or node is Range or node is ScrollContainer: return
				if node.is_in_group(&"phone_drag_target"): return
				node=node.get_parent()
			origin=point_at(event.position); initial_scroll=scroll.scroll_vertical; scroll_position=initial_scroll
			pressed=true; dragging=false; velocity=0; last_msec=Time.get_ticks_msec()
			pressed_button=hovered as BaseButton
			if is_instance_valid(pressed_button):
				if pressed_button.disabled or pressed_button.action_mode==BaseButton.ACTION_MODE_BUTTON_PRESS: pressed_button=null
				else: restore_mode=pressed_button.action_mode
		else:
			if not pressed: return
			pressed=false
			if dragging:
				dragging=false; get_viewport().set_input_as_handled(); restore_button.call_deferred()
			else: restore_button()
	elif event is InputEventMouseMotion and pressed:
		var at=point_at(event.position); var distance=at.y-origin.y
		if not dragging and absf(distance)<THRESHOLD: return
		if not dragging:
			dragging=true
			# The initial native press already reached the row. Switching its
			# action mode during this drag prevents a release from opening it.
			if is_instance_valid(pressed_button): pressed_button.action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS; pressed_button.disabled=true
		var now=Time.get_ticks_msec(); var previous=scroll_position
		scroll_position=clampf(initial_scroll-distance,0,maxf(0,scroll.get_v_scroll_bar().max_value-scroll.get_v_scroll_bar().page))
		scroll.scroll_vertical=roundi(scroll_position)
		velocity=clampf((scroll_position-previous)/maxf(.008,(now-last_msec)/1000.0),-1800,1800); last_msec=now
		get_viewport().set_input_as_handled()
func _process(delta):
	if not is_instance_valid(scroll) or not scroll.is_visible_in_tree(): cancel(); return
	if pressed or absf(velocity)<4: return
	# Native wheel, scrollbar and ensure_control_visible may reposition content.
	# Do not let the old fling overwrite that newer position on the next frame.
	if absf(scroll.scroll_vertical-scroll_position)>1.5: velocity=0; scroll_position=scroll.scroll_vertical; return
	scroll_position=clampf(scroll_position+velocity*minf(delta,.05),0,maxf(0,scroll.get_v_scroll_bar().max_value-scroll.get_v_scroll_bar().page))
	scroll.scroll_vertical=roundi(scroll_position); velocity*=exp(-10*delta)
	if scroll_position<=0 or scroll_position>=scroll.get_v_scroll_bar().max_value-scroll.get_v_scroll_bar().page: velocity=0

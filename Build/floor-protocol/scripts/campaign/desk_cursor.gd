extends CanvasLayer
## A gamepad pointer in the same logical pixels as the event consumers.
## The input router owns mode switches and calls leave() before changing page.
const DEVICE=19017
const OUTSIDE=Vector2(-1,-1)
const BUTTONS=[MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]

class Sight extends Node2D:
	var hot=false
	var held=false

	func feedback(over: bool,down: bool):
		if hot==over and held==down: return
		hot=over; held=down
		queue_redraw()

	func _draw():
		# A punched brass eye and a white enamel pin. The clear annulus lets
		# thin slider markings and the text under the hotspot stay legible.
		var shadow=Color("161312e8")
		var rim=Color("ffdfa9") if hot or held else Color("e3bc91")
		var radius=7.0 if held else 10.0
		draw_circle(Vector2.ZERO,radius,Color("221d1980"),true,-1,true)
		draw_circle(Vector2.ZERO,radius,shadow,false,4.0,true)
		draw_circle(Vector2.ZERO,radius,rim,false,1.6,true)
		if hot or held:
			for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				draw_line(axis*(radius+1),axis*(radius+5),shadow,4.0,true)
				draw_line(axis*radius,axis*(radius+4),rim,1.8,true)
		draw_circle(Vector2.ZERO,4.0,shadow,true,-1,true)
		draw_circle(Vector2.ZERO,2.5,Color("ff975e") if held else Color("fff6e5"),true,-1,true)

var active=false
var point=Vector2.ZERO
var _extent=Vector2.ZERO
var _sight=Sight.new()
var _mask=0
var _origins={}
var _wheel=0.0
var _wheel_target=0
var _sending=false
var _cancel_pending=false

func _ready():
	layer=230
	add_child(_sight)
	hide()
	get_viewport().size_changed.connect(_resize)
	_resize()

func _resize():
	var size=get_viewport().get_visible_rect().size
	if size.x<1 or size.y<1 or size==_extent: return
	var ratio=point/_extent if _extent!=Vector2.ZERO else Vector2(.5,.5)
	_extent=size
	point=(ratio*size).clamp(Vector2.ZERO,size-Vector2.ONE)
	_sight.position=point
	_sight.scale=Vector2.ONE*clampf(size.y/900.,.85,1.6)
	if active:
		_cancel()
		_motion.call_deferred()

func enter():
	if active: return
	_resize()
	active=true
	show()
	_motion()

func leave():
	if not active: return
	active=false
	hide()
	_cancel()

func has_press() -> bool:
	return not _origins.is_empty()

func _cancel():
	_wheel=0.
	if _sending:
		# A button_down or custom _input may replace the current page inside
		# push_input. Let the initiating event finish before dropping capture.
		_cancel_pending=true
		return
	_cancel_pending=false
	for button in BUTTONS:
		if _origins.has(button): _release(button,true)

func _send(event: InputEventMouse):
	event.device=DEVICE
	event.window_id=get_window().get_window_id()
	event.global_position=event.position
	event.button_mask=_mask
	_sending=true
	get_viewport().push_input(event,true)
	_sending=false
	if _cancel_pending: _cancel()

func _feedback():
	var over=get_viewport().gui_get_hovered_control()
	var hot=over is BaseButton and not over.disabled or over is Range or (over!=null and over.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)
	_sight.feedback(hot,_mask!=0)

func _motion(relative=Vector2.ZERO,dt=0.0):
	if not active or _sending: return
	var event=InputEventMouseMotion.new()
	event.position=point
	event.relative=relative
	event.screen_relative=get_viewport().get_final_transform().basis_xform(relative)
	if dt>0:
		event.velocity=relative/dt
		event.screen_velocity=event.screen_relative/dt
	_send(event)
	if active: _feedback()

func _button(button: int,down: bool,cancel=false,factor=1.0,outside=OUTSIDE):
	var event=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=down
	event.canceled=cancel
	# Also protect custom release handlers which only test !pressed.
	event.position=outside if cancel else point
	event.factor=factor
	_send(event)

func _release(button: int,cancel: bool):
	var origin=_origins[button]
	_origins.erase(button)
	_mask&=~(1<<(button-1))
	var outside=OUTSIDE
	if cancel:
		# A scrolled chart can start above the viewport. (-1,-1) alone
		# may still count as a pin below its header in local coordinates.
		var target=origin.get_ref() if origin else null
		if is_instance_valid(target) and target.is_inside_tree():
			outside=outside.min(target.get_global_transform_with_canvas().origin+OUTSIDE)
		# Viewport performs the last hovered drop even on a canceled release.
		if button==MOUSE_BUTTON_LEFT and get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
	_button(button,false,cancel,1.,outside)

func press(button: int,down: bool):
	if not active or _sending or button not in BUTTONS or _origins.has(button)==down: return
	var dropping=not down and button==MOUSE_BUTTON_LEFT and get_viewport().gui_is_dragging()
	var destination=get_viewport().gui_get_hovered_control() if dropping else null
	# Controls can be replaced under a stationary cursor. Hit-test again
	# before deciding whether this is a click or a cancelled release.
	_motion()
	if not active: return
	var over=get_viewport().gui_get_hovered_control()
	if down:
		_origins[button]=weakref(over) if over else null
		_mask|=1<<(button-1)
		_button(button,true)
	elif _origins.has(button):
		var origin=_origins[button]
		var target=origin.get_ref() if origin else null
		var cancel=(origin!=null and (not is_instance_valid(target) or target.is_queued_for_deletion() or not target.is_visible_in_tree()))
		if dropping:
			cancel=cancel or destination!=over
		elif target!=over and not target is Range: cancel=true
		_release(button,cancel)
		if cancel: _motion()
	if active: _feedback()

func _scroll_bar(over: Control,amount: float) -> ScrollBar:
	while over and not over is Range:
		if over is ScrollContainer:
			var bar=over.get_v_scroll_bar()
			if not bar.visible: bar=over.get_h_scroll_bar()
			if amount>0 and bar.value<bar.max_value-bar.page or amount<0 and bar.value>bar.min_value:
				return bar
		over=over.get_parent_control()
	return null

func move(stick: Vector2,scroll: float,dt: float):
	if not active or _sending or dt<=0: return
	# No inertial tail: stop precisely on a small key when the stick returns
	# to centre. A full tilt can still cross the desk in just over a second.
	dt=minf(dt,.065)
	var axis=stick.limit_length()
	var speed=_extent.y*(.16+1.16*axis.length_squared())
	if _mask: speed*=.64
	var next=(point+axis*speed*dt).clamp(Vector2.ZERO,_extent-Vector2.ONE)
	if next!=point:
		var delta=next-point
		point=next
		_sight.position=point
		_motion(delta,dt)
	if not active or _mask or is_zero_approx(scroll):
		_wheel=0.
		return
	var amount=clampf(scroll,-1.,1.)*dt*10.
	var button=MOUSE_BUTTON_WHEEL_DOWN if amount>0 else MOUSE_BUTTON_WHEEL_UP
	# The chart and the film strip live inside a scrolling sheet. Keep
	# fractional motion only if a real scroll bar moved; custom wheel
	# consumers count whole notches and must not run at the frame rate.
	var over=get_viewport().gui_get_hovered_control()
	var target=over.get_instance_id() if over else 0
	if _wheel_target!=target or _wheel*amount<=0:
		_wheel_target=target; _wheel=0.
	else:
		_wheel-=amount
		if _wheel*amount>0 and not is_zero_approx(_wheel): return
	var bar=_scroll_bar(over,amount)
	var before=bar.value if bar else 0.
	var factor=absf(amount) if bar else 1.
	_wheel+=signf(amount)
	_button(button,true,false,factor)
	_button(button,false,not active,factor)
	if is_instance_valid(bar) and bar.value!=before: _wheel=0.

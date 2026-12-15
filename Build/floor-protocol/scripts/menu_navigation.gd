extends RefCounted
## One owner for sidebar state, cancellable transitions and camera emphasis.
const EDGE_WIDTH=18.0
const EDGE_DWELL=.14
const SHOW_X=76.0
const HIDDEN_X=-458.0
var stage
var panel
var exploring=false
var openness=1.0
var room_emphasis=0.0
var preview_right=false
var edge_time=0.0
var edge_armed=false
var focus_key="new"
var pending_focus=""
var motion: Tween

func attach(owner,navigation: PanelContainer):
	detach()
	stage=owner; panel=navigation
	exploring=false; openness=1.0; room_emphasis=0.0; preview_right=false; edge_time=0.0; edge_armed=false
	set_menu_input(true)
	apply_pose()
	panel.show()

func detach():
	if is_instance_valid(motion): motion.kill()
	motion=null; panel=null; pending_focus=""

func moving() -> bool:
	return is_instance_valid(motion) and motion.is_running()

func contains(screen: Vector2) -> bool:
	if not is_instance_valid(panel): return false
	return (panel.is_visible_in_tree() and panel.get_global_rect().has_point(screen)) or on_stamp(screen) or stage.atmosphere.contains(screen)

func on_stamp(screen: Vector2) -> bool:
	return is_instance_valid(panel) and panel.seal.is_visible_in_tree() and panel.seal.get_global_rect().has_point(screen)

func follow(key: String):
	if not is_instance_valid(panel): return
	var active=key in stage.PRIMARY and not stage.buttons[key].disabled
	for item in stage.PRIMARY:
		var b=stage.buttons[item]
		b.mark(item==key if active else b.primary)

func keyboard(event: InputEvent) -> bool:
	if not is_instance_valid(panel): return false
	if exploring: return _room_keyboard(event)
	if stage.pointer_mode and event.is_action_pressed("ui_accept") and stage.hover!="":
		stage.choose(stage.hover,stage.game.hud); return true
	if not (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_focus_next")): return false
	var current=panel.get_viewport().gui_get_focus_owner()
	if not stage.pointer_mode and is_instance_valid(current) and panel.is_ancestor_of(current): return false
	var first=stage.hover if stage.hover in stage.PRIMARY and not stage.buttons[stage.hover].disabled else focus_key
	var b=stage.buttons[first]
	if event.is_action_pressed("ui_down") and not b.focus_neighbor_bottom.is_empty():
		b=b.get_node(b.focus_neighbor_bottom)
	elif event.is_action_pressed("ui_up") and not b.focus_neighbor_top.is_empty():
		b=b.get_node(b.focus_neighbor_top)
	stage.pointer_mode=false
	b.grab_focus()
	stage.select(stage.buttons.find_key(b))
	if event.is_action_pressed("ui_accept"):
		stage.choose(first,stage.game.hud)
	return true

func focus_room():
	if not exploring or stage.pointer_mode or pending_focus.is_empty(): return
	var target=stage.object_labels.entries.get(pending_focus)
	if not is_instance_valid(target) or not target.is_visible_in_tree() or target.disabled: return
	pending_focus=""
	target.grab_focus()
	stage.select(target.key)

func _room_keyboard(event: InputEvent) -> bool:
	var direction=Vector2.ZERO
	if event.is_action_pressed("ui_left"): direction=Vector2.LEFT
	elif event.is_action_pressed("ui_right"): direction=Vector2.RIGHT
	elif event.is_action_pressed("ui_up"): direction=Vector2.UP
	elif event.is_action_pressed("ui_down"): direction=Vector2.DOWN
	elif not event.is_action_pressed("ui_accept"): return false
	var labels=stage.object_labels.entries
	var current=labels.get(stage.hover)
	if not is_instance_valid(current) or not current.is_visible_in_tree():
		pending_focus="identity" if stage.drawer_inspecting else "door"
	elif direction==Vector2.ZERO:
		stage.choose(current.key,stage.game.hud)
		return true
	else:
		# Measure from the drawn controls, not scene order. Suppress very
		# oblique jumps, including to the disabled resume shortcut.
		var score=INF
		var origin=current.get_global_rect().get_center()
		for other in labels.values():
			if other==current or other.disabled or not other.is_visible_in_tree(): continue
			var offset=other.get_global_rect().get_center()-origin
			var forward=direction.dot(offset)
			if forward<offset.length()*.32 or forward<=0.: continue
			var candidate=forward+2.2*absf(direction.cross(offset))
			if candidate<score:
				score=candidate; pending_focus=other.key
	stage.pointer_mode=false
	focus_room()
	return true

func set_exploring(value: bool,keyboard: bool=false):
	if not is_instance_valid(panel) or value==exploring: return
	exploring=value; edge_time=0; edge_armed=false
	stage.object_labels.reset_layout()
	pending_focus=("identity" if stage.drawer_inspecting else "door") if value and keyboard else ""
	var focused=panel.get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused): focused.release_focus()
	set_menu_input(not value)
	stage.select(""); stage.feedback_until=0
	if is_instance_valid(motion): motion.kill()
	panel.show()
	motion=stage.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(_animate_openness,openness,0.0 if value else 1.0,.42 if value else .34)
	motion.tween_callback(func():
		if is_instance_valid(panel): panel.visible=not exploring
		if keyboard and not exploring and is_instance_valid(stage.buttons.get(focus_key)): stage.buttons[focus_key].grab_focus())
	stage.game.sound.ui("close" if value else "open")

func set_menu_input(enabled: bool):
	for key in stage.PRIMARY:
		var b=stage.buttons.get(key)
		if not is_instance_valid(b): continue
		b.mouse_filter=Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
		b.focus_mode=Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	for key in stage.props.items:
		var surface=stage.room_buttons[key] if key in stage.PRIMARY else stage.buttons[key]
		surface.focus_mode=Control.FOCUS_NONE if enabled else Control.FOCUS_ALL
	panel.mouse_filter=Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE

func _animate_openness(value: float):
	openness=value; apply_pose()

func apply_pose():
	if not is_instance_valid(panel): return
	var ratio=stage.game.hud.canvas.scale.y/stage.game.hud.canvas.scale.x
	panel.scale.x=ratio
	panel.masthead.scale=Vector2.ONE*minf(1.,1.03/ratio)
	panel.position.x=lerpf(HIDDEN_X*ratio,SHOW_X+maxf(0.,1.-ratio)*170.,openness)
	panel.modulate.a=smoothstep(0.0,.85,openness)
	stage.atmosphere.explore(exploring,openness)

func update(delta: float,screen: Vector2,enabled: bool):
	if is_instance_valid(panel) and not is_equal_approx(panel.scale.x,stage.game.hud.canvas.scale.y/stage.game.hud.canvas.scale.x):
		apply_pose()
	if not is_instance_valid(panel) or not enabled:
		edge_time=0; return
	var dt=minf(delta,.05)
	var local=screen/stage.game.hud.canvas.scale
	# Hysteresis avoids zoom chatter near the panel boundary.
	if local.x>580: preview_right=true
	elif local.x<490: preview_right=false
	var target=1.0 if exploring else .55 if preview_right and stage.pointer_mode else 0.0
	room_emphasis=lerpf(room_emphasis,target,1.0-exp(-dt*5.0))
	var inside=Rect2(Vector2.ZERO,stage.game.get_viewport().get_visible_rect().size).has_point(screen)
	if exploring and inside:
		if local.x>64: edge_armed=true
		if edge_armed and local.x<=EDGE_WIDTH:
			edge_time+=dt
			if edge_time>=EDGE_DWELL: set_exploring(false)
		else: edge_time=0
	else: edge_time=0

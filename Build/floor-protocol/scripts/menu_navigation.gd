extends RefCounted
## One owner for sidebar state, cancellable transitions and camera emphasis.
const EDGE_WIDTH=18.0
const EDGE_DWELL=.14
const SHOW_X=54.0
const HIDDEN_X=-430.0
var stage
var panel: PanelContainer
var shortcuts: Label
var edge_hint: Label
var exploring=true
var openness=0.0
var room_emphasis=1.0
var preview_right=false
var edge_time=0.0
var edge_armed=false
var focus_key="new"
var motion: Tween

func attach(owner,navigation: PanelContainer,keys: Label,edge: Label):
	detach()
	stage=owner; panel=navigation; shortcuts=keys; edge_hint=edge
	exploring=false; openness=1.0; room_emphasis=0.0; preview_right=false; edge_time=0.0; edge_armed=false
	set_menu_input(true)
	apply_pose()
	panel.show()

func detach():
	if is_instance_valid(motion): motion.kill()
	motion=null; panel=null; shortcuts=null; edge_hint=null

func moving() -> bool:
	return is_instance_valid(motion) and motion.is_running()

func contains(screen: Vector2) -> bool:
	return is_instance_valid(panel) and panel.is_visible_in_tree() and panel.get_global_rect().has_point(screen)

func set_exploring(value: bool,keyboard: bool=false):
	if not is_instance_valid(panel) or value==exploring: return
	exploring=value; edge_time=0; edge_armed=false
	var focused=panel.get_viewport().gui_get_focus_owner()
	if value and is_instance_valid(focused) and panel.is_ancestor_of(focused): focused.release_focus()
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
	panel.mouse_filter=Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE

func _animate_openness(value: float):
	openness=value; apply_pose()

func apply_pose():
	if not is_instance_valid(panel): return
	panel.position.x=lerpf(HIDDEN_X,SHOW_X,openness)
	panel.modulate.a=smoothstep(0.0,.85,openness)
	if is_instance_valid(shortcuts): shortcuts.modulate.a=openness
	if is_instance_valid(edge_hint): edge_hint.modulate.a=(1.0-openness)*.75
	stage.wall_ledger.visible=openness>.55
	for line in stage.wall_ledger.get_children(): line.modulate.a=smoothstep(.55,1.0,openness)*.83
	# Restore the original wall title as the foreground menu leaves the room.
	for index in [4,5,6]:
		var title=stage.scene.get_node("Baked_Label3D_"+str(index))
		title.visible=openness<.98; title.modulate.a=1.0-openness

func update(delta: float,screen: Vector2,enabled: bool):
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

func instruction() -> String:
	if exploring: return "点击物品互动 · 移至最左侧唤回菜单 · Esc / Tab 返回"
	return "右移预览值班室 · 点击场景空白处，收起菜单自由探索"

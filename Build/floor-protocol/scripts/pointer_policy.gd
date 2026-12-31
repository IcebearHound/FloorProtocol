extends RefCounted
const PadMotion=preload("res://scripts/pad_motion.gd")

var game
var window: Window
var focused=false
var engaged=false
var resume_pending=false
var screening=false

func setup(owner):
	game=owner
	window=game.get_window()
	release()
	focused=DisplayServer.get_name()=="headless" or _window_has_focus()
	window.focus_exited.connect(lose_focus)
	window.focus_entered.connect(gain_focus)

func lose_focus():
	focused=false
	release()
	if is_instance_valid(game.local_player):
		game.local_player.velocity=Vector3.ZERO
		game.local_player.task_hold=false
		game.local_player.hold_progress=0

func gain_focus():
	focused=DisplayServer.get_name()=="headless" or _window_has_focus()
	release()
	refresh()

func _window_has_focus() -> bool:
	if DisplayServer.get_name()=="headless": return focused
	return is_instance_valid(window) and window.visible and not window.unfocusable and window.mode!=Window.MODE_MINIMIZED and window.has_focus() and DisplayServer.window_is_focused(window.get_window_id())

func _desktop_capture_allowed() -> bool:
	# Rendering/QA scripts can simulate gameplay but must never lock the user's
	# desktop, even if a fixture sets engaged or injects a mouse event.
	var args=OS.get_cmdline_args()
	return DisplayServer.get_name()=="headless" or not (args.has("--script") or args.has("-s") or game.qa_mode)

func owns_focus() -> bool:
	# On Windows the focus-entered signal can precede the restored window's
	# native focus/visibility by a frame. A negative sample is not permanent.
	# Reconcile in both directions; never carry capture through a focus edge.
	if not focused and not is_instance_valid(window): return false
	var live=_window_has_focus()
	if live!=focused:
		if live:
			focused=true
			release()
		else: lose_focus()
	return focused

func _cursor_inside_window() -> bool:
	if DisplayServer.get_name()=="headless": return true
	var id=game.get_window().get_window_id()
	return Rect2i(DisplayServer.window_get_position(id),DisplayServer.window_get_size(id)).has_point(DisplayServer.mouse_get_position())

func release():
	engaged=false; resume_pending=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func suspend():
	# UI temporarily reveals the cursor, retaining the user's gameplay intent.
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func begin_play():
	# Loading completion is not a user gesture. Require a fresh in-window click.
	release()

func resume_from_ui():
	# Defer until all close/switch callbacks have updated their visible panels.
	# This prevents a transient capture while one GUI replaces another.
	# Only resume a session that the player explicitly started. Focus loss/F1
	# revoke that session, including callbacks arriving after focus returns.
	resume_pending=owns_focus() and engaged and game.phase=="playing"
	call_deferred("refresh")

func blocked() -> bool:
	if game.phase!="playing" or game.ui_block or not is_instance_valid(game.local_player): return true
	if is_instance_valid(game.field_devices) and game.field_devices.inspecting(): return true
	if is_instance_valid(game.spectator) and game.spectator.active: return true
	if game.local_player.monitor or game.local_player.captured or game.local_player.death_until>game.state.get("elapsed",0): return true
	if game.hud.rules_visible or not game.hud.modal.is_empty() or game.hud.backpack.visible: return true
	if is_instance_valid(game.campaign_loading) and game.campaign_loading.busy: return true
	if is_instance_valid(game.speech) and game.speech.is_open(): return true
	if is_instance_valid(game.reception) and game.reception.talking: return true
	if is_instance_valid(game.campaign):
		var c=game.campaign
		if c.enabled and is_instance_valid(c.panel) and c.panel.is_visible_in_tree(): return true
		if not c.actions.talking.is_empty(): return true
	return false

func refresh():
	var focus=owns_focus()
	if PadMotion.active and focus: return
	if not _desktop_capture_allowed():
		release()
		return
	var can_capture=focus and not blocked()
	if resume_pending and can_capture: engaged=true; resume_pending=false
	var wanted=Input.MOUSE_MODE_CAPTURED if can_capture and engaged else Input.MOUSE_MODE_VISIBLE
	if screening and focus and engaged and game.phase=="playing": wanted=Input.MOUSE_MODE_HIDDEN
	if wanted==Input.MOUSE_MODE_CAPTURED and Input.mouse_mode!=wanted and not _cursor_inside_window():
		release()
		return
	if Input.mouse_mode!=wanted: Input.mouse_mode=wanted

func gameplay() -> bool:
	if is_instance_valid(game.campaign) and game.campaign.active and game.campaign.sharing_robot_feed(): return false
	return owns_focus() and (engaged or PadMotion.active or DisplayServer.get_name()=="headless")

func input(event: InputEvent) -> bool:
	if not owns_focus(): return false
	if event.is_action_pressed("pause") or (event is InputEventKey and event.pressed and event.physical_keycode==KEY_F1):
		if event is InputEventKey and event.physical_keycode==KEY_F1: release(); return true
		suspend(); return false
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not event.has_meta(&"field_pad") and not engaged and not PadMotion.active and not blocked():
		engaged=true
		refresh()
		return true # The click resumes camera control without consuming an item.
	return false

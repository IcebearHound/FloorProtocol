extends Control
## Local to one projection. The owner routes both key edges here; never poll
## the jump action (it may already be down when a new reel starts).
const HOLD_MS=1000
const TAP_MS=320
const HINT="长按空格跳过"
const FONT=preload("res://scripts/registry_skin.gd").BODY
const SHADOW=Color("080b13ed")
const GOLD=Color("ffcf83")
var started=-1
# An in-engine shot can supply its own elapsed seconds. Other media and
# the physical key-down timestamp keep their original wall clock.
var playback_seconds: Callable
var playback_start=0.
var hint_until=0
var pointer
var on_skip: Callable
var on_tap: Callable
var inset: Vector2

static func mount(surface: Control,game,skip: Callable,tap: Callable=Callable(),margin:=Vector2(22,28)):
	var cue=new()
	cue.name="MediaSkip"
	cue.pointer=game.get("pointer")
	cue.on_skip=skip
	cue.on_tap=tap
	cue.inset=margin
	cue.mouse_filter=MOUSE_FILTER_IGNORE
	cue.z_index=3
	cue.accessibility_name=HINT
	surface.add_child(cue)
	cue.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cue.set_process(false)
	cue.visibility_changed.connect(cue.reset_if_hidden)
	cue.tree_exiting.connect(cue.reset)
	return cue

func reset_if_hidden():
	if not is_visible_in_tree(): reset()

func reset():
	started=-1
	playback_start=0.
	hint_until=0
	set_process(false)
	queue_redraw()

func hint():
	hint_until=Time.get_ticks_msec()+2800
	set_process(true)
	queue_redraw()

func _notification(what: int):
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_OUT]: reset()

func focused() -> bool:
	return is_visible_in_tree() and (not pointer or pointer.owns_focus())

func held_ms(now: int) -> float:
	if not playback_seconds.is_valid(): return float(now-started)
	return maxf(0.,float(playback_seconds.call())-playback_start)*1000.

func handle(event: InputEvent) -> bool:
	if not event is InputEventKey: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if key!=KEY_SPACE: return false
	if event.echo: return true
	if not focused():
		reset()
		return true
	# Adapters can still operate the replay transport, but cannot start
	# or complete the physical Space hold.
	if event.has_meta(&"field_pad") or event.has_meta(&"field_mouse"):
		if event.pressed and started<0 and on_tap.is_valid(): on_tap.call()
		return true
	var now=Time.get_ticks_msec()
	if event.pressed:
		if started<0 and not event.alt_pressed and not event.is_command_or_control_pressed():
			started=now
			if playback_seconds.is_valid(): playback_start=float(playback_seconds.call())
			hint()
	elif started>=0:
		# A key-up can arrive between the deadline and the next draw.
		var held=held_ms(now)
		reset()
		if held>=HOLD_MS: on_skip.call()
		elif held<=TAP_MS and on_tap.is_valid(): on_tap.call()
	return true

func _process(_delta: float):
	var now=Time.get_ticks_msec()
	if not focused() or (started<0 and now>=hint_until):
		reset()
	elif started>=0 and held_ms(now)>=HOLD_MS:
		reset()
		on_skip.call()
	elif started>=0:
		queue_redraw()

func _draw():
	if started<0 and not hint_until: return
	var at=(size-inset-Vector2(116,0)).round()
	draw_string_outline(FONT,at,HINT,HORIZONTAL_ALIGNMENT_LEFT,-1,19,5,SHADOW)
	draw_string(FONT,at,HINT,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("fff4df"))
	var center=at-Vector2(21,7)
	draw_arc(center,10.,0.,TAU,42,SHADOW,6.,true)
	draw_arc(center,10.,0.,TAU,42,Color("fff4dfaa"),2.,true)
	if started>=0:
		var fraction=clampf(held_ms(Time.get_ticks_msec())/HOLD_MS,0.,1.)
		draw_arc(center,10.,-PI*.5,TAU*fraction-PI*.5,42,GOLD,4.,true)

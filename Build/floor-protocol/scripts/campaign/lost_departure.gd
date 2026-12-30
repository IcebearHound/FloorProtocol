extends Control
## Playback lives with the retry sheet, never in the world snapshot. If the
## host retries mid-shot, the whole surface goes away with the old chapter.
const Closeout=preload("res://scripts/campaign/facility_closeout.gd")
const Verb=preload("res://scripts/field_key.gd")
var blocked=[]
var ticket: Dictionary
var hud
var restore_focus: Control
var playing=false

static func replay_button(action: Callable) -> Button:
	var key=Verb.new()
	key.name="ReplayDeparture"
	key.configure("R","再看一次",action,Color("ffc18f"))
	key.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	return key

func install(owner_hud,screen: Control,page: Dictionary,below: Array):
	name="LostDeparture"
	hud=owner_hud
	ticket=page
	blocked=below
	size=Vector2(1440,900)
	z_index=128
	mouse_filter=MOUSE_FILTER_STOP
	screen.add_child(self)
	play()

func play():
	if playing or is_queued_for_deletion(): return
	playing=true
	restore_focus=get_viewport().gui_get_focus_owner()
	for control in blocked:
		if is_instance_valid(control): control.hide()
	show()
	var frame=preload("res://scripts/campaign/last_frame.gd").new()
	frame.install(hud,self,ticket,finished)

func finished():
	playing=false
	hide()
	for control in blocked:
		if is_instance_valid(control): control.show()
	if is_instance_valid(restore_focus) and restore_focus.is_visible_in_tree(): restore_focus.grab_focus()

func chapter_lease(panel: Control,contents: Control):
	panel.visibility_changed.connect(func():
		if not panel.visible: queue_free())
	contents.tree_exiting.connect(queue_free,CONNECT_ONE_SHOT)

func _unhandled_key_input(event: InputEvent):
	if visible or not is_inside_tree() or is_queued_for_deletion(): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_R:
		play()
		get_viewport().set_input_as_handled()

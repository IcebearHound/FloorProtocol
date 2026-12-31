extends Node
## Local-only feedback. Dynamically created controls join the same bounded pool.
signal cue_accepted(key: String,group: StringName)
signal cue_played(key: String)
# Leave room for an opening cabinet, a step, or an approaching warning.
const LEVELS={
	"hover":-19.0, "confirm":-14.0, "cancel":-14.0, "open":-13.0, "close":-14.0,
	"tab":-17.0, "adjust":-20.0, "notify":-13.0, "error":-14.0, "move":-14.0, "success":-14.0
}
# Settings use the existing UI bus, pool and action arbitration. A paper
# sweep, switch closure and fader detent need different transient lengths.
const REGISTRY={
	"tab":preload("res://assets/ui/registry/register_leaf.wav"),
	"confirm":preload("res://assets/ui/registry/register_latch.wav"),
	"hover":preload("res://assets/ui/registry/register_tick.wav"),
	"adjust":preload("res://assets/ui/registry/register_tick.wav")
}
var game: Node
var samples={}
var pool: Array[AudioStreamPlayer]=[]
var cursor=0
var zipper: AudioStreamPlayer
var last_times={}
var semantic_frame=-1
var wallet_notify_frame=-1
var last_notice=""
var notice_at=-2000

static func paths() -> Dictionary:
	var files={}
	for key in LEVELS: files[key]="res://assets/audio/desk/%s.wav"%key
	return files

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name()!="headless" or OS.get_cmdline_user_args().has("--audio-qa"):
		var files=paths()
		for key in files: samples[key]=load(files[key])
		for i in 8:
			var player=AudioStreamPlayer.new(); player.bus="UI"; add_child(player); pool.append(player)
	get_tree().node_added.connect(_added)
	_scan.call_deferred(game)

func _scan(node: Node):
	if not is_instance_valid(node): return
	if node is Control: _bind(node)
	for child in node.get_children(): _scan(child)

func _added(node: Node):
	if node is Control: _bind_id.call_deferred(node.get_instance_id())

func _bind_id(node_id: int):
	if is_instance_id_valid(node_id): _bind(instance_from_id(node_id))

func _bind(node: Node):
	if not is_instance_valid(node) or not node.is_inside_tree() or not game.is_ancestor_of(node): return
	if node.has_meta("ui_audio_bound"): return
	node.set_meta("ui_audio_bound",true)
	if node.has_signal("audio_feedback"): node.connect("audio_feedback",play)
	if node is BaseButton:
		node.mouse_entered.connect(_hover.bind(node))
		node.focus_entered.connect(_hover.bind(node))
		# Defer generic clicks so open/close/error feedback from the action wins.
		node.pressed.connect(func(): _pressed.call_deferred(node.get_instance_id(),Engine.get_process_frames(),str(node.get_meta("ui_cue","confirm"))))
		if node is OptionButton:
			node.item_selected.connect(func(_index): play("confirm",node.get_meta("ui_group",&"")))
			node.get_popup().id_focused.connect(func(_id): play("hover",node.get_meta("ui_group",&"")))
	elif node is Slider or node is ScrollBar:
		node.gui_input.connect(func(event):
			if event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.button_mask!=0):
				node.set_meta("ui_audio_input_at",Time.get_ticks_msec()))
		node.value_changed.connect(func(_value):
			if node.is_visible_in_tree() and Time.get_ticks_msec()-int(node.get_meta("ui_audio_input_at",-1000))<150: play("adjust",node.get_meta("ui_group",&"")))
	elif node is LineEdit:
		node.focus_entered.connect(_hover.bind(node))
		# Validation may reject Enter just as a button action can. Let its
		# semantic result win instead of also reporting a successful submit.
		node.text_submitted.connect(func(_value): _submitted.call_deferred(Engine.get_process_frames(),str(node.get_meta("ui_cue","confirm"))))
	elif node is TabBar:
		node.tab_clicked.connect(func(_index): play("tab"))

func _hover(control: Control):
	if not control.is_visible_in_tree() or control.mouse_filter==Control.MOUSE_FILTER_IGNORE: return
	if control is BaseButton and control.disabled: return
	if control.get_meta("ui_group",&"")==&"settings": return # One cue per row, not one per arrow.
	# Screen rebuilds beneath a stationary pointer must remain silent.
	if not control.has_focus() and Input.get_last_mouse_velocity().length_squared()<1: return
	play("hover")

func _pressed(control_id: int,frame: int,fallback: String):
	var control=instance_from_id(control_id) if is_instance_id_valid(control_id) else null
	if semantic_frame>=frame: return
	# The callback may have replaced/freed the button; its activation still counts.
	var key=fallback
	if is_instance_valid(control):
		if control.disabled: return
		key=str(control.get_meta("ui_cue","open" if control is OptionButton else "confirm"))
		if not control.has_meta("ui_cue"):
			# TextureButton and other BaseButtons can have a tooltip but no caption.
			var caption=control.text if control is Button else ""
			for word in ["返回","关闭","收起","取消","继续游戏","完成","×"]:
				if word in caption or word in control.tooltip_text: key="cancel"; break
	play(key,control.get_meta("ui_group",&"") if is_instance_valid(control) else &"")

func _submitted(frame: int,key: String):
	if semantic_frame<frame: play(key)

func play(key: String,group: StringName=&""):
	if key not in LEVELS: return
	var now=Time.get_ticks_msec()
	# A rejected/accepted action still owns this frame when its sound is rate
	# limited. Deferred generic clicks must not misreport a quiet error as success.
	if key not in ["hover","adjust"]:
		semantic_frame=Engine.get_process_frames(); last_times.action=now
	var wallet_notify=key=="notify" and group==&"wallet"
	var time_key="wallet_notify" if wallet_notify else key
	if group==&"task": time_key="task_complete"
	var observation=key=="notify" and group==&"observation"
	if observation: time_key="observation"
	var gap=100 if key in ["hover","adjust"] else 70
	if now-int(last_times.get(time_key,-1000))<gap: return
	# A slow/reentrant callback can exceed 70 ms without advancing the frame.
	if wallet_notify and wallet_notify_frame==Engine.get_process_frames(): return
	if key in ["hover","adjust"] and now-int(last_times.get("action",-1000))<120: return
	last_times[time_key]=now
	if pool.is_empty(): return
	var player=pool[cursor]; cursor=(cursor+1)%pool.size()
	player.stop()
	if player==zipper: zipper=null
	player.volume_db=LEVELS[key]
	# A lighter, shorter cue than a phone message. Reset the shared voice on reuse.
	player.pitch_scale=1.18 if observation else 1.
	if observation: player.volume_db-=4.
	if group==&"inventory" and key in ["open","close"]:
		# Reverse a zipper without cutting unrelated UI feedback.
		if is_instance_valid(zipper): zipper.stop()
		zipper=player
		player.stream=game.sound.samples["bag_"+key]
		player.volume_db=-15. if key=="open" else -16.
	elif group in [&"settings",&"finding"] and REGISTRY.has(key):
		player.stream=REGISTRY[key]
	else:
		player.stream=samples[key]
	player.play()
	if wallet_notify:
		last_times.notify=now
		wallet_notify_frame=Engine.get_process_frames()
	cue_accepted.emit(key,group)
	cue_played.emit(key)

func notify(message: String):
	var now=Time.get_ticks_msec()
	if message.is_empty() or (message==last_notice and now-notice_at<2000): return
	last_notice=message; notice_at=now
	play("notify")

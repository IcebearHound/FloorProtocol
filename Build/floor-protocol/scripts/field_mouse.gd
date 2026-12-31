extends RefCounted
## Field clicks and configurable thumb keys. A press has exactly one owner, even if it opens a
## panel, the user changes the binding, or focus moves to another window.
const BUTTONS=[MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]
const DEFAULTS=[KEY_E,KEY_Q]
const KEYS=[KEY_NONE,KEY_E,KEY_Q,KEY_F,KEY_R,KEY_TAB,KEY_J,KEY_B,KEY_SHIFT,KEY_CTRL,KEY_SPACE,KEY_ALT]
const TITLES=["未分配","E　互动","左键　次操作","F　手电","R　查看","Tab　手机 / 终端","J　值夜簿","B　背包","Shift　奔跑","Ctrl　蹲下","空格　跳跃","Alt　回望"]
var keys=DEFAULTS.duplicate()
var active={}
static var mapped_secondary=false

func load_settings(config: ConfigFile):
	for i in 2:
		var choice=config.get_value("control","thumb_"+str(i),DEFAULTS[i])
		keys[i]=choice if typeof(choice)==TYPE_INT and choice in KEYS else DEFAULTS[i]

func write_settings(config: ConfigFile):
	for i in 2: config.set_value("control","thumb_"+str(i),keys[i])

func clear(skip:=KEY_NONE):
	mapped_secondary=false
	var release=active.values()
	active.clear()
	for code in KEYS:
		if code in release and code!=skip: send(code,false)

func send(code: int,down: bool):
	var event=InputEventKey.new()
	event.set_meta(&"field_mouse",true)
	event.keycode=code; event.physical_keycode=code; event.pressed=down
	Input.parse_input_event(event)

# Field commands are local to the active interaction. Never inject a
# keyboard press for a click: that also starts held jobs and badge polling.
# X on the pad and saved thumb bindings still carry the old secondary key.
static func code(event: InputEvent) -> int:
	if event is InputEventMouseButton:
		return MOUSE_BUTTON_LEFT if event.button_index==MOUSE_BUTTON_LEFT and not event.has_meta(&"field_pad") else KEY_NONE
	if not event is InputEventKey: return KEY_NONE
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if key==KEY_Q:
		return MOUSE_BUTTON_LEFT if event.has_meta(&"field_pad") or event.has_meta(&"field_mouse") else KEY_NONE
	return key

static func pressed(event: InputEvent) -> int:
	return code(event) if event.is_pressed() and not event.is_echo() else KEY_NONE

static func held(command: int) -> bool:
	if command==MOUSE_BUTTON_LEFT:
		return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (mapped_secondary and Input.is_physical_key_pressed(KEY_Q))
	return Input.is_physical_key_pressed(command)

static func caption(command: int) -> String:
	return "左键" if command==MOUSE_BUTTON_LEFT else OS.get_keycode_string(command)

func press(button: int,code: int):
	if active.has(button): return
	var shared=code in active.values()
	if not shared and Input.is_physical_key_pressed(code): return
	active[button]=code
	if not shared: send(code,true)

func release(button: int) -> bool:
	if not active.has(button): return false
	var code=active[button]
	active.erase(button)
	if code not in active.values(): send(code,false)
	return true

func input(g,event: InputEvent) -> bool:
	if event is InputEventKey:
		var code=event.physical_keycode if event.physical_keycode else event.keycode
		if code==KEY_Q and not event.echo:
			mapped_secondary=event.pressed and (event.has_meta(&"field_mouse") or event.has_meta(&"field_pad"))
		if active.is_empty() or event.has_meta(&"field_mouse"): return false
		if event.pressed and not event.echo and code in active.values():
			# A real key takes over an existing press. Do not inject a
			# second interaction, or release it on the earlier mouse-up.
			for index in active.keys():
				if active[index]==code: active.erase(index)
			return true
		if event.pressed and event.keycode in [KEY_F1,KEY_ESCAPE]: clear()
		return false
	if not event is InputEventMouseButton: return false
	var index=BUTTONS.find(event.button_index)
	if index<0: return false
	if not event.pressed: return release(event.button_index)
	if not keys[index] or not g.pointer.gameplay() or g.pointer.blocked(): return false
	# The technician's live picture owns the side zoom until it ends.
	if is_instance_valid(g.campaign) and g.campaign.enabled and g.campaign.dialogue_audio.replay.active: return false
	if g.hud.grabbed() or g.hud.recorder.open: return false
	press(event.button_index,keys[index])
	return true

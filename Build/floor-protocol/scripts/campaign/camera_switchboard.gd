extends HBoxContainer
## These are switches, not thumbnails. Only looking through the selected
## *live* lens can register a visitor, a clear room or a crossing.
const Registry=preload("res://scripts/registry_skin.gd")
const ONLINE=Color("9fdfcc")
const OFFLINE=Color("e49576")
var c
var switches={}
var channels=[]
var bank: VBoxContainer
var stage: VBoxContainer
var power: Label
var hint: Label
var next_sample=0.
var robot_view: Button
var takeover: Button
var receiver: Control
var reading=[]

func build(chapter):
	c=chapter; name="CameraSwitchboard"
	size_flags_vertical=SIZE_EXPAND_FILL; custom_minimum_size.y=535
	add_theme_constant_override("separation",18)
	var rail=VBoxContainer.new(); rail.custom_minimum_size.x=250; add_child(rail)
	var scroll=ScrollContainer.new(); scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus=true; rail.add_child(scroll)
	bank=VBoxContainer.new(); bank.size_flags_horizontal=SIZE_EXPAND_FILL
	bank.add_theme_constant_override("separation",5); scroll.add_child(bank)
	for key in c.public.cameras:
		var title=c.Layout.camera_label(key) if c.Layout.active(c) else {"entry":"玄关","elevator":"楼道","living":"客厅"}.get(key,key)
		var b=Button.new(); b.name="Lens_"+key; b.flat=true; b.accessibility_name=title
		b.mouse_default_cursor_shape=CURSOR_POINTING_HAND; b.custom_minimum_size.y=54
		for state in ["normal","focus","hover","pressed"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.pressed.connect(select.bind(key))
		b.draw.connect(draw_key.bind(b,key,title,channels.size()+1))
		b.focus_entered.connect(b.queue_redraw); b.focus_exited.connect(b.queue_redraw)
		b.mouse_entered.connect(b.queue_redraw); b.mouse_exited.connect(b.queue_redraw)
		channels.append(key); switches[key]=b; bank.add_child(b)
		if key==c.channel: scroll.ensure_control_visible.call_deferred(b)
	power=c.label("",17); rail.add_child(power); power.add_theme_color_override("font_color",Registry.MUTED)
	stage=VBoxContainer.new(); stage.size_flags_horizontal=SIZE_EXPAND_FILL; add_child(stage)
	hint=c.label("",19); hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; hint.size_flags_horizontal=SIZE_EXPAND_FILL
	hint.custom_minimum_size.x=420
	_process(0.)

func _process(delta: float):
	if not is_visible_in_tree(): return
	if is_instance_valid(receiver): refresh_relay()
	next_sample-=delta
	if next_sample>0: return
	next_sample=.25
	var state=c.public.get("five_day",{}).get("world",{}).get("preparation",{})
	if c.five_day.enabled() and state.get("backup_connected",false):
		var remaining=int(float(state.get("backup_seconds",0))/maxf(.001,c.five_day.preparation.surveillance.backup_load(state)))
		power.text="备用电源    %02d : %02d"%[remaining/60,remaining%60]
	else: power.text=""
	for b in switches.values(): b.queue_redraw()

func draw_key(b: Button,key: String,title: String,number: int):
	var active=key==c.channel
	var lit=b.has_focus() or b.is_hovered()
	var live=c.Household.camera_online(c.public,key)
	var ink=ONLINE if live else OFFLINE
	var rect=Rect2(Vector2.ZERO,b.size)
	if active or lit: b.draw_rect(rect,Color(ink,.13 if active else .07))
	if active: b.draw_rect(Rect2(0,0,3,b.size.y),ink)
	b.draw_string(Registry.INDEX,Vector2(15,34),"%02d"%number,HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink if active or lit else Registry.MUTED)
	b.draw_string(Registry.BODY,Vector2(58,34),title,HORIZONTAL_ALIGNMENT_LEFT,b.size.x-91,19,Registry.INK if active or lit else Registry.MUTED)
	var at=Vector2(b.size.x-15,27)
	if live: b.draw_circle(at,4,ink,active,-1.0 if active else 1.5,true)
	else: b.draw_line(at-Vector2(5,0),at+Vector2(5,0),ink,2)
	if was_seen(key): b.draw_polyline(PackedVector2Array([at+Vector2(-25,0),at+Vector2(-21,4),at+Vector2(-15,-4)]),ONLINE,1.7,true)

func was_seen(key: String) -> bool:
	if not c.five_day.enabled(): return false
	var f=c.public.five_day
	match f.event:
		"D4-02": return key in f.world.get("preparation",{}).get("viewed",[])
		"D4-03": return key in f.world.get("intrusion",{}).get("viewed",[])
		"D4-04": return key in f.world.get("lure",{}).get("clear_views",[]) or (key=="yard" and f.done.has("outside"))
		"D5-04": return key in f.world.get("refuge_pressure",{}).get("viewed",[])
	return false

# During the fourth night the live channel doubles as the sound relay.
# Existing spectator access stays available while somebody else drives.
func build_relay(toolbar: Container):
	receiver=Control.new()
	receiver.custom_minimum_size=Vector2(216,52); receiver.mouse_filter=MOUSE_FILTER_IGNORE
	receiver.draw.connect(draw_receiver)
	toolbar.add_child(receiver); toolbar.move_child(receiver,0)
	if is_instance_valid(robot_view):
		takeover=preload("res://scripts/field_key.gd").new(); takeover.name="DriveRelay"
		takeover.configure("E","接管机器狗",connect_driver,ONLINE)
		toolbar.add_child(takeover)
	refresh_relay()

func can_drive() -> bool:
	var f=c.public.five_day
	if f.event!="D4-04" or not f.done.has("clear") or f.done.has("distance"): return false
	if f.done.has("bot") and not f.done.has("outside"): return false
	if not c.public.spiderbot.get("inputs",{}).is_empty(): return false
	if is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0: return false
	return c.five_day.preparation.robot.link_ready() and c.spiderbot.usable(c.game.multiplayer.get_unique_id())

func connect_driver():
	if is_visible_in_tree() and can_drive(): c.request("spider","connect","")

func refresh_relay():
	if is_instance_valid(takeover):
		takeover.visible=can_drive()
		robot_view.visible=not takeover.visible
	var f=c.public.five_day
	var prep=f.world.get("preparation",{})
	var fixed=prep.get("alarm_on",false)
	var moving=prep.get("bot_alarm",false)
	receiver.visible=f.event=="D4-04" and (fixed or moving)
	if not receiver.visible: return
	var charge=ceili(float(prep.alarm_energy if fixed else c.public.spiderbot.battery))
	var source="双声源" if fixed and moving else "楼下警报" if fixed else "机载警报"
	var state=[source,charge,fixed]
	if state==reading: return
	reading=state
	receiver.accessibility_name="%s %d%%"%[source,charge]
	receiver.queue_redraw()

func draw_receiver():
	if reading.is_empty(): return
	var color=OFFLINE if reading[2] else ONLINE
	var center=Vector2(24,receiver.size.y*.5)
	receiver.draw_circle(center,4,color)
	for angle in [0.,PI]:
		for radius in [11,18]:
			receiver.draw_arc(center,radius,angle-.86,angle+.86,16,color,2,true)
	receiver.draw_string(Registry.BODY,center+Vector2(31,7),reading[0],HORIZONTAL_ALIGNMENT_LEFT,-1,19,color)
	receiver.draw_string(Registry.INDEX,center+Vector2(124,7),"%d%%"%reading[1],HORIZONTAL_ALIGNMENT_RIGHT,51,20,color)
	receiver.draw_line(center+Vector2(188,-13),center+Vector2(188,13),Color(ONLINE,.35),1)

func select(key: String):
	if is_visible_in_tree() and c.public.cameras.has(key):
		c.channel=key
		c.handbook.open("monitor",false)

func input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not c.game.pointer.focused or c.paused or c.failure: return false
	if not event is InputEventKey or not event.pressed: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if key==KEY_E and is_instance_valid(takeover) and takeover.is_visible_in_tree():
		if not event.echo: connect_driver()
		return true
	if key<KEY_1 or key>KEY_9 or key-KEY_1>=channels.size(): return false
	if not event.echo: select(channels[key-KEY_1])
	return true

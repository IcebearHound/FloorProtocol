extends HBoxContainer
## These are switches, not thumbnails. Only looking through the selected
## *live* lens can register a visitor, a clear room or a crossing.
const Registry=preload("res://scripts/registry_skin.gd")
const Bank=preload("res://scripts/campaign/lens_bank.gd")
const ONLINE=Color("9fdfcc")
const OFFLINE=Color("e49576")
var c
var switches={}
var channels=[]
var bank: Bank
var dropout: Bank.Dropout
var stage: VBoxContainer
var power: Bank.Supply
var hint: Label
var next_sample=0.
var robot_view: Button
var takeover: Button
var receiver: Control
var reading=[]
var watch
var beat=""

func build(chapter):
	c=chapter; name="CameraSwitchboard"
	beat=c.public.get("five_day",{}).get("event","")
	size_flags_vertical=SIZE_EXPAND_FILL; custom_minimum_size.y=535
	add_theme_constant_override("separation",18)
	var rail=VBoxContainer.new(); rail.custom_minimum_size.x=250; add_child(rail)
	var scroll=ScrollContainer.new(); scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus=true; rail.add_child(scroll)
	bank=Bank.new(); scroll.add_child(bank)
	scroll.resized.connect(bank.fit.bind(scroll))
	for key in c.public.cameras:
		var title=c.Layout.camera_label(key) if c.Layout.active(c) else {"entry":"玄关","elevator":"楼道","living":"客厅"}.get(key,key)
		var b=Bank.Switch.new(title,channels.size()+1); b.name="Lens_"+key
		b.pressed.connect(select.bind(key))
		channels.append(key); switches[key]=b; bank.add_child(b)
		if key==c.channel: scroll.ensure_control_visible.call_deferred(b)
	power=Bank.Supply.new(); rail.add_child(power)
	stage=VBoxContainer.new(); stage.size_flags_horizontal=SIZE_EXPAND_FILL; add_child(stage)
	hint=c.label("",19); hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; hint.size_flags_horizontal=SIZE_EXPAND_FILL
	hint.custom_minimum_size.x=420
	_process(0.)

func _process(delta: float):
	if not is_visible_in_tree(): return
	# The last bedroom confirmation advances the story while the handset
	# is open. Present the newly available alarm on that same screen.
	if beat=="D4-03" and c.public.five_day.event=="D4-04":
		beat="D4-04"
		call_deferred("refresh_alarm")
	if is_instance_valid(receiver): refresh_relay()
	refresh_signal()
	next_sample-=delta
	if next_sample>0: return
	next_sample=.25
	var state=c.public.get("five_day",{}).get("world",{}).get("preparation",{})
	power.visible=c.five_day.enabled() and state.get("backup_connected",false)
	if power.visible:
		power.read(float(state.get("backup_seconds",0)),c.five_day.preparation.surveillance.backup_load(state))
	else: power.text=""
	for key in switches:
		switches[key].indicate(key==c.channel,c.Household.camera_online(c.public,key),was_seen(key))

func refresh_alarm():
	if c.switchboard==self and is_visible_in_tree() and c.handbook.page=="monitor":
		c.handbook.open("monitor",false)

func refresh_signal():
	# build_monitor attaches the feed after building the selector.
	if not is_instance_valid(dropout):
		if not is_instance_valid(c.camera_feed) or c.camera_feed.get_parent()!=stage: return
		dropout=Bank.Dropout.new(); c.camera_feed.add_child(dropout)
		dropout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var replay=is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0
	var loss=""
	if not replay and not c.Household.camera_online(c.public,c.channel):
		loss="断线" if c.Household.cameras_online(c.public) else "断电"
		if c.public.get("five_day",{}).get("world",{}).get("preparation",{}).get("care_camera_paused",false):
			loss="暂停"
	dropout.indicate(loss,c.optical_samples.has(c.channel))
	if c.five_day.enabled() and c.public.five_day.event in ["D4-02","D4-03","D4-04"]:
		var world=c.public.five_day.world
		if not is_instance_valid(watch) and (world.has("watch_link") or world.get("preparation",{}).has("watch")):
			watch=preload("res://scripts/campaign/camera_watch_glass.gd").new()
			c.camera_feed.add_child(watch); watch.install(c)
		if is_instance_valid(watch): watch.update(replay,loss)
	elif is_instance_valid(watch): watch.hide()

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
	# The fixed speaker and the robot drain different packs. During
	# takeover report both, even if one drops and the other stays put.
	var wall=ceili(float(prep.alarm_energy)) if fixed else -1
	var bot=ceili(float(c.public.spiderbot.battery)) if moving else -1
	if reading==[wall,bot]: return
	reading=[wall,bot]
	var names=[]
	if fixed: names.append("楼下警报 %d%%"%wall)
	if moving: names.append("机载警报 %d%%"%bot)
	receiver.accessibility_name="，".join(names)
	receiver.queue_redraw()

func draw_receiver():
	if reading.is_empty(): return
	var both=reading[0]>=0 and reading[1]>=0
	var mid=receiver.size.y*.5
	for i in 2:
		if reading[i]<0: continue
		var color=OFFLINE if i==0 else ONLINE
		var center=Vector2(21,mid+(-12. if i==0 else 12.) if both else mid)
		receiver.draw_circle(center,3. if both else 4.,color)
		for angle in [0.,PI]:
			for radius in [7,12] if both else [11,18]:
				receiver.draw_arc(center,radius,angle-.78,angle+.78,14,color,1.8,true)
		var label="楼下警报" if i==0 else "机载警报"
		receiver.draw_string(Registry.BODY,center+Vector2(29,6),label,HORIZONTAL_ALIGNMENT_LEFT,-1,16 if both else 19,color)
		receiver.draw_string(Registry.INDEX,center+Vector2(122,6),"%d%%"%reading[i],HORIZONTAL_ALIGNMENT_RIGHT,51,18 if both else 20,color)
	receiver.draw_line(Vector2(211,mid-19),Vector2(211,mid+19),Color(ONLINE,.35),1)

func select(key: String):
	if is_visible_in_tree() and c.public.cameras.has(key):
		c.channel=key
		c.handbook.open("monitor",false)

func input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not c.game.pointer.focused or c.paused or c.failure: return false
	if not event is InputEventKey or not event.pressed: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if is_instance_valid(watch) and watch.input(key,event.echo): return true
	if key==KEY_E and is_instance_valid(takeover) and takeover.is_visible_in_tree():
		if not event.echo: connect_driver()
		return true
	var index=9 if key==KEY_0 else 10 if key==KEY_MINUS else key-KEY_1 if key>=KEY_1 and key<=KEY_9 else -1
	if index<0 or index>=channels.size(): return false
	if not event.echo: select(channels[index])
	return true

extends HBoxContainer
## Only the selected live or recorded image can register a visitor. Directory
## previews and multi-view use the recorder's existing background cadence.
const Registry=preload("res://scripts/registry_skin.gd")
const Bank=preload("res://scripts/campaign/lens_bank.gd")
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Desk=Bank.Desk
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const ONLINE=Color("9fdfcc")
const OFFLINE=Color("e49576")
var c
var switches={}
var channels=[]
var bank: Bank
var dropout: Bank.Dropout
var markers=[]
var stage: VBoxContainer
var power: Bank.Supply
var hint: Label
var next_sample=0.
var speaker: TextureButton
var robot_view: Button
var takeover: Button
var receiver: Control
var reading=[]
var watch
var tape
var motion: TextureButton
var beat=""
var rail: VBoxContainer
var channel_title: Label
var source: Label
var overview: Button
var widen: Button
var mosaic: GridContainer
var tiles={}
var previous_source=""
var previous_title=""

func build(chapter):
	c=chapter; name="CameraSwitchboard"
	beat=c.public.get("five_day",{}).get("event","")
	size_flags_vertical=SIZE_EXPAND_FILL; custom_minimum_size.y=535
	add_theme_constant_override("separation",14)
	rail=VBoxContainer.new(); rail.custom_minimum_size.x=250; add_child(rail)
	var scroll=ScrollContainer.new(); scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus=true; rail.add_child(scroll)
	bank=Bank.new(); bank.compact=Desk.shared_shift(c); scroll.add_child(bank)
	scroll.resized.connect(bank.fit.bind(scroll))
	var drag=preload("res://scripts/campaign/phone_drag_scroll.gd").new()
	scroll.add_child(drag); drag.setup(scroll)
	for key in c.public.cameras:
		var title=c.Layout.camera_label(key) if c.Layout.active(c) else {"entry":"玄关","elevator":"楼道","living":"客厅"}.get(key,key)
		var b=Bank.Switch.new(title,channels.size()+1); b.name="Lens_"+key
		b.pressed.connect(select.bind(key))
		channels.append(key); switches[key]=b; bank.add_child(b)
		if key==c.channel: show_selection.call_deferred(b)
	power=Bank.Supply.new(); rail.add_child(power)
	stage=VBoxContainer.new(); stage.size_flags_horizontal=SIZE_EXPAND_FILL; add_child(stage)
	build_console()
	hint=c.label("",18); hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; hint.size_flags_horizontal=SIZE_EXPAND_FILL
	hint.custom_minimum_size.x=320
	_process(0.)

# Reuse the actual PA-02 face. The little glass readout shows the live
# binding, not a second simulated view of the gate or a second battery.
func mount_speaker(toolbar: Container):
	speaker=TextureButton.new()
	speaker.name="OutsideSpeaker"
	speaker.texture_normal=preload("res://scripts/campaign/pa_box.gd").PA
	speaker.ignore_texture_size=true
	speaker.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	speaker.custom_minimum_size=Vector2(104,52)
	speaker.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	speaker.accessibility_name="开启外墙喇叭"
	speaker.tooltip_text="开启外墙喇叭（E）"
	speaker.pressed.connect(start_speaker)
	speaker.draw.connect(draw_speaker_key)
	for changed in [speaker.mouse_entered,speaker.mouse_exited,speaker.focus_entered,speaker.focus_exited]:
		changed.connect(speaker.queue_redraw)
	toolbar.add_child(speaker)
	toolbar.move_child(speaker,0)
	refresh_speaker()

func draw_speaker_key():
	var hot=speaker.is_hovered() or speaker.has_focus()
	var at=speaker.size*.5+Vector2(23,-7)
	speaker.draw_string(Registry.INDEX,at,"E",HORIZONTAL_ALIGNMENT_LEFT,-1,18,OFFLINE if hot else Color.WHITE)
	if hot: speaker.draw_rect(Rect2(Vector2.ZERO,speaker.size),OFFLINE,false,2.)

func refresh_speaker():
	var f=c.public.five_day
	const Aid=preload("res://scripts/campaign/five_day_well_aid.gd")
	var replay=is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0
	speaker.visible=beat==f.event and not replay and not mosaic.visible and Aid.can_start(f) and c.handbook.phone.device_online("monitor")
	if f.event=="D5-03":
		var line="切回实时画面再开喇叭" if replay else "按 E 开外墙喇叭，把人引离井口" if speaker.visible else ""
		if f.world.get("well_aid",{}).get("alarm_on",false):
			line="外墙喇叭响了。去卫生间指示窗送箱。" if f.world.get("well_tools",{}).get("mode","") in ["ready","returning"] else "外墙喇叭响着，留意侧院。"
		hint.text=line

func start_speaker():
	if not is_instance_valid(speaker) or not speaker.is_visible_in_tree() or c.switchboard!=self: return
	refresh_speaker()
	if speaker.visible: c.request("five_well_aid","phone_on",beat)

func show_selection(item: Button):
	if not is_inside_tree(): return
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(item) or not item.is_visible_in_tree(): return
	var scroll=bank.get_parent() as ScrollContainer
	scroll.ensure_control_visible(item)

func build_console():
	stage.add_theme_constant_override("separation",7)
	var bar=HBoxContainer.new(); bar.add_theme_constant_override("separation",9)
	bar.name="CameraConsoleBar"; stage.add_child(bar)
	var logo=TextureRect.new()
	logo.texture=Desk.Symbols.glyph("lens"); logo.modulate=Desk.LIVE
	logo.custom_minimum_size.x=32; logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bar.add_child(logo)
	channel_title=c.label("",20)
	channel_title.name="ChannelTitle"
	channel_title.add_theme_font_override("font",Desk.Glass.emphasis())
	channel_title.size_flags_horizontal=SIZE_EXPAND_FILL
	source=c.label("",16); source.name="CameraSource"
	for part in [channel_title,source]:
		part.autowrap_mode=TextServer.AUTOWRAP_OFF
		part.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		bar.add_child(part)
	channel_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	overview=Desk.command(bar,"wall","查看各路最近采样",toggle_wall)
	overview.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	overview.text="多路预览"; overview.custom_minimum_size.x=119
	widen=Desk.command(bar,"wide","收起通道栏",toggle_rail)
	mosaic=GridContainer.new(); mosaic.name="ChannelOverview"
	mosaic.columns=2 if channels.size()<=4 else 3 if channels.size()<=9 else 4
	mosaic.size_flags_vertical=SIZE_EXPAND_FILL
	mosaic.add_theme_constant_override("h_separation",9)
	mosaic.add_theme_constant_override("v_separation",9)
	stage.add_child(mosaic)
	mosaic.hide()

func toggle_rail():
	# The latch meter on the shelter shift must remain in view.
	if not rail.visible or rail.get_child_count()<=2:
		rail.visible=not rail.visible
		widen.icon=Desk.Symbols.glyph("wide" if rail.visible else "compact")
		widen.tooltip_text="收起通道栏" if rail.visible else "显示通道栏"
		widen.accessibility_name=widen.tooltip_text
		if rail.visible and switches.has(c.channel): show_selection(switches[c.channel])

func toggle_wall():
	if not mosaic.visible and not can_preview(): return
	wall(not mosaic.visible)

func can_preview() -> bool:
	if channels.size()<2 or Desk.shared_shift(c) or is_instance_valid(tape): return false
	if c.public.get("five_day",{}).get("event","") in ["D4-03","D4-04","D5-04"]: return false
	return not is_instance_valid(c.optical_archive) or c.optical_archive.selected<0

func wall(opened: bool):
	if opened and tiles.is_empty():
		for key in channels:
			var tile=Desk.Tile.new()
			mosaic.add_child(tile)
			tile.setup(key,switches[key].accessibility_name,select.bind(key))
			tiles[key]=tile
	# Hiding the actual glass (not covering it) suspends the existing
	# live-channel predicate. A preview is not a set of simultaneous watches.
	mosaic.visible=opened
	for index in range(mosaic.get_index()+1,stage.get_child_count()):
		stage.get_child(index).visible=not opened
	overview.text="单路画面" if opened else "多路预览"
	overview.icon=Desk.Symbols.glyph("single" if opened else "wall")
	overview.tooltip_text="返回当前镜头" if opened else "查看各路最近采样"
	overview.accessibility_name=overview.tooltip_text
	next_sample=0.

func update_console():
	var replay=is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0
	var show_wall=can_preview()
	var compact=Desk.shared_shift(c)
	if bank.compact!=compact:
		bank.compact=compact
		bank.fit(bank.get_parent())
	if mosaic.visible and not show_wall: wall(false)
	overview.visible=show_wall
	if rail.get_child_count()>2 and not rail.visible: toggle_rail()
	widen.visible=rail.get_child_count()<=2
	var ready=0
	for key in switches:
		var on=c.public.cameras.has(key) and c.Household.camera_online(c.public,key)
		if on: ready+=1
		var texture=Desk.sample(c,key)
		var stamp=Desk.age(c,key)
		switches[key].indicate(key==c.channel,on,was_seen(key),texture,stamp)
		if mosaic.visible: tiles[key].indicate(texture,on,stamp)
	if not switches.has(c.channel): return
	var lens=switches[c.channel]
	var title="CH %02d    %s"%[lens.number,lens.accessibility_name]
	var color=Desk.HISTORY if replay else Desk.LIVE if lens.online else Desk.LOSS
	var info="录像回放" if replay else "正在监看" if lens.online else "信号中断"
	if mosaic.visible:
		title="通道预览    ·    最近采样"
		info="%d / %d 路在线"%[ready,channels.size()]
		color=Desk.COLD
	elif not replay and lens.online and c.public.has("clock"):
		info+="     "+Clock.text(c.public)
	if previous_source!=info:
		previous_source=info
		source.text=info; source.add_theme_color_override("font_color",color)
	if previous_title!=title:
		previous_title=title; channel_title.text=title

func _process(delta: float):
	if not is_visible_in_tree(): return
	# The last bedroom confirmation advances the story while the handset
	# is open. Present the newly available alarm on that same screen.
	if beat=="D4-03" and c.public.five_day.event=="D4-04":
		beat="D4-04"
		if is_instance_valid(hint) and hint.get_parent() is Container:
			c.five_day.lure.controls(hint.get_parent())
	if is_instance_valid(speaker): refresh_speaker()
	if is_instance_valid(receiver): refresh_relay()
	if not is_instance_valid(tape): refresh_signal()
	next_sample-=delta
	if next_sample>0: return
	next_sample=.25
	var state=c.public.get("five_day",{}).get("world",{}).get("preparation",{})
	power.visible=c.five_day.enabled() and state.get("backup_connected",false)
	if power.visible:
		power.read(float(state.get("backup_seconds",0)),c.five_day.preparation.surveillance.backup_load(state))
	else: power.text=""
	update_console()

# A story cut only switches the actual feed. Keep the shell, alarm, lens
# selector, exposure and hand in place. A deliberate DVR seek always wins.
func follow(key: String):
	if c.switchboard!=self or not is_visible_in_tree() or not switches.has(key) or not is_instance_valid(c.optical_views.get(key)): return
	var archive=c.optical_archive
	if is_instance_valid(archive) and archive.selected>=0: return
	if mosaic.visible: wall(false)
	if is_instance_valid(tape):
		tape.hide(); tape.queue_free(); tape=null; stage.show()
	if key!=c.channel:
		track_visitors("",{})
		c.channel=key; c.camera_view=c.optical_views[key]
		c.camera_feed.texture=c.camera_view.get_texture()
		if is_instance_valid(archive):
			archive.slider.set_value_no_signal(0)
			archive.refresh()
		next_sample=0.
		show_selection(switches[key])
		c.update_cameras()
		c.game.sound.effect("switch",-19.)

func track_visitors(key: String,targets: Dictionary,known: Array=[],image: Image=null):
	if key!=c.channel or is_instance_valid(tape): targets={}
	# The relay may mirror the live texture, never a recorded exposure.
	var mirrored=image==null and is_instance_valid(watch) and watch.glass.is_visible_in_tree() and watch.glass.material.get_shader_parameter("mirrored")
	var n=0
	for actor in targets:
		if n==markers.size():
			var marker=Bank.VisitorBox.new()
			marker.z_index=1
			c.camera_feed.add_child(marker)
			# Direction controls retain pointer priority.
			c.camera_feed.move_child(marker,0)
			marker.pressed.connect(identify_visitor.bind(marker))
			markers.append(marker)
		var bounds: Rect2=targets[actor]
		if mirrored: bounds.position.x=1.-bounds.end.x
		markers[n].track(key,actor,bounds,actor in known,image,targets.size()>1)
		n+=1
	for i in range(n,markers.size()):
		markers[i].hide()
		markers[i].exposure=null

func identify_visitor(box: Bank.VisitorBox):
	if c.paused or c.failure or not c.game.pointer.focused or not box.is_visible_in_tree(): return
	if c.switchboard!=self or box.channel!=c.channel or is_instance_valid(tape): return
	var event=c.public.five_day.event
	var stamp="live"
	if box.exposure!=null:
		var frame=c.optical_archive.displayed(box.channel)
		if frame.get("image")!=box.exposure or not frame.get("targets",{}).has(box.subject): return
		event=frame.beat
		stamp=String.num(frame.total,9)
	elif c.five_day.preparation.surveillance.live_channel(c)!=box.channel: return
	if event=="D4-01": return
	box.acknowledge()
	# Identifying someone is never a vote that the route is clear.
	if event!=c.public.five_day.event or event=="D5-04": return
	c.request("five_view","identify:%s:%s:%s"%[event,box.subject,stamp],box.channel)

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
	for marker in markers:
		if marker.channel!=c.channel or not loss.is_empty() or marker.exposure!=(c.optical_archive.shown_image if replay else null):
			marker.hide()
	if mosaic.visible:
		if can_preview(): return
		wall(false)
	if is_instance_valid(motion) and c.public.five_day.event=="D4-01":
		hint.text=c.five_day.group_visit.monitor_hint()
	if c.five_day.enabled() and c.public.five_day.event in ["D4-02","D4-03","D4-04"]:
		var world=c.public.five_day.world
		if not is_instance_valid(watch) and (world.has("watch_link") or world.get("preparation",{}).has("watch")):
			watch=preload("res://scripts/campaign/camera_watch_glass.gd").new()
			c.camera_feed.add_child(watch); watch.install(c)
			# Opaque shader at feed depth, markers at 1, relay controls at 2.
			watch.z_index=2; watch.glass.z_index=-2
		if is_instance_valid(watch): watch.update(replay,loss)
		var f=c.public.five_day
		var fault=Shift.night_fault(c.public)
		if fault in ["backup","unplugged"] and not replay:
			hint.text=c.five_day.preparation.night_service(fault).title
		elif f.event in ["D4-02","D4-03"] and world.has("watch_link"):
			var link=world.watch_link
			var mine=link.posts.get(str(c.game.multiplayer.get_unique_id()),"")
			if f.event=="D4-02":
				hint.text="北窗都封好了，卧室里哪来的雨？" if f.done.has("windows") else "周师傅说，他听见雨打在卧室门上。"
			elif link.get("approaching",false): hint.text="有人进了车库。听着脚步声，别开门。"
			elif link.phase=="shut": hint.text="这次封哪边，得看同伴那一路。"
			elif mine in world.preparation.get("uphill",[]): hint.text="白天往上流的那道水痕又出现了。"
			elif mine.begins_with("room"): hint.text="你没开门。外面的人却知道你在看。"
			else: hint.text="纸地图背面：我一回头，红伞就停。" if f.items.get("paper_map",false) else "红伞一停，楼上的脚步也停了。"
		elif f.event=="D4-02" and f.done.has("power"):
			hint.text="备用电源已接通 · 机位自动检查"
		elif f.event=="D4-03" and f.done.has("record") and world.get("intrusion",{}).has("watch_until"):
			var seconds=ceili(float(world.intrusion.watch_until)-float(c.public.total_time))
			hint.text="它们正盯着镜头。还有 %d 秒，看看别的门口。"%seconds if seconds>0 else "又开始砸门了。别开门。"
		elif f.event=="D4-03" and f.done.has("record"):
			var sound=Shift.approach_sound(f)
			if not c.channel.begins_with("room"): hint.text="有人进了车库。切到卧室门外。"
			elif replay: hint.text="单击框内人影识别，或返回实时查看门外。"
			elif c.channel in world.intrusion.viewed: hint.text="已识别门外的人影。别开门。"
			elif not sound.is_empty(): hint.text=sound+"。别开门，等人影进入画面。"
			else: hint.text="人影出现时自动识别，也可以单击框内。"
		elif Shift.needs_record(f):
			var s=world.intrusion
			if c.channel not in ["yard","garage"]: hint.text="切到车库出口，看看楼下出了什么事。"
			elif replay: hint.text="单击跨进车库的人影。错过了就返回实时调取入口录像。"
			elif fault=="clip": hint.text="入口录像缺失。查手机「视频」或收起手机，按 Esc 查看重试。"
			elif s.inner_broken: hint.text="车库断线了。正在调取入口录像…" if c.five_day.intrusion.Evidence.recordable(s) else "车库断线了。录像还不完整。"
			elif not s.shutter_broken: hint.text="楼下在撬卷帘。别开门，盯着入口。"
			elif s.phase=="inner": hint.text="它们走出了画面。内门在响。"
			elif "garage" in s.captured: hint.text="它们进来了。单击人影，别下楼。"
			else: hint.text="有人在抬卷帘。看门底下。"
	elif is_instance_valid(watch): watch.hide()

func was_seen(key: String) -> bool:
	if not c.five_day.enabled(): return false
	var f=c.public.five_day
	match f.event:
		"D4-02": return f.done.has("power") and c.Household.camera_online(c.public,key)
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
	if f.event!="D4-04" or not f.done.has("clear") or f.done.has("signal"): return false
	if f.done.has("distance") or (f.done.has("bot") and not f.done.has("outside")):
		if preload("res://scripts/campaign/five_day_workflow.gd").relay_recovery(f).is_empty() and not c.five_day.preparation.robot.lost_tail(f): return false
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
	if moving: names.append("机器狗警报 %d%%"%bot)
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
		var label="楼下警报" if i==0 else "机器狗警报"
		receiver.draw_string(Registry.BODY,center+Vector2(29,6),label,HORIZONTAL_ALIGNMENT_LEFT,-1,16 if both else 17 if i==1 else 19,color)
		receiver.draw_string(Registry.INDEX,center+Vector2(122,6),"%d%%"%reading[i],HORIZONTAL_ALIGNMENT_RIGHT,51,18 if both else 20,color)
	receiver.draw_line(Vector2(211,mid-19),Vector2(211,mid+19),Color(ONLINE,.35),1)

func select(key: String):
	if is_visible_in_tree() and c.public.cameras.has(key):
		c.channel=key
		c.handbook.open("monitor",false)

func input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not c.game.pointer.focused or c.paused or c.failure: return false
	if is_instance_valid(tape) and tape.key_input(event): return true
	if not event is InputEventKey or not event.pressed: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if mosaic.visible and key==KEY_ESCAPE:
		if not event.echo: wall(false)
		return true
	if is_instance_valid(watch) and watch.input(key,event.echo): return true
	if key==KEY_E and is_instance_valid(speaker) and speaker.is_visible_in_tree():
		if not event.echo: start_speaker()
		return true
	if key==KEY_E and beat=="D4-04" and Shift.alarm_shortcut(c.public.five_day):
		var button=c.five_day.lure.fixed_alarm_switch
		if not is_instance_valid(button) or not button.is_visible_in_tree(): return false
		if is_instance_valid(c.optical_archive) and c.optical_archive.selected>=0: return false
		if not event.echo: c.five_day.lure.press_fixed()
		return true
	if key==KEY_E and is_instance_valid(takeover) and takeover.is_visible_in_tree():
		if not event.echo: connect_driver()
		return true
	var index=9 if key==KEY_0 else 10 if key==KEY_MINUS else key-KEY_1 if key>=KEY_1 and key<=KEY_9 else -1
	if index<0 or index>=channels.size(): return false
	if not event.echo: select(channels[index])
	return true

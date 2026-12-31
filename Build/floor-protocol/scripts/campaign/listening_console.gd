extends Control
## Listen first. Written records and original films are deliberate actions,
## not the default way to operate a loudspeaker or portable radio.
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const Echo=preload("res://scripts/campaign/crossed_minutes.gd")
const Registry=preload("res://scripts/registry_skin.gd")
const KeyHint=preload("res://scripts/campaign/refuge_key.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const ART=preload("res://scripts/campaign/listening_prop.gd")
const BARS=preload("res://scripts/campaign/broadcast_levels.gd").BARS
var radio
var page: String
var accent: Color
var prop
var shortcuts={}
var row: HBoxContainer
var headline: Label
var subtitle: Label
var source: Label
var script_text: Label
var timestamp: Label
var stamp: Label
var film: VideoStreamPlayer
var replay_audio: AudioStreamPlayer
var clip=""
var age=0.
var seconds=0.
var duration=0.
var progress=0.
var playing=false
var last_silent=false
var latest=false
var checked=0.
var approval=false
var stored_db=0.
var dimmed=false
var timer=0.
var current_caption=""
var dispatch_note: Control
var comparison
var clock_pair
var memory: TextureRect
var clarity=0.
var shot=0
var developed=1.
var develop_age=0.
var last_part=0
var ring_pending=false
var turning=false
var near_knob=false
var origin=Vector2.ZERO
var start_dial=0

func label_at(at: Vector2,width: float,px: int,tone: Color,face: Font=Registry.BODY) -> Label:
	var l=Label.new(); l.position=at; l.size=Vector2(width,px+12)
	Registry.type(l,face,px,tone)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(l); return l

func button(code: int,legend: String,action: String,call: Callable,access: String=""):
	var key=KeyHint.new(); key.configure(legend,action,call,accent)
	if not access.is_empty(): key.accessibility_name=access
	shortcuts[code]=key; row.add_child(key)
	return key

func build(owner):
	radio=owner; page=owner.page
	var c=owner.c; var codes=c.public.five_day.codes
	approval=Film.Media.matches(codes)
	clip={"wire":"night","archive":"main","correction":"correction","radio":"","dawn":"morning"}[page]
	duration=owner.length(page)
	var battery=page in ["correction","radio","dawn"]
	accent=Color("f7b379") if page=="wire" else Color("aed9ff") if battery else Color("b8d2e8")
	var backdrop=ColorRect.new(); backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shader=ShaderMaterial.new(); shader.shader=preload("res://shaders/listening_room.gdshader")
	shader.set_shader_parameter("warmth",Color("203e7a") if battery else Color("76523a"))
	backdrop.show_behind_parent=true; backdrop.material=shader; add_child(backdrop)
	if page=="radio":
		memory=TextureRect.new()
		memory.name="UnderTheBoards"
		memory.texture=radio.Band.SCENES
		memory.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		memory.position=Vector2(-4,48)
		memory.size=Vector2(698,464)
		memory.mouse_filter=MOUSE_FILTER_IGNORE
		memory.material=ShaderMaterial.new()
		memory.material.shader=preload("res://shaders/crossed_line.gdshader")
		add_child(memory); memory.hide()
		last_part=radio.Band.parts(c.public.five_day)
	prop=ART.new(); add_child(prop); prop.position=Vector2(-3,0 if battery else 67); prop.prepare(battery)
	source=label_at(Vector2(696,201),575,20,accent)
	source.text="应急广播   /   "+codes.notice if page=="archive" else codes.frequency if battery else "槐荫片区   /   楼内有线"
	headline=label_at(Vector2(692,244),648,56,Registry.INK,Registry.DISPLAY)
	headline.text={"wire":"提前撤离通知","archive":"白天的通告","radio":"电池收音机","correction":"更正通告","dawn":"清晨撤离广播"}[page]
	timestamp=label_at(Vector2(71,52),500,21,Registry.MUTED,Registry.INDEX)
	timestamp.text="A-02     /     "+(Film.correction_time(codes) if page=="correction" else Film.wire_time(codes))+"     ·     "+("FM" if battery else "LINE")
	if page=="correction" and c.public.five_day.done.has("wire") and c.public.evidence.has("five_aunt_sms"):
		var times=Echo.stamps(c.public.five_day)
		if not times.is_empty():
			clock_pair=Echo.new()
			clock_pair.attach(self,c,times,true)
	stamp=label_at(Vector2(726,344),568,18,accent)
	subtitle=label_at(Vector2(698,514),619,29,Registry.INK)
	subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_constant_override("line_spacing",7)
	script_text=label_at(Vector2(695,323),639,21,Registry.INK)
	script_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	script_text.add_theme_constant_override("line_spacing",5)
	var full=radio.content(page,c.public)
	script_text.text=full.trim_prefix(full.get_slice("\n\n",0)+"\n\n")
	if page=="archive":
		script_text.position.y=244
		script_text.add_theme_constant_override("line_spacing",2)
		script_text.text=script_text.text.replace("\n\n","\n")
	script_text.hide()
	if page=="dawn":
		var record=c.public.five_day.world.evacuation.sources.radio
		timestamp.text="A-02     /     "+record.time+"     ·     FM"
		dispatch_note=preload("res://scripts/campaign/dispatch_copy.gd").new()
		add_child(dispatch_note)
		dispatch_note.position=Vector2(696,636)
		dispatch_note.setup(record)
	if page=="archive" and approval:
		comparison=preload("res://scripts/campaign/refuge_comparison.gd").new()
		add_child(comparison); comparison.build(self)
		timestamp.text="A-02     /     TV    +    LINE"
		show_comparison()
	if page=="radio":
		radio.band=radio.Band.new(); radio.band.build(owner,self)
		radio.band.position=Vector2(692,439); radio.band.size=Vector2(640,257)
		row_radio_position()
	row=HBoxContainer.new(); add_child(row)
	row.position=Vector2(56,777); row.add_theme_constant_override("separation",20)
	var leave=KeyHint.new(); leave.configure("Esc","离开",c.close_panel,accent); add_child(leave)
	leave.position=Vector2(1224,777); leave.size=leave.custom_minimum_size
	if page in ["wire","archive"]:
		button(KEY_Q,"Q","白天通告" if page=="wire" else "切回有线",radio.open.bind("archive" if page=="wire" else "wire"),"复查白天通告" if page=="wire" else "复查有线端通知")
	elif page=="radio":
		radio.update_button=button(KEY_Q,"Q","收听新通告",radio.open.bind("correction"))
	elif page=="correction":
		button(KEY_Q,"Q","先前记录",radio.open.bind("radio"),"复查先前待命记录")
	if approval and not clip.is_empty():
		button(KEY_R,"R","重播原片",toggle_film,"播放清晨撤离广播" if page=="dawn" else "播放本段广播")
	if page in ["wire","archive"]:
		button(KEY_T,"T","电视回放",c.request.bind("five_refuge_radio_page","full",""),"电视回放")
	if page in ["radio","correction"]: button(KEY_F,"F","接夏禾",radio.open.bind("splice"),"接通五号带的备用绕组")
	if page!="radio": button(KEY_C,"C","查看原文",toggle_text)
	timer=c.public.total_time
	visibility_changed.connect(on_hide)
	tree_exiting.connect(shutdown)
	refresh(c.public)

func row_radio_position():
	source.position.y=134; headline.position.y=168; stamp.position.y=261
	subtitle.position.y=324; subtitle.add_theme_font_size_override("font_size",24)

func show_comparison():
	if not is_instance_valid(comparison): return
	comparison.visible=not script_text.visible and not is_instance_valid(film)
	subtitle.visible=not script_text.visible and not comparison.visible
	stamp.visible=subtitle.visible
	source.position.y=102 if script_text.visible or comparison.visible else 201
	headline.position.y=138 if script_text.visible or comparison.visible else 244
	headline.text="录音对照" if comparison.visible else "白天的通告"

func toggle_text():
	script_text.visible=not script_text.visible
	if clock_pair: clock_pair.visible=not script_text.visible and not is_instance_valid(film)
	subtitle.visible=not script_text.visible
	stamp.visible=subtitle.visible
	if page=="archive":
		source.position.y=103 if script_text.visible else 201
		headline.position.y=146 if script_text.visible else 244
		show_comparison()
	shortcuts[KEY_C].rename_verb("收起原文" if script_text.visible else "查看原文")
	if page=="dawn": refresh(radio.c.public)
	queue_redraw()

func voice():
	return radio.w.media.speech if radio.w!=null else null

func dim_room(enabled: bool):
	var v=voice()
	if not is_instance_valid(v) or dimmed==enabled: return
	if enabled: stored_db=v.volume_db
	v.volume_db=-78.0 if enabled else stored_db
	dimmed=enabled

var skip_hold

func toggle_film():
	if is_instance_valid(film): return
	stop_recording()
	film=VideoStreamPlayer.new(); film.name="ReceiverReplay"
	film.bus="Voice"; film.expand=true; film.stream=load(Film.Media.path(clip))
	film.position=Vector2(50,171); film.size=Vector2(604,453)
	film.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(film); film.finished.connect(stop_film)
	skip_hold=preload("res://scripts/media_skip.gd").mount(film,radio.c.game,stop_film)
	skip_hold.hint()
	if clock_pair: clock_pair.hide()
	prop.hide(); show_comparison(); dim_room(true); film.play()
	shortcuts[KEY_R].hide()

func stop_film():
	if not is_instance_valid(film): return
	skip_hold.reset()
	skip_hold=null
	film.stop(); film.queue_free(); film=null
	if clock_pair: clock_pair.visible=not script_text.visible
	prop.show(); dim_room(false); show_comparison()
	shortcuts[KEY_R].show()

func stop_recording():
	if is_instance_valid(replay_audio):
		replay_audio.stop(); replay_audio.queue_free(); replay_audio=null
		dim_room(false)

func on_hide():
	if not is_visible_in_tree(): shutdown()

func shutdown():
	if is_instance_valid(comparison): comparison.stop()
	stop_recording()
	if is_instance_valid(film): film.stop()
	if is_instance_valid(prop): prop.studio.render_target_update_mode=SubViewport.UPDATE_DISABLED
	dim_room(false)

func key_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event is InputEventKey: return false
	if is_instance_valid(film) and skip_hold.handle(event): return true
	if not event.pressed: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_R and is_instance_valid(film):
		skip_hold.hint()
		return true
	if shortcuts.has(code) and shortcuts[code].visible and not shortcuts[code].disabled:
		if not event.echo: shortcuts[code].pressed.emit()
		return true
	if is_instance_valid(comparison) and comparison.handle(code,event.echo): return true
	if is_instance_valid(radio.band): return radio.band.key_input(event)
	return false

func heard_line(t: float,codes: Dictionary) -> String:
	if page=="archive":
		if t<2.: return "预计撤离时间：次日 00:30。"
		if t<4.: return "指定入口 → 核验区 → 站台"
		return "先核验，再上车。\n等"+codes.frequency+"正式通知。"
	if page=="radio": return "撤离尚未启动。请保持联络，继续待命。"
	var text=radio.subtitle_sentence(page,t,codes)
	if not text.is_empty(): return text
	if not approval: return ""
	var cues=Film.Media.manifest().clips[clip].cues
	if t>=float(cues[-1][1]): return "……"
	return ""

func refresh(view: Dictionary):
	var f=view.five_day; var s=f.world.get("refuge_radio",{})
	if shortcuts.has(KEY_F): shortcuts[KEY_F].visible=radio.ringing(view) and not is_instance_valid(film)
	latest=page=="radio" and f.correction_published and radio.powered(view)
	if is_instance_valid(radio.update_button):
		radio.update_button.visible=latest; radio.update_button.disabled=not latest
	var token=radio.c.member_tokens.get(radio.c.game.multiplayer.get_unique_id(),"")
	checked=float(s.get("receipts",{}).get(token,{}).get(page,0.))
	if is_instance_valid(comparison):
		comparison.sync(f,checked>=duration-.05)
		if comparison.visible: return
	var t=float(view.total_time)-timer
	if page=="wire": t=float(f.elapsed)-float(s.get("started",f.elapsed))
	if page=="correction": t=Film.correction_offset(f)
	var live=t<duration and page in ["wire","correction"]
	if page=="dawn":
		# At dawn the local 3D source may already be halfway through a line
		# when the player gets here. Do not restart it or run two voices.
		var stream=voice()
		live=is_instance_valid(stream) and stream.playing and radio.w.media.section=="dawn"
		if live and approval: t=stream.get_playback_position()
		elif approval: t=duration
	var recorded=is_instance_valid(film)
	if recorded:
		t=film.stream_position
	elif not live and approval and page in ["wire","correction","dawn"]:
		# Late arrival: hear the part you missed. Never restart a live
		# programme, or play a recording on top of another station.
		if (age==0 or (page!="dawn" and checked<duration-.1)) and not last_silent and not (page=="wire" and f.correction_published):
			last_silent=true
			replay_audio=AudioStreamPlayer.new(); add_child(replay_audio); replay_audio.bus="Voice"
			replay_audio.stream=load(Film.Media.audio(clip)); replay_audio.finished.connect(stop_recording)
			dim_room(true); replay_audio.play()
		if is_instance_valid(replay_audio):
			if page=="wire" and f.correction_published: stop_recording()
			else: t=replay_audio.get_playback_position()
	seconds=maxf(0,t); progress=clampf(seconds/duration,0,1)
	playing=live or recorded or is_instance_valid(replay_audio)
	var caption=heard_line(seconds,f.codes)
	var indicator="正在播出" if live else "留存录音"
	if recorded or is_instance_valid(replay_audio): indicator="回放中"
	if page=="radio":
		if not radio.powered(view): indicator="供电中断"; caption="装好独立电池，再试一次。"
		elif latest: indicator="先前的待命记录"; caption="撤离尚未启动，请保持联络，继续待命。\n按 Q 回到更正通告。"
		elif is_instance_valid(radio.band) and radio.band.watching:
			var total=radio.c.game.players.size()
			var ready=radio.votes()
			indicator="加速等待" if ready>=total else "等待同伴    %d / %d"%[ready,total]
			caption="把收音机留在这个频道。"
		else: indicator="待命记录"
	elif page=="archive":
		if recorded:
			caption=Film.frame(minf(t*Film.Media.MAIN_RATE,Film.Media.MAIN_DURATION-.05),f.codes).get("subtitle","")
		else: indicator="白天留存   /   电视"
	elif not playing and t>=duration:
		indicator="播出结束"
		caption="重播原片，或查看原文。" if approval else "记录已留存。按 C 查看原文。"
	if page=="wire" and f.correction_published and not recorded:
		# The receiver owns the audio now. Keep the missed message readable
		# instead of crediting time spent looking at a redirect to the radio.
		if not f.done.has("wire"):
			indicator="有线原文 · 电台有新消息"
			caption=script_text.text
		else:
			indicator="收音机有新消息"; caption="到蓝牌收音机旁核对新通告。"
	if caption!=current_caption:
		subtitle.text=caption; current_caption=caption
	var saved=checked>=duration-.05
	if page=="dawn":
		saved=f.done.has("radio") or f.event!="E-01"
		# No answer printed over the opening chime. Listen through the call,
		# take the slip immediately, or deliberately open the transcript.
		dispatch_note.reveal(saved,script_text.visible or seconds>=duration)
		if shortcuts.has(KEY_E): shortcuts[KEY_E].visible=not saved
	var suffix="  ·  已收录" if saved else ""
	stamp.text=indicator+suffix
	queue_redraw()

func _gui_input(e: InputEvent):
	if not memory or not is_instance_valid(radio.band): return
	var band=radio.band
	if not band.is_visible_in_tree() or band.seen>=band.COUNT:
		turning=false; return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
		turning=false; return
	if e is InputEventMouseMotion and turning:
		var shift=e.position-origin
		band.move_dial(start_dial+roundi((shift.x-shift.y)*.46))
		accept_event()
	if not e is InputEventMouseButton or not e.pressed or e.position.distance_to(prop.knob())>52*prop.scale.x: return
	if e.button_index==MOUSE_BUTTON_LEFT:
		turning=true; start_dial=band.dial; origin=e.position
	elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		band.move_dial(band.dial+(2 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -2))
	else: return
	accept_event()

func recall(dt: float):
	var band=radio.band
	var active=band.visible and band.seen<band.COUNT
	if not active: turning=false
	near_knob=active and Caps.pointer_at(self).distance_to(prop.knob())<52*prop.scale.x
	mouse_default_cursor_shape=CURSOR_DRAG if turning else CURSOR_POINTING_HAND if near_knob else CURSOR_ARROW
	prop.turn_to(band.dial,active and not band.watching,dt)
	var count=band.seen
	var next=maxi(0,count-1)
	if count!=last_part:
		last_part=count; develop_age=0
		ring_pending=count==radio.Band.COUNT
	develop_age+=dt
	if count==radio.Band.COUNT and develop_age>2.3:
		next=3
		if ring_pending and band.visible:
			if radio.ringing(radio.c.public): radio.incoming()
			ring_pending=false
	var strength=1. if count else 0.
	if count==0 and band.last_touched>=0 and not band.watching:
		strength=.64*band.strength
	if not band.visible: strength=0.
	clarity=move_toward(clarity,strength,dt*1.92)
	memory.visible=clarity>.001
	if next!=shot:
		memory.material.set_shader_parameter("previous_shot",shot)
		shot=next; developed=0.
		memory.material.set_shader_parameter("shot",shot)
	if memory.visible:
		developed=minf(1.,developed+dt*1.95)
		memory.material.set_shader_parameter("transition",developed)
		memory.material.set_shader_parameter("age",develop_age)
		memory.material.set_shader_parameter("amount",clarity)
	var lift=smoothstep(0.,1.,clarity)
	prop.position=Vector2(-3,0).lerp(Vector2(99,300),lift)
	prop.scale=Vector2.ONE*(1.-.29*lift)

func _process(dt: float):
	if not is_visible_in_tree(): return
	var held=radio.playback_held()
	if is_instance_valid(film):
		film.paused=held
		if held: skip_hold.reset()
	if is_instance_valid(replay_audio): replay_audio.stream_paused=held
	if held: return
	if page=="dawn": refresh(radio.c.public)
	age+=dt
	if memory and is_instance_valid(radio.band): recall(dt)
	var cursor=Caps.pointer_at(self)/size*2.-Vector2.ONE
	prop.inspect(age,cursor.limit_length(),level())

func level() -> float:
	if is_instance_valid(comparison) and comparison.visible: return comparison.level()
	if not playing or not BARS.has(clip): return .06
	return BARS[clip][clampi(floori(112.*progress),0,111)]*.01

func time_signal(f: Dictionary):
	var remaining=maxf(0.,-Film.correction_offset(f))
	var arc=clampf(remaining/Film.correction_delay(f),0.,1.)
	var center=Vector2(1164,212)
	var active=radio.band.watching and radio.votes()>=radio.c.game.players.size()
	var light=radio.Band.GOLD if active else accent
	draw_arc(center,32,0.,TAU,60,Color(light,.16),3.,true)
	if arc>0.:
		draw_arc(center,32,-PI*.5,-PI*.5+TAU*arc,60,light,3.,true)
	for i in 12:
		var vec=Vector2.from_angle(TAU*i/12.)
		draw_line(center+vec*23.,center+vec*26.,Color(light,.65),1.6,true)
	if active:
		for i in [-7,4]:
			draw_colored_polygon(PackedVector2Array([center+Vector2(i-3,-8),center+Vector2(i+6,0),center+Vector2(i-3,8)]),light)
	else:
		draw_line(center,center+Vector2(0,-16),light,1.9,true)
		draw_line(center,center+Vector2(11,6),light,1.9,true)
	draw_string(Registry.BODY,Vector2(1218,201),"下次报时",HORIZONTAL_ALIGNMENT_LEFT,-1,18,light)
	draw_string(Registry.INDEX,Vector2(1216,245),radio.Band.remaining(f),HORIZONTAL_ALIGNMENT_LEFT,-1,40,Registry.INK)

func _draw():
	draw_line(Vector2(68,751),Vector2(1372,751),Color("ffffff30"),1)
	if script_text.visible or (is_instance_valid(comparison) and comparison.visible): return
	var y=stamp.position.y+15
	draw_circle(Vector2(705,y),5,accent)
	if page=="radio":
		if is_instance_valid(radio.band) and radio.band.is_visible_in_tree(): time_signal(radio.c.public.five_day)
		draw_line(Vector2(695,304),Vector2(1320,304),Color("55726c"),2)
		draw_line(Vector2(695,304),Vector2(695+625*clampf(checked/duration,0,1),304),accent,2)
		return
	var playing_time=Film.Media.playback_duration("main") if page=="archive" and is_instance_valid(film) else duration
	var fraction=clampf(seconds/playing_time,0,1)
	var digits="%02d:%02d   /   %02d:%02d"%[floori(minf(seconds,playing_time))/60,floori(minf(seconds,playing_time))%60,ceili(playing_time)/60,ceili(playing_time)%60]
	draw_string(Registry.INDEX,Vector2(1076,366),digits,HORIZONTAL_ALIGNMENT_RIGHT,239,19,Registry.MUTED)
	for i in 112:
		var h=5+int(BARS[clip][i]*.66) if BARS.has(clip) and approval else 7+int(27.*absf(sin(i*.36)*sin(i*.76)))
		draw_rect(Rect2(697+i*5.52,437-h*.5,3,h),accent if i/112.<fraction else Color("71807f91"))
	var at=697+fraction*617.
	draw_line(Vector2(at,393),Vector2(at,481),Registry.INK,1.8)

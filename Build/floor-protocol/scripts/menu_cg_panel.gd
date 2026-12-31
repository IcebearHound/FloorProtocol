extends PanelContainer
## FFmpeg decoders are prepared once, across frames, and reused for switching.
const Media=preload("res://scripts/campaign/five_day_broadcast_media.gd")
const Bloodlines=preload("res://scripts/registry_skin.gd")
const CLIPS=[
	{"kind":"cctv","preset":"楼道监控","title":"昨夜 · 楼道监控","tag":"监控回放 / CAM 01","description":"101 门前的来访记录。敲门、回头，以及最后留下的空走廊。","duration":12.0},
	{"kind":"main","preset":"紧急通告","title":"槐荫片区 · 紧急通告","tag":"国家应急广播 / 槐防 005 号","description":"异常拟态生物防范通告：上门核验、居家安全与救援识别。"},
	{"kind":"night","preset":"提前撤离","title":"有线端 · 提前撤离通知","tag":"广播存档 / 夜间片段","description":"有线端传来的提前撤离消息。请留意通知的来源与措辞。"},
	{"kind":"correction","preset":"正式更正","title":"正式频道 · 更正通告","tag":"广播存档 / 更正片段","description":"正式频道对先前通知的更正与核验提醒。"},
	{"kind":"morning","preset":"清晨通知","title":"清晨 · 撤离通知","tag":"国家应急广播 / 清晨片段","description":"清晨撤离安排与集合前的安全提醒。"}
]
var hud
var viewer: Control
var skip_hold
var heading: Label
var source_tag: Label
var caption: Label
var status: Label
var stamp: Label
var progress: HSlider
var pause_button: Button
var rows: Array[Button]=[]
var video: VideoStreamPlayer
var players={}
var prepared={}
var waiting=false
var closing=false
var scrubbing=false
var scrub_was_paused=false
var current=-1
var clock=0.0
var duration=0.0
var paused=false
var ended=false
var error=false
var focused_pause=false
var lazy_preparation=false
var media_enabled=true
var preparing=false
var still_frames=0
var still_buffer=0.

const AMBER=Color("efc189")
const BLACK=Color("0d0f16")
const PANEL=Color("1c1e29")
const DIM=Color("c0c3cf")
const TYPE=Bloodlines.BODY
const PLAY=preload("res://assets/ui/library_icons/Play.svg")
const PAUSE=preload("res://assets/ui/library_icons/Pause.svg")
const REPLAY=preload("res://assets/ui/library_icons/Repeat-Right.svg")
const PREVIOUS=preload("res://assets/ui/library_icons/SolidArrow-Left.svg")
const NEXT=preload("res://assets/ui/library_icons/SolidArrow-Right.svg")

func surface(bg: Color,edge: Color,depth: int,margin: int) -> StyleBoxFlat:
	var face=StyleBoxFlat.new()
	face.bg_color=bg; face.border_color=edge; face.border_width_bottom=depth
	face.content_margin_left=margin; face.content_margin_right=margin
	return face

func strip(body: Control,height: int,gap: int) -> HBoxContainer:
	var row=HBoxContainer.new()
	row.custom_minimum_size.y=height
	row.add_theme_constant_override("separation",gap)
	body.add_child(row)
	return row

func build(owner,embedded: bool=false):
	hud=owner; name="MenuCGPanel"
	lazy_preparation=embedded; media_enabled=not embedded
	position=Vector2.ZERO if embedded else Vector2(60,48)
	size=Vector2(1152,864) if embedded else Vector2(1320,804)
	var housing=surface(PANEL,BLACK,0,22)
	housing.content_margin_top=12; housing.content_margin_bottom=20
	add_theme_stylebox_override("panel",housing)
	var body=VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	add_child(body)
	var header=strip(body,51,18)
	stamp=label(header,"",30,AMBER)
	stamp.add_theme_font_override("font",Bloodlines.INDEX)
	stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stamp.custom_minimum_size.x=118
	stamp.add_theme_stylebox_override("normal",surface(BLACK,AMBER,3,6))
	heading=label(header,"",27)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# The curved screen cannot show a desktop tooltip reliably. Print the
	# active reel's source in the bezel, never over the actual picture.
	source_tag=label(header,"",19,Bloodlines.WARM)
	source_tag.name="ReelSource"
	source_tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	source_tag.add_theme_stylebox_override("normal",surface(Color("141724"),Color("9e8061"),2,15))
	button(header,"离开   Esc",hud.close_modal).name="LeaveTV"
	viewer=Control.new(); viewer.name="PlaybackScreen"
	viewer.custom_minimum_size.y=410
	viewer.size_flags_vertical=Control.SIZE_EXPAND_FILL; viewer.clip_contents=true
	body.add_child(viewer)
	var black=ColorRect.new()
	black.color=Color.BLACK; viewer.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter=Control.MOUSE_FILTER_IGNORE
	viewer.gui_input.connect(picture_input)
	viewer.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	skip_hold=preload("res://scripts/media_skip.gd").mount(viewer,hud.game,skip_clip,toggle_pause,Vector2(22,78))
	# Keep the recording clear. Only pause, end or loss of signal brings
	# back the source notes, and leave them above any decoder created later.
	caption=label(viewer,"",22,Bloodlines.WARM)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top=-54; caption.z_index=1
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_stylebox_override("normal",surface(Color("0d0f16ed"),BLACK,0,12))
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	progress=HSlider.new(); progress.name="PlaybackProgress"; progress.step=.1
	progress.custom_minimum_size.y=28; progress.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	progress.tooltip_text="拖动定位"
	for state in ["slider","grabber_area","grabber_area_highlight"]:
		var track=surface(BLACK if state=="slider" else AMBER,BLACK,0,0)
		track.content_margin_top=4; track.content_margin_bottom=4
		progress.add_theme_stylebox_override(state,track)
	body.add_child(progress)
	progress.drag_started.connect(begin_scrub); progress.drag_ended.connect(end_scrub); progress.value_changed.connect(progress_changed)
	var deck=strip(body,53,8)
	button(deck,"",step.bind(-1),PREVIOUS).tooltip_text="上一段"
	pause_button=button(deck,"暂停",toggle_pause,PAUSE); pause_button.name="PausePlayback"
	pause_button.custom_minimum_size.x=144; pause_button.tooltip_text="轻按空格暂停或继续，长按空格跳过"
	button(deck,"",step.bind(1),NEXT).tooltip_text="下一段"
	button(deck,"重播   R",replay,REPLAY)
	status=label(deck,"",24,AMBER)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var bank=strip(body,69,7)
	for i in CLIPS.size():
		var clip=CLIPS[i]
		var row=button(bank,"%d    %s"%[i+1,clip.preset],play_clip.bind(i))
		row.name="Clip_%s"%clip.kind; row.accessibility_description=clip.tag
		row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.toggle_mode=true; rows.append(row)
	play_clip(0)
	rows[0].grab_focus()
	if media_enabled: prepare_players()

func picture_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		toggle_pause()
		viewer.accept_event()

func label(parent: Node,text: String,font_size: int,color: Color=Bloodlines.INK) -> Label:
	var result=Label.new()
	result.text=text; result.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	Bloodlines.type(result,TYPE,font_size,color)
	parent.add_child(result)
	return result

func button(parent: Node,text: String,action: Callable,icon: Texture2D=null) -> Button:
	var result=Button.new()
	result.text=text; result.custom_minimum_size=Vector2(78,46)
	result.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	result.add_theme_font_override("font",TYPE)
	result.add_theme_font_size_override("font_size",23)
	result.add_theme_constant_override("h_separation",12)
	result.add_theme_constant_override("icon_max_width",25)
	result.icon=icon
	if text.is_empty(): result.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_stylebox_override("normal",surface(Color("323747"),BLACK,5,16))
	result.add_theme_stylebox_override("hover",surface(Color("50576c"),Bloodlines.WARM,5,16))
	result.add_theme_stylebox_override("disabled",surface(PANEL,BLACK,5,16))
	var selection=surface(AMBER,Color("aa6938"),2,16)
	result.add_theme_stylebox_override("pressed",selection)
	result.add_theme_stylebox_override("hover_pressed",selection)
	result.add_theme_color_override("font_pressed_color",BLACK)
	result.add_theme_color_override("font_hover_pressed_color",BLACK)
	result.add_theme_color_override("font_color",Bloodlines.INK)
	result.add_theme_color_override("font_focus_color",Bloodlines.INK)
	result.add_theme_color_override("font_hover_color",Bloodlines.INK)
	var border=surface(Color.TRANSPARENT,Bloodlines.WARM,0,0)
	border.set_border_width_all(2)
	result.add_theme_stylebox_override("focus",border)
	result.pressed.connect(action)
	parent.add_child(result)
	return result

func stop_playback():
	if skip_hold: skip_hold.reset()
	freeze_still()
	closing=true; media_enabled=false; set_process(false); set_process_input(false); current=-1
	for player in players.values():
		player.paused=true; player.volume_db=-80.0
	video=null

func suspend_playback():
	skip_hold.reset()
	freeze_still()
	media_enabled=false; set_process(false); set_process_input(false)
	if scrubbing: scrubbing=false
	for player in players.values(): player.paused=true; player.volume_db=-80.0

func start_playback():
	if closing: return
	media_enabled=true; set_process(true); set_process_input(true)
	play_clip(maxi(0,current))

func play_clip(index: int):
	if closing: return
	skip_hold.reset()
	freeze_still()
	if is_instance_valid(video):
		video.paused=true; video.get_parent().hide()
		# FFmpeg queues the rewind on its decoder thread; no decoder is destroyed.
		if video.is_playing(): video.stream_position=0.0
	video=null
	current=posmod(index,CLIPS.size()); clock=0; paused=false; ended=false; error=false; focused_pause=false; scrubbing=false
	var clip=CLIPS[current]
	heading.text=clip.title; caption.text=clip.description; stamp.text="CH   %02d"%(current+1)
	source_tag.text=clip.tag
	for i in rows.size(): rows[i].set_pressed_no_signal(i==current)
	duration=12.0 if current==0 else Media.playback_duration(clip.kind)
	progress.max_value=duration
	waiting=true
	activate_current()
	refresh()
	if media_enabled: prepare_players()

func prepare_players():
	if preparing: return
	preparing=true
	# Embedded mode opens only the selected file once camera and screen settle.
	while media_enabled and prepared.size()<CLIPS.size() and (not lazy_preparation or not prepared.has(current)):
		await get_tree().process_frame
		if closing or not media_enabled or not is_inside_tree(): break
		if lazy_preparation and prepared.has(current): break
		var index=current if not prepared.has(current) else -1
		if index<0:
			for candidate in CLIPS.size():
				if not prepared.has(candidate): index=candidate; break
		var path="res://assets/menu_cg/%s.mp4"%CLIPS[index].kind
		prepared[index]=false
		if ClassDB.class_exists("FFmpegVideoStream") and FileAccess.file_exists(path):
			var stream=ClassDB.instantiate("FFmpegVideoStream") as VideoStream
			stream.set_file(path)
			var player=VideoStreamPlayer.new(); player.name="ArchiveFilm_"+CLIPS[index].kind; player.expand=true; player.bus="Voice"; player.buffering_msec=150; player.mouse_filter=Control.MOUSE_FILTER_IGNORE
			var aspect=AspectRatioContainer.new(); aspect.name="Film_"+CLIPS[index].kind; aspect.mouse_filter=Control.MOUSE_FILTER_IGNORE; aspect.ratio=16.0/9.0 if index==0 else 4.0/3.0; aspect.stretch_mode=AspectRatioContainer.STRETCH_FIT
			viewer.add_child(aspect); aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); aspect.mouse_filter=Control.MOUSE_FILTER_IGNORE; aspect.hide(); aspect.add_child(player)
			player.stream=stream; player.finished.connect(func():
				if current==index and not closing: finish())
			player.play(); player.paused=true
			players[index]=player; prepared[index]=true
		if index==current: activate_current()
	preparing=false

func activate_current():
	if not media_enabled or not prepared.has(current): return
	waiting=false
	if not prepared[current]:
		error=true; caption.text="该片段暂时无法读取，请选择其他影像。"; refresh(); return
	video=players[current]
	video.volume_db=0.0
	if video.is_playing(): video.stream_position=0.0
	else: video.play()
	video.paused=false; video.get_parent().show()
	skip_hold.hint()
	refresh()

func step(direction: int): play_clip(current+direction)
func replay(): play_clip(current)

func toggle_pause():
	if error or waiting or scrubbing: return
	skip_hold.reset()
	if ended: replay(); return
	freeze_still()
	paused=not paused
	if is_instance_valid(video): video.paused=paused
	refresh()

func skip_clip():
	if not media_enabled or waiting or error or ended or scrubbing: return
	video.paused=true
	finish()

func finish():
	skip_hold.reset()
	freeze_still()
	ended=true; clock=duration
	refresh()

func begin_scrub():
	if error or waiting or not is_instance_valid(video): return
	skip_hold.reset()
	freeze_still()
	scrubbing=true; scrub_was_paused=paused
	video.paused=true

func end_scrub(_changed: bool):
	if not scrubbing: return
	scrubbing=false
	seek_to(progress.value,scrub_was_paused)

func progress_changed(value: float):
	if scrubbing:
		status.text="跳转至 %s / %s"%[timecode(value),timecode(duration)]
	else: seek_to(value,paused)

func seek_to(seconds: float,keep_paused: bool=false):
	if waiting or error or not is_instance_valid(video): return
	skip_hold.reset()
	freeze_still()
	# Seek once on release. FFmpeg performs the frame search on its decode thread.
	clock=clampf(seconds,0,maxf(0,duration-.05)); ended=false; paused=keep_paused
	if not video.is_playing(): video.play()
	video.stream_position=clock
	if paused:
		# A paused VideoStreamPlayer skips FFmpeg's upload even after a
		# successful seek. Pump the queue at exactly zero media time, with
		# just this decoder silent. The request, dequeue and upload need
		# distinct process ticks, even when one tick outlasts the buffer.
		still_buffer=.5
		still_frames=3
		video.set_volume(0.)
		video.speed_scale=0.
	video.paused=false
	refresh()

func freeze_still():
	if still_frames==0: return
	still_frames=0
	video.paused=true
	video.speed_scale=1.
	video.volume_db=0.

func refresh():
	pause_button.text="重播" if ended else "继续" if paused else "暂停"
	pause_button.icon=REPLAY if ended else PLAY if paused else PAUSE
	pause_button.disabled=error or waiting
	caption.visible=error or paused or ended
	progress.editable=not error and not waiting
	if not scrubbing: progress.set_value_no_signal(clock)
	if scrubbing: return
	status.text="无法读取" if error else "正在准备影像…" if waiting else "%s  %s / %s"%["已结束" if ended else "已暂停" if paused else "放映中",timecode(clock),timecode(duration)]

func timecode(value: float) -> String: return "%02d:%02d"%[int(value)/60,int(value)%60]

func _process(delta: float):
	if current<0 or ended or error or waiting: return
	if still_frames:
		still_buffer-=delta
		if still_buffer<=0.:
			if still_frames>1: still_frames-=1
			else: freeze_still()
	if not hud.game.pointer.owns_focus():
		if scrubbing:
			scrubbing=false; seek_to(progress.value,true); focused_pause=not scrub_was_paused
		if not paused: toggle_pause(); focused_pause=true
		return
	if focused_pause: focused_pause=false; toggle_pause()
	if paused or scrubbing: return
	if is_instance_valid(video): clock=video.stream_position
	refresh()

func _input(event: InputEvent):
	if not media_enabled or not is_visible_in_tree() or hud==null or not hud.game.pointer.owns_focus(): return
	if not (waiting or error or ended or scrubbing) and skip_hold.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if scrubbing: return
		if key==KEY_SPACE: toggle_pause()
		elif key==KEY_R: replay()
		elif key>=KEY_1 and key<KEY_1+CLIPS.size():
			var channel=key-KEY_1
			rows[channel].grab_focus()
			play_clip(channel)
		else: return
		get_viewport().set_input_as_handled()

func _exit_tree(): stop_playback()

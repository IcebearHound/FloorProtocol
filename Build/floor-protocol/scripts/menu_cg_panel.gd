extends PanelContainer
## FFmpeg decoders are prepared once, across frames, and reused for switching.
const Media=preload("res://scripts/campaign/five_day_broadcast_media.gd")
const Bloodlines=preload("res://scripts/registry_skin.gd")
const CLIPS=[
	{"kind":"cctv","title":"昨夜 · 楼道监控","tag":"监控回放 / CAM 01","description":"101 门前的来访记录。敲门、回头，以及最后留下的空走廊。","duration":12.0},
	{"kind":"main","title":"槐荫片区 · 紧急通告","tag":"国家应急广播 / 槐防 005 号","description":"异常拟态生物防范通告：上门核验、居家安全与救援识别。"},
	{"kind":"night","title":"有线端 · 提前撤离通知","tag":"广播存档 / 夜间片段","description":"有线端传来的提前撤离消息。请留意通知的来源与措辞。"},
	{"kind":"correction","title":"正式频道 · 更正通告","tag":"广播存档 / 更正片段","description":"正式频道对先前通知的更正与核验提醒。"},
	{"kind":"morning","title":"清晨 · 撤离通知","tag":"国家应急广播 / 清晨片段","description":"清晨撤离安排与集合前的安全提醒。"}
]
var hud
var viewer: Control
var heading: Label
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

func build(owner,embedded: bool=false):
	hud=owner; name="MenuCGPanel"
	lazy_preparation=embedded; media_enabled=not embedded
	position=Vector2.ZERO if embedded else Vector2(60,48)
	size=Vector2(1152,864) if embedded else Vector2(1320,804)
	add_theme_stylebox_override("panel",Bloodlines.box("panel"))
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",14); add_child(body)
	var header=HBoxContainer.new(); body.add_child(header)
	var title=label(header,"影 像 档 案  /  CG 放映室",24 if embedded else 28); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(header,"返回值班室  ·  Esc",hud.close_modal)
	label(body,"值班室电视接收记录   ·   含剧情片段，请按需观看",16,Bloodlines.MUTED)
	body.add_child(HSeparator.new())
	var columns=HBoxContainer.new(); columns.add_theme_constant_override("separation",24); columns.size_flags_vertical=Control.SIZE_EXPAND_FILL; body.add_child(columns)
	var library=VBoxContainer.new(); library.custom_minimum_size.x=280 if embedded else 320; library.add_theme_constant_override("separation",12); columns.add_child(library)
	label(library,"馆藏片段  /  %02d"%CLIPS.size(),19,Bloodlines.RED)
	var scroll=ScrollContainer.new(); scroll.custom_minimum_size=Vector2(280 if embedded else 320,360); scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; library.add_child(scroll)
	var list=VBoxContainer.new(); list.size_flags_horizontal=Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation",12); scroll.add_child(list)
	for i in CLIPS.size():
		var clip=CLIPS[i]
		var row=button(list,"%02d  %s\n%s"%[i+1,clip.title,clip.tag],play_clip.bind(i))
		row.name="Clip_%s"%clip.kind; row.custom_minimum_size=Vector2(260 if embedded else 300,88); row.alignment=HORIZONTAL_ALIGNMENT_LEFT; row.add_theme_font_size_override("font_size",16)
		row.toggle_mode=true; rows.append(row)
	var note=label(library,"选择片段即开始放映\n空格 暂停 / 继续　·　R 从头重播",15,Bloodlines.MUTED); note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var screen=VBoxContainer.new(); screen.size_flags_horizontal=Control.SIZE_EXPAND_FILL; screen.add_theme_constant_override("separation",10); columns.add_child(screen)
	heading=label(screen,"",23)
	viewer=Control.new(); viewer.name="PlaybackScreen"; viewer.custom_minimum_size=Vector2(0,410); viewer.size_flags_vertical=Control.SIZE_EXPAND_FILL; viewer.clip_contents=true; screen.add_child(viewer)
	var black=ColorRect.new(); black.color=Color.BLACK; viewer.add_child(black); black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); black.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stamp=label(viewer,"",16); stamp.position=Vector2(18,12); stamp.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption=label(screen,"",16,Bloodlines.MUTED); caption.custom_minimum_size.y=48; caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	progress=HSlider.new(); progress.name="PlaybackProgress"; progress.custom_minimum_size.y=24; progress.step=.1; progress.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND; progress.tooltip_text="点击或拖动，跳转播放位置"; screen.add_child(progress)
	progress.drag_started.connect(begin_scrub); progress.drag_ended.connect(end_scrub); progress.value_changed.connect(progress_changed)
	var controls=HBoxContainer.new(); controls.add_theme_constant_override("separation",10); screen.add_child(controls)
	button(controls,"上一段",step.bind(-1))
	pause_button=button(controls,"暂停",toggle_pause); pause_button.name="PausePlayback"
	button(controls,"重播",replay)
	button(controls,"下一段",step.bind(1))
	status=label(controls,"",15,Bloodlines.MUTED); status.size_flags_horizontal=Control.SIZE_EXPAND_FILL; status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	play_clip(0)
	rows[0].grab_focus()
	if media_enabled: prepare_players()

func label(parent: Node,text: String,font_size: int,color: Color=Bloodlines.INK) -> Label:
	var result=Label.new(); result.text=text; result.add_theme_font_size_override("font_size",font_size); result.add_theme_color_override("font_color",color); parent.add_child(result); return result

func button(parent: Node,text: String,action: Callable) -> Button:
	var result=Button.new(); result.text=text; result.custom_minimum_size.y=42; result.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND; result.pressed.connect(action); parent.add_child(result); return result

func stop_playback():
	closing=true; media_enabled=false; set_process(false); set_process_input(false); current=-1
	for player in players.values():
		player.paused=true; player.volume_db=-80.0
	video=null

func suspend_playback():
	media_enabled=false; set_process(false); set_process_input(false)
	if scrubbing: scrubbing=false
	for player in players.values(): player.paused=true; player.volume_db=-80.0

func start_playback():
	if closing: return
	media_enabled=true; set_process(true); set_process_input(true)
	play_clip(maxi(0,current))

func play_clip(index: int):
	if closing: return
	if is_instance_valid(video):
		video.paused=true; video.get_parent().hide()
		# FFmpeg queues the rewind on its decoder thread; no decoder is destroyed.
		if video.is_playing(): video.stream_position=0.0
	video=null
	current=posmod(index,CLIPS.size()); clock=0; paused=false; ended=false; error=false; focused_pause=false; scrubbing=false
	var clip=CLIPS[current]
	heading.text=clip.title; caption.text=clip.description; stamp.text=""
	for i in rows.size(): rows[i].set_pressed_no_signal(i==current)
	duration=12.0 if current==0 else Media.duration(clip.kind)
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
			var aspect=AspectRatioContainer.new(); aspect.name="Film_"+CLIPS[index].kind; aspect.ratio=16.0/9.0 if index==0 else 4.0/3.0; aspect.stretch_mode=AspectRatioContainer.STRETCH_FIT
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
	refresh()

func step(direction: int): play_clip(current+direction)
func replay(): play_clip(current)

func toggle_pause():
	if error or waiting or scrubbing: return
	if ended: replay(); return
	paused=not paused
	if is_instance_valid(video): video.paused=paused
	refresh()

func finish():
	ended=true; clock=duration
	refresh()

func begin_scrub():
	if error or waiting or not is_instance_valid(video): return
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
	# Seek once on release. FFmpeg performs the frame search on its decode thread.
	clock=clampf(seconds,0,maxf(0,duration-.05)); ended=false; paused=keep_paused
	if not video.is_playing(): video.play()
	video.stream_position=clock; video.paused=paused
	refresh()

func refresh():
	pause_button.text="重播" if ended else "继续" if paused else "暂停"
	pause_button.disabled=error or waiting
	progress.editable=not error and not waiting
	if not scrubbing: progress.set_value_no_signal(clock)
	if scrubbing: return
	status.text="无法读取" if error else "正在准备影像…" if waiting else "%s  %s / %s"%["已结束" if ended else "已暂停" if paused else "放映中",timecode(clock),timecode(duration)]

func timecode(value: float) -> String: return "%02d:%02d"%[int(value)/60,int(value)%60]

func _process(_delta: float):
	if current<0 or ended or error or waiting: return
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
	if not is_visible_in_tree() or hud==null or not hud.game.pointer.owns_focus(): return
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_SPACE: toggle_pause(); get_viewport().set_input_as_handled()
		elif key==KEY_R: replay(); get_viewport().set_input_as_handled()

func _exit_tree(): stop_playback()

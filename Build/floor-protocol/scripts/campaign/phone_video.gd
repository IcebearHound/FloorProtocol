extends HBoxContainer
## One screen, one transport. Keep the camera's contact sheet intact,
## including its lazy thumbnails, paired exposures and deletion safeguards.
const Catalog=preload("res://scripts/campaign/phone_media_catalog.gd")
const Player=preload("res://scripts/campaign/phone_media_player.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const GOLD=Color("ffcd73")
var phone
var c
var camera
var tabs={}
var tab=""
var entries=[]
var buttons=[]
var selected=-1
var player: Player
var stage: Control
var prompt: Label
var caption: Label
var play: Button
var progress: HSlider
var stamp: Label
var erase: Button
var confirm: Button
var timeline: HBoxContainer
var scrubbing=false
var skip_hold
var generation=0
var rights=[]
var recheck=0.

func setup(handset,from_gallery: bool=false):
	name="PhoneVideo"
	phone=handset; c=phone.c
	camera=phone.camera_app; camera.storage()
	generation=c.boot_generation
	visibility_changed.connect(suspend_if_hidden)
	custom_minimum_size.y=maxf(360.,c.panel.size.y-160.)
	add_theme_constant_override("separation",20)
	var header=c.panel_body.get_node("PhoneAppHeader")
	var nav=phone.apps.row(header)
	nav.size_flags_horizontal=SIZE_SHRINK_CENTER
	header.move_child(nav,phone.wide_clock.get_index())
	nav.add_theme_constant_override("separation",4)
	for section in Catalog.TABS:
		var button=action(nav,section,show_tab.bind(section),90 if section.length()>3 else 72)
		button.name="MediaTab"+str(tabs.size())
		tabs[section]=button
	show_tab("录像" if from_gallery or camera.latest_video else "相机照片")

func action(parent: Control,title: String,callback: Callable,width: int) -> Button:
	var button=phone.button(title,callback,width)
	button.icon=null; button.tooltip_text=""
	button.autowrap_mode=TextServer.AUTOWRAP_OFF
	parent.add_child(button)
	return button

func show_tab(section: String):
	skip_hold=null
	for child in get_children():
		remove_child(child); child.queue_free()
	player=null; selected=-1; scrubbing=false
	buttons.clear(); entries.clear()
	tab=section
	for key in tabs:
		tabs[key].theme_type_variation="PhonePrimary" if key==tab else "PhoneQuiet"
	if tab=="相机照片":
		var sheet=preload("res://scripts/campaign/phone_album.gd").new()
		add_child(sheet)
		sheet.setup(camera)
		sheet.photo_deleted.connect(show_tab.bind(tab))
		return
	entries=Catalog.collect(tab,c,camera.album)
	rights=access_state()
	build_stage()
	var library=VBoxContainer.new()
	library.custom_minimum_size.x=clampf(c.panel.size.x*.28,298.,384.)
	library.add_theme_constant_override("separation",10)
	add_child(library)
	var head=phone.apps.row(library)
	var open_count=entries.size()-entries.count({})
	var total=phone.apps.text(head,"%s   %02d / %02d"%[tab,open_count,entries.size()],18,Glass.BLUE)
	total.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if tab=="录像":
		action(head,"打开相机",phone.open.bind("camera"),114)
	var scroll=ScrollContainer.new()
	scroll.size_flags_vertical=SIZE_EXPAND_FILL; scroll.follow_focus=true
	library.add_child(scroll)
	var drag=preload("res://scripts/campaign/phone_drag_scroll.gd").new()
	scroll.add_child(drag); drag.setup(scroll)
	var list=VBoxContainer.new()
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",7)
	scroll.add_child(list)
	for i in entries.size():
		add_row(list,i)
	if selected>=0:
		select(selected,false)
		scroll.ensure_control_visible.call_deferred(buttons[selected])
	else:
		prompt.text={"录像":"按 V 录下第一段视频","对白":"还没有可回听的对白","现场照片":"还没有现场照片"}.get(tab,"未解锁")
		caption.text="在相机里开始录像，或回看已保存的监控。" if tab=="录像" else "随调查进度收录"
		timeline.hide()

func build_stage():
	var left=VBoxContainer.new()
	left.size_flags_horizontal=SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation",12)
	add_child(left)
	stage=Control.new(); stage.name="MediaStage"
	stage.size_flags_vertical=SIZE_EXPAND_FILL
	stage.clip_contents=true
	left.add_child(stage)
	stage.draw.connect(draw_stage)
	stage.resized.connect(stage.queue_redraw)
	prompt=phone.apps.text(stage,"",22,Glass.INK)
	prompt.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	prompt.offset_top=106; prompt.offset_left=48; prompt.offset_right=-48
	prompt.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stage.gui_input.connect(picture_input)
	caption=phone.apps.text(left,"",19)
	caption.max_lines_visible=3
	caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	timeline=phone.apps.row(left)
	play=action(timeline,"播放",toggle,100); play.name="MediaPlay"
	if tab in ["录像","游戏 CG"]:
		skip_hold=preload("res://scripts/media_skip.gd").mount(stage,c.game,skip_clip,toggle)
		play.tooltip_text="轻按空格暂停或继续，长按空格跳过"
	play.theme_type_variation="PhonePrimary"
	progress=HSlider.new(); progress.name="MediaPosition"
	progress.size_flags_horizontal=SIZE_EXPAND_FILL
	progress.step=.01; progress.editable=false
	progress.accessibility_name="播放进度"
	timeline.add_child(progress)
	progress.drag_started.connect(func():
		scrubbing=true
		if skip_hold: skip_hold.reset())
	progress.drag_ended.connect(end_scrub)
	progress.value_changed.connect(locate)
	stamp=phone.apps.text(timeline,"",18,Glass.BLUE)
	stamp.add_theme_font_override("font",Ink.INDEX)
	stamp.autowrap_mode=TextServer.AUTOWRAP_OFF
	stamp.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	stamp.size_flags_horizontal=SIZE_SHRINK_END
	confirm=action(timeline,"确认删除",delete_clip,110)
	confirm.add_theme_color_override("font_color",Glass.DANGER)
	confirm.hide()
	erase=action(timeline,"删除录像",arm,110)
	erase.hide()

func draw_stage():
	stage.draw_style_box(Glass.plate(Color("0a1017"),16),Rect2(Vector2.ZERO,stage.size))
	if player: return
	var center=(stage.size*.5).round()-Vector2(0,28)
	var tint=Glass.MUTED if selected<0 else GOLD
	for i in 2:
		var x=18 if i==0 else stage.size.x-30
		for n in range(20,int(stage.size.y)-24,36):
			stage.draw_style_box(Glass.plate(Color("232c36"),3),Rect2(x,n,12,17))
	stage.draw_circle(center,46,Glass.SURFACE,true,-1,true)
	stage.draw_circle(center,46,Color(tint,.32),false,1.5,true)
	if selected<0:
		stage.draw_texture_rect(Glass.glyph("lock"),Rect2(center-Vector2(19,19),Vector2(38,38)),false,tint)
	else:
		stage.draw_colored_polygon([center+Vector2(-10,-17),center+Vector2(18,0),center+Vector2(-10,17)],tint)

func add_row(list: Control,i: int):
	var entry=entries[i]
	var locked=entry.is_empty()
	var b=action(list,"",select.bind(i),0)
	b.name="MediaSlot"+str(i)
	b.disabled=locked
	b.mouse_default_cursor_shape=CURSOR_ARROW if locked else CURSOR_POINTING_HAND
	b.custom_minimum_size.y=58 if locked else 78
	var line=phone.apps.row(b)
	line.mouse_filter=MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,12)
	var number=phone.apps.text(line,"%02d"%(i+1),19,Glass.MUTED if locked else GOLD)
	number.add_theme_font_override("font",Ink.INDEX)
	number.size_flags_horizontal=SIZE_SHRINK_BEGIN
	number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var stack=VBoxContainer.new()
	stack.size_flags_horizontal=SIZE_EXPAND_FILL
	stack.size_flags_vertical=SIZE_SHRINK_CENTER
	stack.mouse_filter=MOUSE_FILTER_IGNORE
	line.add_child(stack)
	var title=phone.apps.text(stack,"未解锁" if locked else entry.title,17,Glass.MUTED if locked else Glass.INK)
	title.max_lines_visible=1; title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.accessibility_name=number.text+"  "+title.text
	if locked:
		var lock=TextureRect.new()
		lock.texture=Glass.glyph("lock"); lock.modulate=Glass.MUTED
		lock.custom_minimum_size.x=22; lock.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.mouse_filter=MOUSE_FILTER_IGNORE; line.add_child(lock)
	else:
		var note=phone.apps.text(stack,entry.note,15,Glass.MUTED)
		note.max_lines_visible=1; note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.accessibility_name+="  "+entry.note
		if selected<0: selected=i
	buttons.append(b)

func release():
	if skip_hold: skip_hold.reset()
	if player:
		stage.remove_child(player); player.queue_free(); player=null
	scrubbing=false
	stage.queue_redraw()

func is_motion_reel(row: Dictionary) -> bool:
	return row.get("reel","")=="group_visit" and c.active and c.five_day.enabled()

func select(index: int,run: bool=true):
	if index<0 or index>=entries.size() or entries[index].is_empty(): return
	if not current(): return
	release()
	if run and is_motion_reel(entries[index]):
		c.five_day.group_visit.open_replay("phone")
		return
	selected=index
	for i in buttons.size():
		buttons[i].theme_type_variation="PhoneTab" if i==index else ""
	var row=entries[index]
	erase.visible=row.kind=="clip"; erase.text="删除录像"; confirm.hide()
	timeline.visible=row.kind not in ["still","print"]
	progress.visible=not is_motion_reel(row); stamp.visible=progress.visible
	stage.mouse_default_cursor_shape=CURSOR_POINTING_HAND if timeline.visible else CURSOR_ARROW
	caption.text=row.title
	caption.tooltip_text=row.title
	prompt.text=row.note
	prompt.show()
	progress.editable=false; progress.set_value_no_signal(0)
	play.text="播放"; play.disabled=false; stamp.text=""
	if run or row.kind in ["clip","frames","still","print"]: start(run)

func start(run: bool=true):
	if not current() or selected<0: return
	if run and timeline.visible and interrupted():
		stamp.text="稍后再播放"
		return
	release()
	prompt.hide()
	player=Player.new()
	stage.add_child(player)
	player.picked.connect(identify)
	var entry=entries[selected]
	if is_motion_reel(entry):
		# The gallery's automatic selection is only a poster. One set of
		# playback controls, one cursor and one click target live in the deck.
		var clip=c.public.five_day.world.group_visit
		entry={"kind":"print","value":preload("res://scripts/campaign/archive_print.gd").recorded_frame(clip)}
	player.setup(c,entry,camera.album)
	if not run: player.pause(true)
	elif skip_hold and timeline.visible and player.error.is_empty(): skip_hold.hint()
	sync()

func displayed(lens: String) -> Dictionary:
	if not player or not player.is_visible_in_tree() or player.item.get("lens","")!=lens: return {}
	if not player.error.is_empty() or player.current_frame<0: return {}
	return player.item.value[player.current_frame]

func identify(marker):
	if not current() or interrupted() or not player or marker not in player.markers or not marker.is_visible_in_tree(): return
	if not player.bounds.has(marker.subject): return
	player.pause(true); sync()
	var item=player.item
	marker.acknowledge()
	var index=player.current_frame
	var row=item.value[index]
	caption.text=item.title+"   ·   已识别人影"
	if not c.active or not c.five_day.enabled(): return
	var f=c.public.five_day
	if item.has("lens"):
		if row.get("beat","")!=f.event or f.event=="D5-04": return
		if f.event=="D4-01": return
		c.request("five_view","video:%s:%s:%s"%[f.event,marker.subject,String.num(row.total,9)],item.lens)
	elif item.get("reel","")=="intrusion" and f.event=="D4-03" and f.done.has("wake") and not f.done.has("record"):
		if index!=Evidence.entry_index(item.value): return
		c.request("five_intrusion_view","start","phone")
		c.request("five_intrusion_confirm","D4-03/record/entry:"+str(index),"phone")

func skip_clip():
	if not player or player.ended or interrupted() or scrubbing or not current(): return
	player.pause(true)
	player.finish()
	sync()

func toggle():
	if selected<0 or not current() or not timeline.visible or play.disabled: return
	if skip_hold: skip_hold.reset()
	if is_motion_reel(entries[selected]):
		select(selected)
		return
	caption.text=entries[selected].title
	if not player or player.ended: start()
	elif player.paused and interrupted():
		stamp.text="稍后再播放"
		return
	else:
		if skip_hold and player.paused and player.elapsed==0.: skip_hold.hint()
		player.pause(not player.paused)
	sync()

func picture_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		toggle()
		stage.accept_event()

func end_scrub(changed: bool):
	scrubbing=false
	if changed: locate(progress.value)

func locate(seconds: float):
	if not player or not progress.editable: return
	if skip_hold: skip_hold.reset()
	if scrubbing: stamp.text=timecode(seconds)+"  /  "+timecode(player.duration)
	elif current() and not interrupted():
		player.seek(seconds)
		caption.text=player.item.title

func timecode(seconds: float) -> String:
	return "%02d:%02d"%[int(seconds)/60,int(seconds)%60]

func sync():
	if not player: return
	if skip_hold and player.ended: skip_hold.reset()
	play.disabled=not player.error.is_empty()
	play.text="重播" if player.ended else "继续" if player.paused and player.elapsed>0 else "播放" if player.paused or play.disabled else "暂停"
	progress.editable=not play.disabled and player.seekable and player.duration>0.
	if scrubbing: return
	progress.max_value=maxf(.01,player.duration)
	progress.set_value_no_signal(player.elapsed)
	stamp.text=timecode(player.elapsed)+"  /  "+timecode(player.duration)

func arm():
	confirm.visible=not confirm.visible
	erase.text="取消" if confirm.visible else "删除录像"

func delete_clip():
	if not confirm.visible or not current() or selected<0: return
	var entry=entries[selected]
	if entry.kind!="clip": return
	var file=str(entry.value.file)
	if not file.is_valid_filename() or not file.begins_with("VID_") or not file.ends_with(".fpv"): return
	release()
	if DirAccess.remove_absolute(camera.album.path_join(file))!=OK:
		arm(); prompt.text="删除失败，录像仍在本机"; prompt.show()
		return
	show_tab(tab)

func access_state() -> Array:
	var f=c.public.get("five_day",{})
	var facts=c.public.get("evidence",{})
	if tab in ["音频","游戏 CG"]:
		var state=[facts.keys(),f.get("branches",{}).get("network_repaired",false),c.public.get("stage",""),"E-02" in f.get("history",[])]
		if tab=="音频":
			state.append_array([f.get("night_line",{}).duplicate(),Catalog.Line.live(f),Catalog.inventory(c).duplicate(),f.get("messages",[]).size()])
		return state
	if tab=="录像":
		var world=f.get("world",{})
		return [c.public.get("flags",{}).get("terminal_unlocked",false),c.public.get("cameras",{}).keys(),
			world.get("group_visit",{}).get("frames",[]).size(),world.get("intrusion",{}).get("frames",[]).size(),facts.has("morning_return")]
	if tab=="现场照片": return [facts.keys(),c.services.photos.size()]
	return [c.public.get("dialogue_serial",0)]

func current() -> bool:
	if not is_visible_in_tree() or generation!=c.boot_generation or camera.album!=camera.album_path(c.public): return false
	if rights!=access_state():
		show_tab(tab)
		return false
	return true

func interrupted() -> bool:
	if c.paused or c.failure or not c.game.pointer.owns_focus(): return true
	return c.active and c.five_day.enabled() and c.five_day.media.voice_active()

func suspend_if_hidden():
	if player and not is_visible_in_tree():
		player.pause(true)
		sync()

func _process(delta):
	if not is_visible_in_tree(): return
	if generation!=c.boot_generation or camera.album!=camera.album_path(c.public):
		hide()
		return
	if tab=="相机照片": return
	recheck-=delta
	if recheck<=0.:
		recheck=.25
		if not current(): return
	if not player or player.ended or not player.error.is_empty(): return
	if player.paused and (not skip_hold or skip_hold.started<0): return
	if interrupted():
		if skip_hold and skip_hold.started>=0: skip_hold.reset()
		if player.paused: return
		player.pause(true)
	else: player.advance(delta)
	sync()

func _input(event: InputEvent):
	if not is_visible_in_tree() or tab=="相机照片" or not c.game.pointer.owns_focus(): return
	if skip_hold and player and not player.ended and not play.disabled and timeline.visible:
		if not scrubbing and not is_motion_reel(entries[selected]) and skip_hold.handle(event):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE and selected>=0 and timeline.visible:
		toggle()
		get_viewport().set_input_as_handled()

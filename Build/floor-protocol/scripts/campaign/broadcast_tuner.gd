extends Control
## A local TV and its twelve presets. The host owns the programme clock,
## each listener's progress and consent to sign off together.
const Ink=preload("res://scripts/registry_skin.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const Legacy=preload("res://scripts/campaign/five_day_broadcast_screen.gd")
const Key=preload("res://scripts/field_key.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const MINT=Color("a5dfc8")
const AMBER=Color("ffbf78")
const LEGENDS=["插播","拟态","敲门","回拨","单据","辨认","门窗","物资","伤员","撤离","核验","联络"]
const SCREEN=Rect2(14,14,770,610)
const PAD=Vector2(832,182)
var tv
var codes: Dictionary
var shots: Array
var presets=[]
var buttons={}
var title: Label
var captions: RichTextLabel
var film: VideoStreamPlayer
var picture: Control
var route_card: Control
var countdown=-1
var legacy: Control
var sound: AudioStreamPlayer
var motion: CheckBox
var room: AudioStreamPlayer3D
var prior_volume=0.
var attenuated=false
var segment=-1
var available=0
var credited=[]
var fraction=0.
var cursor=0.
var playing=false
var started=false
var priming=0
var last_cue=""
var stamp=[]
var finish: Button
var agreed=false
var closing=false
var lamps=0
var party_size=1
var more: Button
var missed: Button
var chain: Button
var sequence=[]
var continuous=false
var digest
var reel_button
var replay=false
var advancing=false
const METAL=preload("res://assets/fieldwork/hammertone.png")
const LENS=preload("res://assets/fieldwork/tuning_glass.png")

var skip_hold

func setup(owner_tv):
	tv=owner_tv
	var c=tv.c
	name="BroadcastTuner"
	custom_minimum_size=Vector2(1212,724)
	size_flags_horizontal=SIZE_SHRINK_CENTER
	mouse_filter=MOUSE_FILTER_IGNORE
	codes=c.public.five_day.codes
	shots=Film.shots(codes)
	var housing=StyleBoxFlat.new()
	housing.bg_color=Color("252b2b"); housing.set_corner_radius_all(19)
	housing.set_border_width_all(2); housing.border_color=Color("49504d")
	housing.shadow_size=24; housing.shadow_color=Color("000000ac")
	c.panel.add_theme_stylebox_override("panel",housing)
	c.panel.theme=Ink.THEME
	c.panel.size=Vector2(1286,778)
	c.panel.position=((c.panel.get_parent().size-c.panel.size)*.5).round()
	c.panel_body.add_child(self)
	picture=Control.new(); picture.name="Picture"; add_child(picture)
	picture.position=SCREEN.position; picture.size=Vector2(SCREEN.size.x,474)
	picture.clip_contents=true; picture.mouse_filter=MOUSE_FILTER_IGNORE
	var full_size=Vector2(SCREEN.size.x,SCREEN.size.x*.75)
	# Show the original 4:3 programme above its burnt-in subtitle strip.
	# The larger live transcript below keeps the entire segment accessible.
	if Film.Media.matches(codes):
		film=VideoStreamPlayer.new(); film.name="SegmentPlayer"
		film.expand=true; film.size=full_size; film.bus="Voice"
		film.stream=load(Film.Media.path("main")); film.visible=false
		film.mouse_filter=MOUSE_FILTER_IGNORE; picture.add_child(film)
		film.finished.connect(end_segment)
	else:
		# The modern recording must never overwrite an older run's identifiers.
		legacy=Legacy.new(); legacy.size=full_size; legacy.visible=false; picture.add_child(legacy)
		sound=AudioStreamPlayer.new(); sound.bus="Voice"; add_child(sound)
		sound.finished.connect(end_segment)
	route_card=Control.new(); route_card.mouse_filter=MOUSE_FILTER_IGNORE
	picture.add_child(route_card); route_card.size=picture.size; route_card.hide()
	route_card.draw.connect(draw_route)
	skip_hold=preload("res://scripts/media_skip.gd").mount(picture,c.game,skip_segment,toggle)
	room=tv.w.media.speech
	captions=RichTextLabel.new(); captions.name="Teletext"; add_child(captions)
	Pad.watch(waiting_caption)
	captions.position=Vector2(40,500); captions.size=Vector2(718,116)
	captions.add_theme_font_override("normal_font",Ink.BODY)
	captions.add_theme_font_size_override("normal_font_size",23)
	captions.add_theme_constant_override("line_separation",3)
	captions.scroll_active=false; captions.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	captions.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; captions.mouse_filter=MOUSE_FILTER_IGNORE
	var hit=bare("ScreenPlay",SCREEN,"播放或暂停本段",screen_press)
	hit.focus_mode=FOCUS_NONE
	title=c.label("",22); add_child(title)
	title.position=Vector2(900,84); title.size=Vector2(284,42)
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode=TextServer.AUTOWRAP_OFF; title.clip_text=true
	title.add_theme_color_override("font_color",MINT)
	for i in shots.size():
		var rect=Rect2(PAD+Vector2((i%3)*120,(i/3)*89),Vector2(108,78))
		var b=bare("Preset%02d"%(i+1),rect,"%02d  %s"%[i+1,shots[i].title],tune.bind(i))
		presets.append(b)
	button(KEY_LEFT,"←","上一段",Vector2(12,650),tv.local_action.bind("previous"))
	button(KEY_SPACE,"Space","播放本段",Vector2(149,650),toggle)
	button(KEY_RIGHT,"→","下一段",Vector2(330,650),tv.local_action.bind("next"))
	if film:
		reel_button=button(KEY_V,"V","看快报",Vector2(467,650),play_digest)
	button(KEY_T,"T","完整录像" if film else "旧版示例录像",Vector2(620 if film else 552,650),tv.local_action.bind("master"))
	button(KEY_ESCAPE,"Esc","返回",Vector2(1066,6),c.close_panel)
	missed=button(KEY_Q,"Q","下个漏段",Vector2(826,543),tv.open_next_record_gap)
	more=button(KEY_F,"F","全部段落",Vector2(1018,543),scope)
	finish=button(KEY_ENTER,"Enter","结束收看",Vector2(826,543),tv.finish_reading)
	finish.name="FinishReading"
	chain=button(KEY_A,"A","连播漏段",Vector2(826,610),play_missed)
	motion=tv.cinema.options(self)
	motion.position=Vector2(1024,614); motion.size=Vector2(160,46)
	motion.add_theme_font_size_override("font_size",18)
	tv.record_next=buttons[KEY_RIGHT]; tv.record_finish=finish
	tv.update_record_controls(c.public.five_day.world.broadcast,shots)

func bare(id: String,r: Rect2,description: String,action: Callable) -> Button:
	var b=Button.new(); add_child(b); b.name=id; b.position=r.position; b.size=r.size
	b.accessibility_name=description; b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.flat=true
	for state in ["normal","hover","pressed","focus","disabled"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for signal_key in [b.mouse_entered,b.mouse_exited,b.focus_entered,b.focus_exited,b.button_down,b.button_up]:
		signal_key.connect(queue_redraw)
	b.pressed.connect(action)
	return b

func button(code: int,key: String,verb: String,pos: Vector2,action: Callable):
	var b=Key.new(); add_child(b); b.position=pos
	b.configure(key,verb,action,MINT if code in [KEY_SPACE,KEY_ENTER] else Ink.INK)
	buttons[code]=b
	return b

func key_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event is InputEventKey: return false
	if started and not tv.suspended and skip_hold.handle(event): return true
	if not event.pressed: return false
	if event.alt_pressed or event.is_command_or_control_pressed(): return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_ESCAPE or not buttons.has(code): return false
	var b=buttons[code]
	if not event.echo and b.visible and not b.disabled: b.pressed.emit()
	return true

func screen_press():
	if available: toggle()
	else: scope()

func scope():
	if tv.record_complete_view: tv.open_record()
	else: tv.browse_complete_record()

func tune(index: int):
	if index<0 or index>=available or index==segment: return
	tv.show_record_page(index)

func waiting_caption():
	if segment>=0: return # Never overwrite a live transcript on device change.
	captions.text="按 "+Pad.label("F")+" 或点屏幕，调出完整通告。"

func refresh(s: Dictionary,r: Dictionary,count: int,gaps: Array):
	if count==0:
		var left=maxi(0,ceili(tv.remaining(s,float(shots[0].end))))
		if countdown!=left:
			countdown=left; route_card.queue_redraw()
	party_size=tv.c.game.players.size()
	var ready=s.get("lamps",[])
	var local=tv.c.game.local_player
	var voted=is_instance_valid(local) and local.peer_id in ready
	var cycle=[tv.record_page,count,tv.record_complete_view,r.get("seen",[]).size(),s.get("finished",false),tv.solo_reading(),party_size,ready.size(),voted]
	if cycle==stamp:
		update_meter(r)
		return
	stamp=cycle
	available=count; credited=r.get("seen",[]).duplicate()
	sequence=gaps.duplicate()
	more.visible=not s.get("finished",false)
	if more.visible: more.rename_verb("仅已播" if tv.record_complete_view else "全部段落")
	lamps=ready.size()
	agreed=voted
	finish.visible=tv.record_complete_view and more.visible and gaps.is_empty() and (tv.solo_reading() or party_size>1)
	if finish.visible:
		finish.rename_verb("结束收看" if party_size<2 else "撤回同意" if voted else "一起收机")
		if party_size>1: finish.accessibility_description="全员收齐十二段并同意后结束直播，已有 %d 人同意，共 %d 人"%[lamps,party_size]
		else: finish.accessibility_description=""
	if not s.get("finished",false) and (not finish.visible or (closing and not voted)): closing=false
	missed.visible=not finish.visible and tv.next_record_gap(gaps)>=0
	buttons[KEY_LEFT].disabled=tv.record_page<=0
	buttons[KEY_RIGHT].disabled=tv.record_page+1>=available
	buttons[KEY_SPACE].disabled=available==0
	for code in [KEY_LEFT,KEY_RIGHT,KEY_SPACE]:
		buttons[code].modulate.a=.36 if buttons[code].disabled else 1.
	for i in presets.size(): presets[i].disabled=i>=available
	var target=clampi(tv.record_page,0,available-1) if available else -1
	get_node("ScreenPlay").accessibility_name="播放或暂停本段" if available else "调出完整通告"
	if target!=segment: load_segment(target)
	chain.visible=not reading_digest() and (continuous or not sequence.is_empty())
	if segment<0:
		route_card.show()
		title.text="等待第一段播完"
		waiting_caption()
		if tv.reading: tv.c.request("five_broadcast","stop",""); tv.reading=false
	else: update_meter(r)
	queue_redraw()

func update_meter(r: Dictionary):
	if segment<0: return
	var shot=shots[segment]
	var amount=1. if int(shot.id) in credited else clampf(float(r.get("reading",{}).get(str(segment),0))/tv.read_time(shot),0,1)
	if amount!=fraction: fraction=amount; queue_redraw()

func set_continuous(value: bool):
	continuous=value
	chain.rename_verb("停止连播" if continuous else "连播漏段")
	chain.visible=continuous or not sequence.is_empty()

func play_missed():
	if continuous:
		set_continuous(false)
		if playing: toggle()
		return
	if sequence.is_empty(): return
	if segment not in sequence: tune(sequence[0])
	set_continuous(true)
	if not playing: toggle()

func next_missed():
	if not continuous or not is_visible_in_tree(): return
	var index=tv.next_record_gap(sequence)
	if index<0:
		set_continuous(false); return
	tune(index)
	set_continuous(true)
	toggle()

func reading_digest() -> bool:
	return is_instance_valid(digest) and digest.visible

func play_digest():
	if not film: return
	if reading_digest():
		load_segment(segment)
		return
	# Switching the scope is the same personal action as selecting the
	# twelve illuminated presets. It never changes a teammate's clock.
	if not tv.record_complete_view and available<shots.size(): tv.read_instead()
	if segment<0: return
	replay=sequence.is_empty()
	if not replay and segment not in sequence: tune(sequence[0])
	load_segment(segment,true)

func start_digest():
	skip_hold.hint()
	if not is_instance_valid(digest):
		digest=preload("res://scripts/campaign/bulletin_stills.gd").new()
		picture.add_child(digest)
	digest.play(segment,tv.read_time(shots[segment]),codes.notice,motion.button_pressed)
	started=true; playing=true; chain.hide()
	dim(true)
	buttons[KEY_SPACE].rename_verb("暂停")
	reel_button.rename_verb("原片段")
	transcript(true)
	queue_redraw()

func next_cut():
	# Let the host tell us when this still has a receipt. A short cue,
	# dropped frame or reconnect must never jump over an unread panel.
	if not playing or not reading_digest() or not digest.complete or fraction<1.: return
	var target=segment+1 if replay else tv.next_record_gap(sequence)
	if target>=0 and target<shots.size():
		advancing=true
		tv.show_record_page(target)
		advancing=false
	else:
		started=false; playing=false
		skip_hold.reset()
		dim(tv.c.public.five_day.event=="D5-01")
		buttons[KEY_SPACE].rename_verb("重听本段")
		queue_redraw()

func load_segment(index: int,brief=false):
	skip_hold.reset()
	if is_instance_valid(digest): digest.close()
	if reel_button: reel_button.rename_verb("看快报")
	set_continuous(false)
	playing=false; started=false; priming=0; segment=index; route_card.hide()
	if film: film.stop(); film.visible=false
	if sound: sound.stop(); legacy.visible=false
	buttons[KEY_SPACE].rename_verb("播放本段")
	if index<0:
		dim(false); return
	var shot=shots[index]
	route_card.visible=index==shots.size()-1
	route_card.queue_redraw()
	tv.record_page=index
	closing=false
	title.text=shot.title
	cursor=shot.start
	if brief or advancing:
		route_card.hide()
		start_digest()
	elif film and index<shots.size()-1:
		# Decode a still, silently. Playback always starts from the true
		# in-point, not the preview frame, and cannot leak into the next shot.
		film.volume_db=-80; film.play(); film.paused=false
		film.stream_position=lerpf(shot.start,shot.end,.62)/Film.Media.MAIN_RATE
		priming=3
	elif legacy:
		sound.stream=load("res://assets/five-day/authored/day-%02d.wav"%int(shot.id))
		legacy.visible=true; legacy.reduce_motion=motion.button_pressed
		legacy.present(lerpf(shot.start,shot.end,.6),codes,false)
	if not reading_digest(): transcript(true)
	tv.reading=true
	tv.c.request("five_broadcast","read",str(index))
	dim(reading_digest() or tv.c.public.five_day.event=="D5-01")

func dim(on: bool):
	if not is_instance_valid(room) or on==attenuated: return
	if on: prior_volume=room.volume_db
	room.volume_db=-78. if on else prior_volume
	attenuated=on

func toggle():
	if segment<0: return
	skip_hold.reset()
	if reading_digest():
		if not started:
			start_digest()
			return
		playing=not playing
		digest.pause(not playing)
		dim(playing or tv.c.public.five_day.event=="D5-01")
		buttons[KEY_SPACE].rename_verb("暂停" if playing else "继续")
		return
	playing=not playing
	route_card.hide()
	if not started: skip_hold.hint()
	if film:
		priming=0; film.visible=true
		if not started:
			if not film.is_playing(): film.play()
			film.stream_position=shots[segment].start/Film.Media.MAIN_RATE
		film.volume_db=0; film.paused=not playing
	else:
		if not started: sound.play()
		sound.stream_paused=not playing
	started=true
	dim(playing or tv.c.public.five_day.event=="D5-01")
	buttons[KEY_SPACE].rename_verb("暂停" if playing else "继续")
	queue_redraw()

func skip_segment():
	if not started or tv.suspended: return
	# Leave unread presets in the gap list; never advance the host receipt.
	set_continuous(false)
	if reading_digest(): load_segment(segment)
	else: end_segment()

func end_segment():
	if not started: return
	skip_hold.reset()
	playing=false; started=false
	if film: film.paused=true
	if sound: sound.stop()
	dim(tv.c.public.five_day.event=="D5-01")
	route_card.visible=segment==shots.size()-1
	cursor=shots[segment].end
	buttons[KEY_SPACE].rename_verb("重播本段")
	transcript(true); queue_redraw()
	# Wait for the decoder to finish dispatching its end signal first.
	if continuous: next_missed.call_deferred()

func transcript(force: bool=false):
	var text=Film.format_text(shots[segment].narration,codes)
	var part=Film.Media.caption(cursor).replace("\n","") if playing and film else ""
	if reading_digest(): part=str(digest.cue[2]).replace("\n","")
	if not force and part==last_cue: return
	last_cue=part
	captions.clear()
	var offset=text.find(part) if not part.is_empty() else -1
	if offset<0: captions.add_text(text); return
	captions.add_text(text.left(offset))
	captions.push_color(AMBER); captions.add_text(part); captions.pop()
	captions.add_text(text.substr(offset+part.length()))

func suspend():
	skip_hold.reset()
	if film: film.paused=true
	if sound: sound.stream_paused=true
	if reading_digest(): digest.pause(true)

func resume():
	if reading_digest(): digest.pause(not playing)
	elif film: film.paused=not playing and priming==0
	elif sound: sound.stream_paused=not playing

func _process(delta):
	if segment<0 or tv.suspended: return
	if reading_digest():
		if not playing: return
		digest.advance(delta,motion.button_pressed)
		next_cut()
		return
	if priming>0:
		priming-=1
		if priming==0: film.paused=true; film.visible=true
	if not playing: return
	var shot=shots[segment]
	cursor=film.stream_position*Film.Media.MAIN_RATE if film else shot.start+sound.get_playback_position()
	if cursor>=shot.end-.045:
		end_segment(); return
	if legacy: legacy.present(cursor,codes,false)
	transcript(); queue_redraw()

func _exit_tree():
	if is_instance_valid(digest): digest.close()
	dim(false)
	if film: film.stop()
	if sound: sound.stop()

func slab(rect: Rect2,color: Color,radius: int):
	var plate=StyleBoxFlat.new()
	plate.bg_color=color; plate.set_corner_radius_all(radius)
	draw_style_box(plate,rect)

func text_at(at: Vector2,words: String,px: int,tint: Color,face: Font=Ink.BODY):
	draw_string(face,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

# Each pilot lamp is one current consent, not a tally of saved pages.
func group_indicator():
	if not finish.visible or party_size<2 or chain.visible: return
	var tone=MINT if agreed else Ink.INK
	text_at(Vector2(838,628),"同意收机  %d/%d"%[lamps,party_size],18,tone)
	for i in party_size:
		var lens=Vector2(844+i*19,647)
		draw_circle(lens,6,Color("10191c"),true,-1,true)
		if i<lamps:
			draw_circle(lens,9,Color(MINT,.14),true,-1,true)
			draw_circle(lens,4,MINT,true,-1,true)
		else:
			draw_circle(lens,3.6,Color("8d9796"),false,1.4,true)

func draw_route():
	var board=route_card
	if segment<0:
		# The first segment has not finished airing. Test bars and an archive
		# clock are local only; they never start a reading session.
		var bars=["d0cebb","c5b25a","639e9b","64865b","985b71","954b41","495677"]
		for i in bars.size():
			board.draw_rect(Rect2(i*110,0,110,290),Color(bars[i]))
			board.draw_rect(Rect2(i*110,290,110,32),Color(bars[6-i]) if i%2==0 else Color("101515"))
		for y in range(0,322,4):
			board.draw_line(Vector2(0,y),Vector2(770,y),Color("07090925"),1.)
		board.draw_string(Ink.BODY,Vector2(0,381),"槐荫片区    /    国家应急广播",HORIZONTAL_ALIGNMENT_CENTER,770,25,Ink.INK)
		board.draw_string(Ink.BODY,Vector2(0,437),"首段回放      00:%02d"%countdown,HORIZONTAL_ALIGNMENT_CENTER,770,27,AMBER)
		return
	board.draw_rect(Rect2(Vector2.ZERO,board.size),Color("0c1516"))
	board.draw_string(Ink.BODY,Vector2(0,64),"槐荫片区     /     "+str(codes.notice),HORIZONTAL_ALIGNMENT_CENTER,770,24,MINT)
	board.draw_string(Ink.INDEX,Vector2(0,165),"00:30",HORIZONTAL_ALIGNMENT_CENTER,770,88,AMBER)
	board.draw_string(Ink.BODY,Vector2(0,213),"预计次日撤离，是否启动以正式更新为准",HORIZONTAL_ALIGNMENT_CENTER,770,24,Ink.INK)
	board.draw_line(Vector2(109,290),Vector2(661,290),MINT,4)
	for i in 4:
		var x=109+i*184
		board.draw_circle(Vector2(x,290),12,MINT,true,-1,true)
		board.draw_circle(Vector2(x,290),7,AMBER if i==3 else Color("0c1516"),true,-1,true)
		board.draw_string(Ink.BODY,Vector2(x-85,348),["指定入口","核验区","站台","SAFE-07"][i],HORIZONTAL_ALIGNMENT_CENTER,170,27,Ink.INK)
	board.draw_string(Ink.BODY,Vector2(0,433),"正式更新    /    "+str(codes.frequency)+"    ·    保持联络",HORIZONTAL_ALIGNMENT_CENTER,770,22,MINT)

func _draw():
	if not title: return
	draw_texture_rect(METAL,Rect2(-17,-10,1246,744),false,Color(.65,.68,.61,.57))
	slab(SCREEN.grow(12),Color("15191a"),20)
	slab(SCREEN.grow(5),Color("404743"),12)
	slab(SCREEN.grow(3),Color("0b1011"),11)
	draw_line(Vector2(44,488),Vector2(754,488),Color("795446"),2)
	draw_line(Vector2(810,16),Vector2(810,710),Color("111819"),2)
	for i in 2:
		draw_circle(Vector2(812,16+i*694),4,Color("161919"))
		draw_line(Vector2(809,14+i*694),Vector2(815,18+i*694),Color("484f50"),1)
	text_at(Vector2(836,43),"国家应急广播",22,Ink.INK)
	text_at(Vector2(979,42),"已收%d段"%credited.size(),18,MINT)
	draw_texture_rect(LENS,Rect2(826,68,365,101),false)
	text_at(Vector2(842,124),"%02d"%(segment+1) if available else "--",40,AMBER,Ink.INDEX)
	for i in 24:
		var color=Color("34413d")
		if segment>=0 and i<roundi(fraction*24): color=MINT if fraction==1 else AMBER
		draw_rect(Rect2(842+14*i,141,10,5),color)
	for i in presets.size():
		var key=presets[i]
		var here=i==segment
		var hot=not key.disabled and (key.is_hovered() or key.has_focus())
		var color=AMBER if here else Ink.INK if hot else Color("ced6d3") if not key.disabled else Color("788481")
		var slot=key.get_rect()
		slab(slot,Color("111516"),8)
		slot.size.y-=5
		if key.button_pressed: slot.position.y+=4
		slab(slot,Color("534432") if here else Color("485350") if hot else Color("343c3c"),7)
		draw_line(slot.position+Vector2(7,1),slot.position+Vector2(101,1),color if here or hot else Color("525d59"),1.5)
		text_at(slot.position+Vector2(12,27),"%02d"%(i+1),21,color,Ink.INDEX)
		text_at(slot.position+Vector2(12,58),LEGENDS[i] if not key.disabled else "未播",20,color)
		var lamp=slot.position+Vector2(88,20)
		draw_circle(lamp,6,Color("17211d"),true,-1,true)
		if int(shots[i].id) in credited:
			draw_circle(lamp,9,Color(MINT,.1),true,-1,true)
			draw_circle(lamp,4,MINT,true,-1,true)
		elif here: draw_circle(lamp,4,AMBER,false,1.5,true)
	group_indicator()
	if not missed.visible and not finish.visible:
		text_at(Vector2(836,577),"已收齐" if credited.size()==shots.size() else "同步播出中" if not available else "本段已收录" if fraction==1 else "正在收录",19,MINT)
	for i in 4:
		slab(Rect2(836,674+8*i,342,4),Color("141b1b"),2)
	if segment>=0 and not reading_digest():
		var shot=shots[segment]
		var progress=clampf((cursor-shot.start)/(shot.end-shot.start),0.,1.)
		draw_line(Vector2(22,635),Vector2(776,635),Color("454b49"),3)
		if progress>0: draw_line(Vector2(22,635),Vector2(22+754*progress,635),AMBER,3)
		draw_circle(Vector2(22+754*progress,635),4,AMBER)

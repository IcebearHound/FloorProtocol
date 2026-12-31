extends Control
## Original, uncut recordings have their own transport. Seeking here never
## sends a reading pulse or advances the neighbourhood's broadcast.
const Key=preload("res://scripts/field_key.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const RAIL=Rect2(12,57,756,24)
var video: VideoStreamPlayer
var tv
var title=""
var buttons={}
var length=0.
var ended=false
var mark=-1.
var resume_playback=false
var skip_hold

func suspend():
	if is_instance_valid(skip_hold): skip_hold.reset()
	resume_playback=is_instance_valid(video) and video.is_playing() and not video.paused
	if resume_playback: video.paused=true

func resume():
	if resume_playback and is_instance_valid(video): video.paused=false
	resume_playback=false

func setup(owner_tv,player: VideoStreamPlayer,heading: String):
	tv=owner_tv; video=player; title=heading
	custom_minimum_size=Vector2(924,82); size_flags_horizontal=SIZE_SHRINK_CENTER
	name="BroadcastTransport"
	tv.c.panel_body.add_child(self)
	key(338,KEY_LEFT,"←","5 秒",skip.bind(-5.))
	key(446,KEY_SPACE,"Space","暂停",toggle)
	key(602,KEY_RIGHT,"→","5 秒",skip.bind(5.))
	if tv.from_tuner: key(711,KEY_R,"R","选段",back)
	key(813,KEY_ESCAPE,"Esc","返回",leave)
	video.finished.connect(done)
	skip_hold=preload("res://scripts/media_skip.gd").mount(video,tv.c.game,skip_film,toggle)
	video.ready.connect(skip_hold.hint,CONNECT_ONE_SHOT)
	mouse_default_cursor_shape=CURSOR_POINTING_HAND

func key(x: int,code: int,legend: String,verb: String,action: Callable):
	var button=Key.new(); add_child(button); button.position=Vector2(x,0)
	button.configure(legend,verb,action); buttons[code]=button

func key_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event is InputEventKey: return false
	if not ended and not tv.suspended and skip_hold.handle(event): return true
	if not event.pressed: return false
	if event.alt_pressed or event.is_command_or_control_pressed(): return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code==KEY_ESCAPE or not buttons.has(code): return false
	if not event.echo: buttons[code].pressed.emit()
	return true

func skip_film():
	if ended or tv.suspended: return
	video.stop()
	done()

func done():
	skip_hold.reset()
	ended=true
	buttons[KEY_SPACE].rename_verb("重播")
	queue_redraw()

func toggle():
	skip_hold.reset()
	if ended:
		ended=false; video.play(); video.paused=false
	else: video.paused=not video.paused
	buttons[KEY_SPACE].rename_verb("继续" if video.paused else "暂停")

func skip(seconds: float):
	seek((length if ended else video.stream_position)+seconds)

func seek(t: float):
	if length<=0: return
	skip_hold.reset()
	if ended or video.paused: toggle()
	video.stream_position=clampf(t,0,maxf(0,length-.1))

func back():
	tv.show_record_page(tv.record_page)

func leave():
	tv.c.close_panel()

func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and RAIL.has_point(event.position):
		seek((event.position.x-RAIL.position.x)/RAIL.size.x*length)
		accept_event()

func _process(_delta):
	if not is_visible_in_tree() or not is_instance_valid(video): return
	if length<=0: length=video.get_stream_length()
	var at=length if ended else video.stream_position
	if absf(at-mark)>.06:
		mark=at; queue_redraw()

func _draw():
	draw_string(Ink.BODY,Vector2(12,34),title,HORIZONTAL_ALIGNMENT_LEFT,320,20,Ink.INK)
	var at=maxf(mark,0)
	var x=RAIL.position.x+RAIL.size.x*clampf(at/maxf(length,.1),0,1)
	draw_line(Vector2(12,69),Vector2(RAIL.end.x,69),Color("46504f"),4)
	if x>12: draw_line(Vector2(12,69),Vector2(x,69),Ink.WARM,4)
	draw_circle(Vector2(x,69),5,Ink.WARM)
	draw_string(Ink.INDEX,Vector2(787,76),"%02d:%02d    /    %02d:%02d"%[int(at)/60,int(at)%60,int(length)/60,int(length)%60],HORIZONTAL_ALIGNMENT_RIGHT,126,20,Ink.INK)

extends Control
## A/B the supplied TV and wire recordings. The speaker's programme and
## the listener's host receipt never seek when the private sample does.
const Ink=preload("res://scripts/registry_skin.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const TOPICS=["撤离时间","进站核验","通信设备"]
const TINT=[Color("abd6f3"),Color("ffc181")]
const TRACKS=["main","night"]
const CUTS=[[27,33,34],[0,2,3]]
# 32 normalised RMS bins per selected cue from the two v19 mono recordings.
const LEVELS=[
	[[24,27,26,26,15,21,17,16,24,21,16,4,32,26,18,24,22,15,10,4,19,29,22,17,25,20,17,18,22,12,4,4],[3,3,32,19,23,14,23,19,13,15,10,3,3,19,17,21,11,19,12,25,10,19,12,22,12,15,12,3,3,3,3,3],[23,30,32,17,26,23,19,26,20,21,19,18,19,25,26,24,25,20,18,8,7,24,26,17,26,18,17,26,15,19,4,4]],
	[[3,17,32,22,12,24,17,17,15,16,12,11,17,18,10,3,3,14,23,10,8,8,19,12,8,23,12,4,3,3,3,3],[3,3,32,17,19,26,31,30,21,24,19,17,15,6,3,12,17,9,12,27,14,31,21,17,14,26,6,3,3,4,4,3],[3,29,32,30,19,19,17,23,26,28,20,16,3,3,15,16,30,18,23,11,17,29,11,17,17,18,16,11,3,3,3,3]]
]
var deck
var topic=0
var selected=-1
var elapsed=0.
var cue=[]
var ready_wire=false
var player=AudioStreamPlayer.new()
var tabs=[]
var tracks=[]
var quote=Label.new()
var streams=[]
var wire_time=""
var stored=false
var fraction=0.

func button_at(at: Vector2,extent: Vector2,activate: Callable,paint: Callable) -> Button:
	var b=Button.new()
	b.position=at; b.size=extent; b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.pressed.connect(activate); b.draw.connect(paint)
	b.mouse_entered.connect(b.queue_redraw); b.mouse_exited.connect(b.queue_redraw)
	b.focus_entered.connect(b.queue_redraw); b.focus_exited.connect(b.queue_redraw)
	add_child(b)
	return b

func build(console):
	deck=console; name="CompareNotices"
	position=Vector2(694,227); size=Vector2(634,510)
	wire_time=Film.wire_time(deck.radio.c.public.five_day.codes)
	player.bus="Voice"; add_child(player); player.finished.connect(stop)
	for key in TRACKS: streams.append(load(Film.Media.audio(key)))
	for i in 3:
		var tab=button_at(Vector2(i*214,0),Vector2(206,56),choose.bind(i),paint_tab.bind(i))
		tab.accessibility_name=TOPICS[i]; tabs.append(tab)
	for i in 2:
		tracks.append(button_at(Vector2(0,81+134*i),Vector2(634,119),play.bind(i),paint_track.bind(i)))
	add_child(quote); quote.position=Vector2(3,355); quote.size=Vector2(628,94)
	quote.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	Ink.type(quote,Ink.BODY,22,Ink.INK); quote.mouse_filter=MOUSE_FILTER_IGNORE
	update_access()
	visibility_changed.connect(func():
		if not is_visible_in_tree(): stop())

func update_access():
	tracks[1].disabled=not ready_wire
	tracks[1].mouse_default_cursor_shape=CURSOR_POINTING_HAND if ready_wire else CURSOR_ARROW
	for i in 2:
		var prefix="白天电视" if i==0 else "楼内有线"
		tracks[i].accessibility_name=prefix+" · "+(summary(i) if not tracks[i].disabled else "听完有线通知后可对照")
		tracks[i].queue_redraw()

func sync(f: Dictionary,received: bool):
	if ready_wire!=f.done.has("wire"):
		ready_wire=f.done.has("wire"); update_access()
	var progress=clampf(deck.checked/deck.duration,0.,1.)
	if stored!=received or fraction!=progress:
		stored=received; fraction=progress; queue_redraw()

func summary(i: int) -> String:
	if i==0: return ["00:30  预计接应","先核验，再进站","保持联络"][topic]
	return [wire_time+"  立即撤离","免检，直接登车","关闭其他通信设备"][topic]

func choose(index: int):
	if topic==index: return
	stop(); topic=index; quote.text=""; cue=[]
	for tab in tabs: tab.queue_redraw()
	update_access()

func play(i: int):
	if tracks[i].disabled: return
	var same=selected==i
	stop()
	if same: return
	cue=Film.Media.manifest().clips[TRACKS[i]].cues[CUTS[i][topic]]
	quote.text=cue[2]; selected=i
	player.stream=streams[i]; deck.dim_room(true); player.play(float(cue[0]))
	tracks[i].queue_redraw()

func stop():
	if selected<0: return
	player.stop(); deck.dim_room(false)
	tracks[selected].queue_redraw(); selected=-1; elapsed=0.

func handle(code: int,echo: bool) -> bool:
	if not is_visible_in_tree(): return false
	if code not in [KEY_LEFT,KEY_RIGHT,KEY_1,KEY_2]: return false
	if echo: return true
	if code in [KEY_LEFT,KEY_RIGHT]: choose(posmod(topic+(1 if code==KEY_RIGHT else -1),3))
	else: play(0 if code==KEY_1 else 1)
	return true

func level() -> float:
	if selected<0: return .06
	return LEVELS[selected][topic][mini(31,floori(elapsed*32.))]/32.

func _process(_dt: float):
	if selected<0: return
	player.stream_paused=deck.radio.c.paused or deck.radio.c.failure
	if player.stream_paused: return
	var t=player.get_playback_position()
	if t>=float(cue[1]): stop(); return
	elapsed=clampf(inverse_lerp(cue[0],cue[1],t),0.,1.)
	tracks[selected].queue_redraw()

func paint_tab(i: int):
	var b=tabs[i]
	var color=TINT[0] if topic==i else Ink.INK if b.is_hovered() or b.has_focus() else Ink.MUTED
	if topic==i: b.draw_rect(Rect2(Vector2.ZERO,b.size),Color(color,.085))
	b.draw_string(Ink.BODY,Vector2(0,36),TOPICS[i],HORIZONTAL_ALIGNMENT_CENTER,b.size.x,22,color)
	b.draw_line(Vector2(0,55),Vector2(b.size.x,55),color if topic==i else Ink.RULE,3 if topic==i else 1)
	if i!=1: b.draw_string(Ink.BODY,Vector2(12 if i==0 else 173,36),"←" if i==0 else "→",HORIZONTAL_ALIGNMENT_LEFT,-1,17,color)

func paint_track(i: int):
	var b=tracks[i]
	var tint=Ink.MUTED if b.disabled else TINT[i]
	var active=selected==i
	var hot=active or not b.disabled and (b.is_hovered() or b.has_focus())
	b.draw_rect(Rect2(Vector2.ZERO,b.size),Color(tint,.16 if hot else .067))
	b.draw_rect(Rect2(0,0,3,119),tint)
	b.draw_rect(Rect2(24,17,25,25),tint,false,1.)
	b.draw_string(Ink.INDEX,Vector2(24,37),str(1+i),HORIZONTAL_ALIGNMENT_CENTER,25,17,tint)
	b.draw_string(Ink.BODY,Vector2(62,37),"白天电视" if i==0 else "楼内有线",HORIZONTAL_ALIGNMENT_LEFT,-1,19,tint)
	if b.disabled:
		b.draw_string(Ink.BODY,Vector2(23,88),"听完有线通知后可对照",HORIZONTAL_ALIGNMENT_LEFT,-1,25,tint)
		return
	b.draw_string(Ink.BODY,Vector2(23,89),summary(i),HORIZONTAL_ALIGNMENT_LEFT,-1,30,Ink.INK)
	for j in 32:
		var h=3.+LEVELS[i][topic][j]
		b.draw_rect(Rect2(372+j*5,60-h*.5,3,h),tint if not active or j/32.<elapsed else Ink.RULE)
	var at=Vector2(580,60)
	b.draw_circle(at,28,tint,hot,-1. if hot else 1.6,true)
	var ink=Ink.BASE if hot else tint
	if active: b.draw_rect(Rect2(at-Vector2(8,8),Vector2(16,16)),ink)
	else: b.draw_colored_polygon([at+Vector2(-6,-11),at+Vector2(-6,11),at+Vector2(11,0)],ink)
	if active: b.draw_rect(Rect2(0,116,634*elapsed,3),tint)

func _draw():
	draw_rect(Rect2(3,483,420,3),Ink.RULE)
	draw_rect(Rect2(3,483,420*fraction,3),TINT[0])
	draw_string(Ink.BODY,Vector2(437,491),"白天通告已收录" if stored else "收录白天通告",HORIZONTAL_ALIGNMENT_RIGHT,196,19,TINT[0])

extends Control
## The public station stays locked throughout. This is leakage from the
## house switchboard, not an alternative way of earning a broadcast receipt.
const Registry=preload("res://scripts/registry_skin.gd")
const Sound=preload("res://scripts/campaign/night_recordings.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const MINT=Color("abd9ff")
const GOLD=Color("f4be7d")
const LOCK=.72
const TOLERANCE=3
const COUNT=3
const WATCH_RATE=9.0
const WAIT_RATE=6.0
const GLASS=preload("res://assets/fieldwork/tuning_glass.png")
const SCENES=preload("res://assets/fieldwork/exchange_night.png")
const FACT="switchboard_leak"

static func parts(f: Dictionary) -> int:
	return int(f.world.get("refuge_radio",{}).get("fragments",0))

static func peak(f: Dictionary,n: int) -> int:
	var parcel=str(f.codes.parcel)
	return [16,74,42][n]+int(parcel.substr(n,1))

static func script_lines(f: Dictionary) -> Array:
	var tail=str(f.codes.parcel).right(4)
	var line="送到一〇一。麻烦您再说一遍，跟刚才一模一样。"
	if f.branches.get("visitors","")=="open": line="门口那三位，劳驾再进一次门。这回别踩出声。"
	return ["总机　　尾号 "+tail+" 的包裹，收件人一直没挂电话。",
		"一〇一　"+line,
		"夏禾　　我把那头的线拔了。你听，电话还在你家地板底下响。"]

static func open_line(f: Dictionary) -> bool:
	return f.event=="D5-05" and not f.failed and f.done.has("wire") and not f.correction_published and f.branches.get("broadcast_choice","wait")=="wait" and not f.world.get("false_platform",{}).get("opened",false)

# The public channel is a choice, not a reward for solving a hidden
# conversation. Finish both comparisons first. Never vote from the stairs.
static func can_wait(f: Dictionary) -> bool:
	return open_line(f) and f.done.has_all(["radio","archive"]) and float(f.wire_finished_at)>=0

static func can_watch(f: Dictionary) -> bool:
	return can_wait(f) and parts(f)==COUNT

static func votes(players: Dictionary,sessions: Dictionary) -> int:
	var count=0
	for id in players:
		var live=sessions.get(id,{})
		if live.get("kind","")=="radio" and live.get("watch",false): count+=1
	return count

static func remaining(f: Dictionary) -> String:
	var t=ceili(maxf(0,-Film.correction_offset(f)))
	return "%02d:%02d"%[t/60,t%60]


# Called after the receiver has revalidated identity, location, power and
# heartbeat. Only the dial is supplied by the player, never elapsed time.
static func hear(model,session: Dictionary,dt: float) -> bool:
	var f=model.data.five_day; var n=parts(f)
	if not open_line(f) or n>=COUNT or session.kind!="radio": return false
	if session.get("part",-1)!=n or absi(int(session.get("dial",-100))-peak(f,n))>TOLERANCE:
		session["part"]=n; session["stable"]=0.0; return false
	session["stable"]=float(session.get("stable",0.0))+dt
	if session.stable<LOCK: return false
	f.world.refuge_radio["fragments"]=n+1
	if n+1==COUNT:
		model.fact(FACT,"07 回线 · 夹在电台里的电话","\n".join(script_lines(f)))
	return true

static func watch(f: Dictionary,players: Dictionary,sessions: Dictionary,dt: float):
	if players.is_empty() or not can_wait(f) or votes(players,sessions)!=players.size(): return
	# A short narrative time lapse. Neither field simulation nor listening
	# credit is advanced. Stop before the first syllable of the new programme;
	# Rules.tick alone publishes the actual correction on the next frame.
	var rate=WATCH_RATE if parts(f)==COUNT else WAIT_RATE
	var skip=minf(dt*(rate-1.0),maxf(0.0,-Film.correction_offset(f)))
	f.elapsed+=skip; f.event_seconds+=skip

var receiver
var dial=50
var dragging=false
var watching=false
var seen=0
var clock=0.0
var lock_time=0.0
var strength=0.0
var last_touched=-10.0
var watch_button: Button
var hiss: AudioStreamPlayer
var leak: AudioStreamPlayer
var replay: Button
var cursor=-1

func build(owner,parent: Control):
	receiver=owner
	var c=receiver.c
	name="SwitchboardLeak"; custom_minimum_size.y=257
	mouse_filter=Control.MOUSE_FILTER_STOP
	parent.add_child(self)
	watch_button=Button.new(); watch_button.name="WaitForSignal"
	watch_button.custom_minimum_size=Vector2(206,39)
	watch_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	watch_button.add_theme_font_size_override("font_size",18)
	for state in ["normal","hover","pressed","focus"]:
		var border=StyleBoxFlat.new(); border.bg_color=GOLD if state=="normal" else Registry.INK
		watch_button.add_theme_stylebox_override(state,border)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		watch_button.add_theme_color_override(state,Color("141719"))
	replay=watch_button.duplicate()
	replay.name="CheckTape"; replay.text="重听   T"
	replay.custom_minimum_size=Vector2(116,39); replay.size=Vector2(116,39)
	replay.position=Vector2(267,194)
	var normal=StyleBoxFlat.new(); normal.bg_color=Color("203637")
	replay.add_theme_stylebox_override("normal",normal)
	replay.add_theme_color_override("font_color",MINT)
	replay.pressed.connect(repeat_line)
	add_child(replay); replay.reset_size()
	watch_button.pressed.connect(toggle_watch)
	add_child(watch_button); watch_button.hide()
	hiss=AudioStreamPlayer.new(); hiss.bus="SFX"; add_child(hiss)
	leak=AudioStreamPlayer.new(); leak.bus="Voice"; add_child(leak)
	leak.finished.connect(next_line)
	visibility_changed.connect(silence)
	seen=parts(c.public.five_day)
	update_view()

func play_line(n: int):
	leak.stream=Sound.splice(Sound.bleed_parts(receiver.c.public.five_day,n))
	leak.play()

func repeat_line():
	if cursor!=-1:
		leak.stop(); cursor=-1
	else:
		cursor=0
		play_line(cursor)
	replay.text="重听   T" if cursor==-1 else "停止   T"

func next_line():
	if cursor<0: return
	cursor+=1
	if cursor==COUNT:
		cursor=-1; replay.text="重听   T"
	elif is_visible_in_tree():
		play_line(cursor)

func silence():
	if is_visible_in_tree():
		if not receiver.playback_held(): return
		if cursor!=-1: repeat_line()
	if is_instance_valid(hiss): hiss.stop()
	if is_instance_valid(leak): leak.stop()
	cursor=-1
	dragging=false; watching=false; lock_time=0; last_touched=-10.

func toggle_watch():
	if not can_wait(receiver.c.public.five_day) or not is_visible_in_tree(): return
	watching=not watching
	dragging=false; lock_time=0; last_touched=-10.
	hiss.stop()
	receiver.c.game.sound.effect("click",-20,.78 if watching else 1.)
	receiver.c.request("five_refuge_radio","pulse",position_message())
	update_view()

func position_message() -> String:
	if not is_visible_in_tree(): return "radio"
	if watching: return "radio:watch" if seen==COUNT else "radio:wait"
	return "radio:"+str(dial) if last_touched>=0 else "radio"

func move_dial(value: int):
	if seen>=COUNT: return
	if watching:
		var hold=dragging
		toggle_watch()
		dragging=hold
	dial=clampi(value,0,100)
	last_touched=clock
	queue_redraw()

func key_input(e: InputEvent) -> bool:
	if not is_visible_in_tree() or not e is InputEventKey or not e.pressed: return false
	var code=e.physical_keycode if e.physical_keycode else e.keycode
	if code==KEY_T and not e.echo and replay.visible:
		repeat_line(); return true
	if code in [KEY_LEFT,KEY_RIGHT] and seen<COUNT:
		move_dial(dial+(-2 if code==KEY_LEFT else 2)); return true
	if code in [KEY_ENTER,KEY_KP_ENTER] and not e.echo and watch_button.visible:
		toggle_watch(); return true
	return false

func _gui_input(e: InputEvent):
	if seen>=COUNT: return
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		move_dial(dial+(2 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -2))
		accept_event()
		return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		dragging=e.pressed and e.position.y>=34 and e.position.y<=155
		if not dragging: return
	elif not (e is InputEventMouseMotion and dragging): return
	move_dial(roundi((e.position.x-24)*100.0/(size.x-48)))
	accept_event()

static func static_loop() -> AudioStreamWAV:
	var sound=AudioStreamWAV.new(); sound.mix_rate=16000
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	var data=PackedByteArray(); data.resize(32000)
	var rng=RandomNumberGenerator.new(); rng.seed=701
	var last=0.0; var body=0.0
	for i in 16000:
		var sample=rng.randf_range(-1,1)
		body=.74*body+.26*sample; last=.96*last+.04*sample
		data.encode_s16(2*i,roundi(15000*(body-last)+1300*sin(TAU*424*i/16000.0)))
	sound.data=data; sound.loop_mode=AudioStreamWAV.LOOP_FORWARD; sound.loop_end=16000
	return sound

func _process(delta: float):
	if not is_visible_in_tree(): return
	if receiver.playback_held():
		silence()
		return
	clock+=delta
	if seen<COUNT:
		if last_touched>=0 and absi(dial-peak(receiver.c.public.five_day,seen))<=TOLERANCE: lock_time=minf(LOCK,lock_time+delta)
		else: lock_time=0
		if clock-last_touched<1.25 and not leak.playing:
			if not hiss.stream: hiss.stream=static_loop()
			if not hiss.playing: hiss.play()
			hiss.volume_db=-19.0-12.0*strength-42*smoothstep(.77,1.25,clock-last_touched)
			hiss.pitch_scale=.85+dial*.003
		elif hiss.playing: hiss.stop()
	queue_redraw()

func update_view():
	var c=receiver.c; var f=c.public.five_day
	visible=open_line(f) and receiver.powered(c.public)
	if not visible: return
	if not can_wait(f) or not c.game.pointer.focused:
		watching=false
	var n=parts(f)
	if n!=seen:
		seen=n; lock_time=0; hiss.stop()
		if n>0 and n<=COUNT and is_visible_in_tree():
			# Newly tuned speech only: opening an old receipt must not
			# restart the programme. A new lock interrupts the prior line.
			play_line(n-1)
		c.game.sound.effect("click",-16,.81+n*.13)
		if n==COUNT: c.game.sound.spatial("locker_tap",c.targets.five_hatch.global_position,-13)
	var distance=absi(peak(f,n)-dial) if n<COUNT else 0
	strength=1.0-smoothstep(TOLERANCE,23,distance)
	mouse_default_cursor_shape=Control.CURSOR_HSIZE if n<COUNT else Control.CURSOR_ARROW
	watch_button.visible=can_wait(f)
	replay.visible=n==COUNT and not watching
	if not replay.visible and cursor!=-1: repeat_line()
	if c.paused or not c.game.pointer.focused:
		if cursor!=-1: repeat_line()
		elif leak.playing: leak.stop()
	if watch_button.visible:
		watch_button.position=Vector2(size.x-236,194)
		var title="停止加速" if watching else "加速等待"
		if c.game.players.size()>1 and not watching:
			title="一起等待  %d/%d"%[receiver.votes(),c.game.players.size()]
		watch_button.text=title+"    ↵"
		watch_button.accessibility_name=title

func line(text: String,x: float,y: float,px: int,tint: Color,face: Font=Registry.BODY):
	draw_string(face,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _draw():
	var f=receiver.c.public.five_day
	var complete=seen>=COUNT
	var right=size.x-24; var span=right-24; var goal=peak(f,seen) if not complete else dial
	draw_texture_rect(GLASS,Rect2(Vector2.ZERO,size),false)
	line("杂音里的电话   /   07 回线",33,41,18,GOLD)
	for i in COUNT:
		var at=Vector2(right-117+i*19,34)
		if i<seen: draw_circle(at,8,Color(MINT,.2),true,-1,true)
		draw_circle(at,4,MINT if i<seen else Color("7689b5"),i<seen,-1. if i<seen else 1.6,true)
	line("%d / 3"%seen,right-52,41,18,MINT,Registry.INDEX)
	var active=complete or last_touched>=0 and absi(dial-goal)<=TOLERANCE
	var points=PackedVector2Array()
	for i in 321:
		var u=i/3.2
		var x=24+span*i/320
		var noise=sin(1.97*i+.74*clock)*sin(3.7*i-clock)*sin(.38*i+clock)
		var height=4.5+25*exp(-pow(absf(u-goal)*.135,2))
		if complete or watching: height=2+10*sin(.05*i+clock)*sin(.05*i+clock)
		points.append(Vector2(x,85+(noise+.34*sin(i*1.38))*height))
	for i in 101:
		var x=24+span*i/100
		var major=i%10==0
		if major:
			draw_line(Vector2(x,53),Vector2(x,113),Color("374c46"))
			line(str(i),x-5 if i<100 else x-14,144,15,Registry.MUTED,Registry.INDEX)
		draw_line(Vector2(x,116),Vector2(x,128 if major else 121),Color("798981"))
	draw_polyline(points,MINT if active else Color("80aba1"),1.6,true)
	var needle=24+span*dial/100
	if not watching and not complete:
		draw_rect(Rect2(needle-6,52,12,78),Color(GOLD,.09+.12*strength))
		draw_line(Vector2(needle,52),Vector2(needle,130),GOLD,2)
		draw_rect(Rect2(needle-5,50,10,5),GOLD)
	if not complete and active: draw_rect(Rect2(24,151,span*lock_time/LOCK,2),GOLD)
	var words=script_lines(f)[seen-1] if seen else "电流声里，像是有人拿起了听筒。"
	if cursor>=0: words=script_lines(f)[cursor]
	if watching and not complete: words="旋钮不动了。电流声慢慢退下去。"
	line(words,32,181,19,Registry.INK)
	var hint="拖动旋钮、点波峰或按 ← → 调台。"
	if watching:
		hint="报时加快中，离开即停止。"
		if not complete: hint="加速等待可能会错过杂音里的说话声。"
		if receiver.votes()<receiver.c.game.players.size():
			hint="等同伴也在收音机前选择「加速等待」。"
	elif complete:
		if receiver.ringing(receiver.c.public): hint="夏禾：“五号带在转。接得上吗？”"
		elif receiver.Tape.rescued(f): hint="下层接通。她在制动杆旁。"
		else: hint="先听完待命记录，再接电话。"
	elif active: hint="接通中，别动旋钮……"
	elif seen>0: hint="信号偏了。移到新的波峰。"
	line(hint,32,221,17,Registry.MUTED)

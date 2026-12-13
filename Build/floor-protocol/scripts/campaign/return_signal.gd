extends Control
## The broken line answers a player's actual taps. The archive only plays
## the stored offsets; it never calls out into the house or awards a clue.
const Ink=preload("res://scripts/registry_skin.gd")
const KNOCK=preload("res://assets/five-day/authored/laundry-knuckle.wav")
const KEY="five_dead_line"
const GAP=780
const MIN_GAP=130
const LIMIT=5
const EXTRA=650
const MINT=Color("9ee5d3")
const RUST=Color("ffc095")
const MUTED=Color("b5bec4")
var c
var pad: Button
var archive=false
var hits=[]
var active=false
var elapsed=0.
var heard=0
var sent=0
var extra=false
var ping: AudioStreamPlayer
var rap
static var tick: AudioStreamWAV

static func valid_offsets(values) -> bool:
	if not values is Array or values.is_empty() or values.size()>LIMIT: return false
	var prev=0
	for i in values.size():
		var n=values[i]
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n<0 or n>GAP*LIMIT or n!=int(n): return false
		if i==0 and n!=0 or i>0 and (n-prev<MIN_GAP or n-prev>=GAP): return false
		prev=n
	return true

static func available(chapter,id: int=0) -> bool:
	var f=chapter.public.get("five_day",{})
	return f.get("event","")=="D1-01" and not f.done.has("repair_sms") and chapter.phone_power.wifi_connected(id) and not chapter.phone_power.wifi_repaired() and not chapter.phone_power.docked(id) and is_instance_valid(chapter.targets.get("home_door"))

static func save_trace(world,id: int,encoded: String):
	var chapter=world.c
	if encoded.length()>22 or not available(chapter,id) or chapter.model.has_fact(KEY): return
	var fields=encoded.split(",")
	if fields.size()>LIMIT: return
	var offsets=[]
	for field in fields:
		if not field.is_valid_int(): return
		offsets.append(int(field))
	if not valid_offsets(offsets): return
	var count=offsets.size()
	var first="我点了一下，前门跟着响了一声。" if count==1 else "我点了 %d 下。前门也响了 %d 下，间隔分毫不差。"%[count,count]
	chapter.model.fact(KEY,"断线时的回声",first+"\n\n我把手移开了。手机自己又发了一声。")
	chapter.model.data.evidence[KEY].offsets=offsets
	world.commit()

static func tone() -> AudioStreamWAV:
	if tick: return tick
	tick=AudioStreamWAV.new(); tick.mix_rate=24000; tick.format=AudioStreamWAV.FORMAT_16_BITS
	var bytes=PackedByteArray(); bytes.resize(2*4800)
	for i in 4800:
		var t=i/24000.
		var envelope=minf(1.,t*650.)*exp(-t*33.)
		var note=sin(TAU*(909.-t*1400.)*t)+.42*sin(TAU*1365.*t)
		bytes.encode_s16(i*2,roundi(16400.*envelope*note))
	tick.data=bytes
	return tick

func setup(chapter,record: Dictionary={}):
	c=chapter
	archive=not record.is_empty()
	name="EchoTrace" if archive else "TestLine"
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true
	custom_minimum_size.y=82
	ping=AudioStreamPlayer.new(); ping.stream=tone(); ping.max_polyphony=3
	ping.bus="SFX"; ping.volume_db=-9.; add_child(ping)
	if archive:
		hits=record.offsets
		sent=hits.size(); heard=sent; extra=true
		rap=AudioStreamPlayer.new(); rap.volume_db=-7.
	else:
		pad=Button.new(); pad.name="Pulse"; pad.flat=true
		pad.accessibility_name="轻点试线，可连续点按"
		pad.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		add_child(pad); pad.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		for state in ["hover","focus","normal","pressed","disabled"]:
			pad.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		pad.pressed.connect(probe)
		for event in [pad.mouse_entered,pad.mouse_exited,pad.focus_entered,pad.focus_exited]:
			event.connect(queue_redraw)
		rap=AudioStreamPlayer3D.new(); rap.unit_size=9.; rap.max_distance=48.
		rap.volume_db=-3.
	rap.stream=KNOCK; rap.max_polyphony=5; rap.bus="SFX"; add_child(rap)
	set_process(false)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): stop())

func begin():
	elapsed=0.; sent=0; heard=0; extra=false
	active=true; set_process(true); queue_redraw()

func probe():
	if not is_visible_in_tree() or c.paused or c.failure or not c.game.pointer.focused or not available(c): return
	if not active:
		hits=[]; begin()
		rap.global_position=c.targets.home_door.global_position
	var ms=roundi(elapsed)
	if hits.size()>=LIMIT or not hits.is_empty() and (ms-hits.back()<MIN_GAP or ms-hits.back()>=GAP): return
	hits.append(ms); sent+=1; ping.pitch_scale=1.; ping.play()
	queue_redraw()

func stop():
	ping.stop(); rap.stop()
	active=false; set_process(false)
	if archive:
		sent=hits.size(); heard=sent; extra=true
	else:
		hits=[]; sent=0; heard=0; extra=false
	queue_redraw()

func _process(delta):
	if not is_visible_in_tree() or c.paused or c.failure or not c.game.pointer.focused or (not archive and not available(c)):
		stop(); return
	elapsed+=delta*1000.
	if archive and sent<hits.size() and elapsed>=hits[sent]:
		sent+=1; ping.pitch_scale=1.; ping.play()
	var delay=hits.back()+GAP
	if heard<hits.size() and elapsed>=delay+hits[heard]:
		heard+=1; rap.play()
	elif heard==hits.size() and not extra and elapsed>=delay+hits.back()+EXTRA:
		extra=true; ping.pitch_scale=.72; ping.play()
		if not archive and not c.public.evidence.has(KEY):
			c.request("five_phone_intro","echo:"+",".join(hits),"phone")
	elif extra and elapsed>=delay+hits.back()+EXTRA+540:
		active=false; set_process(false)
	queue_redraw()

func caption(words: String,pos: Vector2,px: int,color: Color):
	draw_string(Ink.BODY,pos,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
	var rect=Rect2(Vector2.ZERO,size)
	var focus=pad and (pad.has_focus() or pad.is_hovered())
	var style=StyleBoxFlat.new()
	style.bg_color=Color("202e33") if focus else Color("121d21")
	style.set_corner_radius_all(12)
	style.border_color=MINT if focus else Color("435153")
	style.set_border_width_all(1)
	draw_style_box(style,rect)
	var expanded=archive and size.y>=210
	var left=28. if expanded else 16.
	var h=minf(2.25,size.y/120.) if expanded else .94
	var x0=left+52+(14 if expanded else 0)
	var width=size.x-left-x0-34
	var span=GAP*(LIMIT-1)+EXTRA if not archive else hits.back()+EXTRA+180
	if expanded:
		# Comparison view: align the first fronts of the transmitted and
		# returned patterns. The lead-in before the reply stays in the audio.
		var x_end=x0+width
		var mid=size.y*.5
		var r=minf(112.,mid-51.)
		for ms in range(0,int(span),100):
			var x=x0+7+width*ms/float(span)
			var major=ms%500==0
			draw_line(Vector2(x,mid-r),Vector2(x,mid+r),Color(MINT,.17 if major else .055))
			if major and x+36<x_end:
				draw_string(Ink.INDEX,Vector2(x-8,mid+r+22),"%.1f s"%(ms*.001),HORIZONTAL_ALIGNMENT_LEFT,-1,15,MUTED)
		var gap=(hits.back()+GAP)*.001
		caption("线路采样    /    住宅宽带",Vector2(left,32),16,MINT)
		draw_string(Ink.BODY,Vector2(size.x-212,32),"回声延迟  %.2f s"%gap,HORIZONTAL_ALIGNMENT_RIGHT,182,16,RUST)
		if active:
			var reply=elapsed>=hits.back()+GAP
			var offset=elapsed-(hits.back()+GAP if reply else 0)
			var x=x0+7+width*clampf(offset/float(span),0.,1.)
			if offset<span:
				draw_line(Vector2(x,mid-r),Vector2(x,mid+r),RUST if reply else MINT,1.6,true)
	for row in 2:
		var y=size.y*.5+(row-.5)*36*h
		var tint=MINT if row==0 else RUST
		caption("本机" if row==0 else "门外" if heard else "回传",Vector2(left,y+6),18 if expanded else 15,tint if row==0 or heard else MUTED)
		draw_line(Vector2(x0,y),Vector2(x0+width,y),Color(tint,.22),1)
		var n=sent if row==0 else heard
		for i in n+(1 if row==0 and extra else 0):
			var ghost=i==hits.size()
			var at=hits.back()+EXTRA if ghost else hits[i]
			var x=x0+7+width*at/float(span)
			var age=elapsed-at-(hits.back()+GAP if row==1 or ghost else 0)
			var ink=Color("ff7968") if ghost else tint
			if active and age>=0 and age<300:
				draw_circle(Vector2(x,y),3+age*.05,Color(ink,.7-age*.0023),false,1.5,true)
			draw_polyline(PackedVector2Array([Vector2(x-5,y),Vector2(x-2,y+5*h),Vector2(x,y-13*h),Vector2(x+2,y+9*h),Vector2(x+5,y)]),ink,2,true)
		if n>0:
			draw_string(Ink.INDEX,Vector2(size.x-left-25,y+7),"%02d"%(n+(1 if row==0 and extra else 0)),HORIZONTAL_ALIGNMENT_RIGHT,25,20,tint)
	if hits.is_empty():
		var x=size.x*.51
		draw_rect(Rect2(x-70,6,146,size.y-12),style.bg_color)
		draw_arc(Vector2(x-43,size.y*.5),12,0,TAU,32,MINT,1.6,true)
		draw_circle(Vector2(x-43,size.y*.5),5,MINT)
		caption("轻点试线",Vector2(x-18,size.y*.5+6),18,MINT)
	elif active and not archive and elapsed<hits.back()+GAP:
		draw_line(Vector2(x0,size.y-7),Vector2(x0+width*(1.-(elapsed-hits.back())/GAP),size.y-7),MINT,2,true)

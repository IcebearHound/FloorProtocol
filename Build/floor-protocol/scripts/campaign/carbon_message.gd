extends Button
## When a reader really heard this number before the SMS was sent, pin the
## earlier audio onto the matching bubble. Playing it cannot advance a task.
const Ink=preload("res://scripts/registry_skin.gd")
const Recording=preload("res://scripts/campaign/night_recordings.gd")
const STAMP=preload("res://assets/switchboard/extension07.png")
const KEY="exchange_carbon"
const WARM=Color("ffbe8c")
const COOL=Color("a5dfd0")
var audio=AudioStreamPlayer.new()
var wave=PackedFloat32Array()
var time=""
var tail=""
var inset=StyleBoxFlat.new()

static func matches(data: Dictionary,message: Dictionary) -> bool:
	var f=data.get("five_day",{})
	var advance=str(data.get("evidence",{}).get(KEY,{}).get("advance",""))
	return f.get("event","")=="D1-02" and advance.length()==4 and str(f.codes.parcel).ends_with(advance) and message.get("time","")=="11:01" and message.get("from","")=="张阿姨 · 通讯录" and str(message.get("text","")).ends_with(advance)

func attach(parent,data: Dictionary):
	name="EarlierNumber"
	var fact=data.evidence[KEY]
	var minute=int(fact.minute)
	time="%02d:%02d"%[minute/60,minute%60]
	tail=str(fact.advance)
	accessibility_name="回放总机 "+time+" 的报号。尾号 "+tail
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	custom_minimum_size=Vector2(269,63)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for style in ["normal","hover","focus","pressed","disabled"]:
		add_theme_stylebox_override(style,StyleBoxEmpty.new())
	inset.set_corner_radius_all(12)
	inset.set_border_width_all(1)
	add_child(audio); audio.bus="Voice"; audio.volume_db=-3.
	audio.stream=Recording.replay(data.five_day,KEY)
	wave=Recording.envelope(audio.stream,26)
	audio.finished.connect(stop)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): stop())
	pressed.connect(toggle)
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		event.connect(queue_redraw)
	set_process(false)
	parent.add_child(self)

func toggle():
	if audio.playing: stop(); return
	audio.play(); set_process(true); queue_redraw()

func stop():
	audio.stop(); set_process(false); queue_redraw()

func _process(_delta): queue_redraw()

func _draw():
	var on=is_hovered() or has_focus() or audio.playing
	var tint=COOL if audio.playing else WARM
	inset.bg_color=Color("181d21")
	inset.border_color=Color(tint,.62 if on else .23)
	draw_style_box(inset,Rect2(Vector2.ZERO,size))
	draw_texture_rect(STAMP,Rect2(11,13,37,37),false,Color("e7ccb0"))
	draw_circle(Vector2(42,46),10.,Color("142021"))
	if audio.playing:
		for x in [38,44]: draw_rect(Rect2(x,41,3,10),tint)
	else: draw_colored_polygon([Vector2(39,41),Vector2(47,46),Vector2(39,51)],tint)
	draw_string(Ink.BODY,Vector2(60,24),"总机",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Ink.INK)
	draw_string(Ink.INDEX,Vector2(98,24),time,HORIZONTAL_ALIGNMENT_LEFT,-1,16,tint)
	var pos=audio.get_playback_position()/audio.stream.get_length() if audio.playing else 0.
	for i in wave.size():
		var x=60+(size.x-175.)*i/wave.size()
		var h=1.+wave[i]*10.
		draw_line(Vector2(x,43.-h),Vector2(x,43.+h),tint if float(i)/wave.size()<pos else Color("9a9892"),2.,true)
	for i in 4:
		var x=size.x-103.+i*23.
		draw_rect(Rect2(x,13,20,37),Color("323532"))
		draw_line(Vector2(x+2,50),Vector2(x+18,50),Color(tint,.77),1.)
		draw_string(Ink.INDEX,Vector2(x,41),tail[i],HORIZONTAL_ALIGNMENT_CENTER,20,23,Ink.INK)

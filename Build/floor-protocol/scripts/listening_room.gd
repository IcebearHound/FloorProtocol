extends Control
## The insert and the transport share one player. Never change a cached
## Ogg's loop flag: those streams also belong to the live game mixer.
const Type=preload("res://scripts/registry_skin.gd")
const Deck=preload("res://scripts/listening_deck.gd")
const Wall=preload("res://scripts/through_wall.gd")
const PAPER=preload("res://assets/fieldwork/waybill.png")
const SONGS={
	"register":["值夜簿","值班室"], "plaster":["墙皮下","住宅"],
	"hollow":["空腔","入夜"], "tendon":["抽筋","追逐"],
	"triage":["分诊","医院"], "downline":["下行线","地铁"]
}
const INK=Color("2a2721")
const FAINT=Color("675641")
const RED=Color("a52c1c")
const CREAM=Color("f7edd4")
const AMBER=Color("ffb461")
const ROW=Rect2(713,191,396,56)
const BAR=Rect2(727,554,368,36)
const DIAL=Rect2(468,493,114,114)
const BACK=Rect2(965,-68,173,49)
var hud
var player=AudioStreamPlayer.new()
var tracks: Array[AudioStreamOggVorbis]=[]
var suspended: Array[AudioStreamPlayer]=[]
var seconds=0.
var track=0
var repeat_one=false
var choices: Array[Button]=[]
var keys: Array[Button]=[]
var back: Button
var seek: HSlider
var volume: HSlider
var needles=[0.,0.]
var rotation_time=0.
var music_bus=-1
var shutting=false
var keyboard_focus=false

func open(owner_hud):
	hud=owner_hud
	name="ListeningRoom"
	size=Vector2(1138,640)
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shade=ColorRect.new()
	shade.material=ShaderMaterial.new()
	shade.material.shader=preload("res://shaders/listening_blur.gdshader")
	shade.show_behind_parent=true
	shade.position=-size*3; shade.size=size*7
	add_child(shade)
	fit()
	get_viewport().size_changed.connect(fit)
	var sound=hud.game.sound
	for key in Wall.THEMES:
		var recording: AudioStreamOggVorbis=sound.music_streams[key].duplicate()
		recording.loop=false
		tracks.append(recording)
	for voice in [sound.music_a,sound.music_b]:
		if voice.playing and not voice.stream_paused:
			suspended.append(voice)
			voice.stream_paused=true
	music_bus=AudioServer.get_bus_index("Music")
	player.bus="Music"; player.name="ReelOutput"
	add_child(player)
	player.finished.connect(finished)
	hud.game.menu_stage.horror_audio.set_active(false)
	for i in tracks.size():
		var info=SONGS[Wall.THEMES[i]]
		choices.append(hit("Track"+str(i),info[0]+" · "+info[1],row_rect(i),select_track.bind(i)))
	var commands=[step.bind(-1),toggle,step.bind(1),cycle]
	var names=["Previous","Play","Next","Repeat"]
	var captions=["上一首","暂停","下一首","单曲循环"]
	for i in 4:
		keys.append(hit(names[i],captions[i],Rect2(64+96*i,540,92,74),commands[i]))
	back=hit("Back","返回值班室",BACK,hud.close_modal)
	seek=slider("Position","播放进度",BAR,0.)
	volume=slider("Volume","试听音量",DIAL,.76)
	seek.value_changed.connect(scrub)
	volume.value_changed.connect(loudness)
	loudness(volume.value)
	select_track(0)
	create_tween().tween_property(self,"modulate:a",1.,.22).from(0.)

func fit():
	var span=get_viewport_rect().size
	var zoom=minf(span.x/1320.,span.y/855.)
	scale=Vector2.ONE*zoom/hud.canvas.scale
	position=(Vector2(1440,900)-size*scale)*.5

func hit(id: String,label: String,area: Rect2,act: Callable) -> Button:
	var b=Button.new()
	b.name=id; b.accessibility_name=label
	b.position=area.position; b.size=area.size
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.set_meta("ui_audio_bound",true)
	b.self_modulate=Color.TRANSPARENT
	b.pressed.connect(act)
	add_child(b)
	return b

func slider(id: String,label: String,area: Rect2,value: float) -> HSlider:
	var s=HSlider.new()
	s.name=id; s.accessibility_name=label
	s.step=.01 if id=="Volume" else .001
	s.max_value=1.; s.value=value
	s.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	s.self_modulate=Color.TRANSPARENT
	s.set_meta("ui_audio_bound",true)
	s.position=area.position; s.size=area.size
	for icon in ["grabber","grabber_highlight","grabber_disabled"]: s.add_theme_icon_override(icon,PlaceholderTexture2D.new())
	add_child(s)
	return s

func close():
	if shutting: return
	shutting=true
	set_process(false)
	player.stop(); player.stream=null
	for voice in suspended:
		if is_instance_valid(voice) and voice.stream_paused:
			voice.volume_db=-62.
			voice.stream_paused=false
	suspended.clear()
	hide()

func shortcut(event: InputEvent) -> bool:
	if event is InputEventMouse: keyboard_focus=false
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if event.keycode in [KEY_TAB,KEY_UP,KEY_DOWN]: keyboard_focus=true
	if event.keycode==KEY_SPACE:
		toggle()
	elif event.keycode in [KEY_LEFT,KEY_RIGHT]:
		if keyboard_focus and get_viewport().gui_get_focus_owner() in [seek,volume]: return false
		step(-1 if event.keycode==KEY_LEFT else 1)
	else: return false
	return true

func select_track(i: int):
	track=posmod(i,tracks.size())
	player.stop()
	player.stream=tracks[track]
	player.stream_paused=false
	player.play()
	seconds=0.
	seek.set_value_no_signal(0.)
	keys[1].accessibility_name="暂停"

func step(direction: int):
	select_track(track+direction)

func finished():
	if not shutting: step(0 if repeat_one else 1)

func cycle():
	repeat_one=not repeat_one
	keys[3].accessibility_name="列表循环" if repeat_one else "单曲循环"

func toggle():
	if player.stream_paused:
		player.stream_paused=false
		player.seek(seconds)
	else:
		player.stream_paused=true
	keys[1].accessibility_name="播放" if player.stream_paused else "暂停"

func loudness(value: float):
	player.volume_db=-12.+linear_to_db(maxf(value,.0001))

func scrub(value: float):
	seconds=value*(tracks[track].get_length()-.045)
	if not player.stream_paused: player.seek(seconds)

func _process(delta: float):
	if hud.game.phase!="menu":
		hud.close_modal(false)
		return
	if not player.stream_paused:
		seconds=player.get_playback_position()
		seek.set_value_no_signal(seconds/tracks[track].get_length())
		rotation_time+=delta
	for channel in 2:
		var peak=AudioServer.get_bus_peak_volume_right_db(music_bus,0) if channel else AudioServer.get_bus_peak_volume_left_db(music_bus,0)
		var level=clampf((peak+55.)/40.,0.,1.) if not player.stream_paused else 0.
		needles[channel]=lerpf(needles[channel],level,1.-exp(-delta*(18. if level>needles[channel] else 6.)))
	queue_redraw()

func row_rect(i: int) -> Rect2:
	return Rect2(ROW.position+Vector2.DOWN*ROW.size.y*i,ROW.size)

func clock(t: float) -> String:
	return "%02d:%02d"%[floori(t/60.),floori(t)%60]

func label(x: float,y: float,words: String,px: int,ink: Color,font: Font=Type.BODY,center: bool=false):
	if center: x-=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string(font,Vector2(roundf(x),roundf(y)),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func lit(button: Control) -> bool:
	return button.has_focus() if keyboard_focus else get_viewport().gui_get_hovered_control()==button

func _draw():
	if tracks.is_empty(): return
	for box in [Rect2(0,0,640,640),Rect2(683,6,455,627)]:
		for i in 12:
			draw_rect(Rect2(box.position+Vector2(1,12),box.size).grow(i*2.),Color(0,0,0,.082))
	draw_texture_rect(Deck.FACE,Rect2(0,0,640,640),false)
	for side in 2:
		spool(side)
		meter(side)
	label(320,32,"HY — 07",17,CREAM,Type.INDEX,true)
	label(320,349,"槐 荫 声 像",23,CREAM,Type.DISPLAY,true)
	draw_circle(Vector2(484,455),4.,Color("925133") if player.stream_paused else Color("ff5a22"),true,-1,true)
	label(534,465,clock(seconds),26,AMBER,Type.INDEX,true)
	transport()
	insert()
	var ink=AMBER if lit(back) else CREAM
	draw_line(Vector2(986,-43),Vector2(1007,-43),ink,2.,true)
	draw_polyline(PackedVector2Array([Vector2(994,-51),Vector2(986,-43),Vector2(994,-35)]),ink,2.,true)
	label(1018,-36,"返回值班室",20,ink)
	label(0,690,"空格   播放 / 暂停       ←  →   切换曲目       Esc   返回",17,CREAM)

func spool(side: int):
	var axis=Deck.AXLES[side]
	var duration=tracks[track].get_length()
	var fraction=clampf(seconds/duration,0.,1.)
	if side==0: fraction=1.-fraction
	var radius=sqrt(51.*51.+fraction*12000.)
	draw_circle(axis,radius,Color("40281e"),true,-1,true)
	for i in range(52,int(radius),3):
		draw_circle(axis,i,Color("170f0d80"),false,1.,true)
	draw_line(axis+Vector2(-radius if side==0 else radius,0),Vector2(80 if side==0 else 560,365),Color("2a1910"),3.,true)
	# Constant tape speed: the smaller pack turns faster. Seeking winds
	# both reels to the corresponding frame even when playback is paused.
	var travel=radius-51. if side==1 else sqrt(51.*51.+12000.)-radius
	draw_set_transform(axis,side*.8-travel*duration*.016)
	draw_texture_rect(Deck.REEL,Rect2(-135,-135,270,270),false)
	draw_set_transform(Vector2.ZERO)

func meter(side: int):
	var middle=154.+197.*side
	var pivot=Vector2(middle,508.)
	var angle=lerpf(-.95,.95,needles[side])
	label(middle,483,"VU",17,INK,Type.INDEX,true)
	label(middle,502,"R" if side else "L",12,FAINT,Type.INDEX,true)
	var tip=pivot+Vector2(sin(angle),-cos(angle))*66.
	draw_line(pivot+Vector2.RIGHT*2.,tip+Vector2.RIGHT*2.,Color("58372052"),2.,true)
	draw_line(pivot,tip,Color("5d180f"),2.1,true)

func transport():
	for i in 4:
		var b=keys[i]
		var active=lit(b)
		var tint=RED if active or (i==3 and repeat_one) else INK
		var center=Vector2(110.+96.*i,572.+(2. if b.button_pressed else 0.))
		if active: draw_rect(Rect2(66+96*i,546,88,54),Color("fff3d65c"))
		draw_set_transform(center)
		if i==0 or i==2:
			var sign_x=-1. if i==0 else 1.
			draw_rect(Rect2(13.*sign_x-2.,-11,4,22),tint)
			draw_colored_polygon(PackedVector2Array([Vector2(10.*sign_x,0),Vector2(-9.*sign_x,-11),Vector2(-9.*sign_x,11)]),tint)
		elif i==1:
			if player.stream_paused:
				draw_colored_polygon(PackedVector2Array([Vector2(12,0),Vector2(-8,-13),Vector2(-8,13)]),tint)
			else:
				for x in [-8,3]: draw_rect(Rect2(x,-11,5,22),tint)
		else:
			for s in [1.,-1.]:
				draw_arc(Vector2(-7*s,0),10.,PI*.5 if s>0 else -PI*.5,PI*1.5 if s>0 else PI*.5,20,tint,2.6,true)
				draw_line(Vector2(-7,-10)*s,Vector2(11,-10)*s,tint,2.6,true)
				draw_colored_polygon(PackedVector2Array([Vector2(6,-16)*s,Vector2(14,-10)*s,Vector2(6,-4)*s]),tint)
			if repeat_one: label(0,6,"1",16,RED,Type.INDEX,true)
		draw_set_transform(Vector2.ZERO)
	var center=Vector2(525,550)
	for i in 21:
		var direction=Vector2.UP.rotated(-2.34+i*.234)
		draw_line(center+direction*48.,center+direction*(55 if i%5==0 else 51),CREAM if i<=volume.value*20 else Color("77786c"),1.7,true)
	var pointer=Vector2.UP.rotated(-2.34+volume.value*4.68)
	draw_line(center+pointer*16.,center+pointer*33.,RED,4.,true)
	label(525,613,"音量  %02d"%roundi(volume.value*100),16,AMBER if lit(volume) else CREAM,Type.BODY,true)

func insert():
	draw_set_transform(Vector2(685,12),-.017)
	draw_rect(Rect2(0,0,452,621),Color("a39474"))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(683,6,455,627),Color("e8d6b2"))
	draw_texture_rect_region(PAPER,Rect2(683,6,455,627),Rect2(PAPER.get_size()*Vector2(.09,.32),PAPER.get_size()*Vector2(.76,.4)),Color(1.,1.,1.,.63))
	draw_rect(Rect2(699,22,423,594),Color("7b694f99"),false,1.)
	label(726,60,"本 层 须 知    /    游 戏 原 声",17,FAINT)
	label(1039,60,"FP  07",18,FAINT,Type.INDEX)
	draw_line(Vector2(726,76),Vector2(1094,76),FAINT,1.)
	label(724,155,"隔墙",70,INK,Type.DISPLAY)
	draw_set_transform(Vector2(890,124),.08)
	draw_rect(Rect2(-15,-27,30,54),RED,false,2.,true)
	draw_rect(Rect2(-12,-24,24,48),RED,false,1.,true)
	label(0,-3,"原",19,RED,Type.DISPLAY,true)
	label(0,18,"声",19,RED,Type.DISPLAY,true)
	draw_set_transform(Vector2.ZERO)
	label(968,128,"THROUGH THE WALL",17,FAINT,Type.INDEX)
	label(968,154,"槐荫里  ·  六曲",17,FAINT)
	draw_rect(Rect2(726,185,368,3),INK)
	for i in tracks.size():
		var row=row_rect(i)
		var y=row.position.y
		var info=SONGS[Wall.THEMES[i]]
		var current=i==track
		var accent=RED if current else INK
		if current or lit(choices[i]):
			draw_rect(row.grow(-2.),Color("b439231a") if current else Color("73532912"))
			draw_rect(Rect2(715,y+10,3,36),accent)
		label(728,y+37,"%02d"%(i+1),21,accent,Type.INDEX)
		label(774,y+38,info[0],26,accent,Type.DISPLAY)
		label(915,y+36,info[1],18,RED if current else FAINT)
		if current:
			for j in 5:
				var h=4. if player.stream_paused else 8.+15.*absf(sin(rotation_time*5.+j*2.27))
				draw_rect(Rect2(993+j*5,y+28-h*.5,3,h),RED)
		label(1048,y+36,clock(roundf(tracks[i].get_length())),20,accent,Type.INDEX)
		draw_line(Vector2(726,y+56),Vector2(1094,y+56),Color("7862476e"))
	var status="已暂停" if player.stream_paused else "播放中"
	if AudioServer.is_bus_mute(music_bus) or AudioServer.get_bus_volume_db(music_bus)< -70.:
		status="音乐已在设置中静音"
	label(726,556,status,17,RED)
	label(1026,556,"单曲循环" if repeat_one else "列表循环",17,FAINT)
	var end=BAR.position.x+BAR.size.x*seek.value
	draw_rect(Rect2(727,578,368,3),Color("71583d77"))
	draw_rect(Rect2(727,578,end-727,3),RED)
	draw_circle(Vector2(end,579.5),8. if lit(seek) else 6.,RED,true,-1,true)

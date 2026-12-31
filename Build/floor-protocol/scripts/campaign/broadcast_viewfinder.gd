extends Control
## One viewfinder for the television and the physical north-window port.
## The inset samples the same live set, never a second clock or decoder.
const Ink=preload("res://scripts/registry_skin.gd")
const FieldKey=preload("res://scripts/field_key.gd")
const Feeds=preload("res://scripts/campaign/broadcast_feeds.gd")
const SIGNAL=Color("ff8466")
const AMBER=Color("ffcb83")
const TEXT_SIZE=27
const KEYS=preload("res://assets/fieldwork/broadcast_keys.png")
const KEY_TOP=[31,246,456,666]
var verbs=HBoxContainer.new()
var subtitle_backing=ColorRect.new()
var subtitle=Label.new()
var inset=TextureRect.new()
var window_key
var bulletin_key
var record_key
var focus_key
var street=false
var remote=false
var focused=false
var live=false
var left=0
var section=0
var title=""
var progress=0.
var knock=0.
var track_size=12
var closeups
var stations: Array[Button]=[]
var channel=Feeds.MAIN
var airtime=0.
var carrier: ColorRect
var handset: ColorRect
var picture: TextureRect
var battery=-1
var automatic=false
var leave_key

func scan_input(event: InputEvent) -> bool:
	return is_instance_valid(closeups) and closeups.respond(event)

func study(gap,camera: Camera3D):
	if not closeups:
		closeups=preload("res://scripts/campaign/slat_portraits.gd").new()
		closeups.install(self)
	closeups.study(gap,camera)

func verb(key: String,text: String,action: Callable):
	var button=FieldKey.new()
	button.configure(key,text,action,AMBER)
	button.focus_mode=FOCUS_NONE
	verbs.add_child(button)
	return button

func install(parent: CanvasLayer,close: Callable,focus: Callable):
	parent.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	var shade=GradientTexture2D.new()
	shade.fill_to=Vector2.DOWN
	shade.gradient=Gradient.new()
	shade.gradient.colors=PackedColorArray([Color("050809fa"),Color("05080900")])
	var fade=TextureRect.new()
	fade.texture=shade
	fade.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(fade)
	parent.move_child(fade,0)
	fade.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	fade.offset_bottom=142
	add_child(verbs)
	verbs.mouse_filter=MOUSE_FILTER_IGNORE
	verbs.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	verbs.grow_horizontal=GROW_DIRECTION_BEGIN
	verbs.offset_right=-26
	verbs.offset_top=14
	focus_key=verb("Q","看近些",focus)
	leave_key=verb("Esc","返回",close)
	add_child(inset)
	add_child(subtitle_backing)
	subtitle_backing.add_child(subtitle)
	for control in [inset,subtitle_backing,subtitle]:
		control.mouse_filter=MOUSE_FILTER_IGNORE
	subtitle_backing.color=Color("080b0dda")
	Ink.type(subtitle,Ink.BODY,TEXT_SIZE,Ink.INK)
	subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	subtitle.add_theme_constant_override("line_spacing",-4)
	subtitle_backing.hide()
	resized.connect(place_caption)
	inset.hide()
	apply_lens(true,false)

func link_live(tv,toggle: Callable,record: Callable,select: Callable):
	leave_key.rename_verb("退出全屏")
	leave_key.tooltip_text="退出全屏后广播继续播放，可从电视或手机重新进入。"
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	window_key=verb("F","看窗外",toggle)
	verbs.move_child(window_key,1)
	record_key=verb("R","选段",record)
	verbs.move_child(record_key,2)
	if tv.Media.matches(tv.c.public.five_day.codes):
		bulletin_key=verb("V","快报 · 约 75 秒",tv.read_headlines)
		verbs.move_child(bulletin_key,2)
	inset.texture=tv.viewport.get_texture()
	inset.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	inset.size=Vector2(256,192)
	inset.position=Vector2(36,142)
	inset.hide()
	# The living room, bedrooms and handset all sample the actual broadcast
	# output in full screen. A wall or sleeping player cannot cover the lens.
	handset=backdrop()
	handset.color=Color("06080e")
	picture=TextureRect.new()
	handset.add_child(picture)
	picture.mouse_filter=MOUSE_FILTER_IGNORE
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picture.offset_top=132; picture.offset_bottom=-90
	carrier=backdrop()
	carrier.material=ShaderMaterial.new()
	carrier.material.shader=preload("res://shaders/broadcast_carrier.gdshader")
	for i in Feeds.NAMES.size():
		var button=Button.new()
		button.name="Channel"+str(i+1)
		button.focus_mode=FOCUS_NONE
		button.flat=true
		button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		button.accessibility_name="%d · %s"%[i+1,Feeds.PLACES[i]]
		for state in ["normal","hover","pressed","focus","disabled"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.pressed.connect(select.bind(i))
		stations.append(button)
		add_child(button)
	resized.connect(place_stations)
	place_stations()

func backdrop() -> ColorRect:
	var mat=ColorRect.new()
	get_parent().add_child(mat)
	get_parent().move_child(mat,0)
	mat.mouse_filter=MOUSE_FILTER_IGNORE
	mat.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mat.hide()
	return mat

func place_stations():
	var pitch=minf(floorf((size.x-48.)/stations.size()),124.)
	var origin=roundf((size.x-pitch*stations.size())*.5)
	for i in stations.size():
		stations[i].position=Vector2(origin+i*pitch+2,80)
		stations[i].size=Vector2(pitch-4,42)

func tune(index: int,time: float,reduced: bool,charge: int,cycling: bool):
	automatic=cycling
	channel=index; airtime=time; battery=charge
	if handset:
		handset.visible=channel==Feeds.MAIN
		picture.texture=inset.texture if live else preload("res://assets/fieldwork/signoff.png")
	carrier.visible=remote
	if remote:
		carrier.material.set_shader_parameter("seconds",0. if reduced else time)
		carrier.material.set_shader_parameter("interference",0. if reduced else Feeds.breakup(channel,time))
	for i in stations.size():
		stations[i].visible=live
		stations[i].disabled=i==Feeds.NORTH and not window_key.visible

func place_caption():
	var extent=Ink.BODY.get_multiline_string_size(subtitle.text,HORIZONTAL_ALIGNMENT_CENTER,-1,TEXT_SIZE)
	subtitle_backing.size=(extent+Vector2(44,12)).ceil()
	subtitle_backing.position=Vector2((size.x-subtitle_backing.size.x)*.5,size.y-subtitle_backing.size.y-24).round()
	subtitle.size=subtitle_backing.size

func apply_lens(outside: bool,close_up: bool,other: bool=false):
	street=outside
	remote=other
	focused=close_up
	if closeups and not (street and focused): closeups.fold()
	focus_key.visible=street or remote
	focus_key.rename_verb("看全景" if focused else "看近些")
	if window_key: window_key.rename_verb("回直播" if street else "看窗外")
	queue_redraw()

func programme(time_left: int,shot: Dictionary,count: int,words: String,can_look: bool,tap: float):
	left=time_left
	live=left>0
	track_size=count
	title=shot.get("title","正在接入")
	section=int(shot.get("id",0))
	progress=shot.get("progress",0.)
	record_key.visible=live
	if bulletin_key: bulletin_key.visible=live
	window_key.visible=can_look
	knock=tap
	inset.visible=live and (street or remote)
	if subtitle.text!=words:
		subtitle.text=words
		subtitle_backing.visible=not words.is_empty()
		if subtitle_backing.visible: place_caption()
	queue_redraw()

func draw_stations():
	for i in stations.size():
		var b=stations[i]
		var r=b.get_rect()
		var selected=i==channel
		var source=Rect2(38+887*(i%2),KEY_TOP[i/2],812,202)
		var tint=Color.WHITE if selected or b.is_hovered() else Color(.74,.77,.83) if not b.disabled else Color(.5,.51,.54)
		draw_texture_rect_region(KEYS,Rect2(r.position+Vector2(1,1),r.size-Vector2(2,6)),source,tint)
		if selected:
			draw_line(Vector2(r.position.x+12,r.end.y-1),r.end-Vector2(12,1),AMBER,3.,true)
	var edge=stations.back().get_rect().end
	if size.x-edge.x>=170 and not (street and focused):
		var hint="自动轮播" if automatic else "固定机位"
		draw_string(Ink.BODY,Vector2(edge.x+14,108),hint+" · 滚轮切换",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Ink.INK)
	if battery>=0:
		draw_string(Ink.BODY,Vector2(342,47),"手机  %d%%"%battery,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Ink.INK)
	if not remote: return
	var base=inset.position+Vector2(0,inset.size.y)
	var clock=maxi(0,floori(airtime))
	draw_rect(Rect2(base,Vector2(inset.size.x,44)),Color("0a1218ef"))
	draw_string(Ink.BODY,base+Vector2(10,29),Feeds.PLACES[channel],HORIZONTAL_ALIGNMENT_LEFT,-1,17,Ink.INK)
	draw_string(Ink.INDEX,base+Vector2(170,29),"07:%02d:%02d"%[clock/60,clock%60],HORIZONTAL_ALIGNMENT_RIGHT,74,17,AMBER)

func _draw():
	if live:
		draw_stations()
		draw_circle(Vector2(42,39),6,SIGNAL)
		draw_string(Ink.BODY,Vector2(58,47),"直播",HORIZONTAL_ALIGNMENT_LEFT,-1,19,SIGNAL)
		draw_string(Ink.INDEX,Vector2(117,48),"%02d:%02d"%[left/60,left%60],HORIZONTAL_ALIGNMENT_LEFT,-1,24,Ink.INK)
		draw_string(Ink.BODY,Vector2(194,47),title,HORIZONTAL_ALIGNMENT_LEFT,230,20,Ink.INK)
		if stations.front().position.x>=193 and not (street and focused):
			draw_string(Ink.BODY,Vector2(34,107),"退出全屏后继续播报",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Ink.INK)
		for i in track_size:
			var bar=Rect2(36+i*22,64,18,3)
			draw_rect(bar,Color("9dabb060"))
			var amount=clampf(section-1+progress-i,0.,1.)
			if amount>0.:
				bar.size.x*=amount
				draw_rect(bar,SIGNAL if i+1==section else Ink.WARM)
		if inset.visible: draw_rect(Rect2(inset.position,inset.size).grow(2),Color("171d20"))
		if not street and knock>0. and window_key.visible:
			var at=window_key.global_position+Vector2(30,27)
			for i in 3:
				draw_arc(at,29+i*6,PI*.82,PI*1.18,10,Color(AMBER,knock*(1.-.25*i)),2.,true)
	elif street:
		var outer=Rect2(38,29,39,23)
		draw_rect(outer,AMBER,false,2.)
		draw_rect(outer.grow_individual(-5,-9,-5,-9),AMBER)
		draw_string(Ink.BODY,Vector2(94,48),"客厅北窗",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Ink.INK)
	# A small optical guide, not an objective counter.
	if street and focused and (not closeups or closeups.selection<0):
		var center=(size*.5).round()
		for x in [-1,1]:
			for y in [-1,1]:
				var corner=center+Vector2(x*146,y*94)
				draw_polyline(PackedVector2Array([corner-Vector2(x*16,0),corner,corner-Vector2(0,y*16)]),Color(AMBER,.6),2.)

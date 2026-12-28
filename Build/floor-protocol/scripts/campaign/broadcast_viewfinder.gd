extends Control
## One viewfinder for the television and the physical north-window port.
## The inset samples the same live set, never a second clock or decoder.
const Ink=preload("res://scripts/registry_skin.gd")
const FieldKey=preload("res://scripts/field_key.gd")
const SIGNAL=Color("ff8466")
const AMBER=Color("ffcb83")
const TEXT_SIZE=27
var verbs=HBoxContainer.new()
var subtitle_backing=ColorRect.new()
var subtitle=Label.new()
var inset=TextureRect.new()
var window_key
var bulletin_key
var record_key
var focus_key
var street=false
var focused=false
var live=false
var left=0
var section=0
var title=""
var progress=0.
var knock=0.
var track_size=12
var closeups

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
	verb("Esc","返回",close)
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

func link_live(tv,toggle: Callable,record: Callable):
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
	inset.position=Vector2(36,90)
	inset.hide()

func place_caption():
	var extent=Ink.BODY.get_multiline_string_size(subtitle.text,HORIZONTAL_ALIGNMENT_CENTER,-1,TEXT_SIZE)
	subtitle_backing.size=(extent+Vector2(44,12)).ceil()
	subtitle_backing.position=Vector2((size.x-subtitle_backing.size.x)*.5,size.y-subtitle_backing.size.y-24).round()
	subtitle.size=subtitle_backing.size

func apply_lens(outside: bool,close_up: bool):
	street=outside
	focused=close_up
	if closeups and not (street and focused): closeups.fold()
	focus_key.visible=street
	focus_key.rename_verb("看全景" if focused else "看近些")
	if window_key: window_key.rename_verb("看电视" if street else "看窗外")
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
	inset.visible=live and street
	if subtitle.text!=words:
		subtitle.text=words
		subtitle_backing.visible=not words.is_empty()
		if subtitle_backing.visible: place_caption()
	queue_redraw()

func _draw():
	if live:
		draw_circle(Vector2(42,39),6,SIGNAL)
		draw_string(Ink.BODY,Vector2(58,47),"直播",HORIZONTAL_ALIGNMENT_LEFT,-1,19,SIGNAL)
		draw_string(Ink.INDEX,Vector2(117,48),"%02d:%02d"%[left/60,left%60],HORIZONTAL_ALIGNMENT_LEFT,-1,24,Ink.INK)
		draw_string(Ink.BODY,Vector2(194,47),title,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Ink.INK)
		for i in track_size:
			var bar=Rect2(36+i*22,64,18,3)
			draw_rect(bar,Color("9dabb060"))
			var amount=clampf(section-1+progress-i,0.,1.)
			if amount>0.:
				bar.size.x*=amount
				draw_rect(bar,SIGNAL if i+1==section else Ink.WARM)
		if street: draw_rect(Rect2(inset.position,inset.size).grow(2),Color("171d20"))
		elif knock>0. and window_key.visible:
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

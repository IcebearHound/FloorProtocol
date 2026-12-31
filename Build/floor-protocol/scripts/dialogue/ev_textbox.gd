extends PanelContainer
## Godot adaptation of Evan Williams' EvMeshPro Textbox / character profiles.
## Speech blips and text effects retained; Adwitr skin with the game's Chinese font.
const BLIP=preload("res://assets/evmeshpro/Audio/SFX/SpeechBlips/SFX_Blip_2.ogg")
const Pace=preload("res://scripts/dialogue/dialogue_pace.gd")
var speaker: Label
var body: RichTextLabel
var facts: Label
var hints: Label
var voice
var spatial_actor: WeakRef
var qwen_voice: Node
var compact=false
var silent=false
var voiced=true
var voice_name=""
var elapsed=0.0
var last_blip=-1
var source_text=""
var identity=""
var reveal=true
var bottom_limit=0.0
var choices
var reply_height=0.
var veil: GradientTexture2D
var card: StyleBox
var nameplate: StyleBox
var field_subtitles=false
var field_baseline=739.
var feather: GradientTexture2D
var band_width=0.
var mast: HBoxContainer
var letter_size=25
var dark_backing=false

# Reflow the live cue without restarting the reveal clock or the recording.
# Archive cards are part of the phone UI and keep their own type scale.
func listen_to(game):
	game.captions_changed.connect(apply_captions.bind(game))
	apply_captions(game)

func apply_captions(game):
	letter_size=[25,30,35][game.subtitle_size]
	dark_backing=game.dark_subtitles
	subtitle_style(reply_height>0)
	measure_band()


# Walking subtitles share the same line, reveal clock and skip target as a
# conversation. Keep history, name bubbles and optical replays independent.
func subtitle_style(live: bool):
	var rows=mast.get_parent()
	rows.add_theme_constant_override("separation",5 if live else 1)
	mast.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN if live else Control.SIZE_SHRINK_CENTER
	var extra=roundi((letter_size-25)*.6)
	speaker.add_theme_font_size_override("font_size",(22 if live else 19)+extra)
	hints.add_theme_font_size_override("font_size",15+roundi(extra*.67))
	speaker.add_theme_color_override("font_color",Color("ffc388"))
	body.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if live else HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("normal_font_size",letter_size)
	var paper=StyleBoxEmpty.new()
	paper.content_margin_top=8; paper.content_margin_bottom=12
	paper.content_margin_left=18 if live else 28; paper.content_margin_right=0 if live else 28
	add_theme_stylebox_override("panel",paper)
	if not feather:
		feather=GradientTexture2D.new()
		feather.fill_to=Vector2(1,0); feather.gradient=Gradient.new()
		feather.gradient.offsets=PackedFloat32Array([0,.16,.5,.84,1])
		var dark=Color("080b0ddb")
		feather.gradient.colors=PackedColorArray([Color("080b0d00"),dark,Color("080b0de6"),dark,Color("080b0d00")])
		for label in [speaker,hints]:
			label.add_theme_constant_override("outline_size",3)
			label.add_theme_color_override("font_outline_color",Color("08090ac0"))
		body.add_theme_constant_override("outline_size",4)
		body.add_theme_color_override("font_outline_color",Color("08090ab0"))
	queue_redraw()

# Keep the work order, tape key and reveal clock tied to the spoken text.
# Only the typeset copy gets a soft return at a pause in the sentence.
var row_break=-1
var decorated=false
var last_width=-1.
var natural_span=0.

func measure_band():
	last_width=-1.
	natural_span=0.
	for line in source_text.split("\n"):
		natural_span=maxf(natural_span,line_span(line))
	reflow()

func line_span(line: String) -> float:
	return body.get_theme_font("normal_font").get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,letter_size).x

func reflow():
	var width=floorf(body.size.x-body.get_theme_stylebox("normal").get_minimum_size().x)
	if width==last_width: return
	last_width=width
	var cut=-1
	var longest=natural_span
	# A 30-character line at the peephole used to leave "上。" alone.
	# Only split a plain two-line cue, never a code, name or authored break.
	if not decorated and width>0 and natural_span>width and natural_span<1.94*width and "\n" not in source_text:
		for i in range(2,source_text.length()-2):
			if source_text[i-1] not in "，。！？；：、": continue
			if source_text[i] in "」』）”’！？…": continue
			var span=maxf(line_span(source_text.left(i)),line_span(source_text.substr(i)))
			if span<width-2 and span<longest:
				longest=span
				cut=i
	band_width=maxf(380.,longest+56.)
	if cut!=row_break:
		var count=body.visible_characters
		if row_break>0 and count>row_break: count-=1
		row_break=cut
		body.text=escaped(source_text.insert(cut,"\n") if cut>0 else source_text)
		body.visible_characters=visible_letters(count)
	queue_redraw()

func visible_letters(count: int) -> int:
	return count+1 if row_break>0 and count>row_break else count

# Give only a live exchange the lower edge of the frame. The same node
# returns to a short subtitle during exploration and camera feeds.
func stage_replies(height: float):
	if reply_height==height: return
	reply_height=height
	if height>0 and not veil:
		veil=GradientTexture2D.new(); veil.fill_from=Vector2(.5,0); veil.fill_to=Vector2(.5,1)
		veil.gradient=Gradient.new()
		veil.gradient.offsets=PackedFloat32Array([0,.24,.53,1])
		veil.gradient.colors=PackedColorArray([Color("08090a00"),Color("08090ac5"),Color("08090adf"),Color("08090af8")])
		card=get_theme_stylebox("panel")
		nameplate=speaker.get_parent().get_theme_stylebox("panel")
	var live=height>0
	var space=StyleBoxEmpty.new()
	space.content_margin_left=18; space.content_margin_top=8; space.content_margin_bottom=14
	add_theme_stylebox_override("panel",space if live else card)
	speaker.get_parent().add_theme_stylebox_override("panel",StyleBoxEmpty.new() if live else nameplate)
	speaker.add_theme_color_override("font_color",Color("ffc388") if live else Color("292326"))
	body.add_theme_font_size_override("normal_font_size",25 if live else 22)
	if field_subtitles: subtitle_style(live)
	facts.add_theme_color_override("font_color",Color("d1c6b8") if live else Color("f1ede6"))
	queue_redraw()

func _draw():
	if field_subtitles and reply_height<=0 and feather:
		var span=minf(size.x,maxf(band_width,mast.size.x+32))
		if dark_backing:
			draw_rect(Rect2((size.x-span)*.5,0,span,size.y),Color("040606f7"))
			return
		var fade=minf(132,size.x*.13)
		if bottom_limit==0: fade=0
		var w=minf(size.x,span)+fade*2
		draw_texture_rect(feather,Rect2((size.x-w)*.5,0,w,size.y),false)
		return
	if reply_height<=0 or not veil: return
	var extent=get_parent().size if get_parent() is Control else Vector2(1440,900)
	var height=maxf(reply_height,size.y)+191
	draw_texture_rect(veil,Rect2(-position.x,extent.y-position.y-height,extent.x,height),false)
	if field_subtitles and dark_backing: draw_rect(Rect2(Vector2.ZERO,size),Color("040606f7"))
	draw_rect(Rect2(1,13,3,23),Color("ffc388"))


func enable_choices():
	if is_instance_valid(choices): return
	choices=preload("res://scripts/dialogue/ev_choices.gd").new(); choices.dialogue=self
	get_parent().add_child(choices)
	visibility_changed.connect(func():
		if is_instance_valid(choices): choices.refresh_visibility())

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var style=preload("res://scripts/registry_skin.gd").box("panel").duplicate()
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(side,16 if compact else 24)
	add_theme_stylebox_override("panel",style)
	var rows=VBoxContainer.new(); rows.mouse_filter=Control.MOUSE_FILTER_IGNORE; rows.add_theme_constant_override("separation",8); add_child(rows)
	var badge=PanelContainer.new(); badge.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN; badge.mouse_filter=Control.MOUSE_FILTER_IGNORE; rows.add_child(badge)
	badge.add_theme_stylebox_override("panel",preload("res://scripts/registry_skin.gd").box("badge"))
	speaker=Label.new(); speaker.add_theme_font_size_override("font_size",16 if compact else 22); speaker.add_theme_color_override("font_color",Color("#292326")); badge.add_child(speaker)
	body=RichTextLabel.new(); body.bbcode_enabled=true; body.fit_content=true; body.scroll_active=false; body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; body.add_theme_font_size_override("normal_font_size",17 if compact else 22); body.add_theme_color_override("default_color",Color("#f1ede6")); rows.add_child(body)
	for effect in ["wave","scale","rainbow","rotate"]:
		var fx=preload("res://scripts/dialogue/ev_text_effect.gd").new(); fx.bbcode="ev_"+effect; fx.kind=effect; body.install_effect(fx)
	facts=Label.new(); facts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; facts.add_theme_font_size_override("font_size",16); rows.add_child(facts)
	hints=Label.new(); hints.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; hints.add_theme_font_size_override("font_size",15); hints.add_theme_color_override("font_color",Color("#c6bfba")); rows.add_child(hints)
	if field_subtitles:
		mast=HBoxContainer.new(); mast.mouse_filter=Control.MOUSE_FILTER_IGNORE
		mast.add_theme_constant_override("separation",22); rows.add_child(mast); rows.move_child(mast,0)
		badge.reparent(mast); badge.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		hints.reparent(mast); hints.autowrap_mode=TextServer.AUTOWRAP_OFF
		hints.add_theme_color_override("font_color",Color("bcb9ae"))
		body.visible_characters_behavior=TextServer.VC_CHARS_AFTER_SHAPING
		body.resized.connect(reflow)
		subtitle_style(false)
	voice=AudioStreamPlayer.new(); voice.bus="Voice"; voice.stream=BLIP; voice.volume_db=-29; add_child(voice)
	if voiced:
		qwen_voice=preload("res://scripts/dialogue/qwen_voice.gd").new(); add_child(qwen_voice)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			voice.stop()
			if is_instance_valid(qwen_voice): qwen_voice.stop())
	facts.hide(); hints.hide()

func set_voice_source(actor: Node3D):
	if not is_instance_valid(actor): return
	spatial_actor=weakref(actor)
	if not voice is AudioStreamPlayer3D:
		voice.stop(); voice.queue_free(); voice=AudioStreamPlayer3D.new()
		voice.bus="Voice"; voice.stream=BLIP; voice.volume_db=-29
		voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.panning_strength=preload("res://scripts/player_hearing.gd").steady_pan()
		voice.unit_size=2.5; voice.max_distance=18.0; add_child(voice)
	voice.global_position=actor.global_position+Vector3.UP*1.5
	if voiced and is_instance_valid(qwen_voice) and not qwen_voice.positional:
		qwen_voice.stop(); qwen_voice.queue_free()
		qwen_voice=preload("res://scripts/dialogue/qwen_voice.gd").new()
		qwen_voice.positional=true; qwen_voice.voice_position=voice.global_position; qwen_voice.emitter=spatial_actor; add_child(qwen_voice)
	elif is_instance_valid(qwen_voice): qwen_voice.emitter=spatial_actor

static func escaped(value: String) -> String:
	return value.replace("[","[lb]")

static func display_name(name_tag: String) -> String:
	# Keep authored speaker tokens for voice lookup; captions show player knowledge.
	return "快递员" if name_tag=="真实快递员" else name_tag

func present(name_tag: String,value: String,token: String="",animate: bool=true,trusted_styles: bool=false):
	speaker.text=display_name(name_tag)
	if source_text==value and identity==token: return
	voice.stop()
	source_text=value; identity=token; elapsed=0; last_blip=-1; reveal=animate
	row_break=-1; decorated=trusted_styles
	var formatted=escaped(value)
	# Only explicitly authored lines may opt into EvMeshPro animation tags.
	if trusted_styles:
		for effect in ["WAVE","SCALE","RAINBOW","ROTATE"]:
			formatted=formatted.replace("[lb]"+effect+"]","[ev_"+effect.to_lower()+"]").replace("[lb]/"+effect+"]","[/ev_"+effect.to_lower()+"]")
	body.text=formatted; body.visible_characters=0 if animate else -1
	if field_subtitles: measure_band()
	voice.pitch_scale=.92+float(posmod(name_tag.hash(),17))*.01
	if is_instance_valid(qwen_voice):
		qwen_voice.stop()
		if animate: qwen_voice.play_line(voice_name if not voice_name.is_empty() else name_tag,value)

func details(value: String,controls: String=""):
	facts.text=value; facts.visible=not value.is_empty(); hints.text=controls; hints.visible=not controls.is_empty()

func complete(stop_speech: bool=true) -> bool:
	if stop_speech and is_instance_valid(qwen_voice): qwen_voice.stop()
	if not reveal: return false
	reveal=false; body.visible_characters=-1; voice.stop(); return true

func reveal_length() -> int:
	return body.get_total_character_count()-int(row_break>0)

func _process(delta):
	if spatial_actor!=null:
		var actor=spatial_actor.get_ref()
		if is_instance_valid(actor): voice.global_position=actor.global_position+Vector3.UP*1.5
	if bottom_limit>0:
		# Container minimum changes when a shorter caption replaces a long one,
		# but the previous explicit height otherwise survives. Keep the authored
		# width and current font's minimum, rather than resetting both dimensions.
		size.y=get_combined_minimum_size().y
		if reply_height>0: position.y=bottom_limit-size.y
		elif field_subtitles: position.y=maxf(18.,minf(field_baseline,bottom_limit)-size.y)
		else: position.y=minf(575,bottom_limit-size.y)
	if not is_visible_in_tree() or not reveal: return
	elapsed+=delta
	var speech_length=qwen_voice.duration() if is_instance_valid(qwen_voice) else 0.0
	var length=reveal_length()
	var rate=maxf(Pace.TEXT_RATE,length/maxf(speech_length,.4)) if speech_length>0 else Pace.TEXT_RATE
	var count=mini(length,int(elapsed*rate))
	body.visible_characters=visible_letters(count)
	if count>=length: complete(false); return
	if not silent and not (is_instance_valid(qwen_voice) and qwen_voice.active) and count/3>last_blip:
		last_blip=count/3
		if count>0 and not source_text.substr(count-1,1).strip_edges().is_empty(): voice.play()

static func history(parent: Control,name_tag: String,value: String):
	var box=load("res://scripts/dialogue/ev_textbox.gd").new(); box.compact=true; box.silent=true; box.voiced=false
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(box); box.present(name_tag,value,"history",false)

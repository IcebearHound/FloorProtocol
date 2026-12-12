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

# Give only a live exchange the lower edge of the frame. The same node
# returns to a compact, opaque subtitle during exploration and camera feeds.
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
	facts.add_theme_color_override("font_color",Color("d1c6b8") if live else Color("f1ede6"))
	queue_redraw()

func _draw():
	if reply_height<=0 or not veil: return
	var extent=get_parent().size if get_parent() is Control else Vector2(1440,900)
	var height=maxf(reply_height,size.y)+191
	draw_texture_rect(veil,Rect2(-position.x,extent.y-position.y-height,extent.x,height),false)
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
	var formatted=escaped(value)
	# Only explicitly authored lines may opt into EvMeshPro animation tags.
	if trusted_styles:
		for effect in ["WAVE","SCALE","RAINBOW","ROTATE"]:
			formatted=formatted.replace("[lb]"+effect+"]","[ev_"+effect.to_lower()+"]").replace("[lb]/"+effect+"]","[/ev_"+effect.to_lower()+"]")
	body.text=formatted; body.visible_characters=0 if animate else -1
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

func _process(delta):
	if spatial_actor!=null:
		var actor=spatial_actor.get_ref()
		if is_instance_valid(actor): voice.global_position=actor.global_position+Vector3.UP*1.5
	if bottom_limit>0:
		# Container minimum changes when a shorter caption replaces a long one,
		# but the previous explicit height otherwise survives. Keep the authored
		# width and current font's minimum, rather than resetting both dimensions.
		size.y=get_combined_minimum_size().y
		position.y=bottom_limit-size.y if reply_height>0 else minf(575,bottom_limit-size.y)
	if not is_visible_in_tree() or not reveal: return
	elapsed+=delta
	var speech_length=qwen_voice.duration() if is_instance_valid(qwen_voice) else 0.0
	var rate=maxf(Pace.TEXT_RATE,body.get_total_character_count()/maxf(speech_length,.4)) if speech_length>0 else Pace.TEXT_RATE
	var count=mini(body.get_total_character_count(),int(elapsed*rate))
	body.visible_characters=count
	if count>=body.get_total_character_count(): complete(false); return
	if not silent and not (is_instance_valid(qwen_voice) and qwen_voice.active) and count/3>last_blip:
		last_blip=count/3
		if count>0 and not source_text.substr(count-1,1).strip_edges().is_empty(): voice.play()

static func history(parent: Control,name_tag: String,value: String):
	var box=load("res://scripts/dialogue/ev_textbox.gd").new(); box.compact=true; box.silent=true; box.voiced=false
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(box); box.present(name_tag,value,"history",false)

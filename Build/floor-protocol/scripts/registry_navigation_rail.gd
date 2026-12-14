extends PanelContainer
## Only the column of live controls claims the mouse. The ink and the
## falloff to the window can run outside it without covering a desk prop.
const Visual=preload("res://scripts/registry_skin.gd")
const ORIGIN=Vector2(76,74)
var ink=ShaderMaterial.new()
var motto: Label
var choices: VBoxContainer
var seal: Button
var masthead: Control

class Imprint extends Control:
	var lit=false
	func _draw():
		var typeface=Visual.DISPLAY
		var paper=Color("f3eddd")
		var offsets=[Vector2(-4,0),Vector2(-1,3),Vector2(0,-3),Vector2(2,2)]
		for i in 4:
			var at=Vector2(i*96,105)+offsets[i]
			draw_string(typeface,at+Vector2(2,3),"本层须知"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,98,Color("491d17b5"))
			draw_string(typeface,at,"本层须知"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,98,paper)
		draw_set_transform(Vector2(423,78),-.035 if lit else .082,Vector2.ONE*(1.07 if lit else 1.))
		var seal=Color("ff965c") if lit else Color("e75338")
		draw_rect(Rect2(-17,-27,34,54),Color("2309079c"))
		draw_rect(Rect2(-17,-27,34,54),seal,false,2.1,true)
		draw_rect(Rect2(-14,-24,28,48),seal,false,1.,true)
		draw_string(typeface,Vector2(-11,-4),"夜",HORIZONTAL_ALIGNMENT_LEFT,-1,22,seal)
		draw_string(typeface,Vector2(-11,19),"班",HORIZONTAL_ALIGNMENT_LEFT,-1,22,seal)
		draw_set_transform(Vector2.ZERO)
		var face=FontVariation.new()
		face.base_font=Visual.INDEX; face.spacing_glyph=6
		draw_string(face,Vector2(5,148),"FLOOR PROTOCOL",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("d0c8b7"))

func build(subtitle: String):
	name="MenuNavigation"; position=ORIGIN; size=Vector2(326,708)
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var body=Control.new(); body.mouse_filter=MOUSE_FILTER_IGNORE; add_child(body)
	masthead=Control.new(); masthead.mouse_filter=MOUSE_FILTER_IGNORE; body.add_child(masthead)
	var logo=Imprint.new(); logo.name="Title"; logo.size=Vector2(455,164)
	ink.shader=preload("res://shaders/registry_ink.gdshader")
	logo.material=ink; logo.mouse_filter=MOUSE_FILTER_IGNORE; masthead.add_child(logo)
	# The red chop is a second way to read the notice on the far window.
	seal=Button.new(); seal.name="NightStamp"; seal.accessibility_name="本层须知"
	seal.position=Vector2(399,43); seal.size=Vector2(48,70)
	seal.focus_mode=Control.FOCUS_NONE; seal.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","hover_pressed","pressed","focus"]:
		seal.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	masthead.add_child(seal)
	seal.mouse_entered.connect(func(): logo.lit=true; logo.queue_redraw())
	seal.mouse_exited.connect(func(): logo.lit=false; logo.queue_redraw())
	motto=Label.new(); motto.position=Vector2(6,179); motto.text=subtitle
	Visual.type(motto,Visual.DISPLAY,19,Color("ccc0aa"))
	motto.mouse_filter=MOUSE_FILTER_IGNORE; body.add_child(motto)
	choices=VBoxContainer.new()
	choices.position=Vector2(0,251); choices.size.x=size.x
	choices.add_theme_constant_override("separation",3)
	body.add_child(choices)

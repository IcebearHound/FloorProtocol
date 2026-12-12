extends RefCounted
## Original Adwitr blank button, nine-sliced without stretching pixel corners.
const BLANK=preload("res://assets/ui/adwitr/blank_2x.png")
const INK=Color("f0ead7")
const GOLD=Color("d1b985")
static var cache={}

static func box(state: String="normal") -> StyleBoxTexture:
	if cache.has(state): return cache[state]
	var pressed=state in ["pressed","selected","field","panel","paper","badge","track"]
	var atlas=AtlasTexture.new(); atlas.atlas=BLANK
	atlas.region=Rect2(108 if pressed else 12,0,64,32); atlas.filter_clip=true
	var s=StyleBoxTexture.new(); s.texture=atlas
	s.modulate_color={"normal":Color("526961"),"hover":Color("789383"),"pressed":GOLD,"selected":GOLD,"disabled":Color("343f3d"),"panel":Color("25332f"),"paper":Color("dfd1b0"),"badge":GOLD,"field":Color("2d403a"),"track":Color("34453f"),"fill":Color("a3bf9b"),"focus":Color("ffe0a0")}.get(state,INK)
	# Tint only the background: labels/icons stay opaque over the world.
	s.modulate_color.a={"normal":.68,"hover":.84,"pressed":.90,"selected":.90,"disabled":.40,"panel":.92,"field":.72,"track":.58,"fill":.88}.get(state,1.0)
	s.texture_margin_left=8; s.texture_margin_right=8
	s.texture_margin_top=10 if pressed else 6; s.texture_margin_bottom=6 if pressed else 12
	s.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	s.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	s.content_margin_left=10; s.content_margin_right=10
	s.content_margin_top=9 if pressed else 6; s.content_margin_bottom=6 if pressed else 9
	if state in ["panel","paper"]:
		s.content_margin_top=12; s.content_margin_bottom=12
	if state=="badge":
		s.content_margin_top=4; s.content_margin_bottom=4
	if state in ["track","fill"]:
		s.content_margin_left=2; s.content_margin_right=2; s.content_margin_top=2; s.content_margin_bottom=2
	if state=="focus":
		s.draw_center=false
		for edge in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: s.set_expand_margin(edge,2)
	cache[state]=s
	return s

static func build(font: Font) -> Theme:
	var t=Theme.new(); t.default_font=font; t.default_font_size=20
	for type in ["Button","OptionButton","CheckButton","CheckBox"]:
		for state in ["normal","hover","pressed","disabled","focus"]: t.set_stylebox(state,type,box(state))
		t.set_stylebox("hover_pressed",type,box("pressed"))
		t.set_color("font_color",type,INK); t.set_color("font_hover_color",type,Color.WHITE)
		t.set_color("font_pressed_color",type,Color("1a2822")); t.set_color("font_hover_pressed_color",type,Color("1a2822"))
		t.set_color("font_disabled_color",type,Color("8c9991")); t.set_color("font_focus_color",type,INK)
		t.set_color("icon_pressed_color",type,Color("24352d")); t.set_color("icon_disabled_color",type,Color("788980"))
		t.set_constant("h_separation",type,8)
	t.set_type_variation("AdwitPrimary","Button")
	t.set_stylebox("normal","AdwitPrimary",box("selected")); t.set_stylebox("hover","AdwitPrimary",box("fill"))
	t.set_color("font_color","AdwitPrimary",Color("1a2822")); t.set_color("font_hover_color","AdwitPrimary",Color("1a2822")); t.set_color("icon_normal_color","AdwitPrimary",Color("24352d"))
	for type in ["Panel","PanelContainer","PopupPanel","PopupMenu","TooltipPanel"]: t.set_stylebox("panel",type,box("panel"))
	t.set_stylebox("hover","PopupMenu",box("hover"))
	for type in ["Label","CheckButton","CheckBox","LineEdit","TextEdit","PopupMenu","TooltipLabel"]: t.set_color("font_color",type,INK)
	for type in ["LineEdit","TextEdit"]:
		t.set_stylebox("normal",type,box("field")); t.set_stylebox("read_only",type,box("disabled")); t.set_stylebox("focus",type,box("focus"))
		t.set_color("caret_color",type,GOLD); t.set_color("selection_color",type,Color("566d5e"))
	for type in ["CheckButton","CheckBox"]:
		for state in ["checked","checked_disabled","unchecked","unchecked_disabled"]:
			t.set_icon(state,type,load("res://assets/ui/adwitr/toggle_"+("off" if state.begins_with("unchecked") else "on")+".png"))
	for type in ["HSlider","VSlider"]:
		t.set_stylebox("slider",type,box("track")); t.set_stylebox("grabber_area",type,box("fill")); t.set_stylebox("grabber_area_highlight",type,box("selected"))
		for state in ["grabber","grabber_highlight","grabber_disabled"]: t.set_icon(state,type,load("res://assets/ui/adwitr/grabber.png"))
	for type in ["HScrollBar","VScrollBar"]:
		for item in [["scroll","track"],["grabber","normal"],["grabber_highlight","hover"],["grabber_pressed","pressed"]]:
			var rail=box(item[1]).duplicate()
			if type=="VScrollBar": rail.content_margin_left=7; rail.content_margin_right=7
			else: rail.content_margin_top=7; rail.content_margin_bottom=7
			t.set_stylebox(item[0],type,rail)
	t.set_stylebox("background","ProgressBar",box("track")); t.set_stylebox("fill","ProgressBar",box("fill"))
	return t

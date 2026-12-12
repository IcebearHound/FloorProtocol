extends RefCounted
## Bloodlines artwork is kept byte-for-byte in assets; sizes here are UI units.
const ROOT="res://assets/ui/bloodlines/Textures/"
const INK=Color("e8e2dc")
const MUTED=Color("aaa4a3")
const RED=Color("dc4d40")
static var textures={}
static var boxes={}

static func texture(path: String,dimensions: Vector2i=Vector2i.ZERO) -> Texture2D:
	var key=path+str(dimensions)
	if textures.has(key): return textures[key]
	var source=load(ROOT+path) as Texture2D
	if dimensions!=Vector2i.ZERO:
		var image=source.get_image()
		if image.is_compressed(): image.decompress()
		image.resize(dimensions.x,dimensions.y,Image.INTERPOLATE_LANCZOS)
		source=ImageTexture.create_from_image(image)
	textures[key]=source
	return source

static func sliced(path: String,dimensions: Vector2i,border: int,padding: Vector2) -> StyleBoxTexture:
	var s=StyleBoxTexture.new(); s.texture=texture(path,dimensions)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: s.set_texture_margin(side,border)
	s.content_margin_left=padding.x; s.content_margin_right=padding.x
	s.content_margin_top=padding.y; s.content_margin_bottom=padding.y
	return s

static func box(state: String="normal") -> StyleBox:
	if boxes.has(state): return boxes[state]
	if state=="focus":
		var focus=StyleBoxFlat.new(); focus.bg_color=Color.TRANSPARENT; focus.border_color=RED; focus.set_border_width_all(1); focus.set_corner_radius_all(0)
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: focus.set_expand_margin(side,2)
		boxes[state]=focus; return focus
	var s: StyleBoxTexture
	if state in ["panel","paper"]:
		s=sliced("Frame/Frame_main_menu_red.png",Vector2i(506,624),35,Vector2(28,24))
	elif state=="notice":
		s=sliced("Notice/Frame_notice_v2.png",Vector2i(506,90),29,Vector2(24,16))
	elif state in ["field","track","fill"]:
		if state=="field": s=sliced("Input Field/Frame_input.png",Vector2i(278,44),5,Vector2(14,10))
		else:
			s=sliced("Progress_Bar/Rectangle/Progress_Bar_Rectangle_"+("full" if state=="fill" else "empty")+"_v1.png",Vector2i(289,22),4,Vector2(0,8))
	else:
		var file={"normal":"Grey_Default","hover":"Red_Hover","pressed":"Pressed","selected":"Red_Default","disabled":"Disable","hover_pressed":"Red_Hover"}.get(state,"Grey_Default")
		s=sliced("Button/Button3/Button3_Status_"+file+".png",Vector2i(300,86),18,Vector2(20,10))
	boxes[state]=s
	return s

static func build(font: Font) -> Theme:
	var t=Theme.new(); t.default_font=font; t.default_font_size=18
	for kind in ["Button","OptionButton","CheckButton","CheckBox"]:
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]: t.set_stylebox(state,kind,box(state))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]: t.set_color(state,kind,INK)
		t.set_color("font_disabled_color",kind,Color("716968")); t.set_constant("h_separation",kind,10)
	for kind in ["BloodlinesPrimary","SettingsPrimary","AdwitPrimary"]:
		t.set_type_variation(kind,"Button"); t.set_stylebox("normal",kind,box("selected"))
	for kind in ["Panel","PanelContainer","PopupPanel","PopupMenu","TooltipPanel"]: t.set_stylebox("panel",kind,box("panel"))
	t.set_stylebox("hover","PopupMenu",box("hover"))
	for kind in ["Label","RichTextLabel","LineEdit","TextEdit","PopupMenu","TooltipLabel"]:
		t.set_color("font_color",kind,INK); t.set_color("default_color",kind,INK)
	for kind in ["LineEdit","TextEdit"]:
		t.set_stylebox("normal",kind,box("field")); t.set_stylebox("read_only",kind,box("field")); t.set_stylebox("focus",kind,box("focus"))
		t.set_color("caret_color",kind,RED); t.set_color("selection_color",kind,Color("80332d"))
	for kind in ["CheckButton","CheckBox"]:
		for state in ["normal","hover","pressed","hover_pressed","disabled"]: t.set_stylebox(state,kind,StyleBoxEmpty.new())
		for checked in [true,false]:
			var icon=texture("Toggle/Icons-8.png" if checked else "Icon/Icons-4.png",Vector2i(30,30))
			t.set_icon("checked" if checked else "unchecked",kind,icon)
			t.set_icon("checked_disabled" if checked else "unchecked_disabled",kind,icon)
	for kind in ["HSlider","VSlider"]:
		t.set_stylebox("slider",kind,box("track")); t.set_stylebox("grabber_area",kind,box("fill")); t.set_stylebox("grabber_area_highlight",kind,box("fill"))
		for state in ["grabber","grabber_highlight","grabber_disabled"]: t.set_icon(state,kind,texture("Progress_Bar/Rectangle (Segments)/Slider_toggler.png",Vector2i(16,42)))
	for kind in ["HScrollBar","VScrollBar"]:
		for pair in [["scroll","field"],["grabber","normal"],["grabber_highlight","hover"],["grabber_pressed","pressed"]]:
			var s=box(pair[1]).duplicate(); s.content_margin_left=5; s.content_margin_right=5; s.content_margin_top=5; s.content_margin_bottom=5; t.set_stylebox(pair[0],kind,s)
		var empty=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
		for icon in ["increment","increment_highlight","increment_pressed","decrement","decrement_highlight","decrement_pressed"]: t.set_icon(icon,kind,ImageTexture.create_from_image(empty))
	t.set_stylebox("background","ProgressBar",box("track")); t.set_stylebox("fill","ProgressBar",box("fill"))
	var line=StyleBoxLine.new(); line.color=Color("6d322e"); line.thickness=1; t.set_stylebox("separator","HSeparator",line)
	return t

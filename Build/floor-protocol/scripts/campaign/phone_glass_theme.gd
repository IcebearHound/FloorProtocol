extends RefCounted
## Handset controls share the registry's inks, with softer corners and a
## smaller type scale than the non-diegetic HUD. Resources are reused on open.
const Registry=preload("res://scripts/registry_skin.gd")
const LaunchArt=preload("res://scripts/campaign/phone_launch_art.gd")
const BACKGROUND=Color("10161d")
const INK=Color("f4f7fb")
const MUTED=Color("acb9c7")
const BLUE=Color("99caff")
const GREEN=Color("81eac4")
const APRICOT=Color("ffb274")
const RULE=Color("ffffff1d")
const SURFACE=Color("1c252f")
const LIFTED=Color("293541")
const DANGER=Color("ff796e")
const PATHS={
	"more":"M11 23v2m13-2v2m13-2v2",
	"compass":"M42 24a18 18 0 1 1-36 0 18 18 0 0 1 36 0 M15 33l5-13 13-5-5 13Z M20 20l8 8",
	"star":"M24 5l6 12 13 2-9 9 2 14-12-7-12 7 2-14-9-9 13-2Z",
	"pin":"M21 7l20 20-6 1-9 9-1 6L5 23l6-1 9-9Z M16 32L6 42",
	"training":"M7 15v18m6-23v28m22-28v28m6-23v18M13 24h22M7 24H3m38 0h4",
	"album":"M6 10h36v28H6z M21 20a4 4 0 1 1-8 0 4 4 0 1 1 8 0 M9 37l9-9 5 5 10-14 9 12",
	"copy":"M16 16h24v26H16z M9 31H6V6h24v4",
	"quote":"M17 10L5 22l12 12v-8q18 0 25 13-2-23-25-23Z",
	"tick":"M9 24l10 10L40 13",
	"heart":"M24 41C19 35 5 28 5 17 5 6 18 3 24 14 30 3 43 6 43 17 43 28 29 35 24 41Z",
	"clock":"M42 24a18 18 0 1 1-36 0 18 18 0 0 1 36 0 M24 12v13l8 5",
	"sort":"M6 17l9-10 9 10 M15 7v32 M24 31l9 10 9-10 M33 41V9",
	"track":"M5 14h23v20H15 M7 34H5V14 M28 20h9l6 9v5h-4 M29 34h1 M16 35a5 5 0 1 1-10 0 5 5 0 0 1 10 0 M40 35a5 5 0 1 1-10 0 5 5 0 0 1 10 0",
	"search":"M32 20a13 13 0 1 1-26 0 13 13 0 0 1 26 0 M29 30l12 12",
	"bookmark":"M11 7h26v35L24 33l-13 9Z",
	"minus":"M10 24h28",
	"down":"M11 18l13 13 13-13",
	"up":"M11 30l13-13 13 13",
	"next":"M18 10l14 14-14 14",
	"cart":"M4 8h6l5 23h22l5-16H12 M21 39a2 2 0 1 1-4 0 2 2 0 1 1 4 0 M37 39a2 2 0 1 1-4 0 2 2 0 1 1 4 0",
	"orders":"M10 6h28v36l-7-4-7 4-7-4-7 4Z M17 16h14m-14 8h14m-14 8h7",
	"smile":"M42 24a18 18 0 1 1-36 0 18 18 0 0 1 36 0 M18 18v3m12-3v3 M16 28q8 10 16 0",
	"packet":"M12 4h24q3 0 3 3v34q0 3-3 3H12q-3 0-3-3V7q0-3 3-3 M9 16q15 13 30 0 M20 27l4 5 4-5 M24 32v5 M20 33h8",
	"wallet":"M8 15V9l27-4v9H8v26h33V15H25 M41 24H29v8h12 M33 28h1",
	"users":"M24 14a7 7 0 1 1-14 0 7 7 0 1 1 14 0 M4 39v-4q0-9 13-9t13 9v4Z M31 8a7 7 0 0 1 0 13 M35 26q9 2 9 10v3h-8",
	"contact":"M14 6h24v36H10V6h4 M6 14h7M6 24h7M6 34h7 M29 18a5 5 0 1 1-10 0 5 5 0 0 1 10 0 M16 34q1-7 8-7t8 7",
	"person":"M32 15a8 8 0 1 1-16 0 8 8 0 0 1 16 0 M8 41q0-12 16-12t16 12H8",
	"talk":"M14 7h20a9 9 0 0 1 9 9v11a9 9 0 0 1-9 9H22l-11 7v-8q-6-2-6-8V16q0-9 9-9z M14 22h1m8 0h1m8 0h1",
	"signal":"M5 16q19-16 38 0M12 24q12-10 24 0M18 31q6-5 12 0M24 38v1",
	"car":"M6 22h36v13H6z M9 22l5-11h20l5 11 M10 35v5m28-5v5 M12 28h5m14 0h5",
	"archive":"M5 10h38v9H5z M9 19v20h30V19 M19 26h10",
	"parcel":"M6 14L24 5l18 9v21l-18 9-18-9Z M6 14l18 9 18-9 M24 23v21 M15 10l18 9v6",
	"lock":"M10 19h28v23H10Z M15 19v-6a9 9 0 0 1 18 0v6 M24 28v5",
	"debug":"M7 10h34v28H7z M14 18l6 6-6 6 M25 30h9",
	"share_scan":"M6 17V7h11 M31 7h11v10 M6 31v10h11 M42 31v10H31 M5 24h38 M15 15h6v4m6-4h6v4 M15 29v4h6m6-4h6v4",
	"share_friend":"M5 5h11v11H5z M32 5h11v11H32z M5 32h11v11H5z M5 23h7 M23 6v6 M31 22a5 5 0 1 0 .1 10 5 5 0 0 0-.1-10 M21 43q0-8 10-8t10 8",
	"share_receive":"M7 29v10h34V29 M24 5v24 M15 20l9 9 9-9 M9 10H5v6 M39 10h4v6",
	"share_pay":"M6 12h36v26H6z M6 20h36 M14 27v5 M19 27v5 M25 27v5 M33 27v5",
	"share_raise":"M14 7h18v33H14z M21 35h4 M36 12q4 4 0 8 M41 8q7 8 0 16 M7 27l-3-4 3-4 M4 23h6",
	"back":"M30 10L17 23l13 13", "close":"M14 14l20 20m0-20L14 34", "plus":"M24 10v28M10 24h28",
	"juxin":"M8 10h28v21H21l-9 6v-6H8z M18 18h11 M19 37h9l7 5v-6h5V20",
	"camera":"M6 15h10l3-6h10l3 6h10v23H6z M32 25a8 8 0 1 1-16 0 8 8 0 0 1 16 0",
	"news":"M8 8h28v31H10q-2 0-2-3z M36 16h5v20q0 3-4 3 M14 15h16m-16 7h7v8h-7z M25 23h5m-5 6h5",
	"map":"M6 12l12-5 12 5 12-5v29l-12 5-12-5-12 5z M18 8v28m12-24v28",
	"tasks":"M16 10h-5v31h26V10h-5 M18 6h12v8H18z M16 26l5 5 11-12",
	"records":"M8 12h13l4 5h15v21H8z M15 23h16m-16 7h11",
	"terminal":"M5 23L24 7l19 16 M11 20v19h26V20 M21 39V27h7v12",
	"shop":"M10 17h28l3 23H7z M18 19v-6a6 6 0 0 1 12 0v6",
	"inventory":"M12 19q0-9 12-9t12 9v21H12z M18 10V7h12v3 M17 25h14v10H17z M18 18h12",
	"notifications":"M11 33h26l-4-7v-7a9 9 0 0 0-18 0v7z M20 38q4 6 8 0",
	"drone":"M17 19h14v12H17z M17 20L9 11m22 9l8-9M17 29L9 37m22-8l8 8 M4 11a6 5 0 1 0 12 0a6 5 0 1 0 -12 0 M32 11a6 5 0 1 0 12 0a6 5 0 1 0 -12 0 M4 37a6 5 0 1 0 12 0a6 5 0 1 0 -12 0 M32 37a6 5 0 1 0 12 0a6 5 0 1 0 -12 0 M22 25h4",
	"stocks":"M6 7v34h36 M10 29l10-11 7 6L41 8m-11 0h11v11 M15 36v-4m10 4v-6m10 6V24",
	"network":"M18 6h12v9H18z M6 32h12v9H6z M30 32h12v9H30z M24 15v9m-12 8v-8h24v8",
	"settings":"M8 13h11m7 0h14 M8 24h21m7 0h4 M8 35h5m7 0h20 M19 8h7v10h-7z M29 19h7v10h-7z M13 30h7v10h-7z"
}
static var textures={}
static var styles={}
static var themes={}

static var semibold: WeakRef

static func emphasis() -> FontVariation:
	var font=semibold.get_ref() if semibold else null
	if font==null:
		font=FontVariation.new()
		font.base_font=Registry.BODY
		font.variation_embolden=.38
		semibold=weakref(font)
	return font

static func glyph(key: String,tile: bool=false) -> Texture2D:
	var id=key+("/tile" if tile else "")
	if textures.has(id): return textures[id]
	if tile and LaunchArt.MARKS.has(key):
		textures[id]=LaunchArt.raster(key)
		return textures[id]
	if not PATHS.has(key): return null
	var stroke=6. if key=="more" else 3.5 if key in ["close","back","down","up","plus","minus","next","search"] else 2.8
	var shape='<path d="%s" fill="none" stroke="white" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>'%[PATHS[key],stroke]
	var image=Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 48 48">'+shape+'</svg>')
	textures[id]=ImageTexture.create_from_image(image)
	return textures[id]

static func icon(key: String) -> Texture2D: return glyph(key)

static func plate(color: Color,radius: int,padding: int=0) -> StyleBoxFlat:
	var id=[color,radius,padding]
	if styles.has(id): return styles[id]
	var s=StyleBoxFlat.new()
	s.bg_color=color
	s.set_content_margin_all(padding)
	s.set_corner_radius_all(radius)
	styles[id]=s
	return s

static func style(key: String,padding: int=12) -> StyleBoxFlat:
	var id=key+str(padding)
	if styles.has(id): return styles[id]
	var s=StyleBoxFlat.new()
	s.set_content_margin_all(padding)
	s.set_corner_radius_all(12)
	s.bg_color=SURFACE
	match key:
		"base":
			s.bg_color=BACKGROUND; s.set_corner_radius_all(22)
		"button": s.bg_color=LIFTED
		"selected": s.bg_color=Color("29496a")
		"primary","confirm": s.bg_color=Color("225e96")
		"notification":
			s.bg_color=Color("202e3afc")
			s.border_width_left=3; s.border_color=BLUE
		"focus":
			s.bg_color=Color.TRANSPARENT
			s.border_color=BLUE; s.set_border_width_all(2)
		"field":
			s.bg_color=Color("1e2934")
			s.set_border_width_all(1); s.border_color=Color("ffffff14")
			s.content_margin_left=13; s.content_margin_right=13
		"hover": s.bg_color=Color("374957")
		"disabled": s.bg_color=Color("1c232a")
		"panel": s.set_corner_radius_all(16)
	styles[id]=s
	return s

static func base() -> StyleBoxFlat: return style("base",14)

static func create(font: Font) -> Theme:
	var id=font.get_instance_id()
	if themes.has(id): return themes[id]
	var theme=Registry.THEME.duplicate()
	theme.default_font=font
	theme.set_color("font_color","Label",INK)
	for type in ["Button","MenuButton","OptionButton"]:
		for pair in [["normal","button"],["hover","hover"],["pressed","selected"],["hover_pressed","selected"],["disabled","disabled"],["focus","focus"]]:
			theme.set_stylebox(pair[0],type,style(pair[1],8))
		theme.set_color("font_color",type,INK)
		theme.set_color("font_disabled_color",type,Color("92a0ad"))
		theme.set_color("icon_disabled_color",type,Color("768591"))
	for type in ["PhonePrimary","PhoneConfirm","PhoneMint","PhoneOrder","PhoneQuiet","PhoneTab"]:
		theme.set_type_variation(type,"Button")
		var fill=Color("225e96")
		match type:
			"PhoneMint": fill=Color("08735b")
			"PhoneOrder": fill=Color("ab4825")
			"PhoneQuiet": fill=Color.TRANSPARENT
			"PhoneTab": fill=Color("364756")
		theme.set_stylebox("normal",type,plate(fill,12,7))
		theme.set_stylebox("hover",type,style("hover",7) if type=="PhoneQuiet" else plate(fill.lightened(.1),12,7))
		theme.set_stylebox("pressed",type,style("selected",7) if type=="PhoneQuiet" else plate(fill.darkened(.21),12,7))
		theme.set_color("font_color",type,INK if type=="PhoneQuiet" else Color.WHITE)
		if type!="PhoneQuiet": theme.set_font("font",type,emphasis())
	for type in ["PanelContainer","PopupMenu"]: theme.set_stylebox("panel",type,style("panel",12))
	for type in ["LineEdit","TextEdit"]:
		theme.set_stylebox("normal",type,style("field",9))
		theme.set_stylebox("focus",type,style("focus",9))
		theme.set_color("font_color",type,INK)
		theme.set_color("font_placeholder_color",type,MUTED)
		theme.set_color("caret_color",type,BLUE)
		theme.set_color("selection_color",type,Color("275986"))
	theme.set_stylebox("separator","HSeparator",plate(RULE,0))
	theme.set_constant("separation","HSeparator",1)
	for type in ["VScrollBar","HScrollBar"]:
		var track=plate(Color.TRANSPARENT,3,3)
		theme.set_stylebox("scroll",type,track)
		theme.set_stylebox("grabber",type,plate(Color("a3b5c94f"),3,3))
		theme.set_stylebox("grabber_highlight",type,plate(MUTED,3,3))
		theme.set_stylebox("grabber_pressed",type,plate(BLUE,3,3))
	for type in ["HSlider","VSlider"]:
		theme.set_stylebox("grabber_area",type,plate(BLUE,4,3))
		theme.set_stylebox("grabber_area_highlight",type,plate(INK,4,3))
	theme.set_stylebox("background","ProgressBar",plate(Color("384958"),5))
	theme.set_stylebox("fill","ProgressBar",plate(GREEN,5))
	launcher_styles(theme)
	themes[id]=theme
	return theme

# All launchers use the same metrics. A focused tile needs a visible
# edge even over a lit window or on a display with weak colour separation.
static func launcher_styles(theme: Theme):
	var kind=&"HandsetApp"
	theme.set_type_variation(kind,&"Button")
	theme.set_font_size(&"font_size",kind,16)
	theme.set_constant(&"icon_max_width",kind,58)
	theme.set_constant(&"outline_size",kind,4)
	theme.set_color(&"font_color",kind,Color.WHITE)
	theme.set_color(&"font_outline_color",kind,Color("0d1323d6"))
	for state in [&"font_hover_color",&"font_focus_color",&"font_pressed_color",&"font_hover_pressed_color"]:
		theme.set_color(state,kind,BLUE)
	var tile=StyleBoxFlat.new()
	tile.bg_color=Color.TRANSPARENT
	tile.set_corner_radius_all(12)
	tile.set_content_margin_all(7)
	tile.content_margin_left=2; tile.content_margin_right=2
	for state in [&"normal",&"disabled"]: theme.set_stylebox(state,kind,tile)
	var hover=tile.duplicate()
	hover.bg_color=Color("abbfda25")
	theme.set_stylebox(&"hover",kind,hover)
	var down=tile.duplicate()
	down.bg_color=Color("6698bc52")
	for state in [&"pressed",&"hover_pressed"]: theme.set_stylebox(state,kind,down)
	var focus=tile.duplicate()
	focus.border_color=BLUE; focus.set_border_width_all(2)
	theme.set_stylebox(&"focus",kind,focus)

static func apply_notification(panel: PanelContainer,padding: int=18):
	panel.add_theme_stylebox_override("panel",style("notification",padding))
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

static func circle(button: Button,key: String):
	button.icon=glyph(key)
	button.expand_icon=true
	button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width",30)
	button.custom_minimum_size=Vector2(44,44)
	button.theme_type_variation=&"PhoneQuiet"
	for pair in [["normal","ffffff0e"],["hover","ffffff24"],["pressed","ffffff32"]]:
		button.add_theme_stylebox_override(pair[0],plate(Color(pair[1]),22,6))

static func search(field: LineEdit):
	field.clear_button_enabled=true
	field.custom_minimum_size.y=44
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size",16)
	var inset=style("field",9).duplicate()
	inset.content_margin_left=41
	field.add_theme_stylebox_override("normal",inset)
	var magnifier=TextureRect.new()
	magnifier.mouse_filter=Control.MOUSE_FILTER_IGNORE
	magnifier.texture=glyph("search"); magnifier.modulate=MUTED
	magnifier.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	field.add_child(magnifier)
	magnifier.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	magnifier.offset_left=11; magnifier.offset_right=33
	magnifier.offset_top=-11; magnifier.offset_bottom=11

static func badge(parent: Control,value: int) -> Label:
	var counter=Label.new()
	counter.name="UnreadCount"
	counter.text="99+" if value>99 else str(value)
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	counter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	counter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	counter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	counter.custom_minimum_size=Vector2(23,23)
	counter.add_theme_color_override("font_color",Color.WHITE)
	counter.add_theme_font_size_override("font_size",14)
	counter.add_theme_font_override("font",emphasis())
	counter.add_theme_stylebox_override("normal",plate(Color("df4149"),13))
	parent.add_child(counter)
	return counter

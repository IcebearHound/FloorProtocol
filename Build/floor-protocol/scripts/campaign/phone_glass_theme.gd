extends RefCounted
## Handset controls share the registry's inks, with softer corners and a
## smaller type scale than the non-diegetic HUD. Resources are reused on open.
const Registry=preload("res://scripts/registry_skin.gd")
const BACKGROUND=Color("#191a1e")
const INK=Registry.INK
const MUTED=Registry.MUTED
const BLUE=Color("#ecb59b")
const GREEN=Color("#aec5da")
const PATHS={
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

const TILES={
	"debug":"397875",
	"juxin":"34866f","camera":"485777","news":"b75241","map":"3e7396",
	"tasks":"bd7435","records":"806c9d","terminal":"3e7780","shop":"9f5348",
	"inventory":"856a4e","notifications":"ad5045","drone":"276375","stocks":"156359","network":"416897","settings":"646c7f"
}
static func glyph(key: String,tile: bool=false) -> Texture2D:
	var id=key+("/tile" if tile else "")
	if textures.has(id): return textures[id]
	if not PATHS.has(key): return null
	var surface=""
	if tile:
		var ink=Color(TILES.get(key,"393d45"))
		surface='<defs><linearGradient id="t" x1="0" y1="0" x2=".2" y2="1"><stop offset="0" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient></defs>'%[ink.lightened(.16).to_html(false),ink.darkened(.18).to_html(false)]
		surface+='<rect x="1" y="1" width="46" height="46" rx="12" fill="url(#t)" stroke="#ffe9d3" stroke-opacity=".19" stroke-width=".7"/>'
	var shape='<path d="%s" fill="none" stroke="#f3eee6" stroke-width="2.15" stroke-linecap="round" stroke-linejoin="round"/>'%PATHS[key]
	if tile: shape='<g transform="translate(6 6) scale(.75)">'+shape+'</g>'
	var image=Image.new(); image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 48 48">'+surface+shape+'</svg>')
	textures[id]=ImageTexture.create_from_image(image); return textures[id]

static func icon(key: String) -> Texture2D: return glyph(key)

static func style(key: String,padding: int=12) -> StyleBoxFlat:
	var id=key+str(padding)
	if styles.has(id): return styles[id]
	var s=StyleBoxFlat.new(); s.set_content_margin_all(padding); s.set_corner_radius_all(8)
	s.bg_color=Color("#292a2e")
	if key=="base": s.bg_color=BACKGROUND; s.set_corner_radius_all(22)
	elif key in ["selected","primary","confirm"]: s.bg_color=Color("#683e34"); s.border_width_left=2; s.border_color=BLUE
	elif key=="notification":
		s.bg_color=Color("#28282bf9"); s.border_width_left=3; s.border_color=BLUE
	elif key=="focus":
		s.bg_color=Color.TRANSPARENT; s.border_color=BLUE; s.set_border_width_all(2)
	elif key=="field": s.bg_color=Color("#101114")
	elif key=="hover": s.bg_color=Color("#454044")
	elif key=="disabled": s.bg_color=Color("#232327")
	styles[id]=s; return s

static func base() -> StyleBoxFlat: return style("base",14)

static func create(font: Font) -> Theme:
	var id=font.get_instance_id()
	if themes.has(id): return themes[id]
	var theme=Registry.THEME.duplicate(); theme.default_font=font
	for type in ["Button","MenuButton","OptionButton"]:
		for pair in [["normal","button"],["hover","hover"],["pressed","selected"],["hover_pressed","selected"],["disabled","disabled"],["focus","focus"]]:
			theme.set_stylebox(pair[0],type,style(pair[1],8))
	for type in ["PhonePrimary","PhoneConfirm"]:
		theme.set_type_variation(type,"Button"); theme.set_stylebox("normal",type,style("primary",8))
	for type in ["PanelContainer","PopupMenu"]: theme.set_stylebox("panel",type,style("panel",12))
	theme.set_stylebox("normal","LineEdit",style("field",10))
	launcher_styles(theme)
	themes[id]=theme; return theme

# All launchers use the same metrics. A focused tile needs a visible
# edge even over a lit window or on a display with weak colour separation.
static func launcher_styles(theme: Theme):
	var kind=&"HandsetApp"
	theme.set_type_variation(kind,&"Button")
	theme.set_font_size(&"font_size",kind,16)
	theme.set_constant(&"icon_max_width",kind,51)
	theme.set_constant(&"outline_size",kind,3)
	theme.set_color(&"font_color",kind,Color.WHITE)
	theme.set_color(&"font_outline_color",kind,Color("0d1323bd"))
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
	down.bg_color=Color("bf826852")
	for state in [&"pressed",&"hover_pressed"]: theme.set_stylebox(state,kind,down)
	var focus=tile.duplicate()
	focus.border_color=BLUE; focus.set_border_width_all(2)
	theme.set_stylebox(&"focus",kind,focus)

static func apply_notification(panel: PanelContainer,padding: int=18):
	panel.add_theme_stylebox_override("panel",style("notification",padding))
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

static func circle(button: Button,key: String):
	button.icon=glyph(key); button.expand_icon=true; button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER; button.add_theme_constant_override("icon_max_width",24)
	button.custom_minimum_size=Vector2(44,44)
	button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())

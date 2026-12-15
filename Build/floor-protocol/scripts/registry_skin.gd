extends RefCounted
## Shared ink, paper and signal colours for the night registry.
const THEME=preload("res://assets/ui/registry/night_registry.tres")
const BODY=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const DISPLAY=preload("res://assets/fonts/horror_font.tres")
const INDEX=preload("res://assets/fonts/Oswald-Variable.ttf")
const WORDMARK=preload("res://assets/ui/registry/floor_protocol.svg")
const INK=Color("#f1ede6")
const MUTED=Color("#b5b1ab")
const RED=Color("#f07b62")
const WARM=Color("#e3c6a6")
const BASE=Color("#151618")
const RULE=Color("#565354")

static func box(state: String="normal") -> StyleBox:
	return THEME.get_stylebox(state,"RegistrySurfaces")

static func type(label: Label,face: Font,px: int,ink: Color):
	label.add_theme_font_override("font",face)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)

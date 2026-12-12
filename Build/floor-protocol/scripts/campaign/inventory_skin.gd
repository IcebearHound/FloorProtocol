extends RefCounted
const Registry=preload("res://scripts/registry_skin.gd")
static var cache={}
static func slot(state: String) -> StyleBoxFlat:
	if cache.has(state): return cache[state]
	var s=StyleBoxFlat.new(); s.set_content_margin_all(6)
	s.bg_color=Color("#26272be8"); s.border_color=Color("#605e5d"); s.border_width_bottom=1
	match state:
		"panel":
			s=Registry.box("panel").duplicate(); s.set_content_margin_all(16)
		"selected","pressed":
			s.bg_color=Color("#473b37"); s.border_color=Registry.RED; s.border_width_bottom=3
		"hover":
			s.bg_color=Color("#444144"); s.border_color=Registry.INK
		"focus":
			s.bg_color=Color.TRANSPARENT; s.border_color=Registry.WARM; s.set_border_width_all(2)
		"disabled": s.bg_color=Color("#1e1f22")
	cache[state]=s; return s

static func apply(root: Control):
	root.theme=Registry.THEME
	if root is PanelContainer: root.add_theme_stylebox_override("panel",slot("panel"))

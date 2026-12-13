extends RefCounted
const Registry=preload("res://scripts/registry_skin.gd")
static var cache={}
static func slot(state: String) -> StyleBoxFlat:
	if cache.has(state): return cache[state]
	var s=StyleBoxFlat.new(); s.set_content_margin_all(6)
	s.bg_color=Color("#26272be8"); s.border_color=Color("#605e5d"); s.border_width_bottom=1
	match state:
		"panel":
			s.bg_color=Color("141a1afc")
			s.border_color=Color("6b6a5b")
			s.set_border_width_all(1); s.set_content_margin_all(18)
			s.shadow_size=24; s.shadow_color=Color("00000077")
		"pocket","belt","mark","rollover":
			s.bg_color={"pocket":Color("252f30"),"belt":Color("263636"),"mark":Color("554535"),"rollover":Color("414740")}[state]
			s.border_color=Color("f0b472") if state=="mark" else Color("88b4aa") if state=="rollover" else Color("485553")
			s.set_border_width_all(2 if state=="mark" else 1)
			s.set_corner_radius_all(3)
		"primary":
			s.bg_color=Color("865030"); s.border_color=Color("f4b87b"); s.border_width_bottom=2
		"leaf":
			s.bg_color=Color("ddd5be"); s.border_color=Color("95703f")
			s.border_width_bottom=0; s.border_width_top=5
			s.set_content_margin_all(15)
		"tool":
			s.bg_color=Color("293635"); s.border_color=Color("52726f")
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

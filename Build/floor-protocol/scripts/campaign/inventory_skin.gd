extends RefCounted
const Registry=preload("res://scripts/registry_skin.gd")
static var cache={}
static func slot(state: String) -> StyleBoxFlat:
	if cache.has(state): return cache[state]
	var s=StyleBoxFlat.new(); s.set_content_margin_all(6)
	s.bg_color=Color("#26272be8"); s.border_color=Color("#605e5d"); s.border_width_bottom=1
	match state:
		"panel":
			s.bg_color=Color("161b25fc")
			s.border_color=Color("596679")
			s.set_border_width_all(1); s.set_content_margin_all(18)
			s.shadow_size=24; s.shadow_color=Color("00000077")
		"pocket","belt","mark","rollover":
			s.bg_color={"pocket":Color("11191898"),"belt":Color("273835cb"),"mark":Color("503d29e8"),"rollover":Color("435c51e6")}[state]
			s.border_color=Color("efbd78") if state=="mark" else Color("b2dcc4") if state=="rollover" else Color("9eab92a8") if state=="belt" else Color("afb6a253")
			s.set_border_width_all(2 if state=="mark" else 1)
			s.set_corner_radius_all(4)
		"primary":
			s.bg_color=Color("854727"); s.border_color=Color("efbd78"); s.border_width_bottom=2
			s.set_corner_radius_all(3)
		"leaf":
			s.bg_color=Color("ddd5be"); s.border_color=Color("95703f")
			s.border_width_bottom=0; s.border_width_top=5
			s.set_content_margin_all(15)
		"tool":
			s.bg_color=Color("273936eb"); s.border_color=Color("8a9e8e")
			s.set_corner_radius_all(3)
		"selected","pressed":
			s.bg_color=Color("#473b37"); s.border_color=Registry.RED; s.border_width_bottom=3
		"hover":
			s.bg_color=Color("#444144"); s.border_color=Registry.INK
		"focus":
			s.bg_color=Color.TRANSPARENT; s.border_color=Registry.WARM; s.set_border_width_all(2)
		"disabled": s.bg_color=Color("#1e1f22")
	cache[state]=s; return s

# The fridge uses the same inventory model and the plain panel; this
# lining belongs only to the bag. Leave room for the actual zipper.
static var lining: StyleBoxTexture
static func canvas_case() -> StyleBoxTexture:
	if not lining:
		lining=StyleBoxTexture.new()
		lining.texture=preload("res://assets/night_round/duck_case.png")
		lining.set_content_margin_all(18)
		lining.modulate_color=Color("edece6")
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
			lining.set_expand_margin(side,9.)
	return lining

static func open_case(panel: PanelContainer):
	# Both the stored grid and its header own their registry style. Changing
	# the enclosing phone theme would invalidate all 66 cells on every swap.
	panel.add_theme_stylebox_override("panel",canvas_case())
	var edge=ShaderMaterial.new()
	edge.shader=preload("res://shaders/satchel_seam.gdshader")
	panel.material=edge

# Dispatch device changes to mounted nodes. The inventory is reused, even
# when the player swaps a mouse for the controller while it is open.
class BeltLegend extends Label:
	const Caps=preload("res://scripts/pad_caps.gd")
	var alternate: Control
	var select_only: Control
	var index=-1
	func _ready():
		Caps.watch(update_device)
	func stock(item_selected: bool,number: int):
		visible=item_selected
		index=number
		update_device()
	func update_device():
		var pad=Caps.active and Caps.cursor
		if is_instance_valid(alternate): alternate.visible=not pad
		if is_instance_valid(select_only): select_only.visible=not pad
		var tip="按住 A 拖动换位" if pad else "按 1 – 6 换位" if index>=0 else "按 1 – 6 指定快捷格"
		text="已放入 %d 号格    ·    "%(index+1)+tip if index>=0 else tip

static func apply(root: Control):
	root.theme=Registry.THEME
	if root is PanelContainer: root.add_theme_stylebox_override("panel",slot("panel"))

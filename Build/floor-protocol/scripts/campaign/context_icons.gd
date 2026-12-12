extends HFlowContainer
## Shortcut chips are display-only. Never abbreviate away a condition or a
## second meaning (e.g. "反向操作 · 请让开门板滑动路径").
const UI=preload("res://scripts/icon_ui.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var source: Label
var caption: Control
var modal: Control
var signature=""
var matcher=RegEx.new()
var use_chips=false
var chip_surface=StyleBoxFlat.new()

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	alignment=FlowContainer.ALIGNMENT_CENTER
	add_theme_constant_override("h_separation",8)
	add_theme_constant_override("v_separation",4)
	matcher.compile("\\[\\s*([^]\\n]+?)\\s*\\]\\s*([^\\[\\n]+)")
	chip_surface.bg_color=Color("#1b1b1eea")
	chip_surface.border_width_bottom=1; chip_surface.border_color=Color("#af9c8c")
	chip_surface.content_margin_left=12; chip_surface.content_margin_right=12
	chip_surface.content_margin_top=4; chip_surface.content_margin_bottom=5
	chip_surface.set_corner_radius_all(2)
	source.mouse_filter=Control.MOUSE_FILTER_IGNORE
	size.x=840

func rebuild(value: String):
	signature=value; use_chips=false
	for child in get_children(): remove_child(child); child.queue_free()
	if value.is_empty(): return
	var parts=matcher.search_all(value)
	if parts.is_empty(): return
	# If a sentence sits outside a key/action pair, keep the authored label
	# intact rather than silently losing the first half or a whole extra line.
	var end=0
	for part in parts:
		if not value.substr(end,part.get_start()-end).strip_edges().is_empty(): return
		var line=part.get_string(1).strip_edges()+"　"+part.get_string(2).strip_edges()
		if FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>760: return
		end=part.get_end()
	if not value.substr(end).strip_edges().is_empty(): return
	use_chips=true
	for part in parts:
		var hint=part.get_string(2).strip_edges(); var key=part.get_string(1).strip_edges()
		var chip=UI.keycap(self,key,UI.infer(hint),hint)
		chip.text=key+"　"+hint; chip.custom_minimum_size=Vector2(76,38)
		chip.add_theme_stylebox_override("normal",chip_surface)
		chip.add_theme_color_override("font_color",Color("f0ebdf"))
		chip.expand_icon=false
		chip.add_theme_font_override("font",FONT); chip.add_theme_font_size_override("font_size",17)
		chip.add_theme_constant_override("icon_max_width",21)
		chip.mouse_filter=Control.MOUSE_FILTER_IGNORE; chip.focus_mode=Control.FOCUS_NONE

func _process(_delta):
	if not is_instance_valid(source): return
	var value=source.text
	if value!=signature: rebuild(value)
	var show_hint=not value.is_empty() and not (is_instance_valid(modal) and modal.visible)
	visible=show_hint and use_chips
	source.visible=show_hint and not use_chips
	if not show_hint: return
	var surface: Control=self if use_chips else source
	var height=get_minimum_size().y if use_chips else source.size.y
	if use_chips: size.y=height
	var x=(source.get_parent().size.x-surface.size.x)*.5
	var top=700.0 if use_chips else 690.0
	if use_chips: top=minf(top,748-height)
	# Passive dialogue can coexist with walking, ladders or key prompts.
	# Keep these usable above the real caption instead of behind its glass.
	if is_instance_valid(caption) and caption.is_visible_in_tree():
		var bounds=Rect2(Vector2(x,top),Vector2(surface.size.x,height))
		if bounds.intersects(caption.get_rect()): top=caption.position.y-height-12
	surface.position=Vector2(x,maxf(8,top))

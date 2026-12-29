extends RefCounted
## Optical UI only. Never start a viewport, take a GPU readback or register
## an observation from a thumbnail. Every surface borrows a sampled source.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const LIVE=Color("67e3cc")
const COLD=Color("82c9ff")
const HISTORY=Color("ffbe77")
const LOSS=Color("ff947e")
const FAINT=Color("a0b2c2")
const WELL=Color("0a1017")
const ICONS={
	"lens":"M7 15a19 19 0 1 0 34 18A19 19 0 1 0 7 15Z M6 19h22L21 6 M14 8l11 20h17 M42 19L31 39 M35 11L22 34H8 M16 40l-8-15 M27 42l-8-14",
	"camera":"M5 13l28-7 8 12-9 10-25-5z M26 9l6 12 7-6 M18 26l-4 9H5 M5 30v11 M35 25l7 5",
	"lost":"M5 6l38 36 M11 12H6v24h25 M20 12h9v9l13-7v20l-8-5",
	"wall":"M6 6h14v14H6z M28 6h14v14H28z M6 28h14v14H6z M28 28h14v14H28z",
	"single":"M6 8h36v32H6z M14 16h20v16H14z",
	"wide":"M6 18V7h12 M30 7h12v11 M42 30v11H30 M18 41H6V30",
	"compact":"M18 6v12H6 M42 18H30V6 M30 42V30h12 M6 30h12v12",
	"pause":"M17 10v28 M31 10v28",
	"play":"M15 9l24 15-24 15Z",
	"before":"M11 10v28 M37 10L16 24l21 14Z",
	"after":"M37 10v28 M11 10l21 14-21 14Z",
	"live":"M23.8 20a4 4 0 1 0 .4 8 4 4 0 1 0-.4-8 M16 15q-8 9 0 18 M32 15q8 9 0 18 M10 9q-14 15 0 30 M38 9q14 15 0 30",
	"check":"M8 24l10 10L40 13",
	"history":"M6 19A18 18 0 1 1 9 34 M5 8v12h12 M24 13v12l9 5",
	"pulse":"M4 25h9l6-15 9 28 6-13h10"
}
class Symbols:
	static var cache={}

	static func glyph(id: String) -> Texture2D:
		if not cache.has(id):
			var ink="white" if id in ["play","before","after"] else "none"
			var svg='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 48 48"><path d="%s" stroke="white" stroke-width="%s" fill="%s" stroke-linejoin="round" stroke-linecap="round"/></svg>'%[ICONS[id],5 if id=="pause" else 3,ink]
			var image=Image.new()
			image.load_svg_from_string(svg)
			cache[id]=ImageTexture.create_from_image(image)
		return cache[id]

static func command(parent: Control,key: String,caption: String,callback: Callable) -> Button:
	var b=Button.new()
	b.name="CCTV_"+key
	b.custom_minimum_size=Vector2(42,42)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.icon=Symbols.glyph(key)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",25)
	b.add_theme_constant_override("h_separation",6)
	b.add_theme_font_size_override("font_size",16)
	b.tooltip_text=caption; b.accessibility_name=caption
	for state in ["normal","hover","pressed","disabled"]:
		var color={"normal":Color("24323f"),"hover":Color("324b5c"),"pressed":Color("145568"),"disabled":Color("18232c")}[state]
		b.add_theme_stylebox_override(state,Glass.plate(color,12,6))
	b.add_theme_color_override("icon_disabled_color",Color("677888"))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func shared_shift(c) -> bool:
	# During a paired watch the assigned, rain-processed glass is the only
	# valid image. A raw preview must not show the other observer's clue.
	return not c.public.get("five_day",{}).get("world",{}).get("watch_link",{}).get("posts",{}).is_empty()

static func sample(c,key: String) -> Texture2D:
	if not c.public.cameras.has(key) or shared_shift(c) or not c.Household.camera_online(c.public,key): return null
	if not c.optical_samples.has(key) or not is_instance_valid(c.optical_views.get(key)): return null
	return c.optical_views[key].get_texture()

static func age(c,key: String) -> String:
	if not c.Household.camera_online(c.public,key): return "失联"
	if shared_shift(c): return "分岗中"
	if not c.optical_samples.has(key): return "接入中"
	var elapsed=maxi(0,int(float(c.public.total_time)-float(c.optical_samples[key])))
	return "刚刚" if elapsed<1 else "%d 秒前"%elapsed

# Kept separate from the main glass. A tile never stretches the original
# pixels, and an interrupted channel cannot retain an old preview.
class Preview extends PanelContainer:
	var image: TextureRect
	var standby: TextureRect
	func _init():
		name="OpticalPreview"
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel",Glass.plate(WELL,7))
		clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
		image=TextureRect.new()
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(image)
		standby=TextureRect.new()
		standby.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		standby.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		standby.mouse_filter=Control.MOUSE_FILTER_IGNORE
		standby.custom_minimum_size=Vector2(24,24)
		standby.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		standby.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		add_child(standby)

	func display(pixels: Texture2D,online: bool):
		if image.texture!=pixels: image.texture=pixels
		standby.visible=pixels==null
		if standby.visible:
			standby.texture=Symbols.glyph("camera" if online else "lost")
			standby.modulate=FAINT if online else LOSS

class Tile extends Button:
	var preview: Preview
	var title: Label
	var stamp: Label

	func setup(key: String,label: String,callback: Callable):
		name="Overview_"+key
		accessibility_name=label
		mouse_default_cursor_shape=CURSOR_POINTING_HAND
		size_flags_horizontal=SIZE_EXPAND_FILL
		size_flags_vertical=SIZE_EXPAND_FILL
		custom_minimum_size=Vector2(148,114)
		add_theme_stylebox_override("normal",Glass.plate(Color("1a2833"),12,5))
		add_theme_stylebox_override("hover",Glass.plate(Color("2a4958"),12,5))
		add_theme_stylebox_override("pressed",Glass.plate(Color("125054"),12,5))
		var content=VBoxContainer.new()
		content.mouse_filter=MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation",4)
		add_child(content)
		content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		content.offset_left=6; content.offset_right=-6
		content.offset_top=6; content.offset_bottom=-5
		preview=Preview.new()
		preview.size_flags_vertical=SIZE_EXPAND_FILL
		content.add_child(preview)
		var line=HBoxContainer.new()
		line.mouse_filter=MOUSE_FILTER_IGNORE
		content.add_child(line)
		title=Label.new(); title.text=label
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		title.size_flags_horizontal=SIZE_EXPAND_FILL
		stamp=Label.new()
		for part in [title,stamp]:
			part.mouse_filter=MOUSE_FILTER_IGNORE
			part.add_theme_font_size_override("font_size",16 if part==title else 14)
			line.add_child(part)
		pressed.connect(callback)

	func indicate(pixels: Texture2D,online: bool,sample_age: String):
		preview.display(pixels,online)
		if stamp.text==sample_age: return
		accessibility_description=sample_age+"，打开单路监控"
		stamp.text=sample_age
		stamp.add_theme_color_override("font_color",LIVE if online else LOSS)

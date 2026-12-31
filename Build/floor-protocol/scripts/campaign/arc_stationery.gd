extends Control
## Typesetting and touch surfaces shared by the sales folio and the phone.
## Each page is a fixed sheet inside the existing scrollable game panel.
const FontKit=preload("res://scripts/registry_skin.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const KeyFace=preload("res://scripts/campaign/arc_controls.gd")
const DESKTOP=Vector2(1104,650)
const POCKET=Vector2(420,524)
const Booth=preload("res://scripts/campaign/ride_turntable.gd")
const IDENTITY=preload("res://assets/dealership/identity.webp")
const INK=Color("0d1734")
const BLUE=Color("113ba9")
const NIGHT=Color("02091e")
const SUB=Color("485570")
const LINE=Color("cfd6e8")
const IVORY=Color("fcfcff")
const PURE=Color("ffffff")
const GOLD=Color("ffbf54")
const ERROR=Color("a03b27")
const STUDIO=preload("res://assets/dealership/studio.webp")
const HANDOVER=preload("res://assets/dealership/handover.webp")
var paper: Control
var mobile=false
var booth

func setup_sheet():
	name="ArcGallery"
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	custom_minimum_size.y=POCKET.y if mobile else DESKTOP.y
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(fit_sheet)
	paper=Control.new()
	paper.name="ArcPaper"
	paper.size=POCKET if mobile else DESKTOP
	paper.mouse_filter=Control.MOUSE_FILTER_PASS
	add_child(paper)
	fit_sheet()

func fit_sheet():
	if not paper or size.x<1.: return
	paper.scale=Vector2.ONE*minf(1.,size.x/paper.size.x)
	paper.position=Vector2(roundf((size.x-paper.size.x*paper.scale.x)*.5),0)
	custom_minimum_size.y=ceilf(paper.size.y*paper.scale.y)

func blank():
	for child in paper.get_children():
		if child==booth:
			booth.hide()
			continue
		paper.remove_child(child)
		child.queue_free()
	plate(Rect2(Vector2.ZERO,paper.size),IVORY,18 if mobile else 23)

static func finish(tint: Color,radius: int,border: Color=Color.TRANSPARENT) -> StyleBoxFlat:
	var skin=StyleBoxFlat.new()
	skin.bg_color=tint
	skin.set_corner_radius_all(radius)
	if border.a>0:
		skin.border_color=border; skin.set_border_width_all(1)
	return skin

func place(widget: Control,frame: Rect2,parent: Control=null):
	widget.position=frame.position; widget.size=frame.size
	widget.mouse_filter=Control.MOUSE_FILTER_IGNORE
	(parent if parent else paper).add_child(widget)

func plate(frame: Rect2,tint: Color,radius:=0,border:=Color.TRANSPARENT) -> Panel:
	var tile=Panel.new()
	tile.add_theme_stylebox_override("panel",finish(tint,radius,border))
	place(tile,frame)
	return tile

func caption(frame: Rect2,words: String,px: int,tint: Color=INK,align=HORIZONTAL_ALIGNMENT_LEFT,bold:=false) -> Label:
	var label=Label.new()
	FontKit.type(label,Glass.emphasis() if bold else FontKit.BODY,px,tint)
	label.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	label.add_theme_constant_override("outline_size",0)
	label.add_theme_constant_override("line_spacing",0)
	label.text=words
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment=align
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text=true
	place(label,frame)
	return label

func press(key: String,frame: Rect2,face: String,action: Callable,enabled:=true,selected:=false) -> Button:
	var b=KeyFace.new()
	b.name=key
	place(b,frame)
	b.setup(face,enabled,selected)
	b.add_theme_stylebox_override("focus",finish(Color.TRANSPARENT,11,Color("da8217")))
	b.pressed.connect(action)
	return b

func image(frame: Rect2,art: Texture2D,fit:=false,parent: Control=null) -> TextureRect:
	var texture=TextureRect.new(); texture.texture=art
	texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fit else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	place(texture,frame,parent)
	return texture

func photograph(frame: Rect2,sku: String,coat: Dictionary):
	# This private stage never borrows a floor model, even when a guest
	# is browsing. Keep the camera angle when changing paint or terms.
	image(frame,STUDIO)
	var model=Catalog.model(sku)
	if is_instance_valid(booth) and booth.model!=model:
		paper.remove_child(booth)
		booth.queue_free()
		booth=null
	if not is_instance_valid(booth):
		booth=Booth.new()
		paper.add_child(booth)
		booth.setup(model,coat)
		booth.custom_minimum_size.y=0
	else:
		booth.show()
		paper.move_child(booth,-1)
		booth.set_coat(coat)
	booth.position=frame.position+frame.size*Vector2(.055,.071)
	booth.size=frame.size*Vector2(.89,.86)

func mark(frame: Rect2):
	var logo=AtlasTexture.new()
	logo.atlas=IDENTITY
	logo.region=Rect2(26,84,741,136)
	image(frame,logo,true)

func pair(frame: Rect2,name_text: String,value: String,px: int=17,ink:=INK):
	caption(frame,name_text,px,SUB)
	caption(Rect2(frame.position+Vector2(frame.size.x*.24,0),Vector2(frame.size.x*.76,frame.size.y)),value,px,ink,HORIZONTAL_ALIGNMENT_RIGHT,true)

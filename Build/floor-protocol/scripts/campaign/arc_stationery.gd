extends Control
## Typesetting and touch surfaces shared by the sales folio and the phone.
## Each page is a fixed sheet inside the existing scrollable game panel.
const FontKit=preload("res://scripts/registry_skin.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const KeyFace=preload("res://scripts/campaign/arc_controls.gd")
const DESKTOP=Vector2(1104,650)
const POCKET=Vector2(420,524)
const INK=Color("122f30")
const JADE=Color("125b51")
const FOREST=Color("103f3a")
const SUB=Color("536863")
const LINE=Color("d2dcd3")
const IVORY=Color("f8f7f2")
const PURE=Color("ffffff")
const GOLD=Color("f3ce92")
const ERROR=Color("a03b27")
const STUDIO=preload("res://assets/dealership/studio.webp")
const HANDOVER=preload("res://assets/dealership/handover.webp")
var paper: Control
var mobile=false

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
	b.add_theme_stylebox_override("focus",finish(Color.TRANSPARENT,11,Color("b29868")))
	b.pressed.connect(action)
	return b

func image(frame: Rect2,art: Texture2D,fit:=false,parent: Control=null) -> TextureRect:
	var texture=TextureRect.new(); texture.texture=art
	texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fit else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	place(texture,frame,parent)
	return texture

func photograph(frame: Rect2,sku: String):
	# Coachwork photographs are optional, locally supplied transparent
	# cut-outs; the public project contains the empty lake studio only.
	var art=Catalog.photo(sku)
	if sku in Catalog.FLOORS[0]:
		image(frame,art)
		return
	image(frame,STUDIO)
	if not art: return
	plate(Rect2(frame.position+frame.size*Vector2(.205,.762),frame.size*Vector2(.59,.066)),Color("1e261d24"),24)
	image(Rect2(frame.position+frame.size*Vector2(.08,.003),frame.size*Vector2(.84,1.)),art,true)

func mark(at: Vector2):
	var logo=Control.new()
	place(logo,Rect2(at,Vector2(56,32)))
	logo.draw.connect(func():
		var arc=PackedVector2Array()
		for i in 29:
			var t=i/28.
			arc.append(Vector2(2.+52.*t,25.-14.3*sin(t*PI)))
		logo.draw_polyline(arc,IVORY,2.8,true)
		logo.draw_line(Vector2(12,25),Vector2(44,25),GOLD,1.5,true)
		logo.draw_circle(Vector2(40.5,6.3),3.85,GOLD,true,-1.,true))

func pair(frame: Rect2,name_text: String,value: String,px: int=17,ink:=INK):
	caption(frame,name_text,px,SUB)
	caption(Rect2(frame.position+Vector2(frame.size.x*.24,0),Vector2(frame.size.x*.76,frame.size.y)),value,px,ink,HORIZONTAL_ALIGNMENT_RIGHT,true)

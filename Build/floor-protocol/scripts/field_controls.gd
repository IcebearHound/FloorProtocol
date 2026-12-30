extends RefCounted
## Shared empty hardware. Glyphs, pad mappings and progress are always
## painted by the input owner, never baked into the texture.
const PARTS=preload("res://assets/fieldwork/terminal_controls.png")
const HOUSING=preload("res://assets/fieldwork/terminal_housing.png")
const LAMPS=preload("res://assets/fieldwork/terminal_lamps.png")
const IVORY=Vector2(314,314)
const GRAPHITE=Vector2(940,314)
const ROTOR=Vector2(314,934)
const LENS=Vector2(936,933)
static var bezel: StyleBoxTexture

# The same nine-slice fits both repair banks and the variable-height HUD.
# Margins belong to the existing layout, not to the optical rim.
static func panel() -> StyleBoxTexture:
	if not bezel:
		bezel=StyleBoxTexture.new()
		bezel.texture=HOUSING
		var ratio=HOUSING.get_size()/Vector2(2172,724)
		bezel.region_rect=Rect2(Vector2(10,69)*ratio,Vector2(2156,582)*ratio)
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: bezel.set_texture_margin(side,25.)
		bezel.set_content_margin_all(0.)
	return bezel

static func part(canvas: CanvasItem,center: Vector2,size: float,pick: Vector2,tint:=Color.WHITE):
	var scale=PARTS.get_size()/1254.
	var source=Rect2((pick-Vector2.ONE*288.)*scale,Vector2.ONE*576.*scale)
	var target=Rect2(center-Vector2.ONE*size*.5,Vector2.ONE*size)
	canvas.draw_texture_rect_region(PARTS,target,source,tint)

static func key(canvas: CanvasItem,center: Vector2,size: float,lit: bool,light: Color):
	part(canvas,center,size,IVORY if lit else GRAPHITE,light if lit else Color.WHITE)

static func lens(canvas: CanvasItem,center: Vector2,radius: float,color: Color):
	part(canvas,center,radius*2.40,LENS,color.darkened(.36))

static func lamp(canvas: CanvasItem,center: Vector2,radius: float,done: bool):
	var tile=LAMPS.get_size().y
	var source=Rect2(tile if done else 0.,0.,tile,tile)
	var half=Vector2.ONE*radius*1.20
	canvas.draw_texture_rect_region(LAMPS,Rect2(center-half,half*2.),source)

static func rotary(canvas: CanvasItem,center: Vector2,turns: int):
	# Only the index turns. The value and the four detents stay upright.
	canvas.draw_set_transform(center,turns*PI*.5)
	part(canvas,Vector2.ZERO,54.,ROTOR)
	canvas.draw_set_transform(Vector2.ZERO)

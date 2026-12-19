extends TextureProgressBar
## A status glyph plus an honest continuous scale. Empty track, depleted
## health and unavailable stamina remain visually distinct on light scenery.
const Registry=preload("res://scripts/registry_skin.gd")
const COLORS={"health":Color("#eee8de"),"hunger":Color("#d5ab83"),"hydration":Color("#a1b5c9"),"stamina":Color("#c9c5c0")}
const TRACK=Rect2(58,12,136,4)
const STATUS_MARK=Rect2(17,3.5,20,20)
const STATUS_INK=Color("#e8e3db")
# State marks deliberately do not share action identifiers or input handlers.
const STATUS_PATHS={
	"health":'<path d="M10 17s-7-3.7-7-8.2C3 5.1 7.4 3.2 10 6.4c2.6-3.2 7-1.3 7 2.4 0 4.5-7 8.2-7 8.2Z"/><path d="M6.7 10.5h1.4l1.2-2 1.4 3.8 1.1-1.8h1.5"/>',
	"hunger":'<circle cx="8.2" cy="10" r="5.2"/><path d="M6 10.8a2.4 2.4 0 0 1 2.2-3.1m7-4.2v5.7m2.8-5.7v3.6a2.8 2.8 0 0 1-2.8 2.8v6.6"/>',
	"hydration":'<path d="M10 2.9c-1.8 2.7-5 5.4-5 9a5 5 0 0 0 10 0c0-3.6-3.2-6.3-5-9Z"/><path d="M8 12.7c.1.9.5 1.4 1.3 1.6"/>',
	"low":'<circle cx="13.4" cy="4.1" r="1.95"/><path d="M13 8.3 9 6.8 4.4 12l7.5.7-3.4 4h4.4M10.1 10.3l3.6.2 3.4-2.9M5 12.5l-.8 3.7-2.1.8"/>',
	"stamina":'<path d="M3.2 5.5 6 4.6l2.6 4.8 2.4-.7 4 3 2.4.6.2 2.9H3.3l-1-3.1.9-6.6Z"/><path d="M3.2 12.5h4.1m2-2 1-.4m.8 1.5 1-.4M3.3 17.1h13.9"/>',
}
static var status_textures: Dictionary={}
var kind="health"
var status_glyph: Texture2D
var animation_time=0.0
var damage_flash=false
var previous_ratio=-1.0
var rearm=0.0
var low=false
func set_low_stance(next: bool):
	if low==next: return
	low=next
	status_glyph=_status_texture("low" if low else kind)
	queue_redraw()

var rhythm=0
func set_rhythm(next: int):
	if rhythm==next: return
	rhythm=next; queue_redraw()

func set_rearm(next: float):
	if rearm==next: return
	rearm=next; queue_redraw()

func configure():
	status_glyph=_status_texture(kind)
	value_changed.connect(_value_changed); changed.connect(queue_redraw)
	set_process(false)

static func _status_texture(key: String) -> Texture2D:
	if not status_textures.has(key):
		# Rasterize each authored mark once at 3×; both renderers use the same atlas-free data.
		var svg='<svg xmlns="http://www.w3.org/2000/svg" width="60" height="60" viewBox="0 0 20 20"><g fill="none" stroke="#fff" stroke-width="1.45" stroke-linecap="round" stroke-linejoin="round">'+STATUS_PATHS[key]+'</g></svg>'
		var image=Image.new()
		if image.load_svg_from_string(svg)!=OK:
			push_error("Cannot rasterize status glyph: "+key)
			return null
		status_textures[key]=ImageTexture.create_from_image(image)
	return status_textures[key] as Texture2D

func _value_changed(_amount: float):
	if kind=="health" and previous_ratio>=0 and is_visible_in_tree() and absf(ratio-previous_ratio)>.005:
		damage_flash=ratio<previous_ratio; animation_time=.25; set_process(true)
	previous_ratio=ratio; queue_redraw()
func _process(delta: float):
	animation_time=maxf(0.0,animation_time-delta) if is_visible_in_tree() else 0.0
	queue_redraw()
	if animation_time<=0: set_process(false)
func _draw():
	var pigment: Color=COLORS[kind]
	var need=kind in ["hunger","hydration"]
	var low_need=need and value<preload("res://scripts/campaign/nutrition_rules.gd").LOW_THRESHOLD
	if low_need or kind=="health" and ratio<=.25 or animation_time>0 and damage_flash: pigment=Registry.RED
	elif animation_time>0: pigment=Color.WHITE
	draw_rect(Rect2(Vector2.ZERO,size),Color("#131417c9"))
	if rearm>0.0: pigment=Color("ee9d70")
	elif rhythm>0:
		pigment=Color("8adebf") if rhythm>1 else Color("efc69c")
		for n in rhythm:
			var at=Vector2(39+n*7,14)
			draw_polyline(PackedVector2Array([at+Vector2(0,-4),at+Vector2(4,0),at+Vector2(0,4)]),pigment,1.65,true)
	var track=Rect2(34,12,39,4) if need else TRACK
	var mark=Rect2(7,3.5,20,20) if need else STATUS_MARK
	if low:
		var quiet=Color("9dd8d6")
		draw_texture_rect(status_glyph,mark.grow(2.),false,quiet)
		draw_line(Vector2(39,7),Vector2(48,7),quiet,1.5)
		draw_polyline(PackedVector2Array([Vector2(39,13),Vector2(43.5,17),Vector2(48,13)]),quiet,1.8,true)
	elif status_glyph: draw_texture_rect(status_glyph,mark,false,pigment if need or rearm>0.0 else STATUS_INK)
	draw_rect(track,Color("#575456"))
	if ratio>0: draw_rect(Rect2(track.position,Vector2(track.size.x*ratio,track.size.y)),pigment)
	if rearm>0.0:
		draw_rect(Rect2(TRACK.position.x+TRACK.size.x*rearm-1,8,2,12),Color("ffcb96"))
	draw_string(Registry.INDEX,Vector2(size.x-42,20),str(roundi(value)),HORIZONTAL_ALIGNMENT_RIGHT,32,17,pigment)

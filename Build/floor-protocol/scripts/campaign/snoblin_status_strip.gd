extends TextureProgressBar
## A status glyph plus an honest continuous scale. Empty track, depleted
## health and unavailable stamina remain visually distinct on light scenery.
const Registry=preload("res://scripts/registry_skin.gd")
const Ink=preload("res://scripts/campaign/field_ink.gd")
const Low=preload("res://scripts/campaign/nutrition_rules.gd").LOW_THRESHOLD
const COLORS={"health":Color("fff1dc"),"hunger":Color("ffcb91"),"hydration":Color("a8dbf2"),"stamina":Color("e2ded5")}
const NAMES={"health":"生命","hunger":"饱食","hydration":"水分"}
const LAYOUT={
	"health":Rect2(50,800,66,66),
	"hunger":Rect2(129,800,76,32),
	"hydration":Rect2(216,800,76,32),
	"stamina":Rect2(129,837,163,29),
}
const TRACK=Rect2(41,12,86,5)
const SIGNAL=Color("ff795d")
const MINT=Color("91e7ce")
# State marks deliberately do not share action identifiers or input handlers.
const STATUS_PATHS={
	"health":'<path d="M10 17s-7-3.7-7-8.2C3 5.1 7.4 3.2 10 6.4c2.6-3.2 7-1.3 7 2.4 0 4.5-7 8.2-7 8.2Z"/><path d="M6.7 10.5h1.4l1.2-2 1.4 3.8 1.1-1.8h1.5"/>',
	"hunger":'<circle cx="8.2" cy="10" r="5.2"/><path d="M6 10.8a2.4 2.4 0 0 1 2.2-3.1m7-4.2v5.7m2.8-5.7v3.6a2.8 2.8 0 0 1-2.8 2.8v6.6"/>',
	"hydration":'<path d="M10 2.9c-1.8 2.7-5 5.4-5 9a5 5 0 0 0 10 0c0-3.6-3.2-6.3-5-9Z"/><path d="M8 12.7c.1.9.5 1.4 1.3 1.6"/>',
	"low":'<circle cx="13.4" cy="4.1" r="1.95"/><path d="M13 8.3 9 6.8 4.4 12l7.5.7-3.4 4h4.4M10.1 10.3l3.6.2 3.4-2.9M5 12.5l-.8 3.7-2.1.8"/>',
	"lungs":'<path d="M10 2.2v5.3M10 7.5 6 11m4-3.5 4 3.5M7.8 6.3C6.8 4 5.2 6.6 3.9 9c-1.4 2.6-2.4 7-1.5 8.1.9.9 3.7-.5 5.9-1.9l.1-3.1M12.2 6.3c1-2.3 2.6.3 3.9 2.7 1.4 2.6 2.4 7 1.5 8.1-.9.9-3.7-.5-5.9-1.9l-.1-3.1"/>',
	"stamina":'<path d="M3.2 5.5 6 4.6l2.6 4.8 2.4-.7 4 3 2.4.6.2 2.9H3.3l-1-3.1.9-6.6Z"/><path d="M3.2 12.5h4.1m2-2 1-.4m.8 1.5 1-.4M3.3 17.1h13.9"/>',
}
static var status_textures: Dictionary={}
var kind="health"
var status_glyph: Texture2D
var animation_time=0.0
var damage_flash=false
var previous_ratio=-1.0
var changed_from=0.
var running=false
var energy=0
func set_energy(seconds: int):
	if energy==seconds: return
	energy=seconds; queue_redraw()

func set_run(next: bool):
	if running==next: return
	running=next; queue_redraw()

var reserve=0.0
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

func set_reserve(next: float):
	if reserve==next: return
	reserve=next; queue_redraw()

func set_rearm(next: float):
	if rearm==next: return
	# Positive confirmation is a single wash on the meter, not a toast.
	if next==0. and rearm>0. and previous_ratio>=0. and ratio+.001>=rearm and is_visible_in_tree():
		animation_time=.63
		set_process(true)
	rearm=next; queue_redraw()

func configure():
	status_glyph=_status_texture(kind)
	value_changed.connect(_value_changed); changed.connect(queue_redraw)
	visibility_changed.connect(_reset_trail)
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

func _reset_trail():
	# Never animate a previous session's final sample on entering a room.
	previous_ratio=-1.; animation_time=0.; set_process(false)
	queue_redraw()

func _value_changed(_amount: float):
	if kind!="stamina" and previous_ratio>=0. and is_visible_in_tree():
		var loss=ratio<previous_ratio
		# Food and water drain continuously. Only a discrete change earns
		# an afterimage; neither walking nor a held key predicts a gain.
		if absf(ratio-previous_ratio)>(.004 if kind=="health" else .025):
			if animation_time<.4 or loss!=damage_flash: changed_from=previous_ratio
			damage_flash=loss
			animation_time=1.05
			set_process(true)
	previous_ratio=ratio; queue_redraw()

func _process(delta: float):
	animation_time=maxf(0.,animation_time-delta)
	queue_redraw()
	if animation_time<=0: set_process(false)

func _draw():
	if kind=="stamina":
		draw_stride()
		return
	if previous_ratio<0.: previous_ratio=ratio
	var health=kind=="health"
	var low_value=ratio<=.35 if health else value<Low
	var tone=SIGNAL if low_value else COLORS[kind]
	var at=Vector2(33,33) if health else Vector2(16,16)
	var radius=29. if health else 14.
	var weight=3.7 if health else 2.3
	var span=TAU-.52
	var begin=PI*.5+.26
	if health: Ink.corner(self,Rect2(-50,-72,401,172),true)
	draw_arc(at,radius,begin,begin+span,50,Color("071013bd"),weight+3.,true)
	draw_arc(at,radius,begin,begin+span,50,Color("666560"),weight,true)
	if ratio>0.: draw_arc(at,radius,begin,begin+ratio*span,50,tone,weight,true)
	if animation_time>0.:
		var before=lerpf(ratio,changed_from,smoothstep(.1,.8,animation_time))
		var ghost=Color(SIGNAL if damage_flash else MINT,smoothstep(.1,.48,animation_time))
		draw_arc(at,radius,begin+minf(ratio,before)*span,begin+maxf(ratio,before)*span,36,Color(ghost,ghost.a*.62),weight*.69,true)
		tone=tone.lerp(ghost,ghost.a*.74)
	if low_value:
		draw_colored_polygon(PackedVector2Array([at+Vector2(-4,radius+2),at+Vector2(0,radius-5),at+Vector2(4,radius+2)]),SIGNAL)
	var text=str(roundi(value))
	var line=NAMES[kind]+" %s / %d"%[text,max_value]
	if accessibility_name!=line: accessibility_name=line
	draw_texture_rect(status_glyph,Rect2(21,10,24,24) if health else Rect2(5,5,22,22),false,tone)
	numeral(Vector2(8,50) if health else Vector2(32,23),text,50 if health else 42,20 if health else 18,tone)

func draw_stride():
	var tone=COLORS.stamina
	if low: tone=Color("a9dfde")
	elif rearm>0. or ratio<=.01 or ratio<=reserve: tone=SIGNAL
	elif animation_time>0.: tone=COLORS.stamina.lerp(MINT,smoothstep(0.,.26,animation_time))
	elif rhythm>1: tone=MINT
	elif running: tone=COLORS.hunger
	var emblem=_status_texture("lungs") if rearm>0. and not low else status_glyph
	draw_texture_rect(emblem,Rect2(0,1,26,26),false,tone)
	if low:
		draw_line(Vector2(26,8),Vector2(35,8),tone,1.5)
		draw_polyline(PackedVector2Array([Vector2(26,14),Vector2(30.5,18),Vector2(35,14)]),tone,1.8,true)
	else:
		var marks=2 if animation_time>0. or rearm>0. else rhythm
		for n in marks:
			var at=Vector2(26+n*6,14)
			var bright=tone
			if rearm>0. and ratio/rearm<float(n+1)/3.: bright=Color("91827b")
			draw_polyline(PackedVector2Array([at+Vector2(0,-4),at+Vector2(4,0),at+Vector2(0,4)]),bright,1.65,true)
	draw_rect(TRACK.grow(1),Color("0a1017"))
	draw_rect(TRACK,Color("595753"))
	if rearm>0.:
		var edge=TRACK.position.x+TRACK.size.x*rearm
		draw_rect(Rect2(TRACK.position.x,10,edge-TRACK.position.x,9),Color("4b2621"))
		for x in range(ceili(TRACK.position.x+3),floori(edge),4):
			draw_line(Vector2(x-2,17),Vector2(x,12),Color("9f5942"),1.5)
	elif reserve>0.:
		var x=roundf(TRACK.position.x+TRACK.size.x*reserve)
		draw_colored_polygon(PackedVector2Array([Vector2(x-3,6),Vector2(x+3,6),Vector2(x,10)]),Color("ffbd82"))
	if ratio>0: draw_rect(Rect2(TRACK.position,Vector2(TRACK.size.x*ratio,TRACK.size.y)),tone)
	if rearm>0.:
		draw_rect(Rect2(TRACK.position.x+TRACK.size.x*rearm-1,8,2,13),Color("ffddb3"))
	numeral(Vector2(131,21),str(roundi(value)),31,18,tone,HORIZONTAL_ALIGNMENT_RIGHT)
	if energy>0:
		var gold=Color("ffcc64")
		draw_colored_polygon(PackedVector2Array([Vector2(176,4),Vector2(184,4),Vector2(179,12),Vector2(184,12),Vector2(172,25),Vector2(175,16),Vector2(170,16)]),gold)
		numeral(Vector2(187,21),"%ds"%energy,32,17,gold)

func numeral(at: Vector2,text: String,width: int,pt: int,tone: Color,align=HORIZONTAL_ALIGNMENT_CENTER):
	draw_string_outline(Registry.INDEX,at,text,align,width,pt,4,Color("081114b8"))
	draw_string(Registry.INDEX,at,text,align,width,pt,tone)

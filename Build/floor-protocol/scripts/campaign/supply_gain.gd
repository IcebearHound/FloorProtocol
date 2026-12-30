extends Control
## Successful use is a local readout next to the gauges. The authority
## measures the change, including clipping; the client never predicts a spend.
const Registry=preload("res://scripts/registry_skin.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const PREFIX="supply_gain/"
const MINT=Color("96dac6")
var texture: Texture2D
var title=""
var gain=""
var remaining=0.
var tap=false
var fruit=-1

static func readings(data: Dictionary,player,item: String) -> Dictionary:
	if Catalog.Food.DEFINITIONS.has(item):
		var n=data.get("nutrition",{}).get(str(player.peer_id),{})
		if n.is_empty(): return {}
		var values={"饱食":n.hunger,"水分":n.hydration}
		if Catalog.Food.DEFINITIONS[item].has("boost"): values["回体加速"]=n.get("energy_left",0.)
		return values
	if item=="battery": return {"备用电":data.power}
	if Catalog.DEFINITIONS.get(item,{}).has("heal"): return {"生命":player.health}
	return {}

static func change(before: Dictionary,after: Dictionary) -> String:
	var result=[]
	for key in before:
		if after[key]<=before[key]: continue
		var amount=roundi(after[key])-roundi(before[key])
		if key=="回体加速": result.append("回体加速 %d秒"%amount)
		else: result.append(key+(" +%d"%amount if amount>0 else " +<1"))
	return ("  " if after.has("回体加速") else "    ").join(result)

func _ready():
	name="SupplyGain"
	mouse_filter=MOUSE_FILTER_IGNORE
	position=Vector2(52,711); size=Vector2(242,58)
	hide()

func start(item: String,text: String):
	var board=preload("res://scripts/campaign/still_life.gd")
	fruit=board.TARGETS.find(item)
	tap=item=="dispenser"
	title=board.NAMES[fruit] if fruit>=0 else "饮水机" if tap else Catalog.title(item)
	texture=null if fruit>=0 else preload("res://scripts/campaign/snoblin_status_strip.gd")._status_texture("hydration") if tap else Catalog.ui_icon(item)
	gain=text
	accessibility_name=title+("    " if tap else " −1    ")+gain
	remaining=1.85
	queue_redraw()

func present(delta: float,allowed: bool):
	if remaining<=0.: return
	remaining=maxf(0.,remaining-delta)
	visible=allowed and remaining>0.
	modulate.a=smoothstep(0.,.28,remaining)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("101d1ef2"))
	draw_rect(Rect2(0,0,3,size.y),MINT)
	if fruit>=0:
		var skin=preload("res://scripts/campaign/still_life.gd").CHEEK[fruit]
		draw_line(Vector2(31,21),Vector2(27,11),Registry.WARM,2.2,true)
		draw_colored_polygon(PackedVector2Array([Vector2(31,17),Vector2(35,10),Vector2(44,9),Vector2(41,15)]),MINT)
		for x in [26,36]:
			draw_circle(Vector2(x,30),12.,skin,true,-1.,true)
			draw_circle(Vector2(x,36),9.,skin,true,-1.,true)
		draw_arc(Vector2(27,32),9.,3.3,4.5,8,Registry.INK,2.,true)
	elif texture: draw_texture_rect(texture,Rect2(8,6,46,46),false)
	draw_string(Registry.BODY,Vector2(60,23),title,HORIZONTAL_ALIGNMENT_LEFT,140,17,Registry.INK)
	if not tap: draw_string(Registry.INDEX,Vector2(203,23),"−1",HORIZONTAL_ALIGNMENT_RIGHT,26,18,Registry.WARM)
	draw_string(Registry.BODY,Vector2(60,46),gain,HORIZONTAL_ALIGNMENT_LEFT,180,16,MINT)

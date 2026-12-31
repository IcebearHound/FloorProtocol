extends Control
## Advertise one exact personal ration only when a need is low. The host
## rechecks that same item; a late packet must never pick a substitute.
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Registry=preload("res://scripts/registry_skin.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Strip=preload("res://scripts/campaign/snoblin_status_strip.gd")
const Rubber=preload("res://assets/fieldwork/vulcanite.png")
const HOLD_INK=Color("ffc388")
var art: Texture2D
var condition=""
var label=""
var gain_food=0
var gain_water=0
var gain_seconds=0
var pack_hint=false
const ALERT=20.0
const HOLD=.65
var held=""
var elapsed=0.0
var item=""
var need=""
var detail=""
var urgent=false

func _ready():
	name="FieldRation"; mouse_filter=Control.MOUSE_FILTER_IGNORE
	position=Vector2(52,686); size=Vector2(242,83)
	hide()

static func low(view: Dictionary,id: int) -> String:
	if view.get("stage","")!="home": return ""
	var n=Nutrition.state(view,id)
	if minf(n.hydration,n.hunger)>ALERT: return ""
	return "hydration" if n.hydration<=n.hunger else "hunger"

static func held_back(view: Dictionary,people: int,key: String) -> bool:
	if key not in ["water","bread"]: return false
	var f=view.get("five_day",{}); var world=f.get("world",{})
	var stored=int(world.get("reserve",{}).get("goods",{}).get(key,0))
	# The night list requires two per person. Later, do not spend the
	# last possible bedside bottle by shortcut if care is still pending.
	if f.get("event","")=="D4-02" and f.done.has("water" if key=="water" else "food"):
		# A saved bag cannot refill the case while its resident is away.
		# Keep ignoring freight until someone actually brings it back.
		return Physical.field_stock(view,key,false)+stored<=people*2
	var total=int(view.supplies.get(key,0))+stored
	if key=="water" and f.get("event","") in ["D5-04","D5-05","D5-06","D5-07"] and not f.done.has("comfort"):
		return total<=1 and not world.get("medical_care",{}).get("water_reserved",false)
	return false

static func choose(view: Dictionary,id: int,people: int) -> String:
	var primary=low(view,id)
	if primary.is_empty(): return ""
	var other="hunger" if primary=="hydration" else "hydration"
	var n=Nutrition.state(view,id); var owned=Physical.owned(view,id)
	var best=""; var score=0.0
	for key in Nutrition.FOODS:
		var food=Nutrition.FOODS[key]
		if food[primary]<=0 or int(owned.get(key,0))<=0 or held_back(view,people,key): continue
		if not Nutrition.useful(n,key): continue
		var value=float(food[primary])
		if n[other]<=ALERT: value+=minf(food[other],35.0)
		if value>score: score=value; best=key
	return best

static func free_hands(c,p,view: Dictionary) -> bool:
	if not Physical.live(p) or p.inventory.busy(p) or p.inventory.bag_open or p.monitor or p.lift_riding or p.revive_target!=0: return false
	if p.inventory.equipped in ["window_boards","repair_pliers","well_bypass","powerbank","care_kit","care_dressing","care_water","dirty_canvas"]: return false
	if c.Household.carrying(view,p.peer_id) or p.carrying_cargo() or c.nutrition_view.effects.has(p.peer_id): return false
	var f=view.get("five_day",{})
	if f.get("event","")=="D5-06" or c.five_day.preparation.reserve.packing.active() and p.local: return false
	for job in f.get("holds",{}).values():
		if int(job.get("actor",0))==p.peer_id: return false
	return true

func cancel():
	held=""; elapsed=0.0
	queue_redraw()

func available(c) -> bool:
	var p=c.game.local_player
	return c.active and not c.paused and not c.failure and not c.game.ui_block and c.game.pointer.gameplay() and c.actions.talking.is_empty() and not c.life_view.sleeping and not c.game.speech.is_open() and not c.survival.close_call.visible and free_hands(c,p,c.public)

func input(c,e: InputEvent) -> bool:
	if not e is InputEventKey or e.echo or (e.physical_keycode if e.physical_keycode else e.keycode)!=KEY_N: return false
	if not e.pressed: cancel(); return false
	if not visible or item.is_empty() or not available(c): return false
	held=item; elapsed=0.0
	return true

func tick(c,delta: float):
	if held.is_empty(): return
	if not Input.is_physical_key_pressed(KEY_N) or not available(c) or Input.is_physical_key_pressed(KEY_E) or choose(c.public,c.game.local_player.peer_id,c.game.players.size())!=held:
		cancel(); return
	elapsed+=delta; queue_redraw()
	if elapsed>=HOLD:
		var selected=held; cancel()
		c.request("field_ration",selected)

func present(c,p,shown: bool):
	var primary=low(c.public,p.peer_id) if shown else ""
	if primary.is_empty() or not available(c):
		if not held.is_empty(): cancel()
		hide(); return
	var n=Nutrition.state(c.public,p.peer_id)
	var selected=choose(c.public,p.peer_id,c.game.players.size())
	var critical=float(n[primary])<Nutrition.LOW_THRESHOLD
	var note="低于 10 会影响奔跑" if not critical else "体力受限" if n[primary]>0 else "生命流失"
	var title="缺水" if primary=="hydration" else "饥饿"
	var action=""
	var pack=false
	var food=0; var water=0; var seconds=0
	if not selected.is_empty():
		var portion=Nutrition.FOODS[selected]
		if n.get("energy_left",0.)<=0.: seconds=int(portion.get("boost",0))
		action="喝瓶装水" if selected=="water" else ("吃" if Catalog.Food.verb(selected)==&"eat" else "喝")+portion.name
		# Use the same rounded gauge difference as the confirmed receipt.
		food=roundi(minf(100,n.hunger+portion.hunger))-roundi(n.hunger)
		water=roundi(minf(100,n.hydration+portion.hydration))-roundi(n.hydration)
	else:
		var target="water" if primary=="hydration" else "bread"
		var stock=c.public.get("five_day",{}).get("world",{}).get("reserve",{}).get("goods",{})
		if int(stock.get(target,0))>0:
			action="一楼储备柜   %s ×%d"%["水" if target=="water" else "面包",int(stock[target])]
		elif int(Physical.owned(c.public,p.peer_id).get(target,0))>0:
			action="查看预留物资"; pack=true
		elif primary=="hydration": action="寻找饮水机"
		else: action="查看背包"; pack=true
	if selected!=item or title!=need or critical!=urgent or note!=detail or action!=label or food!=gain_food or water!=gain_water or seconds!=gain_seconds:
		need=title; condition=primary; item=selected; urgent=critical; detail=note
		label=action; gain_food=food; gain_water=water; gain_seconds=seconds; pack_hint=pack
		art=Catalog.ui_icon(item) if not item.is_empty() else null
		accessibility_name=need+"，"+detail+"。"+("按住 N " if art else "B " if pack_hint else "")+label
		if gain_food>0: accessibility_name+="，饱食 +%d"%gain_food
		if gain_water>0: accessibility_name+="，水分 +%d"%gain_water
		if gain_seconds>0: accessibility_name+="，体力恢复加速 %d 秒"%gain_seconds
		queue_redraw()
	show()

func benefit(x: float,key: String,points: int):
	var tint=Strip.COLORS[key].lightened(.19)
	draw_texture_rect(Strip._status_texture(key),Rect2(x,55,21,21),false,tint)
	draw_string(Registry.INDEX,Vector2(x+23,72),"+%d"%points,HORIZONTAL_ALIGNMENT_LEFT,-1,17,tint)

func _draw():
	var accent=Registry.RED if urgent else Registry.WARM
	draw_rect(Rect2(Vector2.ZERO,size),Color("101619ee"))
	draw_texture_rect_region(Rubber,Rect2(0,0,size.x,27),Rect2(41,20,477,54),Color(.7,.7,.7,.5))
	draw_rect(Rect2(0,0,3,27),accent)
	draw_texture_rect(Strip._status_texture(condition),Rect2(8,3,21,21),false,accent)
	draw_string(Registry.BODY,Vector2(32,19),need,HORIZONTAL_ALIGNMENT_LEFT,-1,16,accent)
	draw_string(Registry.BODY,Vector2(77,19),detail,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Registry.INK)
	if item.is_empty():
		var ink=Registry.WARM
		var at=Vector2(16,40)
		if pack_hint:
			draw_rect(Rect2(at,Vector2(31,31)),Registry.MUTED,false)
			draw_string(Registry.BODY,at+Vector2(0,22),"B",HORIZONTAL_ALIGNMENT_CENTER,31,17,Registry.INK)
		else:
			draw_arc(at+Vector2(12,12),10,0.,TAU,28,ink,2.,true)
			draw_line(at+Vector2(19,19),at+Vector2(27,27),ink,3.,true)
		draw_string(Registry.BODY,Vector2(60,62),label,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Registry.INK)
		return
	if art: draw_texture_rect(art,Rect2(7,30,50,50),false)
	draw_string(Registry.BODY,Vector2(61,50),label,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Registry.INK)
	if gain_food>0: benefit(58,"hunger",gain_food)
	if gain_water>0: benefit(118 if gain_food>0 else 58,"hydration",gain_water)
	if gain_seconds>0: draw_string(Registry.BODY,Vector2(116,72),"回体 %ds"%gain_seconds,HORIZONTAL_ALIGNMENT_LEFT,70,15,HOLD_INK)
	var center=Vector2(211,55)
	var down=not held.is_empty()
	draw_circle(center,22,HOLD_INK if down else Color("1c2426"),true,-1,true)
	draw_arc(center,24,-PI/2,1.5*PI,56,Registry.MUTED,1.4,true)
	if down: draw_arc(center,24,-PI/2,-PI/2+TAU*minf(1.,elapsed/HOLD),56,HOLD_INK,4.,true)
	var text=Color("1e1612") if down else HOLD_INK
	draw_string(Registry.BODY,center+Vector2(-20,-1),"N",HORIZONTAL_ALIGNMENT_CENTER,40,18,text)
	draw_string(Registry.BODY,center+Vector2(-20,14),"按住",HORIZONTAL_ALIGNMENT_CENTER,40,14,text)

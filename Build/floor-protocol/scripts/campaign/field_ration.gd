extends Control
## Advertise one exact personal ration only when a need is low. The host
## rechecks that same item; a late packet must never pick a substitute.
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Registry=preload("res://scripts/registry_skin.gd")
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
	position=Vector2(52,711); size=Vector2(242,58)
	hide()

static func low(view: Dictionary,id: int) -> String:
	if view.get("stage","")!="home": return ""
	var n=Nutrition.state(view,id)
	if minf(n.hydration,n.hunger)>ALERT: return ""
	return "hydration" if n.hydration<=n.hunger else "hunger"

static func held_back(view: Dictionary,people: int,key: String) -> bool:
	if key not in ["water","bread"]: return false
	var f=view.get("five_day",{}); var world=f.get("world",{})
	var total=int(view.supplies.get(key,0))+int(world.get("reserve",{}).get("goods",{}).get(key,0))
	# The night list requires two per person. Later, do not spend the
	# last possible bedside bottle by shortcut if care is still pending.
	if f.get("event","")=="D4-02" and f.done.has("water" if key=="water" else "food"):
		return total<=people*2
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
		hide(); return
	var selected=choose(c.public,p.peer_id,c.game.players.size())
	var critical=float(Nutrition.state(c.public,p.peer_id)[primary])<=Nutrition.LOW_THRESHOLD
	var note="低于 10 会影响奔跑" if not critical else "体力上限下降" if Nutrition.state(c.public,p.peer_id)[primary]>0 else "正在失去生命"
	if selected.is_empty():
		var target="water" if primary=="hydration" else "bread"
		var stock=c.public.get("five_day",{}).get("world",{}).get("reserve",{}).get("goods",{})
		if int(stock.get(target,0))>0: note="一楼储备柜有"+("水" if target=="water" else "面包")
		elif int(Physical.owned(c.public,p.peer_id).get(target,0))>0: note="已预留 · 按 B 决定是否用掉"
		elif primary=="hydration": note="找饮水机，按 E 取水"
		else: note="按 B 查看食物"
	var title="缺水" if primary=="hydration" else "饥饿"
	if need!=title or item!=selected or urgent!=critical or detail!=note:
		need=title; item=selected; urgent=critical; detail=note
		queue_redraw()
	show()

func _draw():
	var accent=Registry.RED if urgent else Registry.WARM
	draw_rect(Rect2(Vector2.ZERO,size),Color("141618ed"))
	draw_rect(Rect2(0,0,3,size.y),accent)
	draw_string(Registry.BODY,Vector2(12,22),need,HORIZONTAL_ALIGNMENT_LEFT,-1,17,accent)
	if not item.is_empty():
		var caption="按住 N   "+("喝水" if item=="water" else ("喝" if item=="food" else "吃")+Nutrition.FOODS[item].name)
		draw_string(Registry.BODY,Vector2(57,22),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Registry.INK)
	draw_string(Registry.BODY,Vector2(12,45),detail,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Registry.MUTED)
	if not held.is_empty():
		draw_rect(Rect2(3,size.y-4,size.x-3,4),Registry.RULE)
		draw_rect(Rect2(3,size.y-4,(size.x-3)*minf(1.0,elapsed/HOLD),4),accent)

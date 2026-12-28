extends RefCounted
## One guard, in the crew's tool roll. The signed-for evidence is its
## receipt. There is no new loose stock to duplicate on reconnect or retry.
const KEY="five_camp_guard"
const ACTION="five_take_guard"
const RECEIPT="east_winch"
const TOOL="东门护腕"
const TO="给拉我起来的人："
const FRONT=["这是我爸装卸货戴的。","皮子厚的那边朝外。","谢谢你肯回头。"]
const BACK=["刚才，门外那个人问我，","手还疼不疼。","用的是你的声音。"]
const HOOK=Vector3(-.027,.918,.395)
var hook: Area3D
var ticket: Node3D
var noticed=false
var on_hook=false

static func collected(data: Dictionary) -> bool:
	return data.get("evidence",{}).has(RECEIPT)

static func home_safe(f: Dictionary) -> bool:
	var world=f.get("world",{})
	var gate=world.get("camp",{})
	# rescued means she got to her feet, NOT that she made it. The empty
	# curb alone isn't proof either: unassisted, she disappears at the cut.
	if not gate.get("locked",false) or not gate.get("rescued",false) or gate.get("dead",false): return false
	return world.get("actors",{}).get("camp_survivor",{}).get("phase","")=="left"

static func available(data: Dictionary) -> bool:
	var f=data.get("five_day",{})
	if f.get("event","") not in ["D3-05","D4-02"] or f.get("failed",false): return false
	return not collected(data) and home_safe(f)

func setup(g):
	var at=g.Space.point(g.c,"east_gate",g.WINCH_SIDE)
	g.w.anchor(KEY,"绞盘上的护腕",at+Basis(Vector3.UP,2.15)*HOOK,at+Vector3(-.23,0,.87))
	hook=g.c.targets[KEY]
	hook.rotation.y=2.15-PI
	hook.get_child(0).shape.size=Vector3(.31,.39,.24)
	hook.collision_layer=0
	hook.hide()
	noticed=false; on_hook=false; ticket=null

func take(w,id: int):
	var c=w.c
	if not available(c.model.data) or not is_instance_valid(hook) or hook.collision_layer!=4: return
	if str(c.member_tokens.get(id,"")).is_empty() or w.request_context(id,KEY).is_empty(): return
	var p=c.game.players.get(id)
	if not preload("res://scripts/campaign/physical_items.gd").aimed(p,hook,2.4): return
	if p.global_position.x>=hook.global_position.x+.62 or p.revive_target!=0: return
	c.model.fact(RECEIPT,"东门绞盘 · 护腕上的纸牌",TO+"".join(FRONT))
	var f=c.model.data.five_day
	if f.event=="D3-05": f.world.camp["rap_at"]=maxf(float(f.event_seconds),2.87)
	w.commit()

func update(c):
	if not is_instance_valid(hook): return
	var here=available(c.public)
	if here!=on_hook:
		if here and not is_instance_valid(ticket):
			ticket=load("res://scripts/campaign/porters_cuff.gd").fit(hook)
		hook.visible=here
		hook.collision_layer=4 if here else 0
		if not here and collected(c.public):
			c.game.sound.spatial("cloth",hook.global_position,-5)
			c.message("护腕收进工具包了。纸牌夹在值夜簿里。",3.7)
		on_hook=here
	if not here: return
	var age=float(c.public.five_day.event_seconds)
	ticket.rotation.x=.076+.136*sin(3.2*age)+.03*sin(5.4*age)
	ticket.rotation.z=.046*sin(1.36*age)-.031
	if noticed or age<3.6 or not is_instance_valid(c.game.local_player): return
	if c.game.local_player.global_position.distance_to(hook.global_position)>4.6: return
	if c.notice_time>0. or c.game.ui_block or not c.actions.talking.is_empty(): return
	if c.dialogue_audio.current.get("source_key","")=="camp_pursuer_1": return
	c.message("另一只把手上，好像系了张纸。",3.4)
	noticed=true

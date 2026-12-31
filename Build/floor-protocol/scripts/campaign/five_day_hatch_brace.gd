extends RefCounted
## Optional pre-installed brace; material is consumed only when seated in place.
const KEY="five_brace_stock"
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Struggle=preload("res://scripts/campaign/five_day_hatch_struggle.gd")
var STOCK:
	get: return Space.point(c,"A02",w.preparation.reserve.CASE_FLOOR+Vector3(1.075,.629,0))
var SEATED:
	get: return Space.point(c,"A02",Vector3(-11.91205,.62,-27.93884))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var travel=Struggle.BarTravel.new()
var body: StaticBody3D
var locator: OmniLight3D
func state() -> Dictionary: return c.model.data.five_day.world.get("hatch_brace",{})
func setup(world):
	_world=weakref(world); c=w.c; travel.amount=-1.
	body=StaticBody3D.new(); w.root.add_child(body); body.name="OptionalHatchBrace"; body.collision_layer=0
	var model=preload("res://scripts/asset_library.gd").new().instantiate("urban/pipe"); w.root.add_child(model); model.global_transform=Transform3D.IDENTITY
	w.underground.well.fitted(model,body,Vector3(.075,1.25,.075),Vector3(-.0375,-.625,-.0375)); model.free()
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.075,1.25,.075); body.add_child(shape)
	w.anchor(KEY,"备用横杆 · 可选预加固",STOCK,Space.point(c,"A02",w.preparation.reserve.AISLE))
	c.targets[KEY].get_child(0).shape.size=Vector3(.16,1.20,.16)
	var grip=preload("res://scripts/campaign/hatch_sleeve.gd").new()
	grip.fit(body,true)
	locator=grip.light(grip,Vector3(-.11,0,.14),Color("ffce95"),.18,1.)
func initialize():
	if c.model.data.five_day.event=="D5-04" and state().is_empty():
		c.model.data.five_day.world.hatch_brace={"mode":"ready","holder":0,"token":""}
		c.model.data.five_day.branches.erase("extra_bar"); c.model.data.five_day.done.erase("bar")
static func available(f: Dictionary) -> bool:
	if f.get("event","")!="D5-04" or not f.done.has("cache"): return false
	return f.world.get("hatch_brace",{}).get("mode","")=="ready" and int(f.world.get("reserve",{}).get("goods",{}).get("parts",0))>=2

func request(id: int):
	if c.model.data.five_day.event!="D5-04" or state().is_empty() or state().mode!="ready" or w.request_context(id,KEY).is_empty() or str(c.member_tokens.get(id,"")).is_empty(): return
	if not available(c.model.data.five_day): return
	if not preload("res://scripts/campaign/physical_items.gd").aimed(c.game.players.get(id),c.targets.get(KEY),2.5): return
	state().mode="carried"; state().holder=id; state().token=c.member_tokens[id]; w.commit()
	c.equip_owned_item(id,"hatch_brace")
func guard(id: int) -> String:
	var s=state()
	if s.get("mode","")!="carried" or s.holder!=id or s.token!=c.member_tokens.get(id,"!"): return "请先从卫生间储备旁取起实体备用横杆，由取杆者安装。"
	if int(w.preparation.reserve.state().goods.get("parts",0))<2: return "预加固要消耗一组材料，并为最终锁销保留一组。也可保留材料，直接集合。"
	return ""
func effect():
	w.preparation.reserve.state().goods.parts-=1
	state().mode="installed"; state().holder=0; state().token=""
func tick():
	var s=state()
	if s.get("mode","")!="carried": return
	var p=c.game.players.get(int(s.holder))
	if not is_instance_valid(p) or p.downed or s.token!=c.member_tokens.get(int(s.holder),"!"):
		s.mode="ready"; s.holder=0; s.token=""; c.model.data.five_day.holds.erase("bar")
func visuals(delta: float=0.):
	if not is_instance_valid(body): return
	var f=c.public.five_day; var s=f.world.get("hatch_brace",{}); var mode=s.get("mode","ready")
	# Unused stock stays by the case. A fitted bar goes in the nearby
	# spare socket during a climb, not back across the room to the case.
	body.visible=mode!="carried"
	locator.visible=available(f)
	var seated=false
	if mode=="installed":
		var parked=Struggle.dawn_braces_stowed(f) or w.underground.hatch_open(f) or not w.refuge.breach.view().get("runners",{}).is_empty()
		# Keep the longer spare in front of the red bar as both turn upright.
		travel.place(body,SEATED,Struggle.spare_dock(c.targets.five_final_bar.position),parked,delta,.19)
		seated=travel.amount==0.
	else:
		travel.amount=-1.
		var hold=f.holds.get("bar",{})
		var progress=clampf(float(hold.get("progress",0))/3,0,1) if f.event=="D5-04" and hold.get("engaged",true) else 0.
		if mode=="carried" and progress>0:
			body.visible=true; body.position=SEATED+Vector3.UP*.3*(1-progress); body.rotation.z=PI/2
		else:
			body.position=STOCK; body.rotation.z=0.
	body.collision_layer=1 if seated else 0
	c.targets[KEY].collision_layer=4 if available(f) else 0
func restore(): body=null; locator=null
static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("mode") not in ["ready","carried","installed"] or not s.get("token") is String: return false
	var n=s.get("holder")
	if not (n is int or n is float) or not is_finite(float(n)) or n<0 or n!=floor(n) or s.token.length()>64: return false
	return n>0 and not s.token.is_empty() if s.mode=="carried" else n==0 and s.token.is_empty()

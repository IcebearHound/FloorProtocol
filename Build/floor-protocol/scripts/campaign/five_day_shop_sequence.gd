extends RefCounted
## The window conversation starts with the tried lamp, before either clue is
## inspected. The existing interaction adapter still owns observation progress.
# Final value is the gap after the audible line, not a second reading timer.
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const LINES=[
	["店外顾客？","老板，手电坏的，给我换一个。","actor","shop_customer",.51],
	["许店长","什么时候买的？","node","shop_staff",.42],
	["店外顾客？","刚才啊。你出来看嘛。","actor","shop_customer",.72],
	["许店长","今天就卖了你这一支。","node","shop_staff",0.0]
]
const CUSTOMER=Vector3(6.33,.72,-73.14)
const GLAZING="Buildings/B05/Glasses/AssetCollision"
const Space=preload("res://scripts/campaign/campaign_space.gd")

# The old trading pose was behind a brick pier. Settle once on the real
# pavement; a resumed departure or chase retains its own swept transform.
func face_window(body,delta: float):
	if not body.has_meta("first_pane"):
		var at=v.c.ORIGIN+Space.point(v.c,"B05",CUSTOMER)
		var ground=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.67,at-Vector3.UP*1.32,1)
		var hit=body.get_world_3d().direct_space_state.intersect_ray(ground)
		if not hit.is_empty(): at.y=hit.position.y-.028
		body.global_position=at
		body.set_meta("first_pane",true)
	# His feet stay planted, but he tracks the person with the torch
	# rather than the clerk who's asking him questions. One host yaw
	# is replicated with the rest of the actor pose.
	var limit=64.
	var turn=0.
	for p in v.c.game.players.values():
		if not is_instance_valid(p) or p.downed or p.hidden or not inside(p): continue
		var offset=p.global_position-body.global_position
		var score=offset.length_squared()*(1. if p.effective_flashlight() else 4.)
		if score>=limit: continue
		limit=score
		turn=clampf(atan2(-offset.x,-offset.z),-.53,.53)
	body.rotation.y=lerp_angle(body.rotation.y,PI+turn,minf(delta*5.7,1.))
	body.moving=false

# An interior lamp can shine through the fitted plate, never the wall,
# frame or shelves. Anchor and lamp tests alone are not sufficient here.
func across_glass(player,bag: Node3D) -> bool:
	var c=v.c
	if not is_instance_valid(bag): return false
	var window=c.map.get_node_or_null(GLAZING)
	if not is_instance_valid(window): return false
	var eye=player.global_position+Vector3.UP*(1.02 if player.crouching else 1.57)
	var ray=PhysicsRayQueryParameters3D.create(eye,bag.global_position,9)
	var space=player.get_world_3d().direct_space_state
	var front=space.intersect_ray(ray)
	if front.is_empty() or front.collider!=window: return false
	ray.exclude=[window.get_rid()]
	return space.intersect_ray(ray).is_empty()

var _visitor: WeakRef
var v:
	get: return _visitor.get_ref() if _visitor else null

func setup(visitor): _visitor=weakref(visitor)
func start(row: Dictionary):
	row.shop_line=0; row.shop_next_at=float(v.c.model.data.total_time)+3.65

static func beat(line: Array) -> float:
	var clip=Voice.lookup(line[0],line[1])
	return Voice.Pace.caption_ms(line[1].length(),float(clip.get("seconds",0)))*.001+line[4]

func tick():
	var c=v.c; var f=c.model.data.five_day
	if f.event!="D1-05": return
	var row=f.world.actors.get("shop_customer",{})
	if row.is_empty() or row.get("phase","")!="trading": return
	# Completed legacy observations remain completed on an additive upgrade.
	if not row.has("shop_line"):
		if f.done.has("bag") or f.done.has("receipt"): row.shop_line=LINES.size(); row.shop_next_at=0.0
		else: start(row)
	var index=int(row.shop_line)
	if index>=LINES.size() or float(c.model.data.total_time)<float(row.shop_next_at): return
	var body=v.w.actors.get("shop_customer")
	if not is_instance_valid(body): return
	var line=LINES[index]
	if index==0: c.game.sound.spatial("door",v.c.targets.five_shop_window.global_position,-28)
	c.model.record_dialogue(str(line[0]),str(line[1]),0,"five_shop_window",str(line[2]),str(line[3]))
	row.shop_line=index+1; row.shop_next_at=float(c.model.data.total_time)+beat(line)
	v.w.commit()

func inside(player) -> bool:
	var c=v.c; var at=preload("res://scripts/campaign/campaign_space.gd").legacy(c,"B05",player.global_position-c.ORIGIN)
	# These are the authored shop interior/threshold coordinates used by its
	# existing counter and glass anchors, before the v8 site translation.
	return at.z< -74.1 and at.z> -86.0 and at.x> -.5 and at.x<25.0 and at.y> -.1 and at.y<2.0

func bag_lit(player) -> bool:
	if not player.effective_flashlight() or not inside(player): return false
	var c=v.c; var body=v.w.actors.get("shop_customer")
	if not is_instance_valid(body) or not body.visible: return false
	var bag=body.get_node_or_null("ShopEvidenceBag")
	if not is_instance_valid(bag): return false
	var eye=player.global_position+Vector3.UP*1.5
	var direction=Vector3(0,0,-1).rotated(Vector3.RIGHT,player.pitch).rotated(Vector3.UP,player.yaw)
	if is_instance_valid(player.lamp):
		eye=player.lamp.global_position; direction=-player.lamp.global_basis.z
	var offset=bag.global_position-eye
	# Match the existing 38 degree spotlight rather than accepting a lamp
	# switched on behind the player or currently lowered with another item.
	return offset.length()<19.0 and offset.length()>.01 and direction.normalized().dot(offset.normalized())>cos(deg_to_rad(38.0)) and c.Reach.accessible(player,c.targets.five_shop_window) and across_glass(player,bag)

func guard(task: String,id: int) -> String:
	var c=v.c; var row=c.model.data.five_day.world.actors.get("shop_customer",{})
	if task in ["bag","receipt","refuse"]:
		if row.is_empty(): return "留在柜台试亮手电。"
		if int(row.get("shop_line",0))<LINES.size(): return "店长正在隔着玻璃问话。"
		var player=c.game.players.get(id)
		if not is_instance_valid(player) or not inside(player): return "先退回便利店内。"
		if task=="refuse":
			var guest=v.w.actors.get("shop_customer")
			if not v.w.interaction.looking(player,c.targets.five_shop_window) or not is_instance_valid(guest) or not guest.visible or not across_glass(player,guest.get_node_or_null("ShopEvidenceBag")): return "再看一眼窗外。"
		if task=="bag" and not bag_lit(player): return "用手电照向玻璃外的透明袋。"
	return ""

static func valid(row: Dictionary) -> bool:
	if row.has("shop_line"):
		var line=row.shop_line
		if not (line is int or line is float) or not is_finite(float(line)) or line!=floor(float(line)) or line<0 or line>LINES.size(): return false
	if row.has("shop_next_at"):
		var at=row.shop_next_at
		if not (at is int or at is float) or not is_finite(float(at)) or at<0: return false
	return true

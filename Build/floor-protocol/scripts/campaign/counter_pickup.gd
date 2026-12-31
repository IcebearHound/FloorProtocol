extends RefCounted
## E at the scales and the short-lived T receipt are two ways to draw
## the same owned parcel. This seam never grants, transfers or drops it.
const Grip=preload("res://scripts/campaign/pickup_grip.gd")
var sent_until=0

static func settled(c) -> bool:
	var f=c.public.get("five_day",{})
	return f.get("event","")=="D1-02" and f.done.has("parcel")

static func on_pan(w) -> bool:
	var p=w.c.game.local_player
	return is_instance_valid(p) and w.dispatch.pending==p.peer_id and p.inventory.equipped!="parcel" and w.carrying(w.c.public,p.peer_id)

# Equipment is authoritative before the hands take the load. The receipt
# and footer can refresh before sync() converts this offer to a live lift.
# A restored slot, a floor pickup or a spectator has no such transition.
static func lifting(w) -> bool:
	if w.c==null or not settled(w.c): return false
	var p=w.c.game.local_player
	if not is_instance_valid(p) or p.inventory.equipped!="parcel" or not w.carrying(w.c.public,p.peer_id): return false
	var slide=w.dispatch
	return slide.pending==p.peer_id or (slide.receiving and slide.receiver==p.peer_id)

static func goal(w) -> String:
	var c=w.c
	if c==null or not settled(c): return ""
	var f=c.public.five_day
	if w.invitation.greeted or f.done.has("pressure") or f.done.has("question") or f.branches.has("invitation"): return ""
	var holder=int(f.world.get("cargo",{}).get("holder",0))
	if holder<=0 or f.done.has("store"): return ""
	var carrier=c.game.players.get(holder)
	if lifting(w) or on_pan(w): return "接过秤上的包裹"
	if is_instance_valid(carrier) and carrier.inventory.equipped=="parcel": return ""
	if not is_instance_valid(carrier) or carrier!=c.game.local_player: return "等同伴抱起 101 的包裹"
	var cue=c.item_intro.grip
	if is_instance_valid(cue) and cue.visible and cue.item=="parcel" and not cue.raised: return "抱起 101 的包裹"
	return "按 B，从背包拿出 101 的包裹"

# The original collection shape is retired as soon as the receipt arrives.
# Intersect the visible sliding carton only for its holder. Never give a
# second pickup collider to another peer, or reach past a solid obstruction.
static func points_at_box(w,from: Vector3,to: Vector3) -> bool:
	if not on_pan(w) or not is_instance_valid(w.parcel) or not w.parcel.is_visible_in_tree(): return false
	var local=w.parcel.global_transform.affine_inverse()
	var span=Vector3(.502,.307,.363)
	return AABB(-span*.5,span).intersects_segment(local*from,local*to)!=null

func can_draw(w) -> bool:
	var c=w.c
	var p=c.game.local_player
	return on_pan(w) and Time.get_ticks_msec()>=sent_until and Grip.allowed(c) and p.inventory.available("parcel",p)

func draw(w):
	if not can_draw(w): return
	# The host may not have sent the holder's equipment snapshot yet.
	# Keep E usable after the shortcut disappears or a request is refused.
	sent_until=Time.get_ticks_msec()+1400
	var cue=w.c.item_intro.grip
	if is_instance_valid(cue) and cue.item=="parcel": cue.requested=true
	w.c.campaign_inventory.equip("parcel")

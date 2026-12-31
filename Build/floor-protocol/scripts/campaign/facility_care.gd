extends RefCounted
## Shared cabinet and personal kits have separate owners. A first aid action
## commits the stock, the player's condition and the save in the same tick.
const KEY="medical_station"
const DRAW=1.55
const DOSE=50
const PACK=40
const Physical=preload("res://scripts/campaign/physical_items.gd")

# A call can top B-07 up to ten packs. It cannot evict an employee's
# deposit, even if that deposit already exceeds the support allowance.
static func support_kits(stock: Dictionary,neighbors: int) -> int:
	var space=preload("res://scripts/storage.gd").CAPACITY
	for count in stock.values(): space-=int(count)
	return maxi(0,mini(neighbors,mini(space,10-int(stock.get("aid",0)))))

static func needed(p) -> bool:
	return not p.downed and (p.health<p.max_health() or p.exposure>=10.)

static func available(g,p) -> bool:
	return needed(p) and g.state.get("medical_uses",0)>0 and g.world.targets.has(KEY)

static func ready(g,p) -> bool:
	return available(g,p) and not p.station_latched and not p.focus_blocked and g._near(p,KEY) and g.campaign.survival.usable(p)

static func hold(g,p,delta: float):
	if not ready(g,p) or not Physical.aimed(p,g.world.targets[KEY].area):
		p.hold_progress=0.
		return
	p.hold_progress+=delta
	if p.hold_progress<DRAW: return
	p.hold_progress=0.
	p.station_latched=true
	g.state.medical_uses-=1
	g.task_complete("急救站处置",p.peer_id)
	apply(g,p,DOSE)
	g.broadcast_sound("click",g.world.targets[KEY].position)

static func use_pack(g,p):
	if not needed(p) or p.inventory.amount("aid",p)<1 or p.monitor: return
	p.supplies.aid-=1
	if p.supplies.aid==0 and p.inventory.equipped=="aid": p.inventory.equipped="none"
	g.state.supplies_used+=1
	apply(g,p,PACK)
	g.campaign.introduce_items(p.peer_id,[{"key":"aid","flow":"treat","health":ceili(p.health),"n":ceili(p.exposure)}])

static func apply(g,p,amount: int):
	p.health=minf(p.max_health(),p.health+amount)
	p.exposure=maxf(0.,p.exposure-amount)
	p.inventory.begin(p,"aid")
	g.campaign.vitals.remember(p)
	g.campaign.facility_story.checkpoint()

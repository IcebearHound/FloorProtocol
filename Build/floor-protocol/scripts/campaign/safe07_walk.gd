extends RefCounted
## Signed coordinates in the extended section. Overlapping the public
## survey does not mean sharing its walls, freight car or interaction ray.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const MAIN=0
const WEST=1
const RETURN=2
const STAFF=3
const PRINT=4
const TAGS=["valve","valve","refund","sounding","negative"]
const CLOSED=["restored","restored","released","restored","clear"]
const BOOKS=["water","water","refund","sounding","negative"]
const BITS=31<<20
const ACTORS=BITS<<5
const VIEW=31<<14
const WINDOW=3.20
const GLASS=4.58
const INLET=Vector3(-33.89,-12.6,-57.49)
const BLOCKS=5

static func lane(s: Dictionary,p) -> int:
	return s.get("imprints",{}).get("walks",{}).get(p.peer_id,-1)

static func enter(s: Dictionary,p,id: int):
	var book=s.imprints
	if not book.has("walks"): book["walks"]={}
	book.walks[p.peer_id]=id

static func finished(s: Dictionary,id: int) -> bool:
	return s.imprints[BOOKS[id]].has(CLOSED[id])

static func mask(id: int) -> int:
	return 1<<(20+id)

static func view(id: int) -> int:
	return 1<<(14+id)

static func sight(p) -> int:
	return p.collision_mask if p.collision_mask & BITS else 9

# Actors remain aimable by another visitor on the same walk without
# colliding with the public walls or blocking a narrow landing.
static func peers(p) -> int:
	return p.collision_mask<<5 if p.collision_mask & BITS else 2

static func allows(p,key: String) -> bool:
	if not (p.collision_mask & BITS): return true
	if p.collision_mask==mask(PRINT): return key.begins_with("proof_")
	for id in [MAIN,WEST]:
		if p.collision_mask==mask(id): return key.begins_with("bleed_"+str(id)+"_")
	return false

static func phase(id: int,at: Vector3) -> float:
	match id:
		MAIN: return -at.y/L.HALF
		WEST:
			var r=L.STRAIGHTS[0]
			return (at.x-r.x-r.first)/L.SHAFT_SPAN
		RETURN: return (at.x-L.QUEUE.position.x)/WINDOW
		STAFF: return (L.LIP.x-at.x)/L.SHAFT_SPAN
		_: return (at.z-INLET.z)/GLASS

static func level(id: int,at: Vector3) -> float:
	if id==RETURN: return L.datum(2)
	if id==PRINT: return INLET.y
	if id==MAIN:
		var r=L.RETURNS[0]
		var x=clampf((at.x-r.x)/L.RUN,0.,1.)
		var base=-L.HALF*x if at.z>=r.z else -L.RISE+L.HALF*x
		if at.x<r.x: base=.0
		return base+L.RISE*roundf((at.y-base)/L.RISE)
	var u=phase(id,at)
	var down=floorf(u)+minf(1.,fposmod(u,1.)*L.SHAFT_SPAN/L.RUN)
	return (L.LIP.y if id==STAFF else .0)-down*L.HALF

static func within(id: int,at: Vector3,top: float) -> bool:
	var above=at.y-level(id,at)
	return above>=-.5 and above<=top+(1.8 if id in [MAIN,WEST,STAFF] else .0)

# Only swap back on floor common to the extended and surveyed sections.
# In particular neither seal may be installed against a player's back.
static func common(id: int,at: Vector3) -> bool:
	var u=phase(id,at)
	match id:
		MAIN,WEST:
			if L.flight(Vector2(at.x,at.z)).get("tag",-1)!=id: return false
			if id==MAIN and at.x<L.RETURNS[0].x+.38: return false
			if id==WEST and (u<.08 or u>1.57): return false
			return absf(at.y-L.height(at.x,at.z))<1.82
		RETURN: return u>.25 and u<5.47
		STAFF: return u>.09 and u<.83
		_: return u>.12 and u<BLOCKS-.12

static func guide(id: int,at: Vector3,done: bool) -> Array:
	var u=phase(id,at)
	match id:
		MAIN,WEST:
			if not done and common(id,at): return []
			var way="上行" if at.y< -L.HALF else "下行"
			return ["回水已通" if done else "回水联锁",way+"回到手轮平台"]
		RETURN:
			if not done: return []
			return ["退号完成","向西回到 04 窗" if u>3. else "向东回到 04 窗"]
		STAFF:
			if not done: return []
			return ["水准闭合","上行回到留置室" if u>.5 else "下行回到铜钉平台"]
		_:
			if not done and u>=.0 and u<BLOCKS: return []
			return ["重影已注销" if done else "投影复核","向北回到冲印窗" if u>2.5 else "向南回到冲印窗"]

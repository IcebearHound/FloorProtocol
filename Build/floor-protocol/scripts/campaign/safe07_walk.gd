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
const BOOKS=["risers","risers","refund","sounding","negative"]
const BITS=31<<20
const ACTORS=BITS<<5
const VIEW=31<<14
const WINDOW=6.
const GLASS=4.8
const INLET=Vector3(-36.,-12.6,-7.)
const BLOCKS=5
const QUEUE=Vector3(-42.,0.,-1.)

# Presentation only. Tasks, support and saved coordinates always belong
# to the player who entered the walk, never to the observing camera.
static func viewer(game):
	var relay=game.get("spectator")
	if is_instance_valid(relay) and relay.active and relay.target_id and relay.camera.current:
		return game.players.get(relay.target_id,game.local_player)
	return game.local_player

static func lane(s: Dictionary,p) -> int:
	return s.get("imprints",{}).get("walks",{}).get(p.peer_id,-1)

static func enter(s: Dictionary,p,id: int):
	var book=s.imprints
	if not book.has("walks"): book["walks"]={}
	book.walks[p.peer_id]=id

# A / W share one first descent per visitor. Peer IDs are session-only:
# the private member record carries the valve state through a reconnect.
static func water(book: Dictionary,peer: int) -> Dictionary:
	return book.get("risers",{}).get(peer,{})

static func bind_water(book: Dictionary,peer: int,w: Dictionary):
	if not book.has("risers"): book["risers"]={}
	book.risers[peer]=w

static func remember_water(s: Dictionary,peer: int,owner: Dictionary):
	var w=water(s.get("imprints",{}),peer)
	if not w.is_empty(): owner["riser"]=w.duplicate()

static func restore_water(s: Dictionary,peer: int,owner: Dictionary):
	if not owner.has("riser"): return
	if not s.has("imprints"): s["imprints"]={}
	var w=owner.riser.duplicate()
	# Member rows pass through JSON, unlike the binary world snapshot.
	for key in ["leg","upper","serial","high","empty","stage","count","tap","landing"]:
		if w.has(key): w[key]=int(w[key])
	bind_water(s.imprints,peer,w)

static func leave(s: Dictionary,peer: int):
	var book=s.get("imprints",{})
	book.get("risers",{}).erase(peer)
	book.get("seams",{}).erase(peer)
	if book.get("walks",{}).get(peer,-1) in [MAIN,WEST]: book.walks.erase(peer)

static func record(book: Dictionary,id: int,peer: int) -> Dictionary:
	if id in [MAIN,WEST]:
		var w=water(book,peer)
		return w if w.get("leg",-1)==id else {}
	return book.get(BOOKS[id],{})

static func finished(s: Dictionary,id: int,peer: int) -> bool:
	return record(s.imprints,id,peer).has(CLOSED[id])

static func offset(w: Dictionary) -> Vector3:
	return Vector3.UP*L.datum(int(w.get("upper",1)))

static func mask(id: int) -> int:
	return 1<<(20+id)

static func view(id: int) -> int:
	return 1<<(14+id)

static func sight(p) -> int:
	return p.collision_mask if p.collision_mask & BITS else 9
# Switches shared with a surveyed room carry the corresponding walk
# bit. The public bank of Area3Ds must not eclipse a repeated bay.
static func aim_mask(p) -> int:
	return p.collision_mask if p.collision_mask & BITS else 13

# Actors remain aimable by another visitor on the same walk without
# colliding with the public walls or blocking a narrow landing.
static func peers(p) -> int:
	return p.collision_mask<<5 if p.collision_mask & BITS else 2

static func allows(p,key: String) -> bool:
	if not (p.collision_mask & BITS): return true
	if p.collision_mask==mask(PRINT): return key.begins_with("proof_") and key!="proof_light_main"
	for id in [MAIN,WEST]:
		if p.collision_mask==mask(id): return key.begins_with("bleed_"+str(id)+"_")
	return false

static func phase(id: int,at: Vector3) -> float:
	match id:
		MAIN,WEST: return -at.y/L.HALF
		RETURN: return (at.x-QUEUE.x)/WINDOW
		STAFF: return (L.LIP.z-at.z)/L.SHAFT_SPAN
		_: return (at.x-INLET.x)/GLASS

static func level(id: int,at: Vector3) -> float:
	if id==RETURN: return QUEUE.y
	if id==PRINT: return INLET.y
	if id in [MAIN,WEST]:
		var uv=L.local(L.WELLS[id],at)
		var fall=L.drop(uv)
		return -fall+L.RISE*roundf((at.y+fall)/L.RISE)
	var u=phase(id,at)
	return L.LIP.y-(floorf(u)+minf(1.,fposmod(u,1.)*L.SHAFT_SPAN/L.RUN))*L.HALF

static func within(id: int,at: Vector3,top: float) -> bool:
	var above=at.y-level(id,at)
	return above>=-.5 and above<=top+(1.8 if id in [MAIN,WEST,STAFF] else .0)

# Only swap back on floor common to the extended and surveyed sections.
# In particular neither seal may be installed against a player's back.
static func common(id: int,at: Vector3) -> bool:
	var u=phase(id,at)
	match id:
		MAIN,WEST:
			var well=L.WELLS[id]
			var uv=L.local(well,at)
			if absf(uv.x)>2.89 or uv.y<.13 or uv.y>L.EDGE-.46: return false
			return absf(at.y+L.drop(uv))<.58
		RETURN:
			# Only the 04 bay, inside the old brass queue line. Never
			# reinstate a railing, clock, issuer or bench through a body.
			return u>.222 and u<.81 and at.z>QUEUE.z+.848 and at.z<QUEUE.z+4.439
		STAFF: return absf(at.x-L.LIP.x)<1.161 and u>.12 and u<.856
		_: return u>.167 and u<BLOCKS-.167 and at.z>INLET.z+.804 and at.z<INLET.z+4.46

static func guide(id: int,at: Vector3,done: bool) -> Array:
	var u=phase(id,at)
	match id:
		MAIN,WEST:
			if common(id,at): return []
			var way="上行" if at.y< -L.HALF else "下行"
			return ["回水已通" if done else "回水联锁",way+"回到手轮平台"]
		RETURN:
			if not done: return []
			var direction="到黄铜线内" if u>.222 and u<.81 else "向西走" if u>.5 else "向东走"
			return ["退号完成",direction+" · 回到 04 窗"]
		STAFF:
			if not done: return []
			return ["水准闭合","上行回到留置室" if u>.5 else "下行回到铜钉平台"]
		_:
			if not done and u>=.0 and u<BLOCKS: return []
			var way="回到廊心" if u>.167 and u<BLOCKS-.167 else "向西回到冲印窗" if u>2.5 else "向东回到冲印窗"
			return ["重影已注销" if done else "投影复核",way]

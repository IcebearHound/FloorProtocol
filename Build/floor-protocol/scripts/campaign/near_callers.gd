extends RefCounted
## Extra observations are personal. The live actors, timber and broadcast
## still decide when you can see them. Never grant a programme receipt,
## move a player or spend the ordinary two-second observation for them.
const Roles=preload("res://scripts/campaign/residential_cast.gd")
const ACTORS=["siege_2","siege_1","siege_0"]
const TITLES=["维修背心","白大褂","花开衫"]
const CODES=["vest","bell","flower"]
const FINDINGS=["从上数，第七格是红的。线头还垂在他腰上。","两头都是听头。她拿什么塞进耳朵？","白花换了边。红绳打的还是那个结。"]
const LOOK_TIME=1.42
const HEIGHT=1.411
const FULL=7

static func reader(c) -> String:
	# Same identity as the broadcast viewing receipt, once per window
	# or notebook opening, including a reconnected guest.
	var who=c.member_tokens.get(c.game.local_player.peer_id,"")
	return c.game.reconnect_token.sha256_text() if who.is_empty() else who

static func valid(s: Dictionary) -> bool:
	var ink=s.get("portraits",{})
	if not ink is Dictionary or ink.size()>128: return false
	for who in ink:
		if not who is String or not s.observed.has(who) or float(s.observed[who])<2.: return false
		var n=ink[who]
		if not (n is int or n is float) or not is_finite(float(n)) or n<1 or n>FULL or int(n)!=n: return false
	return true

static func mark(s: Dictionary,who: String) -> int:
	return int(s.get("portraits",{}).get(who,0))

static func still(body,row,index: int,origin: Vector3) -> bool:
	if not is_instance_valid(body) or not row or row.phase!="siege_wait" or row.skin!=Roles.SKINS[2-index]: return false
	if row.moving or row.chasing or row.get("hopping",false) or row.has("tell") or body.moving or body.hopping: return false
	var base=row.get("home",[])
	if base.size()!=3 or body.position.distance_squared_to(Vector3(base[0],base[1],base[2]))>.001: return false
	# Only the first row across the actual slat. An indoor pursuer is
	# never a subject, even if a later snapshot reuses its instance.
	var to=body.position+Vector3.UP*HEIGHT-origin
	return to.z>2. and to.z<5.6 and absf(to.x)<.92*to.z and absf(to.y)<.22*to.z and body.is_visible_in_tree()

static func open_ray(gap,body) -> bool:
	var origin=gap.c.ORIGIN+gap.view_origin
	var depth=gap.aperture.z-gap.view_origin.z
	# Both the garment and the face have to clear the boards. Use
	# exactly the same thickness and glazing as the ordinary view.
	for h in [1.31,1.656]:
		var at=body.global_position+Vector3.UP*h
		var delta=at-origin
		if delta.z<=depth+.15: return false
		var slope=delta/delta.z
		if not gap.c.game.clear_line(origin,origin+slope*(depth+.04)): return false
		if not gap.c.game.clear_line(origin+slope*(depth+.15),at): return false
	return true

static func record(gap,id: int,code: String):
	var index=CODES.find(code)
	if index<0: return
	var c=gap.c
	var f=c.model.data.five_day
	if f.event!="D5-01" or not f.world.has("broadcast") or c.paused or c.failure: return
	var s=gap.state()
	var who=c.member_tokens.get(id,"")
	if who.is_empty() or float(s.observed.get(who,0.))<2. or mark(s,who)&(1<<index): return
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if not gap.at_port(id,p) and not gap.w.tv.observing_street(id): return
	if float(f.world.broadcast.elapsed)<gap.w.tv.LEAD+gap.knock_time()+3.: return
	var key=ACTORS[index]
	var body=gap.w.actors.get(key)
	if not still(body,f.world.actors.get(key),index,gap.view_origin) or not open_ray(gap,body): return
	if not s.has("portraits"): s.portraits={}
	s.portraits[who]=mark(s,who)|(1<<index)
	gap.w.commit()

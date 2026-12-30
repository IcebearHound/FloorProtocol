extends RefCounted
## Only the fifth side of the telephone exchange changes charts. Only
## the host writes a crossing. Old movement packets are ignored until the
## new position revision is echoed; local foot timing crosses the seam.
const Guard=preload("res://scripts/player_motion_guard.gd")
const AGE=1.82

static func member(game,p) -> bool:
	# The portable monitor and the badge still allow walking. They must
	# never switch off a bound seam.
	return not (p.dev_flying or p.dev_noclip or p.downed or p.captured or p.traversing or p.hidden or p.death_until>game.state.elapsed)

static func clear(book: Dictionary,game):
	if not book.has("seams"): return
	for peer in book.seams.keys():
		var slot=book.seams[peer]
		if not game.players.has(peer) or game.state.elapsed-slot.at>AGE:
			book.seams.erase(peer)
	if book.seams.is_empty(): book.erase("seams")

static func align(s: Dictionary,p,packet: Dictionary) -> bool:
	var op=s.get("imprints",{}).get("seams",{}).get(p.peer_id,{})
	if packet.get("revision",-1)!=op.get("rev",-2) or s.elapsed-op.at>AGE: return false
	if op.flip:
		p.yaw=packet.yaw; p.target_yaw=p.yaw; p.face_yaw(p.yaw)
		p.velocity=p.velocity.rotated(Vector3.UP,op.get("turn",PI))
		if p.camera: p.camera.rotation=Vector3(p.pitch,0.,0.)
	p.reset_physics_interpolation()
	return true

static func free_landing(game,p,at: Vector3) -> bool:
	for other in game.players.values():
		if other!=p and not other.captured and other.position.distance_squared_to(at)<.42: return false
	var query=p.motion_guard.motion_query(at,p,true)
	return p.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

static func relocate(game,p,destination: Vector3,flip:=false,turn:=PI):
	var b=game.state.imprints
	if not b.has("seams"): b["seams"]={}
	var op={"at":game.state.elapsed}
	b.seams[p.peer_id]=op
	var angle=turn if flip else 0.
	if flip and turn!=PI: op["turn"]=turn
	var velocity=p.velocity.rotated(Vector3.UP,angle)
	var gait=p.bob; var stride=p.foot_clock; var landed=p.grounded
	Guard.place(p,destination,wrapf(p.yaw+angle,-PI,PI))
	p.face_yaw(p.yaw)
	p.bob=gait; p.foot_clock=stride
	p.grounded=landed
	p.velocity=velocity
	if p.local and flip: p.camera.rotation=Vector3(p.pitch,0.,0.)
	p.position_revision+=1
	op["rev"]=p.position_revision; op["flip"]=flip
	p.reset_physics_interpolation()

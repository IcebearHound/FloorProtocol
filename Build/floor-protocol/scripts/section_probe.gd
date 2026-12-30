extends RefCounted
## Interaction surveys only. The continuous route never uses this fixture.
const Grade=preload("res://scripts/campaign/section_grade.gd")
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const Hand=preload("res://scripts/campaign/physical_items.gd")
const Line=preload("res://scripts/campaign/safe07_circuit.gd")
const Car=preload("res://scripts/campaign/safe07_freight.gd")

static func offer_contacts(game):
	# Park the loose dossier in the lobby and let the fourth counter issue
	# a receipt. Both contacts normally stay disabled until their event.
	var s=game.state
	s.case_ground=true
	s.case_pos=Vector3(0,0,14)
	game.director.update_case_target()
	if not s.has("imprints"): s.imprints={}
	var feed=game.world.depth.refund.feed
	s.imprints.refund={"at":s.elapsed-8.,"released":s.elapsed-feed.READY-.1,"step":3,"count":3,"returned":true}
	feed.sync(s)

static func face(p,feet: Vector3,aim: Vector3):
	p.position=feet
	p.last_safe=feet
	p.target_pos=feet
	p.velocity=Vector3.ZERO
	var d=aim-(feet+Vector3.UP*1.64)
	p.yaw=atan2(-d.x,-d.z)
	p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.rotation.y=p.yaw
	p.target_yaw=p.yaw
	if p.local:
		p.camera.rotation=Vector3(p.pitch,0,0)
		p.camera.position=Vector3(0,1.64,0)

static func aisle(key: String) -> String:
	if key in Line.KEYS: return "exchange"
	if key.begins_with(Car.STOP): return "cabin"
	if key.begins_with("door_b4_") or key.begins_with("proof_") or key in File.KEYS or key==File.PALM or key in File.October.COPIES:
		return "counterfoil"
	return "public"

static func standing(game,pos: Vector3) -> bool:
	var p=game.local_player
	var space=p.get_world_3d().direct_space_state
	if not space.intersect_shape(p.motion_guard.query(pos),1).is_empty(): return false
	var ray=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.16,pos-Vector3.UP*.16,1)
	var support=space.intersect_ray(ray)
	return not support.is_empty() and support.normal.y>.8

static func find(game,key: String,verify_path:=true) -> Dictionary:
	if not game.world.targets.has(key): return {}
	var p=game.local_player
	var target=game.world.targets[key]
	var at: Vector3=target.position
	var origin=game.reachable_cell(game.world.layout.SPAWN) if verify_path else Vector2i.ZERO
	var branch=aisle(key)
	var candidates=[]
	# These destinations deliberately have no public A* cells. Check their
	# real floor support, body clearance and hand ray, without making a
	# secret room a public route. The freight lift starts at the B1 sill.
	if branch=="counterfoil" and Grade.number(at)!=4: return {}
	if branch=="exchange" and not Grade.off_hook(at): return {}
	if branch=="cabin" and not Grade.in_freight(at): return {}
	if branch=="public" and (Grade.number(at)>3 or Grade.off_hook(at)): return {}
	for x in range(-5,6):
		for z in range(-5,6):
			var cell=Grade.cell(at)+Vector2i(x,z)
			var pos: Vector3
			if branch=="public":
				if game.nav.is_point_solid(cell): continue
				pos=Grade.point(cell)
				if game.world.layout.at(pos).id=="holding": continue
			else:
				pos=Grade.seated(Vector3(roundf(at.x*2.+x)*.5,at.y,roundf(at.z*2.+z)*.5))
				if branch=="exchange" and not Grade.off_hook(pos): continue
				if branch=="cabin" and not Grade.in_freight(pos): continue
				if branch=="counterfoil" and not game.world.layout.contains(Vector2(pos.x,pos.z),4): continue
			if not game.within_reach(pos,key): continue
			var dist=Vector2(pos.x-at.x,pos.z-at.z).length()
			if dist<.7: continue
			var front: Vector3=target.get("front",target.area.global_basis.z.normalized())
			var score=absf(dist-1.55)+.35*(1.-clampf((pos-at).dot(front)/dist,-1.,1.))
			candidates.append({"pos":pos,"cell":cell,"score":score})
	candidates.sort_custom(func(a,b): return a.score<b.score)
	for candidate in candidates:
		var pos: Vector3=candidate.pos
		var dest: Vector2i=candidate.cell
		if not standing(game,pos): continue
		if branch=="cabin":
			var sill=Vector3(Grade.FREIGHT.x,pos.y,Grade.FREIGHT.z+Car.CLEAR+1.)
			dest=game.reachable_cell(sill)
			if not game.clear_line(Grade.point(dest)+Vector3.UP,pos+Vector3.UP): continue
		face(p,pos,at)
		if not game._near(p,key) or p.aim_target()!=key or not Hand.aimed(p,target.area): continue
		if key=="reception" and not game.reception.reachable(p): continue
		if key=="campaign_service" and game.world.layout.at(pos).id!="fallback": continue
		var steps=0
		if verify_path and branch in ["public","cabin"]:
			var path=game.nav.get_id_path(origin,dest)
			if path.is_empty(): continue
			steps=path.size()
		return {"pos":pos,"steps":steps,"branch":branch}
	return {}

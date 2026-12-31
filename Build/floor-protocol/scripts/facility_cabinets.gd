extends RefCounted
var game
var sessions={}
const EXITS=["exit_open","exit"]

func available(p,key: String) -> bool:
	var rig=game.world.dressing.lockers.get(key)
	return is_instance_valid(rig) and rig.can_hide and not game.state.hide_spots.has(key) and game._near(p,key,3.)

func begin(p,key: String):
	var rig=game.world.dressing.lockers[key]
	p.hide_cabinet={"key":key,"phase":"enter_open","eye":rig.eye_height,"lean":rig.eye_offset()}; p.hide_look=Vector2.ZERO
	sessions[p.peer_id]={"key":key,"phase":"enter_open","time":0.0,"start":p.position,"yaw":p.yaw,"pitch":p.pitch,"quiet":false}

func save(p) -> Dictionary:
	var s=sessions.get(p.peer_id,{})
	if s.is_empty(): return {}
	# Persist a resting place, never an interpolation or a held key.
	return {"yaw":s.yaw,"pitch":s.pitch,"leaving":s.phase in EXITS}

func restore(p,record: Dictionary):
	var s=game.state; var key=p.hide_key; var saved=record.get("shelter",{})
	var rig=game.world.dressing.lockers.get(key)
	var direction: Vector3=game.world.targets.get(key,{}).get("position",p.hide_return+Vector3.BACK)-(p.hide_return+Vector3.UP*1.64)
	p.yaw=float(saved.get("yaw",atan2(-direction.x,-direction.z)))
	p.pitch=float(saved.get("pitch",atan2(direction.y,Vector2(direction.x,direction.z).length())))
	if game.subway.active() or not is_instance_valid(rig) or s.hide_spots.get(key,0) not in [0,p.peer_id] or saved.get("leaving",false):
		game.expedition.exit_hiding(p)
		return
	s.hide_spots[key]=p.peer_id
	p.position=p.hide_return
	begin(p,key)
	sessions[p.peer_id].phase="inside"
	p.hide_cabinet.phase="inside"
	p.hide_witnessed=false
	p.position=rig.inside_position(); p.hide_yaw=rig.view_yaw(); p.yaw=p.hide_yaw
	p.rotation.y=p.yaw; p.target_yaw=p.yaw; p.collision_mask=0

func breathe(p,held: bool):
	if sessions.has(p.peer_id): sessions[p.peer_id].quiet=held

func holding(p) -> bool:
	return sessions.get(p.peer_id,{}).get("quiet",false) and (p.local or Time.get_ticks_msec()/1000.-p.last_packet<.35)

func exit_landing(p,rig) -> Vector3:
	var origin=p.hide_return
	var space=p.get_world_3d().direct_space_state
	var body=p.motion_guard.query(origin); body.exclude=[p.get_rid()]; body.collision_mask=11
	var hits=space.intersect_shape(body,16)
	if hits.is_empty(): return origin
	# A standing teammate can move. A downed one cannot, and cannot be
	# helped from inside the locker. Step beside them, never past a wall.
	var excluded: Array[RID]=[p.get_rid()]
	for hit in hits:
		if hit.collider not in game.players.values() or not hit.collider.downed: return Vector3.INF
		excluded.append(hit.rid)
	var path=p.motion_guard.motion_query(origin,null,true)
	path.collision_mask=11; path.exclude=excluded
	var doorway=rig.global_position+rig.global_basis.z.normalized()*.32+Vector3.UP
	for radius in [.62,1.05]:
		for i in 12:
			var at=origin+rig.global_basis.x.normalized().rotated(Vector3.UP,i*TAU/12)*radius
			if rig.to_local(at).z<.3: continue
			var floor_hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.14,at-Vector3.UP*.16,9))
			if floor_hit.is_empty() or floor_hit.normal.y<.65: continue
			at.y=floor_hit.position.y+.006
			body.transform.origin=at+Vector3.UP*.89
			if not space.intersect_shape(body,1).is_empty(): continue
			path.motion=at-origin
			var cast=space.cast_motion(path)
			if cast.size()==2 and cast[0]>.995 and game.clear_line(doorway,at+Vector3.UP): return at
	return Vector3.INF

func leave(p):
	if not sessions.has(p.peer_id): return
	var s=sessions[p.peer_id]
	if s.phase in EXITS: return
	# A second press before the player moves simply closes the door.
	if s.phase=="enter_open":
		game.expedition.exit_hiding(p)
		return
	if not exit_landing(p,game.world.dressing.lockers[s.key]).is_finite():
		p.hide_cabinet["blocked"]=game.state.elapsed+1.25
		return
	s.from=p.position
	var search=game.lockers.check_for(p)
	s.urgent=not search.is_empty()
	s.respite=search.get("stage","")=="opening"
	if s.urgent:
		# Do not spin the player back toward the pursuer on a rushed exit.
		var aisle=p.hide_return-game.world.dressing.lockers[s.key].inside_position()
		s.yaw=atan2(-aisle.x,-aisle.z); s.pitch=0.
	game.lockers.cancel_player(p.peer_id)
	s.phase="exit_open"; p.hide_cabinet.phase=s.phase

func tick(delta: float):
	for id in sessions.keys():
		var p=game.players.get(id)
		if not is_instance_valid(p) or not p.hidden or p.captured: sessions.erase(id); continue
		var s=sessions[id]; var rig=game.world.dressing.lockers[s.key]
		match s.phase:
			"enter_open":
				if rig.opening>=.98: s.phase="enter"; s.time=0.0
			"enter":
				s.time+=delta; var t=smoothstep(0,.7,s.time)
				p.position=s.start.lerp(rig.inside_position(),t); p.yaw=lerp_angle(s.yaw,p.hide_yaw,t)
				if s.time>=.7: s.phase="close"
			"close":
				if rig.opening<=rig.closed_gap()+.005: s.phase="inside"
			"exit_open":
				if rig.opening>=.98:
					# The patient may have moved or got up while the leaves opened.
					s.to=exit_landing(p,rig)
					if s.to.is_finite(): s.phase="exit"; s.time=0.0
					else: reclose(p,s,rig)
			"exit":
				var span=.38 if s.urgent else .62
				s.time+=delta
				var blend=smoothstep(0.,span,s.time)
				p.position=s.from.lerp(s.to,blend)
				p.yaw=lerp_angle(p.hide_yaw,s.yaw,blend)
				if s.time>=span:
					var landing=exit_landing(p,rig)
					if not landing.is_finite():
						reclose(p,s,rig)
						continue
					p.hide_return=landing
					if s.respite: p.safe_until=maxf(p.safe_until,game.state.elapsed+.7)
					game.expedition.exit_hiding(p); p.yaw=s.yaw; p.pitch=s.pitch
					p.rotation.y=p.yaw; p.target_yaw=p.yaw
					continue
		p.target_pos=p.position; p.rotation.y=p.yaw; p.target_yaw=p.yaw; p.hide_cabinet.phase=s.phase

func reclose(p,s,rig):
	s.phase="close"; p.hide_cabinet.phase=s.phase
	p.hide_cabinet["blocked"]=game.state.elapsed+1.25
	p.position=rig.inside_position(); p.target_pos=p.position
	p.yaw=p.hide_yaw; p.rotation.y=p.yaw; p.target_yaw=p.yaw

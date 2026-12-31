extends RefCounted
## The phone requests help for its owner. Only the host chooses a landing.
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Separation=preload("res://scripts/campaign/door_separation.gd")
const Escape=preload("res://scripts/campaign/five_day_hatch_escape.gd")
const RETRY_MS=10000

static func blocked(c,p) -> bool:
	if c.paused or c.failure or p.downed or p.revive_target!=0 or p.captured or p.hidden or p.traversing or p.lift_riding: return true
	if not c.active: return p.death_until>c.game.state.elapsed or c.game.subway.frozen() or p.monitor
	var id=p.peer_id
	if c.life_view.sleeping or c.rides.riders.has(id) or c.fence_vault.sessions.has(id): return true
	if not c.five_day.enabled(): return false
	var story=c.public.five_day
	var night=story.get("world",{}).get("night",{})
	if night.get("started",false) and float(night.get("scene",4))<3: return true
	return c.five_day.pizza.seated(id) or c.five_day.medical_care.rest.poses.has(id) or c.five_day.evacuation.ride.active(c.public) or Escape.trapped(story,id)

static func request(c,id: int):
	if not c.enabled or not c.game.authority or c.game.phase!="playing" or not c.game.players.has(id): return
	var p=c.game.players[id]
	if blocked(c,p):
		c.send_message(id,"当前动作结束后才能脱离卡点。"); return
	if c.active and not c.furniture.session(id).is_empty():
		c.furniture.release(id)
		c.send_message(id,"已起身。"); return
	var now=Time.get_ticks_msec()
	var remaining=int(p.get_meta("unstuck_until",0))-now
	if remaining>0:
		c.send_message(id,"请在 %d 秒后再试。"%ceili(remaining/1000.)); return
	var at=landing(c,p)
	if not at.is_finite():
		c.send_message(id,"附近没有安全落点，请让同伴腾出空间后再试。"); return
	p.set_meta("unstuck_until",now+RETRY_MS)
	Separation.place(p,at)
	p.reset_physics_interpolation()
	if c.active:
		# Discard in-flight poses from before the move, on both peers.
		p.trail_accepted_at=-1.; p.trail_rejected_at=-1.
		p.trail_revision+=1
		if not p.local and not c.game.practice: c._correct_trail.rpc_id(id,c.session_clock_epoch,p.trail_revision,at)
		c.sync_state()
	else:
		p.position_revision+=1
	c.send_message(id,"已移到附近空地。")

# Elevator riders share one saved landing. Spread only an occupied return,
# on this floor and along a walkable path; never trade it for a remote spawn.
static func beside_party(c,p,at: Vector3) -> Vector3:
	if c.game.players.size()<2 or not Separation.occupied(p,at): return at
	if not c.residential_space.clear_position(c,at): return at
	var body=c.residential_space.standing_probe(p)
	for radius in [.62,1.05,1.45]:
		for i in 12:
			var offset=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)*radius
			var floor_at=Ground.floor_at(c,at+offset,.12,.16)
			if not floor_at.is_finite(): continue
			var next=floor_at+Vector3.UP*.006
			if not c.residential_space.valid_motion(c,at,next): continue
			if c.residential_space.can_walk_away(c,body,next): return next
	return at

# A hit can freeze a jump for the entire rescue. Stop at the first support
# below this capsule, not a ray-selected floor under a table or down a shaft.
static func patient_landing(c,p) -> Vector3:
	var at=p.global_position
	var space=p.get_world_3d().direct_space_state
	var body=c.residential_space.standing_probe(p)
	body.transform.origin=at+Vector3.UP*.88
	body.collision_mask=9
	if not space.intersect_shape(body,1).is_empty(): return Vector3.INF
	body.motion=Vector3.DOWN*(p.motion_guard.MAX_JUMP_RISE+.10)
	var sweep=space.cast_motion(body)
	if sweep.size()!=2 or sweep[0]>=1.: return Vector3.INF
	var feet=at+body.motion*sweep[0]+Vector3.UP*.003
	if feet.y>at.y or not c.residential_space.contains(c,feet) or not p.motion_guard.supported(p,feet): return Vector3.INF
	body.motion=Vector3.ZERO; body.transform.origin=feet+Vector3.UP*.88
	body.collision_mask=11
	return feet if space.intersect_shape(body,1).is_empty() else Vector3.INF

static func patient_transition(p,down: bool,grounded: bool):
	p.target_pos=p.position; p.velocity=Vector3.ZERO; p.grounded=grounded
	p.jump_buffer=0.; p.ground_grace=0.; p.step_supported=false
	p.campaign_pose_history.clear(); p.remote_walk.reset()
	p.trail_accepted_at=-1.; p.trail_rejected_at=-1.
	var guard=p.motion_guard
	guard.travel_credit=0.; guard.air_since=-1.
	if grounded: p.last_safe=p.position
	elif not down:
		# A blocked landing must not grant another jump. Resume the descent
		# without counting the rescue against the flight timeout.
		guard.air_since=Time.get_ticks_msec()/1000.
		guard.peak_y=p.position.y; guard.takeoff_y=p.position.y-guard.MAX_JUMP_RISE

static func settle_patient(c,p,down: bool):
	if not c.active or c.map_kind!="home" or p.collision_mask!=9 or not p.free_remote_walk(): return
	if p.dev_flying or p.dev_noclip or blocked(c,p): return
	if c.five_day.enabled() and c.five_day.false_platform.caught(p.peer_id): return
	if not p.grounded or p.motion_guard.air_since>=0.:
		var feet=patient_landing(c,p)
		if feet.is_finite():
			p.global_position=feet
			p.grounded=true
	patient_transition(p,down,p.grounded)

static func landing(c,p) -> Vector3:
	var start=p.global_position
	var back=Basis(Vector3.UP,p.yaw).z
	var body=c.residential_space.standing_probe(p)
	var space=p.get_world_3d().direct_space_state
	var fallback=Vector3.INF
	for radius in [.75,1.05,1.4,1.8]:
		for i in 16:
			var offset=back.rotated(Vector3.UP,i*TAU/16)*radius
			var at=Ground.floor_at(c,start+offset,.16,1.4)
			if not at.is_finite(): continue
			if c.active and not c.residential_space.contains(c,at): continue
			if not c.active and not preload("res://scripts/campaign/safe07_levels.gd").within_band(start,at,p.motion_guard.FLAT_MAP_TOP): continue
			# Clear the starting obstruction, not the wall, door or fence beyond
			# it. Sweep horizontally before stepping down off a cushion.
			var base=Vector3(start.x,maxf(start.y,at.y),start.z)
			if not c.game.clear_line(base+Vector3.UP*.75,at+Vector3.UP*.75) or not c.game.clear_line(base+Vector3.UP*1.5,at+Vector3.UP*1.5): continue
			# Ignore ankle-height trim that can wedge the feet. A full step
			# of clearance still leaves the upper body blocked by a closed door.
			body.transform.origin=base+Vector3.UP*(.88+p.motion_guard.STEP_HEIGHT); body.motion=offset
			var sweep=space.cast_motion(body)
			if sweep.size()!=2 or sweep[0]<.999: continue
			if not c.residential_space.can_walk_away(c,body,at,.5): continue
			# Prefer stepping down to the floor over sliding along a sofa.
			if at.y<start.y-.2: return at
			if not fallback.is_finite(): fallback=at
	return fallback

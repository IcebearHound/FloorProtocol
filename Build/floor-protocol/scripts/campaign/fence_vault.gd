extends RefCounted
## A vault belongs to the running session, never to a save or checkpoint.
## Physics approves the whole swept capsule before either hand takes weight.
var c
const COST=60.
const DURATION=1.72
const REACH=1.48
var sessions={}

func reset():
	for id in sessions.keys():
		if c.game.players.has(id): finish(c.game.players[id],sessions[id].start)
	sessions.clear()

static func point(row: Dictionary,t: float) -> Vector3:
	var near=row.rail-row.forward*.46
	near.y=row.start.y
	var top=near
	top.y=row.rail.y+.18
	var far=top+row.forward*1.01
	if t<.16: return row.start.lerp(near,smoothstep(0.,.16,t))
	if t<.49: return near.lerp(top,smoothstep(.16,.49,t))
	if t<.73:
		var across=smoothstep(.49,.73,t)
		return top.lerp(far,across)+Vector3.UP*.11*sin(across*PI)
	var drop=smoothstep(.73,1.,t)
	var at=far.lerp(row.end,drop)
	at.y=lerpf(far.y,row.end.y,drop*drop)
	return at

func fence_hit(p) -> Dictionary:
	if not is_instance_valid(p) or not c.Layout.active(c) or p.traversing or p.hidden or p.lift_riding or p.downed or p.captured or p.dev_flying: return {}
	var plan: Rect2=c.map.get_meta("compound_bounds",Rect2())
	var at=c.map.to_local(p.global_position)
	var foot=Vector2(at.x,at.z)
	if absf(at.y)>.75 or not plan.grow(1.7).has_point(foot) or plan.grow(-1.7).has_point(foot): return {}
	var eye=p.global_position+Vector3.UP*1.02
	var forward=Vector3.FORWARD.rotated(Vector3.UP,p.yaw if p.local else p.target_yaw)
	var query=PhysicsRayQueryParameters3D.create(eye,eye+forward*REACH,9,[p.get_rid()])
	var hit=p.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.get_meta("vault_fence",false): return {}
	# The ends at the retracting gates are not traversable faces.
	if hit.normal.dot(forward)>-.58 or absf(hit.normal.dot(hit.collider.global_basis.z))<.95: return {}
	return hit

func reason(p) -> String:
	if p.carrying_cargo() or c.Household.carrying(c.public,p.peer_id): return "先放下手里的货物"
	if p.inventory.busy(p) or p.revive_target!=0 or not c.furniture.session(p.peer_id).is_empty(): return "先结束手上的操作"
	for hold in c.public.get("five_day",{}).get("holds",{}).values():
		if int(hold.get("actor",0))==p.peer_id: return "先松手再攀爬"
	if p.stamina<COST: return "翻墙需要 %d 点体力"%int(COST)
	if not c.residential_space.supported(c,p.global_position): return "先站稳再攀爬"
	return ""

func hint(p) -> String:
	if fence_hit(p).is_empty(): return ""
	var why=reason(p)
	return why if not why.is_empty() else "[ 空格 ] 攀过围墙  ·  体力 −%d"%int(COST)

func input(event: InputEvent,p) -> bool:
	if sessions.has(p.peer_id):
		return event is InputEventKey and not event.is_action("pause") and not event.is_action("fullscreen")
	if not event.is_action_pressed("jump") or not c.actions.talking.is_empty() or fence_hit(p).is_empty(): return false
	var why=reason(p)
	if why.is_empty(): c.request("fence_vault")
	else: c.message(why,2.)
	return true

func free_landing(p,at: Vector3) -> bool:
	if not c.residential_space.clear_position(c,at): return false
	var body=c.residential_space.query(at)
	body.collision_mask=2; body.exclude=[p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(body,1).is_empty()

func clear_arc(p,row: Dictionary) -> bool:
	var space=p.get_world_3d().direct_space_state
	var query=c.residential_space.query(row.start)
	query.exclude=[p.get_rid()]; query.collision_mask=11
	var prev=row.start
	for i in range(1,25):
		var at=point(row,i/24.)
		query.transform.origin=prev+Vector3.UP*.89
		query.motion=at-prev
		var swept=space.cast_motion(query)
		if swept.is_empty() or swept[0]<.999: return false
		prev=at
	return true

func request(id: int):
	var p=c.game.players.get(id)
	if not c.game.authority or c.paused or c.failure or c.life_view.sleeping or sessions.has(id): return
	var hit=fence_hit(p)
	if hit.is_empty(): return
	var why=reason(p)
	if not why.is_empty(): c.send_message(id,why); return
	var body=hit.collider
	var shape=body.get_child(0)
	var half=shape.shape.size.x*.5
	var grip=body.to_local(p.global_position)
	grip.x=clampf(grip.x,-half+.42,half-.42)
	grip.y=shape.position.y+shape.shape.size.y*.5-.026; grip.z=0.
	var forward=-hit.normal.normalized()
	var rail=body.to_global(grip)
	var destination=rail+forward*1.07
	var probe=PhysicsRayQueryParameters3D.create(destination-Vector3.UP*.82,destination-Vector3.UP*2.65,9)
	var floor_hit=p.get_world_3d().direct_space_state.intersect_ray(probe)
	if floor_hit.is_empty() or floor_hit.normal.y<.78 or absf(floor_hit.position.y-p.global_position.y)>.45:
		c.send_message(id,"墙外高低不平，换一段试试。"); return
	destination=floor_hit.position+Vector3.UP*.024
	var row={"start":p.global_position,"rail":rail,"forward":forward,"end":destination,"elapsed":0.}
	for other in sessions.values():
		if other.rail.distance_to(rail)<.83:
			c.send_message(id,"等同伴落地再翻。"); return
	if not free_landing(p,destination) or not clear_arc(p,row):
		c.send_message(id,"上方或落点有障碍，换一段翻。"); return
	begin(p,row)
	c.sync_state()

func begin(p,row: Dictionary):
	sessions[p.peer_id]=row
	p.stamina=maxf(0.,p.stamina-COST)
	p.consume_jump(); p.velocity=Vector3.ZERO; p.crouching=false
	p.campaign_pose_history.clear(); p.traversing=true
	if p.local:
		if c.notice.text in ["上方或落点有障碍，换一段翻。","墙外高低不平，换一段试试。","等同伴落地再翻。","翻墙需要 %d 点体力"%int(COST)]:
			c.notice.text=""; c.notice_time=0.
		c.game.sound.effect("step_metal",-23.,.83)

func finish(p,at: Vector3):
	sessions.erase(p.peer_id)
	p.traversing=false; p.collision_mask=9; p.target_pos=at; p.global_position=at
	p.last_safe=at; p.motion_guard.air_since=-1; p.grounded=true
	p.campaign_pose_history.clear(); p.velocity=Vector3.ZERO
	p.avatar.locomotion="idle"
	if p.local:
		p.camera.position=Vector3.UP*1.59; p.camera.rotation=Vector3(p.pitch,0,0)
		c.game.sound.effect("step",-18.,.87)

func receive(p,remote: Dictionary,pos: Vector3):
	if remote.is_empty():
		if sessions.has(p.peer_id): finish(p,pos)
	elif not sessions.has(p.peer_id): begin(p,remote.duplicate())
	else:
		var local=sessions[p.peer_id]
		local.elapsed=maxf(local.elapsed,remote.elapsed)

func tick(delta: float):
	if c.game.authority and not c.game.practice:
		for p in c.game.players.values():
			if not p.local and not sessions.has(p.peer_id) and p.stamina<p.stamina_limit():
				p.update_stamina(delta,false)
	for id in sessions.keys():
		var p=c.game.players.get(id)
		if not is_instance_valid(p): sessions.erase(id); continue
		var row=sessions[id]
		row.elapsed=minf(DURATION,row.elapsed+delta)
		if not c.game.authority: continue
		var interrupted=p.downed or p.captured
		if row.elapsed<DURATION and not interrupted: continue
		var place=row.end if not interrupted or row.elapsed>DURATION*.6 else row.start
		if not free_landing(p,place):
			place=c.residential_space.restore_position(c,row.start,p.last_safe)
			c.send_message(id,"落点被挡，已退回原处。")
		finish(p,place)
		c.sync_state()

func pose(p) -> bool:
	if not sessions.has(p.peer_id): return false
	var row=sessions[p.peer_id]
	var t=row.elapsed/DURATION
	p.global_position=point(row,t); p.target_pos=p.position; p.velocity=Vector3.ZERO
	p.avatar.locomotion="climb" if t<.49 else "jump"; p.avatar.moving=false
	p.yaw=atan2(-row.forward.x,-row.forward.z); p.face_yaw(p.yaw); p.target_yaw=p.yaw
	if p.local:
		var bend=smoothstep(.18,.5,t)*(1.-smoothstep(.65,.93,t))
		p.camera.position=Vector3.UP*(1.57-.58*bend-.1*sin(PI*smoothstep(.91,1.,t)))
		p.camera.rotation=Vector3(lerpf(p.pitch,-.46*bend,smoothstep(.0,.18,t)*(1.-smoothstep(.78,1.,t))),0.,.032*sin(TAU*t) if c.game.head_bob else 0.)
		p.arm_motion.conceal(); p.lamp.visible=false
	return true

# Use the very same post-animation bones, finger curl and skinned sleeves
# as the freight trolley. First person and observers grip one world rail.
func hands(e) -> bool:
	var id=e.player.peer_id
	if not sessions.has(id): return false
	var row=sessions[id]
	var t=row.elapsed/DURATION
	var grip=smoothstep(.0,.16,t)*(1.-smoothstep(.32,.43,t))
	e.push.active=grip>.001 and e.palms.has("left") and e.palms.has("right")
	if not e.push.active: return true
	var palm=Basis(Vector3.DOWN,row.forward,Vector3.DOWN.cross(row.forward))
	e.push.narrow=false; e.hand_error=0.
	for side in ["left","right"]:
		var x=-1. if side=="left" else 1.
		var pad=e.push.over_rail(e,side,grip,.026)
		var wrist=row.rail+e.player.global_basis.x*x*.218-palm.x*pad.x-palm.y*pad.y
		var loose=e.player.to_global(Vector3(x*.29,1.,-.21))
		var goal=loose.lerp(wrist,grip)
		e.push.targets[side]=goal
		e.reach_with_clavicle(e.chains[side],goal)
		e.solve(side,goal)
		e.orient(e.chains[side].hand,palm*e.palms[side].frame.inverse())
	return true

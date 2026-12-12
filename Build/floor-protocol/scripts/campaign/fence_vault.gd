extends RefCounted
var c
const COST=60.0
const DURATION=3.6
const CLIMB_END=.5
static func point(start: Vector3,end: Vector3,t: float) -> Vector3:
	t=clampf(t,0,1)
	if t<.15: return start.lerp(start.lerp(end,.25),smoothstep(0,.15,t))
	if t<CLIMB_END: return start.lerp(end,.25)+Vector3.UP*lerpf(0,2.6,smoothstep(.15,CLIMB_END,t))
	# The second half pushes off the fence, clears it in an arc, then lands.
	var takeoff=start.lerp(end,.25)+Vector3.UP*2.6
	var jump=(t-CLIMB_END)/(1.0-CLIMB_END)
	var at=takeoff.lerp(end,smoothstep(0,1,jump))
	at.y=lerpf(takeoff.y,end.y,jump*jump)+2.0*jump*(1.0-jump)
	return at
func fence_hit(p) -> Dictionary:
	var from=p.global_position+Vector3.UP*.95
	var forward=Vector3.FORWARD.rotated(Vector3.UP,p.yaw if p.local else p.target_yaw)
	var query=PhysicsRayQueryParameters3D.create(from,from+forward*1.5,9); query.exclude=[p.get_rid()]
	var hit=c.game.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider.get_meta("vault_fence",false): return {}
	return hit
func request(id: int):
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or p.lift_riding or p.carrying_cargo() or c.life_view.sleeping: return
	var existing=c.model.data.get("vaults",{}).get(str(id),{})
	if not existing.is_empty() and float(c.model.data.total_time)-float(existing.start)<DURATION+.2: return
	if p.stamina<COST: c.send_message(id,"攀爬围栏需要 60 点体力，请先休息。"); return
	var hit=fence_hit(p)
	if hit.is_empty(): return
	var forward=-hit.normal; forward.y=0; forward=forward.normalized()
	var destination=hit.position+forward*1.25
	var floor_hit=c.game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(destination+Vector3.UP*2,destination-Vector3.UP*3,9))
	if floor_hit.is_empty() or floor_hit.normal.y<.7: return
	destination=floor_hit.position+Vector3.UP*.02
	if absf(destination.y-p.global_position.y)>.65: c.send_message(id,"围栏另一侧高度差过大，无法安全落地。"); return
	if not c.residential_space.clear_position(c,destination): c.send_message(id,"围栏另一侧没有安全落脚点。"); return
	var skip=[p.get_rid()]
	for node in c.map.get_node("Ground/Compound").find_children("*","StaticBody3D",true,false): skip.append(node.get_rid())
	for i in range(1,15):
		var t=i/14.0; var at=point(p.position,destination,t)
		var shape=c.residential_space.query(at); shape.exclude=skip
		if not c.game.get_world_3d().direct_space_state.intersect_shape(shape,1).is_empty(): c.send_message(id,"上方或落点有障碍，无法翻越。"); return
	if not c.model.data.has("vaults"): c.model.data.vaults={}
	c.model.data.vaults[str(id)]={"from":[p.position.x,p.position.y,p.position.z],"to":[destination.x,destination.y,destination.z],"start":float(c.model.data.total_time)}
	c.public=c.model.public_view(); c.sync_state()
func pose(p) -> bool:
	var row=c.public.get("vaults",{}).get(str(p.peer_id),{})
	if row.is_empty(): return false
	var time=(float(c.public.total_time)-float(row.start))/DURATION
	if time<0: return false
	if time>=1 and c.game.authority:
		var truth=c.model.data.get("vaults",{}).get(str(p.peer_id),{})
		if not truth.get("charged",false):
			p.stamina=maxf(0,p.stamina-COST); truth.charged=true; row.charged=true; c.sync_state()
	if time>1.15: return false
	var start=Vector3(row.from[0],row.from[1],row.from[2]); var end=Vector3(row.to[0],row.to[1],row.to[2])
	var t=clampf(time,0,1); p.position=point(start,end,t); p.target_pos=p.position; p.velocity=Vector3.ZERO
	p.avatar.locomotion="climb" if t<CLIMB_END else "jump" if t<1.0 else "idle"; p.avatar.moving=false
	var direction=end-start; p.rotation.y=atan2(-direction.x,-direction.z); p.yaw=p.rotation.y; p.target_yaw=p.yaw
	if p.local:
		p.camera.position=Vector3(0,1.52,0); p.camera.rotation=Vector3(p.pitch+sin(t*PI)*.18,0,sin(t*TAU)*.035); p.arm_motion.conceal()
	if time>=1: p.last_safe=end; p.motion_guard.air_since=-1; p.campaign_pose_history.clear()
	return true

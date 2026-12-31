extends RefCounted
const PadMotion=preload("res://scripts/pad_motion.gd")
const Climb=preload("res://scripts/campaign/drain_climb.gd")
## Covers animate independently. Only held input advances the host-owned rail.
var c
var riders={}
var shafts={}
var serial=0
const OPEN_TIME=.7
const SPEED=1.6
const INPUT_TIMEOUT=.35
func reset():
	for id in riders.keys(): finish(id,true)
	riders.clear(); shafts.clear()
func drain(p):
	return riders[p.peer_id].get("drain") if riders.has(p.peer_id) else null
func can_mount(p,target) -> bool:
	if not target.has_meta("shaft") or p.downed or p.captured or p.hidden or p.lift_riding or p.traversing or p.restrained(): return false
	return not c.Household.carrying(c.public,p.peer_id) and c.Reach.accessible(p,target)
func hint(key: String,action: String="") -> String:
	var target=c.targets[key]
	if target.collision_layer==0 or not can_mount(c.game.local_player,target): return ""
	if shafts.has(str(target.get_meta("shaft"))): return "同伴正在爬梯"
	return "[ E ] "+(str(target.get_meta("title","使用梯道")) if action.is_empty() else action)
func request(id: int,key: String):
	if not c.game.authority or not c.active or c.paused or c.failure or not c.targets.has(key) or not c.game.players.has(id): return
	var p=c.game.players[id]; var target=c.targets[key]
	if not can_mount(p,target): return
	if c.five_day.enabled():
		var reason=c.five_day.underground.access_reason(key)
		if not reason.is_empty(): c.send_message(id,reason); return
	var shaft=str(target.get_meta("shaft"))
	if shafts.has(shaft): c.send_message(id,"梯道正在使用，请在盖板旁稍候。"); return
	serial+=1; begin(id,key,serial)
	if riders.has(id):
		for peer in c.game.room_peers(): c._access_begin.rpc_id(peer,id,key,serial)
func begin(id: int,key: String,token: int=0):
	if not c.game.players.has(id) or not c.targets.has(key) or riders.has(id): return
	var target=c.targets[key]; var shaft=str(target.get_meta("shaft"))
	var entry=c.map.get_node_or_null("Entrances/"+shaft)
	if not entry or shafts.has(shaft): return
	var p=c.game.players[id]; var down=bool(target.get_meta("descending"))
	var points=PackedVector3Array()
	for name in ["tunnel_position","climb_bottom","climb_top","surface_position"]: points.append(c.map.to_global(entry.get_meta(name)))
	# The short mounting segment also stops when input is released.
	points[3 if down else 0]=p.global_position
	var climb=null
	if c.five_day.enabled() and shaft==c.five_day.underground.SHAFT:
		var iron=c.five_day.underground.iron
		if iron and is_instance_valid(iron.root):
			# The map's old surface marker is outside the locked bathroom.
			# Use the same interior footing as the story interaction.
			if not down: points[3]=c.five_day.approach("hatch")
			climb=Climb.new()
			climb.setup(iron,p,points,down)
	var lengths=PackedFloat32Array([0.0])
	for i in range(1,points.size()): lengths.append(lengths[-1]+points[i-1].distance_to(points[i]))
	var cover=c.map.get_node(entry.get_meta("cover_path")); var animation=cover.get_node("CoverAnimation")
	# A second player must not walk through an occupied opening. Keep a
	# footing at the closed surface for someone already standing on it
	# when the remote opening arrives; the actual rider has mask zero.
	var plank=cover.get_node_or_null("WoodenPanelThickness")
	var floor_body=cover.get_node_or_null("WoodenPanelThickness/AssetCollision")
	var lip=AABB(); var footing=null
	if c.game.players.size()>1 and plank is MeshInstance3D and floor_body is StaticBody3D:
		lip=plank.global_transform*plank.get_aabb()
		footing=floor_body.duplicate(0)
		cover.get_parent().add_child(footing)
		footing.global_transform=floor_body.global_transform
	var layers={}
	for body in cover.find_children("*","StaticBody3D",true,false): layers[body]=body.collision_layer; body.collision_layer=0
	riders[id]={"lip":lip,"footing":footing,"key":key,"token":token,"shaft":shaft,"cover":cover,"animation":animation,"phase":"opening","clock":0.0,"points":points,"lengths":lengths,"distance":lengths[-1] if down else 0.0,"start":p.position,"mask":p.collision_mask,"layers":layers,"input":0.0,"input_age":INPUT_TIMEOUT,"sent_axis":2.0,"send_clock":1.0}
	if climb: riders[id].drain=climb
	shafts[shaft]=id; p.traversing=true; p.velocity=Vector3.ZERO; p.collision_mask=0; p.target_pos=p.position; p.campaign_pose_history.clear()
	cover_pose(riders[id])
	if p.local: c.message("扶稳梯子 · W 上行 / S 下行 · 松开按键停留，可随时反向返回",4)
func cover_pose(state):
	if not is_instance_valid(state.cover): return
	var name="close" if state.phase=="closing" else "open"
	var clock=state.clock if state.phase in ["opening","closing"] else OPEN_TIME
	if state.has("drain"):
		if state.phase=="opening": clock-=state.drain.lead
		# Take up the weight, slow just short of the hinge stop, then settle.
		var t=clampf(clock/OPEN_TIME,0.,1.)
		clock=OPEN_TIME*(smoothstep(0.,.94,t)-.012*smoothstep(.88,.954,t)*(1.-smoothstep(.954,1.,t)))
	clock=clampf(clock,0,OPEN_TIME)
	if state.get("cover_clip","")==name and is_equal_approx(float(state.get("cover_clock",-1.0)),clock): return
	state.cover_clip=name; state.cover_clock=clock
	# Seek only the cover track; pausing gameplay also freezes the lid.
	state.animation.play(name); state.animation.seek(clock,true); state.animation.pause()
func finish(id: int,cancelled: bool=false):
	if not riders.has(id): return
	var state=riders[id]
	if is_instance_valid(state.footing):
		state.footing.collision_layer=0
		state.footing.queue_free()
	if is_instance_valid(state.cover):
		state.phase="closing"; state.clock=OPEN_TIME; cover_pose(state)
		for body in state.layers:
			if is_instance_valid(body): body.collision_layer=int(state.layers[body])
	if c.game.players.has(id):
		var p=c.game.players[id]; p.traversing=false; p.collision_mask=int(state.mask); p.velocity=Vector3.ZERO
		if state.has("drain"): state.drain.release(p)
		if cancelled: p.position=state.start
		p.target_pos=p.position; p.last_safe=p.position; p.motion_guard.air_since=-1; p.grounded=true; p.campaign_pose_history.clear()
	if state.has("drain"): state.drain.iron.answer(0.,0.)
	shafts.erase(state.shaft); riders.erase(id)
func guard_lip(p,motion: Vector2,delta: float) -> Vector2:
	# Brake only the inward component at an occupied rim. Sliding along it,
	# stepping away and the original two-way climb remain independent.
	for rail in riders.values():
		var lip: AABB=rail.lip
		if not lip.has_surface(): continue
		var at=p.global_position-lip.get_center()
		if at.y<-.3 or at.y>1.7: continue
		var half=Vector2(lip.size.x,lip.size.z)*.5+Vector2.ONE*.08
		var pos=Vector2(at.x,at.z)
		var step=pos+motion*delta
		if absf(step.x)>=half.x or absf(step.y)>=half.y: continue
		# Walking straight at the opening should stop, not redirect the
		# player along the rim and onto a nearby chair or fixture.
		if pos.normalized().dot(motion.normalized())<-.87: return Vector2.ZERO
		var axis=0 if absf(pos.x)-half.x>absf(pos.y)-half.y else 1
		if motion[axis]*pos[axis]<0.: motion[axis]=0.
	return motion

func saved_position(id: int,fallback: Vector3) -> Vector3:
	return riders[id].start if riders.has(id) else fallback
func snapshot(id: int) -> Array:
	if not riders.has(id): return []
	var s=riders[id]; return [s.key,s.phase,s.clock,s.token]
func receive(id: int,state: Array,pos: Vector3):
	if state.is_empty():
		if riders.has(id):
			finish(id)
			var p=c.game.players[id]; p.position=pos; p.target_pos=pos; p.last_safe=pos
		return
	if state.size()!=4: return
	if riders.has(id) and int(riders[id].token)!=int(state[3]): finish(id)
	if not riders.has(id): begin(id,str(state[0]),int(state[3]))
	if not riders.has(id): return
	var s=riders[id]; s.phase=str(state[1]); s.clock=float(state[2]); cover_pose(s)
	var p=c.game.players[id]; p.target_pos=pos; p.collision_mask=0
	if p.position.distance_to(pos)>.75: p.position=pos
func local_input(p,delta: float):
	if not riders.has(p.peer_id): return
	var s=riders[p.peer_id]
	var allowed=c.active and not c.paused and not c.failure and c.game.pointer.gameplay() and not c.game.ui_block and not p.inventory.bag_open
	var axis=PadMotion.forward() if allowed else 0.0
	if c.game.authority: set_input(p.peer_id,int(s.token),axis,p.yaw,p.pitch); return
	s.send_clock+=delta
	if not is_equal_approx(axis,s.sent_axis) or s.send_clock>=.1:
		c._access_input.rpc_id(1,int(s.token),axis,p.yaw,p.pitch)
		s.sent_axis=axis; s.send_clock=0.0
func set_input(id: int,token: int,axis: float,yaw: float,pitch: float):
	if not c.game.authority or not riders.has(id) or not c.game.players.has(id): return
	if int(riders[id].token)!=token or not is_finite(axis) or not is_finite(yaw) or not is_finite(pitch): return
	var s=riders[id]; s.input=clampf(axis,-1,1) if c.active and not c.paused and not c.failure else 0.0; s.input_age=0.0
	var p=c.game.players[id]; p.yaw=yaw; p.target_yaw=yaw; p.pitch=clampf(pitch,-1.4,1.4)
func rail_position(s,distance: float) -> Vector3:
	# Round only the approach corners; distance remains under held input.
	# The rung run, both endpoints and a reversal follow the same curve.
	if s.has("drain"):
		for i in range(1,s.points.size()-1):
			var at=s.lengths[i]
			var radius=minf(.245,.45*minf(at-s.lengths[i-1],s.lengths[i+1]-at))
			if radius<.001 or absf(distance-at)>radius: continue
			var t=.5+.5*(distance-at)/radius
			var pivot=s.points[i]
			var a=pivot+pivot.direction_to(s.points[i-1])*radius
			var b=pivot+pivot.direction_to(s.points[i+1])*radius
			return a.lerp(pivot,t).lerp(pivot.lerp(b,t),t)
	for i in range(1,s.points.size()):
		if distance<=s.lengths[i]:
			var length=s.lengths[i]-s.lengths[i-1]
			return s.points[i-1].lerp(s.points[i],clampf((distance-s.lengths[i-1])/maxf(length,.0001),0,1))
	return s.points[-1]
func tick(delta: float):
	if not c.active or c.paused or c.failure:
		for s in riders.values(): s.input=0.0; s.input_age=INPUT_TIMEOUT
		return
	for id in riders.keys():
		var s=riders[id]
		if not c.game.players.has(id) or not is_instance_valid(s.cover): finish(id,true); continue
		var p=c.game.players[id]
		if c.game.authority and (p.downed or p.captured or p.hidden): finish(id,true); continue
		s.clock+=delta; s.input_age+=delta
		if c.game.authority:
			if s.phase=="opening" and s.clock>=OPEN_TIME+(s.drain.lead if s.has("drain") else 0.): s.phase="climbing"; s.clock=0
			elif s.phase=="climbing":
				var axis=float(s.input) if s.input_age<INPUT_TIMEOUT else 0.0
				if p.local and (c.game.ui_block or not c.game.pointer.gameplay()): axis=0.
				if absf(axis)>.001:
					s.distance=clampf(s.distance+axis*SPEED*delta,0,s.lengths[-1])
					p.position=rail_position(s,s.distance); p.target_pos=p.position
					if s.distance<=.0001 or s.distance>=s.lengths[-1]-.0001: s.phase="closing"; s.clock=0; s.input=0.0
			elif s.phase=="closing" and s.clock>=OPEN_TIME:
				finish(id)
				# The lower landing is already the sewer. Never replace it
				# with a second ladder, even during the dawn evacuation.
				var down=bool(c.targets[s.key].get_meta("descending"))
				if not down and s.distance>=s.lengths[-1]-.0001 and c.five_day.enabled():
					c.five_day.air.lost.false_return(c.five_day,p,s.shaft)
				continue
		cover_pose(s)
		if s.has("drain"): s.drain.advance(c,p,s,delta)

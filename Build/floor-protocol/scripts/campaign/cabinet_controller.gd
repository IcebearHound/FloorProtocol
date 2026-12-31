extends RefCounted
## Host owns cabinet occupancy and transitions. Rigs own geometry only.
const Pull=preload("res://scripts/campaign/cabinet_pull.gd")
const Storage=preload("res://scripts/campaign/emergency_storage.gd")
const Policy=preload("res://scripts/campaign/cabinet_policy.gd")
var c
var sessions={}
var storage_users={}
var rig_root: Node
var rigs=[]
var moving_rigs=[]
var rigs_dirty=true
var rig_signature=[]
func invalidate(): rigs_dirty=true
func rig(key: String):
	if key.is_empty() or not is_instance_valid(c.map): return null
	return c.map.get_node_or_null("Cabinets/"+key.replace(":","_"))
func reset():
	if is_instance_valid(rig_root) and rig_root.child_order_changed.is_connected(invalidate): rig_root.child_order_changed.disconnect(invalidate)
	rig_root=null; rigs.clear(); moving_rigs.clear(); rig_signature.clear(); rigs_dirty=true
	sessions.clear()
	storage_users.clear()
	for p in c.game.players.values(): p.hide_cabinet={}
func snapshot(id: int) -> Dictionary:
	return c.game.players[id].hide_cabinet
func receive(p,data: Dictionary,at: Vector3):
	p.hide_cabinet=data.duplicate(); p.target_pos=at
	if p.hidden: p.position=at
func occupied(key: String) -> int:
	for id in sessions:
		if sessions[id].key==key: return id
	return 0
func state(key: String) -> Dictionary:
	var result=c.public.get("flags",{}).get("cabinets",{}).get(key,{}).duplicate(true)
	if c.Layout.base_key(key)=="bath_storage": result.bath_storage=Storage.contents(c.Domestic.flags(c.public,c.Layout.house_for_key(key))).duplicate()
	return result
func write_state(key: String,value: Dictionary):
	if not c.model.data.flags.has("cabinets"): c.model.data.flags.cabinets={}
	c.model.data.flags.cabinets[key]=value
	if c.Layout.base_key(key)=="bath_storage" and value.has("bath_storage"):
		var flags=c.Domestic.flags(c.model.data,c.Layout.house_for_key(key)); flags.bath_storage=value.bath_storage.duplicate(); flags.erase("bath_cache")
	c.model.data.revision+=1; c.public=c.model.public_view()
func clear_exit(p,at: Vector3,hunter: String="") -> bool:
	var query=p.motion_guard.query(at); query.collision_mask=11
	var excluded=[p.get_rid()]
	if not hunter.is_empty():
		for member in c.five_day.Hunt.pursuers(c,p.peer_id):
			var body=c.five_day.actors.get(member)
			if is_instance_valid(body): excluded.append(body.get_rid())
	query.exclude=excluded
	return p.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
func exit_yaw(p,cabinet) -> float:
	# Hallway wardrobes may face a nearby wall. Pick the clearest outward
	# direction so leaving restores a useful view and a walkable heading.
	var origin=p.hide_return+Vector3.UP*1.2
	var best=cabinet.view_yaw(); var clearance=-1.0
	for offset in [0.0,PI/2,-PI/2]:
		var yaw=cabinet.view_yaw()+offset
		var direction=Vector3(-sin(yaw),0,-cos(yaw))
		var query=PhysicsRayQueryParameters3D.create(origin,origin+direction*3,9,[p.get_rid()])
		var hit=p.get_world_3d().direct_space_state.intersect_ray(query)
		var distance=3.0 if hit.is_empty() else origin.distance_to(hit.position)
		if distance>clearance: best=yaw; clearance=distance
	return best
func open_storage(key: String):
	var cabinet=rig(key)
	if not Policy.storage(key) and (not is_instance_valid(cabinet) or not cabinet.get_meta("story_archive",false)): return
	var p=c.game.local_player
	if not is_instance_valid(p): return
	if p.hidden and (p.hide_cabinet.get("key","")!=key or p.hide_cabinet.get("phase","")!="inside"): return
	if occupied(key)!=0 and occupied(key)!=p.peer_id: return
	if not Policy.storage(key):
		c.request("cabinet","archive_open",key); return
	c.request("cabinet","storage_open",key)
	c.open_panel(key)

# A local reach accompanies only an accepted change of intent. The rig
# still owns the motor, separation, world sound and hide transitions.
func door_intent(p,key: String,data: Dictionary,opened: bool):
	var changed=data.get("open",false)!=opened
	data.open=opened
	write_state(key,data); c.sync_state()
	if not changed or p.hidden: return
	var id=p.peer_id
	if p.local: c._door_cue(key,c.session_clock_epoch,id,true)
	elif not c.game.practice and c.ready_peers.has(id): c._door_cue.rpc_id(id,key,c.session_clock_epoch,id,true)

func transact(id: int,value: String,key: String):
	var p=c.game.players[id]
	if value=="storage_close":
		if storage_users.get(id)==key:
			storage_users.erase(id)
			door_intent(p,key,state(key).duplicate(true),key in storage_users.values())
		elif is_instance_valid(rig(key)) and rig(key).get_meta("story_archive",false):
			door_intent(p,key,state(key).duplicate(true),false)
		return
	if (c.paused or c.failure) and Policy.storage(key): return
	if value=="leave" and sessions.has(id):
		var session=sessions[id]
		if session.phase!="inside": return
		if not clear_exit(p,p.hide_return): c.send_message(id,"柜门被挡住了。等外面让出位置。"); return
		session.phase="exit_open"; session.time=0.0; publish(p,session); c.sync_state(); return
	var cabinet=rig(key)
	if not is_instance_valid(cabinet) or p.lift_riding or p.traversing or p.downed: return
	Policy.apply(cabinet)
	if not cabinet.get_meta("can_open",false): return
	var inside=sessions.has(id) and sessions[id].key==key and sessions[id].phase=="inside"
	if p.hidden and not inside: return
	var data=state(key).duplicate(true)
	if value=="interact": value="storage_open" if Policy.storage(key) else "archive_open" if cabinet.get_meta("story_archive",false) else ""
	if not inside and not c.Reach.accessible(p,c.targets[key],2.0): c.send_message(id,"请靠近柜子操作。"); return
	if occupied(key)!=0 and not inside: c.send_message(id,"柜内有人，请等对方出来。"); return
	if value=="archive_open":
		if not cabinet.get_meta("story_archive",false): return
		door_intent(p,key,data,true); return
	if value=="storage_open":
		if not Policy.storage(key): return
		storage_users[id]=key
		door_intent(p,key,data,not inside); return
	if value in ["toggle","open"] and not cabinet.get_meta("open_storage",false):
		if cabinet.can_hide: return
		door_intent(p,key,data,value=="open" or not data.get("open",false)); return
	if Storage.permitted(value):
		if not Policy.storage(key): return
		if storage_users.get(id,"")!=key: return
		var message=Storage.act(c.model,value,data)
		# The cabinet saves independently of the legacy cache action. Credit
		# this visitor's bag (or clear its spent hand) before that first save.
		preload("res://scripts/campaign/physical_items.gd").reconcile(c,id)
		write_state(key,data); c.model.save_game(); c.send_message(id,message); c.sync_state()
		if c.panel.visible and c.modal_key==key: c.open_panel(key)
		return
	if value!="hide" or not cabinet.can_hide or p.hidden: return
	if key in storage_users.values(): c.send_message(id,"请先关闭储物界面。"); return
	var hunter=c.five_day.Hunt.witness(c.five_day,p)
	if hunter.is_empty() and c.five_day.watched_at_closet(p):
		c.send_message(id,"它正看着你。先绕过墙角，再躲进柜子。"); return
	if c.Household.carrying(c.public,id):
		c.send_message(id,"按 G 放下包裹，再按 E 躲进柜子。" if c.five_day.enabled() else "请先放下手提物品。"); return
	if not clear_exit(p,cabinet.exit_position(),hunter): c.send_message(id,"柜门前空间不足，暂时不能进入。"); return
	p.hide_return=cabinet.exit_position(); p.hide_yaw=cabinet.view_yaw()
	p.hide_witnessed=is_instance_valid(c.pursuer) and c.game.clear_line(c.pursuer.global_position+Vector3.UP,p.global_position+Vector3.UP)
	p.hidden=true; p.hide_key="home_wardrobe"; p.collision_mask=0; p.velocity=Vector3.ZERO
	p.hide_look=Vector2.ZERO
	var session={"key":key,"phase":"enter_open","time":0.0,"start":p.position,"yaw":p.yaw,"pitch":p.pitch,"witnessed":p.hide_witnessed}
	if not hunter.is_empty():
		session.hunter=hunter; session.pocket=cabinet.inside_position()
	sessions[id]=session; p.hide_witnessed=true; publish(p,session)
	c.sync_state()
func catch_wardrobe(p,key: String,hunter: String):
	var session={"key":key,"phase":"caught","hunter":hunter,"time":0.,"pocket":p.position}
	sessions[p.peer_id]=session
	p.hide_witnessed=true; publish(p,session)

func intercept(key: String,body,state: Dictionary,delta: float) -> bool:
	return Pull.intercept(self,key,body,state,delta)

func publish(p,session: Dictionary):
	if session.phase in ["enter_open","exit_open"]: c.five_day.Hunt.reset_cover(c,p.peer_id)
	var cabinet=rig(session.key)
	p.hide_cabinet={"key":session.key,"phase":session.phase,"eye":1.35,"lean":0.,"crouched":false}
	if is_instance_valid(cabinet):
		p.hide_cabinet.eye=cabinet.eye_height; p.hide_cabinet.lean=cabinet.eye_offset(); p.hide_cabinet.crouched=cabinet.crouched
	if session.has("hunter"):
		p.hide_cabinet.hunter=session.hunter
		p.hide_cabinet.since=float(c.model.data.total_time)

func tick(delta: float):
	if not is_instance_valid(c.map) or c.paused or c.failure: return
	if not c.map.has_node("Cabinets") and sessions.is_empty(): return
	if c.game.authority:
		for id in storage_users.keys():
			if c.game.players.has(id): continue
			var key=storage_users[id]; storage_users.erase(id)
			var data=state(key).duplicate(true); data.open=key in storage_users.values(); write_state(key,data); c.sync_state()
		for id in sessions.keys():
			if not c.game.players.has(id) or not c.wardrobe.hidden(c.game.players[id]): sessions.erase(id); continue
			var p=c.game.players[id]; var s=sessions[id]; var cabinet=rig(s.key)
			if not is_instance_valid(cabinet) and not s.has("hunter"): sessions.erase(id); continue
			var previous=s.phase
			var spotted=false
			if not s.has("hunter") and previous in ["enter_open","enter"]:
				var hunter=c.five_day.Hunt.witness(c.five_day,p)
				if not hunter.is_empty():
					s.hunter=hunter; s.pocket=cabinet.inside_position(); spotted=true
			match s.phase:
				"enter_open":
					if cabinet.reached_opening(1.0): s.phase="enter"; s.time=0.0
				"enter":
					var duration=1.05 if cabinet.get_meta("large_home_wardrobe",false) else .7
					s.time+=delta; var progress=smoothstep(0,duration,s.time)
					p.position=s.start.lerp(cabinet.inside_position(),progress)
					if cabinet.get_meta("large_home_wardrobe",false): p.position.y=lerpf(s.start.y,cabinet.inside_position().y,smoothstep(0,.4,progress))
					p.yaw=lerp_angle(s.yaw,p.hide_yaw,progress)
					if s.time>=duration: s.phase="close"
				"close":
					p.position=cabinet.inside_position()
					if cabinet.reached_opening(cabinet.closed_gap()):
						s.phase="caught" if s.has("hunter") else "inside"
						s.time=0.; p.hide_witnessed=s.has("hunter") or s.witnessed
				"caught","rattle","pry","reach","drag","blow":
					if Pull.advance(self,p,s,cabinet,delta): continue
					if s.phase!=previous: s.time=0.
				"inside":
					p.position=cabinet.inside_position()
				"exit_open":
					if cabinet.reached_opening(1.0):
						if clear_exit(p,p.hide_return): s.phase="exit"; s.time=0.0
						else: s.phase="inside"; c.send_message(id,"柜门被挡住了。等外面让出位置。")
				"exit":
					var duration=1.05 if cabinet.get_meta("large_home_wardrobe",false) else .7
					s.time+=delta; var progress=smoothstep(0,duration,s.time)
					p.position=cabinet.inside_position().lerp(p.hide_return,progress)
					if cabinet.get_meta("large_home_wardrobe",false): p.position.y=lerpf(cabinet.inside_position().y,p.hide_return.y,smoothstep(.65,1,progress))
					if s.time>=duration:
						p.hidden=false; p.hide_key=""; p.hide_cabinet={}; p.collision_mask=9; p.last_safe=p.position
						# Face the room after leaving, so forward movement clears the
						# doorway instead of immediately walking back into the cabinet.
						p.yaw=exit_yaw(p,cabinet); p.rotation.y=p.yaw; p.target_yaw=p.yaw; p.pitch=s.pitch; p.hide_look=Vector2.ZERO; sessions.erase(id)
						p.motion_guard.air_since=-1; p.campaign_pose_history.clear()
						c.wardrobe.occupied_house.erase(id)
						var data=state(s.key).duplicate(true); data.open=false; write_state(s.key,data)
						c.sync_state(); continue
			p.target_pos=p.position; p.rotation.y=p.yaw; p.target_yaw=p.yaw
			if previous!=s.phase or spotted: publish(p,s); c.sync_state()
	if c.map.has_node("Cabinets"): advance_rigs(delta)
func advance_rigs(delta: float):
	var current=c.map.get_node("Cabinets")
	if rig_root!=current:
		if is_instance_valid(rig_root) and rig_root.child_order_changed.is_connected(invalidate): rig_root.child_order_changed.disconnect(invalidate)
		rig_root=current; rig_root.child_order_changed.connect(invalidate); rigs_dirty=true
	var occupants={}; var poses=[]
	for p in c.game.players.values():
		poses.append([p.peer_id,p.hidden,p.hide_cabinet])
		if p.hidden and not p.hide_cabinet.is_empty(): occupants[str(p.hide_cabinet.get("key",""))]=p
	# Only cabinet flags affect idle rigs; the story clock changes every tick.
	var signature=[c.public.get("flags",{}).get("cabinets",{}).hash(),poses.hash()]
	if rigs_dirty or signature!=rig_signature:
		if rigs_dirty: rigs=rig_root.get_children()
		rigs_dirty=false; rig_signature=signature; moving_rigs.clear()
		for cabinet in rigs:
			if not is_instance_valid(cabinet): continue
			Policy.apply(cabinet); cabinet.set_chapter(c)
			var goal=1.0 if not cabinet.can_hide and cabinet.get_meta("can_open",false) and (cabinet.get_meta("open_storage",false) or c.public.get("flags",{}).get("cabinets",{}).get(cabinet.key,{}).get("open",false)) else 0.0
			var occupant=occupants.get(cabinet.key)
			if is_instance_valid(occupant): goal=1.0 if occupant.hide_cabinet.phase in ["enter_open","enter","exit_open","exit"] or occupant.hide_cabinet.phase in Pull.OPEN else cabinet.closed_gap()
			# Refresh once when an intent changes, including stationary hotspot
			# state. Continue only real motion or outstanding separation work.
			cabinet.advance(goal,delta,occupant.peer_id if is_instance_valid(occupant) else 0)
			if cabinet.needs_advance(goal): moving_rigs.append([cabinet,goal,occupant.peer_id if is_instance_valid(occupant) else 0])
		return
	for i in range(moving_rigs.size()-1,-1,-1):
		var row=moving_rigs[i]; var cabinet=row[0]
		if not is_instance_valid(cabinet): moving_rigs.remove_at(i); continue
		cabinet.advance(row[1],delta,row[2])
		if not cabinet.needs_advance(row[1]): moving_rigs.remove_at(i)
func panel(key: String):
	if c.actions.gathering: return
	if not Policy.storage(key): return
	preload("res://scripts/campaign/storage_ui.gd").build(c,key,"cabinet",Storage.contents(state(key)),Storage.ITEMS,Storage.CAPACITY,"应急物资箱" if c.Layout.base_key(key)=="bath_storage" else "柜内储物")

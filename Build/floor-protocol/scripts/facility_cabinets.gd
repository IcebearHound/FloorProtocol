extends RefCounted
var game
var sessions={}
func begin(p,key: String):
	var rig=game.world.dressing.lockers[key]
	p.hide_cabinet={"key":key,"phase":"enter_open","eye":rig.eye_height,"lean":rig.eye_offset()}; p.hide_look=Vector2.ZERO
	sessions[p.peer_id]={"key":key,"phase":"enter_open","time":0.0,"start":p.position,"yaw":p.yaw,"pitch":p.pitch}
func leave(p):
	if not sessions.has(p.peer_id): return
	var s=sessions[p.peer_id]
	if s.phase!="inside": return
	var q=p.motion_guard.query(p.hide_return); q.exclude=[p.get_rid()]; q.collision_mask=11
	if not p.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty(): game.notify_player(p.peer_id,"柜门前有障碍，请同伴让开。",3); return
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
				if rig.opening>=.98: s.phase="exit"; s.time=0.0
			"exit":
				s.time+=delta; p.position=rig.inside_position().lerp(p.hide_return,smoothstep(0,.7,s.time))
				if s.time>=.7:
					game.expedition.exit_hiding(p); p.yaw=s.yaw; p.pitch=s.pitch; sessions.erase(id); continue
		p.target_pos=p.position; p.rotation.y=p.yaw; p.target_yaw=p.yaw; p.hide_cabinet.phase=s.phase

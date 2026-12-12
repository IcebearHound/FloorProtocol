extends Node

var game: Node
var passes={}
const GRACE=20.0
const MAX_PRESSURE=120.0

func reset():
	passes.clear()
	game.state["locker_checks"]={}

func probability(seconds: float) -> float:
	if seconds<GRACE: return 0.0
	return lerpf(.08,.70,clampf((seconds-GRACE)/100.0,0,1))

func tick(delta: float):
	if not game.authority: return
	for p in game.players.values():
		if p.captured or p.death_until>game.state.elapsed:
			p.hide_pressure=0; cancel_player(p.peer_id)
		elif p.hidden: p.hide_pressure=minf(MAX_PRESSURE,p.hide_pressure+delta)
		else: p.hide_pressure=maxf(0,p.hide_pressure-delta*.75)

func cancel(id: String):
	game.state.get("locker_checks",{}).erase(id)

func cancel_player(peer: int):
	for id in game.state.get("locker_checks",{}).keys():
		if game.state.locker_checks[id].peer==peer: cancel(id)

func sight(pos: Vector3,door: Vector3) -> bool:
	# Check the exterior face; raycasting into the solid cupboard would always fail.
	return pos.z<door.z+.15 and pos.distance_to(door)<4.4 and game.clear_line(pos+Vector3(0,1.25,0),door+Vector3(0,1.25,-.15))

func review(id: String,pos: Vector3,delta: float,paused: bool=false,interrupted: bool=false) -> Dictionary:
	if not game.authority: return {}
	var s=game.state
	var checks=s.get("locker_checks",{})
	if interrupted: cancel(id); return {}
	if checks.has(id):
		var c=checks[id]; var p=game.players.get(c.peer)
		if p==null or not p.hidden or p.hide_key!=c.key or p.captured or p.safe_until>s.elapsed or not sight(pos,c.door):
			cancel(id); return {}
		if paused: c.until+=delta; return c
		if c.stage=="approach" and pos.distance_to(c.front)<.30:
			c.stage="look"; c.until=s.elapsed+3.2
			game.broadcast_sound("locker_tap",c.door)
		elif s.elapsed>=c.until:
			if c.stage=="look" and p.hide_pressure>=60 and game.rng.randf()<lerpf(.2,.6,(p.hide_pressure-60)/60.0):
				c.stage="opening"; c.until=s.elapsed+2.8
				game.broadcast_sound("locker_rattle",c.door)
				game.notify_player(p.peer_id,"门把手在转动。立刻离开！",2.8)
			elif c.stage=="opening":
				game.expedition.exit_hiding(p)
				# Existing execution/custody rules provide the actual consequence.
				game.monsters.begin_execution(p,pos)
				game.log_event("久躲被发现",p.name_tag+" / "+c.key)
				cancel(id); return {}
			else:
				p.hide_check_after=s.elapsed+20; cancel(id); return {}
		return c
	if paused: return {}
	if not passes.has(id): passes[id]={}
	for key in game.world.targets:
		if not key.begins_with("hide_"): continue
		var door=game.world.targets[key].position; door.y=0
		if pos.distance_to(door)>5.5: passes[id].erase(key)
		if not sight(pos,door) or passes[id].has(key): continue
		passes[id][key]=true # One roll per genuine pass, never one roll per frame.
		var p=game.players.get(s.hide_spots.get(key,0))
		if p==null or not p.hidden or p.hide_witnessed or p.safe_until>s.elapsed or s.elapsed<p.hide_check_after: continue
		if checks.values().any(func(c): return c.peer==p.peer_id): continue
		if game.rng.randf()>=probability(p.hide_pressure): continue
		var c={"peer":p.peer_id,"key":key,"stage":"approach","until":s.elapsed+6.0,"door":door,"front":door+Vector3(0,0,-1.05)}
		checks[id]=c; p.hide_check_after=s.elapsed+25
		game.notify_player(p.peer_id,"脚步停了。它正在回头。",3)
		game.log_event("储物柜检查",key+" / "+id)
		return c
	return {}

func status(p) -> String:
	for c in game.state.get("locker_checks",{}).values():
		if c.peer!=p.peer_id: continue
		return "门把手正在转动 · 立刻离开" if c.stage=="opening" else "它停在柜门外" if c.stage=="look" else "脚步折返回来了"
	return "呼吸越来越难压住 · 尽快换地方" if p.hide_pressure>=60 else "不要久留 · 呼吸会引来注意" if p.hide_pressure>=20 else "保持安静"

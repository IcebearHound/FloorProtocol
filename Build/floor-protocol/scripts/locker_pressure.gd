extends Node
const Levels=preload("res://scripts/campaign/safe07_levels.gd")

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

func exterior(key: String) -> Vector3:
	return game.world.dressing.lockers[key].global_basis.z.normalized()

func sight(pos: Vector3,door: Vector3,key: String) -> bool:
	# Step into the aisle rather than into the wall behind the cupboard.
	if pos.distance_to(door)>=4.4: return false
	var face=exterior(key)
	return (pos-door).dot(face)>-.15 and game.clear_line(pos+Vector3.UP*1.25,door+Vector3.UP*1.25+face*.15)

const LISTEN=3.4
const BREATH=1.45
const FORCE=2.8

func check_for(p) -> Dictionary:
	for check in game.state.get("locker_checks",{}).values():
		if check.peer==p.peer_id and check.key==p.hide_key: return check
	return {}

func witness(p,key: String) -> String:
	if not game.monsters.eligible(p): return ""
	var door=game.world.targets[key].position
	var face=exterior(key)
	var chosen=""; var nearest=10.
	for m in game.state.monsters:
		if m.get("pursuing",p.peer_id)!=p.peer_id: continue
		var id="monster_"+str(m.serial)
		if game.state.locker_checks.has(id) or m.mode in ["kill","stun","recover"]: continue
		var v=p.position-m.pos
		var d=v.length()
		if d>=nearest or (m.pos-door).dot(face)<-.15 or not game.monsters.visible_to(m,p): continue
		var facing=Vector3(sin(m.yaw),0,cos(m.yaw))
		if d>2.2 and m.target!=p.peer_id and facing.dot(v.normalized())<.18: continue
		if not game.clear_line(m.pos+Vector3.UP,door+face*.19): continue
		chosen=id; nearest=d
	return chosen

func start_check(id: String,p,saw: bool) -> Dictionary:
	var s=game.state; var key=p.hide_key
	var door=Levels.seated(game.world.targets[key].position)
	var c={"peer":p.peer_id,"key":key,"stage":"approach","until":s.elapsed+(10. if saw else 6.),"door":door,"front":door+exterior(key)*1.05,"witness":saw}
	s.locker_checks[id]=c
	p.hide_check_after=s.elapsed+25
	game.log_event("目击入柜" if saw else "储物柜检查",key+" / "+id)
	return c

func review(id: String,pos: Vector3,delta: float,paused: bool=false,interrupted: bool=false,only_peer: int=0) -> Dictionary:
	if not game.authority: return {}
	var s=game.state
	var checks=s.get("locker_checks",{})
	if interrupted: cancel(id); return {}
	if checks.has(id):
		var c=checks[id]; var p=game.players.get(c.peer)
		if p==null or not p.hidden or p.hide_key!=c.key or p.captured or p.safe_until>s.elapsed:
			cancel(id); return {}
		# A door swinging out during entry can briefly occlude the witness.
		var saw=c.get("witness",false)
		if saw and p.hide_cabinet.get("phase","")!="inside":
			c.until+=delta
			return c
		if not sight(pos,c.door,c.key) and not (saw and c.stage=="approach" and pos.distance_to(c.door)<12.):
			cancel(id); return {}
		if paused: c.until+=delta; return c
		var holding=game.expedition.cabinets.holding(p)
		if c.stage=="approach" and pos.distance_to(c.front)<.42 and sight(pos,c.door,c.key):
			c.stage="look"; c.until=s.elapsed+LISTEN
			c.air=0.; c.armed=not holding
			game.broadcast_sound("locker_tap",c.door)
		elif c.stage=="look":
			# Sprint and hold-breath share Shift. Running into the door must
			# not pass the check by itself: release, then take one steady breath.
			if not holding: c.armed=true
			c.air=float(c.get("air",0.))+delta if holding and c.get("armed",true) else 0.
			if c.air>=BREATH:
				p.hide_check_after=s.elapsed+20
				p.hide_cabinet["calmed"]=s.elapsed+1.8
				game.log_event("屏息避开检查",p.name_tag+" / "+c.key)
				cancel(id); return {}
			if s.elapsed>=c.until:
				if saw or (p.hide_pressure>=60 and game.rng.randf()<lerpf(.2,.6,(p.hide_pressure-60)/60.0)):
					c.stage="opening"; c.until=s.elapsed+FORCE
					game.broadcast_sound("locker_rattle",c.door)
				else:
					p.hide_check_after=s.elapsed+20; cancel(id); return {}
		elif s.elapsed>=c.until:
			if c.stage=="opening":
				var inspector={}
				for m in s.monsters:
					if "monster_"+str(m.serial)==id:
						inspector=m
						break
				game.expedition.exit_hiding(p)
				game.monsters.begin_execution(p,pos,inspector)
				game.log_event("久躲被发现",p.name_tag+" / "+c.key)
			cancel(id); return {}
		return c
	if paused: return {}
	if not passes.has(id): passes[id]={}
	for key in game.world.targets:
		if not key.begins_with("hide_"): continue
		var door=Levels.seated(game.world.targets[key].position)
		if pos.distance_to(door)>5.5: passes[id].erase(key)
		if not sight(pos,door,key) or passes[id].has(key): continue
		passes[id][key]=true # One roll per genuine pass, never one roll per frame.
		var p=game.players.get(s.hide_spots.get(key,0))
		if p==null or not p.hidden or p.safe_until>s.elapsed or s.elapsed<p.hide_check_after: continue
		if only_peer!=0 and p.peer_id!=only_peer: continue
		if p.hide_cabinet.get("phase","") in ["exit_open","exit"]: continue
		if not check_for(p).is_empty() or game.rng.randf()>=probability(p.hide_pressure): continue
		return start_check(id,p,false)
	return {}

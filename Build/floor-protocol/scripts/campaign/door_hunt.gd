extends RefCounted
## One admission, one victim, even when several visitors cross the threshold.
## The host owns both the continuous sight test and the story receipt.
const HIDE_SECONDS=10.0
const RECOVERY=1.55
const STORY={"D1-03":"isolate","D2-01":"escape","D4-01":"escape"}
const Pursuit=preload("res://scripts/campaign/five_day_pursuit.gd")

static func valid(world: Dictionary) -> bool:
	var hunts=world.get("door_hunts",{})
	if not hunts is Dictionary: return false
	var rows=world.get("actors",{})
	for door in hunts:
		var hunt=hunts[door]
		if not hunt is Dictionary or not hunt.get("keys") is Array or hunt.keys.is_empty(): return false
		if hunt.get("mode") not in ["","corner","cabinet"] or hunt.get("task") not in ["","isolate","escape"]: return false
		if not hunt.get("token") is String or not (hunt.get("target") is int or hunt.get("target") is float): return false
		var elapsed=hunt.get("seconds")
		if not (elapsed is int or elapsed is float) or not is_finite(elapsed) or elapsed<0 or elapsed>=HIDE_SECONDS: return false
		for key in hunt.keys:
			var row=rows.get(key)
			if not row is Dictionary or row.get("door_hunt")!=door or row.get("target")!=hunt.target or not row.get("chasing",false): return false
	for key in rows:
		var row=rows[key]
		if not row is Dictionary: return false
		if row.has("door_hunt") and key not in hunts.get(row.door_hunt,{}).get("keys",[]): return false
		if row.has("hunt_post"):
			if not row.hunt_post is Array or row.hunt_post.size()!=3: return false
			for x in row.hunt_post:
				if not (x is int or x is float) or not is_finite(x): return false
	return true

static func for_player(view: Dictionary,id: int) -> Dictionary:
	var current={}
	for hunt in view.get("five_day",{}).get("world",{}).get("door_hunts",{}).values():
		if int(hunt.target)!=id: continue
		if current.is_empty() or hunt.seconds<current.seconds: current=hunt
	return current

# Story escape steps have no handle to operate. Do not point the team
# back at the door, including the brief solo wipe before the retry panel.
static func replaces_objective(view: Dictionary,id: int) -> bool:
	var f=view.get("five_day",{}); var done=f.get("done",{})
	var task=STORY.get(f.get("event",""),"")
	if not task.is_empty() and done.has("open") and not done.has(task): return true
	return not for_player(view,id).is_empty()

# Q publishes a reliable pose immediately, before the next physics tick.
# Never send the old corner clock with an entering or exiting body.
static func reset_cover(c,id: int):
	for hunt in c.model.data.get("five_day",{}).get("world",{}).get("door_hunts",{}).values():
		if int(hunt.target)==id: hunt.mode=""; hunt.seconds=0.

static func victim(w,door: String):
	var c=w.c; var target=c.targets.get(door)
	if not is_instance_valid(target): return null
	var best=null; var seated=false; var nearest=INF
	for p in c.game.players.values():
		if not Pursuit.exposed(p): continue
		var eye=door=="home_door" and w.visitors.peek.watching(p.peer_id)
		if seated and not eye: continue
		var distance=target.global_position.distance_squared_to(p.global_position+Vector3.UP)
		if best==null or (eye and not seated) or distance<nearest or (distance==nearest and p.peer_id<best.peer_id):
			best=p; seated=eye; nearest=distance
	return best

# Called by successful story decisions, never by an animation or state replay.
static func admit(w,keys: Array,opener: int):
	w.set_door("home_door",true,opener)
	begin(w,"home_door",keys)

# Physical handles (including their lock proxies) can bypass the visitor menu.
# A scripted breach or a sound behind an empty door is not an invitation.
static func opened(w,door: String):
	var c=w.c; var f=c.model.data.five_day; var rows=f.world.actors
	if door=="home_door" and f.get("delivery",{}).get("visit",{}).get("mimic",false):
		if rows.get(w.delivery.ACTOR,{}).get("phase","")=="waiting":
			begin(w,door,[w.delivery.ACTOR])
			return
	var keys=[]
	if f.event in ["D4-03","D4-04"]:
		for key in w.intrusion.members():
			var row=rows[key]
			if row.has("door_hunt") or row.has("hunt_post"): continue
			match row.phase:
				"waiting","looking","pounding":
					if door==w.intrusion.DOORS[int(row.room)]: keys.append(key)
				"shutter":
					if door=="garage_front": keys.append(key)
				"inner":
					if door=="hall_door": keys.append(key)
	if w.refuge.active() and not w.refuge.state().is_empty():
		for key in w.refuge.ACTORS:
			var side=w.refuge.ACTORS[key]; var actor=w.actors.get(key)
			if door==w.refuge.DOORS[side] and is_instance_valid(actor) and rows.get(key,{}).get("phase","left")!="left" and actor.position.distance_to(w.refuge.OUTSIDE[side])<=.55:
				keys.append(key)
	if not keys.is_empty(): begin(w,door,keys)

static func begin(w,door: String,keys: Array,resuming: bool=false):
	var c=w.c; var f=c.model.data.five_day; var world=f.world
	if not c.game.authority or keys.is_empty() or world.get("door_hunts",{}).has(door): return
	var leader=str(keys[0]); var row=world.actors[leader]
	var p=c.game.players.get(int(row.target)) if resuming else victim(w,door)
	if not is_instance_valid(p) and not resuming: return
	var id=int(row.target) if resuming else p.peer_id
	var now=float(c.model.data.total_time)
	var task=STORY.get(f.event,"") if leader in ["aunt","fake_courier","group_0","group_1","group_2"] else ""
	if not world.has("door_hunts"): world.door_hunts={}
	world.door_hunts[door]={"target":id,"token":c.member_tokens.get(id,""),"keys":keys,"task":task,"mode":"","seconds":0.0}
	for key in keys:
		var actor=world.actors[key]; var body=w.actor_node(key,actor)
		actor.chasing=true; actor.target=id; actor["door_hunt"]=door
		actor.erase("tell"); body.pursuit.reset()
		if not resuming:
			actor.hit_at=now; actor.until=now+RECOVERY
			body.pursuit.trail=p.global_position; body.pursuit.seen_at=now
			var to=p.global_position-body.global_position
			if Vector2(to.x,to.z).length()>.01: body.rotation.y=atan2(to.x,to.z)
		if task.is_empty() and key!=w.delivery.ACTOR and not actor.has("hunt_post"):
			actor["hunt_post"]=actor.position.duplicate()
	if resuming: return
	if leader=="fake_courier": row["printing"]=true
	row["tell"]={"phase":"hit","id":id,"end":now+.58}
	c.vitals.damage(p,22 if leader=="fake_courier" else 20 if leader in w.refuge.ACTORS else 25,leader,{"admission":true})

# Before this rule shipped some saves already contained a running pursuit.
# Preserve its target without handing out a second contact on load.
static func restore(w):
	var f=w.c.model.data.five_day; var rows=f.world.actors
	if f.world.get("door_hunts",{}).has("home_door"): return
	if f.event in STORY and f.done.has("open") and not f.done.has(STORY[f.event]):
		var keys=w.group_visit.members() if f.event=="D4-01" else ["aunt" if f.event=="D1-03" else "fake_courier"]
		if not keys.is_empty() and rows.get(keys[0],{}).get("chasing",false): begin(w,"home_door",keys,true)
	elif rows.get(w.delivery.ACTOR,{}).get("chasing",false):
		begin(w,"home_door",[w.delivery.ACTOR],true)

static func witness(w,p) -> String:
	var c=w.c
	if not w.enabled() or not c.game.authority: return ""
	var nearest=INF; var watcher=""
	for hunt in c.model.data.five_day.world.get("door_hunts",{}).values():
		if p.peer_id!=int(hunt.target): continue
		for key in hunt.keys:
			var body=w.actors.get(key)
			if not is_instance_valid(body) or not Pursuit.in_view(c,body,p): continue
			var distance=body.global_position.distance_squared_to(p.global_position)
			if distance<nearest: nearest=distance; watcher=key
	return watcher

static func cover(w,hunt,p) -> String:
	if p.hidden:
		if p.hide_key!="home_wardrobe" or p.hide_cabinet.get("phase","inside")!="inside" or p.hide_cabinet.has("hunter"): return ""
		return "cabinet"
	if not Pursuit.exposed(p): return ""
	for key in hunt.keys:
		var body=w.actors.get(key)
		if not is_instance_valid(body) or Pursuit.sees(w.c,body,p): return ""
	return "corner"

static func tick(w,delta: float):
	var c=w.c; var f=c.model.data.five_day
	restore(w)
	var hunts=f.world.get("door_hunts",{})
	for door in hunts.keys():
		var hunt=hunts[door]; var id=int(hunt.target)
		if not hunt.token.is_empty() and c.member_tokens.get(id,"")!=hunt.token:
			var rebound=c.member_tokens.find_key(hunt.token)
			id=int(rebound) if rebound!=null else 0
			hunt.target=id
			for key in hunt.keys: f.world.actors[key].target=id
		var p=c.game.players.get(id)
		if is_instance_valid(p) and not p.downed and not p.captured:
			var mode=cover(w,hunt,p)
			if mode!=hunt.mode or mode.is_empty(): hunt.seconds=0.0
			hunt.mode=mode
			if mode.is_empty(): continue
			hunt.seconds+=delta
			if float(hunt.seconds)+.00001<HIDE_SECONDS: continue
		# No survivor to receipt a solo failure. The ordinary death/retry
		# flow owns the checkpoint, including the original door decision.
		var survivor=null
		for member in c.game.players.values():
			if member.downed or member.captured: continue
			survivor=member
			if member==p: break
		if survivor==null and not c.vitals.team_downed(): continue
		hunts.erase(door)
		finish(w,hunt,0 if survivor==null else survivor.peer_id)

static func finish(w,hunt,id: int):
	var c=w.c; var f=c.model.data.five_day
	for key in hunt.keys:
		var row=f.world.actors[key]; var body=w.actors.get(key)
		row.chasing=false; row.target=0; row.erase("door_hunt"); row.erase("tell"); row.erase("listening")
		if is_instance_valid(body): body.pursuit.reset()
		if id==0:
			row.erase("printing"); row.erase("hunt_post")
			if is_instance_valid(body): Pursuit.stop(body)
		elif not row.has("hunt_post"): row["withdraw_by"]=float(c.model.data.total_time)+6.
	if id==0: return
	if not hunt.task.is_empty():
		var task=w.Rules.find_task(c.model.data,hunt.task)
		w.finish_task(f.event,hunt.task,{"id":id,"online":c.game.players.keys(),"station":task.station,"token":c.member_tokens.get(id,"")})
		return
	if w.delivery.ACTOR in hunt.keys: w.delivery.end_hunt()
	w.commit()

# Return to a scripted guard post, or withdraw a defeated visitor who
# cannot path back through a now-locked house. Never expire a live chase.
static func returning(w,body,state: Dictionary,delta: float) -> bool:
	if state.has("hunt_post"):
		var at=state.hunt_post
		var goal=w.c.ORIGIN+Vector3(at[0],at[1],at[2])
		body.travel_speed=1.9
		if body.near(goal,.28): state.erase("hunt_post"); Pursuit.stop(body)
		else: w.chase_travel(body,goal,delta)
		return true
	if state.has("withdraw_by") and state.phase=="leaving" and float(w.c.model.data.total_time)>=float(state.withdraw_by):
		state.phase="left"; state.erase("withdraw_by")
		return true
	return false

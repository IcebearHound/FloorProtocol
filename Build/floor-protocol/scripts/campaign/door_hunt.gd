extends RefCounted
## One admission per door. Each pursuer owns one resident and an independent
## sight clock. Only the host can assign a target or settle the whole visit.
const HIDE_SECONDS=10.0
const RECOVERY=1.55
const BEDROOM_SIGHT=4.0
const STORY={"D1-03":"isolate","D2-01":"escape","D4-01":"escape"}
const Pursuit=preload("res://scripts/campaign/five_day_pursuit.gd")
enum Start { ADMISSION, RESTORE, ALERT }

static func valid_track(track: Variant) -> bool:
	if not track is Dictionary or track.get("mode") not in ["","corner","cabinet"] or not track.get("token") is String: return false
	var id=track.get("target"); var elapsed=track.get("seconds")
	if not (id is int or id is float) or not is_finite(id) or id<=0 or int(id)!=id: return false
	return (elapsed is int or elapsed is float) and is_finite(elapsed) and elapsed>=0 and elapsed<HIDE_SECONDS

static func valid(world: Dictionary) -> bool:
	var hunts=world.get("door_hunts",{}); var rows=world.get("actors",{})
	if not hunts is Dictionary or not rows is Dictionary: return false
	for door in hunts:
		var hunt=hunts[door]
		if not hunt is Dictionary or not hunt.get("keys") is Array or hunt.keys.is_empty(): return false
		if hunt.get("task") not in ["","isolate","escape"]: return false
		var legacy=not hunt.has("tracks")
		if legacy and not valid_track(hunt): return false
		if not legacy and not hunt.tracks is Dictionary: return false
		var assigned=[]; var members=[]; var slots=[]
		for key in hunt.keys:
			var row=rows.get(key)
			if not row is Dictionary or row.get("door_hunt")!=door or key in members: return false
			members.append(key)
			if legacy:
				if row.get("target")!=hunt.target or not row.get("chasing",false): return false
			elif hunt.tracks.has(key):
				var track=hunt.tracks[key]
				if not valid_track(track) or int(track.target) in assigned or row.has("entry_slot"): return false
				if row.get("target")!=track.target or not row.get("chasing",false): return false
				assigned.append(int(track.target))
			else:
				if row.get("target")!=0 or row.get("chasing",false): return false
				if row.has("entry_slot"):
					var slot=row.entry_slot
					if not (slot is int or slot is float) or not is_finite(slot) or slot!=int(slot) or slot<0 or slot>=hunt.keys.size() or slot in slots: return false
					slots.append(slot)
		if not legacy and assigned.size()!=hunt.tracks.size(): return false
	for key in rows:
		var row=rows[key]
		if not row is Dictionary: return false
		if row.has("door_hunt") and key not in hunts.get(row.door_hunt,{}).get("keys",[]): return false
		if row.has("entry_slot") and not row.has("door_hunt"): return false
		if row.has("hunt_post"):
			if not row.hunt_post is Array or row.hunt_post.size()!=3: return false
			for x in row.hunt_post:
				if not (x is int or x is float) or not is_finite(x): return false
	return true

# A saved view can be presented before the host's first tick upgrades it.
static func tracks(hunt: Dictionary) -> Array:
	return hunt.tracks.values() if hunt.has("tracks") else [hunt]

static func for_player(view: Dictionary,id: int) -> Dictionary:
	var current={}
	for hunt in view.get("five_day",{}).get("world",{}).get("door_hunts",{}).values():
		for track in tracks(hunt):
			if int(track.target)!=id: continue
			if current.is_empty() or track.seconds<current.seconds: current=track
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
		for track in tracks(hunt):
			if int(track.target)==id: track.mode=""; track.seconds=0.

static func victim(w,door: String,assigned: Array=[],nearby: bool=false):
	var c=w.c; var target=c.targets.get(door)
	if not is_instance_valid(target): return null
	var best=null; var seated=false; var nearest=INF
	for p in c.game.players.values():
		if not Pursuit.exposed(p) or p.peer_id in assigned: continue
		var eye=door=="home_door" and w.visitors.peek.watching(p.peer_id)
		if seated and not eye: continue
		var gap=target.global_position-(p.global_position+Vector3.UP)
		var distance=gap.length_squared()
		if nearby and (distance>3.2*3.2 or absf(gap.y)>1.6 or not for_player(c.model.data,p.peer_id).is_empty()): continue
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
	if not c.game.authority or not c.model.flag(door+"_open") or f.world.get("door_hunts",{}).has(door): return
	if door=="home_door" and f.get("delivery",{}).get("visit",{}).get("mimic",false):
		if rows.get(w.delivery.ACTOR,{}).get("phase","")=="waiting":
			begin(w,door,[w.delivery.ACTOR])
			return
	var keys=[]
	var mode=Start.ADMISSION
	if f.event in ["D4-03","D4-04"]:
		for key in w.intrusion.members():
			var row=rows[key]
			if row.has("door_hunt") or row.has("hunt_post"): continue
			match row.phase:
				"waiting","looking","pounding":
					if door==w.intrusion.DOORS[int(row.room)]: keys.append(key)
					# The second west bedroom leaf is NOT the guard's post.
					# Opening it alerts the same guard, without a hit across the room.
					elif door=="bedroom_door" and int(row.room)==0:
						keys.append(key); mode=Start.ALERT
				"shutter":
					if door=="garage_front": keys.append(key)
				"inner":
					if door=="hall_door": keys.append(key)
	if w.refuge.active() and not w.refuge.state().is_empty():
		for key in w.refuge.ACTORS:
			var side=w.refuge.ACTORS[key]; var actor=w.actors.get(key)
			if rows.get(key,{}).has("door_hunt"): continue
			if door==w.refuge.DOORS[side] and is_instance_valid(actor) and rows.get(key,{}).get("phase","left")!="left" and actor.position.distance_to(w.refuge.OUTSIDE[side])<=.55:
				keys.append(key)
	if keys.is_empty() and f.event in ["D5-01","D5-02","D5-03","D5-04"]:
		# Someone already at the latch takes precedence over the street.
		begin(w,door,w.siege.responders(door),Start.ALERT)
		return
	# In the narrow hall the guards wait single file, room 0 at the
	# front. Leave that lane to entrants during the attack recovery.
	if door=="hall_door": keys.sort_custom(func(a,b): return rows[a].room>rows[b].room)
	if door=="garage_front" and keys.size()>1:
		# The nearest lane lunges. Free lanes can pass on either side.
		var first=victim(w,door)
		if first!=null:
			var lane=first.global_position.x-c.ORIGIN.x
			keys.sort_custom(func(a,b): return absf(rows[a].position[0]-lane)<absf(rows[b].position[0]-lane))
	if not keys.is_empty(): begin(w,door,keys,mode)

static func begin(w,door: String,keys: Array,mode: Start=Start.ADMISSION):
	var c=w.c; var f=c.model.data.five_day; var world=f.world
	if not c.game.authority or keys.is_empty() or world.get("door_hunts",{}).has(door): return
	var resuming=mode==Start.RESTORE
	var alert=mode==Start.ALERT
	var leader=str(keys[0]); var now=float(c.model.data.total_time)
	var task=STORY.get(f.event,"") if leader in ["aunt","fake_courier","group_0","group_1","group_2"] else ""
	if not world.has("door_hunts"): world.door_hunts={}
	var hunt={"keys":[],"task":task,"tracks":{}}
	var assigned=[]
	# Freeze the roster before any damage: an impact can lock a player,
	# close the lens, down a teammate, save the game or publish a snapshot.
	for i in keys.size():
		var key=keys[i]
		var actor=world.actors[key]
		var p=c.game.players.get(int(actor.target)) if resuming else victim(w,door,assigned,alert)
		# Only those standing at a door may enter unassigned. Never funnel
		# an entire street into an empty house, or mark a bystander upstairs.
		if alert and p==null: break
		hunt.keys.append(key)
		var body=w.actor_node(key,actor)
		var id=int(actor.target) if resuming else (p.peer_id if p!=null else 0)
		actor["door_hunt"]=door
		actor.erase("tell"); body.pursuit.reset()
		# The street already has its own home route. A temporary post would
		# override the alarm / refuge assignment if the day advances mid-hunt.
		var street=alert and actor.phase=="siege_wait"
		if not street and task.is_empty() and key!=w.delivery.ACTOR and not actor.has("hunt_post"):
			actor["hunt_post"]=actor.position.duplicate()
		if id<=0 or id in assigned:
			# The tail of the attack order is first through the gap.
			enter(actor,keys.size()-1-i,now)
			continue
		assigned.append(id)
		hunt.tracks[key]={"target":id,"token":c.member_tokens.get(id,""),"mode":"","seconds":0.0}
		actor.chasing=true; actor.target=id
		if resuming: continue
		body.pursuit.trail=p.global_position; body.pursuit.seen_at=now
		var to=p.global_position-body.global_position
		if Vector2(to.x,to.z).length()>.01: body.rotation.y=atan2(to.x,to.z)
		if alert:
			actor.until=now
			continue
		actor.hit_at=now; actor.until=now+RECOVERY
		if key=="fake_courier": actor["printing"]=true
		actor["tell"]={"phase":"hit","id":id,"end":now+.58}
	if hunt.keys.is_empty(): return
	world.door_hunts[door]=hunt
	if mode!=Start.ADMISSION: return
	for key in hunt.tracks:
		var p=c.game.players[hunt.tracks[key].target]
		c.vitals.damage(p,22 if key=="fake_courier" else 20 if key in w.refuge.ACTORS else 25,key,{"admission":true})

static func enter(actor: Dictionary,slot: int,now: float):
	actor.chasing=false; actor.target=0; actor["entry_slot"]=slot
	actor.until=now+slot*.72
	actor.erase("tell"); actor.erase("listening")

# Before individual assignments a whole group could have one saved
# target. Keep their contact and elapsed cover; never replay the attack.
static func restore(w):
	var f=w.c.model.data.five_day; var rows=f.world.actors
	for hunt in f.world.get("door_hunts",{}).values():
		if hunt.has("tracks"): continue
		var track={}
		for field in ["target","token","mode","seconds"]:
			track[field]=hunt[field]; hunt.erase(field)
		hunt["tracks"]={hunt.keys[0]:track}
		for i in range(1,hunt.keys.size()):
			enter(rows[hunt.keys[i]],i-1,float(w.c.model.data.total_time))
	if f.world.get("door_hunts",{}).has("home_door"): return
	if f.event in STORY and f.done.has("open") and not f.done.has(STORY[f.event]):
		var keys=w.group_visit.members() if f.event=="D4-01" else ["aunt" if f.event=="D1-03" else "fake_courier"]
		if not keys.is_empty() and rows.get(keys[0],{}).get("chasing",false): begin(w,"home_door",keys,Start.RESTORE)
	elif rows.get(w.delivery.ACTOR,{}).get("chasing",false):
		begin(w,"home_door",[w.delivery.ACTOR],Start.RESTORE)

static func pursuers(c,id: int) -> Array:
	var world=c.model.data.five_day.world; var result=[]
	for hunt in world.get("door_hunts",{}).values():
		for key in hunt.keys:
			if int(world.actors[key].target)==id: result.append(key)
	return result

static func witness(w,p) -> String:
	var c=w.c
	if not w.enabled() or not c.game.authority: return ""
	var nearest=INF; var watcher=""
	for key in pursuers(c,p.peer_id):
		var body=w.actors.get(key)
		if not is_instance_valid(body) or not Pursuit.in_view(c,body,p): continue
		var distance=body.global_position.distance_squared_to(p.global_position)
		if distance<nearest: nearest=distance; watcher=key
	return watcher

static func cover(w,key: String,p) -> String:
	if p.hidden:
		if p.hide_key!="home_wardrobe" or p.hide_cabinet.get("phase","inside")!="inside" or p.hide_cabinet.has("hunter"): return ""
		return "cabinet"
	if not Pursuit.exposed(p): return ""
	var body=w.actors.get(key)
	return "corner" if is_instance_valid(body) and not Pursuit.sees(w.c,body,p) else ""

static func resolved(w,key: String,track: Dictionary,delta: float) -> bool:
	var c=w.c; var id=int(track.target)
	if not track.token.is_empty() and c.member_tokens.get(id,"")!=track.token:
		var rebound=c.member_tokens.find_key(track.token)
		if rebound==null: return true
		id=int(rebound); track.target=id
		c.model.data.five_day.world.actors[key].target=id
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.captured: return true
	var mode=cover(w,key,p)
	if mode!=track.mode or mode.is_empty(): track.seconds=0.0
	track.mode=mode
	if mode.is_empty(): return false
	track.seconds+=delta
	return float(track.seconds)+.00001>=HIDE_SECONDS

# Hiding ends the pursuit, not the guard's watch. An already open door
# won't fire opened() again, and the walk back to hunt_post can be blocked.
static func watch_bedrooms(w):
	var c=w.c; var f=c.model.data.five_day
	if f.event=="D4-04" and f.world.lure.source!="none": return
	for key in w.intrusion.members():
		var row=f.world.actors[key]
		if row.phase not in ["waiting","looking","pounding"] or row.has("door_hunt"): continue
		var door=w.intrusion.DOORS[int(row.room)]
		if f.world.get("door_hunts",{}).has(door): continue
		# Away from an opened bedroom the lure has its own human pursuit.
		if f.event=="D4-04" and not row.has("hunt_post") and not c.model.flag(door+"_open"): continue
		var body=w.actors.get(key)
		if not is_instance_valid(body): continue
		var target=null; var nearest=BEDROOM_SIGHT*BEDROOM_SIGHT
		for player in c.game.players.values():
			if absf(player.global_position.y-body.global_position.y)>1.5: continue
			var gap=body.global_position.distance_squared_to(player.global_position)
			if gap>nearest or not Pursuit.sees(c,body,player): continue
			if gap==nearest and target!=null and player.peer_id>target.peer_id: continue
			target=player; nearest=gap
		if target==null: continue
		# Resume on the actual visible resident, with a fresh cover clock and
		# ordinary attack windup, never another instant opening hit.
		row.target=target.peer_id
		begin(w,door,[key],Start.RESTORE)

static func tick(w,delta: float):
	var c=w.c; var f=c.model.data.five_day
	if c.game.players.is_empty(): return
	restore(w)
	if f.event in ["D4-03","D4-04"]: watch_bedrooms(w)
	var hunts=f.world.get("door_hunts",{})
	for door in hunts.keys():
		var hunt=hunts[door]; var survivor=0
		for key in hunt.tracks.keys():
			var track=hunt.tracks[key]
			if not resolved(w,key,track,delta): continue
			survivor=int(track.target)
			hunt.tracks.erase(key)
			var row=f.world.actors[key]
			row.chasing=false; row.target=0; row.erase("tell"); row.erase("listening")
			var body=w.actors.get(key)
			if is_instance_valid(body): body.pursuit.reset(); Pursuit.stop(body)
		if not hunt.tracks.is_empty(): continue
		# A quick down must not turn the other visitors around on the step.
		# A shut or obstructed door must not block the story indefinitely.
		if not c.vitals.team_downed() and c.model.flag(door+"_open") and hunt.keys.any(func(k):
			var row=f.world.actors[k]
			return row.has("entry_slot") and float(c.model.data.total_time)<row.until+4.
		): continue
		var id=0
		for member in c.game.players.values():
			if member.downed or member.captured: continue
			id=member.peer_id
			if id==survivor: break
		if id==0 and not c.vitals.team_downed(): continue
		hunts.erase(door)
		finish(w,hunt,id)

static func finish(w,hunt,id: int):
	var c=w.c; var f=c.model.data.five_day
	for key in hunt.keys:
		var row=f.world.actors[key]; var body=w.actors.get(key)
		row.chasing=false; row.target=0; row.erase("door_hunt"); row.erase("entry_slot"); row.erase("tell"); row.erase("listening")
		if is_instance_valid(body): body.pursuit.reset()
		if id==0:
			row.erase("printing"); row.erase("hunt_post")
			if is_instance_valid(body): Pursuit.stop(body)
		elif not row.has("hunt_post") and row.phase!="siege_wait": row["withdraw_by"]=float(c.model.data.total_time)+6.
	if id==0: return
	if not hunt.task.is_empty():
		var task=w.Rules.find_task(c.model.data,hunt.task)
		w.finish_task(f.event,hunt.task,{"id":id,"online":c.game.players.keys(),"station":task.station,"token":c.member_tokens.get(id,"")})
		return
	if w.delivery.ACTOR in hunt.keys: w.delivery.end_hunt()
	w.commit()

# Unassigned visitors use swept walking, never pursuit. File through the
# narrow front leaf, then peel off into the open side of the foyer.
static func move_inside(w,body,state: Dictionary,delta: float):
	var c=w.c; var door=state.door_hunt
	if not state.has("entry_slot") or float(c.model.data.total_time)<state.until:
		Pursuit.stop(body); return
	var slot=int(state.entry_slot)
	var target=c.targets[door].global_position
	var goal=target
	var through=true
	if door=="home_door":
		var porch=c.Layout.home_point(c,"Visitor"); var inside=c.Layout.home_point(c,"EntryInside")
		var inward=inside-porch; inward.y=0; inward=inward.normalized()
		var side=Vector3(-inward.z,0,inward.x)
		var offset=body.global_position-inside
		var depth=inward.dot(offset); var across=side.dot(offset)
		# Let the actual leaf clear the waiting bodies: moving even one
		# capsule while the door sweeps out can push it into its neighbour.
		if depth< -.62 and w.reinforcement.opening("front")<.90:
			Pursuit.stop(body); return
		if depth< -1.22 and absf(across)>.09:
			goal=porch
			through=false
		elif depth< -.62:
			goal=inside-inward*.58
			through=false
		elif across<.66:
			goal=inside+side*.75-inward*.49
			through=false
		else:
			goal=inside+side*(2.23 if slot==0 else 1.03)+inward*(.35 if slot<2 else -.36)
	elif door=="garage_front":
		if body.global_position.z>target.z and w.reinforcement.opening("shutter")<.95:
			Pursuit.stop(body); return
		# The shutter spans three lanes. Keep each visitor in its own.
		goal=c.ORIGIN+Vector3(state.hunt_post[0],state.hunt_post[1],state.hunt_post[2]-3.5)
		through=body.global_position.z<target.z-.3
	elif door=="hall_door":
		# The interaction point swings into the garage with the leaf.
		# Walk up the actual step along the fixed centre of the doorway.
		body.max_step=.48
		var sill=c.ORIGIN+w.Space.point(c,"A02",Vector3(-13.03,.57,-25.6))
		if body.global_position.x<sill.x and w.reinforcement.opening("inner")<.94:
			Pursuit.stop(body); return
		through=body.global_position.x>sill.x+.35
		goal=sill+Vector3(.47,0,0)
		if through: goal+=Vector3(.18,0,-.56 if slot==0 else .38)
	else:
		var at=state.hunt_post; var direction=target-(c.ORIGIN+Vector3(at[0],at[1],at[2]))
		direction.y=0; direction=direction.normalized()
		goal.y=c.ORIGIN.y+float(at[1])
		goal+=direction*(1.65-slot*.64)
	# Story capsules collide with the house, not the residents. Once
	# across, stop short if someone is standing in the chosen spot.
	if through and (body.near(goal,.12) or (door!="hall_door" and resident_ahead(c,body,goal))):
		state.erase("entry_slot")
		Pursuit.stop(body); return
	body.travel_speed=2.32
	body.move_direct(goal,delta,.015)

static func resident_ahead(c,body,goal: Vector3) -> bool:
	for p in c.game.players.values():
		if p.hidden: continue
		var gap=p.global_position-body.global_position
		if gap.length_squared()<.65*.65 and gap.dot(goal-body.global_position)>0: return true
	return false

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

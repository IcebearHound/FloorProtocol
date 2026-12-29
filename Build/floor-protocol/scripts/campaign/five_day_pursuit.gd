extends RefCounted
## One per resident. The host alone retains the trail, the committed direction
## and the intended body. A save or a returning peer cannot resume a pending hit.
const TELL=.58
const RECOVER=.72
const COOLDOWN=1.8
var origin=Vector3.INF
var trail=Vector3.INF
var heard_at=-100.0
var seen_at=-100.0
var step_at=-100.0
var bearing=0.0
var offer={}
var swing={}
var last_cue=""
var listening=false
var scrape_until=-1.0
var clink=Vector3.INF
var clink_until=-1.

func reset():
	origin=Vector3.INF; trail=Vector3.INF; clink=Vector3.INF
	heard_at=-100.0; seen_at=-100.0; step_at=-100.0
	last_cue=""; offer={}; swing={}; listening=false; scrape_until=-1.0

static func exposed(p) -> bool:
	return is_instance_valid(p) and not p.downed and not p.captured and not p.hidden and not p.traversing and not p.lift_riding and not p.restrained()

static func sees(c,body,p,alert: bool=false) -> bool:
	return exposed(p) and in_view(c,body,p,alert)

# The cabinet reserves its occupant before the entry animation starts.
# Until they have crossed the sill, the body can still be seen walking in.
static func in_view(c,body,p,alert: bool=false) -> bool:
	var diff=p.global_position-body.global_position
	var distance=diff.length()
	if distance>(14.0 if p.crouching else 24.0): return false
	var forward=Vector3(sin(body.rotation.y),0,cos(body.rotation.y))
	if distance>2.3 and not alert and forward.dot(diff.normalized())<.12: return false
	return c.game.clear_line(body.global_position+Vector3.UP*1.46,p.global_position+Vector3.UP*(.96 if p.crouching else 1.42))

func watching(c,body,p,state: Dictionary) -> bool:
	return state.get("chasing",false) and state.phase!="left" and swing.get("phase","") not in ["miss","hit"] and sees(c,body,p)

# Only an exposed pursuer samples a clatter. Door scripts, searches with
# fixed routes and committed blows own their bodies until they are done.
func hear(c,body,at: Vector3):
	if not swing.is_empty() or not offer.is_empty(): return
	var ear=body.global_position+Vector3.UP*1.45
	if ear.distance_to(at)>12. or absf(ear.y-at.y)>2.1 or not c.game.clear_line(ear,at): return
	clink=at
	clink_until=float(c.model.data.total_time)+.24

func follow(w,body,state: Dictionary,delta: float):
	var c=w.c; var now=float(c.model.data.total_time)
	state.erase("listening")
	var first=not origin.is_finite()
	if first: origin=body.global_position; bearing=body.rotation.y
	if not swing.is_empty():
		# Do not turn after committing, even when somebody else runs past.
		present_target(c,body,c.game.players.get(swing.id),1.6)
		return
	var best=INF; var target=null; var seen=false; var running=false
	for p in c.game.players.values():
		if state.has("door_hunt") and p.peer_id!=int(state.target): continue
		if not exposed(p): continue
		var distance=body.global_position.distance_to(p.global_position)
		if distance>24: continue
		var tracked=int(state.target)==p.peer_id
		# The visitor knows whom they were just speaking to. Losing that
		# first sighting does not give them sight through a wall.
		var visible=sees(c,body,p,tracked and ((first and distance<6) or now-seen_at<.35))
		var speed=Vector2(p.velocity.x,p.velocity.z).length()
		if not visible:
			# Sample footsteps, not the player's exact position every frame.
			if speed>3.3 and distance<=16.: running=true
			if now<step_at or speed<.65 or (p.crouching and speed<1.9): continue
			if distance>(16.0 if speed>3.3 else 6.5): continue
		var score=distance-(2.0 if tracked else 0.0)+(25.0 if not visible else 0.0)
		if score<best:
			best=score; target=p; seen=visible
	if clink.is_finite():
		if now<=clink_until and not first and not seen and not running and now>=float(state.until):
			target=null
			trail=clink
			heard_at=now
			step_at=now+.56
			var turn=trail-body.global_position
			bearing=atan2(turn.x,turn.z)
		clink=Vector3.INF
	if target!=null:
		state.target=target.peer_id; trail=target.global_position
		bearing=body.rotation.y
		if seen: seen_at=now
		else: heard_at=now; step_at=now+.42
	var age=now-maxf(seen_at,heard_at)
	if now<float(state.until):
		stop(body); return
	# Pursue between swings but stop short of the camera. A visitor
	# queued behind another cannot reach through their shoulders.
	var waiting=seen and not body.hopping and c.model.data.five_day.event=="D4-01" and w.group_visit.crowded(body,target)
	# If the intended victim is already within reach, do not close the
	# last half-metre through a different resident's camera on cooldown.
	var ready=seen and not waiting and present_target(c,body,target,1.6)
	if waiting or (ready and (now-float(state.hit_at)>COOLDOWN or offer.distance<=1.05 or (state.has("door_hunt") and w.Hunt.resident_ahead(c,body,target.global_position)))):
		var to=target.global_position-body.global_position
		if Vector2(to.x,to.z).length()>.02: body.rotation.y=atan2(to.x,to.z)
		stop(body); return
	if target==null and c.vitals.team_downed():
		stop(body); return
	var goal=trail
	if not trail.is_finite() or (age>6.8 and not state.has("door_hunt")):
		# Retrace to the place of contact instead of camping the hiding place.
		goal=origin
		if body.near(origin,.6) and not body.hopping:
			stop(body); body.rotation.y=bearing+sin(now*1.1)*1.06
			return
	elif not seen and body.near(trail,.55) and not body.hopping:
		state["listening"]=true
		stop(body); body.rotation.y=bearing+sin(age*1.75)*1.48
		return
	body.travel_speed=4.4 if seen or age<1.5 else 2.65 if age<4.0 else 1.55
	w.chase_travel(body,goal,delta)

static func stop(body):
	body.moving=false; body.velocity=Vector3.ZERO; body.avatar.locomotion="idle"

# A scene may offer only contacts that satisfy its own room, route, alarm,
# refuge or door rules. Repeating that check on impact preserves those rules.
func present_target(c,body,p,reach: float,damage: int=25) -> bool:
	if not exposed(p) or body.hopping or (not swing.is_empty() and swing.id!=p.peer_id): return false
	var diff=p.global_position-body.global_position
	if diff.length()>reach or absf(diff.y)>1.15: return false
	if not c.game.clear_line(body.global_position+Vector3.UP,p.global_position+Vector3.UP): return false
	if offer.is_empty() or diff.length()<offer.distance:
		offer={"id":p.peer_id,"instance":p.get_instance_id(),"distance":diff.length(),"damage":damage}
	return true

func resolve(w,key: String,body,state: Dictionary):
	if not state.chasing and origin.is_finite():
		state.erase("listening"); reset()
	if offer.is_empty() and swing.is_empty():
		if state.has("door_hunt") and float(state.get("tell",{}).get("end",0))>float(w.c.model.data.total_time): return
		state.erase("tell"); return
	var c=w.c; var now=float(c.model.data.total_time)
	var candidate=offer; offer={}
	if not swing.is_empty() and (swing.role!=state.phase or swing.chase!=state.chasing):
		reset(); state.erase("tell"); return
	if swing.is_empty():
		if now-float(state.hit_at)<=COOLDOWN: return
		var p=c.game.players.get(candidate.id)
		if not exposed(p): return
		var diff=p.global_position-body.global_position
		var direction=atan2(diff.x,diff.z) if Vector2(diff.x,diff.z).length()>.02 else body.rotation.y
		swing={"phase":"windup","id":candidate.id,"instance":candidate.instance,"yaw":direction,"end":now+TELL,"role":state.phase,"chase":state.chasing}
		state["tell"]={"phase":"windup","id":swing.id,"end":swing.end}
	stop(body); body.rotation.y=swing.yaw
	if now<swing.end: return
	if swing.phase!="windup":
		swing={}; state.erase("tell"); return
	# One decision per tick. A late frame, a door, stepping outside the arc
	# or even reusing a peer ID must never turn a miss into a delayed hit.
	var target=c.game.players.get(swing.id)
	var connects=not candidate.is_empty() and candidate.instance==swing.instance and now-swing.end<.25 and exposed(target)
	if connects:
		var diff=target.global_position-body.global_position; diff.y=0
		connects=diff.length()<.25 or diff.normalized().dot(Vector3(sin(swing.yaw),0,cos(swing.yaw)))>.64
	state.hit_at=now; swing.phase="miss"; swing.end=now+RECOVER
	if connects and c.vitals.damage(target,candidate.damage,key): swing.phase="hit"
	state["tell"]={"phase":swing.phase,"id":swing.id,"end":swing.end}

func present(c,body,state: Dictionary):
	if state.get("listening",false) and state.chasing and state.phase!="left":
		if not listening:
			listening=true; scrape_until=float(c.public.total_time)+1.8
			c.game.sound.spatial("step_scrape",body.global_position,-21)
	else: listening=false
	var cue=state.get("tell",{})
	if cue.is_empty() or state.phase=="left":
		last_cue=""; return
	var remaining=float(cue.end)-float(c.public.total_time)
	var stamp=str(cue.phase)+":"+str(cue.end)
	if stamp==last_cue or remaining<=0: return
	last_cue=stamp
	if cue.phase=="windup":
		body.play_action("windup",remaining)
		c.game.sound.spatial("attack_breath",body.global_position,-18)
	else:
		# The contact pose has already been reached. Only play the follow-through.
		body.play_action("attack",minf(.48,remaining))
		var animation=body.avatar.animation
		if is_instance_valid(animation) and animation.current_animation=="motion/attack":
			animation.seek(animation.current_animation_length*.5,true)
			animation.speed_scale*=.5
		if cue.phase=="miss": c.game.sound.spatial("cloth",body.global_position,-18)
		elif is_instance_valid(c.game.local_player) and c.game.local_player.peer_id!=int(cue.id): c.game.sound.spatial("attack_hit",body.global_position,-19)

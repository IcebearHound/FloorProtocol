extends RefCounted
## The two walks home share an escape contract, not a detection rule.
## All choices live in JSON primitives. No frame RNG, path or camera reads.
const INK="D1-05"
const ASH="D2-03"
const LINGER=2.48
const REACH=1.32
const BELL_DRAW=.98
const BELL_RUSH=11.65
const FIRST_STOP=4.4
const LAST_STOP=1.65
const STARE_GAIN=1.56
const STARE_FADE=.56

static func leg(f: Dictionary) -> String:
	match f.get("event",""):
		INK:
			if f.done.has("paper_map") and not f.done.has("store"): return INK
		ASH:
			if f.done.has("power") and not f.done.has("charge"): return ASH
	return ""

static func random_stream(seed_value: int,index: int) -> RandomNumberGenerator:
	var rng=RandomNumberGenerator.new()
	rng.seed=(seed_value*9631+index*60317+11177)
	return rng

static func route(event: String,seed_value: int) -> Dictionary:
	var white=event==ASH
	var rng=random_stream(seed_value,402 if white else 207)
	return {
		"event":event,"peer":0,"mode":"track","time":0.,"age":0.,
		"exit":rng.randf_range(6.5,8.4) if white else rng.randf_range(9.,12.5),
		"lead":rng.randf_range(9.4,11.6) if white else rng.randf_range(11.1,14.1),
		"pace":rng.randf_range(6.94,7.81) if white else rng.randf_range(5.45,5.92),
		"bell":rng.randf_range(7.6,8.6) if white else rng.randf_range(9.76,12.66),
		"warning":rng.randf_range(1.21,1.59),
		"delay":rng.randf_range(.48,.71) if white else rng.randf_range(.88,1.12),"quiet":0,"noted":0.,
		"stare":0.,"force":0.,"rush":0.,"attempt":0,"outcome":""
	}

static func change(s: Dictionary,state: String):
	s.mode=state
	s.time=0.

static func finish(s: Dictionary,why: String):
	if s.mode in ["gone","retreat","hit"]: return
	s.outcome=why
	change(s,"gone" if s.mode=="track" else "hit" if why=="caught" else "retreat")

static func miss(s: Dictionary):
	s.force=0.
	change(s,"miss")

# The coat stops for the whole street, but two residents cannot pool
# half a glance each. A completed sighting survives looking away.
static func record_eyes(s: Dictionary,dt: float,eyes: Array):
	if eyes.is_empty() and not s.has("stares"): return
	var durations=s.get("stares",{})
	for owner in durations.keys():
		if durations[owner]>=1. or owner in eyes: continue
		durations[owner]-=dt*STARE_FADE
		if durations[owner]<=0.: durations.erase(owner)
	for owner in eyes:
		durations[owner]=minf(1.,durations.get(owner,0.)+dt*STARE_GAIN)
	s.stares=durations

# Project a duplicate only. The saved runner can have a different seat
# after Continue, even once the chase is over and its AI has stopped.
static func project(s: Dictionary,members: Dictionary):
	if s.is_empty(): return
	var runner=s.get("token","")
	var durations=s.get("stares",{})
	s.erase("token"); s.erase("stares")
	s.runner_peer=0; s.witnesses=[]
	for peer in members:
		var owner=members[peer]
		if owner==runner and not runner.is_empty(): s.runner_peer=peer
		if durations.get(owner,0.)>=1.: s.witnesses.append(peer)

static func running(s: Dictionary) -> bool:
	return not s.is_empty() and s.mode not in ["track","gone","retreat","hit"]

# Lock once, before the arm goes up. A full 5 m/s sprint should just
# outrun the hand; losing speed or stopping in the lane is dangerous.
static func bell_runout(gap: float) -> float:
	var head_start=gap+5.*BELL_DRAW
	return minf(26.,(head_start-2.05)*BELL_RUSH/(BELL_RUSH-5.))

# Speed request in metres/second. Collision, targets, capture and escape
# are resolved by the authoritative walk in the actual street.
static func step(s: Dictionary,dt: float,gap: float,clear: bool,watched: bool,noisy: bool,echo_gap: float=-1.,eyes: Array=[]) -> float:
	if s.mode in ["gone","track"]: return 0.
	s.time+=dt; s.age+=dt
	var t=float(s.time)
	if s.mode in ["retreat","hit"]:
		if t>=LINGER: change(s,"gone")
		return 0.
	if s.age>46. or gap>32. and s.mode not in ["snatch","rush"]:
		finish(s,"distance")
		return 0.
	if s.mode=="wake":
		if t>s.delay: change(s,"closing")
		return 0.
	if s.mode=="rush":
		if t>s.rush:
			miss(s)
			return 0.
		return BELL_RUSH if s.event==ASH else 9.6
	if s.mode=="miss":
		if t>1.42:
			if s.attempt>=2: finish(s,"sidestep")
			else: change(s,"closing")
		return 0.
	if s.event==INK:
		# Eye contact can cancel the reach up to the instant the foot
		# leaves the ground. A longer glance buys time to turn back.
		if watched and clear:
			record_eyes(s,dt,eyes)
			s.stare=minf(1.,s.stare+dt*STARE_GAIN)
			if s.mode!="held": change(s,"held")
			s.force=maxf(0.,s.force-dt*3.)
			return 0.
		if s.mode=="held":
			record_eyes(s,dt,[])
			s.stare=maxf(0.,s.stare-dt*STARE_FADE)
			if s.stare<=0.: change(s,"closing")
			return 0.
	if s.mode=="snatch":
		if t>=(BELL_DRAW if s.event==ASH else .86):
			s.attempt+=1
			change(s,"rush")
		return 0.
	if s.event==INK:
		if gap<3.46 and clear:
			change(s,"snatch")
			return 0.
		s.force=minf(1.,s.force+dt*.8)
		var pace=s.pace+2.71*smoothstep(6.,14.,gap)
		return lerpf(2.46,pace,smoothstep(.0,1.,s.force))
	# The boots keep coming after yours stop. Brake at the last sound,
	# not at the current position of someone quietly backing away.
	if echo_gap<0.: echo_gap=gap
	var last=s.quiet>0
	if s.mode=="call":
		if t>=s.warning:
			s.noted=0.
			change(s,"listen")
			return 0.
		var room=maxf(0.,echo_gap-(LAST_STOP if last else FIRST_STOP))
		var pace=6.4*(1.-smoothstep(.54,s.warning,t))
		if last: pace=6.1*smoothstep(.22,.38,t)*(1.-smoothstep(.86,s.warning,t))
		return minf(pace,room/maxf(dt,.001))
	if s.mode=="listen":
		s.noted=move_toward(s.noted,1. if noisy and clear else 0.,dt*(1. if noisy and clear else 2.))
		if s.noted>=.21:
			s.quiet=0
			change(s,"snatch")
		elif t>1.88:
			s.quiet+=1
			if s.quiet>=2: finish(s,"silence")
			else: change(s,"lost")
		return 0.
	if s.mode=="lost":
		if t>.96: change(s,"closing")
		return 0.
	# Older walks saved a longer first bell distance. Never give the
	# second warning from the same spot as the first one.
	var toll=3.75 if last else minf(8.6,s.bell)
	if echo_gap<.92 or (clear and echo_gap<=toll):
		change(s,"call")
		return 0.
	return (s.pace+1.8*smoothstep(7.,14.,echo_gap))*smoothstep(.02,.44,t)

static func hint(s: Dictionary,peer: int) -> String:
	if not running(s) or int(s.peer)!=peer: return ""
	if s.mode in ["snatch","rush"]: return "向侧面闪开" if s.event==ASH or s.mode=="rush" else "回头盯住红伞"
	if s.event==INK:
		if s.mode in ["closing","wake"]: return "按住 Alt 回望红伞"
	elif s.mode=="call": return "铃在响，停步或按 Ctrl 蹲行"
	elif s.mode=="listen": return "它还在听，停步或按 Ctrl 蹲行"
	return ""

static func point_ok(point: Variant) -> bool:
	if not point is Array or point.size()!=3: return false
	for n in point:
		if not (n is float or n is int) or not is_finite(n) or absf(n)>512.: return false
	return true

static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("event","") not in [INK,ASH]: return false
	if s.get("mode","") not in ["track","wake","closing","held","call","listen","lost","snatch","rush","miss","hit","retreat","gone"]: return false
	if s.event==INK and s.mode in ["call","listen","lost"] or s.event==ASH and s.mode=="held": return false
	if s.get("outcome") not in ["","gate","ride","caught","distance","safe","cover","silence","sidestep"]: return false
	for key in ["peer","age","time","exit","lead","pace","bell","warning","delay","noted","quiet","stare","force","rush","attempt"]:
		var n=s.get(key)
		if (not n is float and not n is int) or not is_finite(n) or n<0.: return false
	if s.has("token") and (not s.token is String or s.token.length()!=64 or int(s.peer)==0): return false
	if s.has("stares"):
		if s.event!=INK or not s.stares is Dictionary: return false
		for owner in s.stares:
			if not owner is String or owner.length()!=64: return false
			var duration=s.stares[owner]
			if not (duration is float or duration is int) or not is_finite(duration) or duration<0. or duration>1.: return false
	if s.pace<5. or s.pace>8. or s.rush>2.4 or s.force>1. or s.stare>1.: return false
	if s.exit>13. or s.lead>15. or s.warning>1.6 or s.delay>1.2 or s.bell>13.: return false
	if s.has("first") and not point_ok(s.first): return false
	if s.has("veer"):
		if not (s.veer is float or s.veer is int) or absf(s.veer)!=1.: return false
		if s.event!=ASH or s.quiet!=2 or s.outcome!="silence" or s.mode not in ["retreat","gone"]: return false
	if s.mode=="track": return not s.has("at")
	if s.mode=="gone": return true
	if s.mode in ["rush","snatch"] and not point_ok(s.get("lock")): return false
	var yaw=s.get("yaw")
	if not (yaw is float or yaw is int) or not is_finite(yaw): return false
	return point_ok(s.get("at")) and point_ok(s.get("echo"))

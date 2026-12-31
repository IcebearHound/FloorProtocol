extends RefCounted
## One player's sounds on the host. Only the short HUD cue crosses the wire;
## movement and landing samples are neither client claims nor save data.
const PERIOD=72.
const START=52.
const WALK_RATE=6.
const RUN_RATE=16.
const DEVICE_RATE=5.
const LANDING=.55 # Higher than a stair tread.
var cue=""
var cue_until=0.
var heard_until=0.
var peak=-INF
var revision=-1
var sampled=-1.
var last_step=-1.
var advised=-1.
var door=""
var door_at=-1.

static func active(s: Dictionary) -> bool:
	return s.rules.has("quiet") and fmod(float(s.elapsed),PERIOD)>=START

func burst(g,p,source: String,points:=20.) -> bool:
	if not active(g.state): return false
	var announce=cue.is_empty()
	cue=source
	cue_until=g.state.elapsed+1.5
	g.violate(p,points,"静默时段："+source+"声暴露了你。",announce)
	return true

func shout(g,p):
	# Nearby speech is heard now, not a radio queued three seconds from now.
	heard_until=g.state.elapsed+1.5
	g.director.add_pressure(4)
	burst(g,p,"喊话")

func toggle_door(g,p,key: String):
	# A normal passage is safe. Only successful manual reversals count.
	var now=g.state.elapsed
	if door==key and now-door_at<2. and now>=door_at:
		if burst(g,p,"摔门",12.): heard_until=now+1.
	door=key
	door_at=now

func playback(g,p,delta: float) -> bool:
	# The 3 s fuse is silent. Playback can straddle the start of a quiet
	# window; log that use once, never a second charge for pressing Play.
	var s=g.state
	if not s.noise_active or s.get("noise_owner",0)!=p.peer_id or not active(s): return false
	var charge=DEVICE_RATE*delta
	if not s.get("noise_counted",false):
		g.violate(p,charge,"静默时段：设备仍在响。",false)
		s.noise_counted=true
	else: p.exposure=minf(100.,p.exposure+charge)
	if cue.is_empty(): cue="设备"
	return true

func tick(g,p,delta: float) -> bool:
	var s=g.state
	var now=float(s.elapsed)
	if revision!=p.position_revision or not is_equal_approx(sampled,now-delta):
		peak=-INF
		last_step=-1.
		revision=p.position_revision
	sampled=now
	var y=p.position.y if p.local else p.last_safe.y
	var landed=p.grounded and peak-y>=LANDING
	peak=-INF if p.grounded else maxf(peak,y)
	if not active(s) or g.director.Car.aboard(s,p):
		cue=""
		return false
	if now>=cue_until: cue=""
	if landed:
		heard_until=now+1.
		burst(g,p,"落地")

	# Same audible gait as the listener. Slow steps, crouching, air time
	# and a stale guest pose cannot build exposure.
	var playing=playback(g,p,delta)
	var speed=Vector2(p.velocity.x,p.velocity.z).length()
	if not p.grounded or p.crouching or speed<=1.8 or p.dev_flying or p.dev_noclip: return playing or landed
	if not p.local and Time.get_ticks_msec()*.001-p.last_packet>.2: return playing or landed
	var rate=RUN_RATE if speed>3.5 else WALK_RATE
	if now-delta-last_step>.35:
		g.violate(p,rate*delta,"静默时段：脚步太响。",false)
		if now>=advised:
			g.notify_player(p.peer_id,"脚步太响。蹲着走，或停下来。",2.)
			advised=now+PERIOD-fmod(now,PERIOD)
	else: p.exposure=minf(100.,p.exposure+rate*delta)
	last_step=now
	if cue.is_empty() or cue in ["设备","脚步"]:
		cue="脚步"
		cue_until=now+.35
	return true

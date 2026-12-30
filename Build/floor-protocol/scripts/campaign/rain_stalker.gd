extends RefCounted
## Only the host owns the listener, accumulated neglect and the hidden
## outcome. The stream contains the same coat, wet steps and tell either way.
const Score=preload("res://scripts/campaign/rain_score.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Street=preload("res://scripts/campaign/updraft.gd")
const View=preload("res://scripts/campaign/rain_street.gd")
const DRAW=1.28
const FADE=2.6
const FOCUS=1.14
const REACH=1.02
var row={}
var stage: View
var slot=-1
var window=Vector2.ZERO
var spent=false
var probe=0.
var rest=0.
var ignored={}
var runner
var danger=false
var next=0.
var foot=Vector3.ZERO
var lock=Vector3.ZERO

func reset():
	clear()
	ignored.clear()
	slot=-1
	rest=0.
	probe=0.
	remove_view()

func clear():
	row={}
	runner=null
	danger=false

func remove_view():
	if is_instance_valid(stage):
		stage.hide()
		stage.queue_free()
	stage=null

func present(w,live: Dictionary,dt: float):
	if live.is_empty() or live.event!=w.c.public.five_day.event or w.c.failure:
		if is_instance_valid(stage): remove_view()
		return
	if is_instance_valid(stage) and stage.slot!=live.slot: remove_view()
	if not is_instance_valid(stage):
		stage=View.new()
		w.root.add_child(stage)
		stage.arrival(w.c,live)
	stage.follow_trail(live,w.c.game.local_player,dt)

func open(w,f) -> bool:
	if not Score.eligible(f) or Score.pursued(f) or f.event_seconds<2.2: return false
	var air=w.air
	if not air.storm.front.is_empty() or not air.wake.wave.is_empty() or not air.drums.is_empty(): return false
	if f.event=="D3-02" and not f.world.has("updraft"): return false
	if f.event=="D4-02" and not f.world.get("procession",{}).get("claimed",false): return false
	if f.event=="D3-03" and f.world.get("pizza",{}).get("active",false): return false
	return true

func outside(w,p,f) -> bool:
	if not Street.in_street(w,p,12.): return false
	var c=w.c
	if p==c.game.local_player and c.game.ui_block: return false
	if f.event=="D1-05" and p.global_position.distance_to(w.approach("shop"))<22.: return false
	if f.event=="D2-02" and p.global_position.distance_to(w.approach("laundry_counter"))<16.: return false
	return true

func tick(w,dt: float):
	var c=w.c
	if not c.game.authority or c.paused: return
	var f=c.model.data.five_day
	rest=maxf(0.,rest-dt)
	if not row.is_empty():
		if row.event!=f.event or not open(w,f) or not is_instance_valid(runner) or c.game.players.get(row.peer)!=runner:
			clear()
		elif row.phase=="dry":
			row.t+=dt
			if row.t-row.since>=FADE: clear()
		elif not outside(w,runner,f): clear()
		else: advance(c,dt)
		return
	var index=floori(f.elapsed/Score.PERIOD)
	var beat=f.elapsed-index*Score.PERIOD
	var seed_value=int(c.model.data.seed)
	if slot!=index:
		window=Score.window(seed_value,index)
		# Reloading mid-window must not put the player back into a lunge.
		spent=not Score.linked(seed_value,index) or slot<0 and beat>=window.x
		slot=index
	if spent or rest>0. or beat<window.x or beat>=window.y-Score.FALLBACK: return
	probe-=dt
	if probe>0.: return
	probe=.32
	if not open(w,f): return
	var ids=c.game.players.keys()
	if ids.is_empty(): return
	var roll=Score.Rules.random_stream(seed_value,8129+slot*13)
	var offset=roll.randi_range(0,ids.size()-1)
	for i in ids.size():
		var p=c.game.players[ids[(i+offset)%ids.size()]]
		if not outside(w,p,f): continue
		if p==c.game.local_player and is_instance_valid(w.rain) and is_instance_valid(w.rain.weather):
			var weather=w.rain.weather
			if weather.wait>0. or is_instance_valid(weather.active) or not weather.stable(p): continue
			if weather.clock and weather.clock.stop_at>=0: continue
		if offer(c,f,p,roll): return

func offer(c,f,p,roll) -> bool:
	var front=Ground.flat(Ground.forward(p))
	if front.length()<.78: return false
	var angle=roll.randf_range(.23,.34)*(-1. if roll.randf()<.5 else 1.)
	var span=roll.randf_range(10.8,14.6)
	for yaw in [angle,-angle,angle*.54]:
		var way=front.normalized().rotated(Vector3.UP,yaw)
		var at=Ground.road(c,p.global_position+way*span)
		if not at.is_finite() or not Ground.watching(c,p,at+Vector3.UP*1.53,.79): continue
		if not c.game.clear_line(p.global_position+Vector3.UP*.34,at+Vector3.UP*.34): continue
		var close=false
		for other in c.game.players.values():
			if other.global_position.distance_squared_to(at)<16.: close=true
		if close: continue
		spent=true
		foot=at
		runner=p
		row={"event":f.event,"slot":slot,"peer":p.peer_id,"origin":at,"way":-way,
			"t":0.,"since":0.,"phase":"watch","gaze":0.,"steps":[],"count":0}
		return true
	return false

func change(phase: String):
	row.phase=phase
	row.since=row.t
	if phase=="dry": rest=Score.RECOVERY+FADE

func vanish(c):
	# No roll per frame, no compulsory "real one" after a run of fakes.
	var watched=row.gaze>=FOCUS
	var misses=int(ignored.get(row.peer,0))
	var odds=.20 if watched else .44+.16*misses
	ignored[row.peer]=0 if watched else mini(2,misses+1)
	danger=Score.Rules.random_stream(int(c.model.data.seed),11197+slot*17).randf()<odds
	change("fade")
	next=row.t+1.02+(.91 if watched else 0.)

func advance(c,dt: float):
	row.t+=dt
	var elapsed=row.t-row.since
	var feet=runner.global_position
	var gap=Ground.flat(feet-foot).length()
	if gap>23. or absf(feet.y-foot.y)>1.12:
		change("dry")
		return
	match row.phase:
		"watch":
			if row.t>.33 and Ground.watching(c,runner,foot+Vector3.UP*1.49,.984): row.gaze+=dt
			if row.t>=3.4 or gap<6.1: vanish(c)
		"fade","steps":
			if row.t<next: return
			if row.phase=="fade": change("steps")
			var way=Ground.flat(feet-foot).normalized()
			if way.is_zero_approx(): way=row.way
			if elapsed>8.6 or not c.game.clear_line(foot+Vector3.UP*.91,feet+Vector3.UP*.91):
				change("dry")
				return
			if row.count>0 and gap<=2.96:
				lock=Ground.floor_at(c,feet)
				if not lock.is_finite() or not clear_path(c,foot,lock) or not stamp(c,foot,way):
					change("dry")
					return
				change("draw")
				next=row.t+DRAW-.37
				return
			# First impression exactly under the vanished figure. Each new
			# step homes on the runner, not on the point where they started.
			var stride=0. if row.count==0 else .74
			if not stamp(c,foot+way*stride,way):
				change("dry")
				return
			next=row.t+lerpf(.39,.165,smoothstep(1.,9.,row.count))
		"draw":
			# The last two steps can only land on the original line.
			if row.t>=next and elapsed<DRAW:
				var way=Ground.flat(lock-foot).normalized()
				if not way.is_zero_approx() and not stamp(c,foot.lerp(lock,.48),way):
					change("dry")
					return
				next+=.19
			if elapsed<DRAW: return
			change("dry")
			if not danger or Ground.flat(feet-lock).length()>REACH or absf(feet.y-lock.y)>.48: return
			if not clear_path(c,foot,lock) or not c.game.clear_line(foot+Vector3.UP*.91,feet+Vector3.UP*.91): return
			var harm=minf(9.,maxf(0.,runner.health-1.))
			if harm>0.: c.vitals.damage(runner,harm,"",{"kind":"umbrella"})

func clear_path(c,a: Vector3,b: Vector3) -> bool:
	var lift=Vector3.UP*.036
	return c.residential_space.valid_motion(c,a+lift,b+lift)

func stamp(c,guess: Vector3,way: Vector3) -> bool:
	var to=Ground.floor_at(c,guess,.24,.27)
	if not to.is_finite() or not clear_path(c,foot,to): return false
	var side=way.cross(Vector3.UP)*(.106 if row.count%2 else -.106)
	var hit=Ground.floor_hit(c,to+side,.13,.15)
	if hit.is_empty(): return false
	foot=to
	row.count+=1
	# Redundant tail survives a missed pose packet without sending the walk.
	row.steps.append([row.count,row.t,hit.position,hit.normal,way])
	if row.steps.size()>4: row.steps.pop_front()
	return true

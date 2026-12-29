extends "res://dev/qa_inbreath_street.gd"
## Use the blackout street, real campaign clock, ordinary camera and HUD.
const Score=preload("res://scripts/campaign/rain_score.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")

func _initialize():
	episode="Blackout"
	run.call_deferred()

func blackout():
	var f=c.model.data.five_day
	var seed_value=int(c.model.data.seed)
	var stalker=w.air.stalker
	var first=1
	while not Score.linked(seed_value,first) or Score.Rules.random_stream(seed_value,11197+first*17).randf()>=.20: first+=1
	var window=Score.window(seed_value,first)
	f.elapsed=first*Score.PERIOD+window.x-3.6
	f.event_seconds=6.
	var ready=false
	for pos in [Vector3(24,.16,-60),Vector3(24,.16,-74),Vector3(-32,.16,-59),Vector3(-30,.16,-37),Vector3(-27,.16,-13)]:
		var feet=Ground.road(c,c.ORIGIN+pos)
		if not feet.is_finite(): continue
		c.rehouse_player(p.peer_id,feet+Vector3.UP*.025)
		if not stalker.outside(w,p,f): continue
		for bearing in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
			p.yaw=atan2(-bearing.x,-bearing.z); p.pitch=-.08
			var roll=Score.Rules.random_stream(seed_value,8129+first*13)
			roll.randi_range(0,0)
			if not stalker.offer(c,f,p,roll): continue
			stalker.reset()
			ready=true
			break
		if ready: break
	if not check(ready,"a supported lane on the current street"): return
	c.public=c.model.public_view()
	if visual:
		w.rain.weather.cancel()
		w.rain.weather.wait=0.
	var health=p.health
	var seen={}
	for i in 1450:
		await physics_frame
		var row=stalker.row
		if row.is_empty():
			if seen.has("dry"): break
			continue
		var phase=row.phase
		if phase=="watch" and row.t<1.42: continue
		if phase=="steps":
			p.pitch=-.36
			if row.count<10: continue
		if phase=="draw":
			p.pitch=-.54
			if row.t-row.since<.34: continue
		if seen.has(phase): continue
		seen[phase]=true
		print("TRAIL ",phase," on ",row.slot," feet=",p.global_position-c.ORIGIN," t=",row.t," marks=",row.count)
		if phase=="draw":
			check(stalker.danger,"the sidestep is tested against a live strike")
			check(w.air.guide(c).size()==3,"the runner gets the sidestep cue")
			if visual: check(not stalker.stage.coat.visible and stalker.stage.steps.size()>=6,"wet soles remain after the coat")
		if phase in ["watch","steps","draw"]: await take("trail-"+phase)
		if phase=="draw": Input.action_press("right")
		if phase=="dry": Input.action_release("right")
	Input.action_release("right")
	check(seen.keys()==["watch","fade","steps","draw","dry"],"complete scheduled street sequence")
	check(p.health==health and not p.restrained(),"a step to the side leaves the mark behind")
	check(stalker.row.is_empty() and not is_instance_valid(stalker.stage),"the street clears")

extends RefCounted
## Stagger expensive background viewports in simulation time. The live
## monitor bypasses this clock, including the first frame after a switch.
var next_slot=-INF
var sampled_frame=-1
var last_time=-INF
var catch_up_at=-INF
var channel_count=0

func next(channels: Array, samples: Dictionary, now: float, frame: int) -> String:
	if now-last_time>=1.0 or now<last_time:
		# A clock jump may owe every channel one image. Drain one per draw,
		# never fabricate intermediate frames for the missing seconds.
		catch_up_at=now
		next_slot=now
	last_time=now
	if channels.size()!=channel_count:
		channel_count=channels.size()
		next_slot=now
	if channel_count==0 or frame==sampled_frame: return ""
	var oldest=""
	var age=0.0
	for key in channels:
		var elapsed=now-float(samples.get(key,-INF))
		if elapsed>=1.0 and elapsed>age:
			oldest=key
			age=elapsed
	if oldest.is_empty(): return ""
	if now<next_slot and now!=catch_up_at: return ""
	var interval=1.0/channel_count
	# Account for uneven frame times without letting a slow frame produce
	# a burst. The age check above also applies after leaving the live feed.
	next_slot=maxf(now+interval*.5, minf(now,next_slot)+interval)
	sampled_frame=frame
	return oldest

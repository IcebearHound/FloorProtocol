extends RefCounted
## Observe edges, not input. A client that joins on a later snapshot
## must not play previous footfalls, nails or latch strikes.
const Motion=preload("res://scripts/campaign/five_day_chicken_motion.gd")
var previous={}
var previous_step=0
var shutter_gap=-1.

func snapshot(s: Dictionary,holds: Dictionary) -> Dictionary:
	return {
		"slide":s.get("broken",false) and not s.get("release_pending",false),
		"land":s.get("fallen",false) and float(s.get("scene",0.))-float(s.get("fell_at",-1.))>=.48,
		"wrap":3. if s.get("wrapped",false) else float(holds.get("wrap",{}).get("progress",0.)),
		"glass":3. if s.get("glass_fixed",false) else float(holds.get("glass",{}).get("progress",0.)),
		"bolt":3. if s.get("bolt_fixed",false) else float(holds.get("bolt",{}).get("progress",0.)),
		"carrier":int(s.get("carrier",0)),
	}

func reset(f: Dictionary):
	var s=f.get("world",{}).get("night",{})
	previous=snapshot(s,f.holds if f.event=="D3-06" else {})
	previous_step=-1 if s.get("started",false) else 0
	shutter_gap=-1.

func present(n,s: Dictionary,travel: float):
	var c=n.c
	var f=c.public.five_day
	if f.event!="D3-06": return
	var audio=c.game.sound
	var now=snapshot(s,f.holds)
	var latch=n.w.reinforcement.hardware.inner[0].global_position
	var floor_at=n.bird.global_position
	if int(s.sound)>n.heard:
		match int(s.sound):
			1,2: audio.spatial("door_knock",n.fracture.impact,-15)
			3:
				audio.spatial("patio_impact",n.fracture.impact,-6)
				audio.spatial("slat_unroll",c.targets.garage_front.global_position,-17)
			4:
				audio.spatial("slat_reply",latch,-9)
				audio.spatial("door",latch,-18)
	if now.slide and not previous.slide: audio.spatial("lock_slide",n.fracture.impact,-14)
	var gap=n.w.reinforcement.opening("shutter")
	if shutter_gap>=.025 and gap<.025 and s.get("shutter_manual",false):
		audio.spatial("slat_catch",c.targets.garage_front.global_position,-13)
	shutter_gap=gap
	var step=floori(travel/Motion.STEP)
	if s.started and not s.fallen and previous_step>=0 and step>previous_step:
		var foot=floor_at+n.chicken.basis*Vector3(.078 if step%2 else -.078,.026,-.12)
		audio.spatial("talon_"+str(step%5),foot,-12 if step%5==0 else -8)
	previous_step=step
	if now.land and not previous.land: audio.spatial("wing_drop",floor_at,-9)
	for at in [.08,1.1,2.22]:
		if previous.wrap<at and now.wrap>=at:
			audio.spatial("cloth",floor_at,-14)
			break
	if now.carrier!=previous.carrier and not s.disposed:
		audio.spatial("cargo_pickup" if now.carrier else "cargo_place",n.package.global_position,-17)
	var boards=mini(7,floori(now.glass*7./3.+.08))
	if boards>floori(previous.glass*7./3.+.08):
		audio.spatial("plank_seat",n.boards.get_child(boards-1).global_position,-17 if boards%2 else -20)
	for part in [[.12,"ratchet"],[1.16,"lock_cam"],[1.67,"lock_slide"],[2.83,"case_clasp"]]:
		if previous.bolt<part[0] and now.bolt>=part[0]: audio.spatial(part[1],latch,-14)
	previous=now

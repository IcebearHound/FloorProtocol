extends "res://dev/qa_observation.gd"
## Real D3-02 approach, dialling, lesson and inventory. Slow only the
## player's look at the counter. No state, clock or camera substitution.
var guiding=false
var first_approach=true

func watch():
	super.watch()
	if c.public.five_day.event!="D3-02": return
	var r=c.five_day.clinic.demo.hands.reception
	if r.active and r.cue=="clear" and r.door==1. and job=="wheelchair": guiding=true

func aim(target: Node3D):
	var ward=c.five_day.clinic
	if job=="extension" and first_approach and target==c.targets.five_medical_phone:
		first_approach=false
		await super.aim(c.targets.five_medical_nurse)
		var r=ward.demo.hands.reception
		for i in 110:
			if r.indicate>.99: break
			await step()
		await capture_endpoint("direct")
		print("WARD_GUIDE guest=",r.guest," cue=",r.cue," elapsed=",r.elapsed," actor=",p.global_position-c.ORIGIN," switch=",r.handset-c.ORIGIN," reach=",r.wrist_error)
		check(r.guest==p.peer_id and r.indicate>.98 and r.wrist_error<.01 and r.handset.distance_to(ward.phone.global_position)<.08,"nurse indicates actual switch to the arriving operator")
		check(ward.phone.state=="calling" and not c.public.five_day.done.has("extension") and not is_instance_valid(ward.extension_view),"pointing never answers or selects a line")
	await super.aim(target)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	var ward=c.five_day.clinic
	var r=ward.demo.hands.reception
	match task_id:
		"label":
			if not check(shots.has("receipt") and r.lift>0.,"nurse rests her hand at the counter for receipt"): return false
		"wheelchair":
			await aim(c.targets.five_medical_nurse)
			await step(20)
			await capture_endpoint("halt")
			if not check(guiding and r.guest==0 and r.stop>.98 and r.wrist_error<.01,"guide the occupied chair, then raise a palm toward the open door"): return false
		"extension":
			await aim(c.targets.five_medical_nurse)
			await step(23)
			await capture_endpoint("acknowledge")
			if not check(not first_approach and r.cue=="upstairs" and r.indicate==0. and r.support>.99 and r.lift>0. and r.wrist_error<.01,"06 brings the hand back down; her gaze now directs us upstairs"): return false
	return true

func demonstrate() -> bool:
	if not await super.demonstrate(): return false
	var hands=c.five_day.clinic.demo.hands
	return check(not hands.reception.active and hands.offering,"no idle greeting can override the lesson or signed card")

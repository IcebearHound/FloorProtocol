extends "res://dev/qa_facility_walk.gd"
## The same facility save and route controls. Default: keep running through
## the first rush, use H if injured. --step reacts only to visible side keys.
const Cue=preload("res://scripts/pursuit_cue.gd")
const Care=preload("res://scripts/campaign/facility_care.gd")
var hp=100.
var turns=0
var can_detour=false
var signaled=false
var used=false
var sighted={}
var countered=false

func push():
	var before=float(p.get_meta("deflected_until",0.))
	await click(game.hud.canvas,Vector2(720,450),MOUSE_BUTTON_LEFT)
	var until=float(p.get_meta("deflected_until",0.))
	return check(until>before and until>game.state.elapsed,"visible counter deflects the approaching attacker")

func face_grip(warning: Dictionary,deadline: float):
	var s=game.state
	if warning.text=="C   回头":
		await tap(KEY_C)
		while p.turn_phase<1. and not stopped() and s.elapsed<deadline: await super.advance()
	var until=s.elapsed+1.45
	while not stopped() and s.elapsed<until and s.mimic_active and s.elapsed>=s.get("recoil_until",0.):
		face(s.mimic+Vector3.UP*1.55)
		await super.advance()

func advance():
	await super.advance()
	if not guide.campaign_facility() or stopped(): return
	var cue=Cue.mark(game,p)
	var stepping="--step" in OS.get_cmdline_user_args()
	var crossing="--cross" in OS.get_cmdline_user_args()
	# Brake at the visible warning, not after the key has been released.
	# At a stair turn, sprinting through the reaction frames can carry us
	# out of the marked lane and straight back into it before we sidestep.
	if stepping and not crossing and (cue.get("text")=="等它冲过" or not cue.get("options",[]).is_empty()):
		brake()
	if cue.has("kind") and not sighted.has(cue.text):
		sighted[cue.text]=true
		print("LINE ",game.state.elapsed," ",cue," p ",p.position)
		await floor_test.shot("cue-"+str(sighted.size()))
	if stepping and p.hold_key=="" and cue.get("grip",0.)>.24:
		brake()
		await face_grip(cue,game.state.elapsed+.5)
		print("STARE ",game.state.elapsed," until ",game.state.get("recoil_until",0.)," hp=",p.health)
	elif stepping and not crossing and cue.get("text")=="等它冲过":
		var clear_by=game.state.elapsed+2.5
		while not stopped() and game.state.elapsed<clear_by and Cue.mark(game,p).get("text")=="等它冲过":
			await super.advance()
	elif stepping and not cue.get("options",[]).is_empty():
		for i in 10: await super.advance()
		var keys=Cue.mark(game,p).get("options",[])
		if keys.size():
			turns+=1
			await tap(KEY_D if 1 in keys else KEY_A)
			print("SHIFT ",game.state.elapsed," ",p.sidestep.side," active=",p.sidestep.active(p))
			await floor_test.shot("side-"+str(turns))
			# Don't sprint straight back across the lane after dodging.
			# --cross retains that risky route as a control.
			if not crossing:
				Input.action_release("forward"); Input.action_release("sprint")
				var limit=game.state.elapsed+2.5
				var safe=false
				while not stopped() and game.state.elapsed<limit:
					var warning=Cue.mark(game,p)
					if warning.get("kind")!="brute": break
					if not safe and warning.get("text")=="等它冲过":
						safe=true
						await floor_test.shot("clear-"+str(turns))
					await super.advance()
				print("PASS LANE ",game.state.elapsed," clear=",safe," hp=",p.health)
				check(safe and p.health==hp,"let the charging pursuer pass before returning to the route")
	if p.health!=hp:
		print("CONDITION ",game.state.elapsed," ",hp," -> ",p.health," at ",p.position)
		hp=p.health
		await floor_test.shot("health-"+str(int(hp)))
	if can_detour and not signaled and p.health<p.max_health() and p.inventory.amount("aid",p)==0 and game.state.medical_uses>0:
		signaled=true
		await tap(KEY_H)
		print("DETOUR ",game.state.elapsed," ",guide.selected)

# A quicker arrival can bring the gaze attack into the middle of a
# four-second valve turn. Let go, look back and pick up at the last click.
func operate(key: String,seconds: float) -> bool:
	if not key in game.facilities.VALVES or not "--step" in OS.get_cmdline_user_args():
		return await super.operate(key,seconds)
	if not await travel(key): return false
	var s=game.state
	var deadline=s.elapsed+seconds+10.
	var point=game.world.targets[key].position
	var shot=false
	await key_event(KEY_E,true)
	while not stopped() and s.elapsed<deadline and not s.facility_done.get(key,false):
		face(point)
		await advance()
		if not shot and p.hold_progress>seconds*.42:
			shot=true
			await floor_test.shot("working-"+key)
		var warning=Cue.mark(game,p)
		if warning.get("grip",0.)<=.24 or s.facility_done.get(key,false): continue
		await key_event(KEY_E,false)
		var teeth=game.facilities.notch(s,key)
		await floor_test.shot(key+"-grip")
		await face_grip(warning,deadline)
		print("VALVE ",key," teeth=",teeth," now=",s.elapsed," recoil=",s.get("recoil_until",0.))
		await floor_test.shot(key+"-clear")
		if not check(game.facilities.notch(s,key)==teeth and not stopped(),"valve stays put during the turn"): return false
		for i in 6: face(point); await super.advance()
		await key_event(KEY_E,true)
	await key_event(KEY_E,false)
	return check(s.facility_done.get(key,false) and not stopped(),"physical hold "+key)

func drill():
	if not await reach_power(true): return
	if not await operate("campaign_manifest",preload("res://scripts/campaign/transfer_print.gd").EXPOSURE): return
	guide.refresh()
	can_detour=true
	var arrived=await approach("facility_inlet")
	can_detour=false
	if signaled:
		if not check(guide.selected==Care.KEY and not arrived,"interrupted pump navigation for care"): return
		if not await travel(Care.KEY): return
		var prior=p.health; var stock=game.state.medical_uses
		await floor_test.shot("cabinet")
		await key_event(KEY_E,true)
		var limit=game.state.elapsed+2.3; var pulled=false
		while game.state.elapsed<limit and not stopped() and game.state.medical_uses==stock:
			await advance()
			if not pulled and p.hold_progress>.7:
				pulled=true
				await floor_test.shot("dispense")
			if not countered and Cue.mark(game,p).get("text")=="推开":
				await floor_test.shot("threat")
				await floor_test.wait(.17)
				if Cue.mark(game,p).get("text")=="推开":
					countered=await push()
					print("BRACE ",game.state.elapsed," ",p.get_meta("deflected_until",0.))
					await floor_test.shot("shove")
			if game.state.medical_uses==stock: prior=p.health
		await key_event(KEY_E,false)
		await floor_test.wait(.16)
		print("DOSE hp=",prior," -> ",p.health," stock=",game.state.medical_uses)
		await floor_test.shot("healed")
		if not check(game.state.medical_uses==stock-1 and p.health==minf(p.max_health(),prior+Care.DOSE),"shared dressing and clamp"): return
		guide.refresh()
		if not check(guide.prefer_maintenance and guide.selected=="facility_inlet","back to the first wheel"): return
		used=true
	elif not check(arrived,"reached pump without aid"): return
	for pair in [["facility_inlet",3.],["facility_outlet",4.],["relay_pump",game.world.wing.throw_duration("relay_pump")],["campaign_service",3.]]:
		if not await operate(pair[0],pair[1]): return
	if not check(game.subway.active() and game.state.campaign_route=="maintenance","arrived at station"): return
	print("FIELD CARE steps=",turns," shared=",used," hp=",p.health)
	await train()

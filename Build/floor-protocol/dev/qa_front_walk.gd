extends "res://dev/qa_facility_walk.gd"
## From the actual inbound save. No edits to actor positions, threat level,
## gear, objectives or timers. Use only the choices and clues on screen.
var s
var was=""
var life=100
var steps={}
var dodges=0
var pushes=0
const Cue=preload("res://scripts/pursuit_cue.gd")

func advance():
	await super.advance()
	if game.subway.active(): return
	var cue=Cue.mark(game,p)
	if not cue.is_empty() and not steps.has(cue.text):
		steps[cue.text]=true
		print("FOCUS ",s.elapsed," ",cue," sight=",s.mimic," near=",s.mimic.distance_to(p.position))
		await floor_test.shot("cue-"+str(steps.size()))
	# A pursuer can reach the reader before the lift's scripted rush.
	# Use only the prompt that is actually on screen, after reaction time.
	if s.elevator_called and cue.get("text","")=="推开":
		for i in 10: await super.advance()
		if Cue.mark(game,p).get("text","")=="推开":
			await click(game.hud.canvas,Vector2(720,450),MOUSE_BUTTON_LEFT)
			pushes+=1
			print("LIFT PUSH ",s.elapsed," break=",p.get_meta("deflected_until",0.)," hp=",p.health)
			await floor_test.shot("push-"+str(pushes))
	if s.elevator_called and cue.get("kind","")=="brute" and cue.text=="避开冲撞" and not p.sidestep.active(p):
		# The arc is relative to the actual camera. A side key is not offered
		# until the player turns far enough for that step to clear the lane.
		p.apply_mouse_look(Vector2(atan2(cue.dir.x,-cue.dir.y),p.pitch)/game.sensitivity)
		cue=Cue.mark(game,p)
	if s.elevator_called and not cue.get("options",[]).is_empty():
		# React to the same visible side keys as
		# the pump-route driver instead of standing still for three hits.
		for i in 10: await super.advance()
		var choices=Cue.mark(game,p).get("options",[])
		if not choices.is_empty():
			await tap(KEY_D if 1 in choices else KEY_A)
			dodges+=1
			print("LIFT STEP ",s.elapsed," side=",p.sidestep.side," hp=",p.health)
			await floor_test.shot("dodge-"+str(dodges))
	if p.hold_key=="" and s.get("grip",{}).get(p.peer_id,0.)>.24 and not "--ignore" in OS.get_cmdline_user_args():
		Input.action_release("forward"); Input.action_release("sprint")
		var tag="lift" if s.elevator_called else "walk"
		await floor_test.shot(tag+"-grip")
		if cue.get("text","")=="C   回头":
			var prior=p.yaw
			await tap(KEY_C)
			var deadline=s.elapsed+.5
			while p.turn_phase<1. and s.elapsed<deadline: await super.advance()
			check(absf(angle_difference(prior,p.yaw))>3.1 and absf(p.pitch)<.02,"C turns to face the aisle")
			await floor_test.shot(tag+"-turn")
		var end=s.elapsed+1.45
		while s.elapsed<end and not stopped() and s.mimic_active and s.elapsed>=s.get("recoil_until",0.):
			face(s.mimic+Vector3.UP*1.55)
			await super.advance()
		print("STARE ",s.elapsed," until ",s.get("recoil_until",0.)," hp=",p.health)
		await floor_test.shot(tag+"-recoil")
	for m in s.monsters:
		if m.target!=p.peer_id or not m.mode in ["windup","charge","attack","run"]: continue
		var step=str(m.serial)+":"+m.mode
		if step==was: continue
		was=step
		print("CHASE ",s.elapsed," ",m.kind," ",step," range=",m.pos.distance_to(p.position)," hp=",p.health," at=",p.position)
	if p.health!=life:
		life=p.health
		print("INJURY ",s.elapsed," ",life," at ",p.position," active=",p.aim_target())
		await floor_test.shot("hurt-"+str(roundi(s.elapsed)))

func turn_away() -> bool:
	# React to the bearing shown, including time to read it. Never turn
	# automatically on a hidden target or on a monster's spawn event.
	for i in 8: await super.advance()
	var prompt=Cue.mark(game,p).get("text","")
	if not prompt in ["C   回身","C   抽回"]: return false
	print("READER ",s.elapsed," ",prompt," hold=",p.hold_progress)
	await floor_test.shot("rear")
	await tap(KEY_C)
	await key_event(KEY_E,false)
	while p.turn_phase<1. and not stopped(): await super.advance()
	if not check(p.camera.current and not s.elevator_called and s.case_carrier==p.peer_id and p.inventory.equipped=="case","turn retains the unfiled dossier"): return false
	for i in 5: await super.advance()
	if not check(Cue.mark(game,p).get("text","")=="推开","attacker is now in reach"): return false
	await click(game.hud.canvas,Vector2(720,450),MOUSE_BUTTON_LEFT)
	print("READER PUSH ",s.elapsed," break=",p.get_meta("deflected_until",0.)," hp=",p.health)
	if not check(p.get_meta("deflected_until",0.)>s.elapsed,"turn and push before returning to the reader"): return false
	await floor_test.shot("repel")
	await tap(KEY_C)
	while p.turn_phase<1. and not stopped(): await super.advance()
	for i in 6:
		face(game.world.targets.exit.position)
		await super.advance()
	return check(p.aim_target()=="exit","turn back to the original contact")

func drill():
	s=game.state
	print("PLAN ",s.difficulty," visitors=",s.visitor_required," orders=",s.orders_required," kit=",game.local_player.supplies)
	if not await reach_power(false): return
	if not await reception(): return
	if preload("res://scripts/campaign/safe07_underprint.gd").active(s):
		for job in ["facility_office","facility_dense"]:
			if not await operate(job,game.facilities.JOBS[job].duration): return
		if not check(s.section_file.has("matched"),"same file follows us down two storeys"): return
	for i in s.orders.size():
		if s.orders[i].active and not s.orders[i].done:
			if not await work(i): return
	for relay in ([] if s.has("double_entry") else game.facilities.DEPENDENCIES.keys()):
		for job in game.facilities.DEPENDENCIES[relay]:
			if not await operate(job,game.facilities.JOBS[job].duration): return
		if not await operate(relay,game.world.wing.throw_duration(relay)): return
	if not await operate("archive",preload("res://scripts/campaign/double_entry.gd").DRAW_TIME if s.has("double_entry") else 3.): return
	if not check(game.objectives_done() and s.case_carrier==p.peer_id,"dossier secured and work complete"): return
	if not await travel("exit"): return
	if not check(game.director.lift_step(p)=="equip","dossier available at reader"): return
	await key_event(KEY_E,true)
	var until=s.elapsed+2.6
	var filmed=false
	while not s.elevator_called and s.elapsed<until and not stopped():
		await advance()
		if Cue.mark(game,p).get("text","") in ["C   回身","C   抽回"]:
			if not await turn_away(): return
			await key_event(KEY_E,true)
			until=s.elapsed+1.9
		elif not filmed and p.hold_key=="exit" and p.hold_progress>.35:
			filmed=true
			await floor_test.shot("feed")
	await key_event(KEY_E,false)
	if not check(s.case_delivered and s.elevator_called,"completed hold feeds dossier, calls car"): return
	print("FILED ",s.elapsed," hp=",p.health)
	await floor_test.shot("call")
	face(Vector3(0,1.56,11))
	while not stopped() and game.director.lift_step(p)=="wait": await advance()
	if stopped(): check(false,"survived the call"); return
	if not check(game.director.lift_step(p)=="enter","car arrived"): return
	face(Vector3(0,1.5,21))
	await advance(); await advance()
	await floor_test.shot("ready")
	if not await move_to(Vector2(0,17.24)): return
	if not await move_to(Vector2(0,21.24)): return
	if not check(game.director.lift_step(p)=="riding","crossed the brass sill"): return
	print("THRESHOLD ",s.elapsed," hp=",p.health)
	face(Vector3(0,1.48,13.))
	await floor_test.wait(.98)
	await floor_test.shot("doors")
	await floor_test.wait(1.18)
	await floor_test.shot("stamp")
	await floor_test.wait(1.66)
	if not check(game.subway.active() and s.campaign_route=="elevator","entered the platform through the lift"): return
	await floor_test.shot("arrival")
	await train("elevator")

func reception() -> bool:
	if not await travel("reception"): return false
	for i in s.visitor_required:
		await floor_test.wait(.6)
		face(game.world.targets.reception.position)
		await advance(); await advance()
		await floor_test.shot("counter-"+str(i))
		await tap(KEY_E); await floor_test.wait(.45)
		if not check(game.reception.talking,"dialogue "+str(i)): return false
		await floor_test.shot("hello-"+str(i))
		await tap(KEY_1); await floor_test.wait(.42)
		await tap(KEY_1); await floor_test.wait(.55)
		await floor_test.shot("verified-"+str(i))
		if not check(s.visitor_checked and s.visitor_crosschecked,"both sources"): return false
		var passable=s.visitor_number%2==s.parity and s.visitor_expected==s.visitor_claim
		await tap(KEY_2 if passable else KEY_3); await floor_test.wait(.44)
		if not check(s.visitor_index==i+1 and not game.reception.talking,"decision "+str(i)): return false
	return check(s.reception_done,"visitors processed")

func work(i: int) -> bool:
	var job=s.orders[i]
	if not job.seen:
		if not await travel("order_note_"+str(i)): return false
		await tap(KEY_E); await floor_test.wait(.5)
		await floor_test.shot("note-"+str(i))
	if not check(job.seen,"received order "+str(i)): return false
	if not await travel("order_console_"+str(i)): return false
	await floor_test.shot("console-"+str(i))
	if s.has("double_entry"):
		var rig=game.field_devices.seal
		if not check(not game.reception.overlay.visible and rig.screen.visible,"counter reply yields to the developed plate"): return false
		for slot in 3:
			for click in 4:
				if rig.lamps[slot].emission==rig.GREEN: break
				await tap(KEY_1+slot)
				while not stopped() and (s.elapsed<job.next+.04 or p.inventory.busy(p)): await advance()
				if stopped(): return check(false,"survived the archive")
			if not check(rig.lamps[slot].emission==rig.GREEN,"registered strip "+str(slot)): return false
		await floor_test.shot("calibrated")
		await tap(KEY_E)
		await floor_test.wait(.65)
		await floor_test.shot("developed")
		return check(job.done and not stopped(),"exposed at the viewer")
	var keys=[]
	if i%2==0:
		for n in job.code: keys.append(KEY_1+n-1)
	else:
		var a=job.code[0]+job.code[1]; var b=job.code[1]+job.code[2]; var c0=job.code[2]+job.code[0]
		var sums=[a+b+c0-2*b,a+b+c0-2*c0,a+b+c0-2*a]
		for k in 3:
			for j in int(sums[k]/2): keys.append(KEY_1+k)
		keys.append(KEY_E)
	for code in keys:
		while not stopped() and (s.elapsed<job.next+.04 or p.inventory.busy(p)): await advance()
		if stopped(): break
		if code==KEY_E: await floor_test.shot("calibrated")
		await tap(code)
	return check(job.done and not stopped(),"contact sequence "+str(i))

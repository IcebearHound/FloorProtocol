extends SceneTree
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
var failures: Array=[]
var checks=0

func _initialize():
	call_deferred("run")

func check(ok: bool,message: String):
	checks+=1
	if not ok: failures.append(message); push_error(message)

func fresh():
	var model=State.new(); model.begin_five_day(26140929); model.data.five_day.world={}
	return model

func context(task: Dictionary,actor: int=1) -> Dictionary:
	return {"id":actor,"station":task.station,"online":[1],"all_here":true,"pressure_held":true,"assisting":true,"token":"qa-player"}

func execute(model,task_id: String,actor: int=1) -> Dictionary:
	var task=Rules.find_task(model.data,task_id); var who=context(task,actor)
	if task.mode!="interact":
		var started=Rules.start_hold(model,model.data.five_day.event,task_id,who)
		if not started.ok: return started
		var inputs={actor:who.duplicate(true)}
		inputs[actor].held=true; inputs[actor].task=task_id
		for i in ceili(float(task.seconds)/.25): Rules.hold_tick(model,.25,inputs)
	return Rules.act(model,model.data.five_day.event,task_id,who)

func late_bulletin():
	# Same initial receipt, two locations when the FM bulletin starts.
	for away in [false,true]:
		var m=fresh(); Rules.enter(m,"D5-05")
		var f=m.data.five_day
		execute(m,"wire")
		if away: execute(m,"descend")
		var previous=Rules.find_task(m.data,Rules.refuge_goal(f))
		check(previous.id==("inspect" if away else "archive"),"before airtime the crew can investigate either source")
		for i in ceili(Rules.Film.correction_delay(f)*4): Rules.tick(m,.25,[1])
		check(Rules.guide_station(f,previous).is_empty() and not m.has_fact("five_correction"),"the old pin retires without inventing a listening receipt")
		if away:
			f.world.underground={"gates":{"metro":1.0}}
			check(Rules.refuge_goal(f)=="back" and "通往车站的铁门" in Rules.objective(m.data) and "没有列车" not in Rules.objective(m.data),"return before inspection without claiming to have seen the tracks")
			check(not execute(m,"correction").ok and not f.done.has("inspect"),"a new bulletin cannot teleport someone home")
			f.world.underground.gates.metro=0.
			check(execute(m,"back").ok,"retreat does not require inspecting the platform")
		else:
			check(not Rules.available(m.data,Rules.find_task(m.data,"wait")) and Rules.available(m.data,Rules.find_task(m.data,"descend")),"publication alone neither signs the decision nor locks the player in")
		check(Rules.refuge_goal(f)=="correction" and execute(m,"correction").ok,"the live update takes priority over old recordings")
		if not away:
			var saved=JSON.parse_string(JSON.stringify(m.data))
			var resume=State.new(); resume.data=saved
			check(Rules.available_rows(saved).map(func(t): return t.id)==["wait"],"a saved receipt leaves only the closed-lid outcome")
			check(execute(resume,"wait").ok,"the confirmed bulletin replaces the obsolete standby comparison")
			m=resume
		check(m.data.five_day.event=="D5-06" and m.data.five_day.branches.broadcast_choice=="wait" and m.has_fact("five_correction") and not m.has_fact("five_radio_standby"),"both paths continue without claiming an unheard standby")

func task_receipts():
	var m=fresh()
	var receipts=[]
	m.task_completed.connect(func(label,actor): receipts.append([label,actor]))
	for key in Rules.TASK_LABELS.keys()+Rules.UNSAFE_CHOICES:
		var tasks=Rules.catalog()[key.get_slice("/",0)].tasks
		check(tasks.any(func(t): return t.id==key.get_slice("/",1)),"task receipt has an authored source "+key)
	var who={"id":2,"station":"civic_security"}
	m.act("civic_visit","security",who)
	m.act("civic_visit","security",who)
	check(receipts.is_empty(),"accepting and checking an unfinished job are silent")
	m.data.civic_jobs.security.step=2
	m.act("civic_visit","security",who)
	m.act("civic_visit","security",who)
	check(receipts==[[State.Civic.JOBS.security.title,2]],"one team receipt at handoff, even on a repeat visit")
	receipts.clear()
	m.transition("morning")
	m.act("morning","alarm",who)
	check(receipts.is_empty() and not m.data.has("safe07_dispatch"),"an early report neither prints a receipt nor calls the car")
	for key in ["list","list","log","log"]: m.act("morning",key,who)
	check(receipts==[["核对早餐名单",2],["核对医务门禁记录",2]],"each record prints once for the player who copied it")
	# The report calls the car. Only boarding and riding it enters the facility
	# (see qa_safe07_transit), so a repeat report is still a morning action.
	m.act("morning","alarm",who)
	var dispatch=m.data.get("safe07_dispatch",{}).duplicate()
	check(m.data.stage=="morning" and dispatch.get("aboard")==0 and not dispatch.has("full_at"),"calling the car cannot move the team")
	m.data.total_time+=1.0
	m.act("morning","alarm",who)
	check(receipts==[["核对早餐名单",2],["核对医务门禁记录",2],["向值守台报告异常",2]],"only first copies and the successful report count")
	check(m.data.stage=="morning" and m.data.get("safe07_dispatch",{})==dispatch,"a repeated report does not restart the lift")

func wake_on_road(m) -> Dictionary:
	var f=m.data.five_day
	var t=f.event_seconds
	if not f.world.has("fuel"): f.world.fuel={"gate":0.}
	f.world.fuel.road_version=true
	f.world.fuel.road={"opened":t,"wave":-1.,"called":false}
	check(Rules.settle_road(m).is_empty(),"no return without someone approaching")
	f.world.fuel.road.wave=t+Rules.Forecourt.ARRIVED+.3
	f.event_seconds=f.world.fuel.road.wave+Rules.Forecourt.CALL_OUT
	check(Rules.settle_road(m).is_empty(),"no wake from an elapsed timer alone")
	f.world.fuel.road.called=true
	check(Rules.Forecourt.valid_road(m.normalize_json(JSON.parse_string(JSON.stringify(m.data))).five_day),"restore the real, called road")
	check(Rules.settle_road(m).is_empty(),"the clerk speaks before we reappear")
	f.event_seconds+=Rules.Forecourt.AWAKE-Rules.Forecourt.CALL_OUT+.01
	return Rules.settle_road(m)

func inspection_clearance():
	for first in ["17","24"]:
		var m=fresh(); Rules.enter(m,"D2-03")
		var f=m.data.five_day
		var desk=Rules.find_task(m.data,"rollcall")
		var gate=Rules.find_task(m.data,"isolate")
		var contact=context(desk)
		for step in ["register","cart"]:
			check(execute(m,step).ok,"D2-03 arriving: "+step)
		check(Rules.primary(Rules.available_rows(m.data)).id=="empty" and Rules.find_task(m.data,"tag").is_empty(),"only look towards bay three")
		check(not execute(m,"empty").ok and not execute(m,"manager").ok,"neither a forged gaze nor an early question can skip the wave")
		check(wake_on_road(m).get("ok",false) and Rules.settle_road(m).is_empty(),"one shared awakening")
		check(not Rules.available(m.data,desk) and not Rules.available(m.data,gate),"ask at the glass first")
		check(execute(m,"manager").ok and not execute(m,"manager").ok,"the household asks once")
		check(f.messages.filter(func(msg):return msg.get("message_id","")=="D2-03/check_crew").size()==1,"one work order after speaking to the clerk")
		check(Rules.available(m.data,desk) and not Rules.start_hold(m,"D2-03","isolate",context(gate)).ok,"desk before shutter")
		check(not Rules.act(m,"D2-03","rollcall",contact).ok,"paper is not a button")
		contact.extension=Rules.Forecourt.DECOY
		check(not Rules.act(m,"D2-03","rollcall",contact).ok and not m.has_fact("five_crew_return"),"price cannot clear the lane")
		var saved=m.normalize_json(JSON.parse_string(JSON.stringify(m.data)))
		var index=Rules.Forecourt.crew_key(f)
		contact.extension=Rules.Forecourt.dial(saved.five_day,index)
		check(contact.extension==Rules.Forecourt.crew(f) and Rules.Forecourt.dial(f,1-index)=="101","paper and keys agree after restore")
		check(Rules.act(m,"D2-03","rollcall",contact).ok and m.has_fact("five_crew_return") and Rules.available(m.data,gate),"signed count enables the physical gate")
		check(not Rules.act(m,"D2-03","rollcall",contact).ok and not Rules.available(m.data,Rules.find_task(m.data,"power")),"no repeat call or early pickup")
		check(f.messages.filter(func(msg):return msg.get("message_id","")=="D2-03/crew_return").size()==1,"one crew return receipt")
		# The other desk can be checked by two residents, in either order.
		# Clearing a card is a physical action, not a caller-supplied badge.
		m.data=saved.duplicate(true); f=m.data.five_day
		var reader=context(desk,2); reader.station="fuel_clock"
		reader.online=[1,2]
		var badge=first
		f.world.fuel={"gate":0.,"checked":{}}
		f.world.fuel.checked[badge]=7.4
		m.data=m.normalize_json(JSON.parse_string(JSON.stringify(m.data)))
		f=m.data.five_day
		check(Rules.guide_station(f,desk)=="fuel_clock" and not Rules.act(m,"D2-03","rollcall",reader).ok and not Rules.available(m.data,gate),"restored one-card inspection cannot clear the lane")
		f.world.fuel.checked["24" if badge=="17" else "17"]=12.2
		check(Rules.act(m,"D2-03","rollcall",reader).ok and Rules.available(m.data,gate),"two checked cards also allow the shutter")
		check(not Rules.act(m,"D2-03","rollcall",contact).ok and m.data.evidence.get("five_crew_return",{}).get("source")=="加油站 · 01 岛工卡","a late phone answer cannot replace physical evidence")
		# The driver is already at the shop. Ask once; neither a missing
		# witness nor a late manual claim can make a half-shut gate safe.
		m.data=saved.duplicate(true); f=m.data.five_day
		f.world.fuel={"gate":0.}
		var visitor=context(desk); visitor.station="fuel_owner"
		check(Rules.guide_station(f,desk)=="fuel_owner" and not Rules.act(m,"D2-03","rollcall",visitor).ok,"wait for the matching taxi receipt")
		visitor.claim=Rules.Forecourt.PLATE
		check(Rules.act(m,"D2-03","rollcall",visitor).ok and Rules.Forecourt.attendant(f),"the driver asks the shop to close the bay")
		check(not Rules.start_hold(m,"D2-03","isolate",context(gate)).ok and Rules.guide_station(f,gate)=="fuel_counter","no duplicate manual shutter")
		var funds=m.data.funds
		f.world.fuel.gate=.62
		m.data=m.normalize_json(JSON.parse_string(JSON.stringify(m.data))); f=m.data.five_day
		check(Rules.Forecourt.attendant(f) and Rules.settle_forecourt(m).is_empty(),"resume a partial powered stroke after the witness leaves")
		f.world.fuel.gate=1.; f.world.fuel.obstructed=true
		check(Rules.settle_forecourt(m).is_empty() and not Rules.available(m.data,Rules.find_task(m.data,"power")),"no handoff while blocked")
		f.world.fuel.obstructed=false
		check(Rules.settle_forecourt(m).get("ok",false) and Rules.available(m.data,Rules.find_task(m.data,"power")),"fully shut unlocks the real drawer")
		check(Rules.settle_forecourt(m).is_empty() and m.data.funds==funds and not f.holds.has("isolate"),"no double settlement or manual-work payment")
		# The saved original task set has both observations, but no work
		# order. Resume actual travel without fabricating the new evidence.
		m.data=saved; f=m.data.five_day
		f.world.fuel={"gate":.37}
		f.done.erase("manager"); f.done.tag=true
		Rules.Forecourt.restore_story(f)
		check(f.done.has("manager") and not f.done.has("tag") and f.world.fuel.gate==.37,"no replay or moved grid on a legacy clearance")
		check(not Rules.available(m.data,desk) and Rules.available(m.data,gate),"legacy gate resumes in mid-stroke")
		for step in ["isolate","power","charge"]: check(execute(m,step).ok,"legacy closeout "+step)
		check(f.event=="D2-04" and not m.has_fact("five_crew_return"),"no invented receipt after a legacy handoff")

func hospital_trials():
	var m=fresh()
	Rules.enter(m,"D3-02")
	var f=m.data.five_day
	var task=Rules.find_task(m.data,"visit_line")
	var contact=context(task)
	f.done.extension=true
	check(not Rules.Visit.ring(m.data,[0]),"no family intercom before the carbon copy")
	var legacy=m.data.duplicate(true)
	legacy.five_day.holds.surface={"station":"nurse","progress":.3,"actor":1}
	check(Rules.prior_lesson(legacy.five_day) and Rules.primary(Rules.available_rows(legacy,"nurse")).get("id")=="kit"
		and not Rules.available(legacy,task) and not Rules.available(legacy,Rules.find_task(legacy,"visit_note")),"actual pre-renovation lesson keeps the existing handoff")
	check(execute(m,"visit_note").ok and not Rules.prior_lesson(f),"ordinary phone saves do get the new visit")
	for wire in ["","1","0,120","0,965","0,320,288","0,344,555,834,1012","0,0.15","0,,0","-0"]:
		check(Rules.Visit.parse(wire).is_empty(),"reject malformed phrase: "+wire)
	check(not Rules.act(m,"D3-02",task.id,contact).ok,"no guessed answer before a phrase")
	for line in ["1000","1001"]:
		f.codes.repair=line
		for beats in [[0],[0,175,653,1613]]:
			check(Rules.Visit.ring(m.data,beats) and not Rules.Visit.ring(m.data,[0]),"one household transmission at a time")
			var rows=Rules.Visit.timetable(f)
			var side=Rules.Visit.original(f)
			check(side==int(line)%2 and rows[side].size()==beats.size()+1 and rows[1-side].size()==beats.size(),"either circuit can be the extra knock")
			for row in rows:
				for i in beats.size(): check(row[i]-row[0]==beats[i],"player's actual spacing survives")
			var restored=m.normalize_json(JSON.parse_string(JSON.stringify(f)))
			check(Rules.Visit.valid(restored) and Rules.Visit.timetable(restored)==rows,"restore the ongoing lamp sequence")
			for answer in [Rules.Visit.HOME,Rules.Visit.ECHO]:
				restored.branches.visit_line=answer
				var lobby=Rules.Visit.downstairs(restored)
				var extra=int(answer==Rules.Visit.HOME)
				check(lobby[0].size()==beats.size()+extra and lobby[1].size()==beats.size()+2*extra and lobby[1][0]-lobby[0].back()==Rules.Visit.NEXT,"the return at the stair foot is a conversation or a perfect echo")
				var tape=Rules.Visit.recording(restored)
				var reply=rows[side if answer==Rules.Visit.HOME else 1-side]
				check(tape[0]==beats and tape[1].size()==reply.size(),"record the routed line only")
				for i in reply.size(): check(tape[1][i]-tape[1][0]==reply[i]-reply[0],"personalized voice message survives to day four")
			restored.branches.erase("visit_line")
			restored.visit_line.start+=30000
			check(not Rules.Visit.valid(restored),"impossible future line cannot lock a save")
			contact.circuit=side; contact.trial=f.visit_line.serial
			check(not Rules.act(m,"D3-02",task.id,contact).ok,"cannot answer during the other line")
			f.elapsed+=8.
			contact.trial-=1
			check(not Rules.act(m,"D3-02",task.id,contact).ok,"reject a delayed choice from another trial")
			contact.trial+=1
	check(Rules.act(m,"D3-02",task.id,contact).ok and not Rules.act(m,"D3-02",task.id,contact).ok,"one final connection")
	check(Rules.primary(Rules.available_rows(m.data,"nurse")).id=="kit" and Rules.available(m.data,Rules.find_task(m.data,"surface")),"handoff and optional demonstration share no mandatory hold")

func run():
	hospital_trials()
	task_receipts()
	inspection_clearance()
	var m=fresh()
	seventh_roll()
	for path in Rules.ACTION_WORDS:
		var scene=path.get_slice("/",0); var action=path.get_slice("/",1)
		var matches=Rules.catalog().get(scene,{}).get("tasks",[]).filter(func(t): return t.id==action)
		check(matches.size()==1 and not str(Rules.ACTION_WORDS[path]).is_empty(),"action prompt has exactly one catalog source: "+path)
		if matches.size()==1:
			var snapshot=matches.front().duplicate(true)
			check(Rules.action_words({"five_day":{"event":scene}},matches.front())==Rules.ACTION_WORDS[path] and matches.front()==snapshot,"presentation does not change task identity or history: "+path)

	for event in Rules.catalog():
		for task in Rules.catalog()[event].tasks:
			var path=event+"/"+task.id
			var outcome=Rules.task_receipt(event,task)
			check(Rules.RESULTS.has(path) and not outcome.is_empty() and outcome!=task.title and outcome.length()<=24,"completion has a concise, separate result: "+path)
	for path in Rules.RESULTS:
		var scene=path.get_slice("/",0); var action=path.get_slice("/",1)
		var matches=Rules.catalog().get(scene,{}).get("tasks",[]).filter(func(t): return t.id==action)
		check(matches.size()==1 and Rules.task_receipt(scene,matches.front())==Rules.RESULTS[path],"short outcome belongs to an existing task: "+path)
	var shelter=fresh()
	for event in ["D5-04","D5-05","D5-06","D5-07","E-01"]:
		Rules.enter(shelter,event)
		shelter.data.flags.five_bath_locked=false
		check(not Rules.refuge_door_locked(shelter.data,"bath_door"),"unbolted door remains available: "+event)
		shelter.data.flags.five_bath_locked=true
		var locked=event in ["D5-05","D5-06","D5-07"]
		check(Rules.refuge_door_locked(shelter.data,"bath_door")==locked,"refuge lock follows the night, not preparation or evacuation: "+event)
		check(not Rules.refuge_door_locked(shelter.data,"home_door"),"inner bolt never affects the entrance: "+event)
		if event=="D5-04":
			shelter.data.five_day.world.refuge_pressure={"intruder":"siege_1"}
			check(Rules.refuge_door_locked(shelter.data,"bath_door"),"the actual breach seals the room before the broadcast")
			shelter.data.five_day.world.refuge_pressure={"breach":"threshold"}
			check(Rules.refuge_door_locked(shelter.data,"bath_door"),"a retry cannot pull the inner door open")
			shelter.data.five_day.world.erase("refuge_pressure")
	for key in ["home_door","hall_door","bedroom_door","bath_door","bath_window","service_Diner_Door_03"]:
		check(not Rules.other_exit_locked(m.data,key),"daily gate leaves story entrance and indoor routes available: "+key)
	for day in range(1,5):
		for key in Rules.OTHER_EXITS: m.data.flags[key+"_open"]=true
		Rules.enter(m,Rules.FIRST_KNOCK[day])
		check(Rules.OTHER_EXITS.all(func(key): return Rules.other_exit_locked(m.data,key) and not m.flag(key+"_open")),"day "+str(day)+" relocks exits left open the previous night")
		m.data.five_day.history.append(Rules.FIRST_KNOCK[day])
		check(Rules.OTHER_EXITS.all(func(key): return not Rules.other_exit_locked(m.data,key)),"day "+str(day)+" unlocks only after its first visit is recorded complete")
	m=fresh()
	check(m.valid(m.data),"new v2 campaign passes campaign save validation")
	check(Rules.catalog().size()==28,"all 28 original numbered events exist")
	check(not Rules.act(m,"D1-01","admit",context(Rules.find_task(m.data,"admit"))).ok,"cannot admit repairman before verification")
	check(not Rules.act(m,"D1-01","wifi_check",{"id":1,"station":"shop"}).ok,"wrong station is refused")
	check(not Rules.act(m,"D1-02","wifi_check",{"id":1,"station":"phone"}).ok,"stale phase request is refused")
	check(execute(m,"wifi_check").ok,"confirm offline router")
	check(not execute(m,"wifi_check").ok,"duplicate request does not replay effects")
	for key in ["data_pack","repair_sms","ask","slip","callback","admit","pliers","network","close"]: check(execute(m,key).ok,"repair tutorial "+key)
	Rules.enter(m,"D1-03")
	for key in ["ask","refuse","window"]: check(execute(m,key).ok,"window tutorial "+key)
	var t=Rules.find_task(m.data,"board")
	check(not Rules.act(m,"D1-03","board",context(t)).ok,"hold action cannot be spoofed as instant click")
	check(Rules.start_hold(m,"D1-03","board",context(t)).ok,"start timed boarding")
	Rules.hold_tick(m,20,{1:{"task":"board","held":true,"station":t.station}})
	check(is_equal_approx(float(m.data.five_day.holds.board.progress),.25),"host delta is bounded against time jumps")
	for branch in ["safe","open"]:
		for count in [1,2,4,8]: await golden_path(branch,count)
	await edge_cases()
	var broadcast=preload("res://scripts/campaign/five_day_broadcast.gd")
	var codes=fresh().data.five_day.codes
	check(broadcast.shots(codes).size()==12 and is_equal_approx(broadcast.duration(codes),191.83333333333334),"twelve narration shots cover the approved v19 duration")
	check(broadcast.frame(172.059,codes).id==11 and broadcast.frame(172.06,codes).id==12,"television shot boundaries use authoritative v19 seconds")
	check(broadcast.card(codes).contains(codes.notice) and broadcast.card(codes).contains(codes.frequency),"television card interpolates session notice and channel")
	check(broadcast.text("correction",codes).contains(codes.update) and not broadcast.text("correction",codes).contains("〔"),"correction uses actual new notice, no sample placeholder")
	check(broadcast.text("dawn",codes).contains(codes.batch) and broadcast.text("dawn",codes).contains(codes.answer),"dawn uses same batch and answer as story")
	check(broadcast.subtitles(codes).contains("00:02:12,354 --> 00:02:27,564"),"independent subtitles match the final shot of the 1.3x film")
	check(["main","night","correction","morning"].all(func(kind): return FileAccess.file_exists(broadcast.Media.path(kind)) and FileAccess.file_exists(broadcast.Media.audio(kind))),"all approved broadcast films and supplied voice tracks have real files")
	var report={"checks":checks,"failures":failures,"scope":"Model rules only. Does not certify scenes, chase geometry, audiovisuals, or network transport."}
	var file=FileAccess.open("user://five-day-rules.json",FileAccess.WRITE); file.store_string(JSON.stringify(report,"\t")); file.close()
	print("FIVE_DAY_RULES ",JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func roll(m,online: Array):
	var physical=preload("res://scripts/campaign/physical_items.gd")
	var f=m.data.five_day
	f.world.seventh={}
	for id in online:
		var member=str(id).lpad(64,"0")
		physical.bag(m.data,member)
		m.data.physical_items.members[str(id)]=member
		f.world.seventh[member]={"beat":Rite.HOME,"at":f.elapsed}

func seventh_roll():
	var m=fresh()
	for event in Rite.NIGHTS:
		Rules.enter(m,event)
		var f=m.data.five_day
		var task=Rules.find_task(m.data,"seventh")
		var who=context(task); who.online=[1,2]
		check(not f.world.has("seventh") and not Rules.hall_night(f),"no reply carried into "+event)
		for need in task.needs: f.done[need]=true
		check(Rules.hall_night(f)==Rite.NIGHTS[event] and not execute(m,"rest").ok,"bed waits for the landing: "+event)
		check(not Rules.act(m,event,"seventh",who).ok,"no one has entered: "+event)
		roll(m,who.online)
		var last=Rite.visitor(m.data,2)
		last.beat=Rite.RELEASED
		check(not Rules.act(m,event,"seventh",who).ok,"each resident must physically come back: "+event)
		check(Rite.all_home(m.data,[1]) and not Rite.all_home(m.data,[]),"offline resident does not block the house: "+event)
		check(m.valid(m.normalize_json(JSON.parse_string(JSON.stringify(m.data)))),"partial visit survives JSON: "+event)
		last.at=f.elapsed+2.
		check(not Rules.valid(f),"reject future replies: "+event)
		last.at=f.elapsed; last.beat=Rite.HOME
		if event=="D4-04":
			f.done.erase("cache")
			check(Rules.hall_night(f)==4 and Rules.available(m.data,task),"moving reserve supplies cannot remove an occupied stage")
		check(Rules.act(m,event,"seventh",who).ok,"return credited: "+event)
		if event=="D4-04":
			check(not Rules.available(m.data,Rules.find_task(m.data,"rest")),"return does not waive reserve inspection")
			f.done.cache=true
		check(Rules.available(m.data,Rules.find_task(m.data,"rest")),"return unlocks rest: "+event)
	Rules.enter(m,"D3-06")
	m.data.five_day.done={"shutter":true,"glass":true,"bolt":true,"rest":true}
	check(not Rules.hall_night(m.data.five_day) and Rules.available(m.data,Rules.find_task(m.data,"face")),"older post-sleep save retains its window visit")

func golden_path(branch: String,count: int):
	var m=fresh(); var actions=0
	var bedtime_charge=0. if branch=="safe" else 83.
	var receipts=[]
	m.task_completed.connect(func(label,actor): receipts.append([label,actor]))
	while Rules.active(m.data) and actions<280:
		var event=str(m.data.five_day.event); var choices=Rules.tasks(m.data)
		var chosen={}
		for task in choices:
			if task.has("group"):
				var select={"invitation":"excuse" if branch=="safe" else "accuse","door":"refuse" if branch=="safe" else "open","courier":"reject" if branch=="safe" else "open","donation":"donate" if branch=="safe" else "decline","visitors":"reject" if branch=="safe" else "open","broadcast_choice":"wait","power_priority":"power_light"}
				if task.id==select[task.group]: chosen=task; break
			elif task.required or (event=="D1-02" and branch=="open" and task.id=="question"): chosen=task; break
		if chosen.is_empty() and event=="D5-05":
			for id in ["archive","radio"]:
				if not m.data.five_day.done.has(id): chosen=Rules.find_task(m.data,id); break
			if chosen.is_empty():
				for i in ceili(Rules.Film.correction_delay(m.data.five_day)*4): Rules.tick(m,.25,range(1,count+1))
				if m.data.five_day.correction_published and not Rules.available(m.data,Rules.find_task(m.data,"correction")): check(false,"correction was not actionable"); break
				continue
		if chosen.is_empty(): check(false,"unreachable progression "+event+" "+branch); break
		var who=context(chosen); who.online=range(1,count+1)
		if event=="D5-07" and chosen.id=="record" and count>1:
			check(not Rules.start_hold(m,event,"record",who).ok,"the patient cannot start a group record")
			who.id=2; who.token="b".repeat(64)
		if event=="D2-03" and chosen.id=="rollcall": who.extension=Rules.Forecourt.crew(m.data.five_day)
		if event=="D3-02" and chosen.id=="visit_line":
			var f=m.data.five_day
			check(Rules.Visit.ring(m.data,[0,327]),"send a phrase from 3F")
			who.circuit=Rules.Visit.original(f) if branch=="safe" else 1-Rules.Visit.original(f)
			who.trial=f.visit_line.serial
			for i in 13: Rules.tick(m,.25,who.online)
		if chosen.id=="seventh": roll(m,who.online)
		if chosen.mode!="interact":
			Rules.start_hold(m,event,chosen.id,who)
			var inputs={who.id:who.duplicate(true)}; inputs[who.id].held=true; inputs[who.id].task=chosen.id
			for i in ceili(float(chosen.seconds)/.25): Rules.hold_tick(m,.25,inputs)
		if event=="D4-01" and chosen.id=="slit":
			check(not Rules.act(m,event,chosen.id,who).ok,"hold alone cannot prove departure")
			var world=m.data.five_day.world
			world.group_visit={"slit":true}
			world.actors={"group_a":{"phase":"left"},"group_b":{"phase":"left"},"group_c":{"phase":"leaving"}}
			check(not Rules.act(m,event,chosen.id,who).ok,"two of three leaving is not safe")
			world.actors.group_c.phase="left"
		receipts.clear()
		var automatic=event=="D2-03" and chosen.id=="empty"
		if event=="D4-02" and chosen.id=="rest": m.data.spiderbot.battery=bedtime_charge
		var result=wake_on_road(m) if automatic else Rules.act(m,event,chosen.id,who)
		var path=event+"/"+chosen.id
		if path in Rules.UNSAFE_CHOICES:
			check(receipts.is_empty(),"unsafe choice never earns a success cue: "+path)
		else:
			check(receipts.size()==1 and receipts[0][1]==(0 if automatic else who.id) and not receipts[0][0].is_empty(),"one credited completion: "+path)
		check(result.ok,"path "+branch+" n="+str(count)+" "+event+"/"+chosen.id+" "+result.text)
		if not result.ok: break
		var pending=str(m.data.five_day.event) in ["D1-01","D2-01","D3-01","D4-01"]
		check(Rules.OTHER_EXITS.all(func(key): return Rules.other_exit_locked(m.data,key)==pending),"daily exit gate follows whole-event completion: "+event+"/"+chosen.id)
		check(m.valid(m.data),"save validity at "+event+"/"+chosen.id)
		# Round-trip actual JSON at every accepted interaction.
		var restored=m.normalize_json(JSON.parse_string(JSON.stringify(m.data)))
		check(m.valid(restored),"JSON roundtrip at "+event+"/"+chosen.id)
		if path=="D4-02/rest":
			check(restored.spiderbot.battery==maxf(60.,bedtime_charge),"sleep saves at least 60% without cutting a higher charge")
		m.data=restored; actions+=1
		check(Rules.OTHER_EXITS.all(func(key): return Rules.other_exit_locked(m.data,key)==pending),"daily exit gate survives JSON restore: "+event+"/"+chosen.id)
	check(m.data.stage=="intake","all five days lead to SAFE-07 for "+branch+" n="+str(count))
	check(m.data.five_day.history.size()==28,"all story events recorded once")
	if m.data.stage!="intake": return
	check(Rules.Visit.result(m.data.five_day)==(Rules.Visit.HOME if branch=="safe" else Rules.Visit.ECHO),"the household keeps the line it actually chose")
	check(m.data.five_day.messages.filter(func(msg):return msg.get("message_id","")=="D4-02/sill" and msg.text==Rules.Visit.follow_up(m.data.five_day)).size()==1,"one personal follow-up the next day")
	var notes=m.data.evidence
	var codes=m.data.five_day.codes
	var drawing=str(notes.get("five_blueprint",{}).get("text",""))
	check(codes.section in drawing and "\n左　地铁分隔闸" in drawing and "\n右　市政隔离栅" in drawing,"drawing keeps the run's section and separates the two routes after save/load")
	var baseline=str(notes.get("five_tv_baseline",{}).get("text",""))
	check("00:30" in baseline and codes.frequency in baseline and "SAFE-07" in baseline and "06:00" not in baseline,"the first broadcast cannot reveal the correction")
	var wire=str(notes.get("five_wire_notice",{}).get("text",""))
	check(wire.begins_with(Rules.Film.wire_time(codes)) and "免检" in wire and "关闭其他通信设备" in wire,"wire retains the time and both claims for comparison")
	check(m.data.five_day.injury.treated,"actual pin operator receives a treated injury")
	check(m.data.five_day.items.medical_record,"medical record survives train arrival")
	check(m.data.five_day.items.parcel_stored,"aunt parcel remains in House")
	check(m.data.five_day.branches.get("glass_repaired",false)==(branch=="safe"),"glass repair only exists after broken-window branch")
	check(not m.data.five_day.items.has("contaminated_food"),"contaminated bundle never becomes food")
	check(m.data.five_day.correction_published,"real channel published correction")

func edge_cases():
	var m=fresh(); Rules.enter(m,"D5-03")
	check(not execute(m,"crank").ok,"gate cannot latch before the breaker")
	check(execute(m,"breaker").ok,"restore power at the gate")
	Rules.tick(m,.25,[2])
	var crank=Rules.find_task(m.data,"crank"); var who=context(crank,2); who.online=[2]
	check(m.data.five_day.done.has("breaker") and Rules.start_hold(m,"D5-03","crank",who).ok,"a peer continues without repeating completed work")
	Rules.tick(m,.25,[1])
	check(execute(m,"crank").ok and execute(m,"rubbing").ok,"surviving peer finishes and takes the section record")
	check(execute(m,"return").ok and m.data.five_day.event=="D5-04","secure the original bathroom hatch")
	m=fresh(); Rules.enter(m,"D3-04")
	for i in 400: Rules.tick(m,.25,[1])
	check(not m.data.five_day.failed,"camp timer does not begin before arrival")
	execute(m,"arrive")
	for i in 180: Rules.tick(m,.25,[1])
	check(m.data.five_day.failed,"camp timeout produces failure")
	m.restore_checkpoint()
	check(m.data.five_day.event=="D3-04" and not m.data.five_day.failed,"camp retry does not replay hospital or meal")
	m=fresh(); Rules.enter(m,"D5-05"); execute(m,"wire")
	var delay=Rules.Film.correction_delay(m.data.five_day)
	for i in roundi(delay*4)-1: Rules.tick(m,.25,[1])
	check(not m.data.five_day.correction_published,"correction not early on the last tick before airtime")
	execute(m,"descend"); execute(m,"inspect")
	check(not Rules.available_rows(m.data).any(func(row): return row.id=="cross") and Rules.available(m.data,Rules.find_task(m.data,"cross")),"the fatal line is a physical hazard, never a trackable errand")
	Rules.tick(m,.25,[1])
	check(m.data.five_day.correction_published and m.has_fact("five_correction")!=(m.data.five_day.has("correction_delay")),"transmission alone does not count as evidence in current broadcasts")
	check(not execute(m,"correction").ok,"correction does not teleport a false-platform player into hatch QTE")
	execute(m,"back")
	check(m.data.five_day.branches.broadcast_choice=="wait","players may retreat before false platform barrier")
	check(execute(m,"correction").ok and m.data.five_day.event=="D5-06" and m.has_fact("five_correction"),"safe retreat allows continuation")
	late_bulletin()
	m=fresh(); Rules.enter(m,"D5-05"); execute(m,"wire"); execute(m,"descend"); execute(m,"inspect")
	var cross=Rules.find_task(m.data,"cross"); who=context(cross); who.online=[1,2]; who.all_here=false
	check(not Rules.act(m,"D5-05","cross",who).ok and not m.data.five_day.failed,"one player cannot kill teammates remaining in House")
	who.all_here=true
	check(Rules.act(m,"D5-05","cross",who).ok and m.data.five_day.failed,"whole party crossing false platform triggers scripted death")
	m.restore_checkpoint(); check(m.data.five_day.event=="D5-05" and m.data.five_day.wire_finished_at<0,"false broadcast checkpoint resets its own timer")
	for count in [1,2,4,8]: check(Rules.required_pressers(count,false)<=maxi(1,count-1),"pressure roles leave a helper or single-player stop n="+str(count))
	check(Rules.required_pressers(8,true)<Rules.required_pressers(8,false),"prior reinforcement has actual mechanical benefit")
	var care_model=fresh(); Rules.enter(care_model,"D5-07")
	for key in ["surface","light","kit"]: care_model.data.five_day.done[key]=true
	var caregiver="caregiver-original".sha256_text()
	var helper={"id":2,"station":"injured_player","online":[1,2],"token":caregiver,"task":"dress","held":true}
	check(Rules.start_hold(care_model,"D5-07","dress",helper).ok,"caregiver starts bandage work")
	Rules.hold_tick(care_model,.25,{2:helper}); Rules.tick(care_model,.25,[1])
	check(care_model.data.five_day.holds.has("dress") and care_model.data.five_day.holds.dress.progress==.25,"offline medical caregiver preserves completed work")
	check(care_model.valid(care_model.data),"offline partial medical work remains save-valid")
	var care_path="user://qa-five-day-caregiver-roundtrip.json"
	check(care_model.save_game(care_path),"write interrupted medical work")
	var care_loaded=State.new(); check(care_loaded.load_game(care_path),"reload interrupted medical work")
	helper.id=7; helper.online=[1,7]
	check(Rules.start_hold(care_loaded,"D5-07","dress",helper).ok and care_loaded.data.five_day.holds.dress.actor==7 and care_loaded.data.five_day.holds.dress.progress==.25,"same caregiver new peer resumes saved work")
	var substitute={"id":3,"station":"injured_player","online":[1,3,7],"token":"substitute".sha256_text()}
	check(not Rules.start_hold(care_loaded,"D5-07","dress",substitute).ok,"online caregiver retains exclusive treatment custody")
	care_loaded.data.five_day.holds.dress.released=true
	Rules.hold_tick(care_loaded,.25,{7:helper})
	check(care_loaded.data.five_day.holds.dress.progress==.25,"released medical work cannot advance from leftover held input")
	check(Rules.start_hold(care_loaded,"D5-07","dress",substitute).ok and not care_loaded.data.five_day.holds.dress.released,"explicit release permits online caregiver handoff")
	helper.online=[1,7]; check(Rules.start_hold(care_loaded,"D5-07","dress",helper).ok,"offline replacement permits return to original caregiver")
	substitute.online=[1,3]; check(Rules.start_hold(care_loaded,"D5-07","dress",substitute).ok and care_loaded.data.five_day.holds.dress.progress==.25,"another caregiver can continue after original caregiver disconnects")
	var bad_care=care_loaded.data.duplicate(true); bad_care.five_day.holds.dress.token=17
	check(not care_loaded.valid(bad_care),"malformed saved caregiver token is rejected")
	bad_care=care_loaded.data.duplicate(true); bad_care.five_day.holds.dress.released="false"
	check(not care_loaded.valid(bad_care),"malformed saved caregiver release is rejected")
	var bedside=care_loaded.data.five_day
	bedside.holds.clear(); bedside.done.dress=true
	bedside.injury={"actor":1,"token":"a".repeat(64),"time":67,"part":"前臂","treated":true}
	var pen={"id":7,"station":"medical_card","online":[1,7],"token":caregiver,"task":"record","held":true}
	check(not Rules.act(care_loaded,"D5-07","record",pen).ok,"a single request cannot sign the sheet")
	check(Rules.start_hold(care_loaded,"D5-07","record",pen).ok,"the caregiver starts a real writing hold")
	Rules.hold_tick(care_loaded,.25,{7:pen}); Rules.hold_tick(care_loaded,.25,{})
	Rules.tick(care_loaded,.25,[1,3])
	check(bedside.holds.record.released and bedside.holds.record.progress==.25,"departing writer leaves the ink intact")
	pen.id=3; pen.online=[1,3]; pen.token=bedside.injury.token
	check(not Rules.start_hold(care_loaded,"D5-07","record",pen).ok,"patient token cannot write under a new peer id")
	pen.token=substitute.token
	check(Rules.start_hold(care_loaded,"D5-07","record",pen).ok and bedside.holds.record.actor==3 and bedside.holds.record.progress==.25,"a new helper resumes the original sheet")
	m=fresh(); Rules.enter(m,"D5-06")
	for i in 20: Rules.tick(m,.25,[1],1)
	check(m.data.five_day.pressure==0,"held pressure prevents hatch failure")
	var hatch=preload("res://scripts/campaign/five_day_hatch_struggle.gd")
	check(hatch.needed({"pressed_pads":5},Rules.required_pressers(8,false))==1,"two occupied edges still leave a third for a large group")
	check(hatch.needed({"pressed_pads":5},Rules.required_pressers(8,true))==0,"the installed spare actually frees a helper")
	m.data.five_day.world.hatch_struggle={"stop":true}
	for i in 16: Rules.tick(m,.25,[1],1)
	var slipped=float(m.data.five_day.pressure)
	check(slipped>0 and slipped<16,"foot stop slows but does not cancel pressure")
	for i in 4: Rules.tick(m,.25,[1],2)
	check(m.data.five_day.pressure==0,"an actual treadle hold relieves the stop")
	m.data.five_day.done.pin=true
	for i in 20: Rules.tick(m,.25,[1],1)
	check(m.data.five_day.pressure==0,"wedged bar takes over during self-escape")
	m.data.five_day.done.erase("pin"); m.data.five_day.world.hatch_struggle.stop=false
	for i in 120: Rules.tick(m,.25,[1],0)
	check(m.data.five_day.failed,"unheld hatch eventually fails")
	m=fresh(); var corrupt=m.data.duplicate(true); corrupt.five_day.elapsed="invalid"
	check(not m.valid(corrupt),"malformed story clocks rejected at load")
	corrupt=m.data.duplicate(true); corrupt.five_day.holds={"notice":{"actor":1,"progress":"bad","station":"repair_notice"}}
	check(not m.valid(corrupt),"malformed hold progress rejected at load")
	var legacy=State.new(); legacy.begin(123)
	check(legacy.data.has("five_day") and legacy.valid(legacy.data),"default new game enters the current story")
	var clock_model=fresh()
	for pair in [["D4-02",false],["D4-03",true],["E-01",false]]:
		Rules.enter(clock_model,pair[0]); check(preload("res://scripts/campaign/household_tasks.gd").evening(clock_model.data)==pair[1],"five-day world lighting follows authored clock "+pair[0])
	var path="user://qa-five-day-roundtrip.json"
	check(m.save_game(path),"write real atomic v2 save file")
	var loaded=State.new(); check(loaded.load_game(path),"load real v2 save file")
	check(loaded.data.five_day.codes==m.data.five_day.codes,"session codes persist through actual disk save")

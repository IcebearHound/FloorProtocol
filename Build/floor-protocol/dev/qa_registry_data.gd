extends SceneTree
## A04 model-level checks. qa_registry_walk and qa_registry_relay exercise
## actual rays, controls, shared receipts and who keeps the payment.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Archive=State.Civic.Archive
const Shift=Archive.Shift
const BOTH="205,235,726,231"
var h="a".repeat(64)
var g="b".repeat(64)
var checks=0
var failed=[]
var path="user://contact-"+str(Time.get_ticks_usec())+".json"

func ok(condition: bool,description: String):
	checks+=1
	if not condition:
		print("NEGATIVE FAIL ",description)
		failed.append(description)

func roster(model) -> Dictionary:
	var c={"model":model,"game":{"authority":true},"member_tokens":{1:h,7:g}}
	Shift.reconcile(c,1)
	return c

func agent(id: int,at: String,valid=true) -> Dictionary:
	return {"id":id,"token":g if id==7 else h,"station":at,"job_room_valid":valid}

func count(model,peer: int) -> int:
	return int(Shift.owned(model.data,peer).get(Archive.FILE,0))

func visit(model,id: int):
	return model.act("civic_visit",Archive.NAME,agent(id,Archive.KEEP))

func move_box(model,id: int,at: String):
	return model.act("civic_work",at,agent(id,at))

func begin():
	var model=State.new()
	model.begin(25)
	return model

func walk():
	var s=begin()
	var c=roster(s)
	var step=s.data.five_day.event
	var required=s.data.five_day.done.duplicate(true)
	var actor=agent(7,Archive.KEEP)
	actor.token=h
	s.act("civic_visit",Archive.NAME,actor)
	ok(Archive.state(s.data).is_empty(),"live member and token must agree")
	var legacy=s.data.duplicate(true)
	legacy.five_day={}
	ok(not Archive.open(legacy),"no five-day record")
	s.act("civic_visit",Archive.NAME,agent(7,Archive.ROOM))
	move_box(s,7,Archive.ROOM)
	ok(Archive.state(s.data).is_empty() and count(s,7)==0,"must accept from the keeper")
	var voice=preload("res://scripts/dialogue/qwen_voice.gd")
	var keeper=State.Civic.JOBS.abandoned.speaker
	var offer=visit(s,7)
	ok(voice.spoken_text(offer)==State.Civic.JOBS.abandoned.brief and offer.contains("合计 ¥120") and not voice.lookup(keeper,offer).is_empty(),"keeper assigns the job in his own voice")
	ok(Archive.follow(s.data,7)==Archive.ROOM,"first stop")
	s.act("civic_work",Archive.ROOM,agent(7,Archive.ROOM,false))
	s.act("civic_work",Archive.ROOM,agent(7,Archive.DESK))
	move_box(s,7,Archive.DESK)
	ok(count(s,7)==0 and Archive.state(s.data).step==0,"wrong area, wrong target, reversed steps")
	s.act(Archive.ACTION,BOTH,agent(7,Archive.ROOM))
	ok(not Archive.proven(s.data),"no premature proof")
	move_box(s,7,Archive.ROOM)
	move_box(s,1,Archive.ROOM)
	ok(count(s,7)==1 and count(s,1)==0,"only one package")
	ok(Archive.follow(s.data,7)==Archive.DESK and Archive.follow(s.data,1).is_empty(),"only the carrier needs the desk")
	move_box(s,1,Archive.DESK)
	ok(Archive.state(s.data).step==1 and count(s,7)==1,"no theft at the desk")
	ok(s.save_game(path),"save with a live guest carrying 07")
	var restored=State.new()
	ok(restored.load_game(path) and not restored.loaded_backup,"load first copy")
	if restored.data.is_empty(): return
	s=restored
	c=roster(s)
	ok(count(s,7)==1 and not Shift.reclaim_story_items(c),"connected guest keeps 07")
	var bag=Shift.bag(s.data,g)
	bag.erase(Archive.FILE)
	var ledger=s.data.physical_items
	ledger.ground_serial=1
	ledger.ground={"1":{"item":Archive.FILE,"region":"home","at":[3024.,.51,35.]}}
	Shift.reconcile(c,1)
	ok(Shift.valid(s.data) and count(s,1)+count(s,7)==0 and Archive.direction(s.data,7).contains("掉"),"dropped copy is the only one")
	c.member_tokens.erase(7)
	Shift.reclaim_story_items(c)
	ok(count(s,1)==0 and ledger.ground.size()==1,"no reclamation from the ground")
	ledger.ground={}
	bag[Archive.FILE]=1
	ok(Shift.reclaim_story_items(c) and count(s,1)==1 and not bag.has(Archive.FILE),"recover from absent carrier")
	ok(not Shift.reclaim_story_items(c),"only once")
	c=roster(s)
	ok(count(s,7)==0 and count(s,1)==1,"reconnect never duplicates")
	move_box(s,1,Archive.DESK)
	ok(count(s,1)==0 and Archive.follow(s.data,1)==Archive.KEEP and Archive.state(s.data).step==2,"delivery, not a second carry")
	var before=int(s.data.funds)
	var meds=int(s.data.supplies.get("medicine",0))
	var guest=State.Accounts.ensure(s.data,g)
	guest.serial=State.Accounts.MAX_SERIAL
	s.begin_wallet(g)
	var pending=visit(s,7)
	s.end_wallet()
	ok("钱包" in pending and not Archive.state(s.data).paid and not s.has_fact("civic_abandoned") and guest.ledger.is_empty(),"unpostable keeper fee leaves the claim open")
	ok(Archive.follow(s.data,7)==Archive.KEEP and s.data.supplies.get("medicine",0)==meds and count(s,1)+count(s,7)==0,"no early medicine or second box on a deferred receipt")
	guest.serial=0
	var fee=visit(s,7)
	ok(fee.contains("¥120（含社区补贴 ¥112）") and not voice.lookup(keeper,fee).is_empty(),"fee plays the original voice")
	ok(Archive.follow(s.data,1)==Archive.ROOM,"can collect before checking the second case")
	visit(s,1)
	ok(s.data.funds==before+120 and s.data.supplies.medicine==meds+1 and Shift.bag(s.data,g).medicine==1,"once only")
	for invalid in ["","a,b,c,d","-1,4,726,231","205,235,205,235","205,235,003,003","0205,235,726,231","205,235,726,1","42,42","820,235,175,9"]:
		ok(not State.Civic.permitted(Archive.ACTION,invalid,Archive.ROOM),"refuse "+invalid)
		s.act(Archive.ACTION,invalid,agent(1,Archive.ROOM))
	s.act(Archive.ACTION,BOTH,agent(1,Archive.DESK))
	s.act(Archive.ACTION,BOTH,agent(1,Archive.ROOM,false))
	ok(not Archive.proven(s.data),"only distinct faces from the negative bench")
	ok(State.Civic.permitted(Archive.ACTION,"726,231,205,235",Archive.ROOM),"either order")
	s.act(Archive.ACTION,BOTH,agent(1,Archive.ROOM))
	ok(Archive.proven(s.data) and Archive.follow(s.data,7).is_empty(),"file even after payout")
	ok(s.act(Archive.ACTION,BOTH,agent(1,Archive.ROOM)).is_empty(),"no second filing")
	ok(visit(s,1)==Archive.final_line(s.data) and Archive.final_line(s.data).contains("嗓子"),"the keeper's missing sentence")
	ok(s.data.five_day.event==step and s.data.five_day.done==required,"not a mandatory objective")
	ok(s.save_game(path),"save after proof")
	var copy=State.new()
	ok(copy.load_game(path) and not copy.loaded_backup and Archive.proven(copy.data) and Archive.state(copy.data).paid,"proof and fee survive")

func flight_handoff():
	var s=begin()
	roster(s)
	visit(s,7)
	var ledger=s.data.physical_items
	var craft={"phase":"manual","load":""}
	ledger.airlift={g:craft}
	var pilot=agent(7,Archive.ROOM)
	pilot.airlift=true
	s.act("civic_work",Archive.ROOM,pilot)
	ok(craft.load==Archive.FILE and Archive.follow(s.data,7)==Archive.DESK and "按 F" in Archive.goal(s.data,7),"only the manual pilot can fly the case to the desk")
	ledger.members={"1":h,"17":g}
	ok(Archive.follow(s.data,7).is_empty() and Archive.follow(s.data,17)==Archive.DESK,"the flight follows the pilot after reconnect")
	ok(Archive.follow(s.data,1).is_empty() and "按 E" in Archive.direction(s.data,1),"a teammate can take the case but cannot fly it")
	for phase in ["return","emergency","grounded","docked"]:
		craft.phase=phase
		var prompt=Archive.goal(s.data,17)
		ok(Archive.follow(s.data,17).is_empty() and "按 F" not in prompt and ("停稳" if phase in ["return","emergency"] else "收机") in prompt,"no manual delivery while "+phase)
		ok("按 E" in Archive.goal(s.data,1) and "收机" not in Archive.goal(s.data,1),"teammate retrieves the load, not the drone: "+phase)

func paid_retry():
	var s=begin()
	roster(s)
	visit(s,7)
	move_box(s,7,Archive.ROOM)
	s._checkpoint()
	move_box(s,7,Archive.DESK)
	s.begin_wallet(g)
	visit(s,7)
	s.end_wallet()
	s.mirror_payments()
	s.mirror_payments()
	if not s.restore_checkpoint(): ok(false,"restore paid file delivery: "+s.error); return
	roster(s)
	ok(count(s,7)==0 and count(s,1)==0 and Archive.state(s.data).paid and s.has_fact("civic_abandoned"),"a paid delivery cannot restore the old box from a bag")
	ok(Shift.bag(s.data,g).get("medicine",0)==1 and s.data.personal_wallets[g].cents==State.Accounts.INITIAL_CENTS+12000,"one medicine and one payment stay with the collector")

func conversion():
	for mode in ["held","dropped","parcel"]:
		var s=begin()
		var c=roster(s)
		visit(s,7)
		s.data.civic_jobs.abandoned.step=1
		s.data.cargo={"item":"parcel" if mode=="parcel" else "civic:abandoned","token":g,"holder":0 if mode=="dropped" else 7,"position":[22.,.5,32.]}
		Shift.reconcile(c,1)
		Shift.reconcile(c,1)
		if mode=="held":
			ok(s.data.cargo.is_empty() and count(s,7)==1 and count(s,1)==0,"unpack former cargo once")
		elif mode=="dropped":
			ok(s.data.cargo.is_empty() and Archive.follow(s.data,1)==Archive.ROOM and count(s,1)+count(s,7)==0,"unattended old cargo returned to original shelf")
		else:
			ok(s.data.cargo.item=="parcel" and count(s,7)==0,"courier unaffected")

func _init():
	walk()
	flight_handoff()
	paid_retry()
	conversion()
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("NEGATIVES ",checks," checks ",failed.size()," failures")
	quit(0 if failed.is_empty() and checks>=40 else 1)

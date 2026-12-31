extends "res://dev/qa_five_day_rules.gd"
## --script res://dev/qa_narrative_thread.gd, with an isolated user directory.
## Use the real task runner, saves, page binding, buttons and keyboard focus.
const Story=preload("res://scripts/campaign/carbon_story.gd")
const Pages=Story.Pages
const FontSet=preload("res://scripts/registry_skin.gd")
var campaign
var events=[]

func fresh():
	campaign=super.fresh()
	return campaign

func play(m,steps: Array):
	for id in steps:
		var result=execute(m,id)
		check(result.ok,"recorded step: "+id+" / "+result.text)
		if not result.ok: return

func leaf(data: Dictionary,id: String,reader="") -> Dictionary:
	var leaves=Pages.pages(data,"",reader)
	for item in leaves:
		if item.id==id: return item
	check(false,"missing "+id)
	return {}

func fits(text: String,pt: int,width: int,face: Font=FontSet.BODY) -> bool:
	return not text.is_empty() and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x<=width

func printed(text: String) -> bool:
	return text.count("\n")<=1 and Array(text.split("\n")).all(func(s): return fits(s,20,455))

func check_thread(t: Dictionary):
	check(fits(t.title,28,340,FontSet.DISPLAY),"heading "+t.title)
	check(fits(t.note,20,398),"notation "+t.note)
	for row in [t.first,t.second]:
		check(fits(row[0],17,323),"source "+row[0])
		var time=":" in row[1]
		check(fits(row[1],28 if time else 20,325,FontSet.INDEX if time else FontSet.BODY),"exhibit "+row[1])

func walkthrough():
	for route in ["safe","open"]:
		golden_path(route,1)
		var data=campaign.data
		var before=data.duplicate(true)
		var leaves=Pages.pages(data)
		check(leaves.size()==28 and leaves.map(func(p): return p.id)==Rules.catalog().keys(),"intake closes E-02 once, in order")
		check(leaves.all(func(p): return not p.live),"no live home instructions once registered")
		var seen=[]
		for page in leaves:
			check(printed(page.body),"closed leaf "+page.id+" / "+page.body)
			if page.has("thread"):
				check_thread(page.thread)
				check(page.thread.back.is_empty() or page.thread.back in seen,"reference points backward "+page.id)
			seen.append(page.id)
		check(data==before,"turning all leaves is read-only")
		var window=leaf(data,"D1-03")
		check(("窗" in window.body)==(route=="safe"),"only the refusal leads to broken glass")
		var gift=leaf(data,"D3-01")
		check(("下一家" in gift.body)==(route=="open"),"keep vs give the clean cloth")
		check(("脖子" in leaf(data,"D4-01").body)==(route=="safe"),"only the refusal requires inspection")
		check(("数到十" in leaf(data,"D4-01").body)==(route=="open"),"evading the three visitors is not a second door-closing task")
		check(not ("横杆" in leaf(data,"D5-04").body),"skipping the extra brace is not an installation")
		check(leaf(data,"D3-06").thread.back=="D2-04" and leaf(data,"D4-04").thread.back=="D2-04","the place card and curtain refer back to the bow")
		var wire=leaf(data,"D5-05")
		check(wire.day==6 and wire.clock=="00:08" and "原地" in wire.choice,"date after midnight and no false excursion")
		check(wire.has("thread") and wire.thread.back=="D1-02" and "11:02" in wire.thread.first[1] and "00:10" in wire.thread.second[1],"two minutes recur only after the correction")
		check(leaf(data,"E-02").thread.back=="D1-01","check with the original contact, from home to the yellow line")

func paper_trail():
	var m=fresh()
	var f=m.data.five_day
	check(not Pages.pages(m.data).front().has("thread"),"no comparison on waking")
	play(m,["wifi_check","data_pack","repair_sms","ask","slip"])
	check(not Pages.pages(m.data).front().has("thread"),"the visitor has not yet been verified")
	play(m,["callback","admit","pliers","network","close"])
	check(f.event=="D1-02" and not Pages.pages(m.data).back().has("thread"),"texts are not observations until opened")
	play(m,["sms","parcel","question"])
	check(not "杯" in Pages.pages(m.data).back().body,"invitation alone does not reveal the cup")
	var before=m.data.duplicate(true)
	play(m,["private_call","threshold","enter","escape","store"])
	check(f.event=="D1-03" and "杯底" in leaf(m.data,"D1-02").body,"crossing after looking preserves the observation")
	check(not Pages.pages(m.data).back().has("thread"),"wait for the knock before writing down the demand")
	play(m,["ask"])
	check(leaf(m.data,"D1-03").thread.second[1]=="东西给我。","the chase changes the next demand")
	var path="user://qa-narrative-"+str(Time.get_ticks_usec())+".json"
	var copy=State.new()
	var saved=m.save_game(path) and copy.load_game(path)
	check(saved,"journal survives a save on disk")
	if saved: check(Pages.pages(copy.data)==Pages.pages(m.data),"restored text, choice and time stamps agree")
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	m.data=before
	play(m,["enter","escape","store"])
	check(not "杯" in leaf(m.data,"D1-02").body,"the same choice without looking never supplies the clue")
	Rules.enter(m,"D2-01")
	play(m,["ask","open","escape","station"])
	check(not Pages.pages(m.data).back().has("thread"),"no invented frozen-food label")
	Rules.enter(m,"D2-01")
	play(m,["ask","label","open","escape","station"])
	check("披萨" in Pages.pages(m.data).back().thread.second[1],"seen label survives opening the door")
	var old=Pages.live_key(m.data.five_day,"")
	m.data.five_day.done.erase("station")
	m.data.five_day.done.real_label=true
	check(Pages.live_key(m.data.five_day,"")!=old,"same count on a different route invalidates the pause note")

func coverage():
	var m=fresh()
	var f=m.data.five_day
	var ids=Rules.catalog().keys()
	check(ids==Pages.START.keys() and ids==Pages.END.keys(),"opening and closing text for each visit")
	for id in ids:
		f.history=ids.slice(0,ids.find(id))
		Rules.enter(m,id)
		var pages=Pages.pages(m.data)
		check(pages.size()==f.history.size()+1 and pages.back().live,"only reached pages: "+id)
		check(printed(pages.back().body) and printed(Pages.END[id]),"fits the ruled sheet: "+id)
		for task in Rules.catalog()[id].tasks:
			f.done[task.id]=true
			if task.has("group"): f.branches[task.group]=task.id
			var body=Pages.recollection(f,id,true)
			check(printed(body),"active leaf "+id+"/"+task.id+": "+body)
			var pair=Pages.Threads.for_page(m.data,id,true)
			if not pair.is_empty(): check_thread(pair)
	var data=m.data
	f.injury={"time":32}
	f.branches.power_priority="power_camera"
	check("00:32" in leaf(data,"D5-07").body and "手电" in leaf(data,"D5-07").body,"real injury minute and bedside light")
	f.branches.power_priority="power_light"
	check("靠听" in leaf(data,"D5-07").body,"powering the light costs the camera")
	f.world.false_platform={"seen":{"self":3.0},"returned":true}
	check("没有车" in leaf(data,"D5-05","self").body and not "没有车" in leaf(data,"D5-05","other").body,"the sketch is personal, not a group achievement")
	f.world.hospital_visit={"collected":false}; f.branches.donation="donate"
	check("拿走" not in leaf(data,"D3-01").body,"a closed door is not a pickup")
	f.world.hospital_visit.collected=true
	check("拿走" in leaf(data,"D3-01").body,"wait for physical collection")
	f.branches.extra_bar=true
	check("横杆" in leaf(data,"D5-04").body,"remember an installed brace")
	f.world.backwash="wet"; data.evidence.five_red_cord={}
	check("不是自己的" in leaf(data,"D2-04").thread.first[1],"wet receipt")
	f.world.backwash="dry"
	check("留在本机" in leaf(data,"D2-04").thread.first[1],"dry receipt")
	f.world.erase("backwash")
	check(not leaf(data,"D2-04").has("thread"),"no receipt for a missed room")
	f.codes.notice="legacy"
	var wire=leaf(data,"D5-05")
	check(wire.day==5 and wire.clock=="23:48","older recordings keep their own date")
	Rules.enter(m,"D3-06")
	f.done={"glass":true,"shutter":true,"bolt":true}
	var task=Rules.find_task(data,"glass")
	m.record_activity(Rules.field_title(data),Rules.task_receipt(f.event,task,f))
	check(Pages.last_receipt(data,Rules.current(data))==Rules.task_receipt(f.event,task,f),"actual last repair, not file order")

func paired_witnesses():
	var m=fresh()
	var data=m.data; var f=data.five_day
	f.history=["D1-05","D4-02"]
	Rules.enter(m,"D4-03")
	f.done.record=true
	f.items.paper_map=true
	check(not leaf(data,"D4-03").has("thread"),"an old map alone cannot identify the umbrella")
	Rules.evidence(m,"watch_shadow","车库断线后 · 驿站与卧室","红伞停了。楼上的手也停了。")
	var page=leaf(data,"D4-03")
	check(printed(page.body) and page.has("thread") and page.thread.back=="D1-05","only the two feeds explain the pencil marks")
	if page.has("thread"):
		check_thread(page.thread)
		var source=leaf(data,page.thread.back).body
		check(printed(source) and page.thread.first[1] in source,"the clipped quote is on the page it points to")
	f.items.erase("paper_map")
	check(not leaf(data,"D4-03").has("thread") and "红伞" not in leaf(data,"D1-05").body,"no quotation from a map never taken")
	f.history.append("D4-03")
	Rules.enter(m,"D5-06")
	f.injury={"token":"patient","time":32,"actor":1}
	f.done.pin=true
	check("同伴" in leaf(data,"D5-06","helper").body and "牙印" not in leaf(data,"D5-06","helper").body,"other perspective while still trapped")
	f.history.append("D5-06")
	Rules.enter(m,"D5-07")
	f.injury.actor=7
	check("抽回胳膊" in leaf(data,"D5-06","patient").body and "同伴" in leaf(data,"D5-06","helper").body,"the injury stays with the patient after reconnect")
	check("同伴" in leaf(data,"D5-07","helper").body and "同伴" not in leaf(data,"D5-07","patient").body,"only the uninjured see their companion bleed")
	var key=Pages.live_key(f,"helper")
	check(key!=Pages.live_key(f,"patient"),"a cached bedside note cannot cross identities")
	f.done.dress=true
	check("00:32" not in leaf(data,"D5-07","helper").body,"bandaging is not the time entry")
	f.done.record=true
	for reader in ["patient","helper"]:
		check("00:32" in leaf(data,"D5-07",reader).body,"shared time after writing it down: "+reader)

func fifth_day_traces():
	const Brief=preload("res://scripts/campaign/field_brief.gd")
	var m=fresh(); var f=m.data.five_day
	f.history=["D1-03","D3-02","D5-02"]
	m.data.evidence.five_blueprint={}
	Rules.enter(m,"D5-03")
	check("卫生间" in Brief.story(f)[1],"the bathroom hatch is the only way in")
	f.done.breaker=true
	check("脚步" in leaf(m.data,"D5-03").body and "手轮" in Brief.story(f)[1],"steps behind the player while turning the wheel")
	check(Rules.procedural_history({"speaker":"接通检修井旁路","text":"手摇完成末段闭锁"}),"pre-rename task receipts are not dialogue")
	f.done.crank=true
	check("铭牌" in Brief.story(f)[1],"the next clue is on the gate")
	Rules.enter(m,"D5-06")
	for installed in [false,true]:
		f.branches.extra_bar=installed
		var trace=leaf(m.data,"D5-06").thread
		check_thread(trace)
		check(trace.back=="D5-02" and ("黄环" in trace.second[1])==installed and ("黄环" in Brief.story(f)[1])==installed,"rust is common, the brace is optional")
	Rules.enter(m,"D5-07")
	f.world.clinic={"recorded":false}
	f.world.medical_care={"outside_voice":false,"guidance":"card"}
	check(not leaf(m.data,"D5-07").has("thread") and "图示卡" in Brief.story(f)[1],"the card does not imply a visitor or a nurse call")
	f.world.medical_care.outside_voice=true
	var door=leaf(m.data,"D5-07").thread
	check_thread(door)
	check(door.back=="D1-03" and "开门" in door.second[1],"only the actual voice recalls the first doorstep")
	f.done.dress=true
	check("图示卡" in leaf(m.data,"D5-07").body,"no invented nursing lesson after dressing")

func dawn_route():
	const Brief=preload("res://scripts/campaign/field_brief.gd")
	const Checks=preload("res://scripts/campaign/five_day_evacuation_checks.gd")
	var m=fresh(); var f=m.data.five_day
	f.history=["D5-03","D5-05"]
	m.data.evidence.five_plate={}
	Rules.enter(m,"E-01")
	check(Rules.procedural_history({"speaker":"清晨地下出发","text":"复听清晨启动批次、区段与当次问答"}),"the old radio heading remains an activity, not speech")
	var trip={"route":{"gate_secured":false},"live":{"1":"patient","2":"partner"}}
	f.world.evacuation=trip
	trip.sources=Checks.create({"model":m,"game":{"players":[1,2]},"member_tokens":{1:"patient",2:"partner"}})
	play(m,["radio"])
	var copy=m.data.evidence.five_dawn_broadcast.text
	check(f.codes.section in copy and f.codes.answer in copy and trip.sources.radio.carriage in copy,"the transcribed pass includes section, challenge and carriage")
	f.done.merge({"observe":true,"open":true})
	var before=Pages.live_key(f,"")
	check("影子" not in leaf(m.data,"E-01").body and "过闸" in Rules.objective(m.data),"do not start watching before everyone crosses")
	trip.route.gate_secured=true
	check(Pages.live_key(f,"")!=before and "停步" in Brief.story(f)[0] and "回头" in Rules.objective(m.data),"the gate closing changes the prompt before the next receipt")
	f.done.steps=true
	check("影子" in leaf(m.data,"E-01").body,"footprints only after looking back")
	check(Rules.find_task(m.data,"sign").is_empty() and Rules.available(m.data,Rules.find_task(m.data,"bridge")),"watching the grille leads directly to the bridge")
	var badge=Checks.content("five_evac_receiver",trip,f)
	var wall=Checks.content("five_evac_entrance",trip,f)
	check("06:30" in badge and f.codes.section not in badge and f.codes.section in wall,"the first desk receipt cannot double as a check of the wall")
	trip.sources.callback.registry.departed=true
	check("2 / 2" in Checks.content("five_evac_phone",trip,f),"former registrants do not inflate the live party")
	trip.sources.callback.registry.erase("partner")
	check(Checks.registered_here(trip)==1 and not Checks.mismatch("answer",trip,f,trip.live.values()).is_empty(),"an old name cannot substitute for a present unregistered member")
	Rules.enter(m,"E-02")
	f.done={"batch":true,"route":true}
	m.data.evidence.five_evac_route={}
	var pair=leaf(m.data,"E-02").thread
	check_thread(pair)
	check(pair.back=="D5-03" and pair.second[1]==f.codes.section,"the station entrance refers back to the actual rubbing")
	trip.line={"invited":false,"dial_at":0.}
	m.data.total_time=2.
	check("补登记" in Rules.objective(m.data),"invite only missing people to the handset")
	check("等同伴" in Rules.objective(m.data,1) and Rules.objective(m.data,2).begins_with("去左边"),"only the missing partner needs to go to the phone")
	trip.sources.callback.registry.partner=true
	check("听社区回电" in Rules.objective(m.data) and not Rules.settle_station_signal(m),"a connected line alone cannot power the route")
	f.done.answer=true
	var destination=trip.sources.terminal.destination
	trip.sources.terminal.destination="错站"
	check(not Rules.settle_station_signal(m) and not f.done.has("terminal"),"a mismatched terminal stays dark")
	trip.sources.terminal.destination=destination
	check(Rules.settle_station_signal(m) and f.done.has("terminal") and m.data.evidence.has("five_train_terminal"),"a save between the call and the signal catches up")
	check(not Rules.settle_station_signal(m) and "护士" in Rules.objective(m.data) and not f.done.has("train"),"only one signal, with handover and door still physical")

func station_handoff():
	const Brief=preload("res://scripts/campaign/field_brief.gd")
	var m=fresh()
	Rules.enter(m,"E-02")
	var f=m.data.five_day
	f.done={"batch":true,"route":true}
	check("多了个人" not in Brief.story(f)[1],"a ringing phone does not establish another passenger")
	f.done.merge({"answer":true,"terminal":true,"train":true})
	var early=Brief.story(f)
	check("医务岗" in early[0] and "门还锁着" not in early[1],"the unlocked plunger does not supply the medical record")
	check("掌印还" not in leaf(m.data,"E-02").body,"an untouched print disappears on release")
	f.done.erase("train")
	f.done.medical=true
	f.world.evacuation={}
	check("空车" in Brief.story(f)[1] and "按了一次" not in Brief.story(f)[1],"judge the carriage before referring to any touch")
	f.world.evacuation.knock_at=32.
	check("按了一次" in Brief.story(f)[1],"the print answered only after a wrong touch")
	f.done.train=true
	check("掌印还" in leaf(m.data,"E-02").body,"the print stays only when the wrong switch was pressed")
	f.done.board=true
	check("等那张卡" in leaf(m.data,"E-02").body,"the nurse still holds the card")
	f.world.evacuation.card_return={"returned":true}
	check("传到" in leaf(m.data,"E-02").body,"the card changes hands aboard")
	f.history.append("E-02")
	check("下车" in leaf(m.data,"E-02").body and "登记" not in leaf(m.data,"E-02").body,"the reception desk comes after the blue gate")

func ticket_and_card():
	const Brief=preload("res://scripts/campaign/field_brief.gd")
	const Checks=preload("res://scripts/campaign/five_day_evacuation_checks.gd")
	const Closeout=preload("res://scripts/campaign/facility_closeout.gd")
	var m=fresh(); var f=m.data.five_day
	f.history=["D4-02","D5-07","E-01"]
	Rules.enter(m,"E-02")
	f.injury={"token":"patient","time":32,"part":"前臂","treated":true}
	m.data.evidence.merge({"ferry_return":{},"five_injury_record":{},"morning_stub":{}})
	f.done={"batch":true,"route":true}
	var trip={"line":{"invited":true,"dial_at":-1.}}
	f.world.evacuation=trip
	check("他说他上车" in Brief.story(f)[1] and "回拨" in Rules.objective(m.data),"a claim is not a callback")
	trip.line={"invited":false,"returned":true,"dial_at":-1.}
	var torn=leaf(m.data,"E-02")
	check(torn.returned and torn.thread.back=="D4-02" and "踮起来" in torn.body,"the returned fare is recognized at the desk")
	check_thread(torn.thread)
	f.done.merge({"answer":true,"terminal":true,"medical":true,"train":true,"board":true})
	trip.medical=f.injury.duplicate()
	trip.card_return={"token":"patient","from":"partner","returned":true}
	trip.ride_seconds=6.
	var patient=leaf(m.data,"E-02","patient")
	check(patient.returned and patient.thread.back=="D5-07" and "00:32" in patient.thread.first[1] and "传到" in patient.body,"the card reaches its owner without losing the stub")
	check_thread(patient.thread)
	check("递到同伴" in leaf(m.data,"E-02","partner").body,"the actual donor remembers handing over the card")
	trip.card_return.from="medic"
	check("护士" in leaf(m.data,"E-02","patient").body,"a solo traveller receives the same card from the medic")
	check(Rules.guide_station(f,Rules.find_task(m.data,"arrive")).is_empty() and "下车" not in Rules.objective(m.data),"no route to the departed platform or premature invitation to get off")
	trip.watch={"gone":-1.}
	check("咔嚓" not in leaf(m.data,"E-02").body,"a torn ticket is not proof of seeing the conductor")
	trip.watch.gone=18.
	trip.ride_seconds=35.
	check("咔嚓" in leaf(m.data,"E-02").body and "站名" in Rules.objective(m.data),"the passenger encounter ends before the stop decision")
	f.history.append("E-02")
	trip.arrived=true
	check("下车" in leaf(m.data,"E-02").body,"keeping the stub cannot mask arrival")
	m.data.stage="complete"
	m.data.outcome="列车驶向南出口。"
	m.data.facility_closeout={"transfer_aboard":1}
	var note=Checks.departure_story(m.data)
	check("00:32" in note and Closeout.present(m.data).keepsake=="stub","the last train preserves both the original injury minute and breakfast")
	f.world.medical_care={"outside_voice":true}
	note=Checks.departure_story(JSON.parse_string(JSON.stringify(m.data)))
	check("门外" in note and "林护士" in note and printed(note.get_slice("\n\n",1)) and m.data.outcome=="列车驶向南出口。","continue echoes only the heard voice without rewriting the result")
	trip.card_return.token="other"
	check(Checks.departure_story(m.data)==m.data.outcome,"another patient's record cannot supply the ending")
	trip.card_return.token="patient"
	m.data.facility_closeout={}
	check(Checks.departure_story(m.data)==m.data.outcome,"the first evacuation cannot establish the last passenger")

func press_key(book,code):
	var tap=InputEventKey.new(); tap.keycode=code; tap.pressed=true
	check(book.key_input(tap),"book key "+str(code))

func photo(tag: String):
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()=="headless" or folder.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(tag+".png"))==OK,tag)

func notebook():
	var m=fresh(); var f=m.data.five_day
	Rules.enter(m,"D1-02")
	play(m,["sms"])
	f.history=Rules.catalog().keys().slice(0,Rules.catalog().keys().find("E-01"))
	Rules.enter(m,"E-01")
	f.branches.broadcast_choice="wait"
	m.data.evidence.five_wire_notice={}
	m.data.evidence.five_injury_record={}
	m.data.evidence.five_red_cord={}
	m.data.evidence.five_cut_shadow={}
	f.injury={"time":32}
	var data=m.data
	var page=Story.Book.new()
	root.add_child(page)
	page.position=((root.get_visible_rect().size-page.EXTENT)*.5).round()
	page.command.connect(func(verb,value): events.append([verb,value]))
	var slip=Story.Record.page(data,Story.Record.phase(data))
	var job={"id":"observe","title":Rules.ACTION_WORDS.get("E-01/observe","检查双闸，确认通路净空"),"choice":false,"busy":false,"tracked":false,"label":"","route":"","have":false}
	check(not leaf(data,"D5-05").has("thread"),"no future correction from generated codes")
	Rules.record_refuge_correction(m)
	var batch="第"+f.codes.batch+"批"
	check("第　批" in leaf(data,"D5-05").body and batch not in leaf(data,"E-01").body,"the correction gives a time, not the batch")
	play(m,["radio"])
	check(batch in leaf(data,"E-01").body and "抄件" in leaf(data,"E-01").body,"the dawn call completes the blank; the section is printed")
	var before=m.data.duplicate(true)
	var stack=Pages.pages(data)
	page.bind(stack,[job],slip,false,true,true)
	check(page.insert()=="thread" and page.buttons.has("recall"),"the log offers an earlier source without a modal")
	await photo("dawn")
	page.buttons.recall.pressed.emit()
	check(page.sheet().id=="D5-05" and "11:02" in page.accessibility_name and "00:10" in page.accessibility_name,"jump to the compared clocks")
	await photo("minutes")
	press_key(page,KEY_F)
	check(page.insert()=="slip" and not page.buttons.has("recall"),"F keeps the original utility slip accessible")
	press_key(page,KEY_F)
	page.buttons.recall.pressed.emit()
	check(page.sheet().id=="D1-02","turn to the handwritten source")
	await photo("sms")
	page.buttons.last.pressed.emit()
	check(page.sheet().id=="E-01","return to the live objective")
	page.turn(f.history.find("D4-04"))
	await photo("curtain")
	page.turn(f.history.find("D5-07"))
	await photo("card")
	# A reader can have both personal keepsakes in addition to the thread.
	stack[page.leaf].fare=true
	stack[page.leaf].returned=false
	stack[page.leaf].portraits=1
	stack[page.leaf].again=false
	page.bind(stack,[job],slip,false,true,true)
	var tabs=page.leaves()
	check(tabs==["fare","sketch","thread","slip"],"both keepsakes survive the new clipping")
	for side in tabs:
		var box=page.buttons[side].get_rect()
		check(box.position.x>609 and box.end.x<page.buttons.close.position.x,"inside right page "+side)
		press_key(page,KEY_F)
	await photo("keepsakes")
	page.bind(stack,[job],slip,true,true,true)
	check(page.leaves()==["slip"],"at the utility fitting the original interaction wins")
	press_key(page,KEY_J)
	check(events.back()==["close",""] and events.all(func(e): return e[0] in ["turn","close"]) and m.data==before,"no task, receipt or inventory change from reading")
	page.free()

func run():
	root.unfocusable=true
	coverage()
	paper_trail()
	paired_witnesses()
	fifth_day_traces()
	dawn_route()
	station_handoff()
	ticket_and_card()
	walkthrough()
	await notebook()
	print("NARRATIVE_THREAD ",checks," checks; ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

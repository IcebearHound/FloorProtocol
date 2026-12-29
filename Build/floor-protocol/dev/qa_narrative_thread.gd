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
		check(("同行" in leaf(data,"D4-01").body)==(route=="safe"),"only the refusal requires inspection")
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
	play(m,["radio"])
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
	walkthrough()
	await notebook()
	print("NARRATIVE_THREAD ",checks," checks; ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

extends SceneTree
## Isolated rule/presentation fixture; no production save or desktop input.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Accounts=preload("res://scripts/campaign/phone_accounts.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const Receipt=preload("res://scripts/campaign/story_milestones.gd")
const Chapter=preload("res://scripts/campaign/chapter_director.gd")
const Brief=preload("res://scripts/campaign/field_brief.gd")
const FX=preload("res://scripts/campaign/horror_presentation.gd")
const Sound=preload("res://scripts/sound.gd")
var checks=[]
var failures=[]
var output="user://experience-qa"
class Runtime extends Node:
	var practice=true
	var authority=false
	var ui_block=false
	var local_player: Node3D
func _initialize(): call_deferred("run")
func check(ok: bool,detail: String):
	checks.append({"pass":ok,"detail":detail})
	if not ok: failures.append(detail); push_error(detail)
func view(event: String) -> Dictionary:
	var model=State.new(); model.begin(261025); Rules.enter(model,event)
	return model.public_view()

class PictureRuntime extends Node:
	var graphics_quality=1
	var horror_fx=true
	var phase="playing"
	var ui_block=false
	var state={}
	var campaign={"active":true,"paused":false,"public":{}}

func check_picture():
	var host=PictureRuntime.new(); root.add_child(host)
	var sensor=SubViewport.new()
	sensor.render_target_update_mode=SubViewport.UPDATE_DISABLED
	host.add_child(sensor); FX.camera_fx(sensor,host.horror_fx)
	var camera=sensor.get_node("RetroSecurityCamera")
	var fx=FX.new(); fx.game=host; host.add_child(fx)
	var film_copy=fx.vhs.get_node("BackBufferCopy")
	var camera_copy=camera.get_node("BackBufferCopy")
	check(fx.vhs.find_children("*","BackBufferCopy",true,false).size()==1 and film_copy.copy_mode==BackBufferCopy.COPY_MODE_VIEWPORT,"one fresh copy between film and tape")
	host.campaign.public=view("D1-02")
	fx._process(3.)
	check(not film_copy.is_visible_in_tree() and camera_copy.is_visible_in_tree(),"quiet exploration parks tape but keeps the sensor signal")
	var done=host.campaign.public.five_day.done
	done.enter=true; fx._process(.016)
	check(fx.vhs.effect_enabled and film_copy.is_visible_in_tree() and fx.vhs.intensity>.2,"the first committed danger frame tears the tape")
	host.horror_fx=false; fx._process(.016)
	check(not camera_copy.is_visible_in_tree() and not film_copy.is_visible_in_tree(),"disabling effects parks both copies")
	host.horror_fx=true; fx._process(1.)
	check(camera_copy.is_visible_in_tree() and film_copy.is_visible_in_tree(),"live signals recover on re-enable")
	host.campaign.paused=true; fx._process(.016)
	check(not film_copy.is_visible_in_tree(),"pause removes the tape copy")
	host.campaign.paused=false; fx._process(1.)
	done.escape=true; fx._process(3.)
	check(not film_copy.is_visible_in_tree() and not fx.vhs.effect_enabled,"escape settles to clean film")
	host.free()

func check_briefs():
	var repair=view("D1-01").five_day
	repair.done.admit=true
	repair.world={"repair_tool":{"requested":false}}
	check("卡扣" not in Brief.story(repair)[1],"admitting the technician does not diagnose the fault")
	repair.world.repair_tool.requested=true
	check("卡扣" in Brief.story(repair)[1],"the technician's diagnosis explains his request for pliers")
	var window=view("D1-03").five_day
	window.done={"ask":true}
	var deciding=Brief.story(window)
	window.world={"actors":{"aunt":{"impostor":true,"chasing":true}}}
	check(Brief.story(window)==deciding and "玻璃" not in deciding[1],"no hidden identity or future breakage in a decision")
	window.done.refuse=true
	check("碎裂" not in Brief.story(window)[1],"refusal alone is not the sound of breaking glass")
	window.world.window={"broken":true}
	check("碎裂" in Brief.story(window)[1],"the actual break explains the inspection")
	window.done={"ask":true,"open":true}
	var chase=Brief.story(window)
	check("甩掉她" in chase[0] and "十秒" in chase[1] and "侧窗" not in chase[1],"open door: break sight for ten seconds instead of fixing a window")
	var f=view("D1-04").five_day
	f.done.callback=true
	check("充电宝" in Brief.story(f)[1] and "停电" in Brief.story(f)[1],"warn before the first evening outage, while charging is still possible")
	f=view("D2-01").five_day
	f.done.station=true
	check("保温箱" not in Brief.story(f)[1],"the call only identifies the expected parcel")
	f.done.label=true
	check("保温箱" in Brief.story(f)[1],"compare the parcel with the station after seeing both")
	f=view("D4-02").five_day
	f.done={"route":true,"pickup":true}
	for job in ["route","cameras","board_west","power","alarm","cache","rest"]:
		var brief=Brief.story(f,job)
		check(brief[0]=="做足准备" and "邻里互助" in brief[1],"daylight checklist remains in the same place: "+job)
	f=view("D4-04").five_day
	f.done.outside=true
	var closing=Brief.story(f,"close")
	check("关好四道门" in closing[0] and "失联" not in " ".join(closing),"doors can be closed before losing the signal")
	f.done.signal=true
	closing=Brief.story(f,"close")
	check("失联" in closing[0] and closing[1]==Rules.Work.door_status(f),"signal loss owns the heading; keep all four door states readable")
	f.done.merge({"close":true,"repair_shutter":true,"repair_inner":true,"sweep_lower":true,"sweep_1":true})
	check("可以不查" in Brief.story(f,"repair")[1],"no second compulsory bedroom after a real inspection")
	var tv=view("D5-01")
	var programme=Rules.find_task(tv,"broadcast")
	check("直播" in Rules.action_words(tv,programme),"a new viewer can join the live programme")
	tv.five_day.world.broadcast={"finished":true}
	check("回放" in Rules.action_words(tv,programme) and "直播" not in Rules.action_words(tv,programme),"a late viewer gets the recording, not a dead live link")
	var gate=view("D5-03")
	check("脚步" not in Rules.field_title(gate) and "脚步" not in " ".join(Brief.story(gate.five_day)),"the unpowered gate does not warn about a sound yet")
	gate.five_day.done.breaker=true
	check("脚步" in Rules.field_title(gate) and "脚步" in Brief.story(gate.five_day)[0],"only the breaker earns the footstep title")
	check(Rules.field_title({"five_day":{"event":"D5-03","branches":{"bypass_restored":true}}})==Rules.field_title(gate),"the restored gate keeps its earned notebook heading after the task list resets")
	f=view("D5-05").five_day
	f.done.wire=true
	check("待命" not in Brief.story(f)[1],"an unheard radio cannot contradict the wire")
	f.done.radio=true
	check("待命" in Brief.story(f)[1],"both reports explain the choice after listening")
	f.done.archive=true
	check("待命" in Brief.story(f)[1] and "红牌" in Brief.story(f)[1] and "？" not in Brief.story(f)[1],"both comparisons retire the already answered archive question")
	f.branches.broadcast_choice="descend"
	check("没有接应" not in Brief.story(f)[1],"no station verdict before observation")
	f.done.inspect=true
	check("没有接应" in Brief.story(f)[1],"observed empty track explains the retreat")
	f=view("D5-06").five_day
	f.done.press=true
	check("踏片" in Brief.story(f)[1] and "手臂" not in Brief.story(f)[1],"stabilising a corner does not predict a bite")
	f.done.bar=true
	check("销座" in Brief.story(f)[1] and "手臂" not in Brief.story(f)[1],"the removed red bar leads to its seat")
	f=view("D5-07").five_day
	f.done.record=true
	f.world.preparation={"backup_seconds":0}
	check("监控没电" in Brief.story(f)[1],"a depleted monitor is not offered as a working light source")

func leaving_laundry(chapter,owner: String):
	var state=State.new(); state.begin(261025)
	Rules.enter(state,"D2-02")
	state.data.five_day.history.append("D2-01")
	for key in ["ticket","load","cloth","coat","admin","voice","latch"]: state.data.five_day.done[key]=true
	var resident={"id":1,"station":"laundry_exit"}
	var lines=preload("res://scripts/campaign/five_day_story_feedback.gd")
	state.begin_wallet(owner)
	var result=Rules.act(state,"D2-02","leave",resident)
	state.end_wallet()
	check(result.ok and result.text.contains("洗衣房") and result.text.contains("+¥340") and state.data.five_day.event=="D2-03","receipt belongs to the washhouse, not the later alley")
	check(state.data.five_day.items.get("cloth",false) and not state.data.five_day.items.get("wedge",false),"leaving does not issue tools")
	lines.record(state,"D2-02","leave","",resident,"five_laundry_exit")
	chapter.public=state.public_view()
	var parting=chapter.public.dialogue_log.back()
	chapter.dialogue_audio.pending.append(parting); chapter.refresh_objective_hud(.05)
	check(not chapter.objective_hud.visible,"no flash of the next address while the counter line is queued")
	chapter.dialogue_audio.current=chapter.dialogue_audio.pending.pop_front()
	chapter.refresh_objective_hud(.1)
	check(not chapter.objective_hud.visible and parting.speaker=="洗衣房管理员","the attendant gets the last word")
	chapter.dialogue_audio.current={}; chapter.refresh_objective_hud(.1)
	check(chapter.objective_hud.visible and "监控" in chapter.field_heading.text and "加油站" in chapter.objective.text,"next objective returns as soon as the voice finishes or is skipped")
	check("监控" not in Brief.story(view("D2-03").five_day)[0],"a direct start does not assume the cameras were installed")
	chapter.dialogue_audio.current=parting
	chapter.public.five_day.done.register=true; chapter.refresh_objective_hud(.1)
	check(chapter.objective_hud.visible,"a teammate who has reached the next task gets their action immediately")
	Rules.enter(state,"D3-04")
	lines.record(state,"D3-03","window","",resident,"five_pizza_window")
	chapter.public=state.public_view()
	chapter.dialogue_audio.current=chapter.public.dialogue_log.back()
	chapter.refresh_objective_hud(.1)
	var address=chapter.dialogue_audio.current
	var take=preload("res://scripts/dialogue/after_hours.gd").get_cut(address.speaker,address.text)
	check(address.get("cinema","")=="east" and address.text.begins_with("紧急通告。所有人立即返回小区！") and take.get("file","")=="east_order.wav","store the precise public address without playing a second copy")
	check(chapter.objective_hud.visible and "东门" in chapter.objective.text,"the east gate objective appears when the broadcast ends")
	chapter.dialogue_audio.current={}

func check_inquiry():
	const Inquiry=preload("res://scripts/campaign/field_inquiry.gd")
	const Instrument=preload("res://scripts/campaign/field_instrument.gd")
	for id in Inquiry.CARDS:
		var card=Inquiry.CARDS[id]
		check(card.size()==4 and "？" not in card[2] and "?" not in card[2],"one observation, one source, one action: "+id)
		for i in range(1,4):
			var rows=Instrument.balance(card[i]).split("\n")
			var fits=rows.size()<=2 and not str(card[i]).is_empty()
			for row in rows: fits=fits and Instrument.FACE.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x<=253.
			check(fits,"each hint fits two lines of the real instrument: "+id+" #"+str(i))
	for example in [
		["D1-01",["wifi_check","data_pack","repair_sms","ask"],"slip","维修单"],
		["D2-01",["ask"],"label","面单"],
		["D3-02",["cargo","trolley","lane","label","wheelchair","door","extension","visit_note"],"visit_line","敲击"],
		["D4-01",["ask","callback"],"reject","隔门答复"],
		["D5-05",["wire","archive"],"radio","收音机"],
		["E-01",["radio","observe","open","steps"],"sign","分流器"]
	]:
		var data=view(example[0])
		for step in example[1]: data.five_day.done[step]=true
		var original=data.duplicate(true)
		var reader=Inquiry.new()
		var partner=Inquiry.new()
		partner.tick(data,example[2],0.,-1)
		for i in 35: reader.tick(data,example[2],.25,-1)
		check(reader.current(data) and reader.level==0 and example[3] not in reader.line(),"no solution marker on arrival: "+example[0])
		reader.tick(data,example[2],0.,-1)
		reader.tick(data,example[2],.25,-1)
		check(reader.level==1 and reader.line()!=partner.line(),"one local source hint: "+example[0])
		for i in 48: reader.tick(data,example[2],.25,-1)
		check(reader.level==2 and example[3] in reader.line() and data==original,"concrete help without progress: "+example[0])
		partner.advance(); partner.advance(); partner.advance()
		check(partner.level==2 and partner.line()==reader.line(),"manual help matches automatic: "+example[0])
	var guide=Inquiry.new()
	var shop=view("D1-05")
	shop.five_day.world={"actors":{"shop_customer":{"shop_line":3}}}
	shop.five_day.done={"map":true,"flashlight":true}
	for i in 34: guide.tick(shop,"bag",.25,15)
	guide.tick(shop,"bag",.25,11)
	check(guide.searching() and guide.age<1.,"walking towards the shop is not stalling")
	for i in 36: guide.tick(shop,"bag",.25,13 if i%2 else 11)
	check(guide.level==1 and not guide.searching(),"circling does not suppress the marker")
	shop.five_day.done.bag=true
	guide.tick(shop,"receipt",0.,-1)
	check(guide.level==0 and guide.key=="D1-05/receipt","new evidence starts a new question")
	for id in ["D3-04","D5-06"]:
		check(Inquiry.select_key(view(id).five_day,"").is_empty(),"no waiting during danger: "+id)
	var second=view("D1-03").five_day
	second.done.ask=true
	check(Inquiry.select_key(second,"refuse")=="D1-03/door","an ordinary return does not invent a chase")
	second.branches.aunt_exposed=true
	check(Inquiry.select_key(second,"refuse")=="D1-03/returned","the same voice means something different after a chase")
	var room=view("D4-04")
	room.five_day.done.sweep_lower=true
	guide.tick(room,"sweep_0",0.,-1)
	guide.advance(); guide.advance()
	room.five_day.done.patch_side=true
	guide.tick(room,"sweep_1",0.,-1)
	check(guide.level==2 and guide.current(room),"another task and a new nearest room do not undo requested help")
	room.five_day.done.sweep_1=true
	guide.tick(room,"sweep_2",0.,-1)
	check(guide.key.is_empty(),"no compulsory trail to a second bedroom")
	var visit=view("D3-02")
	visit.five_day.done.visit_note=true
	check("多敲" not in Rules.field_title(visit),"a chapter title must not solve the bedside telephone")
	for result in [Rules.Visit.HOME,Rules.Visit.ECHO]:
		visit.five_day.branches.visit_line=result
		check(("多敲" in Rules.field_title(visit))==(result==Rules.Visit.HOME),"the title follows the line actually connected: "+result)
	var desk=view("E-02")
	var platform=desk.five_day
	var transfer=Receipt.new()
	transfer.tick(desk,0.,true)
	platform.done.merge({"batch":true,"route":true})
	check(transfer.tick(desk,.1,true).is_empty(),"one drawing is not two errands")
	check(Inquiry.select_key(platform,"answer").is_empty(),"the ringing phone uses the live action instead of a riddle")
	for line in [{"returned":true},{"invited":true},{"dial_at":4.}]:
		platform.world.evacuation={"line":line}
		check(Inquiry.select_key(platform,"answer").is_empty(),"a real call defers to the receiver's next action")
	platform.done.merge({"answer":true,"terminal":true})
	check(transfer.tick(desk,.1,true).is_empty(),"the shared signal never stacks a task count over the nurse")
	platform.done.medical=true
	check(Inquiry.select_key(platform,"train").is_empty(),"train guidance starts at the door without waiting for a hint")
	var notice=Receipt.new()
	notice.tick(shop,0.,true)
	shop.evidence["five_night_post"]={"source":"取件联"}
	notice.tick(shop,.1,false)
	check(not notice.findings.fresh and notice.findings.pending,"dialogue takes precedence over the pencil mark")
	notice.tick(shop,.1,true)
	check(notice.findings.fresh and "取件联" in notice.findings.caption,"a new physical observation gets one mark")
	notice.tick(shop,.1,true)
	check(not notice.findings.fresh,"the same synchronized clue stays quiet")
	notice.reset(); notice.tick(shop,0.,true)
	check(notice.findings.caption.is_empty(),"an old notebook never chimes on load")

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-output="): output=arg.trim_prefix("--qa-output=")
	DirAccess.make_dir_recursive_absolute(output)
	check(Rules.catalog().size()==28,"all current authored events present")
	check_briefs()
	check_inquiry()
	check_picture()
	for id in Rules.catalog():
		var data=view(id); var before=data.duplicate(true)
		var brief=Brief.story(data.five_day)
		check(not brief[0].is_empty() and not brief[1].is_empty(),"stage and reason at entry: "+id)
		var p=Experience.progress(data); var mood=Experience.pacing(data)
		check(p.total>0 and p.done==0 and p.ratio==0,"new event has unfinished milestones: "+id)
		check(mood.tension>=0 and mood.tension<=1 and mood.db<=-26,"bounded atmosphere: "+id)
		check(FX.profile(true,data,{}).tension==mood.tension and Sound.chapter_music(data).track==mood.track,"audio and visual pacing agree: "+id)
		check(data==before,"presentation cannot change story truth: "+id)
		for task in Rules.current(data).tasks:
			if task.has("group") and not data.five_day.branches.has(task.group): data.five_day.branches[task.group]=task.id
		for task in Rules.current(data).tasks:
			if Rules.applicable(data,task): data.five_day.done[task.id]=true
		p=Experience.progress(data)
		check(p.done==p.total and p.ratio==1,"completed event fills current-route progress: "+id)
	# Every exclusive choice counts once; no unreachable alternatives remain.
	for id in Rules.catalog():
		for choice in Rules.catalog()[id].tasks:
			if not choice.has("group"): continue
			var data=view(id); data.five_day.branches[choice.group]=choice.id
			for task in Rules.current(data).tasks:
				if Rules.applicable(data,task): data.five_day.done[task.id]=true
			var p=Experience.progress(data)
			check(p.done==p.total and p.ratio==1,"branch has no impossible progress: "+id+"/"+choice.id)
	for spec in [["D1-01","admit"],["D1-03","refuse"],["D2-01","reject"],["D3-01","donate"],["D3-01","decline"],["D4-01","reject"]]:
		var visitor=view(spec[0])
		if spec[0]=="D1-01":
			check(Sound.chapter_music(visitor).track=="shadows","no caller before the repair request")
			visitor.five_day.done.repair_sms=true
		check(Sound.chapter_music(visitor).track=="at_the_door","shared caller motif: "+spec[0])
		visitor.five_day.done[spec[1]]=true
		check(Sound.chapter_music(visitor).track!="at_the_door","decision ends the wait: "+spec[0]+"/"+spec[1])
	for event in ["D1-05","D2-04","D5-03"]:
		check(Sound.chapter_music(view(event)).track=="dead_circuit","power route: "+event)
	var calm=view("D1-02"); var hidden=calm.duplicate(true)
	hidden.five_day.world={"actors":{"aunt":{"chasing":true,"impostor":true,"position":[0,0,0]}}}
	check(Experience.pacing(calm)==Experience.pacing(hidden),"hidden actor data cannot change music or screen FX")
	for spec in [["D1-02","enter","escape"],["D1-03","open","isolate"],["D2-01","open","escape"],["D2-04","light","escape"],["D4-01","open","escape"],["D5-05","descend","back"]]:
		var data=view(spec[0]); data.five_day.done[spec[1]]=true
		check(Experience.pacing(data).cue=="story_danger","committed danger escalates: "+spec[0])
		data.five_day.done[spec[2]]=true
		check(Experience.pacing(data).tension<.2 and Sound.chapter_music(data).track=="exploration","escape creates relief: "+spec[0])
		data.five_day.failed=true
		check(Experience.pacing(data).track!="tense","failed state ends danger music: "+spec[0])
	check(Experience.pacing(view("D3-03")).tension<Experience.pacing(view("D3-04")).tension,"meal gives contrast to retreat")
	check(Experience.pacing(view("D5-07")).tension<.2,"bedside care gives a quiet valley")
	var data=view("D1-01"); var receipt=Receipt.new()
	check(receipt.tick(data,.1,true)=="","initial load is silent")
	data.five_day.done.wifi_check=true
	check(receipt.tick(data,.1,true)=="✓ 找到了断点","first physical milestone gets immediate receipt")
	for i in 60: receipt.tick(data,.1,true)
	check(receipt.tick(data,.1,true)=="","duplicate snapshots cannot renew receipts")
	data.five_day.done.data_pack=true; receipt.tick(data,.1,false)
	check(receipt.tick(data,6,true)=="","hidden UI receipts expire rather than replay later")
	data.five_day.done.repair_sms=true; data.five_day.done.ask=true
	check(receipt.tick(data,.1,true).contains("2 项"),"same-frame completions coalesce")
	check(receipt.single.is_empty(),"combined activity is never a single hold receipt")
	data.five_day.done.erase("ask")
	check(receipt.tick(data,.1,true)=="","rollback clears stale completion")
	data.five_day.history.append("D1-01"); data.five_day.event="D1-02"; data.five_day.done={}
	check(receipt.tick(data,.1,true).is_empty() and "张阿姨" in Brief.story(data.five_day)[1],"the new request replaces the old event title after a cut")
	data=view("D3-02"); receipt.reset(); receipt.tick(data,0,true)
	data.five_day.history.append("D3-02"); data.five_day.event="D3-03"; data.five_day.done={}
	data.five_day.items.medical_kit=true; data.five_day.items.nurse_channel=true
	var carry=receipt.tick(data,.1,true)
	check("医疗包" in carry and "护士站" in carry and "门的两边" not in carry,"physical handover survives the cut without a chapter title")
	receipt.reset()
	check(receipt.tick(data,.1,true)=="","resume rebaselines without rewards")
	data.seed+=1; data.five_day.done.sms=true
	check(receipt.tick(data,.1,true)=="","new session cannot inherit completion receipt")
	data.five_day.elapsed=10; data.five_day.done.parcel=true; receipt.tick(data,.1,true)
	data.five_day.elapsed=0
	check(receipt.tick(data,.1,true)=="","restored story time clears stale receipt")
	data=view("D1-01"); receipt.reset(); receipt.tick(data,0,true)
	# Finish through the production rule owner and real personal wallet transaction.
	# The explicit local receipt context is a fixture, not a boot/RPC acceptance.
	var model=State.new(); model.begin(261025)
	for task in ["wifi_check","data_pack","repair_sms","ask","slip","callback","admit","pliers"]: model.data.five_day.done[task]=true
	var operator_token="qa-story-experience-operator".sha256_text()
	var observer_token="qa-story-experience-observer".sha256_text()
	var operator_before=Accounts.ensure(model.data,operator_token).duplicate(true)
	var observer_before=Accounts.ensure(model.data,observer_token).duplicate(true)
	model.local_wallet_token=observer_token
	var public_before=model.public_view()
	var wallet_context={"generation":1,"identity":operator_token,"baseline_id":int(operator_before.serial),"latest_id":int(operator_before.serial),"wallet":operator_before}
	receipt.tick(public_before,0,true,wallet_context)
	model.begin_wallet(operator_token)
	var result=Rules.act(model,"D1-01","network",{"id":2,"station":"phone"})
	model.end_wallet()
	var operator_after=Accounts.ensure(model.data,operator_token).duplicate(true)
	wallet_context.latest_id=int(operator_after.serial); wallet_context.wallet=operator_after
	var public_after=model.public_view()
	check(result.ok and receipt.tick(public_after,.1,true,wallet_context).contains("个人入账 +¥20.00"),"actual network task acknowledges exactly the personally granted money")
	check(int(operator_after.cents)==int(operator_before.cents)+2000 and int(operator_after.serial)==int(operator_before.serial)+1 and operator_after.ledger.size()==operator_before.ledger.size()+1 and int(operator_after.ledger[0].delta)==2000,"network completion credits exactly one real personal ledger entry")
	check(Accounts.ensure(model.data,observer_token)==observer_before and public_after.funds==public_before.funds,"uninvolved wallet and its public funds stay unchanged by the operator reward")
	check(receipt.tick(public_after,6,true,wallet_context)=="","personal money receipt cannot repeat from the same account snapshot")
	model.begin_wallet(operator_token)
	var repeated=Rules.act(model,"D1-01","network",{"id":2,"station":"phone"})
	model.end_wallet()
	check(not repeated.ok and Accounts.ensure(model.data,operator_token)==operator_after and Accounts.ensure(model.data,observer_token)==observer_before,"duplicate network request cannot credit either account again")
	data=view("D1-05"); receipt.reset(); receipt.tick(data,0,true)
	data.five_day.done.paper_map=true; data.five_day.items.paper_map=true
	check(receipt.tick(data,.1,true).contains("\n纸质地图"),"new usable tool has a tangible unlock receipt")
	data=view("D1-05"); receipt.reset(); receipt.tick(data,0,true)
	data.five_day.done.flashlight=true
	check(not receipt.tick(data,.1,true).contains("+1"),"already-owned tool does not invent a second reward")
	data=view("D1-05"); receipt.reset(); receipt.tick(data,0,true)
	data.five_day.done.flashlight=true; data.supplies.flashlight=int(data.supplies.get("flashlight",0))+1
	var carried=data.supplies.duplicate()
	check(receipt.tick(data,.1,true).contains("手电筒 +1") and data.supplies==carried,"actual item gain is visible without granting extras")
	# Packing the individual portions is visible in the scene and inventory.
	# A duplicate reward strip here would cover the runners at the window.
	data=view("D3-03"); receipt.reset(); receipt.tick(data,0,true)
	data.five_day.done.pack=true; data.supplies.pizza=4
	check(receipt.tick(data,.1,true).is_empty() and data.supplies.pizza==4,"packing keeps all four portions without a second overlay")
	# Exercise production widgets without building or copying the full world.
	var runtime=Runtime.new(); root.add_child(runtime)
	var chapter=Chapter.new(); chapter.game=runtime; chapter.public=view("D1-01")
	chapter.five_day.preparation.surveillance.c=chapter
	var screen=Control.new(); screen.size=Vector2(1440,900); root.add_child(screen)
	screen.theme=load("res://assets/ui/registry/night_registry.tres")
	chapter.panel=PanelContainer.new(); chapter.panel.hide()
	# The lens dims the screen-level aim dot independently of the route.
	chapter.crosshair=chapter.label("",18); screen.add_child(chapter.crosshair)
	chapter.build_objective_hud(screen); chapter.refresh_objective_hud()
	await process_frame; await process_frame
	var why=chapter.field_reason
	check(chapter.field_heading.get_global_rect().end.y<=why.global_position.y and why.get_global_rect().end.y<=chapter.objective.global_position.y,"read stage, then reason, then action")
	check("网络" in chapter.field_heading.text and "网页" in why.text and "设置" in chapter.objective.text,"opening explains the symptom before pointing to settings")
	check(is_equal_approx(chapter.crosshair.modulate.a,1.) and is_equal_approx(chapter.instrument.modulate.a,1.),"idle sight keeps both the reticle and field instrument")
	check(not chapter.task_progress.visible and not chapter.task_progress_bar.visible,"unseen story steps have no completion meter")
	chapter.public.five_day.done.wifi_check=true; chapter.refresh_objective_hud(.1)
	check("流量" in why.text and "时长包" in chapter.objective.text,"network diagnosis explains the temporary data purchase")
	check(chapter.milestone_receipt.visible and not chapter.task_progress_bar.visible,"first confirmed action produces a receipt without spoiling later choices")
	var handoff=chapter.visible_completion_receipt()
	check(handoff.has("title"),"the live instrument has a named completion")
	check(chapter.matches_completion_card({"id":"wifi_check","event":"D1-01","source":"five_day","title":"查看网络"},handoff),"same physical action can retire its hold even with different verbs")
	check(not chapter.matches_completion_card({"id":"ask","event":"D1-01","source":"five_day","title":handoff.get("title","")},handoff),"same line from another task cannot retire its card")
	check(not chapter.matches_completion_card({"id":"wifi_check","event":"D1-02","source":"five_day","title":handoff.get("title","")},handoff),"no cross-chapter receipt")
	chapter.public=view("D1-05"); chapter.refresh_objective_hud(.1)
	chapter.public.five_day.done.flashlight=true; chapter.public.supplies.flashlight=int(chapter.public.supplies.get("flashlight",0))+1
	chapter.refresh_objective_hud(.1)
	check(chapter.milestone_receipt.item=="flashlight" and is_instance_valid(chapter.milestone_receipt.picture) and chapter.milestone_receipt.extra.text=="手电筒 +1","actual inventory gain lights the matching object in the field instrument")
	check(chapter.visible_completion_receipt().get("id","")=="flashlight","a supply count does not cover up the exact action")
	chapter.paused=true; chapter.refresh_objective_hud(.1)
	check(chapter.visible_completion_receipt().is_empty(),"hidden cash or supply result cannot replace a hold")
	chapter.paused=false
	chapter.public=view("D1-02"); chapter.refresh_objective_hud(.1)
	chapter.public.five_day.done.threshold=true; chapter.refresh_objective_hud(.1)
	check(chapter.milestone_receipt.bearing=="threshold" and chapter.milestone_receipt.positive and chapter.milestone_receipt.main.text=="倒水声响起，杯子却倒扣着","the threshold clue survives without an additional toast")
	check(chapter.milestone_receipt.finding.visible and "101" in chapter.milestone_receipt.finding.text and "留在门槛外" not in chapter.field_heading.text,"the observed cup gets a mark, not a verdict")
	chapter.public.five_day.done.enter=true; chapter.refresh_objective_hud(.1)
	check(chapter.visible_completion_receipt().is_empty() and not chapter.milestone_receipt.visible,"never congratulate the player for starting a pursuit")
	chapter.public=view("D4-02"); chapter.refresh_objective_hud(.1)
	chapter.public.five_day.done.food=true; chapter.refresh_objective_hud(.1)
	check(not chapter.milestone_receipt.visible,"finding food already at home is not a purchase")
	chapter.public.five_day.counter_sale={"serial":1,"task":"water","text":"饮水  ×2   −¥4.00"}
	chapter.public.five_day.done.water=true; chapter.refresh_objective_hud(.1)
	check(chapter.visible_completion_receipt().get("title","")=="饮水  ×2   −¥4.00","the vendor's live amount takes priority over the static result")
	var workflow=preload("res://scripts/campaign/five_day_workflow.gd")
	var frames=view("D3-05")
	var gauge=preload("res://scripts/campaign/frame_gauge.gd")
	chapter.public=frames
	chapter.refresh_objective_hud(.1)
	check(not chapter.task_progress_bar.visible and gauge.states(frames).is_empty(),"no fixation meter on the way to the garage")
	frames.five_day.done={"materials":true,"front_check":true,"back_fit":true,"shutter":true}
	frames.five_day.world={"reinforcement":{"doors":{"front":{"work":{"stage":1}},"shutter":{"locked":true}}}}
	chapter.refresh_objective_hud(.1)
	check(not chapter.task_progress.visible and chapter.task_progress_bar.visible and chapter.task_progress_bar.value==25,"four silhouettes replace the status sentence; count only tested doors")
	check(chapter.instrument.frames==PackedByteArray([gauge.FIRST,gauge.FITTED,gauge.SEATED,gauge.FIND]),"show a half-fitted front, an unlatched back, a seated shutter and an unseen inner frame")
	frames.five_day.world.reinforcement.doors.shutter.locked=false
	frames.five_day.done.inner_check=true
	chapter.refresh_objective_hud(.1)
	check(chapter.instrument.frames[2]==gauge.RELEASED and chapter.instrument.frames[3]==gauge.READY and chapter.task_progress_bar.value==25,"opening a secured leaf releases the pin, not the plate")
	frames.five_day.done={"front":true,"back":true,"shutter":true}
	check(workflow.work_progress(frames).bars==[[3,4]],"count seated frames rather than future jobs")
	frames.five_day.done.inner=true
	check(workflow.work_progress(frames).is_empty(),"no reinforcement meter after last frame")
	chapter.refresh_objective_hud(.1)
	check(not chapter.task_progress_bar.visible and chapter.instrument.frames.is_empty(),"clear instrument on fourth installation")
	chapter.public=view("D4-04")
	var f=chapter.public.five_day
	for id in ["fixed","clear","bot","handoff","outside","distance","signal","close"]: f.done[id]=true
	chapter.refresh_objective_hud(.1)
	check(chapter.task_progress_bar.visible and not chapter.task_progress.visible and chapter.task_progress_bar.value==0,"completed lure gives no advance credit for repair or search")
	for id in ["repair_shutter","repair_inner","sweep_lower"]: f.done[id]=true
	chapter.refresh_objective_hud(.1)
	check(chapter.task_progress.text.contains("1 / 2") and chapter.task_progress_bar.value==75,"two doors and the downstairs trail still need one bedroom")
	check(chapter.instrument.jobs==[["repair","修门",2,2],["search","搜查",1,2]],"a fixed lock is not evidence of a finished search")
	f.done.sweep_0=true; chapter.refresh_objective_hud(.1)
	check(chapter.milestone_receipt.visible and chapter.milestone_receipt.text.contains("手印在玻璃里面"),"the result of a search replaces its instruction")
	chapter.paused=true; chapter.refresh_objective_hud(20)
	check(not chapter.milestone_receipt.visible and chapter.objective.text.contains("暂停"),"pause hides receipt and keeps pause notice")
	chapter.paused=false; chapter.panel.show(); chapter.refresh_objective_hud(.1)
	check(not chapter.objective_hud.visible,"modal hides task overlay")
	chapter.panel.hide(); chapter.refresh_objective_hud(.1)
	for control in chapter.objective_hud.find_children("*","Control",true,false): check(control.mouse_filter==Control.MOUSE_FILTER_IGNORE,"overlay never captures input: "+str(control.name))
	await process_frame; await process_frame
	check(chapter.objective_hud.size.x<=360 and chapter.objective_hud.size.y<300,"task and receipt fit compact HUD bounds")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("task-card-"+RenderingServer.get_current_rendering_method()+".png"))
	leaving_laundry(chapter,operator_token)
	chapter.public.stage="intake"; chapter.refresh_objective_hud(.1)
	check(not chapter.task_progress.visible and not chapter.milestone_receipt.visible,"SAFE-07 has no stale home progress")
	check("床号" in why.text,"SAFE-07 replaces the previous reason while waiting for a bed")
	chapter.panel.free(); chapter.free(); screen.queue_free(); runtime.queue_free()
	await process_frame
	var report={"checks":checks.size(),"failures":failures,"details":checks,"scope":"28 event projections, all choice branches, snapshot/rollback handling, production task-card widgets. Personal reward uses real State.begin_wallet/end_wallet, original Rules.act and Accounts ledger with explicit local receipt context. Chapter widgets have no live social session. Isolated fixture, not actual boot, ENet, save/Continue, full playthrough, layout with a live wallet, or listening acceptance."}
	var suffix="headless" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method()
	FileAccess.open(output.path_join("report-"+suffix+".json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("STORY_EXPERIENCE_RESULT ",checks.size()," checks; ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

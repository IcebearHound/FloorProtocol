extends RefCounted
## Serializable campaign truth. This object stays on the host; public_view only
## includes facts already observed. Every resource mutation is checked here.
const SCHEMA=1
const FiveDay=preload("res://scripts/campaign/five_day_rules.gd")
const Progression=preload("res://scripts/campaign/progression.gd")
const Jobs=preload("res://scripts/campaign/neighborhood_jobs.gd")
const Civic=preload("res://scripts/campaign/civic_jobs.gd")
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
const Companions=preload("res://scripts/campaign/companion_rules.gd")
const Household=preload("res://scripts/campaign/household_tasks.gd")
const Voice=preload("res://scripts/campaign/narrative_voice.gd")
const Replacement=preload("res://scripts/campaign/replacement.gd")
const SAVE="user://campaign-five-day-v2.json"
const RESIDENTS=[
	["张阿姨 · 101","上午买菜，右手提篮；替 103 代收包裹。","菜篮借给了 103；今天空手回家很正常。"],
	["林护士 · 102","19 点出门上夜班，回家先换鞋；由陈医生接班。","临时调为白班；值班表上有陈医生签名。"],
	["周师傅 · 103","敲两下再报来意；最近修的是住户楼电梯灯。","工具借给便利店；空手并不能说明身份。"],
	["许店长 · 便利店","每天 16 点收配送单；记得住户买什么。","原品牌饮水停供，今天只有另一种包装。"],
	["小陈 · 202","18 点带女儿回家，钥匙上挂红绳。","女儿暂住外婆家，单独回来有家人留言。"],
	["老何 · 203","清晨收音机报时；替林护士照看盆栽。","收音机没电了；电池购买记录在店里。"]]
const STAGES=["home","intake","safe_night","morning","facility","complete"]
const NEIGHBOR_REQUESTS=[
	["给 101 留一份饮水","她要把水送给楼上腿脚不便的住户。","water","parts"],
	["把一份急救用品放在 102 门前","值班点用品短缺，林护士愿意换一组电池。","aid","battery"],
	["借给 103 一份维修材料","周师傅会修好电梯灯，并留下加固件。","parts","parts"],
	["帮便利店运送一份水","许店长让你留下配送签收联，作为独立时间记录。","water","food"],
	["给 202 留一份食物","小陈会帮你照看楼道，并留下一次往返记录。","food","battery"],
	["替 203 换一组电池","老何的收音机恢复后会记下救援联络频道。","battery","water"]]
var data={}
var error=""
signal task_completed(result: String,actor: int)
signal deposit_changed
var deposit={}
var night_sheet=""
const Review=preload("res://scripts/campaign/review_book.gd")
static func initial_slot(development: bool=false) -> String:
	if development: return "user://campaign-five-day-v2-dev.json"
	if OS.has_feature("five-day-original-v6-preview"): return "user://campaign-five-day-v2-v6-preview.json"
	if "--five-day-v8" in OS.get_cmdline_user_args(): return "user://campaign-five-day-v8.json"
	if "--five-day-dev" in OS.get_cmdline_user_args(): return "user://campaign-five-day-v2-dev.json"
	return SAVE

var save_path=SAVE:
	set(slot):
		if save_path!=slot:
			finish_hand()
			save_path=slot
var projection_cache={}
# Lights on the current tuner are session state, not evidence or a saved vote.
var tv_lamps=[]
# A live watch belongs to these current connections, never to a checkpoint.
var watch_link={}

func begin(seed_value: int):
	finish_hand()
	tv_lamps=[]
	watch_link={}
	deposit={}
	var rng=RandomNumberGenerator.new(); rng.seed=seed_value
	var candidates=[0,1,2,3,4,5]; var replaced=[]
	for i in range(3): replaced.append(candidates.pop_at(rng.randi_range(0,candidates.size()-1)))
	data={"schema":SCHEMA,"seed":seed_value,"stage":"home","day":1,"clock":0.0,"total_time":0.0,"supplies":{"food":5,"water":6,"parts":4,"battery":3,"aid":2,"camera":0},"funds":18,"evidence":{},"flags":{"radio_location":"living"},"choices":[],"neighbors":[],"replaced":replaced,"visitor":0,"code":rng.randi_range(210,890),"frequency":rng.randi_range(1,8),"door":100.0,"reinforcement":0,"power":180.0,"cameras":{},"health":100,"saved_neighbors":[],"custody":{},"route":"","checkpoint":{},"outcome":"","rescues":0}
	data["evidence_album"]=str(seed_value)+"-"+str(Time.get_ticks_usec())
	data.spiderbot=preload("res://scripts/campaign/spiderbot_rules.gd").initial()
	data.visitor=2
	data["home_tasks"]={"intro_required":true,"power_route":"balanced"}; data["cargo"]={}
	FiveDay.begin(self)

var local_wallet_token=""
# Live connection IDs are projected for labels, never saved as pet owners.
var connected_members={}
var wallet_actor=""
var wallet_baseline=0
var wallet_legacy=0
var wallet_receipt: Variant
const Accounts=preload("res://scripts/campaign/phone_accounts.gd")
func begin_wallet(token: String):
	if token.is_empty() or not wallet_actor.is_empty(): return
	wallet_actor=token; wallet_legacy=int(data.get("funds",0))
	var ledger=data.get("wallet_log",[])
	wallet_receipt=null if ledger.is_empty() else ledger.back()
	Accounts.refund_field_purchases(data,token)
	data.funds=int(Accounts.ensure(data,token).cents/100); wallet_baseline=int(data.funds)
	# A full wallet must not hold the story hostage. Only its owner may
	# receive a deferred award, even if the task has since been replayed.
	for key in data.get("story_rewards",{}):
		if data.story_rewards[key]==token: _post_story_reward(key)

func issue_story_reward(key: String) -> bool:
	if wallet_actor.is_empty() or data.get("story_rewards",{}).has(key) or FiveDay.reward_terms(key).is_empty(): return false
	if not data.has("story_rewards"): data.story_rewards={}
	data.story_rewards[key]=wallet_actor
	return _post_story_reward(key)

func _post_story_reward(key: String) -> bool:
	var terms=FiveDay.reward_terms(key)
	var title=("" if key=="D1-01/network" else "社区悬赏 · ")+terms[0]
	var yuan=int(terms[1])
	if not Accounts.credit(data,wallet_actor,yuan*100,title): return false
	data.story_rewards[key]="paid"
	# Already posted in cents. Advance both sides of the whole-yuan adapter
	# so a later spend in this same interaction only charges the difference.
	data.funds+=yuan; wallet_baseline+=yuan
	Accounts.record_yuan(data,yuan,title)
	wallet_receipt=data.wallet_log.back()
	return true

func settle_wallet(field_purchase:=false):
	if wallet_actor.is_empty(): return
	var delta=(int(data.funds)-wallet_baseline)*100
	if delta==0: return
	var ledger=data.get("wallet_log",[])
	# At capacity every new transaction replaces a row without growing
	# the ledger. Two receipts can also have exactly the same contents.
	var latest=null if ledger.is_empty() else ledger.back()
	var title=str(latest.title) if latest!=null and not is_same(latest,wallet_receipt) else "社区交易"
	Accounts.credit(data,wallet_actor,delta,title,field_purchase)
	wallet_baseline=int(data.funds); wallet_receipt=latest
func end_wallet():
	if wallet_actor.is_empty(): return
	settle_wallet(); wallet_actor=""; data.funds=wallet_legacy; wallet_receipt=null

func _freeze_projection(value):
	if value is Dictionary:
		for child in value.values(): _freeze_projection(child)
		value.make_read_only()
	elif value is Array:
		for child in value: _freeze_projection(child)
		value.make_read_only()

func _cached_projection(source,previous: Dictionary) -> Dictionary:
	if not previous.is_empty() and previous.value==source: return previous
	# Never freeze or retain a mutable authoritative container. Only this owned
	# copy is shared between public snapshots; consumers can duplicate to edit.
	var value=source.duplicate(true)
	_freeze_projection(value)
	return {"value":value}

func _history_projection(source: Array) -> Array:
	var previous=projection_cache.get("history",{})
	if not previous.is_empty() and previous.value==source: return previous.value
	var value: Array=[]; var tail=false
	if not previous.is_empty() and not source.is_empty():
		var prefix=source.slice(0,source.size()-1)
		if source.size()==previous.value.size()+1 and prefix==previous.value:
			value=previous.value.duplicate(); tail=true
		elif source.size()==previous.value.size() and prefix==previous.value.slice(0,previous.value.size()-1):
			value=previous.value.slice(0,previous.value.size()-1); tail=true
		elif source.size()==previous.value.size() and prefix==previous.value.slice(1):
			value=previous.value.slice(1); tail=true
	if tail:
		value.append(_cached_projection(source.back(),{}).value)
		value.make_read_only()
	else: value=_cached_projection(source,{}).value
	projection_cache.history={"value":value}
	return value

func _actor_projection(source: Dictionary) -> Dictionary:
	# Remove host chase identities before either caching or bulk-copying.
	var copied=false
	for key in source:
		if not source[key].has("human_token"): continue
		if not copied: source=source.duplicate(); copied=true
		source[key]=source[key].duplicate()
		source[key].erase("human_token")
	var previous=projection_cache.get("actor_tree",{})
	if not previous.is_empty() and previous.value==source: return previous.value
	var moving=0
	for row in source.values():
		if row.get("moving",false) or row.get("chasing",false): moving+=1
		if moving>3: break
	if moving>3:
		# A busy chase favors native bulk copying over freezing many changed rows.
		projection_cache.erase("actors"); projection_cache.erase("actor_tree")
		return source.duplicate(true)
	var entries={}; var values={}; var old_entries=projection_cache.get("actors",{})
	for key in source:
		entries[key]=_cached_projection(source[key],old_entries.get(key,{}))
		values[key]=entries[key].value
	values.make_read_only()
	projection_cache.actors=entries; projection_cache.actor_tree={"value":values}
	return values

func public_view() -> Dictionary:
	settle_wallet()
	var bands={}
	if data.get("stage","home")!="home":
		var legacy=not data.has("band_book")
		bands=Replacement.project(data,connected_members)
		if legacy and data.has("band_book"): _restore_prints()
	# Select before copying: private histories/checkpoints can grow throughout
	# the campaign and used to be deep-copied then discarded every fixed tick.
	var view=data.duplicate(false)
	if not local_wallet_token.is_empty(): view.erase("wallet_log")
	view.erase("band_book")
	view.erase("advert_seen")
	view.erase("field_payees")
	if view.has("story_rewards"):
		view.story_rewards={}
		for key in data.story_rewards:
			view.story_rewards[key]="paid" if data.story_rewards[key]=="paid" else "pending"
	if view.has("safe07"):
		view.safe07=view.safe07.duplicate(false)
		view.safe07.erase("profiles")
	if data.has("band_book"):
		view.replacement=Replacement.public_card(data)
		view.wristbands=bands
	for key in ["personal_wallets","gifts","gift_serial","phone_profiles","replaced","checkpoint","members","nutrition_profiles","vitals_profiles","facility_snapshot","facility_players","facility_peers","facility_runtime","convoy_seats"]: view.erase(key)
	# Large, mostly stable branches use independent read-only copies. Everything
	# else keeps the existing mutable deep-copy contract and refreshes every call.
	var history=data.get("dialogue_log")
	if history is Array: view.erase("dialogue_log")
	var actors=data.get("five_day",{}).get("world",{}).get("actors")
	if actors is Dictionary:
		view.five_day=view.five_day.duplicate(false)
		view.five_day.world=view.five_day.world.duplicate(false)
		view.five_day.world.erase("actors")
	view=view.duplicate(true)
	if history is Array: view.dialogue_log=_history_projection(history)
	else: projection_cache.erase("history")
	if actors is Dictionary: view.five_day.world.actors=_actor_projection(actors)
	else: projection_cache.erase("actors"); projection_cache.erase("actor_tree")
	if not local_wallet_token.is_empty():
		view.funds=Accounts.ensure(data,local_wallet_token).cents/100.0
		view.wallet_log=[]
	# A completion can expose the observed aggregation, never raw train identities.
	if view.has("facility_closeout"):
		var receipt=preload("res://scripts/campaign/facility_closeout.gd").sanitize(view.facility_closeout) if view.stage=="complete" else {}
		if receipt.is_empty(): view.erase("facility_closeout")
		else: view.facility_closeout=receipt
	if view.has("cargo"): view.cargo.erase("token")
	view.get("physical_items",{}).erase("repair_issues")
	view.get("five_day",{}).get("world",{}).get("cargo",{}).erase("token")
	var pizza=view.get("five_day",{}).get("world",{}).get("pizza",{})
	pizza.erase("guests"); pizza.erase("packer_token")
	preload("res://scripts/campaign/rain_rules.gd").project(view.get("five_day",{}).get("world",{}).get("rain",{}),connected_members)
	view.get("five_day",{}).get("world",{}).get("lure",{}).erase("pilot_token")
	var alley=view.get("five_day",{}).get("world",{}).get("alley",{})
	if alley.has("switch_owner"):
		var operator=connected_members.find_key(alley.switch_owner)
		alley.switched_by=int(operator) if operator!=null else 0
		alley.erase("switch_owner")
	var drill=view.get("five_day",{}).get("world",{}).get("preparation",{})
	drill.erase("siren_pilot"); drill.erase("fetch_pilot")
	for hunt in view.get("five_day",{}).get("world",{}).get("door_hunts",{}).values():
		hunt.erase("token")
		for track in hunt.get("tracks",{}).values(): track.erase("token")
	var repair_tool=view.get("five_day",{}).get("world",{}).get("repair_tool",{})
	repair_tool.erase("token"); repair_tool.erase("operator_token")
	for pet in view.get("companions",{}).values():
		pet.erase("leader")
		if pet.has("owner"):
			var peer=connected_members.find_key(pet.owner)
			pet.owner_peer=peer if peer!=null else 0
			pet.erase("owner")
	if view.has("spiderbot"): view.spiderbot.erase("token")
	if not watch_link.is_empty() and view.get("five_day",{}).get("event","")==watch_link.event:
		view.five_day.world.watch_link=watch_link.duplicate(true)
	if not tv_lamps.is_empty() and view.get("five_day",{}).get("event","")=="D5-01":
		var live_set=view.five_day.world.get("broadcast",{})
		if not live_set.get("finished",true): live_set.lamps=tv_lamps.duplicate()
	if view.get("five_day",{}).has("delivery"):
		# The deep copy above already detached this ledger from the host.
		preload("res://scripts/campaign/five_day_delivery.gd").redact_ledger(view.five_day.delivery)
	return view

func begin_five_day(seed_value: int):
	begin(seed_value)

const SAFE07_MORNING_RECORDS={"list":"morning_list","withdraw":"morning_list","log":"morning_log"}
const SAFE07_TRANSCRIBED="这条记录已抄下，可在证据页复查。"
const SAFE07_EXAM="陈医生签字：今晚留观，寝室门禁独立。明早 08:00–09:00 隔离区复诊，林护士接班。"

func receipt_text() -> String:
	return "B-07 凭副联取物。每人一条腕带，号码各不相同。南侧留有维护出口。"

func dinner_text() -> String:
	return "晚餐共 12 人，一人一票。%s 的票夹在碗沿，明早凭票取餐。"%Replacement.label(data)

func breakfast_note(left: bool) -> String:
	return "08:22，配餐台收回第 13 份，退票夹入登记副联。" if not left else "08:22，给第 13 份的碗底画了个圈，碗留在台上。"

func breakfast_list(left: bool) -> String:
	return "晚餐 12 人，早餐 13 份。末两行都是 %s。%s"%[Replacement.label(data),breakfast_note(left)]

func playback(left: bool) -> String:
	var detail="端着碗，碗底已经有圈" if left else "持票取餐，票上已有退印"
	return "原片 08:20，和 %s 长得一样的人%s。寝室还响着敲门声。比 08:22 的%s早了两分钟。"%[Replacement.label(data),detail,"画圈" if left else "退票"]

# The early single-number counter printed its observer as “我” for everyone.
# Reprint only those captions, keeping the recorded decision, time and voice.
func _restore_prints():
	var left=has_fact("morning_bowl")
	var signer=Replacement.label(data)
	for key in ["receipt","meal","morning_echo","morning_list","morning_bowl","morning_stub","morning_return"]:
		var row=data.evidence.get(key,{})
		if not row is Dictionary or not row.get("text") is String: continue
		var caption=row.text
		match key:
			"receipt":
				if caption.begins_with("登记号 S-"): row.text=receipt_text()
			"meal":
				if caption.begins_with("票角夹在碗沿上") or caption.begins_with("本批 12 人"): row.text=dinner_text()
			"morning_echo":
				row.text=caption.replace("我的腕带号 S-"+str(data.code),signer)
			"morning_list":
				if "我的登记号 S-" in caption: row.text=breakfast_list(left)
			"morning_bowl","morning_stub":
				if "我在碗底" in caption or "我请她" in caption: row.text=signer+"　"+breakfast_note(left)
			"morning_return":
				if "我还在寝室" in caption or "我的餐票" in caption: row.text=playback(left)

func has_fact(key: String) -> bool:
	return data.evidence.has(key)

func fact(key: String,source: String,body: String):
	if has_fact(key): return
	data.evidence[key]={"day":data.day,"time":snappedf(data.clock,1),"source":source,"text":body,"person":int(data.visitor) if key.begins_with("d%s_"%data.day) else int(key.get_slice("_",1)) if key.begins_with("resident_") or key.begins_with("personal_") or key.begins_with("help_") else -1}

func flag(key: String) -> bool:
	return bool(data.flags.get(key,false))

func spend(key: String,count: int=1) -> bool:
	return spend_from(key,count,wallet_actor)

# A timed hand-off can finish outside the original actor's wallet context.
# Debit the personal stack and its aggregate before either can be saved.
func spend_from(key: String,count: int,owner_token: String) -> bool:
	if int(data.supplies.get(key,0))<count: return false
	if data.has("physical_items") and not owner_token.is_empty():
		var owned=preload("res://scripts/campaign/physical_items.gd").bag(data,owner_token)
		if int(owned.get(key,0))<count: return false
		owned[key]-=count
	data.supplies[key]-=count
	return true

func record_dialogue(speaker: String,body: String,actor: int=1,station: String="",voice_source: String="",source_key: String=""):
	_record_history("dialogue",speaker,body,actor,station,voice_source,source_key)

func record_activity(title: String,body: String,actor: int=1,station: String=""):
	_record_history("activity",title,body,actor,station)

func _record_history(kind: String,speaker: String,body: String,actor: int,station: String,voice_source: String="",source_key: String=""):
	if not data.has("dialogue_log"): data.dialogue_log=[]
	data["dialogue_serial"]=int(data.get("dialogue_serial",0))+1
	data.dialogue_log.append({"id":data.dialogue_serial,"day":data.day,"time":snappedf(data.clock,.1),"speaker":speaker,"text":body,"actor":actor,"station":station,"kind":kind})
	if not voice_source.is_empty(): data.dialogue_log.back()["voice_source"]=voice_source
	if not source_key.is_empty(): data.dialogue_log.back()["source_key"]=source_key
	if data.dialogue_log.size()>200: data.dialogue_log.pop_front()

func act(action: String,value: String="",who: Dictionary={}) -> String:
	# Once wristbands exist, only the host's physical service jobs can
	# stamp them. The old single-step counter must not set a party flag.
	if action=="intake" and data.has("safe07"): return "请本人到窗口办理。"
	if action=="morning" and value=="alarm" and data.has("safe07_dispatch"): return ""
	var before_funds=int(data.funds)
	var job=Jobs.state(data,value) if action=="job_visit" else Civic.state(data,value) if action=="civic_visit" else {}
	var was_paid=job.get("paid",false)
	var response=_act(action,value,who)
	if int(data.funds)!=before_funds:
		var title="邻里委托奖励"
		if action=="buy": title="采购 · "+preload("res://scripts/campaign/item_catalog.gd").title(value)
		elif action=="job_visit" and Jobs.JOBS.has(value): title=Jobs.JOBS[value].title
		elif action=="pet": title="宠物接回 · "+Companions.NAMES.get(value.get_slice(":",1),"寄养点")
		elif action=="civic_buy": title="现场采购 · "+preload("res://scripts/campaign/item_catalog.gd").title(value)
		elif action=="civic_visit" and Civic.JOBS.has(value): title=Civic.JOBS[value].title
		Accounts.record_yuan(data,int(data.funds)-before_funds,title,true)
		if int(data.funds)<before_funds and action in ["buy","civic_buy","pet"]: settle_wallet(true)
	if not was_paid and job.get("paid",false):
		if action=="civic_visit": remember_payee(value)
		var spec=Jobs.JOBS[value] if action=="job_visit" else Civic.JOBS[value]
		task_completed.emit(spec.title,int(who.get("id",0)))
	if action in ["talk","help","intake","morning","job_visit","civic_visit","civic_info"] or action=="pet" and (value=="intro" or value.begins_with("buy:")):
		var speaker="社区交谈"
		var body=response
		if action in ["talk","help"] and value.is_valid_int() and int(value)>=0 and int(value)<RESIDENTS.size(): speaker=RESIDENTS[int(value)][0]
		if action=="job_visit" and Jobs.JOBS.has(value):
			var person=int(Jobs.JOBS[value].person); speaker="驿站小方" if person<0 else RESIDENTS[person][0]
			if Jobs.JOBS[value].has("speaker"): speaker=Jobs.JOBS[value].speaker
		if action=="pet": speaker="寄养员 · 阿岚"
		if action=="civic_visit" and Civic.JOBS.has(value):
			# The keeper is not one of the scripted visitors. Anchor both
			# spoken receipts to his station, including on other clients.
			speaker=Civic.JOBS[value].speaker
			var contact=Civic.JOBS[value].giver
			if not body.is_empty() and who.get("station","")==contact: record_dialogue(speaker,body,int(who.get("id",1)),contact)
			elif not body.is_empty(): record_dialogue(speaker,body,int(who.get("id",1)))
			return body
		if action=="civic_info":
			var station=str(who.get("station",""))
			speaker=Civic.Ticket.STAFF.get(station,["药师陈姐"])[0]
			record_dialogue(speaker,body,int(who.get("id",1)),station)
			return body
		if action=="intake": speaker={"register":"接待员","medical":"陈医生","meal":"配餐员"}.get(value,"接待员")
		if action=="morning": speaker="入口值守台" if value=="alarm" else "调查记录"
		# A written record is not a new person speaking. Keep its history,
		# without queuing a large passive dialogue over the evidence receipt.
		if action=="morning" and SAFE07_MORNING_RECORDS.has(value) and body==SAFE07_TRANSCRIBED:
			record_activity(speaker,body,int(who.get("id",1)))
		else: record_dialogue(speaker,body,int(who.get("id",1)))
		return body
	return response

# The original short campaign buys extra breach time. In the five-day
# campaign the four physical fittings own all reinforcement work on D3.
static func can_reinforce_frame(view: Dictionary,house: String) -> bool:
	if view.get("stage","")!="home" or FiveDay.active(view) or int(view.get("supplies",{}).get("parts",0))<=0: return false
	var building=view if house=="HouseA" else view.get("house_flags",{}).get(house,{})
	return int(building.get("reinforcement",0))<3

func _act(action: String,value: String="",who: Dictionary={}) -> String:
	if action=="reinforce" and FiveDay.active(data): return "现在不需要加固门框。"
	error=""
	if action.begins_with("civic_"): return Civic.act(self,action,value,who)
	var stage=str(data.stage)
	if action=="job_visit": return Jobs.visit(self,value)
	if action=="job_work": return Jobs.work(self,value,who)
	if action=="pet": return Companions.act(self,value,who)
	if action in ["fridge","radio","block_power","cache"] or (who.get("house","")=="HouseB" and action in ["reinforce","cache"]): return preload("res://scripts/campaign/domestic.gd").act(self,action,value,who.get("house","HouseA"))
	if action.begins_with("home_"): return Household.act(self,action,value,who)
	if action in ["talk","help"] and stage=="home":
		if not value.is_valid_int() or int(value)<0 or int(value)>=RESIDENTS.size(): return "没有这个住户。"
		var index=int(value); var profile=RESIDENTS[index]; var request=NEIGHBOR_REQUESTS[index]
		if action=="talk":
			fact("personal_%s"%index,"面对面 / "+profile[0],profile[1]); return Voice.RESIDENTS[index].greet
		if flag("help_%s"%index): return Voice.RESIDENTS[index].repeat
		if index==2 and data.get("home_tasks",{}).get("lamp_fixed",false): return "灯修好了。材料你留着，回去把门框再紧一紧。"
		if not spend(request[2]): return "共用物资里缺少所需用品。"
		data.supplies[request[3]]+=2 if index==2 else 1
		data.flags["help_%s"%index]=true
		task_completed.emit("帮助"+str(profile[0]),int(who.get("id",0)))
		if index==2:
			Household.ready(self); data.home_tasks.lamp_fixed=true; data.home_tasks.isolated=false
		if index not in data.saved_neighbors: data.saved_neighbors.append(index)
		fact("help_%s"%index,"互助凭证 / "+profile[0],request[0]+"已完成，对方留下凭证与约定的回礼。")
		return Voice.RESIDENTS[index].help
	if action=="buy" and stage=="home" and data.day<=5:
		var catalog=preload("res://scripts/campaign/item_catalog.gd").DEFINITIONS
		if value in ["camera","spiderbot","drone","drone_cell"]: return "这类设备仅支持手机网购，请加入团队购物车后结账。"
		if who.get("station","")=="shop" and value not in preload("res://scripts/campaign/item_catalog.gd").SHOP_ITEMS: return "便利店不出售这种商品。"
		if not catalog.get(value,{}).has("price"): return "货架上没有这种物品。"
		if catalog[value].has("vendor") and catalog[value].vendor!=who.get("vendor",who.get("station","")):
			return "手电筒需要到便利店现场试灯购买。" if value=="flashlight" else "这件物品请到医院药房现场购买。"
		var price=int(catalog[value].price)
		if not wallet_actor.is_empty() and data.funds>=price and not Accounts.can_credit(data,wallet_actor,-100*price):
			return "钱包暂时无法扣款，未购买物品。"
		if value=="flashlight":
			Household.ready(self)
			if int(data.supplies.get(value,0))>0: return "背包里已经有手电筒，无需重复购买。"
			if data.day==1 and not Household.evening(data): return "许店长正在整理照明用品。先替张阿姨送完包裹，傍晚再来。"
			if data.funds<price: return "手电筒 ¥39；零钱不足，请先在巨信钱包周转。"
			data.funds-=price; data.supplies[value]=1; data.home_tasks.flashlight_bought=true
			fact("flashlight_receipt","便利店 / 首日照明采购","许店长当面试亮手电并装好电池，收款 ¥39。手电已放进背包；从快捷格或背包拿出，F 开关。")
			return "手电筒已放入背包，夜间准备完成。按对应快捷格数字键拿出，或 B 打开背包装备；F 开关灯。"
		if Household.needs_flashlight(data) and data.funds-price<39: return "先预留 ¥39 购买首日任务的手电筒，再采购其他用品。"
		if data.funds<price: return "余额不足。可查看家中储备，或完成委托赚取报酬。"
		if value=="spiderbot":
			if not data.has("spiderbot"): data.spiderbot=preload("res://scripts/campaign/spiderbot_rules.gd").initial()
			if data.spiderbot.get("owned",true): return "已经拥有一台机器狗，无需重复购买。"
			data.funds-=price; data.spiderbot.owned=true; data.spiderbot.packed=true
			return "机器狗已送入背包。到充电座部署并配对。"
		if data.supplies.get(value,0)>=12: return "携带数量已满。"
		data.funds-=price; data.supplies[value]=int(data.supplies.get(value,0))+1; return "采购完成，已放入共用物资。"
	if action=="install" and stage=="home":
		if not preload("res://scripts/campaign/neighborhood_layout.gd").camera_allowed(value): return "这里无法安装。"
		if data.cameras.has(value): return "此处已安装；可在现场拆回。"
		if not spend("camera"): return "没有备用摄像头。可拆回一台或在手机团队购物车中订购，次日送达。"
		data.flags.terminal_unlocked=true
		data.cameras[value]={"battery":120.0,"online":true,"installed_at":data.total_time}; return "摄像头已接通。可在手机或电脑查看画面，留意墙角盲区。"
	if action=="camera_battery" and data.cameras.has(value) and stage=="home":
		if data.power>=480: return "备用供电充足，保留电池。"
		if not spend("battery"): return "没有备用电池。通风口和管道不依赖供电。"
		data.power=minf(600,data.power+120); return "电池已更换，基础续航增加 120 秒。"
	if action=="remove" and data.cameras.has(value) and stage=="home":
		data.cameras.erase(value); data.supplies.camera+=1; return "设备已拆回。"
	if action=="reinforce" and stage=="home":
		if data.reinforcement>=3: return "门框已达到可加固上限。请保留退路。"
		if not spend("parts"): return "缺少维修材料。"
		data.reinforcement+=1; data.door+=35; return "增加一道门框固定件，破门时可多争取 14 秒。"
	if action=="ups" and stage=="home":
		if FiveDay.active(data): return "这里不接备用电池。"
		if flag("ups"): return "备用电源已经接好。"
		if not spend("battery"): return "需要一份电池。"
		data.flags.ups=true; data.power+=180; return "备用电源已接通，监控续航增加。"
	if action=="intake" and stage=="intake":
		if value not in ["register","medical","meal"]: return "请依指示前往登记、体检或餐厅。"
		if flag(value): return "这项已经办好了，凭证请收好。"
		data.flags[value]=true
		task_completed.emit({"register":"入区登记","medical":"入区体检","meal":"领取晚餐"}[value],int(who.get("id",0)))
		var bands=Replacement.project(data,connected_members)
		var serial=bands.get(str(who.get("id",1)),Replacement.public_card(data)).serial
		if value=="register": fact("receipt","SAFE-07 接待",receipt_text())
		if value=="medical": data.health=Progression.health(data); fact("medic","陈医生 / 体检签名",SAFE07_EXAM)
		if value=="meal": fact("meal","餐厅配餐单",dinner_text())
		return {"register":"登记号 %s，东西存 B-07，按清单可以取回。陈医生在右边。"%serial,"medical":"伤口处理好了，今晚好好休息。我明早八点到九点在隔离区复诊，公共区有事找林护士。","meal":"这一批十二个人，名单对上了。给，热的，小心烫。配餐单自己收着，明早还按这张核对。寝室今晚有独立门禁，可以睡个整觉。"}[value]
	if action=="sleep" and stage=="intake":
		if not flag("register") or not flag("medical") or not flag("meal"): return "先完成登记、体检和用餐，再到寝室休息。"
		if data.has("safe07"):
			var live=data.safe07.live
			if live.is_empty() or preload("res://scripts/campaign/safe07_intake.gd").dinners_finished(live)!=live.size():
				return "等大家都吃完晚餐，再回寝室。"
		transition("safe_night")
		task_completed.emit("全员入住寝室",0)
		return "门禁落了锁，走廊有人值守。今晚可以安心睡觉了。"
	if action=="wake" and stage=="safe_night":
		var heard="我是陈医生。%s，把门开一点。"%Replacement.label(data)
		if has_fact("line_brake"): heard+="夏禾也在里面吧？"
		fact("morning_knock","08:20 · 寝室门外","有人敲门，压下门把手。「%s」"%heard)
		record_dialogue("08:20  ·  寝室门外",heard,0,"safe_wake")
		transition("morning")
		return "08:20。门外有人说：「"+heard+"」"
	if action=="morning" and stage=="morning":
		if value in ["list","withdraw"]:
			# This is a shared counter. A second interaction cannot change the first decision.
			if not has_fact("morning_list"):
				task_completed.emit("核对早餐名单",int(who.get("id",0)))
				var left=value=="list"
				fact("morning_list","早餐纸质名单",breakfast_list(left))
				fact("morning_bowl" if left else "morning_stub","第十三份",Replacement.label(data)+"　"+breakfast_note(left))
		elif value=="log":
			if not has_fact("morning_log"): task_completed.emit("核对医务门禁记录",int(who.get("id",0)))
			var chart="同号伤情卡两张，一张没有伤口。" if Replacement.public_card(data).injured else "一次体检，出了两张同号记录。"
			fact("morning_log","独立医务门禁记录","08:20　陈医生进隔离区。林护士随入，查 %s 的原件。%s"%[Replacement.label(data),chart])
		elif value=="alarm":
			if not has_fact("morning_list") or not has_fact("morning_log"): return "先核对早餐名单与独立医务门禁。"
			if has_fact("morning_bowl") or has_fact("morning_stub"):
				fact("morning_return","08:24 · 值守台回放",playback(has_fact("morning_bowl")))
			# The recorder can call a car, but cannot put anyone in it.
			data["safe07_dispatch"]={"called_at":float(data.total_time),"aboard":0,"party":0}
			task_completed.emit("向值守台报告异常",int(who.get("id",0)))
			var clue="碗底的圈" if has_fact("morning_bowl") else "那张票上的退印"
			return "%s……早了两分钟。%s 刚刷了七号梯，整批出楼证都领走了。楼上安全。你们去下面的老档案室，凭原件补票。我调梯。"%[clue,Replacement.label(data)]
		return SAFE07_TRANSCRIBED
	return "现在还不能这样做。"

func transition(next_stage: String):
	if next_stage not in STAGES: return
	data.stage=next_stage; data.clock=0.0
	if next_stage=="intake": Replacement.project(data,connected_members)
	_checkpoint()

# A retry normally rewinds both halves of a side job. Only remember
# who collected it until the next full snapshot. If a paid order keeps
# the money first, keep that job and its item too, not the entire bag.
func remember_payee(key: String):
	if wallet_actor.is_empty() or not data.has("five_day"): return
	if not data.has("field_payees"): data.field_payees={}
	data.field_payees[key]=wallet_actor

func mirror_payments():
	var cp=data.get("checkpoint",{})
	if not cp.has("five_day"): return
	Accounts.mirror_payments(data)
	for key in data.get("field_payees",{}):
		var owner=data.field_payees[key]
		var item="parts"
		var receipt="spiderbot_report"
		if key=="spiderbot":
			if cp.get("spiderbot",{}).get("paid",false): continue
			if not cp.has("spiderbot"): cp.spiderbot=preload("res://scripts/campaign/spiderbot_rules.gd").initial()
			cp.spiderbot.checked=data.spiderbot.checked.duplicate()
			cp.spiderbot.paid=true
		else:
			if Civic.state(cp,key).get("paid",false): continue
			Civic.keep_receipt(cp,key,Civic.state(data,key))
			item=Civic.JOBS[key].item
			receipt="civic_"+key
		if data.evidence.has(receipt): cp.evidence[receipt]=data.evidence[receipt].duplicate(true)
		Jobs.grant_item(cp,item,owner if data.has("physical_items") else "")

func _checkpoint():
	settle_wallet()
	data.erase("field_payees")
	Accounts.keep_field_purchases(data)
	var snapshot=data.duplicate(true); snapshot.erase("checkpoint")
	data.checkpoint=snapshot

func facility_snapshot_wiped() -> bool:
	if data.get("stage","")!="facility" or not data.get("facility_snapshot") is String or data.facility_snapshot.is_empty(): return false
	var peers=data.get("facility_peers",{})
	var players=data.get("facility_players",{})
	if not peers is Dictionary or not players is Dictionary or peers.is_empty(): return false
	# Only the recorded active roster participates. A disconnected member's
	# historical row is neither proof of a living teammate nor of a team wipe.
	for token in peers.values():
		var row=players.get(token,{})
		if not row is Dictionary or row.get("downed")!=true or row.get("health")!=0: return false
	return true

func can_recover_facility_entry(host_token: String) -> bool:
	if not facility_snapshot_wiped() or host_token.is_empty() or data.facility_peers.get("1","")!=host_token: return false
	var entry=data.get("checkpoint",{})
	if not entry is Dictionary or entry.get("stage","")!="facility" or entry.get("seed")!=data.seed or entry.has("facility_snapshot"): return false
	var vitals=entry.get("vitals_profiles",{})
	if not vitals is Dictionary: return false
	var host=vitals.get(host_token,{})
	if not host is Dictionary or host.get("downed")!=false or not (host.get("health") is int or host.get("health") is float) or host.health<=0: return false
	var playable=entry.duplicate(false)
	playable["checkpoint"]={}
	return valid(playable)

# A checkpoint omits its parent. Validate it as a playable chapter before
# replacing live state, including when upgrading a pre-platform save.
func _playable_checkpoint(snapshot: Dictionary) -> Dictionary:
	var candidate=snapshot.duplicate(false)
	candidate.checkpoint={}
	if valid(candidate): return candidate
	var parsed=_decode(JSON.stringify(candidate,"",true,true).to_utf8_buffer())
	return {} if parsed.is_empty() else normalize_json(parsed)

func restore_checkpoint() -> bool:
	finish_hand()
	var snapshot=data.get("checkpoint")
	error="没有可用的重试检查点。"
	if not snapshot is Dictionary or snapshot.is_empty(): return false
	error="检查点损坏或不属于本次战役。"
	if data.get("stage")=="home":
		if snapshot.get("stage")!="home" or snapshot.get("seed")!=data.get("seed"): return false
		snapshot=_playable_checkpoint(snapshot)
		if snapshot.is_empty() or snapshot.five_day.failed: return false
		const Platform=preload("res://scripts/campaign/platform_release.gd")
		if snapshot.five_day.event=="E-02" and Platform.cleared(data) and not Platform.wait_checkpoint(snapshot):
			snapshot=_playable_checkpoint(Platform.legacy_wait(data))
			if snapshot.is_empty(): return false
	elif snapshot.get("stage","") not in STAGES or not FiveDay.valid(snapshot.get("five_day",{})) or not Replacement.valid(snapshot):
		return false
	# A retry rewinds the errand and health, not a crossing already seen.
	# Keep the checkpoint's own outcome if it was taken after the encounter.
	var day=data.get("five_day",{})
	var passed=day.get("event","")=="D4-02" and preload("res://scripts/campaign/walking_wake.gd").spent(day)
	var seen=data.get("advert_seen",{})
	data=snapshot.duplicate(true)
	tv_lamps=[]
	watch_link={}
	if data.stage=="home": _restore_legacy_torch()
	if not seen.is_empty(): data["advert_seen"]=seen
	if passed and data.five_day.event=="D4-02" and data.five_day.has("world") and data.five_day.world.get("procession",{}).is_empty():
		data.five_day.world.procession={"seen":1,"claimed":false}
	data.outcome=""
	_checkpoint()
	error=""
	return true

func _restore_legacy_torch():
	# Later-day saves retain their previous torch as an owned inventory item.
	if int(data.day)>1 and not data.supplies.has("flashlight"): data.supplies["flashlight"]=1

# Only rotate a known-good primary. If the loader recovered a damaged file
# from .bak, the first autosave must not copy the damaged one over the rescue.
var loaded_backup=false
var _written_primary=PackedByteArray()

const SaveLeaf=preload("res://scripts/campaign/save_leaf.gd")
var pending_leaf:SaveLeaf
# Equipping an item and committing a quest can be adjacent frames.
# Never put the write that the next save must join behind the renderer's
# queued pipeline jobs. There is at most one private writer per campaign.
var hand_writer: Thread

# Dot-assigned stock keys can be StringNames in memory. The reader sees
# strings on disk; project just those keys without editing the live ledger.
func _stock_view(stock: Variant) -> Variant:
	if not stock is Dictionary: return stock
	var copy: Dictionary
	for key in stock:
		if key is StringName:
			if copy.is_empty(): copy=stock.duplicate()
			copy.erase(key)
			copy[str(key)]=stock[key]
	return stock if copy.is_empty() else copy

# An unchecked write must never become the next known-good primary. Keep
# checking and any legacy decoding on the owner, not the background writer.
func _ready_to_write(leaf: SaveLeaf) -> bool:
	var snapshot=leaf.snapshot
	var probe=snapshot.duplicate(false)
	probe.supplies=_stock_view(snapshot.get("supplies"))
	var ledger=snapshot.get("physical_items")
	if ledger is Dictionary and ledger.get("bags") is Dictionary:
		probe.physical_items=ledger.duplicate(false)
		var bags=ledger.bags.duplicate(false)
		for owner in bags: bags[owner]=_stock_view(ledger.bags[owner])
		probe.physical_items.bags=bags
	if valid(probe): return true
	# Only a rejected native representation needs the loader's migration path.
	if not _decode(JSON.stringify(snapshot,"",true,true).to_utf8_buffer(),false).is_empty(): return true
	leaf.error="当前进度未通过存档校验。原存档和备份仍保留。"
	return accept_leaf(leaf)

# Holding up the phone also changes the saved hand. Snapshot that change
# now, but do not stall the gesture on two disk flushes. A subsequent
# action, manual save, load or exit must join the same write first.
func save_hand():
	finish_hand()
	settle_wallet()
	var next_hand=SaveLeaf.new(save_path,data.duplicate(true),_written_primary)
	if not _ready_to_write(next_hand): return
	pending_leaf=next_hand
	hand_writer=Thread.new()
	if hand_writer.start(pending_leaf.write)!=OK:
		hand_writer=null
		var leaf=pending_leaf
		pending_leaf=null
		leaf.write()
		accept_leaf(leaf)

func finish_hand(wait: bool=true):
	if hand_writer==null or (not wait and hand_writer.is_alive()): return
	hand_writer.wait_to_finish()
	hand_writer=null
	var leaf=pending_leaf
	pending_leaf=null
	accept_leaf(leaf)

func save_game(path: String="") -> bool:
	finish_hand()
	if path.is_empty(): path=save_path
	settle_wallet()
	var leaf=SaveLeaf.new(path,data,_written_primary)
	if not _ready_to_write(leaf): return false
	leaf.write()
	if not accept_leaf(leaf): return false
	# Only a committed host save can expose a review point. A secondary
	# export or delayed hand-writer must never file a different moment.
	if path==save_path and not path.ends_with(Review.Files.COPY) and Review.night(data):
		var source=path+":"+str(data.get("evidence_album",""))
		if night_sheet!=source:
			night_sheet=source
			if not Review.keep(self,"night",leaf.incoming): push_warning("第五夜复查页未写入；主存档已保存。")
	return true

func accept_leaf(leaf: SaveLeaf) -> bool:
	if leaf.needs_validation: leaf.replace(not _decode(leaf.previous).is_empty())
	if leaf.committed: _written_primary=leaf.incoming
	error=leaf.error
	if leaf.path==save_path:
		# Local feedback only. Never replicate machine time, file system
		# details or host receipt status into a campaign or checkpoint.
		deposit={"ok":leaf.committed,"path":leaf.path,"clock":Time.get_time_string_from_system()}
		deposit_changed.emit()
	return leaf.committed

# Older saves could append story rewards and day-four provisions past
# the log limit. Recognize those writers before pruning; never discard
# a damaged row to make a bad primary appear newer than its backup.
func _recover_old_receipts(snapshot: Dictionary):
	var rows=snapshot.get("wallet_log")
	if not rows is Array or rows.size()<=Accounts.RECEIPT_LIMIT: return
	var excess=rows.size()-Accounts.RECEIPT_LIMIT
	var unbounded=0
	for row in rows:
		if not row is Dictionary or not row.get("title") is String or row.title.is_empty(): return
		if not Accounts.integer(row.get("day")) or row.day<1 or row.day>8: return
		if not Accounts.integer(row.get("delta")) or not Accounts.integer(row.get("balance")) or row.balance<0: return
		if row.has("id"): continue
		if row.title=="协助修复住宅网络" and row.delta==20:
			unbounded+=1
		elif row.title.begins_with("社区悬赏 · "):
			for reward in FiveDay.BOUNTIES.values():
				if row.title=="社区悬赏 · "+reward[0] and row.delta==reward[1]:
					unbounded+=1
					break
		elif row.day==4 and row.delta<0 and row.title.get_slice(" · ",0) in ["驿站代取","饭店","便利店"] and " ×" in row.title:
			unbounded+=1
	if unbounded>=excess: snapshot.wallet_log=rows.slice(excess)

func _decode(bytes: PackedByteArray,recover_receipts:=true) -> Dictionary:
	if bytes.is_empty(): return {}
	var parser=JSON.new()
	if parser.parse(bytes.get_string_from_utf8())!=OK or not parser.data is Dictionary: return {}
	var parsed=parser.data
	var lift=preload("res://scripts/campaign/elevator.gd")
	lift.recover_inactive_legacy_stop(parsed)
	# The actual facility transition checkpoint carries the same dormant
	# lift, while a prior residential checkpoint must stay strict.
	if parsed.get("checkpoint") is Dictionary: lift.recover_inactive_legacy_stop(parsed.checkpoint)
	if recover_receipts:
		_recover_old_receipts(parsed)
		if parsed.get("checkpoint") is Dictionary: _recover_old_receipts(parsed.checkpoint)
	return parsed if valid(parsed) else {}

# Menu previews, Continue and final binding share a bounded decoded snapshot.
# Always reopen the primary before the backup. Compare actual bytes: saves
# can be replaced within one filesystem clock tick or by another process.
var entry_reads: Variant=null
func load_entry(cache: Dictionary) -> bool:
	entry_reads=cache
	var loaded=load_game()
	entry_reads=null
	return loaded

func load_game(path: String="") -> bool:
	finish_hand()
	if path.is_empty(): path=save_path
	loaded_backup=false
	_written_primary=PackedByteArray()
	for candidate in [path,path+".bak"]:
		if not FileAccess.file_exists(candidate): continue
		var bytes=FileAccess.get_file_as_bytes(candidate)
		var prior=entry_reads.get(candidate) if entry_reads!=null else null
		var snapshot: Dictionary
		if prior!=null and prior.bytes==bytes:
			# The live chapter mutates inventory and member poses on bind.
			snapshot=prior.snapshot.duplicate(true)
		else:
			var parsed=_decode(bytes)
			if parsed.is_empty(): continue
			snapshot=normalize_json(parsed)
			if entry_reads!=null:
				if entry_reads.size()>=6 and not entry_reads.has(candidate): entry_reads.clear()
				entry_reads[candidate]={"bytes":bytes,"snapshot":snapshot.duplicate(true)}
		if path==save_path: deposit={}
		loaded_backup=candidate!=path
		if not loaded_backup: _written_primary=bytes
		error=""
		data=snapshot
		tv_lamps=[]
		watch_link={}
		_restore_legacy_torch()
		return true
	error="没有可用的战役存档，或存档版本不兼容。"; return false

func valid(value: Variant) -> bool:
	if not value is Dictionary or value.get("schema",0)!=SCHEMA or value.get("stage","") not in STAGES: return false
	# Validate the embedded world before choosing the primary over its backup,
	# and before either the synchronous or the hand writer can rotate the pair.
	if value.stage=="facility" and not Review.Facility.valid(value): return false
	if not preload("res://scripts/campaign/physical_items.gd").valid(value): return false
	if not Accounts.valid(value) or not preload("res://scripts/campaign/neighborhood_bank.gd").valid(value): return false
	var rewards=value.get("story_rewards",{})
	if not rewards is Dictionary: return false
	for key in rewards:
		if not key is String or FiveDay.reward_terms(key).is_empty() or not rewards[key] is String: return false
		if rewards[key]!="paid" and not value.get("personal_wallets",{}).has(rewards[key]): return false
	if not preload("res://scripts/campaign/watch_round.gd").valid(value): return false
	if not value.has("five_day") or not FiveDay.valid(value.five_day): return false
	if not preload("res://scripts/campaign/river_fare.gd").valid(value): return false
	if value.get("five_day",{}).has("delivery") and not preload("res://scripts/campaign/five_day_delivery.gd").valid(value.five_day.delivery): return false
	if not preload("res://scripts/campaign/emergency_storage.gd").valid(value): return false
	if not preload("res://scripts/campaign/safe07_intake.gd").valid(value): return false
	if not preload("res://scripts/campaign/fridge_storage.gd").valid(value): return false
	if not preload("res://scripts/campaign/compound_gates.gd").valid(value): return false
	if not Nutrition.valid(value) or not preload("res://scripts/campaign/vitals.gd").valid(value): return false
	if value.has("house_flags"):
		if not value.house_flags is Dictionary: return false
		for house in value.house_flags:
			if house!="HouseB" or not value.house_flags[house] is Dictionary: return false
			var f=value.house_flags[house]
			if f.has("radio_location") and f.radio_location not in ["living","packed","bathroom"]: return false
			for field in ["fridge_food","reinforcement"]:
				var number=f.get(field,0)
				if not (number is int or number is float) or not is_finite(float(number)) or number!=floor(number) or number<0 or number>(6 if field=="fridge_food" else 3): return false
			for field in ["fridge_open","bath_cache"]:
				if f.has(field) and not f[field] is bool: return false
	if not Progression.valid(value.get("upgrades",{})): return false
	if value.has("neighbor_jobs") and not Jobs.valid(value.neighbor_jobs): return false
	if value.has("civic_jobs") and not Civic.valid(value.civic_jobs): return false
	if value.has("companions") and not Companions.valid(value.companions): return false
	if value.has("spiderbot") and not preload("res://scripts/campaign/spiderbot_rules.gd").valid(value.spiderbot): return false
	var payees=value.get("field_payees",{})
	if not payees is Dictionary: return false
	for key in payees:
		if not key is String or not payees[key] is String or not value.get("personal_wallets",{}).has(payees[key]): return false
		var claim=value.get("spiderbot",{}) if key=="spiderbot" else Civic.state(value,key)
		if not claim.get("paid",false): return false
	if value.has("elevator"):
		var lift=value.elevator
		if not lift is Dictionary or lift.get("phase","") not in ["idle","closing","moving","opening"]: return false
		var old_apartment=lift.get("layout_revision","")=="huaiyin-v6-apartment-1"
		var apartment=lift.get("layout_revision","") in ["huaiyin-v6-apartment-2","huaiyin-v6-apartment-3","huaiyin-v6-apartment-4"]
		var v6=apartment or old_apartment or lift.get("layout_revision","")=="huaiyin-v6"
		var stop_count=7 if apartment else 8 if old_apartment else 2 if v6 else 5
		for field in ["floor","target"]:
			var number=lift.get(field)
			if not (number is int or number is float) or not is_finite(float(number)) or number!=floor(number) or number<0 or number>=stop_count: return false
		for field in ["y","door"]:
			if not (lift.get(field) is int or lift.get(field) is float) or not is_finite(float(lift[field])): return false
		if lift.y<(.149 if v6 else -9.601) or lift.y>(24.151 if apartment else 24.651 if old_apartment else 3.351 if v6 else 3.201) or lift.door<0 or lift.door>1: return false
		if lift.has("intercom"):
			var seconds=lift.intercom
			if not apartment or not (seconds is float or seconds is int) or not is_finite(float(seconds)) or seconds<0 or seconds>32: return false
		var dwell=lift.get("dwell",0)
		if not (dwell is int or dwell is float) or not is_finite(float(dwell)) or dwell<0 or dwell>2.5: return false
		if not lift.get("queue") is Array or lift.queue.size()>stop_count: return false
		var stops=[]
		for stop in lift.queue:
			if not (stop is int or stop is float) or not is_finite(float(stop)) or stop!=floor(stop) or stop<0 or stop>=stop_count or stop in stops: return false
			stops.append(stop)
	for field in ["wallet_log","phone_orders"]:
		if not value.has(field): continue
		if not value[field] is Array or value[field].size()>(Accounts.RECEIPT_LIMIT if field=="wallet_log" else 100): return false
		for entry in value[field]:
			if not entry is Dictionary or not (entry.get("day") is int or entry.get("day") is float): return false
			if field=="wallet_log":
				if not entry.get("title") is String or not (entry.get("delta") is int or entry.get("delta") is float) or not (entry.get("balance") is int or entry.get("balance") is float): return false
			else:
				if not entry.get("item") is String or not preload("res://scripts/campaign/item_catalog.gd").DEFINITIONS.get(entry.item,{}).has("price") or not (entry.get("price") is int or entry.get("price") is float): return false
	if value.has("dialogue_log"):
		if not value.dialogue_log is Array: return false
		for entry in value.dialogue_log:
			if not entry is Dictionary or not entry.get("text") is String or not entry.get("speaker") is String or not (entry.get("day") is int or entry.get("day") is float) or not (entry.get("time") is int or entry.get("time") is float): return false
			if entry.has("kind") and entry.kind not in ["dialogue","activity"]: return false
			for field in ["voice_source","source_key"]:
				if entry.has(field) and not entry[field] is String: return false
	if value.has("home_tasks") and not value.home_tasks is Dictionary: return false
	if value.has("cargo"):
		if not value.cargo is Dictionary: return false
		if not value.cargo.is_empty():
			var cargo_item=str(value.cargo.get("item",""))
			if cargo_item not in ["parcel","water"] and not (cargo_item.begins_with("civic:") and Civic.JOBS.has(cargo_item.trim_prefix("civic:")) and Civic.JOBS[cargo_item.trim_prefix("civic:")].mode=="carry"): return false
			var pos=value.cargo.get("position",[])
			if not pos is Array or pos.size()!=3: return false
			for number in pos:
				if not (number is float or number is int) or not is_finite(float(number)): return false
			if not (value.cargo.get("holder") is float or value.cargo.get("holder") is int) or value.cargo.holder<0: return false
	for key in ["supplies","evidence","flags","cameras","custody","checkpoint"]:
		if not value.get(key) is Dictionary: return false
	var adverts=preload("res://scripts/campaign/advert_gaze.gd")
	if not adverts.valid(value.get("advert_seen",{})) or not adverts.valid(value.checkpoint.get("advert_seen",{})): return false
	# A bridge needs its original source and the verified circuit. Sealed
	# takes, unlike bridges, are allowed to contain the wrong choice.
	var bridged=FiveDay.Tape.bridges(value.five_day)
	if not bridged.is_empty():
		var earned=FiveDay.Tape.leads(value)
		for lead in bridged:
			if lead not in earned or bridged[lead]!=FiveDay.Tape.channel(value.five_day,lead): return false
	if value.flags.has("radio_location") and value.flags.radio_location not in ["living","packed","bathroom"]: return false
	if value.flags.has("fridge_food"):
		var count=value.flags.fridge_food
		if not (count is int or count is float) or count!=int(count) or count<0 or count>6: return false
	for key in ["replaced","saved_neighbors","choices"]:
		if not value.get(key) is Array: return false
	for key in ["seed","day","clock","total_time","funds","visitor","code","frequency","door","reinforcement","power","health"]:
		if not (value.get(key) is float or value.get(key) is int): return false
	if not Replacement.valid(value): return false
	for key in ["food","water","parts","battery","aid","camera"]:
		if not (value.supplies.get(key) is float or value.supplies.get(key) is int) or value.supplies[key]<0: return false
	for key in value.supplies:
		var count=value.supplies[key]
		if not key is String or not preload("res://scripts/campaign/item_catalog.gd").DEFINITIONS.get(key,{}).has("price"): return false
		if not (count is int or count is float) or not is_finite(float(count)) or count!=floor(count) or count<0 or count>10000: return false
	return value.day>=1 and value.day<=8 and value.visitor>=0 and value.visitor<6

func normalize_json(value: Variant,personal_inventory: bool=false) -> Variant:
	# JSON numbers decode as floats. Identity indexes/day keys must survive
	# save/load without becoming d2.0_* or changing dictionary comparisons.
	if value is float and value==floor(value): return int(value)
	if value is Dictionary:
		for key in value:
			# Saved inventory clocks remain floats; counts/serial still normalize.
			if personal_inventory and key in ["start","until"] and value[key] is float: continue
			value[key]=normalize_json(value[key],key=="personal_inventory")
	elif value is Array:
		for i in range(value.size()): value[i]=normalize_json(value[i])
	return value

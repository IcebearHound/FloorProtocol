extends RefCounted
## Local receipt of authoritative completions. No economy, saves or RPCs.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Accounts=preload("res://scripts/campaign/phone_accounts.gd")
const UNLOCKS={"paper_map":"纸质地图","medical_kit":"应急医疗包","portable_power":"便携电源","tester":"测试器","wedge":"门楔","blueprint":"检修图纸","nurse_channel":"护士站频道","medical_record":"伤情记录卡","plate_rubbing":"铭牌拓印"}
const SUPPLIES={"flashlight":"手电筒","camera":"摄像头","pizza":"留餐"}
const FIRST_VISIBLE_SECONDS=2.0
# A check mark beside an unverified claim looks like proof. These beats
# answer in the room, on the handset or on the broadcast receiver itself.
const SCENE_ANSWERS=[
	"D1-01/ask","D1-01/slip","D1-01/callback","D1-02/question","D1-02/pressure","D1-02/private_call",
	"D1-03/ask","D1-04/incoming","D1-04/callback","D2-01/ask","D2-01/station",
	"D2-02/coat","D2-02/admin","D2-02/voice","D2-02/leave","D2-03/cart","D2-04/call","D3-01/ask","D3-01/hospital",
	"D3-02/wheelchair","D3-02/extension","D3-02/visit_note","D3-02/visit_line","D4-01/ask","D4-01/callback","D4-02/route",
	"D5-01/broadcast","D5-05/wire","D5-05/archive","D5-05/radio","E-01/radio"]
var previous={}
var findings=preload("res://scripts/campaign/field_findings.gd").new()
var text=""
var remaining=0.0
var presented=false
var money_text=""
var money_remaining=0.0
var money_presented=false
var wallet_scope={}
var wallet_id=0
# A displayed task has identity, not just a caption. A group, chapter
# transition, wallet settlement or rollback is never the same as a hold.
var single={}
var artwork=""

func visible_receipt(view: Dictionary,shown: String) -> Dictionary:
	if single.is_empty() or remaining<=0. or not presented: return {}
	var story=view.get("five_day",{})
	if story.get("event","")!=single.event or not story.get("done",{}).get(single.id,false): return {}
	return single if shown.get_slice("\n",0)=="✓ "+single.title else {}

func reset():
	findings.reset()
	single={}; artwork=""
	previous={}; text=""; remaining=0.0; presented=false
	money_text=""; money_remaining=0.0; money_presented=false; wallet_scope={}; wallet_id=0

func tick(view: Dictionary,delta: float,can_present: bool,wallet: Dictionary={}) -> String:
	remaining=maxf(0.0,remaining-delta)
	money_remaining=maxf(0.0,money_remaining-delta)
	if not Rules.active(view): reset(); return ""
	var f=view.five_day
	var snapshot={"seed":view.get("seed",0),"event":str(f.event),"done":f.done.duplicate(),"history":f.history.duplicate(),"elapsed":float(f.get("elapsed",0)),"items":f.get("items",{}).duplicate(),"supplies":view.get("supplies",{}).duplicate()}
	var sale=f.get("counter_sale",{})
	snapshot["sale"]=int(sale.get("serial",0))
	var committed=false
	var record={}
	var rebaseline_wallet=false
	if not previous.is_empty() and snapshot.seed==previous.seed and snapshot.elapsed>=previous.elapsed:
		if snapshot.event==previous.event and snapshot.history==previous.history:
			# A checkpoint rollback removes done keys. Rebaseline without a reward.
			if previous.done.keys().all(func(key): return snapshot.done.has(key)):
				var added=[]
				var recent=""
				for task in Rules.current(view).tasks:
					if not snapshot.done.has(task.id) or previous.done.has(task.id): continue
					if snapshot.event=="D4-02" and task.id.begins_with("board_"): continue
					if snapshot.event=="E-02" and task.id in Rules.STATION_GESTURES: continue
					var count=added.size()
					if snapshot.event=="D4-02" and task.id in ["food","water"]:
						# Having enough at home isn't a transaction.
						if snapshot.sale>previous.sale and sale.task==task.id: added.append(sale.text)
					else: added.append(Rules.task_receipt(snapshot.event,task,f))
					if count<added.size(): recent=task.id
				if added.size()==1:
					record={"event":snapshot.event,"id":recent,"title":str(added.front())}
				if not added.is_empty():
					text="✓ "+str(added.back()) if added.size()==1 else "✓ 已完成 %s 项行动"%added.size()
					remaining=4.5
					committed=true
			else: text=""; remaining=0.0; rebaseline_wallet=true
		elif snapshot.history.size()==previous.history.size()+1 and snapshot.history.slice(0,-1)==previous.history and snapshot.history.back()==previous.event:
			# The next scene introduces itself; only carry a tangible gain
			# such as the nurse's kit across the cut.
			text=""; remaining=0.
			committed=true
		else:
			text=""; remaining=0.0
			# Skipping forward across tasks must not swallow an unrelated income.
			rebaseline_wallet=snapshot.history.size()<previous.history.size() or snapshot.history.slice(0,previous.history.size())!=previous.history
	else:
		text=""; remaining=0.0
		rebaseline_wallet=not previous.is_empty()
	if committed:
		presented=false
		single=record
		artwork=""
		var gains=[]
		for key in UNLOCKS:
			if snapshot.items.get(key,false) and not previous.items.get(key,false):
				gains.append(UNLOCKS[key])
				if artwork.is_empty() and key!="nurse_channel": artwork=key
		for key in SUPPLIES:
			var quantity=int(snapshot.supplies.get(key,0))-int(previous.supplies.get(key,0))
			if quantity>0:
				gains.append(SUPPLIES[key]+" +%s"%quantity)
				if artwork.is_empty(): artwork=key
		if not single.is_empty() and single.event+"/"+single.id in SCENE_ANSWERS:
			text=""; remaining=0.
		if not gains.is_empty():
			if text.is_empty():
				text="✓ 已收好"; remaining=4.5
			text+="\n"+" · ".join(gains.slice(0,3))
	# An unsafe choice is not an accomplishment. Leave the chase objective
	# visible and only acknowledge getting everyone back behind the door.
	if committed and not single.is_empty() and single.event+"/"+single.id in Rules.UNSAFE_CHOICES:
		text=""; remaining=0.
	if committed and snapshot.event=="D4-01" and snapshot.done.has("open") and not snapshot.done.has("escape"):
		text=""; remaining=0.
	# Taking a seat, lifting the box and looking up at the runners already
	# have immediate physical feedback. The inventory shows the exact count.
	if committed and (previous.event in ["D3-04","D5-02","D5-03","D5-06"] or (previous.event=="D3-03" and (snapshot.event!="D3-03" or snapshot.done.has("pack") or not snapshot.done.has("share")))):
		text=""; remaining=0.
	if remaining<=0. or text.is_empty(): single={}; artwork=""
	observe_wallet(wallet,rebaseline_wallet)
	findings.observe(view,previous,snapshot,delta,can_present)
	previous=snapshot
	# Hidden receipts still expire; only an unseen, live receipt gets one readable window.
	if remaining>0 and can_present and not presented:
		remaining=maxf(remaining,FIRST_VISIBLE_SECONDS); presented=true
	if money_remaining>0 and can_present and not money_presented:
		money_remaining=maxf(money_remaining,FIRST_VISIBLE_SECONDS); money_presented=true
	var lines=[]
	if remaining>0 and can_present and not text.is_empty(): lines.append(text)
	if money_remaining>0 and can_present: lines.append(money_text)
	return "\n".join(lines)

func observe_wallet(context: Dictionary,rebaseline: bool):
	if context.is_empty():
		money_text=""; money_remaining=0.0; money_presented=false
		return
	var scope={"generation":context.generation,"identity":context.identity}
	var latest=int(context.latest_id)
	if scope!=wallet_scope:
		wallet_scope=scope; wallet_id=int(context.baseline_id)
		money_text=""; money_remaining=0.0; money_presented=false
	if rebaseline or latest<wallet_id:
		wallet_id=latest; money_text=""; money_remaining=0.0; money_presented=false
		return
	if latest==wallet_id: return
	# Consume actual personal transactions independently of task RPC arrival.
	# Debits advance the watermark but never cancel a separately granted income.
	var income=0; var sources=[]; var added={}
	for row in context.wallet.get("ledger",[]):
		if not row is Dictionary: continue
		var entry_id=row.get("id",0)
		if not Accounts.integer(entry_id) or entry_id<=wallet_id or entry_id>latest: continue
		var id=int(entry_id)
		if added.has(id): continue
		added[id]=true
		var amount=row.get("delta",0)
		if not Accounts.integer(amount) or amount<=0 or not row.get("title") is String: continue
		income+=int(amount); sources.append(str(row.title))
	wallet_id=latest
	if income<=0: return
	var source=str(sources[0]) if sources.size()==1 else "%s 笔入账"%sources.size()
	money_text="个人入账 +"+Accounts.money(income).replace(" ","")+" · "+source
	money_remaining=4.5; money_presented=false

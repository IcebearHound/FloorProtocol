extends SceneTree
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Delivery=preload("res://scripts/campaign/five_day_delivery.gd")
const Focus=preload("res://scripts/campaign/task_focus.gd")
const Workflow=preload("res://scripts/campaign/five_day_workflow.gd")
const Daylight=preload("res://scripts/campaign/daylight_list.gd")
const Recovery=preload("res://scripts/campaign/five_day_recovery.gd")
const Chapter=preload("res://scripts/campaign/chapter_director.gd")
var checks=[]
var failures=[]
var output="user://workflow-qa"
class Context extends RefCounted:
	var model
class Runtime extends Node:
	var local_player
class Pawn extends Node3D:
	var peer_id=1
func _initialize(): call_deferred("run")
func check(ok: bool,detail: String):
	checks.append({"pass":ok,"detail":detail})
	if not ok: failures.append(detail); push_error(detail)
func model_for(event: String):
	var model=State.new(); model.begin(261025); Rules.enter(model,event); model.data.five_day.world={}; return model
func task(id: String,station: String) -> Dictionary: return {"id":id,"station":station,"required":true}
func check_siren_receipt():
	for current in [0,12]:
		var model=model_for("D4-02")
		var data=model.data
		var host="1".repeat(64); var guest="9".repeat(64)
		model.connected_members={1:host,9:"a".repeat(64)}
		if current>0: model.connected_members[current]=guest
		var host_cash=State.Accounts.ensure(data,host)
		var guest_cash=State.Accounts.ensure(data,guest)
		var drill={"siren_pilot":guest,"fetch_pilot":host,"cargo":true,"route_index":3,"escape_index":0,"turn_back":0,"return_index":4,"lure_tested":true}
		data.five_day.world.preparation=drill
		data.five_day.done.power=true
		var public_drill=model.public_view().five_day.world.preparation
		check(not public_drill.has("siren_pilot") and not public_drill.has("fetch_pilot") and drill.siren_pilot==guest,"private pilot identities stay on the host")
		drill.erase("fetch_pilot"); drill.cargo=false
		data.five_day.order={"status":"received"}
		model._checkpoint()
		var witness={"id":1,"online":model.connected_members.keys(),"station":"spider_lure"}
		model.begin_wallet(Rules.task_wallet(data,"D4-02","lure",host))
		check(Rules.act(model,"D4-02","lure",witness).ok and not Rules.act(model,"D4-02","lure",witness).ok,"automatic completion is paid only once")
		model.end_wallet()
		check(guest_cash.cents==State.Accounts.INITIAL_CENTS+78000 and host_cash.ledger.is_empty(),"the guest receives the siren bounty even if the host returns the unit")
		check(data.dialogue_log.back().actor==current and not drill.has("siren_pilot"),"report the new peer or nobody, never the reused seat")
		check(Rules.task_wallet(data,"D4-02","lure",host)==host,"legacy rehearsal without an operator still completes")
		# A paid order carries all accounts into the retry but not story
		# completion. Without an order the old balance should rewind as well.
		var purchase=current>0
		var cost=Delivery.total({"battery":1}) if purchase else 0
		if purchase:
			model.begin_wallet(host)
			Delivery.add(model,"battery")
			Delivery.checkout(model,str(Delivery.state(data).revision))
			model.end_wallet()
			check(Delivery.state(data).orders.size()==1,"another resident buys supplies after the siren")
		var restored=model.restore_checkpoint()
		check(restored and not model.data.five_day.done.has("lure"),"retry rewinds the completed rehearsal")
		if not restored: continue
		data=model.data
		data.five_day.world.preparation.siren_pilot=host
		model.begin_wallet(host)
		var replay=Rules.act(model,"D4-02","lure",witness)
		model.end_wallet()
		check(replay.ok and replay.text.contains("+¥780")!=purchase,"only a rewound balance earns a second receipt")
		host_cash=State.Accounts.ensure(data,host); guest_cash=State.Accounts.ensure(data,guest)
		check(guest_cash.cents==State.Accounts.INITIAL_CENTS+(78000 if purchase else 0) and host_cash.cents==State.Accounts.INITIAL_CENTS-cost*100+(0 if purchase else 78000),"one team reward across a retry, even if the new pilot bought supplies")

func check_deferred_reward():
	var model=model_for("D4-02")
	var host="1".repeat(64); var guest="9".repeat(64)
	var cash=State.Accounts.ensure(model.data,guest)
	cash.cents=State.Accounts.MAX_CENTS-1
	model.data.five_day.world.preparation={"siren_pilot":guest,"lure_tested":true,"route_index":3,"return_index":4}
	model.data.five_day.done.power=true
	model.begin_wallet(guest)
	var answer=Rules.act(model,"D4-02","lure",{"id":9,"station":"spider_lure","online":[9]})
	model.end_wallet()
	check(answer.ok and answer.text.contains("待补发") and cash.ledger.is_empty() and model.data.get("wallet_log",[]).is_empty(),"a full wallet permits story progress without a false receipt")
	check(model.public_view().get("story_rewards",{}).get("D4-02/lure")=="pending" and model.valid(model.data),"only claim status is public; deferred ownership survives validation")
	State.Accounts.credit(model.data,guest,-78000,"腾出额度")
	model.begin_wallet(host); model.end_wallet()
	check(cash.ledger.size()==1 and State.Accounts.ensure(model.data,host).ledger.is_empty(),"the first returning teammate cannot claim another resident's award")
	model.begin_wallet(guest)
	model.data.funds-=2; State.Accounts.record_yuan(model.data,-2,"购买补给")
	model.end_wallet()
	model.begin_wallet(guest); model.end_wallet()
	check(cash.cents==State.Accounts.MAX_CENTS-201 and cash.ledger.size()==3 and cash.ledger[1].delta==78000 and cash.ledger[0].delta==-200,"one catch-up payment preserves fen and a same-action purchase")
	model.data.story_rewards={"unknown":"paid"}
	check(not model.valid(model.data),"save data cannot invent a reward schedule")

func check_provisions():
	var model=model_for("D4-02")
	var data=model.data
	var f=data.five_day
	var bread={"id":1,"station":"restaurant","online":[1,2]}
	var shop={"id":1,"station":"shop","online":[1,2]}
	# Wallet entries are in fen. The counter spends only whole yuan.
	var buyer="a".repeat(64)
	var wallet=State.Accounts.ensure(data,buyer)
	wallet.cents=537
	var shared=data.funds
	for i in 100: State.Accounts.record_yuan(data,1,"old "+str(i))
	model.begin_wallet(buyer)
	data.supplies.water=2; data.supplies.battery=1; data.supplies.bread=1
	f.world.reserve={"goods":{"water":2,"bread":1,"parts":1}}
	Rules.Run.refresh(data,2)
	check(f.done.is_empty(),"stock never authorizes the street before patrol calls back")
	check(Rules.act(model,"D4-02","route",{"id":1,"station":"phone","online":[1,2]}).ok,"patrol authorizes the last run")
	check(f.done.has("water") and not f.done.has("food") and not f.has("purchases") and data.funds==5 and data.supplies.battery==1,"stored water removes the shop, not a receipt or free grant")
	check(not Rules.act(model,"D4-02","water",shop).ok and not f.has("counter_sale"),"no stale purchase against a satisfied list")
	var before=data.duplicate(true)
	# Pin independent prices, not the catalog or the quote under test:
	# two loaves at ¥9, one bottle at ¥2, two replacement parts at ¥28.
	check(Daylight.at_shops(f) and Daylight.supplies_note(data,2)=="还缺面包 ×2","show only real shortages, counting the reserve")
	var price=Rules.Run.quote(data,"food",2,int(data.funds))
	check(data==before and price.goods=={"bread":2} and price.total==18 and price.paid==5
		and price.credit==13 and price.price=="¥5 + 赊 ¥13",
		"read-only preview deducts loose and stored bread before splitting payment")
	check(Rules.act(model,"D4-02","food",bread).ok and data.funds==0 and f.shopping_credit==13
		and f.purchases.bread=={"quantity":2,"paid":5,"credit":13} and f.counter_sale.text.contains(price.price),
		"sale agrees with quote and exact credit")
	check(data.supplies.bread==3 and f.world.reserve.goods.bread==1,"only the two missing loaves enter loose stock")
	model.settle_wallet()
	check(data.wallet_log.size()==100 and data.wallet_log.back().delta==-5 and wallet.ledger[0].title==f.counter_sale.wallet_title,"a full campaign ledger rolls over in whole yuan")
	check(wallet.cents==37 and wallet.ledger.size()==1 and wallet.ledger[0].delta==-500 and wallet.ledger[0].balance==37,"only the five paid yuan leave the wallet; keep the 37 fen")
	check(not Rules.act(model,"D4-02","food",bread).ok and f.counter_sale.serial==1 and f.shopping_credit==13,"duplicate purchase cannot take a second credit")
	Rules.Run.refresh(data,3)
	check(not f.done.has("food") and not f.done.has("water"),"a third survivor reopens both real shortages")
	Rules.Run.refresh(data,2)
	check(f.done.has("food") and f.done.has("water") and f.counter_sale.serial==1,"smaller team clears stops without issuing an invoice")
	data.supplies.water-=1
	Rules.Run.refresh(data,2)
	var bottle={"quantity":1,"paid":0,"credit":2}
	check(Rules.act(model,"D4-02","water",shop).ok and f.purchases.water==bottle
		and data.supplies.battery==1 and data.funds==0 and f.shopping_credit==15,
		"pay for one bottle only; batteries belong to the equipment bag")
	f.done.pickup=true
	Rules.Run.issue_cells(data)
	check(data.supplies.battery==4,"first equipment pickup tops up to four cells")
	data.supplies.battery-=1
	Rules.Run.issue_cells(data)
	check(data.supplies.battery==3,"a second handoff for cameras never refills used cells")
	data.supplies.parts=3
	Rules.Run.refresh(data,2)
	check(not Daylight.at_shops(f) and Daylight.supplies_note(data,2)=="还缺维修件 ×2","a parts shortage must not send players for more water")
	var refill=Rules.Run.quote(data,"water",2,0)
	check(not f.done.has("water") and refill.goods=={"parts":2} and refill.total==56
		and refill.paid==0 and refill.credit==56,"later loss of repair stock reopens a parts-only buy")
	check(Rules.act(model,"D4-02","water",shop).ok and data.supplies.water==2 and data.supplies.parts==5
		and data.funds==0 and f.shopping_credit==71 and f.purchases.water==bottle
		and f.purchases.parts=={"quantity":2,"paid":0,"credit":56},
		"only replacement parts billed; previous bottle receipt is retained")
	model.end_wallet()
	check(data.funds==shared and wallet.cents==37 and wallet.ledger.size()==1,"credit-only refills neither debit the wallet again nor spend shared funds")
	var legacy=model_for("D4-02").data
	legacy.five_day.purchases={"water":{"quantity":0,"paid":0,"credit":0}}
	legacy.supplies.battery=2
	Rules.Run.issue_cells(legacy)
	check(legacy.supplies.battery==2,"older zero-bottle shop visit already granted its free batteries")

func check_return_trip():
	var reservation={"id":1,"station":"phone_shop","online":[1,2]}
	var desk={"id":2,"station":"parcel_desk","online":[1,2]}
	for kind in ["offered","placed","bought","on_credit","late","stocked"]:
		var m=model_for("D4-02")
		var d=m.data; var f=d.five_day
		f.branches.donation="donate"
		f.world.hospital_visit={"donated":kind!="offered"}
		f.world.reserve={"goods":{"bread":1,"water":4}}
		d.supplies.bread=3 if kind=="stocked" else 1
		# Buying before pickup: ¥25 pays the ¥18 in full, ¥13 leaves ¥5 on credit.
		var bought=kind in ["bought","on_credit"]
		var opening=25 if kind=="bought" else 13
		var balance=7 if kind=="bought" else 0 if kind=="on_credit" else 13
		var credit=5 if kind=="on_credit" else 0
		d.funds=opening
		check(Rules.act(m,"D4-02","route",{"id":1,"station":"phone","online":[1,2]}).ok,"patrol clears a new route: "+kind)
		var prior=d.duplicate(true)
		var expected=0 if kind in ["offered","stocked"] else 2
		check(Rules.Run.at_desk(d,2)==expected and d==prior,"no kitchen credit before the cloth is really handed over or when already stocked: "+kind)
		check(Rules.act(m,"D4-02","order",reservation).ok and d.funds==opening and d.supplies==prior.supplies and f.get("shopping_credit",0)==0,"reservation never grants food: "+kind)
		check(Rules.Run.waiting(f)==(expected>0) and f.get("messages",[]).filter(func(v):return v.get("message_id","")=="D4-02/linen_return").size()==int(expected>0),"notice matches the actual offer: "+kind)
		if expected==0: continue
		var on_paper=Daylight.supplies_note(d,2)
		check("驿站领面包 ×2" in on_paper and "还缺面包" not in on_paper,"one handoff, not a second shopping trip: "+kind)
		if bought:
			var receipt={"quantity":2,"paid":opening-balance,"credit":credit}
			check(Rules.act(m,"D4-02","food",{"id":1,"station":"restaurant","online":[1,2]}).ok
				and d.funds==balance and f.shopping_credit==credit and f.purchases.bread==receipt,
				"a real early purchase stays valid: "+kind)
		var current=desk.duplicate(true)
		if kind=="late": current.online.append(3)
		check(Rules.Run.covers_food(d,current.online.size())==(kind=="placed"),"offer covers only the original shortage: "+kind)
		check(not Rules.act(m,"D4-02","pickup",reservation).ok and Rules.Run.waiting(f),"the phone never dispenses the bag")
		check(Rules.act(m,"D4-02","pickup",current).ok and d.supplies.bread==3 and not Rules.Run.waiting(f),"desk fills only the remaining reserved deficit: "+kind)
		check(f.local_order.get("loaves_received",-1)==(0 if bought else 2) and f.done.has("food")== (kind!="late")
			and d.funds==balance and f.get("shopping_credit",0)==credit,"team change and wallet after collection: "+kind)
		check(not Rules.act(m,"D4-02","pickup",current).ok,"no second handoff")
		# The actual bedroom reconciliation may reopen this exact order.
		var mail=f.messages.duplicate(true)
		var notes=mail.filter(func(row): return row.get("message_id","")=="D4-02/night_shift")
		if not check(notes.size()==1 and "西卧北窗" in notes[0].text.get_slice("\n",0) and "铜签" in notes[0].text and notes[0].text.split("\n",false).size()<=4,"window clue first; copper locations stay in the tool notes"): return
		f.done.erase("pickup"); f.done.erase("food"); f.local_order.status="reserved"
		f.world["preparation"]={"supplement":1,"stock_received":false}
		d.supplies.bread=1
		check(Rules.Run.at_desk(d,2)==0 and Rules.act(m,"D4-02","pickup",desk).ok and d.supplies.bread==1,"supplement never replenishes bread: "+kind)
		check(f.messages==mail and f.local_order.status=="received","no repeated window or street direction on camera pickup: "+kind)

func check_springs():
	var sample=model_for("D3-05")
	var f=sample.data.five_day
	var frames={}
	for id in Workflow.DOOR_KEYS:
		frames[id]={"inspected":true,"fitted":true,"phase":"fitted","tested":false,"locked":false}
		f.done[id+"_check"]=true; f.done[id+"_fit"]=true
	f.world={"actors":{},"cargo":{},"serial":0,"reinforcement":{"doors":frames,"materials":true}}
	f.done.materials=true; f.items.repair_stock=4
	# A pre-spring save can be partway through the old, separate latch hold.
	f.done.front_test=true; frames.front.tested=true
	f.holds.front={"actor":2,"progress":.45,"station":"front_frame"}
	var path="user://qa-old-latch.json"
	var model=State.new()
	check(sample.save_game(path) and model.load_game(path),"old partially latched save loads")
	if not model.data.get("five_day",{}).get("holds",{}).has("front"): return
	f=model.data.five_day
	var left=4
	for id in Workflow.DOOR_KEYS:
		var door=f.world.reinforcement.doors[id]
		check(not Rules.settle_latch(model,id) and not f.done.has(id),"fitting alone cannot prove closure: "+id)
		door.phase="seated"
		check(Rules.settle_latch(model,id) and f.done.has(id+"_test") and f.done.has(id) and door.locked and not f.holds.has(id),"mechanical completion clears old holds without requiring fitter online: "+id)
		left-=1
		check(not Rules.settle_latch(model,id) and int(f.items.repair_stock)==left,"one durable completion per fitting: "+id)
	check(Rules.available(model.data,Rules.find_task(model.data,"weakness")),"all four locks unlock the real evidence phase")

func run():
	if not OS.get_environment("FLOOR_WORKFLOW_QA").is_empty(): output=OS.get_environment("FLOOR_WORKFLOW_QA")
	DirAccess.make_dir_recursive_absolute(output)
	check_springs()
	check_siren_receipt()
	check_deferred_reward()
	check_provisions()
	check_return_trip()
	var model=model_for("D3-05"); var view=model.public_view(); view.five_day.done.materials=true
	var tasks=Rules.tasks(view); var positions={"front_frame":Vector3(20,0,0),"back_door":Vector3(1,0,0),"garage_shutter":Vector3(8,0,0),"garage_inner":Vector3(6,0,0)}
	check(Focus.choose(view,tasks,positions,Vector3.ZERO,1,"").station=="back_door","work chooses nearby back door instead of authored first front door")
	check(Focus.choose(view,tasks,positions,Vector3(10,0,0),1,"garage_inner").station=="garage_inner","small distance changes preserve work focus")
	check(Focus.choose(view,tasks,positions,Vector3(20,0,0),1,"garage_inner").station=="front_frame","moving to another work area changes recommendation")
	view.five_day.holds.back_check={"actor":2}
	check(Focus.choose(view,tasks,positions,Vector3.ZERO,1,"").station!="back_door","another teammate's active work is avoided when alternatives exist")
	view.five_day.holds.back_check.actor=0
	check(Focus.choose(view,tasks,positions,Vector3.ZERO,1,"").station=="back_door","unclaimed work is not treated as busy")
	positions.back_door=Vector3(0,3.2,0)
	check(Focus.choose(view,tasks,positions,Vector3.ZERO,1,"").station=="garage_inner","nearby upstairs point does not displace same-floor work")
	var before=view.duplicate(true); Focus.choose(view,tasks,positions,Vector3.ZERO,1,"")
	check(view==before,"recommendation does not alter authoritative tasks, holds or supplies")
	var story=model_for("D1-02").public_view()
	check(Focus.choose(story,[task("question","aunt"),task("enter","threshold")],{"aunt":Vector3(20,0,0),"threshold":Vector3.ZERO},Vector3.ZERO,1,"").id=="question","narrative/trust tasks preserve authored ordering")
	view=model_for("D4-02").public_view(); view.five_day.done.route=true
	check(Focus.choose(view,Rules.tasks(view),{},Vector3.ZERO,1,"").id=="order","free same-day stock is reserved before shopping trip")
	view.five_day.done.order=true
	check(Focus.choose(view,Rules.tasks(view),{"restaurant":Vector3(30,0,0),"shop":Vector3(20,0,0),"parcel_desk":Vector3.ONE},Vector3.ZERO,1,"").id=="pickup","shopping follows nearby stock pickup after reservation")
	check(Focus.choose(view,[],{},Vector3.ZERO,1,"").is_empty(),"empty work list has no fabricated target")
	var at_work=view.duplicate(true)
	for key in ["pickup","food","water"]: at_work.five_day.done[key]=true
	var competing=[task("board_bath","window"),task("cameras","console")]
	var points={"window":Vector3(7,0,0),"console":Vector3.ZERO}
	check(Focus.choose(at_work,competing,points,Vector3.ZERO,1,"console").id=="board_bath","a nearby monitor cannot interrupt the current screen pass")
	at_work.five_day.holds.board_bath={"actor":2}
	check(Focus.choose(at_work,competing,points,Vector3.ZERO,1,"").id=="cameras","do not compete for the last fitting while another resident works")
	const Protection=preload("res://scripts/campaign/five_day_boarding.gd")
	check(not Protection.sealed_window(at_work,"bath_window"),"unworked window retains normal door input")
	var pane=Rules.find_task(at_work,"board_bath")
	var latch=Rules.find_task(at_work,"board_latch")
	at_work.flags.bath_window_open=true
	at_work.flags.garden_door_left_open=true
	check(Rules.action_words(at_work,pane)=="合上二楼卫生间外窗" and Rules.action_words(at_work,latch)=="合上后门","open leaves get simple close actions before fitting")
	at_work.flags.bath_window_open=false
	at_work.flags.garden_door_left_open=false
	check(Rules.action_words(at_work,pane)=="封住二楼卫生间外窗" and Rules.action_words(at_work,latch)=="扣紧后门锁片","closed leaves offer the physical fitting")
	check(Rules.procedural_history({"speaker":"最后采购与设备演练","text":"强化后门玻璃旁锁扣防护"}),"old saves do not speak retired task headings")
	at_work.five_day.world.preparation={"boarding":{"bath":true}}
	check(Protection.sealed_window(at_work,"bath_window") and not Protection.sealed_window(at_work,"interior_Door_005"),"only the sealed leaf loses its normal interaction")
	for event in Rules.catalog():
		view=model_for(event).public_view()
		check(Rules.objective(view,1)==Rules.instruction(view,Rules.tasks(view),1),"HUD and full task sheet agree: "+event)
		var ids={}
		for row in Rules.current(view).tasks:
			check(not ids.has(row.id) and not row.station.is_empty(),"unique task and nonempty station: "+event+"/"+row.id)
			ids[row.id]=true
			var expected=.8 if event=="D3-05" and row.id in Workflow.INSPECTIONS else .9 if event=="D4-04" and row.id in ["patch_back","patch_side"] else 0.0
			check(is_equal_approx(Workflow.inspection_seconds(view,row.id),expected),"observation simplification is scoped: "+event+"/"+row.id)
	model=model_for("D4-04"); model.data.five_day.world={"night":{"broken":false,"glass_fixed":false},"window":{"broken":false,"boarded":false}}
	for key in ["back","side"]:
		var id="patch_"+key
		check(Rules.find_task(model.data,id).mode=="interact","intact panel requires inspection instead of held fake repair: "+key)
		var world_key="night" if key=="back" else "window"
		model.data.five_day.world[world_key].broken=true
		check(Rules.find_task(model.data,id).mode=="hold" and Workflow.inspection_seconds(model.data,id)==0,"real damage retains held repair: "+key)
		model.data.five_day.world[world_key]["glass_fixed" if key=="back" else "boarded"]=true
		check(not Workflow.patch_needed(model.data,key),"previously repaired panel remains an inspection: "+key)
	check(Rules.catalog()["D4-04"].tasks.filter(func(row): return row.id=="patch_side")[0].mode=="hold","dynamic task projection does not rewrite authored catalogue")
	var ctx=Context.new(); ctx.model=model
	var recovery=Recovery.new(); recovery.c=ctx
	var stock=int(model.data.supplies.parts)
	recovery.effect("patch_back"); recovery.effect("patch_side")
	check(int(model.data.supplies.parts)==stock,"intact inspections consume no materials")
	model.data.five_day.world.night.glass_fixed=false; recovery.effect("patch_back")
	check(int(model.data.supplies.parts)==stock-1 and model.data.five_day.world.night.glass_fixed,"actual back repair spends exactly one part and fixes damage")
	recovery.effect("patch_back")
	check(int(model.data.supplies.parts)==stock-1,"repeated repaired result cannot charge a second part")
	model.data.five_day.done={"signal":true,"close":true}; model.data.five_day.world.window.boarded=false; model.data.five_day.world.window.broken=true
	check(not Rules.act(model,"D4-04","patch_side",{"id":1,"station":"side_window"}).ok,"damaged patch cannot bypass held work")
	model.data.five_day.world.window.boarded=true
	check(Rules.act(model,"D4-04","patch_side",{"id":1,"station":"side_window"}).ok,"intact inspection has no redundant hold prerequisite")
	var old=model_for("D4-04")
	var night={"five_day":{"event":"D4-04","world":{"lure":{"pilot":1}}}}
	var entrance={"garage_shutter":Vector3.ZERO,"spider_lure":Vector3.RIGHT*20}
	for leg in ["distance","signal"]:
		var jobs=[task("close","garage_shutter"),task(leg,"spider_lure")]
		check(Focus.choose(night,jobs,entrance,Vector3.ZERO,1,"garage_shutter").id==leg,"pilot follows the moving camera through "+leg)
		check(Focus.choose(night,jobs,entrance,entrance.spider_lure,2,"spider_lure").id=="close","free partner can seal doors during "+leg)
	for id in ["bot","handoff","outside","distance","signal"]:
		var link=Rules.find_task(old.data,id)
		check(Rules.guide_station(old.data.five_day,link)=="phone" and link.station!="phone","guide the night operator to the handset without rewriting physical station: "+id)
	for id in ["close","repair_shutter","repair_inner"]:
		var door=Rules.find_task(old.data,id)
		check(Rules.guide_station(old.data.five_day,door)==door.station,"post-loss recovery keeps its walking target: "+id)
	var practice=model_for("D4-02")
	check(Rules.find_task(practice.data,"fetch").is_empty(),"no daytime collection task")
	check(Rules.guide_station(practice.data.five_day,Rules.find_task(practice.data,"lure"))=="spider_lure","daytime practice keeps its garage route")
	old.data.five_day.world={"actors":{},"cargo":{},"serial":0,"window":{"broken":false,"boarded":false}}
	old.data.five_day.holds.patch_side={"actor":1,"station":"side_window","progress":1.2}
	var save_path="user://qa-workflow-hold-migration.json"
	check(old.save_game(save_path),"previous partial intact-panel hold remains a valid saved state")
	var loaded=State.new()
	check(loaded.load_game(save_path) and is_equal_approx(float(loaded.data.get("five_day",{}).get("holds",{}).get("patch_side",{}).get("progress",0)),1.2),"actual disk loader preserves previous hold without losing campaign")
	check(Rules.find_task(loaded.data,"patch_side").mode=="interact","loaded intact panel uses inspection while preserving old progress data")
	# Production notebook and HUD share the same local focus, including stale
	# task pins. Explicit map landmarks without an event remain untouched.
	var runtime=Runtime.new(); root.add_child(runtime)
	var pawn=Pawn.new(); runtime.add_child(pawn); runtime.local_player=pawn
	var chapter=Chapter.new(); chapter.game=runtime; chapter.handbook.c=chapter; chapter.five_day.c=chapter
	chapter.five_day.preparation.surveillance.c=chapter
	chapter.phone_power=preload("res://scripts/campaign/phone_power.gd").new(); chapter.phone_power.c=chapter; chapter.add_child(chapter.phone_power)
	chapter.public=model_for("D3-05").public_view(); chapter.public.five_day.done.materials=true
	positions={"five_frame_front":Vector3(20,0,0),"five_frame_back":Vector3(1,0,0),"five_frame_shutter":Vector3(8,0,0),"five_frame_inner":Vector3(6,0,0)}
	for key in positions:
		var node=Node3D.new(); runtime.add_child(node); node.position=positions[key]; chapter.targets[key]=node
	check(chapter.handbook.unscoped_destination()=="five_frame_back" and chapter.goal_text().contains("后门框"),"actual notebook marker and objective agree on local back-door work")
	chapter.handbook.tracked_place="five_frame_front"; chapter.handbook.tracked_event="D3-05"
	check(chapter.handbook.unscoped_destination()=="five_frame_front" and chapter.goal_text().contains("前门框"),"explicit active-task tracking overrides recommendation in marker and HUD")
	for key in ["front_check","front_fit","front_test","front"]: chapter.public.five_day.done[key]=true
	check(chapter.handbook.unscoped_destination()!="five_frame_front" and chapter.handbook.tracked_place.is_empty(),"completed station pin clears within the same event")
	chapter.handbook.tracked_place="five_frame_front"; chapter.handbook.tracked_event=""
	check(chapter.handbook.unscoped_destination()=="five_frame_front","manually chosen map landmark survives task completion")
	chapter.handbook.tracked_place=""
	var relatch=chapter.public.five_day
	relatch.world={"reinforcement":{"doors":{}}}
	for id in Workflow.DOOR_KEYS:
		for suffix in ["_check","_fit","_test",""]: relatch.done[id+suffix]=true
		relatch.world.reinforcement.doors[id]={"locked":true}
	relatch.done.weakness=true; relatch.done.release=true
	chapter.five_day.interaction.setup(chapter.five_day)
	var sleep_job=Rules.find_task(chapter.public,"rest")
	for id in Workflow.DOOR_KEYS:
		relatch.world.reinforcement.doors[id].locked=false
		check(chapter.handbook.unscoped_destination()==Workflow.DOORS[id] and Workflow.CLOSE[id] in chapter.goal_text(),"return to the working handle, not the completed installation: "+id)
		check(chapter.five_day.interaction.primary("bed").is_empty() and Workflow.work_progress(chapter.public).is_empty(),"no wrong bed action or reinstall gauge: "+id)
		check(sleep_job.station=="bed" and Rules.field_action(chapter.public,sleep_job)==chapter.goal_text(),"HUD and phone agree without changing the actual sleep station")
		relatch.world.reinforcement.doors[id].locked=true
	check(chapter.handbook.unscoped_destination()=="bed" and chapter.five_day.interaction.primary("bed").get("id","")=="rest","last spring releases the bed, no second installation or manual refresh")
	chapter.public=model_for("D4-02").public_view(); chapter.public.five_day.done.route=true
	check(chapter.handbook.unscoped_destination()=="" and chapter.goal_text().contains("在手机首页免费预约应急设备"),"phone reservation is shown in HUD without pointing at community landline")
	var work=chapter.public.five_day
	for id in ["order","pickup","food","water","board_east"]: work.done[id]=true
	check(chapter.five_day.tasks_for("").is_empty() and chapter.five_day.tasks_for("five_board_east").is_empty(),"no physical prompt on empty aim or finished work")
	var north=chapter.five_day.tasks_for("five_board_north")
	check(north==Rules.tasks(chapter.public,"five_board_north") and north.size()==1 and north[0].title.contains("2 扇"),"physical and notebook tasks share the current linked-blind count")
	for spec in [["five_board_east",2],["five_board_north",5],["five_board_entry_side",8],["five_board_south",1]]:
		var node=Node3D.new(); runtime.add_child(node); node.position.x=spec[1]; chapter.targets[spec[0]]=node
	chapter.handbook.tracked_place="five_board_north"; chapter.handbook.tracked_event="D4-02"
	check(chapter.task_focus.current(chapter)==north[0],"an exact pin keeps the live linked-blind title and hold time")
	chapter.handbook.tracked_place="five_board_east"
	work.holds.board_north={"actor":2,"progress":1}
	check(chapter.handbook.unscoped_destination()=="five_board_entry_side" and chapter.task_focus.current(chapter).id=="board_entry_side","completed floor point skips occupied neighbour and nearer off-floor work")
	work.done.board_entry_side=true
	var remaining=chapter.five_day.tasks_for("five_board_north")
	check(remaining==Rules.tasks(chapter.public,"five_board_north") and remaining.size()==1 and remaining!=north,"same-frame progress updates the targeted row without mutating its previous result")
	check(chapter.handbook.unscoped_destination()=="five_board_south" and chapter.handbook.tracked_place.is_empty(),"no free work on selected floor releases it without stealing another player's job")
	chapter.handbook.tracked_place="five_board_east"; chapter.handbook.tracked_event=""
	check(chapter.handbook.unscoped_destination()=="five_board_east","ordinary map landmark is not converted into construction tracking")
	# The reserve follows the alarm even without opening a single feed.
	chapter.handbook.tracked_place=""
	work.done={"route":true,"order":true,"pickup":true,"food":true,"water":true,"cameras":true,"power":true,"windows":true}
	for id in Workflow.FRONT+Workflow.ROOMS+["board_west_front"]: work.done[id]=true
	work.world.preparation={"backup_connected":true}
	check(chapter.goal_text()=="测试楼下警报器 3 秒","alarm remains actionable")
	work.done.alarm=true
	check(chapter.goal_text().contains("过夜物资"),"go straight to the supply box")
	# One adapter spans multiple days. A lookup must not freeze the current
	# physical target when a gate closes or the lift returns.
	var world=chapter.five_day
	chapter.public=model_for("D3-04").public_view()
	check(world.physical_key("compound_gate")=="five_camp_gate","gate starts on the shared control")
	chapter.public.five_day.done.close=true
	check(world.physical_key("compound_gate")=="five_camp_latch","closed gate points at its latch immediately")
	chapter.public=model_for("D5-03").public_view()
	check(world.physical_key("gate_breaker")=="five_gate_breaker","power at the metro gate")
	check(world.physical_key("gate_crank")=="five_gate_crank","manual drive on the same gate")
	check(world.physical_key("hatch")=="five_hatch","return to bathroom hatch")
	check(world.physical_key("compound_gate")=="five_camp_gate" and world.physical_key("unmapped")=="unmapped","event overrides expire without changing unrelated keys")
	chapter.free(); runtime.queue_free(); await process_frame
	FileAccess.open(output.path_join("rules.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failures":failures,"details":checks,"scope":"Local work recommendation, authoritative task modes/material effects, all 236 authored task scopes, actual notebook/objective integration. Not a scene playthrough."},"\t"))
	print("TASK_WORKFLOW_RESULT ",checks.size()," checks; ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

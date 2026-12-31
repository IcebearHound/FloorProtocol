extends SceneTree
## Isolated rule/fixture cases for the short route. The continuous route
## still exercises every shutter, lock, optional drill and upstairs sight.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Plan=preload("res://scripts/campaign/house_priority.gd")
const Screens=preload("res://scripts/campaign/five_day_boarding.gd")
const Case=preload("res://scripts/campaign/five_day_reserve.gd")
const Run=preload("res://scripts/campaign/last_supply_run.gd")
const Flow=preload("res://scripts/campaign/five_day_workflow.gd")
var count=0
var bad=[]

class Context extends RefCounted:
	var model

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	count+=1
	if not ok:
		bad.append(label)
		push_error(label)

func sample(event: String):
	var m=State.new()
	m.begin(261025)
	Rules.enter(m,event)
	m.data.five_day.world={}
	return m

func allowed(m,key: String) -> bool:
	return Rules.available(m.data,Rules.find_task(m.data,key))

func door_jig():
	var m=sample("D3-05")
	var f=m.data.five_day
	f.done.materials=true
	check(not allowed(m,"front_fit") and allowed(m,"front_check"),"first door requires real inspection")
	f.done.front_fit=true
	check(not allowed(m,"back_fit"),"no jig until latch actually catches")
	f.done.front=true
	check(allowed(m,"back_fit") and not Rules.find_task(m.data,"back_check").required,"fitted jig carries forward the survey")
	Rules.apply_effects(m,"D3-05","back_fit",{"id":1})
	check(f.done.has("back_check") and not f.done.has("back_test") and not allowed(m,"weakness"),"survey cannot produce lock or photos")

func screens():
	for bank in [Flow.FRONT,Flow.ROOMS]:
		var c=Context.new()
		c.model=sample("D4-02")
		var m=c.model
		var f=m.data.five_day
		var assembly=Screens.new()
		assembly.c=c
		var prep={"board_kits":10,"boarding":{}}
		f.world.preparation=prep
		f.done={"route":true,"order":true,"pickup":true,"food":true,"water":true}
		assembly.effect("board_west_front")
		check(not allowed(m,"windows") and not assembly.guard("windows").is_empty(),"single witness cannot seal a floor")
		# Legacy stock: a single linked screen was already fastened.
		prep.boarding[bank[0].trim_prefix("board_")]=true
		prep.board_kits-=1
		f.done[bank[0]]=true
		check(Flow.count_left(f,bank[1])==2 and not allowed(m,"windows"),"partial bank not silently promoted")
		assembly.effect(bank[1])
		assembly.effect(bank[2])
		check(prep.board_kits==6 and prep.boarding.size()==4 and allowed(m,"windows") and assembly.guard("windows").is_empty(),"west and one full circuit, stale repeat costs nothing")
		var spare=Flow.FRONT[0] if bank==Flow.ROOMS else Flow.ROOMS[0]
		check(not Rules.find_task(m.data,spare).required and allowed(m,spare),"second circuit stays voluntary")
		f.done.merge({"windows":true,"power":true,"cameras":true,"alarm":true})
		check(Rules.find_task(m.data,"fetch").is_empty(),"battery transport is not a story task")
		check(allowed(m,"cache") and allowed(m,"lure") and not f.done.has("lure"),"route recording stays voluntary")
		var cache=Rules.find_task(m.data,"cache")
		check(Rules.guide_station(f,cache)=="bath_storage","the reserve is at the box without a live viewing receipt")
		f.done.cache=true
		check(allowed(m,"rest"),"no shift, cell or rehearsal before sleep")
		f.done.rest=true
		check(Rules.complete(m.data),"day ends without optional activities")
		for step in Screens.TASKS: assembly.effect("board_"+step)
		check(prep.board_kits==0 and prep.boarding.size()==10,"all ten original fittings remain possible")

func dispatch():
	for crew in range(1,9):
		var m=sample("D4-02")
		var f=m.data.five_day
		var owner="a".repeat(64)
		var resident=State.Accounts.ensure(m.data,owner)
		resident.cents=537
		m.begin_wallet(owner)
		f.done={"route":true,"order":true}
		f.world.hospital_visit={"donated":crew%2==0}
		m.data.supplies.bread=0
		m.data.supplies.water=0
		var gift=Run.reserve_case(m.data,crew)
		var slip=Run.quote(m.data,"desk",crew,int(m.data.funds))
		var stamp=Plan.desk_turn(f,slip)
		var cost=(2*crew-gift)*9+crew*4
		check(slip.total==cost and slip.paid==5 and slip.credit==cost-5,"reserved bread never billed: "+str(crew))
		check(not Run.checkout(m,"desk",crew,1).is_empty() and m.data.supplies.bread==2*crew-gift and m.data.supplies.water==2*crew,"one short trip: "+str(crew))
		check(Plan.desk_turn(f,slip)!=stamp and Run.checkout(m,"desk",crew,2).is_empty(),"duplicate counter presentation cannot pay again: "+str(crew))
		Run.collect_case(m.data,crew)
		m.settle_wallet()
		check(resident.cents==37 and resident.ledger.size()==1 and m.data.supplies.bread==2*crew and f.done.has("food") and f.done.has("water"),"free handoff and one personal ledger debit: "+str(crew))

func key_case() -> Dictionary:
	return {"event":"D4-02","done":{"pickup":true},"doors":{"back":{"damage":"temporary_board"}},"world":{
		"preparation":{"stock_received":true,"boarding":{"west_front":true,"latch":true,"release":true},
			"alarm_tested":true,"backup_connected":true,"backup_seconds":600.},
		"night":{"broken":true,"glass_fixed":true},"intrusion":{},
		"reserve":{"goods":{"bread":2,"water":2},"gear":{},"radio_cell":false}}}

func priority_copy():
	var f=key_case()
	var view={"five_day":f}
	check(Plan.issued(f) and "未使用" in Plan.seal_title(f) and "备用电源" in Plan.seal_notes(f),"one unused service key after pickup")
	var labels={"garden_door_left":"加强后门","pantry":"加强监控","five_lower_stock":"加强储备箱","five_fixed_alarm":"加强警报器"}
	var details={"rear":["后门","车库"],"lens":["6 秒","90 秒"],"store":["2 份","4 秒"],"siren":["35%","北巷"]}
	var previous=""
	for station in labels:
		var offer=Plan.offer(null,view,station)
		check(offer.hint=="[ R ] "+labels[station],"action only, including when switching: "+station)
		check(Plan.turn_key(f,station,offer.turn),"apply displayed offer: "+station)
		var choice=f.world.preparation.priority
		check(labels[station] in Plan.seal_title(f) and Plan.SEAL_LOCATIONS[choice] in Plan.seal_notes(f),"bag follows the chosen socket: "+station)
		var feedback=Plan.notice(choice,previous)
		check(labels[station] in feedback and details[choice][0] in feedback and details[choice][1] in feedback,"benefit and cost in confirmation: "+station)
		check(Plan.offer(null,view,station).hint=="[ R ] 取消加强","active fixture offers cancellation: "+station)
		previous=choice
	check("取消" in Plan.notice(previous,previous),"cancellation does not advertise a new benefit")
	var restored=f.duplicate(true)
	restored.done={}
	for event in ["D4-03","D4-04"]:
		restored.event=event
		check(Plan.issued(restored) and "已加强警报器" in Plan.seal_title(restored) and "按 R" not in Plan.seal_notes(restored),"restored night key has no change prompt: "+event)
	restored.event="D5-01"
	check(not Plan.issued(restored),"key retires with the sockets")
	check(Rules.guide_station(f,{"id":"cache","station":"bath_storage"})=="bath_storage","the reserve never requires looking at a camera")

func priority():
	check(Plan.valid({}) and not Plan.valid({"priority":"bogus"}) and not Plan.valid({"priority_rev":1.5}),"legacy accepted; malformed seat rejected")
	var f=key_case()
	var s=f.world.preparation
	var turn=Plan.key_turn(s)
	s.boarding.latch=false
	check(not Plan.turn_key(f,"garden_door_left",turn),"cannot fit a missing keeper")
	check(Plan.turn_key(f,"pantry",turn) and not Plan.turn_key(f,"five_fixed_alarm",turn) and s.priority=="lens","only one simultaneous move wins")
	check(Plan.turn_key(f,"five_lower_stock",Plan.key_turn(s)) and s.backup_seconds==600. and f.world.reserve.goods.water==2,"moving before bed spends nothing")
	check(Plan.turn_key(f,"five_lower_stock",Plan.key_turn(s)) and s.priority=="","key can be taken back")
	s.sleep={"event":"D4-02"}
	check(not Plan.turn_key(f,"pantry",Plan.key_turn(s)),"sleep locks choice")
	f.event="D4-03"
	Plan.settle(f)
	check(not f.world.night.glass_fixed and f.world.intrusion.rear_loose and Plan.shutter_delay(f,16.)==16.,"loose rear adds real repair, covered shutter holds")
	for station in Plan.SITES:
		f=key_case()
		s=f.world.preparation
		check(Plan.turn_key(f,station,Plan.key_turn(s)),"install: "+station)
		f.event="D4-03"
		Plan.settle(f)
		var restored=JSON.parse_string(JSON.stringify(f))
		var before=restored.duplicate(true)
		Plan.settle(restored)
		check(restored==before and Plan.valid(restored.world.preparation) and Case.valid(restored.world.reserve),"save/reload does not repeat settlement: "+station)
		check(s.backup_seconds==(510. if station=="pantry" else 600.),"only the lens spends power: "+station)
		check(Plan.flank_after(f)==(2 if station=="five_fixed_alarm" else 4),"outer flanks answer the PA: "+station)
		check(f.world.reserve.goods.bread==(4 if station=="five_lower_stock" else 2) and f.world.reserve.goods.water==f.world.reserve.goods.bread and Plan.shutter_delay(f,16.)==(12. if station=="five_lower_stock" else 16.),"rations traded for shutter time: "+station)
		s.boarding.release=false
		check(Plan.shutter_delay(f,16.)==(9. if station=="five_lower_stock" else 13.),"missing lock hood stacks with rations: "+station)

func recovery():
	for room in Flow.TRACES:
		var m=sample("D4-04")
		var f=m.data.five_day
		f.done={"close":true,"signal":true,"repair_shutter":true,"repair_inner":true,"sweep_lower":true}
		check(not allowed(m,"repair"),"must follow prints upstairs")
		f.done[room]=true
		check(allowed(m,"repair") and not Rules.find_task(m.data,"patch_side").required,"one real bedroom, intact board skipped: "+room)
		f.world.night={"broken":true,"glass_fixed":false}
		check(not allowed(m,"repair") and Rules.find_task(m.data,"patch_back").required,"broken window is not a cosmetic choice")
		f.world.night.glass_fixed=true
		f.world.window={"broken":true,"boarded":false}
		check(not allowed(m,"repair") and Rules.find_task(m.data,"patch_side").required,"side window has its own state")
		f.world.window.boarded=true
		check(allowed(m,"repair") and Flow.work_progress(m.data).is_empty(),"clear after actual repairs")

func run():
	door_jig()
	screens()
	dispatch()
	priority_copy()
	priority()
	recovery()
	print("HOUSE_PRIORITY checks=",count," failed=",bad)
	quit(0 if bad.is_empty() else 1)

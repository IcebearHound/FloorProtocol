extends SceneTree
## In-memory custody regression. No player save, game world or network session.
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Ground=preload("res://scripts/ground_items.gd")

class Team:
	var active=true
	var game={"authority":true,"players":{}}
	var member_tokens={}
	var model={"wallet_actor":"","data":{}}

var host="a".repeat(64)
var guest="b".repeat(64)
var other="c".repeat(64)
var checks=0
var failed=0

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func sample():
	var c=Team.new()
	c.member_tokens={1:host,7:guest,8:other}
	c.model.data={"stage":"home","day":3,"revision":20,"members":{},"supplies":{},"phone_profiles":{},
		"five_day":{"event":"D3-05","items":{},"world":{}}}
	Physical.reconcile(c,1)
	return c

func _initialize():
	parcel_cameras()
	repair_kits()
	clinic_cargo()
	fuel_pack()
	var c=sample()
	var data=c.model.data
	var ledger=data.physical_items
	var floor_items=Ground.new()
	floor_items.game={"campaign":c}
	Physical.effect({"c":c},"D3-05","materials",1)
	data.five_day.items={"repair_stock":4}
	var row={"at":[1,0,1],"item":"repair_stock","region":"home"}
	check(floor_items.remove({"peer_id":1},row),"G removes one part from the host")
	ledger.ground={"1":row}; ledger.ground_serial=1
	check(floor_items.restore({"peer_id":7},row),"E credits the visiting player")
	ledger.ground.erase("1")
	check(ledger.bags[host].repair_stock==3 and ledger.bags[guest].repair_stock==1,"the four parts are split 3+1")
	data.members[guest]={"personal_inventory":{"equipped":"repair_stock"}}
	data.members[host]={"personal_inventory":{"equipped":"phone"}}
	data.phone_profiles[guest]={"bank_uses":1}
	var personal={"water":2,"powerbank":1}
	data.supplies.merge(personal)
	ledger.bags[guest].merge(personal)
	ledger.bags[other]["medical_card"]=1
	var interrupted=JSON.parse_string(JSON.stringify(data))
	c.member_tokens.erase(7)
	var returned=[]
	check(Physical.reclaim_story_items(c,returned),"departure releases the existing part")
	check(returned==[{"key":"repair_stock","count":1,"flow":"return"}],"the custody receipt excludes the offline peer's personal stock")
	check(ledger.bags[host].repair_stock==4 and not ledger.bags[guest].has("repair_stock"),"host can finish all four doors")
	check(data.members[guest].personal_inventory.equipped=="none" and data.members[host].personal_inventory.equipped=="phone","only the departed hand is cleared")
	check(ledger.bags[guest]=={"water":2,"powerbank":1,"repair_pliers":1,"flashlight":1} and data.phone_profiles[guest].bank_uses==1,"ordinary and personal property retained")
	check(Physical.owned(data,8).medical_card==1 and not Physical.owned(data,1).has("medical_card"),"online teammate keeps custody")
	check(not Physical.reclaim_story_items(c) and data.revision==21,"repeat is a no-op")
	c.model.data=JSON.parse_string(JSON.stringify(data))
	c.member_tokens[77]=guest
	Physical.reconcile(c,77)
	check(Physical.valid(c.model.data) and Physical.owned(c.model.data,77).get("repair_stock",0)==0,"reconnect cannot resurrect transferred parts")
	for door in ["front","back","shutter","inner"]:
		check(Physical.owned(c.model.data,1).repair_stock>0,"part ready: "+door)
		Physical.effect({"c":c},"D3-05",door+"_fit",1)
	check(Physical.owned(c.model.data,1).repair_stock==0,"four installations spend exactly four parts")

	# A pre-fix save or checkpoint still records the old peer ids.
	c.model.data=interrupted.duplicate(true)
	c.member_tokens={1:host,77:guest,7:other}
	check(not Physical.reclaim_story_items(c) and Physical.owned(c.model.data,77).repair_stock==1,"full lobby remaps by identity, not old id")
	c.model.data=interrupted.duplicate(true)
	c.member_tokens={1:host}
	check(Physical.reclaim_story_items(c) and Physical.owned(c.model.data,1).repair_stock==4 and Physical.owned(c.model.data,1).medical_card==1,"solo continue releases both offline bags")
	check(Physical.valid(c.model.data) and interrupted.physical_items.bags[guest].repair_stock==1,"save is valid and its checkpoint remains independent")

	# Reconnect with a new peer id while a single alarm is in flight.
	var air=sample()
	var world=air.model.data
	var store=world.physical_items
	store.hangars={}
	store.airlift={guest:{"at":[1,3,2],"phase":"manual","unit":Physical.AirPower.issue(store),"load":"fixed_alarm","pitch":0.,"yaw":0.}}
	air.member_tokens={1:host,77:guest}
	check(Physical.valid(JSON.parse_string(JSON.stringify(world))) and not Physical.reclaim_story_items(air),"returning pilot retains a valid loaded craft")
	check(Physical.custody_hint(world,1,"fixed_alarm","警报器").contains("无人机"),"a flying payload is not in a teammate's hands")
	check(Physical.grants(world,"D4-02/pickup").is_empty(),"camera supplement must not duplicate a flying alarm")
	air.member_tokens.erase(77)
	check(Physical.reclaim_story_items(air) and store.airlift[guest].load=="" and store.bags[host].fixed_alarm==1,"offline pilot returns only the payload")
	check(not Physical.reclaim_story_items(air) and store.airlift[guest].unit.id==1 and store.bags[host].fixed_alarm==1,"no duplicate and no aircraft transfer")

	c.model.data=interrupted
	interrupted.physical_items.erase("migrated")
	interrupted.five_day.items.merge({"plate_rubbing":true,"medical_kit":true,"blueprint":true})
	interrupted.five_day.world={"reserve":{"gear":{"medical_kit":true}}}
	interrupted.physical_items.ground["1"]={"at":[1,0,1],"item":"plate_rubbing","region":"home"}
	interrupted.spiderbot={"owned":true,"packed":true,"inventory_holder":guest}
	Physical.reclaim_story_items(c)
	var bag=Physical.owned(interrupted,1)
	check(bag.repair_stock==4 and bag.blueprint==1 and bag.spiderbot==1,"mixed save restores flag-only gear and remaps packed robot once")
	check(not bag.has("medical_kit") and not bag.has("plate_rubbing") and Physical.grants(interrupted,"D5-03/rubbing").is_empty(),"reserved and dropped gear are not reissued")
	interrupted.spiderbot.inventory_holder="ground"
	check(not Physical.reclaim_story_items(c) and not Physical.owned(interrupted,1).has("spiderbot"),"robot on the ground is not in a bag")

	c=sample()
	c.model.data.physical_items.bags[guest]["medical_record"]=1
	c.member_tokens={1:host}
	for stage in ["intake","facility"]:
		c.model.data.stage=stage
		check(not Physical.reclaim_story_items(c),"no changes after transition to "+stage)
	c.model.data.stage="home"; c.model.data.five_day.world={"evacuation":{"boarded":true}}
	check(not Physical.reclaim_story_items(c),"boarded passengers retain custody")
	c.model.data.five_day.world={}; c.game.authority=false
	check(not Physical.reclaim_story_items(c),"clients never mutate ownership")
	c.game.authority=true; c.member_tokens={8:other}
	check(not Physical.reclaim_story_items(c) and c.model.data.physical_items.bags[guest].medical_record==1,"incomplete bindings never take an item")
	print("QA_STORY_RECLAIM ",checks," checks; ",failed," failures")
	quit(0 if failed==0 else 1)

func parcel_cameras():
	var c=sample()
	var data=c.model.data
	data.five_day.event="D2-01"
	data.five_day.done={"receive":true}
	data.supplies.camera=2
	Physical.effect({"c":c},"D2-01","receive",7)
	data.members[guest]={"personal_inventory":{"equipped":"camera"}}
	check(not Physical.reclaim_story_items(c) and Physical.owned(data,7).camera==2,"online recipient keeps both cameras")
	check(Physical.custody_hint(data,1,"camera","摄像头").contains("队友") and Physical.custody_hint(data,7,"camera","摄像头").is_empty(),"each side sees its own next step at the mount")
	var checkpoint=JSON.stringify(data)
	c.member_tokens={1:host}
	var returned=[]
	check(Physical.reclaim_story_items(c,returned) and returned==[{"key":"camera","count":2,"flow":"return"}],"host can install both cameras when recipient leaves")
	check(data.supplies.camera==2 and data.members[guest].personal_inventory.equipped=="none","no second parcel or stale offline hand")
	c.member_tokens[77]=guest
	check(not Physical.reclaim_story_items(c) and Physical.owned(data,77).get("camera",0)==0,"returning under a new peer id does not duplicate cameras")
	for fitted in ["entry_camera","side_camera"]:
		c.model.data=JSON.parse_string(checkpoint)
		data=c.model.data
		data.five_day.done[fitted]=true
		data.supplies.camera=1
		Physical.reconcile(c,77)
		c.member_tokens.erase(77)
		check(Physical.reclaim_story_items(c) and Physical.owned(data,1).camera==1 and data.supplies.camera==1,"solo resume after fitting "+fitted+" reclaims only the remaining lens")
		c.member_tokens[77]=guest

	c.model.data=JSON.parse_string(checkpoint)
	data=c.model.data
	data.five_day.done.entry_camera=true
	c.member_tokens={1:host}
	check(Physical.reclaim_story_items(c) and Physical.owned(data,1).camera==1 and data.physical_items.bags[guest].camera==1,"personal spare remains with the offline owner")
	check(not Physical.reclaim_story_items(c) and data.members[guest].personal_inventory.equipped=="camera","spare remains equipped, repeated reclaim is a no-op")
	data.five_day.done.erase("entry_camera")
	data.physical_items.ground={"1":{"item":"camera","region":"home","at":[1,0,1]}}
	check(not Physical.reclaim_story_items(c),"a dropped unit is recoverable, not an excuse to take a spare")
	data.physical_items.bags[host].camera=0
	check(Physical.custody_hint(data,1,"camera","摄像头").contains("捡回"),"grounded camera takes priority over an absent owner")
	data.physical_items.bags[host].camera=1
	data.physical_items.erase("ground")
	data.five_day.done={"entry_camera":true,"side_camera":true}
	check(not Physical.reclaim_story_items(c),"glass work alone never claims a camera")
	data.five_day.done={}
	check(not Physical.reclaim_story_items(c),"before receiving the grey box, no private camera is taken")

	var air=sample()
	data=air.model.data
	data.five_day.event="D2-01"
	data.five_day.done={"receive":true,"side_camera":true}
	data.supplies.camera=0
	var ledger=data.physical_items
	ledger.hangars={}
	ledger.airlift={guest:{"at":[1,3,2],"phase":"manual","unit":Physical.AirPower.issue(ledger),"load":"camera","pitch":0.,"yaw":0.}}
	check(not Physical.reclaim_story_items(air) and Physical.custody_hint(data,1,"camera","摄像头").contains("卸货"),"online pilot unloads a regular camera, not mission freight")
	air.member_tokens.erase(7)
	check(Physical.reclaim_story_items(air) and ledger.airlift[guest].load=="" and data.supplies.camera==1 and ledger.bags[host].camera==1,"absent pilot returns one needed lens without the airframe")
	check(not Physical.reclaim_story_items(air) and Physical.valid(data),"camera return is stable and serializable")

func repair_kits():
	var c=sample()
	var data=c.model.data; var f=data.five_day; var ledger=data.physical_items
	data.day=4; f.event="D4-02"; f.done={"pickup":true,"route":true}
	f.world.reserve={"goods":{"parts":1}}
	ledger.bags[host].parts=1; ledger.bags[guest].parts=4; ledger.bags[other].parts=2
	data.supplies.parts=7
	data.members[guest]={"personal_inventory":{"equipped":"parts"}}
	Physical.record_parts(data,guest,3)
	var state=preload("res://scripts/campaign/campaign_state.gd").new()
	state.begin_five_day(413)
	state.data.physical_items=ledger
	check(not state.public_view().physical_items.has("repair_issues") and ledger.repair_issues[guest]==3,"host-only issue receipts do not enter the public view")
	ledger.repair_issues[guest]=7
	check(not Physical.valid(data),"reject forged oversized kit receipt")
	ledger.repair_issues[guest]=3
	check(not Physical.reclaim_story_items(c),"registered recipients retain kits even before their pawn spawns")
	c.member_tokens.erase(7)
	var returned=[]
	check(Physical.reclaim_story_items(c,returned) and returned==[{"key":"parts","count":2,"flow":"return"}],"two of the three issued kits close the real shortfall")
	check(ledger.bags[guest].parts==2 and data.members[guest].personal_inventory.equipped=="parts" and data.supplies.parts==7,"preserve private surplus, equipped remainder and shared total")
	check(Physical.valid(data) and not Physical.reclaim_story_items(c),"settled issue cannot repeat")
	c.member_tokens[71]=guest
	Physical.reconcile(c,71)
	check(Physical.owned(data,71).parts==2 and Physical.owned(data,1).parts==3,"reconnection binds the reduced bag")
	Physical.record_parts(data,guest,-1)
	c.member_tokens.erase(71); c.member_tokens.erase(8)
	check(not Physical.reclaim_story_items(c),"without a receipt collection cannot seize private kits")
	check(state.FiveDay.Run.quote(data,"water",1,0).goods.get("parts")==2,"old saves can buy the exact remaining deficit on credit")

	c=sample(); data=c.model.data; f=data.five_day; ledger=data.physical_items
	data.day=4; f.event="D4-04"; f.done={"repair_inner":true}
	f.world.reserve={"goods":{"parts":2}}
	ledger.bags[other].parts=4; data.supplies.parts=4
	c.member_tokens.erase(8); Physical.reconcile(c,1)
	data.checkpoint=data.duplicate(true)
	data.checkpoint.five_day.world.reserve.goods.parts=4
	ledger.hangars={}
	ledger.airlift={guest:{"at":[1,3,2],"phase":"manual","unit":Physical.AirPower.issue(ledger),"load":"parts","pitch":0.,"yaw":0.}}
	check(not Physical.reclaim_story_items(c),"the live drone still carries the last shutter part")
	c.member_tokens.erase(7)
	check(Physical.reclaim_story_items(c) and ledger.airlift[guest].load=="" and ledger.bags[host].parts==1 and data.supplies.parts==5,"an absent pilot returns only the real payload after sealing")
	check(ledger.bags[other].parts==4 and Physical.valid(data) and not Physical.reclaim_story_items(c),"no claim against an older absent resident or completed repairs")
	c.member_tokens[7]=guest; Physical.reconcile(c,7)
	ledger.bags[guest].parts=3; data.supplies.parts+=3
	f.world.window={"broken":true}
	c.member_tokens.erase(7)
	data.checkpoint.physical_items.bags[guest].parts="broken"
	check(not Physical.reclaim_story_items(c),"an unreadable checkpoint cannot authorize movement of a private stack")
	Physical.record_parts(data,guest,1)
	check(Physical.reclaim_story_items(c) and ledger.bags[guest].parts==2,"the explicit case withdrawal covers only the actually broken side window")

func clinic_cargo():
	for state in ["carried","crate_loaded","delivered"]:
		var c=sample(); var data=c.model.data; var ledger=data.physical_items
		data.five_day.event="D3-02"
		data.five_day.world.clinic={"collected":true,"crate_loaded":state=="crate_loaded","delivered":state=="delivered"}
		ledger.ground={"1":{"region":"home","item":"clinic_crate","at":[1,0,1]},"2":{"region":"home","item":"water","at":[2,0,1]}}
		ledger.ground_serial=2
		if state!="carried":
			ledger.bags[guest].clinic_crate=1
			data.members[guest]={"personal_inventory":{"equipped":"clinic_crate"}}
		check(Physical.reclaim_story_items(c)==(state!="carried"),"only a sealed trolley or signed delivery retires loose duplicates")
		check(ledger.ground.has("2") and ledger.ground.has("1")==(state=="carried") and ledger.ground_serial==(2 if state=="carried" else 3),"ground revision and unrelated loot survive clinic migration")
		if state!="carried": check(ledger.bags[guest].clinic_crate==0 and data.members[guest].personal_inventory.equipped=="none","no duplicate crate in the returning resident's hand")
		check(not Physical.reclaim_story_items(c),"clinic cargo cleanup is idempotent")

func fuel_pack():
	for collected in [false,true]:
		var old=sample(); var restored=old.model.data
		var f=restored.five_day
		f.event="D2-03"; f.done={"isolate":true}
		f.world={"fuel":{"collected":collected},"reserve":{"gear":{"portable_power":true}}}
		f.items={"tester":true,"portable_power":true,"strap":true}
		var original=restored.physical_items.bags.duplicate(true)
		Physical.reconcile(old,7); Physical.reconcile(old,1)
		check(f.done.has("power")==collected and restored.physical_items.bags==original,"only an actual empty fuel tray restores the pickup; no kit reissued")
		check(Physical.custody_hint(restored,1,"portable_power","电源").contains("储备箱"),"the charge station points back to the early deposit")
		f.world.reserve.gear.erase("portable_power")
		restored.physical_items.bags[guest].portable_power=1
		check(Physical.custody_hint(restored,1,"portable_power","电源").contains("队友"),"the early deposit hint follows the actual withdrawal")
	for step in ["power","isolate","module","ground"]:
		var c=sample()
		var data=c.model.data
		data.five_day.event="D2-03" if step=="power" else "D2-04"
		data.five_day.done={step:true} if step!="ground" else {}
		data.five_day.items={"tester":true,"portable_power":true,"strap":true}
		data.physical_items.erase("migrated")
		if step=="ground": data.physical_items.ground={"1":{"item":"alley_module","region":"home","at":[1,0,1]}}
		Physical.reconcile(c,1)
		Physical.reconcile(c,1)
		check(Physical.owned(data,1).get("alley_module",0)==int(step in ["power","isolate"]),"legacy fuel pack restores exactly one unused spare, never a spent or loose part: "+step)

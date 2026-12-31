extends SceneTree
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=State.FiveDay
const Tape=Rules.Tape
var failures=[]
var checks=0

class RadioWorld extends RefCounted:
	var refuge_radio=preload("res://scripts/campaign/five_day_refuge_radio.gd").new()
	func enabled() -> bool: return true

func receiver_priority(data: Dictionary,active: bool):
	var items=preload("res://scripts/campaign/physical_items.gd")
	var world=RadioWorld.new()
	var view=data.duplicate(true)
	view.stage="home"; view.flags.radio_location="bathroom"
	view.five_day.world.reserve={"radio_cell":true}
	var context={"public":view,"five_day":world,"Layout":preload("res://scripts/campaign/neighborhood_layout.gd"),"Domestic":preload("res://scripts/campaign/domestic.gd")}
	world.refuge_radio.c={"Domestic":context.Domestic}
	verify(world.refuge_radio.ringing(view)==active,"call status uses the live lead and the actual cell")
	var expected=[] if active or view.five_day.event=="D5-05" else ["radio","pack"]
	verify(items.legacy_action(context,"pipe")==expected,"household packing yields to the real call in "+view.five_day.event)
	view.flags.radio_location="packed"
	verify(not world.refuge_radio.ringing(view) and items.legacy_action(context,"pipe")==["radio","place"],"a moved radio can only be placed, not answered remotely")

func verify(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); push_error(label)

func _initialize(): call_deferred("run")

func new_story():
	var m=State.new()
	m.begin(261212)
	return m

func charging():
	var m=new_story()
	var power=preload("res://scripts/campaign/phone_power.gd").new()
	power.c={"model":m,"member_tokens":{1:"qa-one",2:"qa-two"},"map_kind":"home","public":m.data,"targets":{"charger_1":true}}
	var phone=power.ensure(1)
	verify(phone.level==64 and power.ensure(2).level==phone.level,"equal opening reserves")
	phone.level=12; phone.source="charger_1"
	power.advance(1,8)
	verify(is_equal_approx(phone.level,22.0),"mains delivers ten points during a quick stop")
	power.advance(1,100)
	verify(phone.level==100 and phone.source=="charger_1","no overcharge or automatic pickup")
	Rules.enter(m,"D4-03")
	phone.level=0; power.advance(1,10)
	verify(phone.level==0,"an unpowered night pad cannot recharge a dead phone")
	m.data.five_day.world={"preparation":{"backup_connected":true,"backup_seconds":90}}
	power.advance(1,40)
	verify(is_equal_approx(phone.level,10.0),"night backup remains current limited")
	power.free()

func wiring():
	var Slip=preload("res://scripts/campaign/operator_roll.gd")
	var Radio=preload("res://scripts/campaign/five_day_refuge_radio.gd")
	for when in ["D5-05","D5-07"]:
		var m=new_story()
		for action in [["D1-02","sms"],["D2-01","station"],["D5-01","broadcast"]]:
			Rules.apply_effects(m,action[0],action[1],{})
		Rules.enter(m,"D5-05")
		var f=m.data.five_day
		f.world={}
		f.world.refuge_radio={"started":0.,"announced":false,"receipts":{},"fragments":3}
		f.done.wire=true
		var source=Tape.channel(f,"carrier")
		var other="A" if source=="B" else "B"
		verify(not Tape.at_receiver(m.data),"three overheard calls are not a verified station")
		if when=="D5-05":
			Rules.apply_effects(m,"D5-05","radio",{})
			var phone={"level":12.}
			verify(Tape.restore(m,phone,"carrier",other).is_empty() and not Tape.rescued(f),"an incorrect sealed take alone is not a bridge")
		else:
			Rules.record_refuge_correction(m)
			Rules.enter(m,"D5-06")
			verify(not Tape.link(m,"carrier",source).is_empty() and f.grace==5.,"cannot splice through the struggle")
			Rules.enter(m,"D5-07")
			verify(not Tape.at_receiver(m.data),"do not interrupt first aid")
			f.done.record=true
		var old=f.get("night_line",{}).duplicate()
		verify(Tape.at_receiver(m.data),"independent fifth-day lead "+when)
		receiver_priority(m.data,true)
		verify(not Tape.link(m,"canvas",Tape.channel(f,"canvas")).is_empty(),"cannot fabricate a hospital call")
		verify(not Tape.link(m,"carrier",other).is_empty() and Tape.bridges(f).is_empty(),"a wrong circuit is reversible")
		for lead in ["parcel","waybill"]:
			var take=Tape.channel(f,lead)
			verify(Tape.link(m,lead,take).is_empty() and not Tape.link(m,lead,take).is_empty(),"first patch wins "+lead)
		verify(not Tape.rescued(f) and Tape.link(m,"carrier",source).is_empty(),"empty channel closes the circuit")
		verify(Tape.rescued(f) and m.has_fact("line_brake") and old==f.get("night_line",{}),"sealed archive unmodified")
		receiver_priority(m.data,false)
		verify(Radio.valid(f.world.refuge_radio),"valid wire book")
		var forged=f.world.refuge_radio.duplicate(true); forged.links["outside"]="A"
		verify(not Radio.valid(forged),"invalid patch refused")
		if when=="D5-05":
			Rules.enter(m,"D5-06")
			verify(f.grace==10.,"brake available in time")
		else:
			verify(f.grace==5. and m.data.evidence.line_brake.text.contains("检修道"),"a late answer does not rewrite the hatch")
			verify(not m.has_fact("five_radio_standby") and not m.has_fact("line_carrier"),"no manufactured original recording")
		m.data.stage="intake"
		verify(Slip.pending(m.data),"an entirely physical connection still requires the red stroke")
		m.fact("line_verified","接待台","已划掉")
		Tape.register(m)
		verify(m.data.evidence.line_receipt.text.contains("职工车票") and not Slip.pending(m.data),"the relief operator actually leaves")

func run():
	charging()
	wiring()
	var old=new_story()
	verify(not old.data.five_day.has("night_line") and old.valid(old.data),"existing v2 campaigns have no mandatory archive")
	var profile={"level":50.0}
	verify(Tape.available(old.data).is_empty(),"no fabricated clues")
	verify(not Tape.restore(old,profile,"parcel","A").is_empty() and profile.level==50,"no access before SMS")
	var bad=old.data.duplicate(true)
	for v in [[],{"broken":"A"},{"parcel":"C"},{"carrier":true}]:
		bad.five_day.night_line=v
		verify(not old.valid(bad),"invalid recording rejected "+str(v))
	Rules.enter(old,"D5-06")
	for i in 24: Rules.tick(old,.25,[1])
	verify(old.data.five_day.pressure>0,"unassisted hatch starts pushing after five seconds")
	for n in [0,1,2,3,5]:
		var m=new_story(); var f=m.data.five_day
		var cells={"level":7.99}
		var i=0
		for pair in [["D1-02","sms"],["D2-01","station"],["D3-01","hospital"],["D4-01","camera"],["D5-05","radio"]]:
			var key=Tape.ROLLS.keys()[i]
			Rules.enter(m,pair[0])
			Rules.apply_effects(m,pair[0],pair[1],{})
			if i>=3:
				verify(key not in Tape.available(m.data),"one source alone insufficient")
				if i==3: Rules.apply_effects(m,"D4-01","callback",{})
				else: Rules.apply_effects(m,"D5-01","broadcast",{})
			var track=Tape.channel(f,key)
			if i==0:
				verify(not Tape.restore(m,cells,key,track).is_empty() and cells.level==7.99,"emergency charge preserved")
				cells.level=20.0
			if (i<4 and i>=maxi(0,n-1)) or (i==4 and n==0): track="B" if track=="A" else "A"
			verify(Tape.restore(m,cells,key,track).is_empty(),"eligible clip recovered "+key)
			verify(not Tape.restore(m,cells,key,"A").is_empty() and cells.level==20-(i+1)*3,"replay cannot debit or replace")
			verify(m.has_fact("line_"+key) and m.valid(m.data),"stored evidence valid "+key)
			i+=1
		verify(Tape.rescued(f)==(n>=3),"requires carrier and two matches")
		var file="user://qa-night-line.json"
		verify(m.save_game(file),"atomic archive write")
		var loaded=State.new()
		if not loaded.load_game(file): verify(false,"disk round trip"); continue
		verify(loaded.data.five_day.night_line==f.night_line and loaded.has_fact("line_carrier"),"tracks retained")
		Rules.enter(loaded,"D5-06")
		for tick in 24: Rules.tick(loaded,.25,[1])
		verify((loaded.data.five_day.pressure==0)==(n>=3),"time bought by receiver")
		for tick in 20: Rules.tick(loaded,.25,[1])
		verify(loaded.data.five_day.pressure>0,"assistance does not solve struggle")
		loaded.data.five_day.night_line.erase("parcel")
		cells.level=50
		verify(not Tape.restore(loaded,cells,"parcel","B").is_empty() and cells.level==50,"no retroactive edits after descent")
		m.data.five_day.branches.donation="donate"
		Tape.register(m)
		var receipt=m.data.evidence.line_receipt.text
		verify(receipt.contains("红线")== (n>=3),"SAFE-07 callback depends on reconstruction and cloth")
		Tape.register(m)
		verify(receipt==m.data.evidence.line_receipt.text,"registration is shared and idempotent")
		var final=preload("res://scripts/campaign/facility_closeout.gd").present(m.public_view())
		verify(final.postscript.contains("帆布")== (n>=3),"ending reflects archived choice on exit")
	print("NIGHT_LINE ",checks," checks ",failures)
	quit(0 if failures.is_empty() else 1)

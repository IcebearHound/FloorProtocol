extends SceneTree
## Host-side seam between admission, the two breakfast branches and the
## last train. No network, game scene, input or persistent save required.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Book=preload("res://scripts/campaign/replacement.gd")
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")
const Intake=preload("res://scripts/campaign/safe07_intake.gd")
const Guide=preload("res://scripts/campaign/safe07_field_guide.gd")
var failures=0

func check(ok: bool,why: String):
	if not ok:
		failures+=1
		push_error(why)

func party(count: int):
	var host=State.new()
	host.begin(931+count)
	host.data.members={}
	var profiles={}
	var peers={}
	for i in range(count,0,-1):
		var stable=str(i).repeat(64)
		peers[i]=stable
		profiles[stable]={"bed":i-1,"meal":true}
		host.data.members[stable]={"identity":{"name":"乘客"+str(i),"skin":Book.Cast.uniform((i-1)%4)}}
	host.data.safe07={"profiles":profiles}
	host.data.five_day.injury={"part":"前臂","token":peers[count],"actor":1}
	host.connected_members=peers
	host.transition("intake")
	return host

func platform(view: Dictionary,count: int):
	var state={"metro":{},"replacement":view.replacement,"wristbands":view.wristbands}
	var train={"game":{"state":state,"rng":RandomNumberGenerator.new()},"truth":{}}
	Pulse.create(train,view.wristbands.keys())
	var m=state.metro
	var samples=[]
	for i in range(1,count+1):
		var holder=Pulse.personal(state,i)
		check(holder.serial==view.wristbands[str(i)].serial,"ticket printed for the holder")
		check((holder.sample==m.reference)==(i==count),"only the duplicated resident has the red pulse")
		check(not samples.has(holder.sample),"unique personal print")
		samples.append(holder.sample)
	var genuine=0
	for passenger in m.actors:
		var copied=train.truth[passenger.id]
		passenger.sample=Pulse.sample(m,copied)
		check((passenger.sample==m.reference)==copied,"compare each passenger against the duplicated pulse")
		if not copied: genuine+=1
	check(genuine==1,"one nurse for every party size")
	m.erase("reference_serial")
	m.reference=[8,27,41,49,71,91]
	check(Pulse.personal(state,count).sample==m.reference and Pulse.target(m,state)==view.replacement.serial,"restore original print on old moving trains")

func reconnect(count: int):
	var host=party(count)
	var target=host.connected_members[count]
	var view=host.public_view()
	var card=view.replacement
	check(Book.valid(host.data) and card.name=="乘客"+str(count) and card.injured,"forearm, not actor ID, selects resident")
	check(card.serial=="S-"+str(host.data.code) and card.bed==count-1 and card.portion==12,"original serial and dinner place")
	check(not view.has("band_book") and not view.safe07.has("profiles"),"do not publish private books")
	check(not JSON.stringify([card,view.wristbands]).contains(target),"no reconnect material on paper")
	check(Tape.appearance({"public":view})==host.data.members[target].identity.skin,"operator sees the patient's face")
	check(Book.holder(view)==count and Book.likeness(view,"not-the-patient")==card.appearance,"same face on the moving runner and the small blue chair")
	platform(view,count)
	if count>1:
		var edited=host.data.duplicate(true)
		edited.band_book.rows[host.connected_members[1]].serial=card.serial
		check(not Book.valid(edited),"reject a second genuine wristband with the same serial")
	host.data=host.normalize_json(JSON.parse_string(JSON.stringify(host.data)))
	check(Book.valid(host.data),"JSON round trip")
	host.data.stage="morning"
	host.connected_members[count]="9".repeat(64)
	var observer=host.public_view()
	check(observer.replacement==card and observer.wristbands[str(count)].serial!=card.serial,"slot reuse cannot transfer the target")
	check(Book.holder(observer)==0 and Book.likeness(observer,"guest")==card.appearance,"no guest inherits the offline patient's close-up")
	check(Tape.appearance({"public":observer})==card.appearance,"offline resident still on film")
	host.connected_members.erase(count)
	host.connected_members[271]=target
	host.data.safe07.profiles[target].bed=0
	var restored=host.public_view()
	check(restored.wristbands["271"]==card and restored.replacement==card,"rejoin on another peer without rewriting last night's bed")
	check(Book.holder(restored)==271 and Book.personal(restored,271)==card,"same patient on the reissued arrival print")

func late_beds():
	var host=State.new()
	host.begin(944)
	var members={1:"1".repeat(64),91:"2".repeat(64)}
	host.connected_members=members
	var players={1:true,91:true}
	var ward=Intake.new()
	ward.c={"model":host,"member_tokens":members,"game":{"players":players,"roster":{}}}
	host.transition("intake")
	ward.migrate()
	ward.refresh_live()
	var resident=ward.profile(91)
	resident.register=true; resident.medical=true; resident.meal_taken=true; resident.meal=true
	var bed=resident.bed
	ward.ready[91]={"token":members[91],"bed":bed}
	ward.refresh_live()
	var original=host.public_view().wristbands["91"]
	members[7]="3".repeat(64); players[7]=true
	ward.refresh_live()
	check(resident.bed==bed and ward.profile(7).bed!=bed and host.public_view().wristbands["91"]==original,"a lower peer number cannot evict a resting resident or change their signed bed")
	# The lower-numbered guest comes back with a saved claim on the occupied
	# bed. Their care stays personal, but their old place is no longer free.
	members.erase(7); players.erase(7)
	ward.refresh_live()
	var returning="4".repeat(64)
	members[6]=returning; players[6]=true
	var diner=ward.profile(6)
	diner.bed=bed; diner.register=true
	ward.refresh_live()
	check(resident.bed==bed and diner.bed!=bed and diner.register and not diner.medical and Intake.valid(host.data),"reconnecting diners keep their own record, not another resident's bed")
	# The first projection after Continue has no live peer assignments.
	host.data.safe07.live={}
	diner.bed=-1
	ward.refresh_live()
	check(resident.bed==bed and ward.profile(6).bed!=bed and not ward.refresh_live(),"a lobby newcomer cannot take a saved bed on the first refresh")

func dinner_roll():
	var host=State.new()
	host.begin(944)
	var members={1:"1".repeat(64),2:"2".repeat(64)}
	host.connected_members=members
	var players={1:true,2:true}
	var ward=Intake.new()
	ward.c={"model":host,"member_tokens":members,"game":{"players":players,"roster":{}}}
	host.transition("intake")
	for field in ["register","medical","meal"]: host.data.flags[field]=true
	ward.migrate()
	ward.refresh_live()
	check(not host.flag("meal") and not ward.profile(1).meal_taken and not ward.profile(2).meal,"a legacy party receipt cannot feed two new wristbands")
	var first=ward.profile(1)
	first.meal_taken=true; first.meal=true
	ward.profile(2).meal_taken=true
	ward.refresh_live()
	host.act("intake","meal")
	check(not host.flag("meal") and not host.has_fact("meal"),"the old counter shortcut cannot complete the last bowl")
	host.data.flags.meal=true
	host.act("sleep")
	check(host.data.stage=="intake","even a stale team flag cannot bypass a full bowl")
	var guest=members[2]
	members.erase(2); players.erase(2)
	ward.refresh_live()
	check(ward.care_complete() and host.has_fact("meal"),"an offline diner does not hold the party")
	members[38]=guest; players[38]=true
	ward.refresh_live()
	var view=host.public_view()
	check(not ward.care_complete() and Guide.step(view,38,false).key=="safe_meal_table" and "1/2" in Guide.step(view,1,false).text,"a returning diner keeps the bowl, not the shared receipt")
	members[38]="3".repeat(64)
	ward.refresh_live()
	check(not ward.profile(38).meal_taken and not host.flag("meal") and ward.profile(1).meal,"a replacement cannot inherit the bowl or eat for the first resident")

func resume_ward(returning: bool):
	var host=State.new()
	host.begin(944)
	var members={1:"1".repeat(64)}
	host.connected_members=members
	var players={1:true}
	var ward=Intake.new()
	ward.c={"model":host,"member_tokens":members,"game":{"players":players,"roster":{}}}
	host.transition("intake")
	ward.migrate()
	var guest="2".repeat(64)
	if returning:
		# This diner left with a bowl. Their next peer ID will be different.
		members[3]=guest; players[3]=true
		var diner=ward.profile(3)
		diner.register=true; diner.medical=true; diner.meal_taken=true
		members.erase(3); players.erase(3)
	var resident=ward.profile(1)
	resident.register=true; resident.medical=true; resident.meal_taken=true; resident.meal=true
	resident.rested_sticks=true
	ward.refresh_live()
	var original=resident.duplicate(true)
	host.act("sleep")
	host.data.sleep_scene={"serial":0.,"started":0.,"duration":7.2,"nightmare":false,"safe07_points":{"1":[0.,0.,0.]}}
	var saved=JSON.stringify(host.data)
	members[27]=guest; players[27]=true
	ward.refresh_live()
	check(not ward.reopen_intake() and host.data.stage=="safe_night" and ward.care_complete(),"joining a live shot cannot restart admission")

	# Continue discards the shot; a guest can be in the lobby or arrive later.
	host.data=host.normalize_json(JSON.parse_string(saved))
	host.data.erase("sleep_scene")
	host.data.safe07.live={}
	if not returning:
		members.erase(27); players.erase(27)
		ward.refresh_live()
		check(not ward.reopen_intake() and host.data.stage=="safe_night","original party only renews bed consent")
		members[27]=guest; players[27]=true
	ward.refresh_live()
	check(ward.reopen_intake() and host.data.stage=="intake" and not ward.care_complete(),"an incomplete resident can use the counters again")
	check(not ward.reopen_intake() and host.data.checkpoint.stage=="intake" and not host.data.checkpoint.flags.meal,"reopen only once with current group flags")
	var view=host.public_view()
	check(Guide.step(view,27,false).key==("safe_meal_table" if returning else "register"),"the guest continues at their own unfinished step")
	check(ward.profile(1)==original and not view.safe07.has("profiles") and Book.holder(view)==1 and Intake.valid(host.data),"original resident keeps their own mark and private record")
	host.act("sleep")
	check(host.data.stage=="intake","a new guest cannot be skipped by the old group's completion flags")
	var joined=ward.profile(27)
	joined.register=true; joined.medical=true; joined.meal_taken=true; joined.meal=true
	ward.refresh_live()
	host.act("sleep")
	check(host.data.stage=="safe_night" and not ward.reopen_intake(),"both can settle after the guest finishes")
	host.act("wake")
	check(host.data.stage=="morning" and host.has_fact("morning_knock") and not ward.reopen_intake(),"one normal wake after a recovered admission")

func breakfast(left: bool):
	var host=party(3)
	var serial=Book.label(host.data)
	host.transition("safe_night")
	host.act("wake")
	check(Clock.text(host.data)=="08:20" and serial in host.data.evidence.morning_knock.text,"knock names the resident")
	host.data.clock=143.
	if left: host.act("morning","log",{"id":2})
	host.act("morning","list" if left else "withdraw",{"id":1})
	host.act("morning","withdraw" if left else "list",{"id":3})
	check(Clock.text(host.data)=="08:22" and serial in host.data.evidence.morning_list.text,"second visitor cannot rewrite the timestamp or number")
	check(host.has_fact("morning_bowl")==left and host.has_fact("morning_stub")!=left,"one mark or one refund")
	if not left: host.act("morning","log",{"id":2})
	var report=host.act("morning","alarm",{"id":2})
	check(Clock.text(host.data)=="08:24","report follows the 08:20 recording and the 08:22 decision")
	var caption=host.data.evidence.morning_return.text
	check(serial in caption and "08:20" in caption and "08:22" in caption and "早了两分钟" in caption,"order on film")
	check(("碗底" if left else "退印") in caption and serial in report and "七号梯" in report,"report names the resident, not the operator")

func legacy():
	var old=party(3)
	old.data.erase("band_book")
	old.data.five_day.injury.clear()
	old.data.safe07.profiles[old.connected_members[1]].meal=false
	old.data.evidence.morning_list={"text":"最后两行都是我的登记号 S-"+str(old.data.code)+"。","time":39}
	old.data.evidence.morning_stub={"text":"我请她收走第十三份。","time":39}
	var other=old.data.duplicate(true)
	var expected=old.public_view()
	Book.project(other,{1:"1".repeat(64),2:"2".repeat(64),3:"3".repeat(64)})
	check(Book.public_card(other)==expected.replacement and expected.replacement.name=="乘客2","fallback is stable across roster order")
	check("乘客2" in expected.evidence.morning_list.text and expected.evidence.morning_stub.time==39,"legacy receipt keeps its original evidence time")

func signature_assignment():
	var host=State.new()
	host.begin(944)
	host.transition("intake")
	var patient="2".repeat(64)
	var members={1:"1".repeat(64),3:patient}
	var players={1:true,3:true}
	host.connected_members=members
	var ward=Intake.new()
	ward.c={"model":host,"member_tokens":members,"game":{"players":players,"roster":{}}}
	ward.migrate()
	host.data.five_day={"injury":{"actor":3,"token":patient}}
	ward.refresh_live()
	var live=host.data.safe07.live
	check(Intake.applicant(live,3)==0 and Intake.applicant(live,1)==1,"the injured applicant waits while the helper signs their own line")
	var helper=ward.profile(1)
	helper.register=true
	ward.refresh_live()
	check(Intake.applicant(host.data.safe07.live,1)==3 and not ward.profile(3).register,"next sheet belongs to the injured resident and has not been granted")
	players.erase(3); members.erase(3)
	players[12]=true; members[12]=patient
	ward.refresh_live()
	check(Intake.applicant(host.data.safe07.live,1)==12 and Intake.applicant(host.data.safe07.live,12)==0,"delegation follows the wound record, not a stale peer number")
	players.erase(1); members.erase(1)
	ward.refresh_live()
	check(Intake.applicant(host.data.safe07.live,12)==12,"the last resident can still finish alone")

func _initialize():
	signature_assignment()
	for count in range(1,9): reconnect(count)
	late_beds()
	dinner_roll()
	resume_ward(false)
	resume_ward(true)
	breakfast(false)
	breakfast(true)
	legacy()
	print("Admission and replacement: ",failures," failure(s)")
	quit(1 if failures else 0)

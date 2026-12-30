extends SceneTree
## Host-side seam between admission, the two breakfast branches and the
## last train. No network, game scene, input or persistent save required.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Book=preload("res://scripts/campaign/replacement.gd")
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")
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

func _initialize():
	for count in range(1,9): reconnect(count)
	breakfast(false)
	breakfast(true)
	legacy()
	print("Admission and replacement: ",failures," failure(s)")
	quit(1 if failures else 0)

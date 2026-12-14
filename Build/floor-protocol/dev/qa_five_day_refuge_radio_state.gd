extends SceneTree
const Radio=preload("res://scripts/campaign/five_day_refuge_radio.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
var count=0
var failures=[]
func check(ok: bool,title: String):
	count+=1
	if not ok: failures.append(title); print("FAIL ",title)
func _initialize():
	var s={"started":0.0,"announced":false,"receipts":{"abc":{"wire":25.0,"archive":6.0,"radio":6.0,"correction":0.0}}}
	check(Radio.valid(s),"valid radio state")
	for value in [-1,INF,NAN,"25",null]:
		var bad=s.duplicate(true); bad.started=value; check(not Radio.valid(bad),"invalid start "+str(value))
	for kind in Radio.LENGTH:
		var limit=maxf(Radio.LENGTH[kind],preload("res://scripts/campaign/five_day_broadcast_media.gd").duration("correction")) if kind=="correction" else Radio.LENGTH[kind]
		for value in [-1,INF,NAN,"25",null,limit+.1]:
			var bad=s.duplicate(true); bad.receipts.abc[kind]=value; check(not Radio.valid(bad),"invalid "+kind+" receipt "+str(value))
	for value in [null,[],true]:
		var bad=s.duplicate(true); bad.receipts=value; check(not Radio.valid(bad),"invalid receipt dictionary")
	var model=State.new(); model.begin_five_day(4455); model.FiveDay.enter(model,"D5-05")
	model.data.five_day.world={"actors":{},"cargo":{},"serial":0,"refuge_radio":s}
	check(model.valid(model.data),"production accepts module state")
	var f=model.data.five_day; f.wire_finished_at=0
	# A fresh, timed recording uses the compact schedule. A saved
	# programme without the delay field must still take the old 120 s.
	check(f.correction_delay==90.0,"new broadcast carries the 90-second schedule")
	var old=State.new(); old.data=JSON.parse_string(JSON.stringify(model.data))
	old.data.five_day.erase("correction_delay")
	old.data.five_day.codes.notice="HY-445"; old.data.day=5
	check(old.valid(old.data),"legacy schedule fixture passes production validation")
	for i in 479: old.FiveDay.tick(old,.25,[1])
	check(not old.data.five_day.correction_published,"legacy correction waits 120 seconds")
	old.FiveDay.tick(old,.25,[1])
	check(old.data.five_day.correction_published,"legacy correction publishes at 120 seconds")
	for i in 359: model.FiveDay.tick(model,.25,[1])
	check(not f.correction_published,"current correction waits 90 seconds")
	model.FiveDay.tick(model,.25,[1])
	check(f.correction_published and not model.has_fact("five_correction"),"current transmission at 90 seconds is not a personal receipt")
	f.holds.wire={"actor":1,"station":"wired_speaker","progress":25.0}
	model.FiveDay.act(model,"D5-05","wire",{"id":1,"online":[1],"station":"wired_speaker","all_here":true})
	check(f.wire_finished_at==0,"late wire acknowledgement cannot reset deadline")
	var decoded=JSON.parse_string(JSON.stringify(model.data)); check(model.valid(decoded),"production accepts decoded state")
	decoded.five_day.world.refuge_radio.started=f.elapsed+1; check(not model.valid(decoded),"production rejects future programme")
	decoded=model.data.duplicate(true); decoded.five_day.correction_published=false; decoded.five_day.world.refuge_radio.announced=true
	check(not model.valid(decoded),"announcement needs published channel")
	print("FIVE_DAY_REFUGE_RADIO_STATE ",count," checks ",failures.size()," failures"); quit(0 if failures.is_empty() else 1)

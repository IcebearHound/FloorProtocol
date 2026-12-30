extends SceneTree
## Host transactions without scene side effects. Works with and without
## optional coachwork. No save, account profile or network connection.
const Round=preload("res://scripts/campaign/watch_round.gd")
const Cars=Round.Cars
const Paint=Round.Paint
var failures=0
func check(ok: bool,note: String):
	if not ok:
		failures+=1
		push_error(note)

func _initialize():
	var alice="1".repeat(64)
	var bob="2".repeat(64)
	var data={"five_day":{},"day":1}
	var a=Round.Accounts.ensure(data,alice)
	Round.Accounts.ensure(data,bob)
	Round.starter(data,3)
	var fleet=data.watch_round
	var teal={"body":"23847b","finish":"metallic","rim":"c89f63","rim_finish":"satin"}
	var spot=Round.parking(Vector3(94.4,.162,69.6),0.)
	fleet[Round.next_key(fleet,"elva")]=Round.registered("elva",spot)
	check(Round.add_private(data,alice,"elva",[],teal)=="elva_2","trial kept its own registration")
	check(Round.add_private(data,bob,"elva",spot)=="elva_3","another owner has their own serial")
	check(Round.add_private(data,alice,"motorcycle",[])=="motorcycle_2","existing motorcycle kept")
	check(a.cents==Round.Accounts.INITIAL_CENTS and a.ledger.is_empty(),"registration does not bill")
	check(Round.can_manage(data,alice,"elva_2") and not Round.can_manage(data,bob,"elva_2"),"management uses the wallet, not a peer id")
	check(not Round.assignment(data,"elva") and Round.valid(data),"no car patrol rewards")
	check(not fleet.elva.has("paint") and not fleet.elva_3.has("paint"),"one colour per instance")
	var reload_data=JSON.parse_string(JSON.stringify(data))
	check(Round.valid(reload_data) and reload_data.watch_round.elva_2.paint==teal,"checkpoint round trip")
	var previous=data.duplicate(true)
	for denied in Cars.DUTY+["board","elva_2","frackcitizenaero",""]:
		check(not Cars.saleable(denied) and Round.add_private(data,bob,denied,spot)=="","not for sale: "+denied)
	for bad in [{"body":"ff6300"},{"finish":"matte"},{"body":"12#345","finish":"flip"},{"rim":"117733","rim_finish":"glass"},{"owner":alice},{"finish":false},{"body":"abcdef","finish":"pearl","rim":"-12345","rim_finish":"carbon"}]:
		check(not Paint.valid(bad) and Round.add_private(data,alice,"elva",[],bad)=="","paint schema")
	check(Round.add_private(data,bob,"elva",[0,0,NAN,0])=="" and Round.add_private(data,"","elva",[])=="","reject invalid appointment")
	check(data==previous,"failed requests are atomic")
	for model in Cars.MODELS:
		if model not in Cars.DUTY:
			var stock=Paint.SAMPLES.get(model,[])
			check(stock.size()==2 and Paint.pigment_code(stock[0]) and Paint.pigment_code(stock[1]),"material-first colours: "+model)
		var places=[]
		for i in Cars.seat_count(model):
			var hip=Cars.hip(model,i)
			check(hip.is_finite() and hip not in places and not Cars.place(model,i).is_empty(),model+" seat "+str(i))
			places.append(hip)
		var trial=Round.registered(model,[])
		var serial=model+"_2"
		var power=Round.Power
		var cap=power.tank(serial)
		check(cap>power.TANK and trial.fuel==cap and power.level(trial,true,serial)==100.,"full model-specific tank: "+model)
		power.set_level(trial,true,25.,model)
		check(trial.fuel==cap*.25 and power.level(trial,true,serial)==25. and power.valid(trial,true,serial),"litres survive new serial: "+model)
		check(power.fill(trial,0.,power.CONNECT,model)==0.,"unconnected pump: "+model)
		var delta=power.fill(trial,power.CONNECT,power.CONNECT+1.,serial)
		check(is_equal_approx(delta,power.flow(model)) and trial.fuel<cap,"one second of fuel: "+model)
		power.fill(trial,power.CONNECT,power.CONNECT+70.,model)
		check(trial.fuel==cap and power.fill(trial,1.,2.,model)==0.,"stop at tank capacity: "+model)
		trial.fuel=cap+.01
		check(not power.valid(trial,true,model),"reject overfill: "+model)
		trial.fuel=cap
		var state={"watch_round":{model:trial}}
		check(Round.valid(state),model+" independent of resource availability")
		if model in Cars.DUTY:
			trial.paint=teal
			check(not Round.valid(state),"no civilian paint for a duty car: "+model)
			trial.erase("paint")
			trial.private=true
			check(not Round.valid(state),"no private duty car: "+model)
	for value in [{},teal,{"rim":"003bcc","rim_finish":"flip"}]:
		check(Paint.decode(Paint.encode(value))==value,"compact paint round trip")
	print("CAR_REGISTRY ",Cars.keys().size(),"/",Cars.MODELS.size()," installed, failed ",failures)
	quit(int(failures>0))

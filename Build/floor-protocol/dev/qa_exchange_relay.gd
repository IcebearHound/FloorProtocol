extends "res://dev/qa_water_relay.gd"
## Two people, two sets, one real house. Make the remote party lift first,
## disconnect while winding a digit, then answer on the host's other set.
const Desk=preload("res://scripts/campaign/desk_exchange.gd")

func expected_event(): return "D1-01"

func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	await step(32)
	var phone=c.five_day.exchange
	var set_id=Desk.HALL if host else Desk.BED
	var set_at=point(set_id)
	if not check(phone.sets.size()==2 and phone.line().is_empty(),"both sets have a free line"): return
	if not await join_at("dial"): return
	# Split up before the guest starts down the stairs.
	if not await walk(side+" extension",set_at): return
	if not await focus_on(set_id): return
	if not await join_at("near"): return
	if not host: await take()
	if not await wait_for(func():return phone.line().get("phase","")=="ready","guest has dial tone",9.): return
	var patch=phone.line().duplicate()
	var id=game.multiplayer.get_peers()[0] if host else p.peer_id
	if not check(patch.id==id and patch.station==Desk.BED,"one guest owns the pair"): return
	if not check(is_instance_valid(phone.view)!=host and game.ui_block!=host,"only the guest has a dial view"): return
	await shot("pickup")
	if host:
		if not check(phone.hint(Desk.HALL)=="分机占线","cannot lift downstairs while a resident listens upstairs"): return
		c.request(phone.ACTION,"lift",set_id)
		c.request(phone.ACTION,"%d:0:1"%patch.serial,Desk.BED)
		if not check(phone.line().id==id and phone.line().step==0,"one household cannot interrupt the other end"): return
	if not await join_at("taken"): return
	# The owner is remote: the end-of-connection receipt has to make a real
	# trip to the upstairs view. Resetting before the reply ends earns nothing.
	if not host:
		await take(KEY_1)
		await take(KEY_0)
		await take(KEY_1)
	if not await wait_for(func():return phone.line().get("phase","")=="play","guest connects to 101",15.): return
	if not host: await take(KEY_F)
	if not await wait_for(func():return phone.line().get("phase","")=="ready","guest resets before the end of playback",6.): return
	if not check(not c.public.evidence.has(phone.OTHER),"an interrupted remote recording cannot survive the reset"): return
	if not await join_at("reset"): return
	if not host: await take(KEY_0)
	if not await wait_for(func():return phone.line().get("phase","")=="wheel","first number is turning",5.): return
	if not check(phone.line().index==9,"wheel on both machines"): return
	if not await join_at("turn"): return
	if not host: return
	if not await wait_for(func():return game.players.size()==1 and phone.line().is_empty(),"abandoned call returned on disconnect",20.): return
	await step(35)
	var left=phone.sets[Desk.BED]
	if not check(not left.use and left.lift==0. and not left.turned and not c.model.has_fact(phone.FUTURE),"no stuck receiver, bent wheel or unheard message"): return
	await point_at(c.targets[Desk.HALL])
	if not check(phone.hint(set_id).begins_with("[ E ]"),"hall spring is free"): return
	await take()
	if not await wait_for(func():return phone.line().get("phase","")=="ready","host redials",6.): return
	if not check(phone.line().serial>patch.serial and phone.line().get("prefix","?")=="" and is_instance_valid(phone.view),"new line starts clean"): return
	await take(KEY_1)
	await take(KEY_0)
	await take(KEY_1)
	if not await wait_for(func():return c.public.evidence.has(phone.OTHER),"a fresh call reaches 101",22.): return
	await take(KEY_ESCAPE)
	if not check(phone.line().is_empty() and not game.ui_block and p.camera.current,"host hangs up"): return
	await shot("released")

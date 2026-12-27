extends "res://dev/qa_bedside_relay.gd"
## Two real ENet peers, starting from the continuous D1-02 pause save.
## Fixture: stage the two addresses and enter later days after the preceding
## sheet is complete. Never set a reading, evidence, watch or bag content.
const Paper=preload("res://scripts/campaign/carbon_story.gd")
const Register=Paper.Record
const Chapters=preload("res://scripts/campaign/five_day_rules.gd")
var story

func expected_event(): return "D1-02"

func owner_route():
	var file=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(c.model.load_game(file) and c.model.data.five_day.event==expected_event() and Register.phase(c.model.data)=="letter","untouched D1 repair exit"): return
	if not check(c.model.save_game(),"copy into this lobby's private save"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"guest connected"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both on the street",480.): return
	await play_scene()

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"guest reaches the repair save",480.): return
	await play_scene()

func stage(id: String) -> bool:
	if host:
		c.model.data.five_day.history=Chapters.catalog().keys().slice(0,Chapters.catalog().keys().find(id))
		Chapters.enter(c.model,id)
		c.five_day.initialize_event()
		c.five_day.commit()
	if not await wait_for(func():return c.public.five_day.event==id,"both reached "+id,20.): return false
	await step(20)
	if c.panel.visible: c.close_panel()
	await point_at(story.slot.fitting)
	return await join_at(id)

func wait_sheet(value: String) -> bool:
	return await wait_for(func():return Register.phase(c.public)==value,"both see "+value,18.)

func book_button(name: String) -> bool:
	if not c.panel.visible:
		await take(KEY_J)
		await step(9)
	print("PAGE ",side," ",name," input=",game.pointer.gameplay()," reading=",story.can_read()," modal=",c.modal_key," state=",Register.phase(c.public)," spot=",story.spot)
	if not check(c.modal_key==Paper.MODAL and is_instance_valid(story.page) and story.page.buttons.has(name),"available on "+side+": "+name): return false
	story.page.buttons[name].pressed.emit()
	await step(6)
	return true

func positions() -> bool:
	var porch=c.ORIGIN+Vector3(-12.829,.459,-17.782)
	var hall=c.ORIGIN+Vector3(-12.81,.456,-19.86)
	if host:
		for id in game.players:
			var at=porch if id==1 else hall
			var pawn=game.players[id]
			pawn.global_position=at; pawn.target_pos=at; pawn.last_safe=at; pawn.velocity=Vector3.ZERO
			pawn.campaign_pose_history.clear()
			if id!=1: c._restore_pose.rpc_id(id,at)
	var desired=porch if host else hall
	if not await wait_for(func():return p.global_position.distance_to(desired)<.3,"own side of door",12.): return false
	await step(25)
	await point_at(story.meter.assembly if host else story.slot.fitting)
	print("READER ",side," pos=",p.global_position-c.ORIGIN," angle=",Vector2(p.yaw,p.pitch)," epoch=",c.session_clock_epoch," arrival=",c.arrival_epoch," spot=",story.spot)
	return await join_at("door")

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	story=c.five_day.carbon
	await step(14)
	if not await join_at("arrived"): return
	if not await positions(): return
	if host:
		c.request(Paper.ACTION,"take")
		if not check(Register.phase(c.public)=="letter","meter side may not take a letter indoors"): return
		write("guest-can-take")
	else:
		if not await wait_for(func():return marked("guest-can-take"),"host gave the floor to guest"): return
		if not await book_button("take"): return
	if not await wait_sheet("read"): return
	if not host:
		c.request(Paper.ACTION,"copy",Register.digits(c.public))
		if c.panel.visible: await take(KEY_J)
		await step(15)
	if not await join_at("reading"): return
	if host:
		if not check(Register.phase(c.public)=="read","no reading through the wall from a remote peer"): return
		await point_at(story.meter.assembly)
		c.request(Paper.ACTION,"copy",Register.digits(c.public))
	if not await wait_sheet("wait") or not await join_at("filed"): return
	if not await stage("D2-02") or not await wait_sheet("listen"): return
	if not host and not await book_button("listen"): return
	if not await wait_for(func():return int(story.session().get("actor",0))>1,"guest is listening",6.): return
	check(story.session().size()==2 and not story.session().has("member"),"only the clock and actor cross the wire")
	if host:
		c.request(Paper.ACTION,"stop")
		check(not story.session().is_empty(),"another player cannot end the watch")
	if not await join_at("heard-one"): return
	if not host: await take(KEY_J)
	if not await wait_for(func():return story.session().is_empty(),"reader cancels",6.): return
	if not check(Register.phase(c.public)=="listen","cancellation pays nothing"): return
	if not await join_at("retry"): return
	if not host and not await book_button("listen"): return
	if not await wait_sheet("carbon") or not await join_at("on-back"): return
	if not await stage("D3-02") or not await wait_sheet("decide"): return
	var count=int(Paper.Physical.owned(c.public,p.peer_id).get("parts",0))
	if not await join_at("before"): return
	if not host:
		if not await book_button("strip") or not await book_button("confirm"): return
		c.request(Paper.ACTION,"seal"); c.request(Paper.ACTION,"strip")
	if not await wait_sheet("salvaged"): return
	await step(27)
	check(not c.public.evidence.has(Register.SEAL) and int(Paper.Physical.owned(c.public,p.peer_id).get("parts",0))==count+(0 if host else 1),"only the operator received one part")
	check(not c.public.flags.get("home_door_open",false),"the real door stayed shut")
	await join_at("finish")

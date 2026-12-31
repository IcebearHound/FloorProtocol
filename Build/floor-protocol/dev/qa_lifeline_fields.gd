extends "res://dev/qa_registry_interface.gd"
## Exercise the independent night shift and the rolling campaign facility.
## Start with a real execution, not a captive flag or a forged revive.
const PointerProbe=preload("res://dev/pointer_phone_input.gd")
var c
var v
var p
var ally

func pulse(code: int):
	for press in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=code; event.keycode=code; event.pressed=press
		Input.parse_input_event(event); Input.flush_buffered_events()
	await frames(2)

func place():
	game.pointer=PointerProbe.new(); game.pointer.setup(game); game.pointer.engaged=true
	game.monsters.automatic=false; game.director.automatic=false
	game.state.rules=[]; game.state.mimic_active=false
	game.roster[2]=game.roster[1].duplicate(true); game.roster[2].name="余晴"
	game._spawn_player(2)
	if c.enabled:
		game.connection_tokens[2]="field-peer-for-recovery".repeat(2)
		c.attach_member(2,game.connection_tokens[2])
	p=game.local_player; ally=game.players[2]
	p.position=Vector3(.05,.01,16.); p.target_pos=p.position; p.last_safe=p.position
	p.yaw=0.; p.pitch=-.38
	ally.position=p.position+Vector3(0,0,-1.42); ally.target_pos=ally.position; ally.last_safe=ally.position
	ally.yaw=PI; ally.target_yaw=PI; ally.pitch=-.2
	await frames(12)

func solve(helper,patient):
	if not helper.recall_dials.is_empty():
		for ring in 3:
			if helper.recall_dials.is_empty(): break
			var nonce=str(helper.recall_dials[5])+":"
			for i in helper.recall_dials[ring]: c.perform(helper.peer_id,"recall",str(patient.peer_id),nonce+"-")
			c.perform(helper.peer_id,"recall",str(patient.peer_id),nonce+"lock")
	check(not patient.downed and patient.health==40. and not helper.revive_target,"return to the same room, not to custody")

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or "--development" not in OS.get_cmdline_user_args(): quit(2); return
	root.unfocusable=true
	game=Session.new(); root.add_child(game); await frames(6)
	c=game.campaign; v=c.vitals
	game.start_solo()
	await place()
	game.monsters.begin_execution(p,p.position+Vector3.FORWARD)
	await create_timer(3.7).timeout
	check(not c.enabled and not p.captured and p.downed and p.rescue_left>116. and v.can_reach(ally,p),"ordinary shift execution ends on site")
	check(v.view.strip.mode=="down","shift rescue countdown")
	await shot("down")
	v.tick(p.rescue_left); await frames(6)
	check(game.spectator.active and game.spectator.target_id==2 and game.spectator.camera.current,"spectate in ordinary shift")
	await shot("spectator")
	c.perform(2,"recall","1","start")
	solve(ally,p)
	await frames(8)
	check(not game.spectator.active and p.camera.current,"watcher releases the camera")
	game.return_menu(); await frames(4)
	game.campaign_loading.select_save_path("user://qa-field-lifeline.json")
	c.model.begin_five_day(909147); c.model.transition("facility")
	check(c.model.save_game(),"initial facility fixture")
	await game.campaign_loading.begin(true)
	await place()
	check(c.enabled and not c.active and game.guidance.campaign_facility(),"real facility after SAFE-07")
	var token=c.member_tokens[2]
	var saved=game.campaign_loading.resume_reader()
	ally.supplies.battery=1; ally.battery=20.
	var spent=game.state.supplies_used
	check(c.facility_story.checkpoint(),"both awake before the hit")
	game.expedition.action(ally,"use_supply","battery")
	v.down(ally); await frames(22)
	check(v.can_reach(p,ally) and v.view.strip.mode=="choice","body reached on the floor")
	if saved.load_game():
		var snap=bytes_to_var(Marshalls.base64_to_raw(saved.data.facility_snapshot))
		var row=saved.data.facility_players[token]
		check(row.downed and row.counts.battery==0 and snap.supplies_used==spent+1,"knockdown, bag and spent cell share one playable save")
	else: check(false,"loaded the post-contact save")
	await shot("choice")
	if "--device-owner" in OS.get_cmdline_user_args():
		await device_owner(token,saved)
		await finish()
		return
	v.tick(72.); c.facility_story.checkpoint()
	check(saved.load_game() and saved.data.facility_players[token].rescue_left>44. and saved.data.facility_players[token].rescue_left<=48.,"rolling checkpoint retains seconds")
	v.tick(48.); await frames(8)
	c.facility_story.restore_member(2,token)
	check(ally.fully_dead() and v.can_reach(p,ally),"death survives the rolling restoration")
	await shot("departed")
	await pulse(KEY_E)
	check(v.view.strip.mode=="tune" and not p.recall_dials.is_empty(),"native E activates recall")
	if not p.recall_dials.is_empty():
		await shot("dial")
		for i in 3:
			if p.recall_dials.is_empty(): break
			for j in p.recall_dials[i]: await pulse(KEY_A)
			await pulse(KEY_E)
			if i==1: await shot("link")
		await frames(10); await shot("revived")
	check(not ally.downed and ally.health==40. and not p.revive_target,"complete three live circuits")
	check(saved.load_game() and not saved.data.facility_players[token].downed and saved.data.facility_players[token].health==40.,"rolling checkpoint restores the living member")
	check(ally.position.distance_to(p.position)<2.3,"teammate recall stays beside the helper")
	# A completed task must survive a wipe before the next 45-second save.
	# Do the two relays in reverse catalogue order and keep one member down
	# in the last playable snapshot.
	game.state.power_done=true
	game.state.wing_relays.relay_pump=true
	game.task_complete("泵房旁路已恢复",2)
	ally.supplies.aid=2
	v.down(ally)
	game.state.wing_relays.relay_office=true
	game.task_complete("西区通信已恢复",1)
	await physics_frame; await physics_frame
	check(not c.facility_story.task_pending and saved.load_game() and saved.data.facility_players[token].downed,"mixed party and work committed together")
	v.down(p); v.tick(121.); v.tick(1.5)
	check(game.phase=="result" and game.state.get("facility_wipe",false),"team wipe reached facility result")
	c.start(true)
	p=game.local_player; ally=game.players[2]
	check(game.state.power_done and game.state.wing_relays.relay_pump and game.state.wing_relays.relay_office,"completed work retained")
	check(game.players.values().all(func(member):return game.world.layout.at(member.position).id=="office" and not member.downed and member.health>=40 and member.safe_until>game.state.elapsed),"both identities rallied at latest relay")
	check(p.position.distance_to(ally.position)>.64 and ally.supplies.aid==2,"separate positions and personal bag")
	var rally=ally.position
	ally.position=game.world.layout.SPAWN
	c.facility_story.restore_member(2,token,true)
	check(ally.position.distance_to(rally)<.1 and not ally.downed,"immediate reconnect uses rallied position")
	check(saved.load_game() and not saved.data.facility_players[token].downed and saved.data.facility_players[token].counts.aid==2,"retry persisted to disk")
	await finish()

func finish():
	print("FIELD_LIFE checks=",checks.size()," failures=",failures)
	game.return_menu(); await frames()
	if failures.is_empty(): game.request_quit()
	else: quit(1)

func device_owner(token: String,saved):
	var stock=preload("res://scripts/campaign/physical_items.gd")
	var data=c.model.data
	var absent="c".repeat(64)
	data.supplies.defibrillator=1
	stock.reconcile(c,1)
	check(v.device_source(data,p,ally)==-1 and stock.bag(data,c.member_tokens[1]).get("defibrillator",0)==0,"unassigned facility unit stays shared")
	var parked=stock.bag(data,absent)
	parked.defibrillator=1
	v.request(1,2,false,-1)
	check(v.device_source(data,p,ally)==0 and not p.revive_target,"the same total cannot spend an absent third person's unit")
	v.request(1,2,false,v.Life.COMPRESS)
	check(p.revive_target==2,"bare-handed rescue stays available")
	v.cancel(1)
	data.supplies.defibrillator=2
	stock.reconcile(c,2)
	check(v.device_source(data,p,ally)==-1 and parked.defibrillator==1,"only the surplus belongs to the team")
	var carried=stock.bag(data,token)
	carried.defibrillator=1
	stock.reconcile(c,2)
	v.request(1,2,false,2)
	check(p.revive_target==2,"patient can lend this unit")
	p.impact.left=.25
	v.advance(1,.05)
	p.impact.release()
	check(not p.revive_target and carried.defibrillator==1,"a grab interrupts contact without a charge")
	var raw=game.connection_tokens[2]
	var identity=game.roster[2].duplicate(true)
	game._peer_disconnected(2)
	game.connection_tokens[3]=raw; game.roster[3]=identity
	game._spawn_player(3); c.attach_member(3,raw)
	ally=game.players[3]
	check(ally.downed and v.device_source(c.public,p,ally)==3,"returning patient's device follows the new peer")
	v.request(1,3,false,2)
	check(not p.revive_target,"reject stale source from the previous contact")
	for frame in 260:
		if not ally.downed: break
		if frame%6==0: c.perform(1,"revive_hold","3","3")
		await physics_frame
	check(not ally.downed and ally.health==ceilf(ally.max_health()*.5),"single device rescue after reconnect")
	if not saved.load_game():
		check(false,"load the device receipt")
		return
	var bags=saved.data.physical_items.bags
	check(saved.data.supplies.defibrillator==1 and bags[token].defibrillator==0 and bags[absent].defibrillator==1,"only the patient's unit is spent on disk")
	check(not saved.data.facility_players[token].downed and saved.data.facility_players[token].health==ally.health,"device debit and recovery share the same save")

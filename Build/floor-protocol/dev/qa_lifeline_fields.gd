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
	if c.enabled: c.attach_member(2,"field-peer-for-recovery".repeat(2))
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
	v.down(ally); await frames(22)
	check(v.can_reach(p,ally) and v.view.strip.mode=="choice","body reached on the floor")
	await shot("choice")
	v.tick(72.); c.facility_story.checkpoint()
	var token=c.member_tokens[2]
	var saved=game.campaign_loading.resume_reader()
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
	print("FIELD_LIFE checks=",checks.size()," failures=",failures)
	game.return_menu(); await frames()
	if failures.is_empty(): game.request_quit()
	else: quit(1)

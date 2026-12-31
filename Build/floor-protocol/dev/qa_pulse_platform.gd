extends "res://dev/qa_maintenance.gd"
## Isolated platform entry. Move to known marks; the ray, gaze time, sample,
## issue/reissue and choice of companion use the same code as live play.
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")

func look(k: String,at: Vector3):
	rail.pose(at,game.world.targets[k].position)
	await floor_test.wait(.17)
	return check(p.aim_target()==k,"sight "+k+" got "+p.aim_target())

func hold_for(seconds: float):
	await key_event(KEY_E,true)
	await floor_test.wait(seconds)
	await key_event(KEY_E,false)
	await floor_test.wait(.12)

func paper_trials() -> bool:
	var railcar=preload("res://scripts/subway.gd")
	var rng=RandomNumberGenerator.new()
	var first=[false,false]
	var levels={}
	for draw in 128:
		rng.seed=3117+draw
		var board={"cycle":0}
		var streak=0
		for i in 12:
			board.cycle+=1
			var lights=railcar.service(board,rng)
			var bad=lights.red_lights or lights.window_shadow or lights.destination!="南出口"
			streak=streak+1 if bad else 0
			if not check(streak<3,"third consecutive unsuitable train"): return false
			if i==0: first[int(bad)]=true
		var reference=Pulse.pattern("S-521")
		var real=Pulse.sample({"reference":reference},false,draw*19,{"1":{"serial":"S-210"}})
		if not check(real.size()==6 and real!=Pulse.pattern("S-210"),"six-tooth nurse print, no live wristband"): return false
		var legible=0
		for i in 6:
			if i>0 and not check(real[i]-real[i-1]>=8,"waveforms never overlap"): return false
			if absi(real[i]-reference[i])>=4: legible+=1
		if not check(legible>=2,"legible under tracing paper"): return false
		levels[str(real)]=true
	return check(first.has(false)==false and levels.size()>24,"no fixed first service or fixed real trace")

func drill():
	if not paper_trials(): return
	p=game.local_player
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var s=game.subway
	game.state.campaign_route="maintenance"; c.model.data.route="maintenance"
	s.begin()
	var m=game.state.metro
	if not check(m.has("escort") and m.escort==-1,"one unissued stub"): return
	await floor_test.wait(.67)
	await floor_test.shot("train")
	await tap(KEY_R); await floor_test.wait(.22); await floor_test.shot("blank")
	check(game.hud.rules_visible,"R unfolds the slip")
	await tap(KEY_ESCAPE)
	await rail.ready_docked()
	check(m.inspected.is_empty(),"arrival reveals no result")
	var first=m.actors[0]
	if not await look("person_n0",first.pos+Vector3.RIGHT*1.68): return
	await hold_for(1.36)
	check(first.sample.is_empty(),"no sampling without registering")
	if not await look("metro_register",Vector3(-5.9,0,60.5)): return
	await key_event(KEY_E,true); await floor_test.wait(.91)
	await floor_test.shot("punch")
	await floor_test.wait(.61); await key_event(KEY_E,false)
	await floor_test.shot("registered")
	if not check(Pulse.signed_in(m,p),"registered"): return
	await floor_test.wait(.38)
	if not await look("metro_window",Vector3(-.55,0,49)): return
	await tap(KEY_R); await floor_test.wait(.7)
	check(not m.inspected.has("metro_window"),"no gaze through open ticket")
	await tap(KEY_ESCAPE)
	await floor_test.wait(.32); await floor_test.shot("gaze")
	await floor_test.wait(.5); await floor_test.shot("pane")
	if not check(m.inspected.has("metro_window"),"glass punched without E"): return
	for mark in ["metro_destination","metro_lights"]:
		var actual=s.refs.destination.global_position if mark=="metro_destination" else s.refs.indicators[1].global_position
		rail.pose(Vector3(-.55,0,actual.z),actual)
		await floor_test.wait(.24); await floor_test.shot(mark)
		await floor_test.wait(.54)
		if not check(m.inspected.has(mark),"punched by looking at physical "+mark): return
	if not await look("metro_skip",Vector3(-4.45,0,52.8)): return
	await key_event(KEY_E,true); await floor_test.wait(.83)
	await floor_test.shot("dispatcher"); await key_event(KEY_E,false)
	if not check(m.cycle==1,"lever released halfway keeps this service"): return
	var real=-1; var echo=-1
	for a in m.actors:
		var k=Pulse.key(a.id)
		if not await look(k,a.pos+Vector3.RIGHT*1.76): return
		await floor_test.shot("ask"+str(a.id))
		await tap(MOUSE_BUTTON_LEFT)
		check(m.escort<0,"unmeasured passenger cannot get the stub")
		await hold_for(.51)
		check(a.sample.is_empty(),"letting go early leaves no result")
		await key_event(KEY_E,true)
		await floor_test.wait(.7); await floor_test.shot("drawing"+str(a.id))
		await floor_test.wait(.85)
		await key_event(KEY_E,false)
		await floor_test.wait(.22)
		print("PULSE ",a.id," read=",a.sample," key=",p.hold_key," progress=",p.hold_progress," target=",p.task_target)
		if not check(a.sample.size()==m.reference.size() and m.escort==-1,"full sample is evidence, never auto-approval"): return
		if a.sample==m.reference: echo=a.id
		else: real=a.id
		await floor_test.shot("trace"+str(a.id))
	if not check(real>=0 and echo>=0 and m.actors[real].skin==m.actors[echo].skin,"two identical faces but one independent pulse"): return
	await tap(KEY_R); await floor_test.wait(.25); await floor_test.shot("comparison")
	var foil=s.foil
	for who in [echo,real]:
		await tap(KEY_1+who)
		await key_event(KEY_E,true); await floor_test.wait(.26)
		check(foil.held==KEY_E and foil.focus==who and foil.y(game.state.elapsed)==foil.row(who,m.actors.size()),"slide across the full trace on the selected row")
		await floor_test.shot("overlap" if who==echo else "gap")
		await key_event(KEY_E,false); await floor_test.wait(.22)
		check(foil.held==0 and foil.y(game.state.elapsed)==foil.REFERENCE and m.escort==-1 and not m.issued,"lift strip without sharing the pass or making a choice")
	await tap(KEY_ESCAPE)
	var old=Pulse.serial(m,echo)
	if not await look(Pulse.key(echo),m.actors[echo].pos+Vector3.RIGHT*1.62): return
	await tap(MOUSE_BUTTON_LEFT); await floor_test.wait(.73)
	if not check(m.escort==echo and m.issued==1,"左键 really can select the echo"): return
	await floor_test.shot("wrong")
	if not await look("metro_depart",Vector3(3,0,53.1)): return
	await hold_for(1.06)
	check(p.hold_progress==0. and m.stage=="docked","cannot preload departure before the nurse boards")
	check(m.actors[echo].mode=="boarding" and m.actors[real].mode=="waiting","only the invited person follows")
	rail.pose(Vector3(-.56,0,52.),m.actors[echo].pos)
	var limit=game.state.elapsed+4.
	while m.actors[echo].mode!="waiting" and game.state.elapsed<limit: await physics_frame
	if not check(m.actors[echo].mode=="waiting","walking back recalls the follower"): return
	if not await look(Pulse.key(real),m.actors[real].pos+Vector3.RIGHT*1.8): return
	var wrong_car="--wrong-car" in OS.get_cmdline_user_args()
	if "--wrong" not in OS.get_cmdline_user_args():
		await tap(MOUSE_BUTTON_LEFT); await floor_test.wait(.52)
		if not check(m.escort==real and m.issued==2,"左键 transfers the stub before boarding"): return
		if not await look(Pulse.key(echo),m.actors[echo].pos+Vector3.RIGHT*1.67): return
		game.request_action("ward_ticket",old)
		check(m.escort==real,"stale issue cannot overwrite the new choice")
		await tap(KEY_R); await floor_test.wait(.22); await floor_test.shot("signed")
		await tap(KEY_R)
		c.facility_story.checkpoint()
		if not check(c.model.load_game(c.model.save_path),"read rolling snapshot from disk"): return
		s.truth.clear(); m.escort=-1
		if not check(c.facility_story.restore(),"load rolling snapshot"): return
		m=game.state.metro
		check(m.escort==real and m.actors[echo].sample==m.reference and not s.truth[real] and s.truth[echo],"restore pulse and secret separately")
	# Isolate the departure branch from the separate physical train draw.
	m.facts={"destination":"回收站" if wrong_car else "南出口","red_lights":false,"window_shadow":false}
	for field in s.FACTS: m.inspected[field]=true
	rail.pose(Vector3(3,0,53.1),m.actors[m.escort].pos)
	limit=game.state.elapsed+10.
	while m.actors[m.escort].mode!="boarded" and game.state.elapsed<limit: await physics_frame
	if not check(m.actors[m.escort].mode=="boarded","one companion got aboard"): return
	if not await look("metro_depart",Vector3(3,0,53.1)): return
	await key_event(KEY_E,true)
	await floor_test.wait(1.1); await floor_test.shot("button")
	await floor_test.wait(1.02); await key_event(KEY_E,false)
	check(m.stage==("departing" if m.escort==real and not wrong_car else "ambush"),"the chosen pulse determines the outcome")
	await floor_test.shot("departure")
	if m.stage=="departing":
		await floor_test.wait(.84); await floor_test.shot("twobeats")
		await floor_test.wait(2.46); await floor_test.shot("dawn")
	else:
		if m.escort==echo:
			check(m.get("finale")=="companion" and "脉搏" in m.result_reason,"the copied pulse leads to the companion ending")
		else:
			check(wrong_car and not m.has("finale") and "南站" in m.result_reason,"the real nurse on the wrong train misses the stop")
		await floor_test.wait(1.04); await floor_test.shot("echo")
		check(not p.downed,"the cut does not wipe the party")
		await floor_test.wait(1.51); await floor_test.shot("silence")
		await floor_test.wait(1.46)
		check(game.phase=="result" and game.state.result=="failed" and game.state.result_reason==m.result_reason,"the loss reaches the campaign result")
		await floor_test.shot("failed")
		check(game.hud.facility_recovery_action().has("caption"),"the previous checkpoint remains playable")
		game.hud.toggle_closeout_details()
		await floor_test.wait(.25); await floor_test.shot("receipt")
		check(game.hud.closeout_expanded,"the receipt is still available")
		if not wrong_car: return
		# This variant wrote a real pre-departure snapshot above. Re-enter
		# through the result button rather than constructing a fresh platform.
		var button=null
		for child in game.hud.menu_controls.get_children():
			if child is Button and "恢复" in child.text: button=child
		if not check(is_instance_valid(button),"recovery offered"): return
		await click(button)
		await floor_test.wait(.54)
		p=game.local_player; m=game.state.metro
		if not check(game.phase=="playing" and m.stage=="docked" and not game.ui_block and not p.downed and p.camera.current,"back on foot, no frozen close-up"): return
		if not check(m.escort==real and not game.subway.truth[real] and m.actors[echo].sample==m.reference,"same faces and one stub after recovery"): return
		await tap(KEY_R); await floor_test.wait(.25)
		check(game.hud.rules_visible,"the original punched ticket reopens")
		await floor_test.shot("recovered")
		await tap(KEY_R)
		if not await look("metro_skip",Vector3(-4.45,0,52.8)): return
		var cycle=m.cycle
		await hold_for(2.18)
		check(m.stage=="arriving" and m.cycle==cycle+1 and m.inspected.is_empty() and m.escort==real,"real lever clears only the old train")

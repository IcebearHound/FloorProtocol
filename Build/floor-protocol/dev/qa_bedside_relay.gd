extends "res://dev/qa_hatch_relay.gd"
## Start directly from a saved, untreated bite. Each side drives its own
## camera and keyboard; synchronize only at observable scene transitions.
func expected_event(): return "D5-07"
func treated_save(): return expected_event() in ["E-01","E-02"]

func ready() -> bool:
	return game.phase=="playing" and c.active and not c.receiving_boot and not game.campaign_loading.busy and is_instance_valid(game.local_player) and c.public.get("five_day",{}).get("event","")==expected_event()

func owner_route():
	var file=OS.get_environment("FLOOR_RELAY_SAVE")
	if not check(c.model.load_game(file) and c.model.data.five_day.event==expected_event() and c.model.data.five_day.injury.treated==treated_save(),"correct saved injury stage"): return
	if not check(c.model.data.members.has(game.reconnect_token.sha256_text()) and c.model.save_game(),"isolated copy preserves identity"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"real client joined"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both players present"): return
	await play_scene()

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"guest sees saved scene",180.): return
	await play_scene()

func point_at(node):
	for i in 6:
		look(p,node)
		await physics_frame
	await step(7); await process_frame

func join_at(label: String) -> bool:
	write(side+"-"+label)
	return await wait_for(func():return marked(("guest-" if host else "host-")+label),"together: "+label,30.)

func take(code: int=KEY_E):
	key(code); await physics_frame; key(code,false)
	await step(12)
func report(label):
	var care=c.five_day.medical_care
	print("WARD ",label," at=",p.position-c.ORIGIN," task=",care.next_step()," actual=",c.aim()," hint=",c.prompt.text.replace("\n"," / ")," equipped=",p.inventory.equipped," notice=",c.notice.text)
func focus_on(k: String) -> bool:
	await point_at(c.targets[k]); report(k)
	return check(c.aim()==k,"center ray: "+k)

func care_state():
	return c.public.five_day.world.medical_care

func bandage():
	return c.public.five_day.holds.get("dress",{})

func play_scene():
	p=game.local_player; game.pointer.engaged=true
	await step(24)
	if "--prepared" in OS.get_cmdline_user_args():
		check(not game.campaign_loading.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"prepared street")
		var sensor=c.handbook.phone.camera_app
		check(sensor.thermal_scene.prepared and sensor.source_roots[0]==c.map,"thermal scene on live map")
	if not await join_at("spawn"): return
	check(c.five_day.medical_care.next_step().key==("five_care_kit" if host else "five_medical_surface"),"separate first objectives")
	report("ready")
	if not host:
		if not await walk_line("past linen basket",c.ORIGIN+Vector3(-12.20,.47,-29.75)): return
	if not await focus_on("five_care_kit" if host else "five_medical_surface"): return
	if not host:
		await step(26)
		await shot("before-pickup")
	await take()
	report("lifting")
	if not await wait_for(func():return p.inventory.equipped==("care_kit" if host else "dirty_canvas") and care_state().supplies.dirty_canvas.mode=="held" and care_state().supplies.dressing.mode=="clipped","both holding supplies",17.):
		report("blocked");return
	if not await join_at("picked"): return
	await step(12)
	report("carried")
	check(c.five_day.medical_care.next_step().key==("" if host else "five_care_dirty"),"no false return or duplicate objective")
	await shot("carry")
	if not await focus_on("five_medical_surface" if host else "five_care_dirty"): return
	await shot("place")
	if not await join_at("aimed"): return
	if not host: await take()
	if not await wait_for(func():return care_state().clean,"basket cleared",12.): return
	if host:
		await step(8)
		report("ready to set")
		await take()
	else:
		if not await focus_on("five_medical_surface"): return
		if not c.public.five_day.done.has("light"): await take()
	if not await wait_for(func():return c.public.five_day.done.has("light") and care_state().supplies.medical_kit.mode=="clean","lit and staged",15.): return
	if not await join_at("staged"): return
	if not host:
		if not await focus_on("five_medical_surface"): return
		await take()
	if not await wait_for(func():return care_state().opened,"opened",12.): return
	await step(12)
	await step(24)
	if not await focus_on("five_patient"): return
	if not host:
		await point_at(c.five_day.wound_visuals.forearm)
		report("wrist")
		check(c.aim()=="five_patient" and not "背包" in c.prompt.text,"wrist instead of inventory")
	await shot("arm")
	if not await join_at("arm"): return
	check((int(c.public.five_day.injury.actor)==p.peer_id)==host,"the host is the injured player")
	if host: await take()
	if not await join_at("self-attempt"): return
	if not check(bandage().is_empty(),"injured host cannot start a multiplayer wrap"): return
	if not await join_at("helper-ready"): return
	if not host: key(KEY_E)
	if not await wait_for(func():return float(bandage().get("progress",0))>1.5,"first wrap",10.): return
	report("holding")
	var card=c.interaction_indicator.current
	check(c.interaction_indicator.wrap_cue.is_visible_in_tree() and not c.objective_hud.visible,"single cloth cue at wrist")
	check(not card.get("wrap",{}).get("handoff",true) and card.get("wrap",{}).get("waiting")==host,"only the guest wraps; no handoff to the patient")
	if host:
		var visuals=c.five_day.wound_visuals
		check(visuals.press_amount==0. and card.wrap.needs_helper,"the injured host sees the teammate's progress without the self-wrap animation")
	await shot("wrapping")
	if not host: key(KEY_E,false)
	if not await join_at("paused"):return
	await step(30)
	report("paused")
	await shot("paused")
	var saved=float(bandage().get("progress",0))
	print("WARD partial=",saved)
	if not check(saved>1.4 and int(bandage().get("actor",0))!=1,"the guest owns the partial dressing"):return
	if not await join_at("before-resume"):return
	if host: await take()
	if not await join_at("blocked"): return
	check(is_equal_approx(saved,float(bandage().get("progress",0))),"the patient cannot advance or discard a paused dressing")
	if not await join_at("resume"):return
	if not host: key(KEY_E)
	if not await wait_for(func():return int(bandage().get("actor",1))!=1 and float(bandage().get("progress",0))>saved+.35,"guest continues after interruption",10.): return
	report("resumed"); await shot("resumed")
	if not await wait_for(func():return c.public.five_day.done.has("dress"),"bandage finished",18.):return
	if not host: key(KEY_E,false)
	await step(20)
	report("finished");await shot("finished")
	check(not "从背包选中" in c.prompt.text,"no empty transfer hint after treatment")
	var used=c.public.five_day.injury.used
	check(used.count("密封敷料")==1 and used.count("包扎用品")==1,"single consumption")
	check(care_state().consumed and c.public.five_day.injury.treated and bandage().is_empty() and not c.panel.visible,"treated without menu")
	var care=c.five_day.medical_care
	if not check(care.next_step().key==("" if host else care.BENCH) and (int(care_state().recorder)==p.peer_id)!=host,"only the uninjured guest receives the card objective"): return
	if not await focus_on(care.BENCH): return
	if host:
		await take()
		c.request("five_medical","card")
		c.request("five_hold","D5-07/record","medical_card")
		await step(8)
		if not check(p.inventory.equipped!="medical_card" and not c.public.five_day.holds.has("record") and c.public.five_day.world.reserve.gear.get("medical_card",false),"patient cannot take the sheet or start writing"): return
	if not await join_at("card-ready"): return
	if not host:
		await take()
		if not await wait_for(func():return p.inventory.equipped=="medical_card" and not p.inventory.busy(p),"guest draws the original sheet"): return
		key(KEY_E)
	if not await wait_for(func():return float(c.public.five_day.holds.get("record",{}).get("progress",0))>.9,"guest writes on the card",12.): return
	var actor=int(c.public.five_day.holds.record.actor)
	check(actor!=int(c.public.five_day.injury.actor) and (actor==p.peer_id)!=host and care_state().record.is_empty(),"both peers see one writer and an unfinished record")
	await shot("writing")
	if not await wait_for(func():return c.public.five_day.done.has("record"),"guest finishes the card",14.): return
	if not host: key(KEY_E,false)
	check(care_state().record.token==c.public.five_day.injury.token and care_state().record.used==used,"guest recorded the patient, not the writer")
	var items=preload("res://scripts/campaign/physical_items.gd")
	check(int(items.owned(c.public,p.peer_id).get("medical_record",0))==int(not host) and not c.public.five_day.holds.has("record"),"only the writer carries the signed original")
	await join_at("end")

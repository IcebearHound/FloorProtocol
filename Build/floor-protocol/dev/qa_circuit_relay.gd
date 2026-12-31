extends "res://dev/qa_custody_relay.gd"
## Two clients enter from a real facility save. Stage only the marks and
## pause patrols. Both use the actual hold/action/authority routes.
# Stand at the two cabinet fronts or shoulder to shoulder at the breaker.
# An edited wall moves its test marks; do not flatten the B3 origin.
func mark(key: String,side:=0.) -> Vector3:
	var at=game.world.targets[key].area.to_global(Vector3(side,0.,1.29))
	at.y=preload("res://scripts/campaign/section_grade.gd").datum(3)
	return at

func stand_at(marks: Array,key_id: String):
	if host:
		for id in game.players:
			var actor=game.players[id]
			var pos=marks[0 if id==1 else 1]
			actor.position=pos; actor.target_pos=pos; actor.last_safe=pos
			actor.velocity=Vector3.ZERO; actor.position_revision+=1
	if not await wait_for(func():return p.position.distance_to(marks[0 if host else 1])<.25,"arrive at "+key_id,6.): return false
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT; event.position=root.size*.5
	for down in [true,false]:
		event.pressed=down; Input.parse_input_event(event.duplicate()); Input.flush_buffered_events()
	await point_at(game.world.targets[key_id].area)
	return check(game.pointer.gameplay() and p.aim_target()==key_id,"acquire "+key_id)

func play_scene():
	p=game.local_player
	write(side+"-arrived")
	if not await wait_for(func():return marked(("guest-" if host else "host-")+"arrived") and game.state.elapsed>=3. and game.players.size()==2,"both players in the facility",180.): return
	if host:
		game.director.automatic=false; game.monsters.automatic=false
	var box="supply_6" if host else "supply_9"
	var hardware=game.field_devices
	var panel=hardware.cabinet
	if not await stand_at([mark("supply_6"),mark("supply_9")],box): return
	if not await join_at("racks"): return
	key(KEY_E)
	if not await wait_for(func():return hardware.refills[box].lens.current and hardware.refills[box].amount>.35,"personal rack lens",5.): return
	await shot("pull")
	if not await wait_for(func():return p.inventory.amount("fuse",p)==1 and p.camera.current,"hold issues only one part",6.): return
	key(KEY_E,false)
	if not await wait_for(func():return not p.inventory.busy(p) and game.state.team_fuses==2,"both parts out",5.): return
	if not await join_at("claimed"): return
	if not await stand_at([mark("power",-.4),mark("power",.4)],"power"): return
	if not await join_at("in-place"): return
	await take()
	if not await wait_for(func():return hardware.inspecting() and p.inventory.equipped=="fuse" and not p.inventory.busy(p),"ready to insert",5.): return
	if not await join_at("drawn"): return
	if host: await take()
	if not await wait_for(func():return game.state.get("fuses_inserted",0)==1 and panel.chute[0].visible and not panel.chute[1].visible,"only A has a fuse",5.): return
	if not check(game.state.team_fuses==1 and p.inventory.amount("fuse",p)==(0 if host else 1),"only the installer pays"): return
	if not await wait_for(func():return not host or p.camera.current,"first installer released",4.): return
	if not await join_at("one"): return
	if "--park-fuse" in OS.get_cmdline_user_args():
		if not await recover_fuse(): return
		hardware=game.field_devices; panel=hardware.cabinet
	else:
		if not host: await take()
		if not await wait_for(func():return game.state.fuses_installed and panel.chute[1].visible and game.state.team_fuses==0,"B fitted by guest",5.): return
		if host: await take()
	if not await wait_for(func():return hardware.inspecting() and panel.inspection.lens.current,"both lenses active",4.): return
	var glass=panel.inspection.lens
	for actor in game.players.values():
		if actor==p: continue
		for part in actor.avatar.find_children("*","MeshInstance3D",true,false):
			if part.layers & glass.cull_mask:
				check(false,"remote body across inspection lens")
				return
	if not check((panel.ghost.layers & glass.cull_mask)!=0 and (panel.ghost.layers & 1)!=0,"face visible in both views, other operator out of the lens"): return
	await shot("pair")
	for i in 3:
		if not await wait_for(func():return game.state.repair_next<=game.state.elapsed,"relay rearmed",4.): return
		if not await join_at("lever"+str(i)): return
		# Two simultaneous requests for the first switch must yield one step.
		if i==0 or host==(i==2): await take(KEY_1+int(game.state.sequence[i])-1)
		if not await wait_for(func():return game.state.repair_step==i+1 and panel.meter>=(i+1)*4,"one transition "+str(i),4.): return
	if not await wait_for(func():return panel.ghost.visible and panel.meter==13,"same thirteenth bed",5.): return
	await shot("thirteen")
	if not await wait_for(func():return p.camera.current and not hardware.inspecting(),"both lenses released",5.): return
	check(game.state.power_done and game.state.violations==0 and p.inventory.amount("fuse",p)==0,"no duplicate part, trip or lingering input mode")
	if not await join_at("done"): return
	await step(24 if host else 3)

# With --park-fuse on both peers, leave the guest's cartridge in hand.
# The host must be able to fit B alone. Rejoin before pulling the levers.
func recover_fuse() -> bool:
	var guest=game.players.keys().filter(func(id):return id!=1)[0]
	if host:
		var token=c.member_tokens[guest]
		await take()
		if not check(p.camera.current and game.hud.notice.contains("同伴") and game.state.team_fuses==1,"empty hand cannot spend the guest's tube"): return false
		write("leave-with-tube")
		if not await wait_for(func():return game.players.size()==1,"carrier disconnected",14.): return false
		var disk=c.State.new()
		if not check(disk.load_game(c.model.save_path),"read disconnect checkpoint"): return false
		var s=bytes_to_var(Marshalls.base64_to_raw(disk.data.facility_snapshot))
		var bag=disk.data.facility_players[token]
		if not check(s.fuses_inserted==1 and s.team_fuses==0 and bag.counts.fuse==0 and bag.equipped!="fuse","A stays fitted, no parked duplicate"): return false
		var sources=s.containers.keys().filter(func(k):return s.containers[k].items.get("fuse",0)>0)
		if not check(sources.size()==1 and sources[0] in ["supply_6","supply_9"] and s.searched.has(sources[0]),"one original in a previously opened rack"): return false
		var rack=sources[0]
		game.guidance.refresh()
		game.guidance.track("power")
		await take()
		if not check(game.guidance.selected==rack and p.camera.current and game.hud.notice.contains("开箱"),"E at the cabinet redirects to the live drawer"): return false
		if not await stand_at([mark(rack)],rack): return false
		await take()
		if not await wait_for(func():return p.storage_key==rack and game.hud.backpack.visible,"open the searched rack",5.): return false
		game.request_action("container_transfer","take:"+rack+":fuse:1")
		if not await wait_for(func():return not game.hud.backpack.visible and game.storage.intent(p,rack).get("amount",0)==1,"select the returned fuse",5.): return false
		await take()
		if not await wait_for(func():return p.inventory.amount("fuse",p)==1 and not p.inventory.busy(p),"one physical withdrawal",5.): return false
		if not await stand_at([mark("power",-.4)],"power"): return false
		await take()
		if not await wait_for(func():return p.inventory.equipped=="fuse" and not p.inventory.busy(p),"equip B",5.): return false
		await take()
		if not await wait_for(func():return game.state.fuses_installed and game.state.team_fuses==0,"B fitted before reconnect",5.): return false
		write("both-fitted")
		if not await wait_for(func():return game.players.size()==2 and not game.players.has(guest),"new peer id",165.): return false
		if not await wait_for(func():return marked("guest-recovered"),"guest ready after reconnect",165.): return false
	else:
		if not await wait_for(func():return marked("leave-with-tube"),"host checked the empty slot",8.): return false
		game.return_menu()
		await game.campaign_loading.drain_requests()
		if not await wait_for(func():return marked("both-fitted"),"host finished B",60.): return false
		game.join_game("127.0.0.1:"+str(port))
		if not await wait_for(ready,"guest returns to cabinet",155.): return false
		p=game.local_player; game.pointer.engaged=true
		await point_at(game.world.targets.power.area)
		await take()
	if not await join_at("recovered"): return false
	return check(game.state.fuses_installed and game.state.team_fuses==0 and game.players.values().all(func(actor):return actor.inventory.amount("fuse",actor)==0),"no cartridge reappears on reconnect")

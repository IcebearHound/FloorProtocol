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

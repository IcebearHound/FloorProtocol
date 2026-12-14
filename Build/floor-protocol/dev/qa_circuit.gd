extends "res://dev/qa_facility_walk.gd"
## Use the real facility save and live shift. No pose, enemy, inventory,
## seed, clock or job edits. For --resume, supply first-contact.json.
var panel
var closeup

func click_part(node: Node3D,delta: Vector3=Vector3.ZERO):
	var screen=closeup.lens.unproject_position(node.to_global(delta))
	await click(game.hud.canvas,screen/game.hud.canvas.scale)
	await floor_test.wait(.12)

func pull(key: String,cancel: bool):
	if not await travel(key): return false
	while p.inventory.busy(p) and not stopped(): await advance()
	var rack=game.field_devices.refills[key]
	var before=p.inventory.amount("fuse",p)
	if cancel:
		await key_event(KEY_E,true); await floor_test.wait(.92)
		await floor_test.shot("release")
		if not check(rack.loaded and rack.lens.current and rack.dogs[0].rotation.x>1.,"both clips open without issuing a fuse"): return false
		await key_event(KEY_E,false); await floor_test.wait(.57)
		if not check(rack.loaded and p.camera.current and p.inventory.amount("fuse",p)==before and not game.state.searched.has(key) and is_zero_approx(rack.amount),"release returns the camera and the spring"): return false
	await key_event(KEY_E,true)
	await floor_test.wait(1.39)
	await floor_test.shot("pull-"+key)
	if not check(rack.lens.current and rack.handle.position.y>.23 and rack.loaded,"the ceramic cartridge rises on "+key): return false
	await floor_test.wait(.91)
	await key_event(KEY_E,false); await floor_test.wait(.23)
	return check(p.camera.current and p.inventory.amount("fuse",p)==before+1 and not rack.tube.visible,"one original leaves the rack")

func save_point():
	c.facility_story.checkpoint()
	var result=FileAccess.open(dir.path_join("first-contact.json"),FileAccess.WRITE)
	result.store_string(FileAccess.get_file_as_string(c.model.save_path)); result.close()

func ready_lever():
	while game.state.elapsed<game.state.repair_next and not stopped(): await advance()
	await advance()

func drill():
	p=game.local_player; guide=game.guidance
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	previous=p.position; start=game.state.elapsed
	panel=game.field_devices.cabinet; closeup=panel.inspection
	var s=game.state
	var resumed="--resume" in OS.get_cmdline_user_args()
	await floor_test.wait(.82)
	if not check(guide.campaign_facility() and game.director.automatic and game.monsters.automatic and p.is_physics_processing(),"live handoff with patrols"): return
	if resumed:
		if not check(s.fuses_installed and s.repair_step==1 and panel.meter==4 and not closeup.active and p.camera.current,"restore two real cartridges, one closed circuit and no stale lens"): return
		await look()
		await tap(KEY_E); await floor_test.wait(.26)
		await floor_test.shot("return")
		if not check(closeup.active and panel.chute[0].visible and panel.chute[1].visible and p.inventory.amount("fuse",p)==0,"no extra fuse after rejoining the panel"): return
	else:
		for i in 2:
			guide.refresh()
			if not await pull(guide.selected,i==0): return
		if not await travel("power"): return
		while p.inventory.busy(p) and not stopped(): await advance()
		await floor_test.shot("approach")
		await tap(KEY_E); await floor_test.wait(.73)
		await floor_test.shot("hand")
		if not check(closeup.active and closeup.lens.current and p.held_arms.visible and p.inventory.equipped=="fuse" and s.team_fuses==2,"drawing a fuse does not insert it"): return
		await click_part(panel.sockets[1])
		if not check(s.get("fuses_inserted",0)==0,"B is inert until A is locked"): return
		await click_part(panel.sockets[0]); await floor_test.wait(.63)
		await floor_test.shot("first")
		if not check(s.fuses_inserted==1 and panel.chute[0].visible and not panel.chute[1].visible and panel.windows[0].get_shader_parameter("symbol")==0,"only A is full; no code leak"): return
		await tap(KEY_ESCAPE); await floor_test.wait(.23)
		if not check(p.camera.current and not closeup.active and game.hud.modal.is_empty() and s.fuses_inserted==1,"back out without losing a part or pausing"): return
		await tap(KEY_E); await floor_test.wait(.64)
		if not check(closeup.active and s.fuses_installed and s.team_fuses==0 and p.inventory.amount("fuse",p)==0,"second cartridge closes the bus"): return
		await floor_test.shot("code")
		for i in 3:
			if not check(panel.windows[i].get_shader_parameter("symbol")==int(s.sequence[i]),"window %d matches authoritative symbol"%(i+1)): return
		await click_part(panel.levers[s.sequence[0]-1],Vector3(0,0,.105))
		await floor_test.wait(.18)
		if not check(s.repair_step==1 and panel.meter==4 and panel.cooling,"clicking the matching lever connects one bank"): return
		await floor_test.shot("four")
		save_point()
		await tap(KEY_1+s.sequence[1]-1)
		if not check(s.repair_step==1,"relay rejects contact bounce"): return
		await ready_lever()
		var errors=s.violations
		await click_part(panel.levers[s.sequence[2]-1],Vector3(0,0,.105))
		await floor_test.shot("fault")
		if not check(s.violations==errors+1 and s.repair_step==0 and panel.status.text=="跳闸" and panel.meter==0 and s.fuses_installed,"wrong lever trips the bus, not the fuses"): return
		await ready_lever()
		await tap(KEY_1+s.sequence[0]-1)
	await ready_lever()
	if not check(s.repair_step==1 and closeup.active,"first bank ready"): return
	var faults=s.violations
	await tap(KEY_1+s.sequence[0]-1)
	if not check(s.repair_step==1 and s.violations==faults and not panel.cooling,"an already raised lever cannot trip the circuit"): return
	await tap(KEY_1+s.sequence[1]-1); await floor_test.wait(.22)
	if not check(s.repair_step==2 and panel.meter==8,"two live banks"): return
	await ready_lever()
	await click_part(panel.levers[s.sequence[2]-1],Vector3(0,0,.105))
	await floor_test.wait(.24)
	await floor_test.shot("twelve")
	if not check(s.power_done and panel.meter==12 and not panel.ghost.visible,"twelve stamped lights in service"): return
	await floor_test.wait(.69)
	await floor_test.shot("thirteen")
	if not check(panel.meter==13 and panel.ghost.visible and s.repair_step==3,"one unprinted bed wakes by itself"): return
	await floor_test.wait(.74)
	await tap(KEY_E)
	check(p.camera.current and not closeup.active and game.hud.notice_until<=game.hud.now and not game.ui_block,"no repeat prompt, popup or camera after power")
	await floor_test.shot("back")

func look():
	for i in 10:
		face(game.world.targets.power.position); await advance()

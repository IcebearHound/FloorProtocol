extends "res://dev/qa_inbreath_street.gd"
## Real controls in the real neighbourhood: walking up the first flight,
## leaving the hospital district, and mounting the original two-way rail.
const Walk=preload("res://dev/lost_walk.gd")
const Path=preload("res://scripts/campaign/lost_stride.gd")
var lost
var baseline={}

func place():
	c.actions.finish(true)
	c.close_panel()
	c.access.reset()
	w.air.reset()
	c.model.data=baseline.duplicate(true)
	if episode=="Dawn":
		var f=c.model.data.five_day
		w.Rules.enter(c.model,"E-01")
		c.public=c.model.public_view()
		w.initialize_event()
		f.done={"radio":true,"observe":true,"open":true}
		f.world.underground.metro_power=true
		f.world.underground.gates={"metro":1.,"municipal":0.}
		f.world.evacuation.metro_goal=1.
		c.public=c.model.public_view()
		c.update_stage()
		w.update_visuals(0.)
		c.rehouse_player(p.peer_id,w.approach("hatch"))
		await face(c.targets.five_hatch.global_position)
	else: Marks.place(c,episode)
	await step(24)
	print("LOST_MARK ",episode," pos=",p.position-c.ORIGIN," aim=",c.aim()," grounded=",p.grounded," clear=",lost.able(c,p)," public=",c.public.five_day.event)
	await take("entry")

func enter(kind: int,reverse: bool=false) -> bool:
	var direction="back" if episode=="Dawn" else "forward"
	if kind==Path.LADDER:
		key(KEY_E)
		await step(3)
		if not check(p.traversing and c.access.riders.has(p.peer_id),"E mounts "+episode):
			print("LOST_MOUNT_MISS ",p.position-c.ORIGIN," aim=",c.aim()," free=",lost.able(c,p))
			return false
		if reverse:
			Input.action_press("back" if direction=="forward" else "forward")
			for i in 120:
				if not p.traversing: break
				await step()
			Walk.release()
			await step(4)
			return check(not p.traversing and not p.lost and c.access.shafts.is_empty(),"stepping back off the same end")
	Input.action_press(direction)
	var sample=[]
	for i in (1380 if kind==Path.LADDER else 265):
		if p.lost or c.failure: break
		if i%24==0 and kind!=Path.LADDER:
			sample.append([w.seventh.house.to_local(p.position) if kind==Path.STAIR else p.position-c.ORIGIN,p.grounded,lost.samples.get(p.peer_id,{}).get("walk",0.),lost.able(c,p)])
		await step()
	Walk.release()
	if not check(p.lost and lost.row.kind==kind,"natural entry "+episode):
		print("LOST_MISS ",episode," feet=",p.position-c.ORIGIN," sample=",sample," rider=",p.traversing," failure=",c.failure)
		return false
	if kind==Path.LADDER:
		check(not p.traversing and c.access.shafts.is_empty() and c.access.riders.is_empty() and p.collision_mask!=0,"ordinary cover released before the detour")
		check(lost.row.up==(episode=="Ladder"),"correct ladder direction")
	await step(52)
	await take("path")
	check(p.restrained() and lost.traveller==p and is_instance_valid(lost.stage)==visual and lost.witness==null,"private set for traveller")
	if visual and is_instance_valid(lost.stage):
		check(lost.stage.covered_street==root and root.disable_3d and not lost.stage.room.disable_3d,"only the hidden street rests during the loop")
	if visual and kind==Path.STAIR:
		check(is_instance_valid(lost.shoes) and is_instance_valid(lost.stage) and lost.stage.cells[0].pair.mesh==lost.shoes.mesh,"same red slippers on both sides of the cut")
	check(not c.model.data.has("inbreath") and not c.model.data.five_day.world.has("lost"),"no local loop coordinates in save")
	return true

func escape():
	var original=p.position
	var anchor=Vector2(p.yaw,p.pitch)
	var serial=lost.row.serial
	Walk.look(self,Vector2(-.29,.18))
	check(absf(lost.aim.x-.29)<.02 and anchor==Vector2(p.yaw,p.pitch),"gaze does not change the player's pose")
	lost.back(c,p.peer_id,str(serial-1))
	lost.back(c,p.peer_id+1,str(serial))
	check(lost.row.out<0.,"old or foreign return rejected")
	var before=lost.row.t
	key(KEY_ESCAPE)
	await step(12)
	check(c.paused and c.modal_key=="pause" and is_equal_approx(before,lost.row.t),"Esc freezes the private view")
	if visual:
		await RenderingServer.frame_post_draw
		check(is_instance_valid(lost.stage) and not lost.stage.visible and not root.disable_3d and lost.stage.room.render_target_update_mode==SubViewport.UPDATE_DISABLED,"pause shows the street and stops drawing the detour")
	if c.paused or c.modal_key=="pause": key(KEY_ESCAPE)
	await step(3)
	if visual:
		await RenderingServer.frame_post_draw
		check(is_instance_valid(lost.stage) and lost.stage.visible and root.disable_3d and lost.stage.room.render_target_update_mode!=SubViewport.UPDATE_DISABLED,"resume renders the same passage")
	key(KEY_Q)
	await step(15)
	if visual: check(not root.disable_3d and p.lost,"street is drawing before the return fade")
	await step(85)
	check(not p.restrained() and p.position.distance_to(original)<.15 and not c.model.has_fact("five_borrowed_floor"),"Q returns without the discovery")
	check(not lost.available(c,Path.STAIR),"no instant retrigger after Q")

func stick(which: int,amount: float):
	var ev=InputEventJoypadMotion.new()
	ev.device=13; ev.axis=which; ev.axis_value=amount
	root.push_input(ev,true)

func controller():
	stick(JOY_AXIS_LEFT_Y,-1.)
	stick(JOY_AXIS_RIGHT_X,.72)
	await step(28)
	stick(JOY_AXIS_LEFT_Y,0.)
	stick(JOY_AXIS_RIGHT_X,0.)
	check(lost.row.at>.32 and absf(lost.aim.x)>.024,"thumbsticks move and look inside the detour")
	for pressed in [true,false]:
		var ev=InputEventJoypadButton.new()
		ev.device=13; ev.button_index=JOY_BUTTON_X; ev.pressed=pressed
		root.push_input(ev,true)
		await step(2)
	await step(96)
	check(not p.lost and not p.restrained() and lost.row.is_empty(),"controller X releases the traveller")

func run():
	root.unfocusable=true
	visual=DisplayServer.get_name()!="headless"
	game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"
	root.add_child(game)
	await step(2)
	game.pointer=Pointer.new()
	game.pointer.game=game
	game.pointer.focused=true
	game.campaign_loading.select_save_path("user://lost-street.json")
	await game.campaign_loading.begin(false)
	while game.campaign_loading.busy: await process_frame
	c=game.campaign
	p=game.local_player
	w=c.five_day
	lost=w.air.lost
	if check(c.active and is_instance_valid(p) and game.phase=="playing","campaign boot"):
		var route=["Stairs","Road","Ladder","Dawn","Escape","Pad"] if episode=="Laundry" else episode.split(",")
		baseline=c.model.data.duplicate(true)
		for at in route:
			episode="Stairs" if at in ["Escape","Pad"] else at
			await place()
			var kind=Path.STAIR if episode=="Stairs" else Path.ROAD if episode=="Road" else Path.LADDER
			if at=="Ladder" and not await enter(kind,true): continue
			if not await enter(kind): continue
			if at=="Escape": await escape()
			elif at=="Pad": await controller()
			else:
				if not await Walk.solve(self): print("LOST_UNRESOLVED ",lost.row," look=",lost.aim," actual=",p.position-c.ORIGIN)
				check(not lost.available(c,kind) and lost.row.is_empty() and not is_instance_valid(lost.stage),"one durable discovery and cleanup")
			if visual: check(not root.disable_3d,"street visible after "+at)
			print("LOST_STREET ",at," checks=",checks," failures=",failed)
	Walk.release()
	game.return_menu()
	game.queue_free()
	await process_frame
	await process_frame
	print("LOST_STREET_END checks=",checks," failures=",failed)
	quit(0 if failed.is_empty() else 1)

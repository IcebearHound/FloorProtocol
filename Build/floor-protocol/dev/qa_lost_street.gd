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
	var street=lost.waiting if visual and kind==Path.ROAD else null
	if visual and kind==Path.ROAD:
		check(is_instance_valid(street) and not street.visible and not root.disable_3d and not p.lost,"no private view before entry")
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
	var path=lost.mine
	if not check(p.lost and path and path.row.kind==kind,"natural entry "+episode):
		print("LOST_MISS ",episode," feet=",p.position-c.ORIGIN," sample=",sample," rider=",p.traversing," failure=",c.failure)
		return false
	if kind==Path.LADDER:
		check(not p.traversing and c.access.shafts.is_empty() and c.access.riders.is_empty() and p.collision_mask!=0,"ordinary cover released before the detour")
		check(path.row.up==(episode=="Ladder"),"correct ladder direction")
	await step(52)
	await take("path")
	check(p.restrained() and path.traveller==p and is_instance_valid(path.stage)==visual and path.witness==null,"private set for traveller")
	if visual and is_instance_valid(path.stage):
		check(path.stage.covered_street==root and root.disable_3d and not path.stage.room.disable_3d,"only the hidden street rests during the loop")
	if visual and kind==Path.ROAD:
		check(is_instance_valid(street) and path.stage==street and lost.waiting==null and not street.preparing,"the real walk uses the finished street")
	if visual and kind==Path.STAIR:
		check(is_instance_valid(lost.shoes) and is_instance_valid(path.stage) and path.stage.cells[0].pair.mesh==lost.shoes.mesh,"same red slippers on both sides of the cut")
	check(not c.model.data.has("inbreath") and not c.model.data.five_day.world.has("lost"),"no local loop coordinates in save")
	key(KEY_Q)
	await step(4)
	return check(p.lost and path==lost.mine and path.row.out<0.,"Q cannot leave "+episode)

func pause_controls():
	var path=lost.mine
	var original=p.position
	var anchor=Vector2(p.yaw,p.pitch)
	var serial=path.row.serial
	Walk.look(self,Vector2(-.29,.18))
	check(absf(path.aim.x-.29)<.02 and anchor==Vector2(p.yaw,p.pitch),"gaze does not change the player's pose")
	c.request("five_wake",str(serial))
	if not check(path.row.out<0.,"even a correctly addressed legacy request cannot release the traveller"): return
	var before=path.row.t
	key(KEY_ESCAPE)
	await step(12)
	check(c.paused and c.modal_key=="pause" and is_equal_approx(before,path.row.t),"Esc freezes the private view")
	if visual:
		await RenderingServer.frame_post_draw
		check(is_instance_valid(path.stage) and not path.stage.visible and not root.disable_3d and path.stage.room.render_target_update_mode==SubViewport.UPDATE_DISABLED,"pause shows the street and stops drawing the detour")
	if c.paused or c.modal_key=="pause": key(KEY_ESCAPE)
	await step(3)
	if visual:
		await RenderingServer.frame_post_draw
		check(is_instance_valid(path.stage) and path.stage.visible and root.disable_3d and path.stage.room.render_target_update_mode!=SubViewport.UPDATE_DISABLED,"resume renders the same passage")
	key(KEY_Q)
	if not check(p.lost and path==lost.mine and path.row.serial==serial and path.row.out<0.,"pause does not enable the shortcut"): return
	if not await solve_stairs(path,false): return
	await step(15)
	if visual: check(not root.disable_3d and p.lost,"street is drawing before the return fade")
	await step(85)
	check(not p.restrained() and p.position.distance_to(original)<.15 and c.model.has_fact("five_borrowed_floor"),"puzzle returns to the original step with the discovery")
	check(not lost.available(c,Path.STAIR),"no instant retrigger after solving")

func stick(which: int,amount: float):
	var ev=InputEventJoypadMotion.new()
	ev.device=13; ev.axis=which; ev.axis_value=amount
	root.push_input(ev,true)

func solve_stairs(path,pad: bool) -> bool:
	for up in [true,false]:
		if pad:
			var axis=(Vector2.UP if up else Vector2.DOWN).rotated(path.aim.x)
			stick(JOY_AXIS_LEFT_X,axis.x)
			stick(JOY_AXIS_LEFT_Y,axis.y)
		else: Input.action_press("forward" if up else "back")
		for i in 360:
			if path.row.is_empty() or path.row.out>=0. or (up and path.row.seen): break
			await step()
		if pad:
			stick(JOY_AXIS_LEFT_X,0.)
			stick(JOY_AXIS_LEFT_Y,0.)
		else: Walk.release()
	return check(path.row.get("ending")=="alone","turn back seven treads with "+("sticks" if pad else "keys"))

func controller():
	var path=lost.mine
	var original=p.position
	stick(JOY_AXIS_LEFT_Y,-1.)
	stick(JOY_AXIS_RIGHT_X,.72)
	await step(28)
	stick(JOY_AXIS_LEFT_Y,0.)
	stick(JOY_AXIS_RIGHT_X,0.)
	check(path.row.at>.32 and absf(path.aim.x)>.024,"thumbsticks move and look inside the detour")
	for pressed in [true,false]:
		var ev=InputEventJoypadButton.new()
		ev.device=13; ev.button_index=JOY_BUTTON_X; ev.pressed=pressed
		root.push_input(ev,true)
		await step(2)
	await step(96)
	if not check(p.lost and p.restrained() and path==lost.mine and path.row.out<0.,"controller X cannot release the traveller"): return
	if not await solve_stairs(path,true): return
	await step(100)
	check(not p.restrained() and p.position.distance_to(original)<.15 and c.model.has_fact("five_borrowed_floor"),"thumbsticks solve the staircase without switching to mouse or keyboard")

func check_negative(kind: int,previous: Variant):
	var key_name="five_"+Path.FACTS[kind]
	var preview: Texture2D
	# Ladder and Dawn rediscover the same fact in opposite directions.
	# Neither its old path nor the old index entry proves this shot landed.
	for frame in 12:
		if not is_same(previous,c.services.photos.get(key_name)) or c.services.negatives.any(func(job): return key_name in job.keys):
			preview=c.services.photo(key_name)
			break
		await process_frame
	if not check(is_instance_valid(preview) and preview.get_size()==Vector2(960,540),"discovery immediately viewable "+episode): return
	var deadline=Time.get_ticks_msec()+2000
	while is_same(previous,c.services.photos.get(key_name)) and Time.get_ticks_msec()<deadline: await process_frame
	var entry=c.services.photos.get(key_name)
	if not check(entry!=null and not is_same(previous,entry),"new discovery indexed on disk "+episode): return
	var disk=Image.load_from_file(c.services.photos[key_name].path)
	if not check(disk and disk.get_size()==Vector2i(960,540),"discovery photo decodes from disk "+episode): return
	var shown=preview.get_image()
	shown.convert(Image.FORMAT_RGB8)
	disk.convert(Image.FORMAT_RGB8)
	check(shown.get_data()==disk.get_data(),"discovery preview matches the archived pixels "+episode)
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not folder.is_empty():
		check(DirAccess.copy_absolute(c.services.photos[key_name].path,folder.path_join(episode+"-discovery.png"))==OK,"save discovery sample "+episode)

func close_during_capture():
	var folder=DirAccess.create_temp("lost-photo")
	if not check(folder!=null,"private test album"): return
	var service=preload("res://scripts/campaign/phone_services.gd").new()
	root.add_child(service)
	service.album=folder.get_current_dir()
	var clues={"registration":{"registration":"stub"}}
	service.c={"active":true,"public":{"evidence":clues}}
	service.observe_discoveries()
	var initial=service.known
	service.observe_discoveries()
	check(is_same(initial,service.known) and not is_same(initial,clues),"unchanged ledger reuses its own membership snapshot")
	clues.erase("registration")
	clues["sheet"]={"cutting":true}
	service.observe_discoveries()
	check(service.known.has("sheet") and not service.known.has("registration") and service.negatives.is_empty(),"same-size exchange of originals does not queue a shutter")
	service.c=null
	var frame=Image.create(120,72,false,Image.FORMAT_RGB8)
	frame.fill(Color.RED)
	service.queue_photo(frame,["first","copy"])
	var later=Image.create(120,72,false,Image.FORMAT_RGB8)
	later.fill(Color.BLUE)
	service.queue_photo(later,["copy"])
	check(service.negatives.size()==2 and service.negatives.back().task<0 and service.photos.is_empty(),"only one writer owns the album; no early index publication")
	if DisplayServer.get_name()!="headless":
		check(service.photo("copy").get_image().get_pixel(60,36)==Color.BLUE,"last queued exposure is immediately visible")
	service._process(0.) # No active campaign: drain before a different save takes over.
	check(service.negatives.is_empty() and service.photos.size()==2,"switching campaigns retires both jobs")
	var first=service.photos["first"]
	var before=service.revision
	var blocked=folder.get_current_dir().path_join("index.tmp")
	check(DirAccess.make_dir_absolute(blocked)==OK,"simulate unwritable index")
	service.queue_photo(later,["first","failed"])
	service.collect_photos(true)
	check(not service.photos.has("failed") and is_same(service.photos["first"],first) and service.revision==before,"failed index is not published")
	check(Image.load_from_file(first.path).get_pixel(60,36)==Color.RED,"failed index preserves previous original")
	check(DirAccess.remove_absolute(blocked)==OK,"restore test folder")
	service.queue_photo(later,["last"])
	service.free() # No frame to poll the last worker.
	var index=JSON.parse_string(FileAccess.get_file_as_string(folder.get_current_dir().path_join("index.json")))
	if not check(index is Dictionary and index.size()==3,"close persisted all captures"): return
	for key in ["first","copy","last"]:
		var disk=Image.load_from_file(index[key].path)
		check(disk and disk.get_pixel(60,36)==(Color.RED if key=="first" else Color.BLUE),"ordered album after close "+key)

func run():
	root.unfocusable=true
	close_during_capture()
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
			if at=="Escape": await pause_controls()
			elif at=="Pad": await controller()
			else:
				var path=lost.mine
				var previous=c.services.photos.get("five_"+Path.FACTS[kind])
				if not await Walk.solve(self): print("LOST_UNRESOLVED ",path.row," look=",path.aim," actual=",p.position-c.ORIGIN)
				check(not lost.available(c,kind) and lost.paths.is_empty() and not lost.mine and not is_instance_valid(path.stage),"one durable discovery and cleanup")
				if visual: await check_negative(kind,previous)
			if visual: check(not root.disable_3d,"street visible after "+at)
			print("LOST_STREET ",at," checks=",checks," failures=",failed)
	Walk.release()
	game.return_menu()
	game.queue_free()
	await process_frame
	await process_frame
	print("LOST_STREET_END checks=",checks," failures=",failed)
	quit(0 if failed.is_empty() else 1)

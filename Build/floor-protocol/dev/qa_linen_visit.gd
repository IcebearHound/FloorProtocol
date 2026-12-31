extends "res://dev/qa_five_day_continuous.gd"
## From an actual overnight save, compare passing the same cloth out and
## keeping it. No synthetic caller, bag contents or visitor checkpoints.
const Items=preload("res://scripts/campaign/physical_items.gd")
var keep=OS.get_environment("FLOOR_PROTOCOL_KEEP_LINEN")=="1"
var original=0
var bag=false
var thud=false
var rustle=false
var collected=false
var pose=false

func cloth() -> int: return int(Items.owned(c.public,p.peer_id).get("cloth",0))

func watch():
	var kit=c.five_day.hospital.carrier
	if p.inventory.bag_open: bag=true
	if kit.settle.playing: thud=true
	if kit.fabric.playing: rustle=true
	var f=c.public.five_day
	if not pose and f.world.hospital_visit.donated and not f.world.hospital_visit.placed and kit.lid.rotation.x<-.88:
		pose=true; capture_endpoint("unfold")
	if f.world.hospital_visit.collected and not collected:
		collected=true
		check(kit.linen.visible and kit.lid.rotation.x>-.05,"bundle travels inside the closed carrier")

func viewer() -> bool:
	await aim(c.targets.home_door)
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(24)
	var v=c.actions
	if not check(v.talking=="visitor" and v.camera.current and v.lens.visible and not v.textbox.choices.scroll.visible,"a live 左键 lens replaces the reply list"): return false
	await process_frame
	return check(v.lens.hitboxes.size()>=3 and not v.textbox.visible,"no empty speaker, instruction page or reply column")

func click_response(index: int):
	var lens=c.actions.lens
	for hit in lens.hitboxes:
		if hit[1]!=index: continue
		var at=lens.get_global_transform_with_canvas()*hit[0].get_center()
		game.set_process_input(true)
		var move=InputEventMouseMotion.new(); move.position=at; move.global_position=at; root.push_input(move,true)
		for pressed in [true,false]:
			var button=InputEventMouseButton.new()
			button.button_index=MOUSE_BUTTON_LEFT; button.position=at; button.global_position=at; button.pressed=pressed
			root.push_input(button,true)
		game.set_process_input(false)
		return true
	return false

func investigate() -> bool:
	if not await walk("inside front door",point("home_door")+Vector3(0,0,-.9)): return false
	await aim(c.targets.home_door)
	if c.model.flag("home_door_open"): key(KEY_E); key(KEY_E,false); await step(120)
	if not await wait_actor("hospital_logistics","waiting"): return false
	if not await walk("door viewer",point("visitor")) or not await viewer(): return false
	var kit=c.five_day.hospital.carrier
	if not check(kit.visible and kit.grip.hand_error<.034 and kit.label.text=="H03-17","the real carrier rests between two hands with the case number"): return false
	await capture_endpoint("visitor")
	key(KEY_E); key(KEY_E,false); await step(28)
	if not check(c.public.five_day.done.has("ask") and not c.public.five_day.done.has("hospital") and not c.model.flag("home_door_open"),"asking is not verification and never opens the door"): return false
	var v=c.actions
	if not check(v.textbox.speaker.text=="我" and v.textbox.source_text=="您来找谁？","player speaks before the stranger"): return false
	for frame in 360:
		if v.textbox.speaker.text=="门外的男人": break
		await step()
	if not check(v.lens.phone and v.textbox.speaker.text=="门外的男人","anonymous reply and direct phone shortcut"): return false
	key(KEY_SHIFT); await step(27)
	var point_on_screen=v.camera.unproject_position(kit.label.global_position)/root.get_visible_rect().size
	if not check(v.camera.fov<54. and point_on_screen.y>.17 and point_on_screen.y<.57,"real ticket moves clear of the caption under magnification "+str(point_on_screen)): return false
	await capture_endpoint("number")
	key(KEY_SHIFT,false); await step(21)
	if not check(v.camera.fov>73.,"letting go restores wide view"): return false
	if c.public.five_day.world.has("alley") and c.public.five_day.world.actors.has("alley_figure"):
		var echo=c.five_day.hospital.echo
		await step(31)
		var dist=float(c.public.five_day.world.alley.get("wedged_until",-1.))>=0.
		if not check(is_instance_valid(echo.visitor) and echo.distant==dist and echo.visitor.appearance==c.public.five_day.world.actors.alley_figure.skin,"the previous night's runner follows at a distance set by the gate"): return false
		var at=echo.visitor.global_position+Vector3.UP*1.58
		print("PORCH ",echo.distant," at=",at-c.ORIGIN," eye=",v.camera.global_position-c.ORIGIN," caller=",kit.tote.global_position-c.ORIGIN," projected=",v.camera.unproject_position(at)/root.get_visible_rect().size)
		await capture_endpoint("shoulder")
		key(KEY_SHIFT); await step(22)
		key(KEY_SHIFT,false); await step(19)
		check(not is_instance_valid(echo.visitor) and not c.public.five_day.done.has("hospital") and not c.model.flag("home_door_open"),"a second look clears the sighting, not the verification or the door")
		await capture_endpoint("alone")
	key(KEY_TAB); key(KEY_TAB,false); await step(8)
	if not check(not v.lens.visible and v.talking.is_empty() and c.panel.visible and c.modal_key=="handbook","Tab returns the eye to the working handset"): return false
	if not await phone("hospital"): return false
	return check(c.public.five_day.world.hospital_visit.verified and c.public.evidence.get("five_hospital_callback",{}).get("text","").contains(c.five_day.hospital.carrier.label.text),"independent callback gives evidence before deciding")

func route():
	if not check(current_endpoint()=="D3-01" and c.public.five_day.done.is_empty(),"actual third morning before the knock"): return
	original=cloth()
	if not check(original==1,"original folded canvas from the laundry"): return
	process_frame.connect(watch)
	await visit()
	process_frame.disconnect(watch)

func visit():
	if not await investigate(): return
	if not await viewer(): return
	await capture_endpoint("reply")
	if keep:
		key(KEY_2); key(KEY_2,false)
	else:
		if not check(click_response(0),"hit the displayed answer with the mouse"): return
	await step(35)
	if not check(c.public.five_day.branches.get("donation","")==("decline" if keep else "donate"),"one press commits just the chosen response"): return
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(12)
	if not check(c.actions.talking.is_empty() and p.camera.current and not game.ui_block,"Esc frees the camera and keyboard"): return
	if keep:
		if not check(current_endpoint()=="D3-02" and cloth()==original and not c.public.five_day.world.hospital_visit.placed,"refusal keeps the bundle and still receives the call"): return
		if not await wait_actor("hospital_logistics","left"): return
		check(not thud and not rustle and not bag and not c.model.flag("home_door_open"),"no empty handoff or opened door on the refusal path")
		return
	if not await wait_actor("hospital_logistics","backed_off"): return
	var delivery=c.State.FiveDay.objective(c.public,p.peer_id)
	if not check(not c.model.flag("home_door_open") and "打开前门" in delivery and "绿箱" in delivery,"once the courier steps back the closed door is the next interaction"): return
	var kit=c.five_day.hospital.carrier
	if not check(p.inventory.equipped=="cloth" and not bag and cloth()==original,"offer holds the actual owned linen without spending it"): return
	if not check(kit.guard.collision_layer==1 and not kit.linen.visible and kit.tote.position.distance_to(kit.porch.origin)<.01,"an empty solid tote waits on the porch"): return
	if not await physical("place"): return
	await step(24)
	if not check(kit.linen.visible and cloth()==original-1 and not bag and c.aim()!="home_door" and not c.near_peephole(),"original linen enters the tote once; no door prompt behind us"): return
	await capture_endpoint("filled")
	if not await walk("entry from the porch",point("home_door")): return
	if not await walk_line("return indoors",point("home_door")+Vector3(0,0,-.9)): return
	await aim(c.targets.home_door)
	if not check(c.model.flag("home_door_open") and not c.public.five_day.world.hospital_visit.collected,"nobody picks up before the door shuts"): return
	key(KEY_E); key(KEY_E,false); await step(99)
	if not check(current_endpoint()=="D3-02" and not c.model.flag("home_door_open"),"door closure resolves the exchange without another choice"): return
	if not await wait_actor("hospital_logistics","left"): return
	# The simulation can publish 'left' between two presentation ticks.
	# Inspect the first rendered state that consumed the departure.
	await process_frame; await process_frame
	check(collected and not kit.visible and kit.guard.collision_layer==0,"visitor and loaded carrier leave together, no invisible blocker")
	check(thud and rustle and pose,"heard both contacts and saw a moving lid")

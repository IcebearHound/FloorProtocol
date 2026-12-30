extends SceneTree
## Actual facility player, sleeve, authority, keyboard and pickup ray.
## Collect the first recording at its authored station; grant only the final case.
const Pointer=preload("res://dev/qa_maintenance.gd").TestPointer
var game
var p
var folder: String
var failures=[]
var count=0

func _initialize(): call_deferred("run")

func check(ok: bool,label: String) -> bool:
	count+=1
	if not ok:
		failures.append(label)
		print("FAIL ",label)
	return ok

func shot(label: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	if img.get_height()>540: img.resize(roundi(540.*img.get_width()/img.get_height()),540,Image.INTERPOLATE_LANCZOS)
	img.save_webp(folder.path_join(label+".webp"),true,.93)

func key(code: int):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code; event.physical_keycode=code; event.pressed=down
		Input.parse_input_event(event)
		await process_frame; await process_frame

func ready_hand():
	await create_timer(.72).timeout
	for i in 90:
		if not p.inventory.busy(p) and p.held_item.phase=="ready": break
		await physics_frame
	await process_frame; await process_frame

func click(control: Control,where: Vector2=Vector2.INF,button=MOUSE_BUTTON_LEFT):
	var at=control.get_global_transform_with_canvas()*(control.size*.5 if where==Vector2.INF else where)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=at; event.global_position=at; event.button_index=button; event.pressed=down
		root.push_input(event,true)
		await process_frame
	await process_frame

func rotate_item(mat):
	var at=mat.get_global_transform_with_canvas()*(mat.size*.5)
	var start=mat.yaw
	var hold=InputEventMouseButton.new()
	hold.button_index=MOUSE_BUTTON_LEFT; hold.pressed=true; hold.position=at; hold.global_position=at
	root.push_input(hold,true); await process_frame
	var move=InputEventMouseMotion.new()
	move.relative=Vector2(36,-8); move.position=at+move.relative; move.global_position=move.position
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true); await process_frame
	var release=hold.duplicate()
	release.position=move.position; release.global_position=move.position; release.pressed=false
	root.push_input(release,true); await process_frame
	check(not mat.turning and not mat.enlarged and absf(mat.yaw-start)>.1,"drag rotates without opening lens")

func backpack():
	await key(KEY_B)
	var bag=game.hud.backpack
	if not check(bag.visible and is_instance_valid(bag.inspection),"B opens inspection"): return
	var mat=bag.inspection
	for i in p.inventory.ORDER.size():
		var item=p.inventory.ORDER[i]
		if item in ["phone","powerbank"] and not game.campaign.enabled:
			check(not bag.cell(i).has_area() and not p.inventory.available(item,p),"not issued this shift: "+item)
			continue
		await click(game.hud.canvas,bag.cell(i).get_center())
		check(mat.current==item and is_instance_valid(mat.rig) and not mat.rig.has_meta("unregistered"),"preview "+item)
		if item=="aid":
			var old=p.supplies.get("aid",0)
			var exposure=p.exposure
			p.supplies.aid=1; p.exposure=20.
			var use_area=bag.command_rect(1)
			var drop=bag.command_rect(2)
			p.exposure=0.
			check(use_area.has_area() and not bag.command_rect(1).has_area() and drop==bag.command_rect(2) and not drop.intersects(use_area),"cancelled verb cannot turn into drop")
			await click(game.hud.canvas,use_area.get_center())
			check(game.state.get("ground",{}).is_empty() and p.supplies.aid==1,"click through retiring verb")
			p.supplies.aid=old; p.exposure=exposure
		if item=="tapes":
			var deck=game.hud.recorder
			await shot("bag-tapes")
			await click(game.hud.canvas,bag.command_rect(1).get_center())
			if check(deck.open and deck.voice.playing and deck.selected==0 and bag.visible,"play the original without closing the bag"):
				await shot("tape-tray")
				await click(deck.face.run)
				check(deck.held and deck.voice.stream_paused,"physical Pause key")
				await key(KEY_G)
				check(p.inventory.tape_ids==["tape_0"] and game.state.get("ground",{}).is_empty(),"deck catches drop key")
				await key(KEY_ESCAPE)
				check(not deck.open and bag.visible and not deck.playing and game.ui_block,"Esc closes only the deck")
		if item=="terminal":
			await shot("backpack")
			await rotate_item(mat)
			await click(mat.lens)
			check(mat.enlarged,"open close-up")
			await click(mat,mat.size*.5,MOUSE_BUTTON_WHEEL_UP)
			check(mat.magnification>1.,"wheel zoom")
			await shot("lens")
			await key(KEY_G)
			check(game.state.get("ground",{}).is_empty(),"lens does not pass G to bag")
			await key(KEY_ESCAPE)
			check(bag.visible and not mat.enlarged and mat.magnification==1.,"return to selection")
	await key(KEY_B); await ready_hand()
	check(not bag.visible and not is_instance_valid(mat),"release inspection on close")

func recording():
	var scene=game.world.dressing.collected_nodes
	for i in 5:
		var anchor=scene["tape_"+str(i)]
		check(anchor.has_node("Held_tapes/Casting") and not anchor.has_node("Voice_Recorder"),"cassette at station "+str(i))
	var start=p.global_position
	var at=game.world.targets.tape_0.position
	p.global_position=Vector3(at.x,0.,at.z+1.22)
	p.yaw=0.; p.pitch=atan2(at.y-1.64,1.22)
	await create_timer(.31).timeout
	await shot("recording")
	if check(p.aim_target()=="tape_0","aim at first tape"):
		game.expedition.on_hold(p,"tape_0",2.7)
		await process_frame; await process_frame
		check(p.inventory.tape_ids==["tape_0"] and not scene.tape_0.visible,"collect physical original")
	p.global_position=start; p.pitch=0.

func run():
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): quit(2); return
	root.unfocusable=true
	game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"; root.add_child(game)
	await process_frame; await process_frame
	game.start_solo()
	game.pointer=Pointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.director.automatic=false; game.monsters.automatic=false
	p=game.local_player
	await ready_hand()
	await recording()
	await backpack()
	for key_id in ["badge","terminal","tapes","case"]:
		if key_id=="case":
			game.state.case_carrier=p.peer_id
			check(not p.inventory.USE_ACTIONS.has("case"),"only G and the explicit bag command put down a file")
			game.state.archive_done=true
		p.pitch=0.
		p.yaw=.79 if key_id=="terminal" else -.31 if key_id=="tapes" else 0.
		game.request_action("inventory_equip",key_id)
		await ready_hand()
		var item="cargo" if key_id=="case" else key_id
		var shown=p.arm_motion.item_models.get(item)
		print("GEAR ",key_id," shows=",p.held_item.current," hand=",p.inventory.equipped)
		if not check(is_instance_valid(shown) and shown.is_visible_in_tree(),key_id+" close up"): break
		check(p.arm_motion.hand.visible(),key_id+" close-up hand")
		if item!="cargo":
			check(p.equipment.items[key_id].get_node("Casting").mesh==shown.get_node("Casting").mesh,key_id+" same actor casting")
		if item=="tapes":
			check(shown.get_node("Casting").mesh==game.world.dressing.collected_nodes.tape_0.get_node("Held_tapes/Casting").mesh,"original and held casting")
		await shot(key_id+"-held")
		await key(KEY_G)
		await ready_hand()
		if not check(not shown.visible and not p.inventory.available(key_id,p),key_id+" removed from the hand"): break
		if item=="cargo":
			check(game.state.case_ground and game.director.dossier.visible and game.director.dossier.serial.text==shown.serial.text,"same numbered binder")
			check(not game.director.case_label.visible,"beacon does not obscure nearby cover")
			p.pitch=-1.36; await create_timer(.25).timeout
			await shot("case-ground")
			break
		var rows=game.state.get("ground",{})
		if not check(rows.size()==1 and game.ground.visuals.size()==1,key_id+" one floor object"): break
		var id=rows.keys()[0]
		var body=game.ground.visuals[id]
		if key_id=="tapes":
			check(body.get_node("Archive").text.ends_with(game.ground.tape_number(rows[id])),"floor cassette identifies the dropped original")
		var at=game.ground.position(rows[id])
		var box=game.world.library.bounds(body)
		check(absf(box.position.y-at.y)<.002 and body.global_basis.z.normalized().dot(Vector3.UP)>.999,key_id+" rests face up")
		check(body.global_basis.y.normalized().dot(Vector3.FORWARD.rotated(Vector3.UP,p.yaw))>.999,key_id+" faces dropper")
		check(body.get_node("Casting").mesh==shown.get_node("Casting").mesh,key_id+" same casting on floor")
		var d=at-p.camera.global_position
		p.yaw=atan2(-d.x,-d.z); p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
		await create_timer(.22).timeout
		await shot(key_id+"-ground")
		check(game.ground.target(p)==id,key_id+" in reach")
		await key(KEY_E); await ready_hand()
		check(rows.is_empty() and game.ground.visuals.is_empty() and p.inventory.available(key_id,p),key_id+" recovered")
	check(p.inventory.tape_ids==["tape_0"] and game.state.tapes==["tape_0"],"drop preserves personal tape and team history")
	print("GEAR ",count," checks; ",failures.size()," failures")
	game.return_menu()
	await process_frame
	quit(1 if failures.size() else 0)

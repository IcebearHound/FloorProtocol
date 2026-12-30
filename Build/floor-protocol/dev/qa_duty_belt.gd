extends "res://dev/qa_maintenance.gd"
## The last numbered stack is an aid pack, and the player needs one.
## Use changes the real host counts, so reading the label is insufficient.
var bag
var belt
var hand
var kits

func wheel(clicks: float):
	var ev=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_WHEEL_DOWN if clicks>0. else MOUSE_BUTTON_WHEEL_UP
	ev.factor=absf(clicks); ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false; root.push_input(ev,true)

func pad_cycle():
	for down in [true,false]:
		var event=InputEventJoypadButton.new()
		event.button_index=JOY_BUTTON_DPAD_DOWN; event.device=11; event.pressed=down
		root.push_input(event,true)
		await process_frame

func settle(item: String):
	var stop=Time.get_ticks_msec()+1250
	while (belt.deadline or hand.equipped!=item or hand.busy(p)) and Time.get_ticks_msec()<stop:
		await process_frame
	if hand.equipped!=item:
		print("BELT wanted ",item," received ",hand.equipped," pending ",belt.choice," busy ",hand.busy(p))

func arm(item: String):
	bag.equip(item)
	await settle(item)
	check(hand.equipped==item,"held directly from the bag: "+item)

func photo(label: String):
	if DisplayServer.get_name()=="headless": return
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(dir.path_join(label+".webp"),false,.951)

func drill():
	p=game.local_player
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	game.monsters.automatic=false; game.director.automatic=false
	await floor_test.wait(.55)
	bag=c.campaign_inventory
	belt=bag.belt
	hand=p.inventory
	kits=2
	p.health=p.max_health()-33.
	p.supplies.aid=kits
	hand.counts.fuse=2; game.state.team_fuses=2
	hand.tape_ids=["tape_0"]
	game.state.tapes=["tape_0"]
	game.state.case_carrier=p.peer_id
	bag.reconcile()
	bag.assign("quick",3,{"item":"aid"})
	await tap(KEY_4)
	await settle("aid")
	if not check(hand.equipped=="aid" and bag.selected==3,"quick 4 really selects medicine"): return
	await arm("fuse")
	print("BELT FUSE entry=",hand.equipped," selected=",bag.quick[bag.selected]," use=",bag.use_target("fuse")," hp=",p.health," packs=",p.supplies.aid)
	await tap(KEY_T)
	await floor_test.wait(.25)
	print("BELT FUSE after T hand=",hand.equipped," hp=",p.health," packs=",p.supplies.aid)
	if not check(p.supplies.aid==kits and p.health==p.max_health()-33. and hand.equipped=="none" and hand.counts.fuse==2,"T on fuse stows it, not a dose from slot four"): return
	await settle("none")
	await tap(KEY_T)
	check(hand.equipped=="none" and p.supplies.aid==kits,"no dose from an invisible slot")
	await arm("case")
	await tap(KEY_T); await floor_test.wait(.19)
	check(game.state.case_carrier==p.peer_id and p.supplies.aid==kits and hand.equipped=="case","T neither drops the file nor spends medicine")
	await arm("tapes")
	await tap(KEY_T); await floor_test.wait(.22)
	if not check(not game.hud.recorder.open and game.hud.recorder.playing and game.hud.recorder.last==0 and p.supplies.aid==kits and hand.tape_ids==["tape_0"],"T plays the original tape"): return
	await photo("review")
	await tap(KEY_G)
	await floor_test.wait(.84)
	var pins=game.guidance.entries.filter(func(row):return row.key.begins_with("loose_tapes_"))
	if not check(pins.size()==1 and pins[0].optional and pins[0].label.contains("01") and game.state.tapes==["tape_0"],"recover the actual dropped reel without reopening the archived goal"): return
	var here=p.position
	floor_test.pose(here,pins[0].pos)
	await floor_test.wait(.15)
	await tap(KEY_E)
	await floor_test.wait(.83)
	check(hand.tape_ids==["tape_0"] and not game.guidance.entries.any(func(row):return row.key==pins[0].key),"recovered original retires its exact marker")
	floor_test.pose(here,here+Vector3(0,1.6,-4.))
	await arm("none")
	bag.assign("quick",1,{"item":"fuse"})
	bag.assign("quick",4,{"item":"tapes"})
	bag.assign("quick",5,{"item":"case"})
	var before=hand.serial
	wheel(.4); wheel(.6)
	if not check(belt.visible and belt.choice=="fuse" and hand.serial==before,"fractional wheel chooses slot two, not the old catalogue"): return
	var shown=["none","fuse","aid","tapes","case"]
	if bag.quick[0]=="phone": shown.insert(1,"phone")
	check(belt.arc_items==shown and belt.amounts.fuse==hand.counts.fuse and belt.bindings[3]=="aid","show the full duty belt, preserve slot numbers and stack size")
	wheel(1.); wheel(1.)
	check(belt.choice=="tapes","one spin skips blank cells and phone")
	await settle("tapes")
	check(hand.equipped=="tapes" and hand.serial==before+1 and not game.hud.recorder.open,"one raise, no accidental playback")
	await photo("reel")
	wheel(1.)
	await tap(KEY_B)
	await floor_test.wait(.36)
	check(c.panel.visible and not belt.visible and hand.equipped=="tapes","opening inventory interrupts preview")
	await photo("satchel")
	await tap(KEY_ESCAPE)
	await floor_test.wait(.38)
	await tap(KEY_N)
	await settle("case")
	check(hand.equipped=="case" and game.state.case_carrier==p.peer_id,"N cycles to the carried case")
	await pad_cycle()
	await settle("none")
	check(hand.equipped=="none" and game.state.case_carrier==p.peer_id,"D-pad down reaches the empty hand and preserves custody")
	for i in [1,3,4,5]: bag.return_to_bag(i)
	wheel(1.)
	await settle("flashlight")
	check(hand.equipped=="flashlight","auto belt returns when assignments leave")
	wheel(1.)
	await settle("fuse")
	check(hand.equipped=="fuse","owned quest stacks are included by default")
	await photo("fuses")
	p.hidden=true; wheel(1.); await floor_test.wait(.28); p.hidden=false
	check(hand.equipped=="fuse","locker keeps the same hand")
	await arm("aid")
	wheel(-1.); await tap(KEY_T)
	await floor_test.wait(.28)
	check(p.supplies.aid==kits,"pressing use mid-spin cannot spend the previous item")
	await settle(hand.equipped)
	var left=bag.contents()
	wheel(1.); await tap(KEY_G)
	await floor_test.wait(.47)
	check(bag.contents()==left,"no stale drop during an unresolved flick")
	await arm("aid")
	await tap(KEY_T)
	await floor_test.wait(.3)
	check(p.health==p.max_health() and p.supplies.aid==kits-1,"deliberate use treats exactly once")

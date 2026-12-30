extends "res://dev/qa_hallway_hud.gd"
## Rendered, isolated D1. No seed save, grants, charges or live player profile.
## --script res://dev/qa_clinic_windows.gd -- --development --five-day-dev
const Desk=preload("res://scripts/campaign/clinic_windows.gd")
const Life=preload("res://scripts/campaign/neighborhood_life.gd")
const WINDOWS=[Desk.FRONT,Desk.FEE,Desk.RX,Desk.DRAW,Desk.LAB]
var shots=[]
var staff=[]

func capture(label: String):
	await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	var saved=frame and not frame.is_empty() and frame.save_webp(dir.path_join(label+".webp"),false,.94)==OK
	if check(saved,"capture "+label): shots.append(label)

# Use a survey camera for the wide views only. Player approach, choices
# and the shop below are all captured through the actual gameplay cameras.
func vista(label: String,path: String,eye: Vector3,look: Vector3,fov: float=62.):
	var room=c.map.get_node(path)
	var lens=Camera3D.new()
	lens.cull_mask=p.camera.cull_mask
	lens.environment=c.environment
	lens.fov=fov
	lens.near=.04
	var shown=[c.ui.visible,game.hud.visible,p.avatar.visible]
	c.ui.hide(); game.hud.hide(); p.avatar.hide()
	room.add_child(lens)
	lens.global_position=room.to_global(eye)
	lens.look_at(room.to_global(look))
	lens.current=true
	for i in 6: await process_frame
	await capture(label)
	p.camera.current=true
	lens.free()
	c.ui.visible=shown[0]; game.hud.visible=shown[1]; p.avatar.visible=shown[2]

func ask(key: String,value: String,expected: String,label: String):
	var action=c.actions
	for choice in action.options:
		if choice.station!=key or choice.action!=Desk.QUERY or choice.value!=value: continue
		action.submit_choice(action.choice_id(choice))
		action.textbox.complete()
		check(action.talking==key and expected in action.textbox.source_text,"heard "+expected+" at "+key)
		await capture(label)
		return
	check(false,key+" missing reply "+value)

func visit(key: String):
	var target=c.targets[key]
	var stand=target.get_parent().to_global(target.get_meta("approach"))
	p.velocity=Vector3.ZERO
	await aim_at(stand,key)
	await capture("near-"+key)
	if not check(c.aim()==key and c.Reach.accessible(p,target),"direct ray "+key): return
	var at=p.global_position
	var back=target.global_position-target.global_basis*target.get_meta("public_side")*.45
	back.y=at.y
	p.global_position=back
	check(not c.Reach.accessible(p,target),"refuse staff side "+key)
	p.global_position=at
	await tap(KEY_Q if key==Desk.RX else KEY_E)
	var action=c.actions
	if not check(action.talking==key,"speak at "+key):
		if c.panel.visible: c.close_panel()
		action.finish(); return
	var actor=action.dialogue_actor
	check(is_instance_valid(actor) and actor.is_visible_in_tree() and actor not in staff and actor==action.DialogueActor.for_station(c,key,false),"on-duty speaker "+key)
	staff.append(actor)
	if is_instance_valid(actor) and key!=Desk.RX:
		var seat: Vector3=target.get_parent().to_local(actor.global_position)
		var inset: float=target.position.z-seat.z
		var height=.26 if key in [Desk.DRAW,Desk.LAB] else .425
		check(actor.locomotion=="seated" and absf(seat.x-target.position.x)<.07 and absf(seat.y-height)<.06 and inset>.71 and inset<1.1,"seated at own counter "+key)
		if key==Desk.FEE: check(actor.appearance=="cast/psx/Character_37_Female","cashier in blue uniform")
	match key:
		Desk.FRONT:
			await ask(key,"route","101","01-triage")
			await ask(key,"cost","三号","01-wrong-window")
		Desk.FEE:
			await ask(key,"quote",Desk.Money.money(c.social.cents()),"02-balance")
			for item in Desk.Till.goods(c.public,Desk.RX):
				check(Desk.Till.Catalog.title(item) in action.textbox.source_text,"quoted "+item)
		Desk.RX:
			check(action.options[0].action=="civic_info","original pharmacy witness first")
			await ask(key,"cost","二号","03-wrong-window")
		Desk.DRAW: await ask(key,"sample","五号","04-sampling")
		Desk.LAB: await ask(key,"results","204","05-records")
	await tap(KEY_ESCAPE)
	action.finish()
	if key==Desk.RX:
		await tap(KEY_E)
		check(c.modal_key==c.Till.KEY and is_instance_valid(c.counter) and c.counter.station==key,"only 03 opens the real pharmacy")
		await create_timer(.25).timeout
		await capture("03-till")
		c.close_panel()

func drill():
	if not check(DisplayServer.get_name()!="headless","requires a rendered viewport"): return
	if not check(WINDOWS.all(func(key):return c.targets.has(key)) and Desk.outpatient(c.public),"five windows on first morning"): return
	var wallet=c.social.cents()
	var bag=c.campaign_inventory.contents().duplicate(true)
	await vista("home-calendar",Life.HOME,Vector3(-4.28,5.43,.88),Vector3(-5.398,5.29,-1.82))
	await vista("home-breakfast",Life.HOME,Vector3(3.47,2.19,1.56),Vector3(3.57,1.47,.06))
	await vista("home-sofa",Life.HOME,Vector3(5.265,1.81,4.013),Vector3(4.285,1.11,2.773),66.)
	await vista("community-mail","Buildings/NPCResidence/PostBoxes",Vector3(.09,.38,1.49),Vector3(0,.14,0))
	await vista("diner-tea","BreakfastService",Vector3(-95.66,2.09,-77.38),Vector3(-96.31,1.434,-78.37))
	await vista("grocer-tea","TillFittings",Vector3(3.11,2.42,-75.48),Vector3(4.54,1.96,-75.98))
	await vista("laundry-cloth","WashHouse",Vector3(-44.88,2.21,-74.47),Vector3(-44.39,1.64,-73.03))
	await vista("01-03-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await vista("01-02-open",Life.LOBBY,Vector3(-6.92,1.59,8.22),Vector3(-6.94,1.47,5.87),55.)
	await vista("01-02-queue",Life.LOBBY,Vector3(-6.87,1.76,8.95),Vector3(-6.94,.81,6.23),72.)
	await vista("03-open",Life.LOBBY,Vector3(6.82,1.58,7.88),Vector3(10.,1.43,7.15),49.)
	await vista("waiting",Life.LOBBY,Vector3(-9.44,1.51,7.09),Vector3(-11.49,.72,7.14),67.)
	await vista("101-doctor",Life.LOBBY,Vector3(-3.09,1.51,-1.92),Vector3(-3.41,1.04,-3.48))
	await vista("105-infusion",Life.LOBBY,Vector3(8.02,1.56,-6.33),Vector3(8.58,1.18,-8.85))
	await vista("04-05-open",Life.LABS,Vector3(-5.9,1.57,-3.31),Vector3(-5.93,1.26,-6.13))
	await vista("04-05-queue",Life.LABS,Vector3(-5.9,1.76,-2.44),Vector3(-5.93,.79,-5.82),70.)
	await vista("203-children",Life.LABS,Vector3(7.04,1.55,3.95),Vector3(9.31,1.22,2.5))
	await vista("nurse-station",Life.WARD,Vector3(-.86,1.58,.54),Vector3(0,1.375,3.39))
	await vista("beds-13-15",Life.WARD,Vector3(8.56,1.61,5.74),Vector3(8.68,1.,2.49))
	for key in WINDOWS: await visit(key)
	check(wallet==c.social.cents() and bag==c.campaign_inventory.contents(),"inquiries never settle or issue stock")
	var saved=c.model.data.duplicate(true)
	c.State.FiveDay.enter(c.model,"D1-04")
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	await process_frame
	for key in Desk.INQUIRIES:
		check(not c.targets[key].collision_layer and not c.actions.DialogueActor.for_station(c,key,false).is_visible_in_tree(),"closed shift "+key)
	await vista("02-paused",Life.LOBBY,Vector3(-6.92,1.59,8.22),Vector3(-6.94,1.47,5.87),55.)
	await vista("04-05-paused",Life.LABS,Vector3(-5.9,1.57,-3.31),Vector3(-5.93,1.26,-6.13))
	var fee=c.targets[Desk.FEE]
	await aim_at(fee.get_parent().to_global(fee.get_meta("approach")),Desk.FEE)
	check(c.aim()!=Desk.FEE and not c.Reach.accessible(p,fee),"no prompt or reach through shutter")
	await capture("02-no-service")
	await visit_on_duty()
	c.State.FiveDay.enter(c.model,"D5-01")
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	var rx=c.targets[Desk.RX]
	await aim_at(rx.get_parent().to_global(rx.get_meta("approach")),Desk.RX)
	check(not Desk.Till.available(c.public,Desk.RX) and c.aim()!=Desk.RX and not c.Reach.accessible(p,rx),"trading stopped at 03")
	await capture("03-paused")
	c.model.data=saved
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	check(WINDOWS.all(func(key):return c.targets[key].collision_layer&4) and staff.size()==5,"five attendants and counters reopen")
	var report={"shots":shots,"checks":floor_test.checks,"failed":floor_test.failed}
	FileAccess.open(dir.path_join("clinic-windows.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_WINDOWS_OK shots=",shots.size())
	else: print("CLINIC_WINDOWS_FAILED ",floor_test.failed)

func visit_on_duty():
	var front=c.targets[Desk.FRONT]
	await aim_at(front.get_parent().to_global(front.get_meta("approach")),Desk.FRONT)
	await tap(KEY_E)
	if check(c.actions.talking==Desk.FRONT,"duty nurse remains at 01"):
		await ask(Desk.FRONT,"cost","二号暂停","01-duty")
	check(Desk.Till.available(c.public,Desk.RX) and c.targets[Desk.RX].collision_layer&4,"evening dispensary keeps existing hours")
	c.actions.finish()

extends "res://dev/qa_five_day_continuous.gd"
## D5-02 -> D5-03: actual drawer, sightline, tactile map and all three catches.
var u
var heard=false

func tap(code: int):
	key(code); key(code,false)

func diagram() -> Control:
	return c.panel_body.find_child("MapPin1",true,false).get_parent()

func test_drawer() -> bool:
	if not await walk_target("original lower tool cabinet",u.CABINET,point("blue_folder")): return false
	var cabinet=c.wardrobe.cabinets.rig(u.CABINET)
	await aim(c.targets[u.CABINET])
	if not check(c.aim()==u.CABINET and c.five_day.hint(c.aim()).contains("[ E ]"),"only the primary drawer action is shown"): return false
	await capture_endpoint("cabinet")
	c.request("five_act","D5-02/folder","blue_folder")
	await step(3)
	if not check(not c.public.five_day.done.has("folder"),"closed drawer cannot grant the blueprint"): return false
	tap(KEY_E); await step(99)
	if not check(u.drawer_ready() and not game.ui_block and not c.panel.visible,"E opens the real drawer without a menu"): return false
	check(c.goal_text()=="拿走蓝色文件夹","an open drawer retires the search clue without an extra receipt")
	check(cabinet.drawers[0].node.position.distance_to(cabinet.drawers[0].rest)>.30 and cabinet.drawers[1].node.position.is_equal_approx(cabinet.drawers[1].rest),"only bottom drawer slides")
	tap(KEY_ESCAPE); await step(103)
	if not check(not u.drawer_ready() and u.fittings.tray.collision_layer==0 and not c.public.five_day.done.has("folder"),"Esc closes it without taking a document"): return false
	tap(KEY_E); await step(101)
	await aim(u.archive.get_node("FolderFront"))
	if not check(c.aim()==u.CABINET and u.drawer_ready(),"ordinary F reopens, reticle finds folder on moving tray"): return false
	check(not c.five_day.physical_sources.has("D5-02/folder/blueprint"),"no unmoving duplicate on the shelf")
	await capture_endpoint("folder")
	var inv=c.campaign_inventory
	var before=inv.quick.duplicate()
	var held=p.inventory.equipped
	tap(KEY_E); await step(14)
	check(u.fittings.folder_sound.playing,"paper foley at cabinet")
	await step(77)
	var own=preload("res://scripts/campaign/physical_items.gd").owned(c.public,p.peer_id)
	if not check(int(own.get("blueprint",0))==1 and not u.archive.visible and u.fittings.tray.collision_layer==0 and cabinet.opening<.05 and not game.ui_block,"one copy goes to the player, drawer closes, player keeps control"): return false
	if not check(inv.quick[0]=="blueprint" and inv.buttons[0].item=="blueprint" and inv.quick.count("blueprint")==1 and "blueprint" not in inv.order and p.inventory.equipped==held,"the original appears once in slot 1 without changing hands"): return false
	if before[0]!="":
		var spare=before.find("")
		check(inv.quick[spare]==before[0] if spare>=0 else before[0] in inv.order,"previous shortcut moves to a spare slot or back to the bag")
	tap(KEY_1); await step(40)
	return check(p.inventory.equipped=="blueprint" and not game.ui_block,"1 takes out the original without opening a panel")

func test_map() -> bool:
	if not await walk("bypass_indicator",point("bypass_indicator")): return false
	await aim(c.targets.five_bypass_indicator)
	check(c.aim()=="five_bypass_indicator" and u.fittings.box.visible and u.fittings.windows[0][1].text=="失电" and u.fittings.windows[1][1].text=="未锁","separate power and latch flags on real instrument")
	await capture_endpoint("tell")
	await step(92)
	if not check(c.public.five_day.done.has("indicator"),"looking at wall instrument advances observation"): return false
	tap(KEY_R); await step(8)
	if not check(c.modal_key=="five_archive" and c.panel.visible,"R unfolds map without phone detour"): return false
	var d=diagram()
	if not check(d.note.text.contains("车站") and d.note.text.contains("断路器") and d.note.get_line_count()<=2,"default sheet shows why the evacuation route is blocked and where to repair it"): return false
	await capture_endpoint("fault")
	tap(KEY_3); await step(3)
	check(d.selected==2 and d.note.text.contains("手轮"),"numbered pin identifies gate drive")
	tap(KEY_5); await step(4); tap(KEY_R); await step(8)
	var paused=u.read_seconds()
	await step(16)
	check(not c.panel.visible and paused>0 and paused<5. and is_equal_approx(u.read_seconds(),paused),"folding map stops the per-person trace")
	tap(KEY_R); await step(5); d=diagram()
	tap(KEY_1); await step(5)
	check(not u.knows_route(),"an entrance from a closed sheet cannot pair with a new exit")
	tap(KEY_5); tap(KEY_4); tap(KEY_1); await step(5)
	check(not u.knows_route(),"municipal isolation gate is not a shortcut to the train")
	if not await opening_click(d.tabs[4],"mark hatch"): return false
	check(d.selected==4 and d.tracing,"physical mouse click marks real hatch on plan")
	await capture_endpoint("first")
	if not await opening_click(d.tabs[0],"mark exit"): return false
	if not check(u.traced() and u.read_seconds()<5. and d.progress==1.,"marking the two endpoints verifies the route before automatic trace, without forging time"): return false
	await capture_endpoint("map")
	tap(KEY_ESCAPE); await step(8)
	return check(not c.panel.visible and not game.ui_block,"Esc returns to the same wall instrument")

func test_catches() -> bool:
	if not await walk("hatch",point("hatch")): return false
	var h=c.five_day.hatch_struggle
	var port=u.port
	var fixed=[port,port.cap,h.pin_visual,h.fittings.latch,h.rod_supports,h.rod_rack]
	for row in h.fittings.pads: fixed.append(row.shoe)
	for lock in u.lock_fittings: fixed.append(lock.get_node("LockNumber"))
	if not check(fixed.all(func(part): return part.is_visible_in_tree()) and port.travel==0.,"IDs, closed port, sockets, lever and shoes exist before inspecting the blueprint route"): return false
	if not check(c.targets.five_evac_view.collision_layer==0 and h.edges.all(func(key): return c.targets[key].collision_layer==0),"dormant port and pedals do not intercept survey rays"): return false
	await aim(c.targets.five_hatch); tap(KEY_E); await step(12)
	if not check(c.public.five_day.done.has("route"),"entrance verified against the route"): return false
	await capture_endpoint("lid")
	for i in [2,2,0,1]:
		var k=u.lock_anchors[i]
		await aim(c.targets[k])
		if not check(c.aim()==k,"actual independent aim on fitting "+str(i+1)): return false
		tap(KEY_E); await step(24)
		if i==2:
			check(u.state().locks.size()==1 and u.fittings.tests[2].pin.position.x>u.fittings.tests[2].x+.04,"old lock slides loose, duplicate inspection does not count twice")
		if i==0:
			check(u.state().locks.size()==2 and is_equal_approx(u.fittings.tests[0].pin.position.x,u.fittings.tests[0].x),"sound catch snaps back and holds")
			await capture_endpoint("tested")
	for tick in 72:
		if u.fittings.response.playing: heard=true
		await step()
	check(heard,"third fitting elicits an answer below the floor")
	check(fixed.all(func(part): return is_instance_valid(part) and part.is_visible_in_tree()),"the same fittings remain after all three catches")
	return check(c.public.five_day.event=="D5-03" and u.state().locks.size()==3 and not game.ui_block,"all three fittings finish without another click in space")

func route():
	u=c.five_day.underground
	var ref=c.five_day.refuge
	for door in ref.DOORS:
		var part=ref.fittings[door]
		check(part.is_visible_in_tree() and part.state==0 and c.targets[ref.targets[door]].collision_layer==0 and not ref.stopped(ref.DOORS[door]),"the overnight fitting is mounted but does not catch the door or reticle: "+door)
	if not await test_drawer(): return
	if not await test_map(): return
	if not await test_catches(): return
	check(c.model.valid(c.model.data),"survey and route are save-valid")

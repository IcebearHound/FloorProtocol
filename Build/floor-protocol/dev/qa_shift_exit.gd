extends SceneTree
## The independent desk shift ends at the lift. Only the campaign may
## activate the station, including after loading a pre-pulse checkpoint.
var game
var failed=0

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	if not ok:
		failed+=1
		push_error(label)
	else: print("PASS ",label)

func run():
	var profile=OS.get_environment("APPDATA").replace("\\","/").simplify_path()
	if not profile.contains("/FloorProtocol-prepare-user-") or not OS.get_user_data_dir().simplify_path().begins_with(profile+"/"):
		push_error("Use a disposable preparation profile")
		quit(2)
		return
	game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"
	root.add_child(game)
	await process_frame
	await process_frame
	check(game.phase=="menu","no direct train on startup")
	game.start_solo()
	var s=game.state
	var p=game.local_player
	p.position=Vector3(0,0,18)
	s.case_delivered=true; s.elevator_called=true; s.elevator_ready_at=s.elapsed+18.
	s.orders_done=s.orders_required
	s.power_done=true; s.archive_done=true; s.reception_done=true
	for key in game.world.wing.RELAY_POS: s.wing_relays[key]=true
	check(game.objectives_done(),"completed shift fixture")
	game.subway.begin()
	check(not game.subway.active() and not game.world.targets.has("metro_depart"),"no shift transfer even with all jobs done")
	game.director.on_hold(p,"exit",2.1)
	check(game.phase=="playing","must wait for the lift")
	s.elapsed+=19.
	game.roster[77]={"name":"同事","role":2,"skin":p.skin}
	game._spawn_player(77)
	game.players[77].position=Vector3(0,0,5)
	game.director.on_hold(p,"exit",2.1)
	check(game.phase=="playing","must gather the whole party")
	game.players[77].position=Vector3(1,0,18)
	game.director.on_hold(p,"exit",2.1)
	check(game.phase=="result" and s.result=="success" and not game.subway.enabled,"lift closes the shift without a platform")
	game.return_menu()
	await process_frame
	var c=game.campaign
	game.campaign_loading.select_save_path("user://qa-campaign-transfer.json")
	c.model.begin_five_day(909147)
	c.model.transition("facility")
	check(c.model.save_game(),"facility fixture saved")
	await game.campaign_loading.begin(true)
	if game.guidance.campaign_facility():
		await transfer(c)
	else: check(false,"campaign facility loaded")
	print("SHIFT_EXIT failures=",failed)
	game.request_quit()

func transfer(c):
	var s=game.state
	var p=game.local_player
	var car=game.subway
	s.power_done=true; s.wing_relays.relay_pump=true; s.campaign_manifest=true
	var phone=game.world.layout.frames.fallback
	p.position=phone.to_global(Vector3(0,-1.312,1.17))
	p.hold_progress=0.
	c.facility_story.hold(p,"campaign_service",3.1)
	while game.campaign_loading.busy: await process_frame
	check(car.active() and car.enabled and s.metro.has("escort"),"maintenance exit enters the campaign platform")
	if not car.active(): return
	s.elapsed+=8.
	car.tick(.1)
	var m=s.metro
	m.inspected.metro_window=true
	m.verified={"p1":true,"n0":false}
	m.erase("escort"); m.erase("reference"); m.erase("issued")
	m.actors=[{"id":0,"claim":1,"verified":"invalid"}]
	c.facility_story.checkpoint()
	check(c.facility_story.restore(),"read earlier campaign platform")
	m=game.state.metro
	check(car.active() and m.escort==-1 and m.actors.size()==2 and m.actors.all(func(a):return a.name=="林护士" and a.sample.is_empty()),"only the nurse encounter remains")
	check(m.inspected.has("metro_window") and m.verified=={"p1":true},"keep observed facts and employee registration")
	var truth=car.truth.duplicate()
	check(truth.values().count(false)==1,"one real nurse")
	c.facility_story.checkpoint()
	car.truth.clear()
	check(c.facility_story.restore() and car.truth==truth,"restoring again preserves identity")
	m=game.state.metro
	p.position=Vector3(3,0,53)
	m.facts={"destination":"南出口","red_lights":false,"window_shadow":false}
	for key in car.FACTS: m.inspected[key]=true
	car.request_depart(p)
	check(m.stage=="docked","stamps alone cannot authorize departure")
	m.escort=truth.find_key(false)
	m.actors[m.escort].mode="boarded"
	car.request_depart(p)
	check(m.stage=="departing" and car.closed_doors_receipt.get("transfer_aboard")==1,"nurse and player leave together")

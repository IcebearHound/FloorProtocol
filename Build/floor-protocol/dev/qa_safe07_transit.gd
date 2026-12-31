extends "res://dev/qa_reception.gd"
## Exercise the real intake -> meal -> morning -> car -> incident route.
## No teleport after starting the chosen fixture. The two short starts
## isolate the film handoff and a cold restart with the lift already called.
var review_folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var lift_fittings=[]

# This intake starts without a prior evacuation injury. The full campaign
# checks for a named incoming patient instead; never fabricate one here.
func safe07_chart_matches(record: Dictionary,shown: Dictionary) -> bool:
	return record.is_empty() and shown.get("record")==false and shown.get("chart")=="到站常规检查"

func capture_endpoint(tag: String="endpoint"):
	if tag in ["lift-descending","lift-brake","lift-open"]:
		var car=c.safe07.transfer.cabin if tag=="lift-descending" else c.facility_story.landing.cabin
		var parts=[car,car.car_body,car.get_node_or_null("Carriage"),car.mirror.pane,car.get_node_or_null("Clearance")]
		if tag=="lift-descending": lift_fittings=parts
		var intact=parts.all(func(part):return is_instance_valid(part) and part.is_visible_in_tree())
		check(intact and parts==lift_fittings,"same cabin, body, mirror and badge: "+tag)
	await super.capture_endpoint(tag)
	if tag=="lift-open" and DisplayServer.get_name()!="headless":
		var dock=c.facility_story.landing
		var glass=dock.cabin.mirror
		var view=Vector2(p.yaw,p.pitch)
		await aim(dock.cabin.channel)
		await super.capture_endpoint("lift-b1-interior")
		var aligned=is_instance_valid(glass.camera) and glass.camera.global_position.distance_to(glass.global_position)<.15
		check(aligned and glass.camera.cull_mask==5,"live mirror faces into the turned B1 cabin")
		check(p.avatar.visible and (p.camera.cull_mask&4)==0,"the passenger is visible only to the mirror")
		p.yaw=view.x; p.pitch=view.y
		await step(3)

func run():
	root.unfocusable=true
	if review_folder.is_empty(): review_folder="user://qa-safe07-transit"
	DirAccess.make_dir_recursive_absolute(review_folder)
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT",review_folder.path_join("transit.json"))
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP","facility")
	game=create_game(); game.name="FloorProtocol"
	game.qa_settings_path="user://transit-preferences.cfg"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign
	game.reconnect_token="qa-five-day-continuous-v6".sha256_text()
	game.display_name="流程验收"
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.model.save_path="user://qa-safe07-transit.json"
	c.model.begin_five_day(26141001)
	# Start at the train's real handover. Putting the chapter directly
	# into intake would erase the manifest, leaving no B-07 claim on file.
	c.State.FiveDay.enter(c.model,"E-02")
	if not check(c.State.FiveDay.advance_event(c.model)=="intake" and c.model.data.custody==c.model.data.supplies and c.model.data.custody.battery==3,"the original unspent train supplies are held for B-07"): quit(1); return
	var args=OS.get_cmdline_user_args()
	var short_start="--from-intercom" in args or "--resume-car" in args
	if short_start:
		c.model.transition("morning")
		c.model.act("morning","withdraw" if OS.get_environment("FLOOR_PROTOCOL_BREAKFAST")=="withdraw" else "list")
		c.model.act("morning","log")
		if "--resume-car" in args: c.model.act("morning","alarm")
	c.model.save_game()
	await game.campaign_loading.begin(true)
	if not check(c.active and c.map_kind=="intake" and is_instance_valid(game.local_player),"intake starts with a real controller"): quit(1); return
	var car=c.safe07.transfer
	var seat=car.Hall.LIFT+Vector3(.32,0,-1.44)
	check(car.restore_point(seat,false)==car.Hall.LOBBY and car.restore_point(seat,true)==seat,"only a recalled car can accept a saved passenger inside")
	var old_panel=car.Hall.LIFT+Vector3(-2.37,0,-.18)
	check(car.restore_point(old_panel,false)==car.Hall.LOBBY and car.restore_point(old_panel,true)==car.Hall.LOBBY,"the wider cabinet never traps an older save")
	game.set_process(false); game.set_physics_process(false)
	game.set_process_input(false); game.set_process_unhandled_input(false)
	p=game.local_player
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c.paused=false
	qa_timing="accelerated"
	Engine.physics_ticks_per_second=240
	Engine.time_scale=4.
	await step(30)
	if c.panel.visible and c.handbook.page in ["setup","lock"]:
		if not await ready_phone(): quit(1); return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not short_start:
		await capture_endpoint("entry")
		await safe_intake_route()
	if failures.is_empty() and c.public.stage=="morning": await morning_to_facility()
	check(c.public.stage=="facility" and not c.active and game.state.get("intake_arrival",{}).has("trip_at"),"complete first-person crossing triggers the lower incident")
	if failures.is_empty():
		check(c.model.valid(c.model.data),"the first rolling checkpoint is a valid campaign save")
		check(game.state.containers.supply_campaign.items.battery==3 and game.guidance.catalogue().any(func(job):return job.key=="supply_campaign"),"B-07 is a route target only when the traveler has a real deposit")
		check(c.model.save_game(review_folder.path_join("facility.json")),"facility continuation available to downstream QA")
	Input.action_release("forward"); Input.action_release("sprint")
	Engine.time_scale=1.; Engine.physics_ticks_per_second=60
	var report={"checks":checks,"failures":failures,"steps":steps,"fixture":"intercom" if short_start else "intake","actual":current_endpoint(),"walks":journeys}
	FileAccess.open(review_folder.path_join("transit.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("SAFE07_TRANSIT ",checks," checks; ",steps," steps; failures=",failures)
	game.return_menu(); game.queue_free()
	for tick in 10: await process_frame
	quit(0 if failures.is_empty() else 1)

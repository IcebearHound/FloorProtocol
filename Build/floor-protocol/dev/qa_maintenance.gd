extends SceneTree
## Resume a QA-only rolling facility save. Isolated interaction drill, not a walking speedrun:
## reposition at the original props using the shift and metro test rigs. Use real holds,
## checks, inventories, route preconditions, train draws and final campaign persistence.
class FloorProbe extends "res://scripts/shift_qa.gd":
	func _ready(): pass
class RailProbe extends "res://scripts/metro_qa.gd":
	func _ready(): pass
class TestPointer extends "res://scripts/pointer_policy.gd":
	func _window_has_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false
	func gameplay() -> bool: return owns_focus()

var game
var c
var p
var floor_test=FloorProbe.new()
var rail=RailProbe.new()
var dir=""

func _initialize(): call_deferred("run")
func check(ok: bool,detail: String) -> bool:
	floor_test.check(ok,detail)
	return ok
func run():
	root.unfocusable=true
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var source=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	if dir.is_empty() or source.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-maintenance.cfg"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign; game.reconnect_token="qa-five-day-continuous-v6".sha256_text(); game.display_name="流程验收"
	if not c.model.load_game(source) or c.model.data.stage!="facility": push_error("Supply a QA facility save"); quit(2); return
	c.model.save_path="user://qa-maintenance.json"
	if not c.model.save_game(): quit(2); return
	for probe in [rail,floor_test]:
		probe.game=game; probe.output_dir=dir; root.add_child(probe)
	await game.campaign_loading.begin(true)
	await process_frame
	await drill()
	var result={"checks":floor_test.checks+rail.checks,"failed":floor_test.failed+rail.failed}
	FileAccess.open(dir.path_join("handoff.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
	print("MAINTENANCE ",result.checks.size()," checks; ",result.failed," failures")
	game.request_quit()

func reach(key: String) -> bool:
	p.hold_progress=0
	game.state.elapsed=maxf(game.state.elapsed+.3,p.inventory.action_until+.2)
	return check(floor_test.find_approach(key),"physical ray: "+key)

func drill():
	p=game.local_player
	if not check(game.phase=="playing" and c.enabled and not c.active and game.guidance.campaign_facility() and is_instance_valid(p),"resume real SAFE-07 transfer"): return
	game.set_physics_process(false); p.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var guide=game.guidance
	c.handbook.open("tasks"); await floor_test.wait(.45)
	await floor_test.shot("01-power")
	var switcher=c.panel_body.find_child("FacilityRouteSwitch",true,false)
	if not check(is_instance_valid(switcher) and switcher.is_visible_in_tree(),"phone offers a local route switch"): return
	switcher.pressed.emit(); await floor_test.wait(.28)
	if not check(guide.prefer_maintenance and not game.state.power_done and guide.selected.begins_with("supply_"),"shared fuse work before either route"): return
	await floor_test.shot("02-maintenance")
	var clock=preload("res://scripts/campaign/phone_clock.gd")
	check(clock.text({"stage":"morning","clock":0})=="08:20" and clock.text(c.public,true,120)=="08:32" and clock.text({},true,120)=="07:32","phone follows 08:20 incident; standalone clock unchanged")
	check(not c.objective_hud.visible,"no previous chapter background covers facility cues")
	c.close_panel()
	check(guide.entries.any(func(row):return row.key=="campaign_neighbor")==not game.state.get("campaign_neighbors",[]).is_empty(),"no phantom neighbor request")
	for door in game.world.doors:
		game.world.doors[door].opened=true; game.state.doors[door]=true
	await floor_test.wait(.7); game._build_navigation()
	for slot in 2:
		guide.refresh()
		var box=guide.selected
		if not check(box.begins_with("supply_"),"guided to fuse "+str(slot+1)): return
		if not reach(box): return
		floor_test.held(box,2.25)
		if not check(p.storage_key==box,"search opens selected container"): return
		game.request_action("container_transfer","take:"+box+":fuse:1")
		game.hud.backpack.close(false)
		game.request_action("container_collect",box)
		if not check(p.inventory.amount("fuse",p)==1,"single held fuse acquired"): return
		game.state.elapsed+=2
		game.request_action("inventory_equip","fuse")
		if not reach("power"): return
		game.request_action("install_fuse")
		if not check(int(game.state.get("fuses_inserted",0))==slot+1 and p.inventory.equipped!="fuse","installed last loose fuse, hand clear"): return
	for number in game.state.sequence:
		game.state.elapsed+=1.3; game.request_action("repair_digit",str(number))
	if not check(game.state.power_done,"sequence restores power"): return
	for key in ["campaign_manifest","facility_inlet","facility_outlet","relay_pump","campaign_service"]:
		guide.refresh()
		if not check(guide.selected==key,"next "+key+" observed "+guide.selected): return
		if not reach(key): return
		floor_test.held(key,5.1)
		if key=="campaign_manifest":
			check(p.hold_progress==0 and preload("res://scripts/interaction_feedback.gd").facility(game,key).is_empty(),"completed manifest cannot restart a held task")
			await floor_test.wait(.25); await floor_test.shot("03-manifest")
	if not check(game.subway.active() and game.state.campaign_route=="maintenance","whole team reaches platform by maintenance exit"): return
	for attempt in 3:
		await rail.ready_docked()
		await rail.inspect_all()
		if not game.subway.unsafe_train(): break
		await rail.hold_at("metro_skip",Vector3(-4.45,0,52.8))
	if not check(not game.subway.unsafe_train(),"accepted an inspected service"): return
	await rail.verify_all()
	rail.pose(Vector3(3,0,53.1),game.subway.refs.targets.metro_depart.position)
	for i in 180:
		game.state.elapsed+=.1; game.subway.tick(.1)
	await rail.hold_at("metro_depart",Vector3(3,0,53.1))
	if not check(game.state.metro.stage=="departing","confirmed passengers depart"): return
	for i in 46:
		game.state.elapsed+=.1; game.subway.tick(.1)
	await floor_test.wait(.5); await floor_test.shot("04-end")
	var saved=c.State.new()
	check(game.phase=="result" and game.state.result=="success" and saved.load_game(c.model.save_path) and saved.data.stage=="complete" and saved.data.route=="maintenance" and saved.data.get("facility_closeout",{}).get("train_checks",0)==3,"completed campaign receipt persists to disk")

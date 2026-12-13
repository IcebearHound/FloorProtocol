extends SceneTree
## Diagnostic scenarios use isolated saves and never complete story actions.
class IsolatedGame extends "res://scripts/game.gd":
	func _load_settings(_path: String="user://preferences.cfg"): super._load_settings("user://qa-phone-task-navigation.cfg")
	func save_settings(_path: String="user://preferences.cfg"): super.save_settings("user://qa-phone-task-navigation.cfg")
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func owns_focus(): return true
	func gameplay(): return true
	func _desktop_capture_allowed(): return false
var game
var c
var checks=[]
var failures=[]
var output="E:/GameDevelop/Tools/game/diagnostics/phone-task-navigation-20261011"
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func stage(event: String,done: Dictionary={}):
	c.public=c.model.public_view().duplicate(true)
	c.public.five_day.event=event; c.public.five_day.done=done.duplicate()
	c.public.five_day.branches={}; c.public.five_day.failed=false
	c.handbook.tracked_place=""; c.handbook.tracked_event=""; c.handbook.map_route_mode="task"
func click_named(parent: Node,title: String):
	for button in parent.find_children("*","Button",true,false):
		if button.text==title and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return true
	return false
func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-output="): output=arg.trim_prefix("--qa-output=")
	DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.size=Vector2i(1440,900)
	game=IsolatedGame.new(); root.add_child(game)
	await process_frame; await process_frame
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c=game.campaign; c.model.save_path="user://qa-phone-task-navigation.json"
	var deadline=Time.get_ticks_msec()+30000
	while (not is_instance_valid(game.menu_stage) or not game.menu_stage.room_interactive()) and Time.get_ticks_msec()<deadline: await process_frame
	var menu=is_instance_valid(game.menu_stage) and game.phase=="menu" and game.menu_stage.room_interactive()
	check(menu,"production menu ready")
	if menu: game.menu_stage.choose("chair",game.hud)
	deadline=Time.get_ticks_msec()+120000
	while (not c.active or game.campaign_loading.busy) and Time.get_ticks_msec()<deadline: await process_frame
	var started=menu and c.active and not game.campaign_loading.busy and is_instance_valid(game.local_player) and c.public.get("five_day",{}).get("event","")=="D1-01"
	check(started,"production menu Start reaches five-day opening")
	if not started: finish(menu,started); return
	# Freeze simulation, not the handset's raise animation and layout.
	game.set_physics_process(false)
	c.set_physics_process(false)
	game.local_player.set_physics_process(false)
	var phone=c.handbook.phone
	phone.lock.load_profile(); phone.lock.configured=true; phone.lock.unlocked=true
	c.phone_power.ensure(1).level=80
	c.phone_power.ensure(1).source=""; c.phone_power.ensure(1).cellular_seconds=600
	c.phone_power.publish(); c.close_panel(); c.paused=false; c.failure=false
	phone.lock.unlocked=true
	check(c.targets.has("phone"),"community landline remains an available world target")
	# Opening a phone app equips it and publishes the live model. Do that
	# before projecting the SMS, or it overwrites the fixture with D1-01.
	if game.local_player.inventory.equipped!="phone": c.request("equip_item","phone")
	check(game.local_player.inventory.equipped=="phone","phone is equipped before the isolated SMS projection")
	stage("D1-02")
	check(c.State.FiveDay.tasks(c.public).size()==1 and c.State.FiveDay.tasks(c.public)[0].id=="sms","aunt opening requires only the SMS")
	check(c.handbook.destination().is_empty(),"aunt SMS has no community landline destination")
	var markers
	# Find the actual HUD marker control by its production script.
	for node in root.find_children("*","Control",true,false):
		if node.get_script()!=null and node.get_script().resource_path=="res://scripts/campaign/world_markers.gd": markers=node; break
	if is_instance_valid(markers):
		c.refresh_objective_hud()
		markers._process(0)
		check(c.instrument.mode=="phone" and markers.marker_labels.is_empty(),"aunt SMS shows the handset instead of a world marker")
	else: check(false,"production world markers found")
	phone.open("map",false)
	var map
	for node in c.panel.find_children("*","Control",true,false):
		if node.get_script()!=null and node.get_script().resource_path=="res://scripts/campaign/phone_map.gd": map=node; break
	check(is_instance_valid(map),"production map opens")
	if is_instance_valid(map):
		map.route_points.append(Vector3.ONE); map.route_text="社区值守电话"
		map.update_route()
		check(map.route_points.is_empty() and map.route_text.contains("手机中操作"),"map clears stale landline route and explains phone action")
	check(click_named(c.panel,"导航当前任务"),"map current-task action exists")
	check(c.handbook.page=="tasks","current-task navigation opens phone tasks for aunt SMS")
	check(c.public.five_day.event=="D1-02","map to task navigation keeps the current SMS step")
	await create_timer(.72).timeout
	check(phone.device.raised and c.panel.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(root.size)).encloses(c.panel.get_global_rect()),"task action is on the raised screen")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("aunt-task.png"))
	check(click_named(c.panel,"查看张阿姨的短信"),"aunt SMS task has its direct app action")
	check(c.handbook.page=="juxin" and phone.apps.contact=="npc:张阿姨 · 通讯录","aunt task opens the saved SMS conversation")
	c.close_panel()
	var mobile_count=0
	for event in c.State.FiveDay.catalog().values():
		for task in event.tasks:
			if task.station not in c.five_day.phone.STATIONS: continue
			var done={}
			for other in event.tasks:
				if other.id!=task.id: done[other.id]=true
			stage(event.id,done)
			c.public.five_day.branches=task.get("when",{}).duplicate()
			for need in task.needs:
				if str(need).begins_with("@"): c.public.five_day.branches[str(need).trim_prefix("@")]=true
			if task.has("group"): c.public.five_day.branches.erase(task.group)
			c.public.five_day.correction_published=true
			var available=c.State.FiveDay.tasks(c.public)
			check(available.size()==1 and available[0].id==task.id and c.handbook.destination().is_empty(),"phone-only task has no world destination: "+str(event.id)+"/"+str(task.id))
			mobile_count+=1
	stage("D1-02",{"sms":true})
	check(c.handbook.destination()=="parcel_desk","after SMS the parcel station is marked")
	stage("D1-02",{"sms":true,"parcel":true})
	check(c.handbook.destination()=="five_aunt","parcel return still marks the actual aunt")
	stage("D1-01",{"wifi_check":true,"data_pack":true,"repair_sms":true})
	check(c.handbook.destination()=="visitor","repair SMS leads to the visitor at the front door")
	stage("D1-02")
	c.handbook.tracked_place="shop"
	check(c.handbook.destination()=="shop","manual convenience store tracking remains available during phone tasks")
	c.handbook.tracked_event="D1-01"
	check(c.handbook.destination().is_empty() and c.handbook.tracked_place.is_empty(),"old event tracking clears without falling back to landline")
	c.handbook.tracked_place="phone"; c.handbook.tracked_event=""
	check(c.handbook.destination()=="phone","explicit landline tracking remains available")
	stage("D1-02")
	var all_done={}
	for task in c.State.FiveDay.catalog()["D1-02"].tasks: all_done[task.id]=true
	c.public.five_day.done=all_done
	check(c.handbook.destination().is_empty(),"event with no pending tasks creates no landline marker")
	check(mobile_count>10,"catalogue covers mobile actions across all five days")
	finish(menu,started)
func finish(menu: bool,started: bool):
	var report={"checks":checks.size(),"failures":failures,"details":checks,"menu":menu,"fiveDayMenuStart":started,"exportedFeature":OS.has_feature("five-day-original-v6-preview"),"scope":"Real menu Start, actual map/task/SMS UI and world marker control; isolated catalogue states for phone-only tasks and physical/manual navigation. No full campaign or multiplayer replay."}
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game.set_physics_process(true); c.set_physics_process(true)
	c.public=c.model.public_view(); game.return_menu(); game.queue_free()
	for i in 12: await process_frame
	print("PHONE_TASK_NAVIGATION_RESULT ",JSON.stringify({"checks":checks.size(),"failures":failures})); quit(0 if failures.is_empty() else 1)

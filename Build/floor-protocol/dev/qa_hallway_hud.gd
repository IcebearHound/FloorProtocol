extends "res://dev/qa_maintenance.gd"
## Real D1 room, ray and keyboard; only the later coverage panel uses a
## temporary task fixture. Never run against a player's preferences or saves.
func run():
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	root.unfocusable=true
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-hallway.cfg"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign; c.model.save_path="user://qa-hallway.json"
	for probe in [rail,floor_test]:
		probe.game=game; probe.output_dir=dir; root.add_child(probe)
	await game.campaign_loading.begin(false)
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	p=game.local_player
	await drill()
	print("HALLWAY ",floor_test.checks.size()," checks; ",floor_test.failed," failures")
	game.request_quit()

func aim_at(point: Vector3,station: String):
	p.global_position=point
	await create_timer(.18).timeout
	var d=c.targets[station].global_position-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await create_timer(.23).timeout
	print("RAY ",station," -> ",c.aim()," / ",c.prompt.text)

func drill():
	var service=c.five_day.preparation.surveillance
	var legacy=c.State.new(); legacy.begin(17001)
	legacy.data.erase("five_day")
	if not c.State.FiveDay.active(legacy.data):
		check(c.State.can_reinforce_frame(legacy.data,"HouseA"),"legacy frame with stock")
		legacy.data.supplies.parts=0
		check(not c.State.can_reinforce_frame(legacy.data,"HouseA"),"no stock, no shortcut")
	for house in c.Layout.HOUSES:
		var key=c.Layout.scoped(house,"home_door")
		check(not c.permitted("reinforce","",key) and "加固" not in c.actions.hints(key),"no legacy shortcut on "+house)
	var count=c.model.data.supplies.parts
	for house in ["HouseA","HouseB"]: c.model.act("reinforce","",{"house":house})
	check(count==c.model.data.supplies.parts and c.model.data.reinforcement==0,"stale upgrade requests spend nothing")
	await aim_at(c.Layout.home_point(c,"EntryInside","HouseA"),"home_door")
	check(c.aim()=="home_door" and "开关门" in c.prompt.text and "猫眼" in c.prompt.text and "加固" not in c.prompt.text,"real door has E and Q only")
	await tap(KEY_C)
	check(count==c.model.data.supplies.parts and c.model.data.reinforcement==0 and "固定件" not in c.notice.text,"C does not install an extra fastener")
	await floor_test.shot("door")
	var hall=c.ORIGIN+c.targets.five_camera_console.get_meta("approach")
	await aim_at(hall,"five_camera_console")
	check(c.aim().is_empty() and service.hint("five_camera_console").is_empty() and "安装" not in c.prompt.text,"no early tasks over the stairs")
	check(c.targets.camera_yard.collision_layer==0 and service.hint("camera_room0").is_empty(),"unused sockets release the ray")
	await floor_test.shot("stairs")
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	var f=c.public.five_day
	c.public.day=4; f.event="D4-02"; f.done={"pickup":true}
	service.sync_sites()
	var marked=service.required()[0]
	await physics_frame; await physics_frame; await process_frame
	await aim_at(hall,"five_camera_console")
	check(c.aim()=="five_camera_console" and not c.prompt.visible and not c.icon_hints.sites.is_empty(),"coverage diagram replaces the console list")
	c.handbook.map_route_mode="pin"; c.handbook.tracked_event="D3-05"
	await tap(KEY_F)
	check(c.handbook.tracked_place=="camera_"+marked and c.handbook.map_route_mode=="task" and c.handbook.tracked_event.is_empty(),"F supersedes an old pin with first empty mount")
	await tap(KEY_F)
	check(c.handbook.tracked_place=="camera_"+service.required()[1],"F advances even before placing the first camera")
	await tap(KEY_F); await tap(KEY_F)
	check(c.handbook.tracked_place=="camera_"+marked,"cycle returns to first available mount")
	c.public.cameras[marked]={"online":true}
	service.sync_sites()
	await tap(KEY_F)
	await create_timer(.3).timeout
	await floor_test.shot("coverage")
	var rows=c.icon_hints.sites
	check(rows.size()==service.required().size() and rows[0][2] and rows[1][3],"installed, marked and vacant are distinct")
	check(c.instrument.target=="camera_garage" and c.instrument.mode=="walk" and "车库" in c.objective.text,"diagram, objective and first turn agree")
	check(c.instrument.stops==[[1,3]] and c.task_progress.text=="已装镜头 1 / 3","camera guidance replaces unrelated window counts")
	check("已标记" not in c.notice.text,"no duplicate placement paragraph")
	for key in service.required(): c.public.cameras[key]={"online":true}
	check("[ F ]" not in service.hint("five_camera_console") and "[ R ]" in service.hint("five_camera_console"),"no next action once fitted")

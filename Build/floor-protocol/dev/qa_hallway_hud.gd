extends "res://dev/qa_maintenance.gd"
## Real D1 room, ray and keyboard; coverage and robot states use a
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
	# The first hit should be 左键's helper area, with the actual closed door
	# directly behind. This was a dead spot when aiming down at the centre.
	var threshold=c.targets.home_door.global_position
	var inside=c.Layout.home_point(c,"EntryInside","HouseA")
	var stand=threshold+Vector3(-.057,0,-.695)
	stand.y=inside.y
	await aim_at(stand,"home_door")
	var ray=PhysicsRayQueryParameters3D.create(p.camera.global_position,threshold,13)
	ray.collide_with_areas=true; ray.exclude=[p.get_rid()]
	var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and hit.collider==c.targets.visitor,"close view crosses the 左键 trigger before reaching the door")
	check(c.aim()=="home_door" and c.near_peephole() and "加固" not in c.prompt.text,"door and peephole both work at the overlap")
	await floor_test.shot("close-latch")
	await aim_at(c.Layout.home_point(c,"EntryInside","HouseA"),"home_door")
	check(c.aim()=="home_door" and "[ E ] 试门" in c.prompt.text and "猫眼" in c.prompt.text and "加固" not in c.prompt.text,"before the appointment, E tests the lock and 左键 looks outside")
	var chip=c.icon_hints.door_chip
	check(is_instance_valid(chip) and chip.motion=="bolt" and chip.accessibility_name.ends_with("试门"),"live bolt replaces an impossible open command")
	await floor_test.shot("latched")
	var leaf=c.door_pivot("home_door")
	var latch=leaf.get_node("Latch")
	var shut=leaf.rotation.y
	await key_event(KEY_E,true)
	if latch.age<.045: await create_timer(.045-latch.age).timeout
	await floor_test.shot("handle")
	check(latch.short_press and absf(latch.grip.rotation.z)>.001 and is_equal_approx(leaf.rotation.y,shut),"only the handle yields to the first attempt")
	await key_event(KEY_E,false)
	check(not c.model.flag("home_door_open") and not c.model.data.five_day.done.has("admit"),"trying the bolt does not admit the visitor")
	await create_timer(.3).timeout
	await tap(KEY_C)
	check(count==c.model.data.supplies.parts and c.model.data.reinforcement==0 and "固定件" not in c.notice.text,"C does not install an extra fastener")
	await floor_test.shot("door")
	check(is_zero_approx(latch.grip.rotation.z) and is_equal_approx(leaf.rotation.y,shut),"handle returns without moving the lock")
	var hall=c.ORIGIN+c.targets.five_camera_console.get_meta("approach")
	await aim_at(hall,"five_camera_console")
	check(c.aim().is_empty() and service.hint("five_camera_console").is_empty() and "安装" not in c.prompt.text,"bare wall before the kit arrives")
	check(c.targets.camera_yard.collision_layer==0 and service.hint("camera_room0").is_empty(),"unused sockets release the ray")
	check(not c.targets.five_camera_console.visible and not is_instance_valid(service.monitor),"no dormant monitor")
	await floor_test.shot("stairs")
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	var before=c.model.data.duplicate(true)
	var pose=c.spiderbot.actor.global_transform
	await bathroom()
	c.model.data=before; c.public=c.model.public_view()
	c.spiderbot.actor.global_transform=pose
	for i in 90: c.update_doors(1./60)
	var f=c.public.five_day
	c.public.day=4; f.event="D4-02"; f.done={"pickup":true}
	service.sync_sites()
	var marked=service.required()[0]
	await physics_frame; await physics_frame; await process_frame
	await aim_at(hall,"five_camera_console")
	check(c.aim()=="five_camera_console" and not c.prompt.visible and not c.icon_hints.sites.is_empty(),"coverage diagram replaces the console list")
	var screen=service.monitor
	if not check(is_instance_valid(screen) and screen.is_visible_in_tree(),"commissioning opens the wall terminal"): return
	wall_fit(screen)
	check(screen.status.text=="0 / 3" and screen.keycap.text=="左键" and not screen.preview.visible,"no footage before installation")
	c.handbook.map_route_mode="pin"; c.handbook.tracked_event="D3-05"
	await tap(MOUSE_BUTTON_LEFT)
	check(c.handbook.tracked_place=="camera_"+marked and c.handbook.map_route_mode=="task" and c.handbook.tracked_event.is_empty(),"click supersedes an old pin with first empty mount")
	await tap(MOUSE_BUTTON_LEFT)
	check(c.handbook.tracked_place=="camera_"+service.required()[1],"click advances even before placing the first camera")
	await tap(MOUSE_BUTTON_LEFT); await tap(MOUSE_BUTTON_LEFT)
	check(c.handbook.tracked_place=="camera_"+marked,"cycle returns to first available mount")
	c.public.cameras[marked]={"online":true}
	service.sync_sites()
	await tap(MOUSE_BUTTON_LEFT)
	await create_timer(.3).timeout
	await floor_test.shot("coverage")
	check(screen.status.text=="1 / 3" and screen.detail.text=="已标记：车库" and is_equal_approx(screen.progress,1./3.),"wall glass follows the marked socket and installation count")
	var rows=c.icon_hints.sites
	check(rows.size()==service.required().size() and rows[0][2] and rows[1][3],"installed, marked and vacant are distinct")
	check(c.instrument.target=="camera_garage" and c.instrument.mode=="walk" and "车库" in c.objective.text,"diagram, objective and first turn agree")
	check(c.instrument.stops==[[1,3]] and c.task_progress.text=="已装镜头 1 / 3","camera guidance replaces unrelated window counts")
	var jobs=c.instrument.jobs
	check(jobs.size()==3 and jobs[0][2]==1 and jobs[1][1]=="garage" and jobs[1][4] and not jobs[2][4] and jobs[2][2]==0 and not c.task_progress.visible,"socket rail and compass show the same installation, target and vacancy")
	check("已标记" not in c.notice.text,"no duplicate placement paragraph")
	check(c.icon_hints.visible and not c.task_progress_bar.visible and c.objective.is_visible_in_tree(),"only one rail at the console; keep the next turn")
	p.apply_mouse_look(Vector2(1.35,0.)/game.sensitivity)
	await create_timer(.32).timeout
	check(c.aim()!="five_camera_console" and c.icon_hints.drawn_sites.is_empty(),"turn away without changing the destination")
	check(c.task_progress_bar.is_visible_in_tree() and c.instrument.jobs==jobs and c.instrument.target=="camera_garage","carry the same socket state on the compass")
	await floor_test.shot("carry")
	await aim_at(hall,"five_camera_console")
	check(not c.task_progress_bar.visible and not c.icon_hints.drawn_sites.is_empty(),"looking back hands the strip to the wall monitor")
	for key in service.required(): c.public.cameras[key]={"online":true}
	service.sync_sites()
	check(screen.status.text=="3 / 3" and screen.progress==1. and screen.keycap.text=="R" and screen.action.text=="查看监控","the last installation switches the glass to viewing")
	check("[ 左键 ]" not in service.hint("five_camera_console") and "[ R ]" in service.hint("five_camera_console"),"no next action once fitted")
	c.public.flags.terminal_unlocked=true
	c.public.power=100.
	for i in c.public.cameras.size()+1:
		c.public.total_time+=1.1
		c.update_cameras()
		await process_frame
		if c.optical_samples.has("garage"): break
	service.sync_sites()
	check(screen.preview.visible and screen.picture()==c.optical_views.garage.get_texture() and service.sessions.is_empty(),"the actual garage recorder supplies the preview without counting a viewing")
	await floor_test.shot("wall-monitor")
	f.world.watch_link={"posts":{"1":marked}}
	service.sync_sites()
	check(not screen.preview.visible and screen.picture()==null,"a shared watch never exposes an unassigned feed")
	f.world.erase("watch_link")
	service.sync_sites()
	check(screen.preview.visible,"the sampled picture returns after the watch")
	c.public.cameras.garage.online=false
	service.sync_sites()
	check(not screen.preview.visible and screen.picture()==null and screen.status.text=="3 / 3","signal loss clears the picture, not the installation")

func wall_fit(screen):
	var glass=screen.get_node("Glass")
	var normal=glass.global_basis.z
	var space=p.get_world_3d().direct_space_state
	check(normal.dot((p.camera.global_position-glass.global_position).normalized())>.96,"glass faces the upstairs approach")
	for x in [-.34,.34]:
		for y in [-.41,.41]:
			var corner=screen.to_global(Vector3(x,y,0))
			var backing=space.intersect_ray(PhysicsRayQueryParameters3D.create(corner+normal*.1,corner-normal*.04,1))
			check(not backing.is_empty() and backing.position.distance_to(corner)<.003 and backing.normal.dot(normal)>.99,"chassis seated on solid plaster: "+str(corner))
	var old=c.ORIGIN+screen.Space.point(c,"A02",Vector3(-10.8,5,-24.2))
	var probe=PhysicsRayQueryParameters3D.create(p.camera.global_position,old,4)
	probe.collide_with_areas=true
	check(space.intersect_ray(probe).get("collider")!=c.targets.five_camera_console,"the old handrail has no console target")

func bathroom():
	var key="bath_window"
	var g=c.map.get_node("Buildings/HouseA/Gameplay")
	var bot=c.spiderbot
	var s=c.model.data.spiderbot
	var sash=c.door_pivot(key)
	var approach=g.to_global(c.targets[key].get_meta("approach"))
	await aim_at(approach,key)
	check(c.aim()==key and c.prompt.text=="[ E ] 开窗","day one has only the window latch")
	await floor_test.shot("window")
	await tap(MOUSE_BUTTON_LEFT); await tap(KEY_C)
	check(bot.window_transfer.is_empty() and "机器狗" not in c.notice.text,"hidden robot keys do not send requests")
	c.door_action(1,key)
	for i in 90: c.update_doors(1./60)
	await physics_frame
	check(sash.get_meta("opening",0)>.95 and c.actions.hints(key)=="[ E ] 关窗","opening the window does not grant a robot")
	s.owned=true; s.packed=true
	preload("res://scripts/campaign/physical_items.gd").reconcile(c,1)
	c.public=c.model.public_view()
	c.door_action(1,key)
	check(c.actions.hints(key)=="[ E ] 开窗","closing latch stops launch immediately")
	for i in 90: c.update_doors(1./60)
	c.door_action(1,key)
	check(c.actions.hints(key)=="[ E ] 关窗","no launch during opening")
	for i in 90: c.update_doors(1./60)
	await physics_frame; await process_frame; await process_frame
	check(c.aim()==key and c.prompt.text=="[ E ] 关窗  [ 左键 ] 放出机器狗","packed robot offers 左键 only at open sash")
	await floor_test.shot("window-ready")
	s.inventory_holder="someone-else"; c.public=c.model.public_view()
	check(c.actions.hints(key)=="[ E ] 关窗","a teammate’s bag cannot offer launch")
	bot.transact(1,"window_out",key)
	check(s.packed and bot.window_transfer.is_empty(),"host rejects a stale launch from a teammate’s bag")
	s.inventory_holder=str(c.member_tokens[1]); c.public=c.model.public_view()
	await tap(MOUSE_BUTTON_LEFT)
	var live=c.network_view(c.public)
	check(not bot.window_transfer.is_empty() and live.window_transfer_active and c.actions.hints(key).is_empty(),"no keys while crossing; peers receive the busy state")
	if bot.window_transfer.is_empty(): return
	bot.advance_window_transfer(.8)
	check(not c.network_view(c.public).window_transfer_active and c.actions.hints(key)=="[ E ] 关窗  [ 左键 ] 收回机器狗","outer ledge offers 左键 instead of a second launch")
	await process_frame; await process_frame
	await floor_test.shot("window-return")
	var outside=bot.actor.global_position
	bot.actor.global_position-=Vector3.UP
	check(c.actions.hints(key)=="[ E ] 关窗","a falling robot cannot be relaunched or recalled")
	bot.actor.global_position=outside
	s.inventory_holder="previous-operator"
	await tap(KEY_C)
	check(bot.window_transfer.is_empty(),"C is not a second robot binding")
	await tap(MOUSE_BUTTON_LEFT)
	check(bot.window_transfer.get("pack",false),"左键 starts the reverse transfer")
	if not bot.window_transfer.is_empty(): bot.advance_window_transfer(.8)
	check(s.packed and s.inventory_holder==c.member_tokens[1],"retrieval puts the robot in the retriever’s bag")
	s.destroyed=true; c.public=c.model.public_view()
	check(c.actions.hints(key)=="[ E ] 关窗","destroyed robot offers neither key")
	c.public.five_day.world.preparation={"boarding":{"bath":true}}
	check(c.actions.hints(key).is_empty(),"boarding removes the latch too")

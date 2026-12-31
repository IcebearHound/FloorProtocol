extends "res://dev/qa_five_day_world.gd"
## Full house, one local installer. Verify real terrain, plates, equipment
## custody and live optics. qa_camera_watch_party runs the separate ENet route.
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")

func run():
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir): quit(2); return
	root.unfocusable=true
	root.position=Vector2i(-12000,-12000)
	Engine.max_fps=45
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"; root.add_child(game)
	await frames()
	c=game.campaign
	c.model.save_path="user://mounted.json"
	await game.campaign_loading.begin(false)
	while game.campaign_loading.busy: await process_frame
	await frames()
	var p=game.local_player
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	p.set_physics_process(false)
	c.State.FiveDay.enter(c.model,"D4-02"); c.public=c.model.public_view()
	c.Layout.assign(c); c.five_day.initialize_event(); c.update_stage(); c.paused=false; c.failure=false
	for id in range(2,9):
		game.roster[id]=game.roster[1].duplicate(true); game._spawn_player(id)
		game.players[id].set_physics_process(false)
		c.member_tokens[id]=str(id).repeat(64)
	c.Layout.assign(c)
	var f=c.model.data.five_day
	var s=c.five_day.preparation.surveillance
	f.done={"route":true,"order":true,"pickup":true}
	f.local_order={"status":"received","fulfillment":"community_stock"}
	f.branches.network_repaired=true
	# Keep both D2 cameras: neither substitutes for a D4 installation.
	for old in ["entry","backyard"]:
		c.model.data.cameras[old]={"online":true,"installed_at":0.,"yaw":0.,"battery":120.}
	c.five_day.preparation.effect("D4-02","pickup",{"id":1})
	Physical.reconcile(c,1)
	c.public=c.model.public_view(); s.sync_sites()
	await frames(3)
	var direct=game.get_world_3d().direct_space_state
	check(s.required().size()==9 and c.model.data.supplies.camera==9,"loan covers eight live posts plus the garage recorder")
	var overview=preload("res://scripts/campaign/home_link.gd").readout(c)
	check(overview.coverage.begins_with("已装 0 / 9") and overview.fitted==2,"the phone counts today's sockets separately from old cameras")
	s.mark_site("post")
	c.refresh_loaded_hud()
	for i in 3: await process_frame
	check(s.guided_key()=="camera_post" and c.field_heading.text=="安装摄像头 · 0/9" and c.task_progress_bar.size.y>=68,"street pin and full roster fit in two rows on the field HUD")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir.path_join("fitting.png"))
	c.handbook.tracked_place=""
	for key in s.required():
		var tag="camera_"+key
		var t=c.targets[tag]
		var n=t.get_meta("surface_normal")
		var ray=PhysicsRayQueryParameters3D.create(t.global_position+n*.45,t.global_position-n*.45,1)
		var hit=direct.intersect_ray(ray)
		var feet=c.five_day.approach(tag)
		var ground=direct.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.5,feet-Vector3.UP,1))
		check(not hit.is_empty() and hit.position.distance_to(t.global_position)<.025 and hit.normal.dot(n)>.98,"plate is on solid surface: "+key)
		check(not ground.is_empty() and absf(ground.position.y-feet.y)<.13,"approach on walkable floor: "+key)
		p.global_position=feet; p.velocity=Vector3.ZERO
		var direction=(t.global_position-p.global_position-Vector3.UP*1.64).normalized()
		p.yaw=atan2(-direction.x,-direction.z); p.rotation.y=p.yaw; p.pitch=asin(direction.y)
		p.camera.global_position=feet+Vector3.UP*1.64
		p.camera.look_at(t.global_position)
		p.inventory.equipped="camera"; p.monitor=false; p.inventory.bag_open=false
		await frames()
		check(absf(p.pitch)<=1.4 and c.aim()==tag and Physical.aimed(p,t,4.6) and c.Reach.accessible(p,t),"ordinary player ray can select "+key+" (hit "+c.aim()+")")
		check(Physical.held(c,1,"camera"),"installer owns the unit: "+key)
		var before=int(c.model.data.supplies.camera)
		c.camera_install.c=c; c.camera_install.begin(tag)
		check(c.camera_install.key==tag and is_instance_valid(c.camera_install.preview),"real preview: "+key)
		var enter=InputEventKey.new(); enter.pressed=true; enter.physical_keycode=KEY_ENTER
		c.camera_install.input(enter)
		c.public=c.model.public_view(); c.update_cameras()
		check(c.model.data.cameras.has(key) and before-int(c.model.data.supplies.camera)==1,"one real installation: "+key)
		if not c.model.data.cameras.has(key): break
		check(s.installation_guard(key).is_empty(),"lens aligned: "+key)
		var camera=c.optical_views[key].get_node("OpticalCamera")
		var aim=c.ORIGIN+s.SITES[key][1]
		hit=direct.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position,aim,1))
		check(hit.is_empty() or hit.position.distance_to(aim)<.24,"sightline reaches "+key)
	check(c.model.data.supplies.camera==0 and s.guard("cameras").is_empty() and c.model.data.cameras.size()==11,"complete physical coverage without phantom stock")
	p.position=c.five_day.approach("bed")
	f.done.cameras=true
	f.done.power=true
	s.connect_power()
	s.shift.tick(c.five_day)
	c.public=c.model.public_view(); c.update_cameras()
	c.refresh_loaded_hud()
	check(c.task_progress.text=="已打开监控 0 / 8" and c.objective.text.contains("Tab 看西卧室门外"),"field guidance identifies the assigned post, not a window count")
	c.handbook.open("terminal")
	for i in 12: await process_frame
	c.refresh_loaded_hud()
	var plate=c.panel_body.find_child("Lens_post",true,false)
	if is_instance_valid(plate):
		var grid=plate.get_parent()
		var readable=grid.get_child_count()==11 and grid.columns==6
		for button in grid.get_children():
			var words=preload("res://scripts/registry_skin.gd").BODY.get_string_size(button.status[1],HORIZONTAL_ALIGNMENT_LEFT,-1,16)
			if words.x>button.size.x or not c.panel.get_global_rect().encloses(button.get_global_rect()):
				print("GRID ",button.status[1]," ",words," real=",button.get_global_rect()," panel=",c.panel.get_global_rect())
				readable=false
		check(readable,"the actual family screen fits eleven legible camera switches")
	else: check(false,"post visible on the family screen")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir.path_join("family.png"))
	await inspect_bank(s,dir)
	c.close_panel()
	if DisplayServer.get_name()!="headless":
		for key in s.required():
			if not c.optical_views.has(key): continue
			var view=c.optical_views[key]; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			for i in 4: await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png(dir.path_join(key+".png"))
			view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if c.model.data.cameras.has("garage"): c.model.data.cameras.garage.online=false
	var seats=Posts.assign(c.model.data.housing,game.players.keys())
	check(seats.size()==8 and seats.values().all(func(k):return c.optical_views.has(k) and c.Household.camera_online(c.model.data,k)),"all eight working channels survive the garage cut")
	print("WATCH MOUNTS ",checks," checks, ",failures.size()," failures")
	game.return_menu(); await game.campaign_loading.drain_requests()
	await frames()
	if failures.is_empty(): game.request_quit()
	else: quit(1)

func inspect_bank(s,dir: String):
	var posts=s.shift.line.board.get("posts",{})
	var assigned=posts.size()==8 and posts.has("1")
	check(assigned,"eight nameplates after connecting backup")
	if not assigned: return
	c.channel=posts["1"]; c.handbook.open("monitor")
	for i in 15: await process_frame
	c.refresh_loaded_hud()
	var connected=is_instance_valid(c.switchboard) and is_instance_valid(c.switchboard.watch)
	check(connected,"personal station on the switchboard")
	if not connected: return
	var board=c.switchboard
	var rail=board.bank.get_parent().get_global_rect()
	var fits=board.bank.get_child_count()==11
	for key in board.bank.get_children():
		if key.size.y<44 or not rail.grow(1.).encloses(key.get_global_rect()):
			print("RAIL ",key.name," ",key.get_global_rect()," on ",rail)
			fits=false
	check(fits,"all eleven live switches fit above the battery meter")
	var glass=board.watch
	check(glass.is_visible_in_tree() and glass.crew.size()==8 and glass.size.x>=8*54.,"eight people visible while waiting for live signals")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir.path_join("roster.png"))

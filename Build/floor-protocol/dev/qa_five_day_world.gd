extends SceneTree
var game
var c
var checks=0
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks+=1; print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
func frames(count: int=3):
	for i in count: await physics_frame
func approach(station: String) -> bool:
	var target=c.five_day.action_target(station)
	if not is_instance_valid(target): check(false,"missing world target "+station); return false
	var pos=c.five_day.approach(station)
	c.game.local_player.position=pos; c.game.local_player.velocity=Vector3.ZERO
	if station=="router":
		for i in 60: await step()
	await frames()
	check(c.Reach.accessible(c.game.local_player,target),"reachable physical station "+station)
	return true
func perform(task_id: String):
	var task=c.State.FiveDay.find_task(c.model.data,task_id)
	if task.is_empty(): check(false,"task unavailable "+task_id); return
	await approach(task.station)
	var event=str(c.model.data.five_day.event)
	if c.five_day.interaction.automatic(event,task):
		if task_id in ["close","escape","isolate"] and c.model.flag("home_door_open"): c.door_action(1,"home_door")
		if event=="D3-02" and task_id=="door" and c.model.flag(c.five_day.clinic.DOOR+"_open"): c.door_action(1,c.five_day.clinic.DOOR)
		var player=game.local_player; var direction=(c.five_day.action_target(task.station).global_position-player.global_position-Vector3.UP*1.5).normalized()
		player.yaw=atan2(-direction.x,-direction.z); player.rotation.y=player.yaw; player.pitch=asin(direction.y)
		for i in 180:
			await step()
			if c.model.data.five_day.event!=event or c.model.data.five_day.done.has(task_id): break
	elif task.mode=="hold":
		var precision=c.State.FiveDay.SkillCheck.selected(event,task_id)
		if precision: await precision_begin(task)
		for i in ceili(float(task.seconds)*60)+180 if precision else ceili(float(task.seconds)*60)+2:
			c.five_day.transact(1,"five_hold",event+"/"+task_id,task.station)
			if precision: precision_press(task)
			await step()
			if c.model.data.five_day.event!=event or c.model.data.five_day.done.has(task_id): break
		if precision: precision_end()
	elif event=="D3-02" and task_id=="extension":
		for wrong in ["","/07","/05","/06/"]:
			c.five_day.transact(1,"five_act","D3-02/extension"+wrong,task.station)
			check(not c.model.data.five_day.done.has(task_id),"unmatched extension rejected: "+wrong)
		c.five_day.transact(1,"five_act","D3-02/extension/06",task.station)
	elif event=="D3-02" and task_id=="visit_note":
		c.five_day.transact(1,"five_act","D3-02/visit_note/read",task.station)
	elif event=="D3-02" and task_id=="visit_line":
		var visit=c.five_day.clinic.Visit
		var f=c.model.data.five_day
		for forged in ["/A/1","/listen/0,,300","/listen/0,300/X"]:
			c.five_day.transact(1,"five_act","D3-02/visit_line"+forged,task.station)
			check(not f.has("visit_line") and not f.done.has(task_id),"reject malformed visit "+forged)
		c.five_day.transact(1,"five_act","D3-02/visit_line/listen/0,300",task.station)
		if not f.has("visit_line"): check(false,"legitimate phrase"); return
		var patch="D3-02/visit_line/"+("A" if visit.original(f)==0 else "B")+"/"+str(f.visit_line.serial)
		c.five_day.transact(1,"five_act",patch,task.station)
		check(not f.done.has(task_id),"server waits through both replies")
		for i in 196: await step()
		c.five_day.transact(1,"five_act",patch,task.station)
	else: c.five_day.transact(1,"five_act",event+"/"+task_id,task.station)
	check(c.model.data.five_day.event!=event or c.model.data.five_day.done.has(task_id),"world action "+event+"/"+task_id)
	if c.model.data.five_day.event==event and not c.model.data.five_day.done.has(task_id): print("ACTION_DIAG ",task_id," notice=",c.notice.text," holds=",c.model.data.five_day.holds," inputs=",c.five_day.inputs)
func step():
	c.model.data.total_time+=1.0/60.0
	c.wardrobe.tick(1.0/60.0)
	c.update_doors(1.0/60.0); c.five_day.tick(1.0/60.0)
	await physics_frame

func precision_key(pressed: bool):
	var event=InputEventKey.new(); event.physical_keycode=KEY_E; event.keycode=KEY_E; event.pressed=pressed
	Input.parse_input_event(event); Input.flush_buffered_events()

func precision_begin(task: Dictionary):
	# Later-day work assumes the Day 1 phone setup has already been completed.
	# Keep this fixture in memory; never write a security profile from headless QA.
	var lock=c.handbook.phone.lock; lock.load_profile(); lock.configured=true
	c.close_panel(); c.game.ui_block=false
	var p=game.local_player; var direction=(c.five_day.action_target(task.station).global_position-p.global_position-Vector3.UP*1.64).normalized()
	p.yaw=atan2(-direction.x,-direction.z); p.pitch=asin(direction.y); p.rotation.y=p.yaw; p.camera.rotation=Vector3(p.pitch,0,0)
	await frames(); precision_key(true)
	c.five_day.local_hold=str(task.id); c.five_day.hold_event=str(c.model.data.five_day.event)

func precision_press(task: Dictionary):
	var s=c.model.data.five_day.holds.get(str(task.id),{}).get("skill_check",{})
	if s.get("phase","")!="active": return
	var check_rules=c.State.FiveDay.SkillCheck
	if float(s.clock)/check_rules.PERIOD>=float(s.start)+check_rules.GREAT*.5:
		c.five_day.transact(1,"five_skill_check",str(c.model.data.five_day.event)+"/"+str(task.id)+"/"+str(s.round),str(task.station))

func precision_end():
	precision_key(false); c.five_day.local_hold=""; c.five_day.hold_event=""
func wait_actor(key: String,phase: String,limit: int=1200):
	if not c.model.data.five_day.world.actors.has(key): check(false,"missing actor "+key); return
	for i in limit:
		await step()
		if c.model.data.five_day.world.actors[key].phase==phase: break
	var state=c.model.data.five_day.world.actors[key]
	check(state.phase==phase,"physical actor "+key+" reaches "+phase+" at "+str(state.position))
	if state.phase!=phase:
		var actor=c.five_day.actors.get(key)
		if is_instance_valid(actor):
			print("ACTOR_STUCK ",key," nav=",actor.navigator.native_reachable," route=",actor.navigator.route," goal=",actor.navigator.last_goal," velocity=",actor.velocity)
			var raised=actor.global_transform; raised.origin.y+=actor.max_step
			var hit=KinematicCollision3D.new(); var motion=Vector3(actor.velocity.x,0,actor.velocity.z)/60
			print("STEP_DIAG support=",actor.step_guard.supported(actor,actor.global_position)," up=",actor.test_move(actor.global_transform,Vector3.UP*actor.max_step)," across=",actor.test_move(raised,motion))
			raised.origin+=motion
			if actor.test_move(raised,Vector3.DOWN*(actor.max_step+.04),hit):
				var endpoint=raised.origin+hit.get_travel()+Vector3.UP*.002
				print("STEP_LANDING rise=",actor.max_step+hit.get_travel().y," walkable=",actor.step_guard.walkable_contact(actor,endpoint,hit)," hits=",actor.get_world_3d().direct_space_state.intersect_shape(actor.step_guard.query(endpoint,actor),1))
			for i in actor.get_slide_collision_count(): print("ACTOR_COLLISION ",actor.get_slide_collision(i).get_collider().get_path()," normal=",actor.get_slide_collision(i).get_normal())
func snapshot(name: String):
	if DisplayServer.get_name()=="headless": return
	var viewport=SubViewport.new(); viewport.size=Vector2i(1280,800); viewport.world_3d=c.map.get_world_3d(); root.add_child(viewport)
	var camera=Camera3D.new(); viewport.add_child(camera); camera.cull_mask=1048571
	var center=c.five_day.window.frame_bounds.get_center()
	camera.global_position=c.ORIGIN+center+Vector3(-2,0,0); camera.look_at(c.ORIGIN+center); camera.current=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await process_frame; await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png("res://qa/five-day-window-"+name+".png")
	viewport.queue_free()
func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames()
	c=game.campaign; c.model.save_path="user://qa-five-day-world.json"
	await game.campaign_loading.begin(false); await frames()
	game.set_physics_process(false); game.set_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	if is_instance_valid(c.social): c.social.set_process(false)
	c.model.begin_five_day(26140929); c.public=c.model.public_view(); c.Layout.assign(c); c.public=c.model.public_view(); c.update_stage()
	c.paused=false; c.failure=false
	var glass={}
	for n in c.map.get_node("Buildings/A02").get_children():
		if n is MeshInstance3D and str(n.name).begins_with("Glass"):
			var b=c.map.global_transform.affine_inverse()*n.global_transform*n.mesh.get_aabb()
			glass[str(n.name)]={"min":[b.position.x,b.position.y,b.position.z],"size":[b.size.x,b.size.y,b.size.z]}
	var gf=FileAccess.open("res://qa/five-day-glass.json",FileAccess.WRITE); gf.store_string(JSON.stringify(glass,"\t")); gf.close()
	await approach("repair_notice")
	var before=c.model.data.five_day.done.duplicate()
	c.five_day.transact(1,"five_act","D1-01/callback","phone")
	check(c.model.data.five_day.done==before,"remote action cannot bypass reach and prerequisites")
	c.door_action(1,"home_door")
	check(not c.model.flag("home_door_open"),"unverified repair visitor cannot be admitted by normal door shortcut")
	await perform("notice")
	await wait_actor("repair","waiting")
	for task in ["ask","slip","callback","admit"]: await perform(task)
	await wait_actor("repair","repairing")
	await perform("pliers"); await perform("network")
	await wait_actor("repair","left")
	await perform("close")
	check(c.model.data.five_day.event=="D1-02","physical repair tutorial advances to parcel story")
	check(not c.model.flag("home_door_open"),"player's final action closes actual entry door")
	if c.model.data.five_day.event=="D1-02":
		await perform("sms"); await perform("parcel")
		check(c.Household.carrying(c.public,1),"parcel uses actual shared carry restriction")
		c.five_day.drop_cargo(1); c.public=c.model.public_view(); c.five_day.update_visuals(0)
		check(not c.Household.carrying(c.public,1),"parcel can be set down for a teammate")
		c.five_day.pickup_cargo(1); c.public=c.model.public_view()
		check(c.Household.carrying(c.public,1),"same world parcel can be recovered")
		await perform("question"); await perform("private_call")
		check(not c.model.data.five_day.world.actors.aunt.chasing,"private verification does not reveal knowledge to aunt")
		await perform("excuse")
		await perform("escape")
		await perform("store")
		check(c.model.data.five_day.event=="D1-03","polite parcel return advances without confrontation")
		await wait_actor("aunt","waiting",2400)
		await perform("ask"); await perform("refuse")
		var early=c.model.data.five_day.done.duplicate()
		await approach("side_window")
		c.five_day.transact(1,"five_act","D1-03/window","side_window")
		check(c.model.data.five_day.done==early,"window cannot complete before physical glass break")
		await wait_actor("aunt","crouched",2400)
		check(not c.five_day.window.pane.visible and c.five_day.window.collision.collision_layer==0,"broken original glass disappears and loses collision")
		check(c.model.data.five_day.world.window.hits==3,"door has three escalating impacts")
		await perform("window")
		for i in 15: await step()
		await snapshot("face")
		await wait_actor("aunt","leaving")
		await perform("board")
		await snapshot("board")
		check(c.five_day.window.boards.visible,"indexed wooden boards visibly cover damaged window")
		await perform("measure")
		check(c.model.data.five_day.event=="D1-04","physical window sequence reaches community callback")
		var measure=c.model.data.five_day.world.window.measurement
		print("PANE_MEASURE ",measure," PARTS ",c.five_day.window.pane_parts.get_child_count())
		check(measure[0]<4.0 and measure[1]>1.0,"glass order measures one pane instead of combined three-window mesh")
		check(c.five_day.window.pane_parts.get_children().filter(func(p): return p.visible).size()>=2,"other side panes stay intact")
		var f=c.model.data.five_day
		c.game.local_player.position=c.ORIGIN+Vector3(-40,.2,-21)
		c.five_day.transact(1,"five_phone","D1-04/incoming","phone")
		check(f.done.has("incoming"),"carried phone can answer outside House")
		c.five_day.transact(1,"five_phone","D1-04/callback","phone")
		check(f.done.has("callback"),"independent callback works from carried phone")
		c.five_day.transact(1,"five_phone","D1-04/checkout","phone_shop")
		check(f.event=="D1-05" and f.order.glass and f.order.camera==2,"physical measurement reaches conditional first order")
		for page in ["tasks","messages","shop","map"]:
			c.handbook.phone.lock.load_profile(); c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true
			c.handbook.phone.open(page,false); await frames()
			var expected="juxin" if page=="messages" else page
			check(c.modal_key=="handbook" and c.handbook.page==expected and (c.panel.visible or c.handbook.phone.device.visible),"five-day phone page "+page)
		c.close_panel()
		c.five_day.transact(1,"five_phone","D1-05/map","phone_map")
		await perform("flashlight"); await perform("bag"); await perform("receipt"); await perform("refuse")
		await wait_actor("shop_customer","departed",1200)
		await perform("paper_map"); await perform("store"); await perform("rest")
		check(f.event=="D2-01","first complete day reaches next-morning delivery")
		await wait_actor("fake_courier","waiting")
		for task in ["ask","label","station","reject"]: await perform(task)
		await wait_actor("fake_courier","left")
		await wait_actor("real_courier","waiting")
		check(f.world.delivery_placed,"real courier puts actual gray box down before stepping back")
		await perform("real_label"); await perform("receive")
		check(f.order.status=="received" and f.world.delivery_received,"actual delivery claimed once")
		for task in ["entry_camera","side_camera","shards","glass"]: await perform(task)
		check(f.event=="D2-02","true delivery and repairs advance to laundry")
		check(c.five_day.window.pane.visible and not c.five_day.window.boards.visible,"replacement glass restores original collision and removes temporary boards")
	var file=FileAccess.open("res://qa/five-day-world.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"event":c.model.data.five_day.event,"world":c.model.data.five_day.world},"\t")); file.close()
	print("FIVE_DAY_WORLD_RESULT ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

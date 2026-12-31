extends "res://dev/qa_five_day_world.gd"

func step():
	game.state.elapsed+=1./60.
	await super.step()
	# Manual QA drives physics without the chapter's presentation pass.
	# Keep the moving bird, parcel and interaction areas on their real poses.
	c.five_day.reinforcement.visuals()
	c.five_day.night.visuals()

func face(station: String):
	var p=game.local_player
	var sight=c.five_day.station_target(station).global_position-p.global_position-Vector3.UP*1.5
	p.yaw=atan2(-sight.x,-sight.z); p.pitch=asin(sight.normalized().y)
	p.face_yaw(p.yaw); p.camera.rotation=Vector3(p.pitch,0,0)

func white_gate():
	var hall=c.five_day.seventh; var rite=hall.Rite
	await step()
	check(hall.night==3 and c.furniture.night_goal(c.model.data).is_empty(),"white door opens before the bed becomes usable")
	var expected={rite.DOOR:rite.ARRIVED,rite.BOWLS[rite.hot_side(c.public.five_day)]:rite.ANSWER,rite.REST:rite.RELEASED,rite.EXIT:rite.HOME}
	for key in expected:
		await approach(key)
		face(key)
		if not hall.able(game.local_player) or not hall.facing(game.local_player,key): print("GATE_DIAG ",key," app=",hall.able(game.local_player)," ui=",game.ui_block," modal=",c.modal_key," aim=",hall.facing(game.local_player,key))
		c.five_day.transact(1,rite.ACTION,"D3-06",key)
		await step()
		check(hall.local_beat()==expected[key],"night return from repairs: "+key)
	check(c.model.data.five_day.done.has("seventh"),"white gate paid before the second sleep")

func carry_to_bin():
	var p=game.local_player
	var route=NavigationPathQueryParameters3D.new()
	route.map=c.map.get_node("Navigation").neighborhood_map
	route.start_position=p.position; route.target_position=c.five_day.approach("contaminated_bin")
	route.path_search_max_polygons=32768
	var path=c.five_day.underground.well.navigation_path(route)
	var index=1
	check(float(c.door_pivot("garden_door_left").get_meta("opening",0))>.95,"the original sliding door stays open across reload")
	check(not path.is_empty() and path[-1].distance_to(route.target_position)<.65,"route from the front entrance to the original bins")
	c.campaign_inventory.equip("contaminated_parcel")
	for i in 1150:
		if index>=path.size(): break
		var goal=path[index]
		var direction=goal-p.global_position; direction.y=0
		if direction.length()<.13:
			index+=1; continue
		p.yaw=atan2(-direction.x,-direction.z); p.face_yaw(p.yaw)
		p.velocity=direction.normalized()*minf(2.85,direction.length()*60)+Vector3.DOWN*(.5 if p.is_on_floor() else 6)
		p.move_with_steps(1.0/60); await step()
	check(index==path.size() and c.Reach.accessible(p,c.five_day.station_target("contaminated_bin")),"carried parcel walks actual house route to the bin")
	if index<path.size():
		print("PARCEL_STUCK ",p.position-c.ORIGIN)
		for i in p.get_slide_collision_count(): print("PARCEL_HIT ",p.get_slide_collision(i).get_collider().get_path())
	p.velocity=Vector3.ZERO; face("contaminated_bin")
	check(p.inventory.equipped=="contaminated_parcel" and not p.inventory.busy(p),"recovered package in hand at container")

func run():
	root.unfocusable=true
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-night.cfg"; root.add_child(game); await frames()
	c=game.campaign; c.model.save_path="user://qa-five-day-night.json"
	c.model.begin_five_day(26140929); c.model.save_game()
	await game.campaign_loading.begin(true); await frames()
	game.set_physics_process(false); game.set_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.setup(game)
	c.close_panel(); c.actions.finish(true)
	# The morning visit unlocks the sliding door; otherwise the emergency
	# release still moves the shutter but the courtyard route stays barred.
	c.model.data.five_day.history.append("D3-01")
	c.State.FiveDay.enter(c.model,"D3-06")
	c.five_day.initialize_event(); c.five_day.commit(); c.paused=false; c.failure=false
	var f=c.model.data.five_day; var night=c.five_day.night; var p=game.local_player
	p.position=c.five_day.approach("bed")
	for i in 680: await step()
	check(not f.world.night.broken and night.pane.visible,"sleep and elapsed time alone cannot spend the shatter")
	await approach("back_door")
	c.door_action(1,"garden_door_left")
	check(not c.model.flag("garden_door_left_open") and c.five_day.hint("garden_door_left").is_empty(),"neither E nor a direct host request can open the intact patio door")
	await step()
	check(f.world.night.broken and night.fracture.web.is_visible_in_tree() and night.pane.visible,"a visible radial split starts on the first near tick")
	c.door_action(1,"garden_door_left")
	check(not c.model.flag("garden_door_left_open"),"the outer catch is still blocked during the impact")
	for i in 90: await step()
	check(f.done.has("breach") and night.fracture.rim.is_visible_in_tree() and not night.pane.visible and night.glass_body.collision_layer==0,"shattered pane leaves a jagged return on the real sliding frame")
	check(float(c.door_pivot("garage_front").get_meta("opening",0))>.35 and float(c.door_pivot("garage_front").get_meta("opening",0))<.6,"damaged release leaves real garage shutter half-open")
	await approach("garage_inner"); face("garage_inner")
	var camera=p.camera.transform
	for i in 60: await step()
	check(night.pose(p),"safe team receives brief actual-door camera scene")
	var health=p.health
	check(night.protected_scene() and not c.vitals.damage(p,25) and p.health==health,"host suppresses real damage during forced camera")
	var keys=preload("res://dev/pointer_phone_input.gd")
	night.view_input(keys.field_event(KEY_SPACE))
	night.view_input(keys.field_event(KEY_SPACE,false))
	check(not night.saved_cameras.is_empty(),"tap does not release the door camera")
	night.view_input(keys.field_event(KEY_SPACE))
	await create_timer(1.1,true,false,true).timeout
	night.view_input(keys.field_event(KEY_SPACE,false))
	night.pose(p)
	check(night.saved_cameras.is_empty() and p.camera.position.is_equal_approx(camera.origin),"camera skip restores position and releases forced direction")
	p.yaw+=.2; night.pose(p)
	check(is_equal_approx(p.camera.rotation.y,p.yaw-p.rotation.y),"camera skip permits free mouse look during remaining scene")
	p.yaw-=.2
	for i in 135: await step()
	check(not f.world.night.fallen and night.bird.bird.name=="HeadlessFowl" and night.bird.travel>0. and not night.pose(p),"slow crossing outlasts the short camera shot")
	for i in 920:
		await step()
		if f.done.has("chicken") and f.world.night.fallen: break
	var tap=c.targets.water_HouseA_0
	var landing=tap.get_parent().to_global(tap.get_meta("approach"))
	check(f.done.has("chicken") and f.world.night.fallen and night.chicken.global_position.distance_to(landing)<.19 and night.bird.tumble>.99,"chicken settles at the actual dispenser before wrapping unlocks")
	if not f.world.night.fallen:
		print("CHICKEN_STUCK ",night.chicken.position," rotation=",c.door_pivot("hall_door").rotation)
		for i in night.chicken.get_slide_collision_count(): print("CHICKEN_HIT ",night.chicken.get_slide_collision(i).get_collider().get_path())
	check(not night.pose(p) and p.camera.transform.is_equal_approx(camera),"three-second view ends and camera restores")
	await perform("wrap"); check(night.carrying(1),"wrapped contamination is physically carried")
	check(not night.protected_scene(),"damage protection expires after three-second scene")
	var food=c.model.data.supplies.duplicate(true)
	night.cargo(1,"drop"); await step(); await approach("chicken"); night.cargo(1,"pickup")
	check(night.carrying(1),"dropped contamination can be recovered")
	game.roster[2]=game.roster[1].duplicate(true); game._spawn_player(2); game.players[2].set_physics_process(false)
	night.cargo(1,"drop"); await step(); game.players[2].position=p.position+Vector3(.1,0,0)
	night.cargo(2,"pickup"); await step()
	check(night.carrying(2) and not night.carrying(1),"teammate can take over contamination parcel")
	var departed=game.players[2]; game.players.erase(2); game.roster.erase(2); departed.queue_free(); await step()
	check(int(f.world.night.carrier)==0 and f.world.night.wrapped,"disconnect preserves recoverable parcel at last held position")
	night.cargo(1,"pickup"); await step(); check(night.carrying(1),"remaining player recovers disconnected carrier parcel")
	# Save/load reconstructs world geometry and package state without replaying
	# the break, or detaching the original sliding-door frame.
	var saved=c.model.normalize_json(JSON.parse_string(JSON.stringify(c.model.data)))
	c.five_day.reset(); await frames(); c.model.data=saved; c.public=c.model.public_view(); c.five_day.setup(c)
	f=c.model.data.five_day; night=c.five_day.night
	night.visuals()
	check(f.world.night.wrapped and night.carrying(1) and not night.pane.visible,"serialized mid-carry scene reconstructs without resetting break or cargo")
	await approach("home_door")
	if not c.model.flag("home_door_open"): c.door_action(1,"home_door")
	for i in 100: await step()
	await carry_to_bin()
	check(night.receiver.choose(c,p)==0,"aim at the first bin")
	var second=night.receiver.bins[1].area
	var look=(second.global_position-p.global_position-Vector3.UP*1.64).normalized()
	p.yaw=atan2(-look.x,-look.z); p.pitch=asin(look.y)
	check(night.receiver.choose(c,p)==1,"same task can target the second native bin")
	for i in 190: c.five_day.transact(1,"five_hold","D3-06/dispose","contaminated_bin"); await step()
	if not f.done.has("dispose"): print("DISPOSE ",c.notice.text," holds=",f.holds," lid=",f.world.night.lid)
	check(f.done.has("dispose") and int(f.world.night.get("bin",-1))==1,"the second lid accepts a real disposal")
	for i in 65: await step()
	check(f.world.night.disposed and not night.carrying(1) and float(f.world.night.lid)<.02,"container lid closes after actual carried disposal")
	check(c.model.data.supplies.size()==food.size() and food.keys().all(func(key): return int(c.model.data.supplies.get(key,-1))==int(food[key])),"contamination never enters edible inventory")
	for task in ["shutter","glass","bolt"]:
		var station=c.State.FiveDay.find_task(c.public,task).station
		var door=c.five_day.physical_key(station)
		await approach(station)
		if c.model.flag(door+"_open"): c.door_action(1,door)
		for i in 180: await step()
		if task=="shutter":
			check(f.done.has("shutter") and not f.holds.has("shutter"),"normal shutter lowering alone completes the task")
		else:
			face(station)
			await perform(task)
	check(night.boards.visible and f.doors.back.damage=="temporary_board","rear glass emergency boards follow actual sliding leaf")
	await white_gate()
	await perform("rest")
	c.life_view.tick(0)
	check(c.life_view.sleeping and c.life_view.pose(p),"night return uses native sleeping avatar and camera")
	for i in 435: await step()
	c.life_view.tick(0)
	check(not c.life_view.sleeping and p.camera.current and not p.avatar.top_level,"wake restores player camera and avatar hierarchy")
	await approach("bedroom_window"); face("bedroom_window"); c.five_day.transact(1,"five_act","D3-06/face","bedroom_window")
	for i in 250: await step()
	check(f.event=="D4-01" and f.world.night.face_finished and f.world.night.trace,"face rises and retreats on timed scene, then advances to morning")
	check(night.face_height>8 and night.face_height<11,"giant face aligned from evaluated skin bounds")
	check(c.model.valid(c.model.data),"night damage and disposal state valid for save")
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output="res://qa"
	FileAccess.open(output.path_join("five-day-night.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FIVE_DAY_NIGHT_RESULT ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

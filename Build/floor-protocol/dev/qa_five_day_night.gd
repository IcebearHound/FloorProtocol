extends "res://dev/qa_five_day_world.gd"
func walk_to(at: Vector3,limit: int=900):
	var p=game.local_player; var goal=c.ORIGIN+preload("res://scripts/campaign/campaign_space.gd").point(c,"A02",at)
	for i in limit:
		var direction=goal-p.global_position; direction.y=0
		if direction.length()<.18: break
		p.velocity=direction.normalized()*minf(2.85,direction.length()*60)+Vector3.DOWN*(.5 if p.is_on_floor() else 6)
		p.move_with_steps(1.0/60); await step()
	check(Vector2(p.position.x-goal.x,p.position.z-goal.z).length()<.2,"carried parcel walks actual house route "+str(at))
	if Vector2(p.position.x-goal.x,p.position.z-goal.z).length()>=.2:
		print("PARCEL_STUCK ",p.position-c.ORIGIN)
		for i in p.get_slide_collision_count(): print("PARCEL_HIT ",p.get_slide_collision(i).get_collider().get_path())
func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames()
	c=game.campaign; c.model.save_path="user://qa-five-day-night.json"
	await game.campaign_loading.begin(false); await frames()
	game.set_physics_process(false); game.set_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	c.model.begin_five_day(26140929); c.State.FiveDay.enter(c.model,"D3-06")
	c.public=c.model.public_view(); c.Layout.assign(c); c.public=c.model.public_view(); c.update_stage(); c.paused=false; c.failure=false
	var f=c.model.data.five_day; var night=c.five_day.night; var p=game.local_player
	p.position=c.five_day.approach("bed")
	for i in 680: await step()
	check(f.world.night.broken and not night.pane.visible and night.glass_body.collision_layer==0,"actual rear glass removed while original structural frame remains")
	check(float(c.door_pivot("garage_front").get_meta("opening",0))>.35 and float(c.door_pivot("garage_front").get_meta("opening",0))<.6,"damaged release leaves real garage shutter half-open")
	await perform("breach")
	await approach("garage_inner"); var camera=p.camera.transform
	for i in 60: c.five_day.transact(1,"five_hold","D3-06/chicken","garage_inner"); await step()
	check(night.pose(p),"safe team receives brief actual-door camera scene")
	var health=p.health
	check(night.protected_scene() and not c.vitals.damage(p,25) and p.health==health,"host suppresses real damage during forced camera")
	night.skip_view(); night.pose(p)
	check(night.saved_cameras.is_empty() and p.camera.position.is_equal_approx(camera.origin),"camera skip restores position and releases forced direction")
	p.yaw+=.2; night.pose(p)
	check(is_equal_approx(p.camera.rotation.y,p.yaw-p.rotation.y),"camera skip permits free mouse look during remaining scene")
	p.yaw-=.2
	for i in 300:
		c.five_day.transact(1,"five_hold","D3-06/chicken","garage_inner"); await step()
		if f.done.has("chicken") and f.world.night.fallen: break
	check(f.done.has("chicken") and f.world.night.fallen,"chicken walks through actual doorway and falls in room")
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
	var departed=game.players[2]; game.players.erase(2); departed.queue_free(); await step()
	check(int(f.world.night.carrier)==0 and f.world.night.wrapped,"disconnect preserves recoverable parcel at last held position")
	night.cargo(1,"pickup"); await step(); check(night.carrying(1),"remaining player recovers disconnected carrier parcel")
	# Save/load reconstructs world geometry and package state without replaying
	# the break, or detaching the original sliding-door frame.
	var saved=JSON.parse_string(JSON.stringify(c.model.data))
	c.five_day.reset(); await frames(); c.model.data=saved; c.public=c.model.public_view(); c.five_day.setup(c)
	f=c.model.data.five_day; night=c.five_day.night
	check(f.world.night.wrapped and night.carrying(1) and not night.pane.visible,"serialized mid-carry scene reconstructs without resetting break or cargo")
	for at in [Vector3(-10.5,.57,-25.6),Vector3(-8.8,.57,-29.5),Vector3(-8.8,.57,-32.1),Vector3(-10.6,.1,-32.4)]: await walk_to(at)
	for i in 190: c.five_day.transact(1,"five_hold","D3-06/dispose","contaminated_bin"); await step()
	check(f.done.has("dispose"),"disposal completes after actual walk and lid opening")
	for i in 65: await step()
	check(f.world.night.disposed and not night.carrying(1) and float(f.world.night.lid)<.02,"container lid closes after actual carried disposal")
	check(c.model.data.supplies.size()==food.size() and food.keys().all(func(key): return int(c.model.data.supplies.get(key,-1))==int(food[key])),"contamination never enters edible inventory")
	for task in ["shutter","glass","bolt"]: await perform(task)
	check(night.boards.visible and f.doors.back.damage=="temporary_board","rear glass emergency boards follow actual sliding leaf")
	await perform("rest")
	c.life_view.tick(0)
	check(c.life_view.sleeping and c.life_view.pose(p),"night return uses native sleeping avatar and camera")
	for i in 435: await step()
	c.life_view.tick(0)
	check(not c.life_view.sleeping and p.camera.current and not p.avatar.top_level,"wake restores player camera and avatar hierarchy")
	await approach("bedroom_window"); c.five_day.transact(1,"five_act","D3-06/face","bedroom_window")
	for i in 250: await step()
	check(f.event=="D4-01" and f.world.night.face_finished and f.world.night.trace,"face rises and retreats on timed scene, then advances to morning")
	check(night.face_height>8 and night.face_height<11,"giant face aligned from evaluated skin bounds")
	check(c.model.valid(c.model.data),"night damage and disposal state valid for save")
	FileAccess.open("res://qa/five-day-night.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FIVE_DAY_NIGHT_RESULT ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

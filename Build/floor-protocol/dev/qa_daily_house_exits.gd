extends SceneTree
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Gate=preload("res://scripts/campaign/house_exit_gate.gd")
var game
var c
var p
var checks=0
var failures=[]
var dir: String

func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); push_error(label)
func frames():
	for i in 3: await physics_frame
func refresh():
	c.public=c.model.public_view(); c.update_doors(0)
func ray(body: StaticBody3D) -> Dictionary:
	var center=body.global_position
	var across=body.global_basis.z.normalized()*1.1
	return game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center-across,center+across,1))

func barrier(key: String) -> StaticBody3D:
	var pivot=c.door_pivot(key)
	return pivot.get_node(pivot.get_meta("daily_exit_gate")) as StaticBody3D

func look(key: String,locked: bool):
	var body=barrier(key)
	p.global_position=body.global_position+body.global_basis.z.normalized()*1.1
	p.global_position.y=body.global_position.y-body.get_child(0).shape.size.y*.5+.03
	p.camera.look_at(c.targets[key].global_position)
	await frames()
	c.refresh_objective_hud()
	c.update_interaction_prompt()
	await process_frame; await process_frame
	var chip=c.icon_hints.door_chip
	print("AIM ",key," -> ",c.aim()," : ",c.prompt.text)
	check(c.aim()==key and is_instance_valid(chip) and chip.is_visible_in_tree(),key+": actual ray shows a door control")
	if locked:
		check(is_instance_valid(chip) and chip.motion=="bolt" and chip.unavailable and c.prompt.text=="[ E ] 试门",key+": locked exit shows only a grey try-door command")
		c.notice.text=""
		c.request_door(key)
		check(c.notice.text==Gate.refusal(c.public,key) and "先用手机报修" in c.notice.text and not c.model.flag(key+"_open"),key+": the tap explains the next step without opening")
		await create_timer(.08).timeout
	else:
		check(is_instance_valid(chip) and not chip.unavailable and chip.motion==str(c.door_pivot(key).get_meta("door_motion")) and "[ E ]" in c.prompt.text,key+": released lock gives back the moving key")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var picture=root.get_texture().get_image()
		check(picture.save_webp(dir.path_join(key+("-locked" if locked else "-free")+".webp"),true,.91)==OK,"capture "+key)

func run():
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): dir="user://"
	DirAccess.make_dir_recursive_absolute(dir)
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game)
	await process_frame; await process_frame
	game.pointer=load("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-daily-house-exits.json"
	await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	p=game.local_player; p.set_physics_process(false); p.set_process_unhandled_input(false)
	c.paused=false; c.failure=false
	c.model.begin_five_day(26140929); c.public=c.model.public_view()
	c.Layout.assign(c); c.public=c.model.public_view(); c.update_stage()
	c.five_day.initialize_structure(); c.five_day.update_visuals(0.)
	refresh(); await frames()
	var doors=["garden_door_left","garage_front","garage_rear"]
	var leaf_layers={}
	for key in doors:
		check(c.door_nodes.has(key),key+": authored exterior door exists")
		var pivot=c.door_pivot(key)
		await look(key,true)
		# Isolate the fixed lock from the leaf to prove even an open or stale
		# animated panel cannot leave a traversable doorway before completion.
		leaf_layers[key]=[]
		for leaf in pivot.find_children("*","PhysicsBody3D",true,false):
			leaf_layers[key].append([leaf,leaf.collision_layer]); leaf.collision_layer=0
		var body=barrier(key)
		check(body!=null and body.collision_layer==1,key+": fixed lock enabled")
		check(c.actions.hints(key)=="[ E ] 试门",key+": no task explanation on hover")
		for side in [-1,1]:
			p.global_position=body.global_position+body.global_basis.z.normalized()*side*1.1
			p.global_position.y=body.global_position.y-body.get_child(0).shape.size.y*.5+.03
			await frames()
			check(c.Reach.accessible(p,c.targets[key]),key+": interaction reachable from side "+str(side))
			c.door_action(1,key)
			check(not c.model.flag(key+"_open"),key+": host refuses opening from side "+str(side))
			check(p.test_move(p.global_transform,-body.global_basis.z.normalized()*side*2.2),key+": player capsule cannot cross from side "+str(side))
		p.global_position=c.ORIGIN+Vector3(0,10,0)
		await frames()
		check(ray(body).get("collider")==body,key+": actual physics blocks crossing with leaf disabled")
		c.model.data.flags[key+"_open"]=true; refresh(); await frames()
		check(body.collision_layer==1 and ray(body).get("collider")==body,key+": stale open flag cannot bypass fixed lock")
		var link=preload("res://scripts/campaign/huaiyin_doors.gd").passage_link(pivot)
		check(not link.enabled,key+": locked doorway is excluded from navigation")
		var client=c.model.public_view(); client.flags[key+"_open"]=true
		check(Gate.locked(client,key),key+": replicated client view uses the same gate")
		check(not Gate.locked(client,"home_door") and not Gate.locked(client,"hall_door"),key+": task entrance and indoor route remain available")
	c.model.data.five_day.history.append("D1-01"); Rules.enter(c.model,"D1-02")
	c.five_day.initialize_event(); refresh(); c.five_day.update_visuals(0.); await frames()
	for key in doors:
		var body=barrier(key)
		check(body.collision_layer==0 and ray(body).is_empty(),key+": completion removes physical lock")
		for row in leaf_layers[key]: row[0].collision_layer=row[1]
		c.model.data.flags[key+"_open"]=false; refresh()
		await look(key,false)
		c.request_door(key)
		check(c.model.flag(key+"_open"),key+": normal door action works after completion")
	p.global_position=c.ORIGIN+Vector3(0,10,0)
	for day in [2,3,4]:
		Rules.enter(c.model,Rules.FIRST_KNOCK[day]); refresh(); await frames()
		for key in doors:
			check(barrier(key).collision_layer==1 and not c.model.flag(key+"_open"),key+": next day "+str(day)+" relocks immediately")
		c.model.data.five_day.history.append(Rules.FIRST_KNOCK[day])
		refresh(); await frames()
	check(c.model.save_game(),"checkpoint saves gate completion")
	var restored=c.State.new(); restored.save_path=c.model.save_path
	check(restored.load_game(),"checkpoint loads via production validation")
	for key in doors: check(not Gate.locked(restored.public_view(),key),key+": restored completed visit stays unlocked")
	Rules.enter(c.model,"D5-01"); refresh()
	for key in doors: check(not Gate.locked(c.public,key),key+": broadcast day adds no invented knocking gate")
	var report={"checks":checks,"failures":failures,"scope":"Authored House doors, host actions, replicated state, physical collision, day transitions and save restore."}
	var file=FileAccess.open(dir.path_join("daily-house-exits.json"),FileAccess.WRITE); file.store_string(JSON.stringify(report,"\t")); file.close()
	print("DAILY_HOUSE_EXITS ",JSON.stringify(report))
	game.return_menu(); await game.campaign_loading.drain_requests()
	game.queue_free(); await process_frame; await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)

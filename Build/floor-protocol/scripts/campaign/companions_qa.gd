extends "res://scripts/campaign/neighbor_jobs_qa.gd"
const Pets=preload("res://scripts/campaign/companion_rules.gd")
func run():
	output="res://qa/v088-companions"; DirAccess.make_dir_recursive_absolute(output)
	if game.boot_args.has("--companion-portraits"): output+="/portraits"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-companions-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true; p.camera.cull_mask=1048571
	await settle()
	check(c.targets.size()==95,"93 existing and companion anchors")
	check(c.companions.animals.size()==2,"two rigged companion actors")
	for kind in Pets.KINDS:
		var a=c.companions.animals[kind]
		check(a.animator!=null and a.animator.has_animation(a.animations.walk),kind+" has walking animation")
	var keeper_at=approach(c.targets.pet_keeper,-6.4)
	check(keeper_at.is_finite(),"keeper has clear player approach and aim")
	if not keeper_at.is_finite(): finish_qa(); return
	c.actions.begin("pet_keeper"); c.perform(1,"pet","intro","pet_keeper")
	check(c.actions.talking=="pet_keeper" and not c.panel.visible,"keeper uses face-to-face camera")
	check(c.public.dialogue_log.back().speaker=="寄养员 · 阿岚","keeper transcript names speaker")
	await capture_view("keeper-conversation"); c.actions.finish()
	c.perform(1,"job_visit","feeding","pet_keeper")
	check(Jobs.state(c.public,"feeding").is_empty(),"feeding requires earlier introductions")
	c.model.data.home_tasks.parcel_done=true; c.model.data.clock=600; c.model.data.flags.d1_judged=true; c.model.data.flags.d1_departed_at=0
	c.model.data.neighbor_jobs={}
	for key in Jobs.ORDER:
		if key=="feeding": break
		c.model.data.neighbor_jobs[key]={"accepted":true,"completed":range(Jobs.JOBS[key].steps),"paid":true}
		if key=="laundry": c.model.data.neighbor_jobs[key].ready_at=0.0
	refresh(); c.perform(1,"job_visit","feeding","pet_keeper")
	check(Jobs.state(c.public,"feeding").get("accepted",false),"feeding accepted after laundry")
	c.actions.finish()
	var funds=c.model.data.funds; var food=c.model.data.supplies.food; var water=c.model.data.supplies.water
	for step in 2:
		var key="job_feeding_"+str(step); var at=approach(c.targets[key],-6.4)
		check(at.is_finite(),"bowl "+str(step)+" aimable from supported ground")
		if not at.is_finite(): continue
		p.position=c.ORIGIN+Vector3(0,0,3); c.perform(1,"job_work",key,key)
		check(Jobs.state(c.public,"feeding").completed.size()==step,"remote bowl work denied")
		p.position=c.ORIGIN+at; c.perform(1,"job_work",key,key); c.perform(1,"job_work",key,key)
		check(Jobs.state(c.public,"feeding").completed.size()==step+1,"bowl filled exactly once")
	check(c.model.data.supplies.food==food and c.model.data.supplies.water==water,"provided pet supplies do not consume backpack")
	p.position=c.ORIGIN+keeper_at; c.perform(1,"job_visit","feeding","pet_keeper"); c.perform(1,"job_visit","feeding","pet_keeper")
	check(Jobs.done(c.public,"feeding") and c.model.data.funds==funds+80 and c.model.data.supplies.water==water+1,"feeding rewards exactly once")
	check(c.model.data.get("companions",{}).has("dog"),"feeding grants dog adoption")
	c.actions.finish()
	c.model.data.funds=17; refresh(); c.perform(1,"pet","buy:hound","pet_keeper")
	check(not c.public.companions.has("hound") and c.public.funds==17,"insufficient purchase funds denied")
	c.model.data.funds=40; refresh(); c.perform(1,"pet","buy:hound","pet_keeper"); c.perform(1,"pet","buy:hound","pet_keeper")
	check(c.public.companions.has("hound") and c.public.funds==22,"purchase charged once")
	check(not c.public.companions.dog.has("leader"),"public snapshots never reveal leader token")
	c.actions.finish()
	var dog=c.companions.animals.dog
	var dog_at=approach(c.targets.pet_dog,-6.4); check(dog_at.is_finite(),"dog reachable and aimable")
	if dog_at.is_finite():
		p.position=c.ORIGIN+dog_at; c.perform(1,"pet","follow:dog","pet_dog")
		check(c.public.companions.dog.mode=="follow","nearby follow command accepted")
		c.model.act("pet","follow:dog",{"token":"other-player"})
		check(c.model.data.companions.dog.leader==c.member_tokens[1],"another player cannot steal active follow")
		c.perform(1,"pet","feed:dog","pet_dog"); c.perform(1,"pet","feed:dog","pet_dog")
		check(c.model.data.supplies.food==food-1,"feeding consumes one food per day")
		c.perform(1,"pet","pet:dog","pet_dog")
		check(c.public.companions.dog.gesture_until>c.public.total_time,"petting starts timed gesture")
	check(not Pets.permitted("follow:dog","pet_hound") and not Pets.permitted("buy:dog","pet_dog"),"pet commands bound to correct physical target")
	c.handbook.open("pets",false); await capture_view("phone-pets"); c.close_panel()
	await shot("boarding-yard",Vector3(2,-6.4,-31),Vector3(-2,-6.0,-36))
	if game.boot_args.has("--companion-portraits"):
		await shot("dogs",Vector3(0,-6.4,-28),Vector3(-1,-6.0,-31.5))
		finish_qa(); return
	await follow_to(Vector3(-4.9,-6.4,-38.5),"yard follow")
	await follow_to(Vector3(-4.9,-6.4,-32),"yard to path")
	await follow_to(Vector3(-9,-6.4,-32),"north path")
	for at in [Vector3(-9,-6.4,-11.4),Vector3(-9,-6.4,0),Vector3(-12,-6.4,0),Vector3(-12,-6.4,23.5),Vector3(12.5,-6.4,23.5),Vector3(17,-6.4,21),Vector3(17,-6.4,8.55),Vector3(11,-6.4,8.7)]: await follow_to(at,"street to lobby")
	for at in c.residential_life.stair_route(-6.4,-3.2): await follow_to(at,"first stair flight")
	await follow_to(Vector3(11,-3.2,8.7),"second floor landing")
	for at in c.residential_life.stair_route(-3.2,0): await follow_to(at,"second stair flight")
	await follow_to(Vector3(0,0,8),"home corridor")
	c.model.data.flags.home_door_open=false; refresh(); c.update_doors(2); await settle()
	p.position=c.ORIGIN+Vector3(0,0,3); c.paused=false
	for frame in 150: await get_tree().physics_frame
	c.paused=true; check(dog.position.z>5.7,"pet waits outside shut home door")
	c.model.data.flags.home_door_open=true; refresh(); c.update_doors(2); await settle()
	await follow_to(Vector3(0,0,3),"open door entry")
	var held=dog.position; c.model.data.companions.dog.mode="stay"; c.model.data.companions.dog.leader=""; c.paused=false
	for frame in 30: await get_tree().physics_frame
	c.paused=true; check(dog.position.distance_to(held)<.15,"stay command holds position")
	c.model.data.companions.dog.mode="follow"; c.model.data.companions.dog.leader=c.member_tokens[1]
	check(c.model.save_game(),"pets save successfully")
	var restored=c.State.new(); check(restored.load_game(c.model.save_path) and restored.data.companions.size()==2,"adoptions and follow state survive reload")
	var malformed=c.model.data.duplicate(true); malformed.companions.dog.position=[0,NAN,0]
	check(not c.model.valid(malformed),"nonfinite pet position rejected")
	c.model.data.companions.dog.leader="disconnected"; c.paused=false; c.companions.tick(.016); c.paused=true
	check(c.model.data.companions.dog.mode=="stay","disconnected leader safely releases pet")
	var safe=dog.safe_position; dog.position=Vector3(0,-15,0); c.paused=false; c.companions.tick(.016); c.paused=true
	check(dog.global_position.distance_to(safe)<.05,"fallen pet returns to its own last safe position")
	dog.position=Vector3(-2,-6.4,-35.5); dog.needs_restore=true; c.companions.tick(.016)
	check(c.residential_space.clear_position(c,dog.global_position),"obsolete saved furniture overlap restored onto supported clear ground")
	var instance=c.map.get_node("CompanionLife").get_instance_id(); c.companions.setup(c); check(c.map.get_node("CompanionLife").get_instance_id()==instance,"repeated scene updates reuse companion actors")
	if not DisplayServer.get_name()=="headless":
		await shot("boarding-yard-final",Vector3(2,-6.4,-28),Vector3(-2,-6,-32))
	game.return_menu(); await settle(); check(not is_instance_valid(dog) and c.companions.animals.is_empty(),"leaving campaign frees companion actors")
	finish_qa()
func follow_to(at: Vector3,label: String):
	p.position=c.ORIGIN+at; c.paused=false
	var a=c.companions.animals.dog
	for frame in 1200:
		await get_tree().physics_frame
		if frame==600:
			print("PET_STUCK ",a.position," v=",a.velocity," route=",a.navigator.route.slice(0,3))
			if a.get_slide_collision_count()>0: print("PET_COLLIDER ",a.get_slide_collision(0).get_collider().get_path())
		if a.global_position.distance_to(p.position)<1.5: break
	c.paused=true
	check(a.global_position.distance_to(p.position)<1.6,label+" "+str(a.position))
func finish_qa():
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failures":failures,"details":checks},"\t"))
	print("COMPANIONS_QA ",JSON.stringify({"checks":checks.size(),"failures":failures})); get_tree().quit(0 if failures.is_empty() else 1)

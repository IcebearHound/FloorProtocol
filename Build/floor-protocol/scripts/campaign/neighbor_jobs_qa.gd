extends "res://scripts/campaign/home_upgrade_qa.gd"
const Jobs=preload("res://scripts/campaign/neighborhood_jobs.gd")
func refresh():
	c.public=c.model.public_view(); c.update_stage(); c.residential_life.tick(.016); c.household_view.update()
func capture_view(label: String):
	if DisplayServer.get_name()=="headless": return
	await get_tree().create_timer(.2).timeout; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(label+".png"))
func approach(target: Node3D,floor_y: float) -> Vector3:
	var at=target.global_position-c.ORIGIN
	for radius in [1.15,1.6,2.1,2.6,3.0]:
		for i in range(16):
			var trial=Vector3(at.x+cos(i*TAU/16)*radius,floor_y,at.z+sin(i*TAU/16)*radius)
			var parsed=Jobs.parse_target(str(target.get_meta("campaign_target")))
			if not parsed.is_empty() and Jobs.ROOMS.has(parsed[0]) and not Jobs.ROOMS[parsed[0]][0].has_point(Vector2(trial.x,trial.z)): continue
			p.position=c.ORIGIN+trial; p.camera.position=Vector3(0,1.64,0); p.camera.look_at(target.global_position)
			if c.residential_space.clear_position(c,p.position) and c.Reach.accessible(p,target) and c.aim()==str(target.get_meta("campaign_target")): return trial
	return Vector3.INF
func run():
	output="res://qa/v088-neighbor-jobs"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-neighbor-jobs-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true
	p.camera.cull_mask=1048571 # Match the campaign player's ordinary physics-frame camera setup.
	await settle(); c.model.data.clock=10; refresh(); await settle()
	check(c.targets.size()==95,"sixteen physical job targets added to existing 69 anchors")
	var near=[]
	for i in range(6):
		var actor=c.targets["neighbor_"+str(i)].get_parent()
		if actor.position.distance_to(Vector3(0,0,6))<4: near.append(i)
	check(near==[2],"only today's visitor gathers at player doorway")
	var snapshot=c.model.data.duplicate(true)
	for key in Jobs.ORDER:
		c.model.act("job_visit",key)
	check(c.model.data.get("neighbor_jobs",{}).is_empty(),"parcel introduction gate rejects every premature job")
	c.model.data.home_tasks.parcel_done=true; c.model.data.clock=600; c.model.data.flags.d1_judged=true; c.model.data.flags.d1_departed_at=0; refresh(); await settle()
	for i in range(6):
		var actor=c.targets["neighbor_"+str(i)].get_parent()
		check(actor.visible and actor.position.distance_to(c.residential_life.home(i))<.15,"resident %s returns to own location"%i)
	var earned=0; var initial=int(c.model.data.funds)
	for key in Jobs.ORDER:
		var j=Jobs.JOBS[key]; var station=c.targets[j.giver]
		if key in ["laundry","feeding"]: continue # Timed multi-location stages have their own laundry_qa.
		p.position=c.ORIGIN+Vector3(-3,0,3.5); c.perform(1,"job_visit",key,j.giver)
		check(not Jobs.state(c.public,key).get("accepted",false),key+" cannot be accepted remotely")
		var floor_y=-6.4 if j.person in [-1,1,3] else 3.2 if j.person in [2,4] else 0.0
		var at=approach(station,floor_y); check(at.is_finite(),key+" real giver can be aimed at from a clear capsule")
		if not at.is_finite(): continue
		p.position=c.ORIGIN+at; c.actions.begin(j.giver); c.perform(1,"job_visit",key,j.giver)
		check(c.actions.talking==j.giver and not c.panel.visible and c.actions.subtitle.text.length()>0,key+" face-to-face request with subtitle")
		if key=="cleaning": await capture_view("302-conversation")
		c.actions.finish(); check(Jobs.state(c.public,key).get("accepted",false),key+" accepted at actual giver")
		check(c.public.dialogue_log.back().speaker!=("社区交谈"),key+" transcript names giver")
		if not Jobs.state(c.public,key).get("accepted",false): continue
		var work_floor=Jobs.ROOMS[key][1] if Jobs.ROOMS.has(key) else floor_y
		if not j.door.is_empty():
			check(c.neighbor_access(j.door),key+" correct invitation and key granted")
			check(not c.neighbor_access("npc_a_101"),key+" unrelated room remains locked")
			var before=Jobs.state(c.public,key).get("completed",[]).size()
			c.model.act("job_work",Jobs.target(key,0),{"position":[0,0,8]})
			check(Jobs.state(c.model.data,key).completed.size()==before,key+" hallway work rejected")
			var door=c.targets[j.door].global_position-c.ORIGIN; var side=1 if key in ["repair","tidying","radio"] else -1
			p.position=c.ORIGIN+Vector3(door.x,work_floor,door.z+side*1.3); await settle()
			c.paused=false; c.door_action(1,j.door); c.paused=true; c.update_doors(2); await settle()
			await walk(Vector3(door.x,work_floor,door.z-side*1.4),key+" walk through unlocked front door")
		for step in j.steps:
			var t=c.targets[Jobs.target(key,step)]; var here=approach(t,work_floor)
			check(here.is_finite(),"aimable physical work "+str(t.get_meta("campaign_target")))
			if not here.is_finite(): continue
			p.position=c.ORIGIN+here
			c.perform(1,"job_work",Jobs.target(key,step),Jobs.target(key,step))
			check(step in Jobs.state(c.public,key).get("completed",[]),key+" progress from step "+str(step))
			c.perform(1,"job_work",Jobs.target(key,step),Jobs.target(key,step))
			check(Jobs.state(c.public,key).get("completed",[]).size()==step+1,key+" duplicate work idempotent "+str(step))
		check(c.model.data.funds==initial+earned,key+" work does not auto-pay")
		p.position=c.ORIGIN+at; var count=c.model.data.supplies[j.item]; c.perform(1,"job_visit",key,j.giver)
		check(Jobs.done(c.public,key) and c.model.data.supplies[j.item]==count+1,key+" return pays item once")
		earned+=j.reward; check(c.model.data.funds==initial+earned,key+" exact money reward")
		c.perform(1,"job_visit",key,j.giver); check(c.model.data.funds==initial+earned and c.model.data.supplies[j.item]==count+1,key+" reward replay cannot duplicate")
		check(c.model.save_game(),key+" save after work")
		var restored=c.State.new(); check(restored.load_game(c.model.save_path) and Jobs.done(restored.data,key),key+" completed task survives load")
		if key=="repair": check(not c.public.home_tasks.get("lamp_fixed",false),"private repair does not skip public power quest")
	check(Jobs.current(c.public)=="laundry","seven original tasks hand off to laundry commission")
	c.handbook.open("tasks",false); await capture_view("phone-completed"); c.close_panel()
	var malformed=c.model.data.duplicate(true); malformed.neighbor_jobs.sorting.completed=[0,0,2]
	check(not c.model.valid(malformed),"duplicate saved work step rejected")
	c.model.data=snapshot.duplicate(true); c.model.data.day=3; c.model.data.home_tasks.parcel_done=true; refresh()
	c.model.act("job_visit","sorting"); check(c.model.data.get("neighbor_jobs",{}).is_empty(),"day three never issues fake-resident keys")
	# Restore a fresh normal day for useful actual-engine screenshots.
	c.model.data=snapshot.duplicate(true); c.model.data.clock=600; c.model.data.flags.d1_judged=true; c.model.data.flags.d1_departed_at=0; c.model.data.home_tasks.parcel_done=true; refresh(); await settle()
	await shot("quiet-hall",Vector3(0,0,7.2),Vector3(-4,1.2,9.5))
	await shot("courier",Vector3(11.8,-6.4,40.5),Vector3(13,-4.9,43))
	c.handbook.open("tasks",false); await capture_view("phone-tasks"); c.close_panel()
	c.handbook.open("map",false); await capture_view("phone-map"); c.close_panel()
	var report={"checks":checks.size(),"failures":failures,"details":checks}; FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")); print("NEIGHBOR_JOBS_QA ",JSON.stringify({"checks":checks.size(),"failures":failures}))
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)

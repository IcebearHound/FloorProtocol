extends "res://scripts/campaign/neighbor_jobs_qa.gd"
func run():
	output="res://qa/v088-services/laundry"; DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-laundry-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false); c.paused=true; p.camera.cull_mask=1048571
	await settle()
	check(c.targets.size()==95,"existing 85 anchors plus three physical laundry stages")
	c.model.data.home_tasks.parcel_done=true; c.model.data.clock=600; c.model.data.flags.d1_judged=true; c.model.data.flags.d1_departed_at=0
	for key in Jobs.ORDER:
		if key=="laundry": break
		c.model.data["neighbor_jobs"]=c.model.data.get("neighbor_jobs",{})
		c.model.data.neighbor_jobs[key]={"accepted":true,"completed":range(Jobs.JOBS[key].steps),"paid":true}
	refresh(); await settle()
	var giver=c.targets.neighbor_4; var return_at=approach(giver,3.2)
	check(return_at.is_finite(),"402 giver reachable")
	if not return_at.is_finite(): finish_qa(); return
	c.actions.begin("neighbor_4"); c.perform(1,"job_visit","laundry","neighbor_4")
	check(Jobs.state(c.public,"laundry").get("accepted",false) and c.actions.talking=="neighbor_4" and not c.panel.visible,"face-to-face laundry request")
	check(c.public.dialogue_log.back().text.contains("衣物"),"request written to phone transcript")
	c.actions.finish(); c.model.data.flags.npc_a_402_open=true; c.model.data.flags.npc_a_402_angle=PI*.52; refresh(); c.update_doors(2); await settle()
	var funds=c.model.data.funds; var aid=c.model.data.supplies.aid
	c.model.act("job_work","job_laundry_2",{"position":[-46,-6.4,17]})
	check(Jobs.state(c.model.data,"laundry").completed.is_empty(),"cannot collect before pickup and cleaning")
	for step in 3:
		refresh(); await settle()
		var key=Jobs.target("laundry",step); var target=c.targets[key]; var at=approach(target,3.2 if step==0 else -6.4)
		check(at.is_finite(),"aim and reach actual laundry target "+str(step))
		print("LAUNDRY_APPROACH ",step," ",at)
		if not at.is_finite(): continue
		var count=Jobs.state(c.model.data,"laundry").completed.size()
		p.position=c.ORIGIN+Vector3(0,0,3); c.perform(1,"job_work",key,key)
		check(Jobs.state(c.public,"laundry").completed.size()==count,"remote laundry action denied "+str(step))
		p.position=c.ORIGIN+at
		if step==2:
			c.perform(1,"job_work",key,key)
			check(Jobs.state(c.public,"laundry").completed.size()==2,"cycle cannot be collected early")
			check(c.model.save_game(),"running washer saved")
			var restored=c.State.new(); check(restored.load_game(c.model.save_path) and Jobs.state(restored.data,"laundry").ready_at==Jobs.state(c.model.data,"laundry").ready_at,"running cycle survives reload")
			if not restored.data.is_empty(): c.model.data=restored.data
			c.model.data.total_time+=Jobs.LAUNDRY_WAIT; refresh(); await settle()
		c.perform(1,"job_work",key,key); c.perform(1,"job_work",key,key)
		check(Jobs.state(c.public,"laundry").completed.size()==step+1,"laundry stage committed once "+str(step))
		var inventory=c.campaign_inventory.contents()
		check(inventory.get("dirty_laundry",0)==(1 if step==0 else 0) and inventory.get("clean_laundry",0)==(1 if step==2 else 0),"bag reflects physical clothes state "+str(step))
		if step==1: await capture_view("washer-running")
	check(c.model.data.funds==funds,"washer does not reward before return")
	p.position=c.ORIGIN+return_at; c.actions.begin("neighbor_4"); c.perform(1,"job_visit","laundry","neighbor_4"); c.perform(1,"job_visit","laundry","neighbor_4")
	check(Jobs.done(c.public,"laundry") and c.model.data.funds==funds+160 and c.model.data.supplies.aid==aid+1,"hand back clothes and pay exactly once")
	check(not c.campaign_inventory.contents().has("clean_laundry"),"returned clothes removed from bag")
	check(c.model.save_game(),"completed laundry saved")
	var restored=c.State.new(); check(restored.load_game(c.model.save_path) and Jobs.done(restored.data,"laundry"),"completed laundry survives load")
	c.actions.finish(); c.handbook.open("map",false); await capture_view("expanded-phone-map"); c.close_panel()
	c.handbook.open("tasks",false); await capture_view("laundry-complete-phone"); c.close_panel()
	var invalid=c.model.data.duplicate(true); invalid.neighbor_jobs.laundry.completed=[0,2]
	check(not c.model.valid(invalid),"out-of-order laundry save rejected")
	finish_qa()
func finish_qa():
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failures":failures,"details":checks},"\t"))
	print("LAUNDRY_QA ",JSON.stringify({"checks":checks.size(),"failures":failures})); get_tree().quit(0 if failures.is_empty() else 1)

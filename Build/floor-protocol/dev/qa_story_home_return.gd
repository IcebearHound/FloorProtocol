extends "res://dev/qa_story_persistence.gd"
## D1 repair and shop prerequisites are fixtures. Actual door travel and household outcomes.
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func gameplay(): return true
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false
func motion(count=1):
	for i in count:
		c.model.data.total_time+=1.0/60; c.update_doors(1.0/60); c.five_day.interaction.tick(1.0/60)
		publish(); await physics_frame
func aim_leaf():
	var direction=c.targets.home_door.global_position-p.camera.global_position
	p.yaw=atan2(-direction.x,-direction.z); p.pitch=atan2(direction.y,Vector2(direction.x,direction.z).length())
	p.rotation.y=p.yaw; p.camera.rotation.x=p.pitch; c.aim_frame=-1
func ordinary_e():
	for pressed in [true,false]:
		var event=InputEventKey.new(); event.keycode=KEY_E; event.physical_keycode=KEY_E; event.pressed=pressed
		game._input(event)
func repair_passage():
	await fixture("D1-01",["wifi_check","data_pack","repair_sms","ask","slip","callback","admit"])
	var w=c.five_day
	var f=c.model.data.five_day
	var worker=w.actors.repair
	worker.global_position=c.Layout.home_point(c,"Visitor")
	var state=f.world.actors.repair
	state.position=[worker.position.x,worker.position.y,worker.position.z]
	state.phase="entering"
	for direction in ["entering","leaving"]:
		await at("home_door")
		if direction=="leaving":
			c.door_action(1,"home_door")
			check(not c.model.flag("home_door_open"),"a resident may still close up during the repair")
			f.done.pliers=true; f.done.network=true; f.branches.network_repaired=true
			state.phase=direction; state.door_leg=0
		else: w.set_door("home_door",false)
		publish(); c.update_doors(10); await frames()
		var before=worker.global_position
		w.move_actors(1./60.)
		check(worker.global_position.is_equal_approx(before) and c.direct_goal().contains("打开前门"),direction+": closed leaf pauses the worker and points back to the entrance")
		c.door_action(1,"home_door")
		check(c.model.flag("home_door_open") and w.hint("home_door").contains("让开门口"),direction+": native opening restores passage")
		c.door_action(1,"home_door")
		check(c.model.flag("home_door_open"),direction+": another tap cannot close the door on the worker")
		await at("kitchen_charge")
		for i in 900:
			c.update_doors(1./60.); w.move_actors(1./60.)
			if state.phase!=direction: break
			await physics_frame
		var expected="repairing" if direction=="entering" else "left"
		check(state.phase==expected,direction+": worker crosses the real doorway to "+expected)
		if state.phase!=expected: return
	await at("home_door")
	c.door_action(1,"home_door")
	await motion(120)
	check(f.event=="D1-02" and w.interaction.closed("home_door"),"closing after departure unlocks the parcel errand")
func rejected_retry():
	var view=preload("res://scripts/campaign/checkpoint_view.gd")
	var epoch=c.session_clock_epoch
	var stored=FileAccess.get_file_as_bytes(c.model.save_path)
	var good=c.model.data.duplicate(false)
	good.erase("checkpoint")
	var partial=good.duplicate(false)
	partial.erase("supplies")
	var foreign=good.duplicate(false)
	foreign.seed+=1
	c.failure=true
	for bad in [null,{},partial,foreign,{"five_day":"damaged"}]:
		if bad==null: c.model.data.erase("checkpoint")
		else: c.model.data.checkpoint=bad
		c.open_panel("failure")
		var untouched=c.model.data.duplicate(true)
		check(not view.can_leave(c),"normal failure does not offer a premature exit")
		c.request("retry")
		var note=c.panel_body.find_child("CheckpointUnavailable",true,false)
		check(c.failure and c.session_clock_epoch==epoch and untouched==c.model.data,"a rejected checkpoint never reboots or replaces the live inventory")
		check(view.can_leave(c) and not c.model.error.is_empty() and c.model.error in note.text and "Esc" in note.text,"missing or invalid retry reports its cause above the failure screen")
	check(stored==FileAccess.get_file_as_bytes(c.model.save_path),"failed retries preserve the valid save")
	c.model.data.checkpoint=good
	c.request("retry")
	check(not c.failure and c.session_clock_epoch>epoch and c.model.data.five_day.done.has("store") and c.model.data.supplies.flashlight==1,"a valid retry still rebinds the restored world and inventory")

func stale_corrections():
	var at=p.position
	var revision=p.trail_revision
	c._door_unstuck(c.session_clock_epoch-1,revision+1,at+Vector3.RIGHT)
	c._door_unstuck(c.session_clock_epoch,revision,at+Vector3.RIGHT)
	check(p.position==at and p.trail_revision==revision,"old session and stale leaf corrections cannot move a restored actor")
	p.campaign_pose_history.append(at)
	c._door_unstuck(c.session_clock_epoch,revision+1,at)
	check(p.trail_revision==revision+1 and p.campaign_pose_history.is_empty(),"fresh door correction starts a new pose trail")
	c.remember_member(1,false)
	c.attach_member(1,game.reconnect_token)
	# Simulate a newer boot during the two physics frames needed for the map.
	c.boot_generation+=1
	var newer=at+Vector3.RIGHT*.1
	p.position=newer; p.target_pos=newer
	await frames(3)
	check(p.position==newer,"late saved pose cannot overwrite a later boot for the same identity")

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output="res://qa"
	DirAccess.make_dir_recursive_absolute(output)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-story-home-return-settings.cfg"; root.add_child(game); await frames()
	c=game.campaign; c.model.save_path="user://qa-story-home-return.json"
	c.model.begin_five_day(26141003); c.model.save_game(); await game.campaign_loading.begin(true)
	game.set_process(false); game.set_physics_process(false); game.set_process_input(false); game.set_process_unhandled_input(false)
	c.set_process(false); c.social.set_process(false); game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	p=game.local_player; p.set_physics_process(false); p.set_process_input(false); p.set_process_unhandled_input(false); root.gui_disable_input=true
	await repair_passage()
	await fixture("D1-05"); var f=c.model.data.five_day; var w=c.five_day
	for task in ["map","flashlight","bag","receipt","refuse","paper_map"]: f.done[task]=true
	f.history=["D1-01"]; c.model.data.supplies["flashlight"]=1; publish()
	var task=c.State.FiveDay.find_task(c.model.data,"store")
	check(task.station=="home_door" and task.title=="带好手电回家，关好前门" and w.interaction.automatic("D1-05",task),"return task describes and observes actual front door outcome")
	await at("home_door"); w.set_door("home_door",false); publish(); c.update_doors(10); await frames()
	check(not c.actions.collect("home_door",true).any(func(option): return option.value=="D1-05/store"),"front door exposes no store confirmation action")
	check(w.interaction.primary("home_door").is_empty(),"return task cannot replace ordinary E door operation")
	c.request("five_act","D1-05/store","home_door"); c.request("five_phone","D1-05/store","home_door")
	check(not f.done.has("store"),"generic confirm requests cannot complete return outcome")
	# Actual player is outside while closed, so the nearby door alone proves nothing.
	p.global_position=c.Layout.spawn(c,1)+Vector3.UP*61; p.target_pos=p.position; publish(); await motion(20)
	check(not f.done.has("store"),"player outside House cannot complete closed-door return")
	# Use the production authored approach, and ensure it is on the indoor side.
	await at("home_door")
	if not c.residential_space.inside_home(c,p.global_position):
		p.global_position=c.targets.home_door.global_position+Vector3(0,-1,-1.1); p.target_pos=p.position; await frames()
	check(c.residential_space.inside_home(c,p.global_position) and c.Reach.accessible(p,c.targets.home_door),"real indoor front-door approach is physically reachable")
	c.model.data.supplies["flashlight"]=0; publish(); await motion(20)
	check(not f.done.has("store"),"historical flashlight task without actual inventory cannot complete return")
	c.model.data.supplies["flashlight"]=1
	var ally=p.duplicate(); root.add_child(ally); ally.local=false; ally.peer_id=999
	ally.set_process(false); ally.set_physics_process(false); ally.set_process_input(false); ally.set_process_unhandled_input(false)
	ally.global_position=p.global_position+Vector3.UP*61; game.players[999]=ally; c.member_tokens[999]="qa-home-return-ally"
	publish(); await motion(20)
	check(not f.done.has("store"),"one teammate remaining outside blocks automatic return")
	game.players.erase(999); c.member_tokens.erase(999); ally.queue_free()
	w.set_door("home_door",true); publish(); c.update_doors(10); await frames(); aim_leaf()
	check(c.model.flag("home_door_open") and not w.interaction.closed("home_door"),"fixture starts with physically open front leaf")
	check(c.aim()=="home_door","actual camera ray reaches native front leaf or linked frame")
	ordinary_e()
	check(not c.model.flag("home_door_open") and not w.interaction.closed("home_door"),"ordinary E requests close but moving leaf is not yet closed")
	await motion(1)
	check(not f.done.has("store"),"unfinished real door animation cannot complete return")
	await at("kitchen_charge")
	check(c.residential_space.inside_home(c,p.global_position) and not c.Reach.accessible(p,c.targets.home_door),"resident walks away from the handle while the door settles")
	await motion(180)
	check(w.interaction.closed("home_door") and f.done.has("store"),"real completed E closure naturally finishes return outcome")
	check(f.event=="D1-05" and not f.done.has("rest"),"scene proof leaves first-day rest and progression uncompleted")
	await reload_state("D1 physical home return")
	check(c.model.data.five_day.done.has("store") and w.interaction.closed("home_door") and int(c.model.data.supplies.get("flashlight",0))==1,"disk restore retains return completion, flashlight and closed front leaf")
	rejected_retry()
	await stale_corrections()
	FileAccess.open(output.path_join("persistence-home-return.json"),FileAccess.WRITE).store_string(JSON.stringify({"scope":"D1 repair and shop fixtures; real worker passage, ordinary E, authoritative all-inside/inventory guards, actual leaf animation and disk restore; not first-day playthrough","checks":checks,"failures":failures},"\t"))
	print("STORY_HOME_RETURN checks=",checks.size()," failures=",failures.size())
	c.stop(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

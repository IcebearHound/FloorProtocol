extends "res://dev/qa_facility_walk.gd"
## Carry a real breakfast branch through the landing, floor-plan tap and
## a physical checkout of the registered battery stack. No edits to clock,
## enemies, inventory, player pose, search flags or route goals in this route.
## --lift is a separate reader fixture with the preceding jobs completed.
func look_at_site(at: Vector3,label: String):
	for i in 8:
		face(at); await advance()
	await floor_test.shot(label)

var recorded={}

func advance():
	await super.advance()
	if "--through" not in OS.get_cmdline_user_args() or not guide.campaign_facility(): return
	for rule in preload("res://scripts/facility_signals.gd").signals(game,p):
		var key=str(rule[0])+"-"+str(rule[1])
		if recorded.has(key): continue
		recorded[key]=true
		print("FIELD_SIGNAL ",key," at ",game.state.elapsed," time left ",rule[3]," zone ",game.world.layout.at(p.position).id)
		await floor_test.shot("signal-"+str(recorded.size()))

func drill():
	if "--through" in OS.get_cmdline_user_args():
		await super.drill()
		return
	p=game.local_player; guide=game.guidance; previous=p.position; start=game.state.elapsed
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var roof=c.facility_story.landing; var chest=c.facility_story.custody
	if "--lift" in OS.get_cmdline_user_args():
		await call_lift()
		return
	if "--resumed" in OS.get_cmdline_user_args():
		await floor_test.wait(.63)
		if not check(roof.visitor.is_empty() and chest.amount==1. and not chest.displays.battery.visible and p.inventory.amount("battery",p)==3,"return: locked, no apparition, battery remains with its owner"): return
		await floor_test.shot("resumed")
		return
	await floor_test.wait(.75)
	if not check(guide.campaign_facility() and guide.selected=="supply_6" and game.director.automatic and game.monsters.automatic,"active facility targets the actual fuse rack"): return
	if not check(not roof.visitor.is_empty() and roof.status=="门禁失效" and roof.tag.text==chest.stamp,"registration on the lift matches B-07"): return
	var left=c.public.evidence.has("morning_bowl")
	if not check(roof.visitor.body.appearance==p.avatar.appearance and roof.visitor.item.has_node("RiceAndStew")==left,"the recorded double still carries "+("the marked bowl" if left else "the matching stub")): return
	if not check(game.hud.notice.is_empty() or game.hud.notice_until<=game.hud.now,"no competing legacy shift notice"): return
	await floor_test.shot("entry")
	await look_at_site(Vector3(0,1.54,19.6),"reveal")
	await floor_test.wait(1.87)
	if not check(roof.status=="电梯断电" and roof.visitor.is_empty() and not game.ui_block,"leaves close into the existing live elevator"): return
	await floor_test.shot("shut")
	await look_at_site(game.world.targets.exit.position,"reader")
	if not check(p.aim_target()=="exit" and not game.hud.interaction_indicator.visible,"the powered-off reader cannot offer a hold action"): return
	await key_event(KEY_E,true)
	await floor_test.wait(.39)
	if not check(p.hold_progress==0 and not game.state.elevator_called,"a blocked reader cannot start an invisible hold"): return
	await key_event(KEY_E,false)
	await look_at_site(Vector3(0,1.5,11.),"hall")
	await tap(KEY_R); await floor_test.wait(.47)
	var plan=c.panel_body.find_child("EvacuationPlan",true,false)
	if not check(is_instance_valid(plan) and plan.custody.has_area(),"the floor map offers a separate custody target"): return
	await floor_test.shot("plan")
	await click(plan,plan.custody.get_center()); await floor_test.wait(.41)
	if not check(guide.selected=="supply_campaign","tap the B-07 callout instead of the adjacent fuse"): return
	await floor_test.shot("picked")
	await tap(KEY_R)
	if not await travel("supply_campaign"): return
	await look_at_site(chest.to_global(Vector3(0,.33,.319)),"box")
	if not check(p.aim_target()=="supply_campaign","looking at the serial plate hits the original cabinet"): return
	if not check(chest.amount==0 and not chest.displays.aid.visible,"contents stay inside until searched"): return
	await key_event(KEY_E,true); await floor_test.wait(.96)
	await floor_test.shot("partial")
	if not check(chest.amount>.27 and not game.state.searched.has("supply_campaign"),"latch lifts before search commits"): return
	await key_event(KEY_E,false); await floor_test.wait(.55)
	if not check(chest.amount==0. and not p.inventory.bag_open,"interrupting the search closes the lid"): return
	await key_event(KEY_E,true); await floor_test.wait(2.45); await key_event(KEY_E,false)
	var stock=game.state.containers.supply_campaign.items
	if not check(p.storage_key=="supply_campaign" and chest.amount==1. and chest.displays.battery.visible and stock.battery==3,"opened drawer and actual storage agree"): return
	if not check(guide.selected=="supply_6","finding the locker hands tracking back to the fuse"): return
	await floor_test.shot("storage")
	var event=InputEventKey.new(); event.keycode=KEY_E; event.physical_keycode=KEY_E; event.shift_pressed=true; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	await key_event(KEY_E,false); await floor_test.wait(.18)
	if not check(p.has_meta("physical_container") and not p.inventory.bag_open and stock.battery==3,"Shift+E selects but does not remotely take the battery stack"): return
	await floor_test.shot("reach")
	await tap(KEY_E); await floor_test.wait(.65)
	if not check(stock.battery==0 and p.inventory.amount("battery",p)==3 and not chest.displays.battery.visible and chest.displays.aid.visible,"physical pickup empties only the chosen well"): return
	await floor_test.shot("after")
	c.facility_story.checkpoint()
	var result=FileAccess.open(dir.path_join("checkout.json"),FileAccess.WRITE)
	result.store_string(FileAccess.get_file_as_string(c.model.save_path)); result.close()
	if not await operate("supply_6",2.): return
	await floor_test.wait(.42)
	check(game.state.team_fuses==1 and guide.selected=="supply_9" and not game.hud.notice.contains("已取出保险丝"),"the first tube fills one slot without a second banner")
	await floor_test.shot("fuse")

# Isolate the end of the main route from the longer maintenance playthrough.
# Only the jobs and case ownership are staged. Keep the actual call timer.
func call_lift():
	var s=game.state; var lift=c.facility_story.landing
	game.director.automatic=false; game.monsters.automatic=false
	await floor_test.wait(2.5)
	await look_at_site(game.world.targets.exit.position,"before")
	if not check(p.aim_target()=="exit" and game.director.lift_step(p)=="off","real button in reach"): return
	s.power_done=true; s.fuses_installed=true
	await floor_test.wait(.22)
	check(lift.status=="待交接" and not game.hud.interaction_indicator.visible,"reader requires more than power")
	s.reception_done=true; s.orders_done=s.orders_required; s.archive_done=true
	for order in s.orders: order.done=true
	for key in s.wing_relays: s.wing_relays[key]=true
	s.case_ground=true; s.case_pos=Vector3(0,.3,13)
	await floor_test.wait(.33)
	if not check(game.objectives_done() and game.director.lift_step(p)=="lost" and not game.hud.interaction_indicator.visible,"no hold when dossier is missing"): return
	s.case_ground=false; s.case_carrier=p.peer_id
	await floor_test.wait(.33)
	if not game._near(p,"exit"):
		await tap(KEY_E)
		if not check(not game.hud.interaction_indicator.visible and p.inventory.equipped!="case","the edge of the hitbox is out of reach"): return
	if not await travel("exit"): return
	await floor_test.wait(.25)
	await floor_test.shot("take-file")
	await tap(KEY_E); await floor_test.wait(.85)
	if not check(p.inventory.equipped=="case" and not s.elevator_called and game.hud.interaction_indicator.visible,"one tap takes the owned dossier out, not into the lift"): return
	await key_event(KEY_E,true)
	await floor_test.wait(.93); await floor_test.shot("file")
	await floor_test.wait(1.4)
	await key_event(KEY_E,false)
	if not check(s.case_delivered and s.elevator_called and p.inventory.equipped!="case" and game.director.lift_step(p)=="wait","delivered and hands free"): return
	var deadline=s.elevator_ready_at
	await key_event(KEY_E,true); await floor_test.wait(2.25)
	check(p.hold_progress==0 and not game.hud.interaction_indicator.visible and deadline==s.elevator_ready_at and not game.subway.active(),"no progress, repeated call or early departure")
	await key_event(KEY_E,false)
	await floor_test.shot("waiting")
	await floor_test.wait(maxf(.1,deadline-s.elapsed+.38))
	await floor_test.shot("arrived")
	if not check(lift.status=="已到站" and game.director.lift_step(p)=="depart" and game.hud.interaction_indicator.visible,"arrival enables descent"): return
	await key_event(KEY_E,true); await floor_test.wait(2.4); await key_event(KEY_E,false)
	check(game.subway.active(),"reader sends the actual party to the platform")

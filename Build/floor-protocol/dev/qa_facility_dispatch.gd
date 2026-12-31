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
		# A rising exposure readout is still one warning, not 100 screenshots.
		var key=str(rule[0])+"-"+str(rule[1]).get_slice(" 暴露",0)
		if recorded.has(key): continue
		recorded[key]=true
		print("FIELD_SIGNAL ",key," at ",game.state.elapsed," time left ",rule[3]," zone ",game.world.layout.at(p.position).id)
		await floor_test.shot("signal-"+str(recorded.size()))

func resumed_at_saved_position() -> bool:
	var token=c.member_tokens[p.peer_id]
	var record=c.model.data.facility_players.get(token,{})
	var version=preload("res://scripts/campaign/section_relocation.gd").V
	return record.get("section_revision",0)==version and game.state.section_revision==version and Grades.number(p.position)==1 and p.position.distance_to(saved_feet(record))<.08

func reach_reader() -> bool:
	var at=game.world.targets.exit.position
	if not await move_to(Vector2(at.x,at.z-1.6)): return false
	return check(game._near(p,"exit") and game.world.layout.at(p.position).id=="elevator","walk up to the real B1 dispatch reader")

func drill():
	if "--through" in OS.get_cmdline_user_args():
		await super.drill()
		return
	p=game.local_player; guide=game.guidance; previous=p.position; start=game.state.elapsed
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var roof=c.facility_story.landing; var chest=c.facility_story.custody
	if "--grips" in OS.get_cmdline_user_args():
		await grips()
		return
	if "--aboard" in OS.get_cmdline_user_args():
		if not check(resumed_at_saved_position() and game.director.Car.aboard(game.state,p) and roof.stop.collision_layer==0 and not game.subway.active(),"resume at the recorded cabin position with the door open"): return
		await look_at_site(Vector3(0,1.6,15.),"return")
		await floor_test.wait(4.)
		check(game.subway.active(),"manifest rechecked on resume")
		return
	if "--lift" in OS.get_cmdline_user_args():
		await call_lift()
		return
	if "--resumed" in OS.get_cmdline_user_args():
		if not check(resumed_at_saved_position() and game._near(p,chest.KEY),"restore at B-07, not a different floor or the lobby"): return
		await floor_test.wait(.63)
		if not check(roof.visitor.is_empty() and chest.amount==1. and not chest.displays.battery.visible and p.inventory.amount("battery",p)==3,"return: locked, no apparition, battery remains with its owner"): return
		await floor_test.shot("resumed")
		return
	await floor_test.wait(.75)
	if not check(guide.campaign_facility() and guide.selected=="supply_9" and game.director.automatic and game.monsters.automatic,"active facility targets the actual fuse rack"): return
	var left=c.public.evidence.has("morning_bowl")
	var dial=preload("res://scripts/facility_dial.gd")
	if game.state.has("intake_arrival"):
		# The continuous route saved as soon as the relay tripped. It
		# already saw the returning double; never replay that reveal here.
		if not check(roof.visitor.is_empty() and roof.status=="联锁跳脱" and roof.tag.text==chest.stamp and roof.fault.quiet(game.state),"the live alarm and B-07 stamp survive reload without a second visitor"): return
		await floor_test.shot("reloaded-alarm")
		await floor_test.wait(roof.fault.GUIDE_DELAY-roof.fault.since_trip(game.state)+.18)
		if not check(dial.incident_lead(game,guide.current()) and guide.current().cue.area=="备用配电室","first automatic direction names the spare room before the repair order"): return
	else:
		if not check(not roof.visitor.is_empty() and roof.status=="门禁失效" and roof.tag.text==chest.stamp,"registration on the lift matches B-07"): return
		if not check(roof.visitor.body.appearance==p.avatar.appearance and roof.visitor.item.has_node("RiceAndStew")==left,"the recorded double still carries "+("the marked bowl" if left else "the matching stub")): return
	if not check(game.hud.notice.is_empty() or game.hud.notice_until<=game.hud.now,"no competing legacy shift notice"): return
	await floor_test.shot("entry")
	await look_at_site(Vector3(0,1.54,19.6),"reveal")
	await floor_test.wait(1.87)
	if not check(roof.status=="电梯断电" and roof.visitor.is_empty() and not game.ui_block,"leaves close into the existing live elevator"): return
	await floor_test.shot("shut")
	if not await reach_reader(): return
	await look_at_site(game.world.targets.exit.position,"reader")
	if not check(p.aim_target()=="exit" and not game.hud.interaction_indicator.visible,"the powered-off reader cannot offer a hold action"): return
	await key_event(KEY_E,true)
	await floor_test.wait(.39)
	if not check(p.hold_progress==0 and not game.state.elevator_called,"a blocked reader cannot start an invisible hold"): return
	await key_event(KEY_E,false)
	await look_at_site(Vector3(0,1.5,11.),"hall")
	await tap(KEY_R); await floor_test.wait(.47)
	var plan=c.panel_body.find_child("EvacuationPlan",true,false)
	if not check(is_instance_valid(plan) and plan.selected_floor==1 and plan.custody.has_area(),"the floor map offers a separate custody target"): return
	await floor_test.shot("plan")
	await click(plan,plan.custody.get_center()); await floor_test.wait(.41)
	if not check(guide.selected=="supply_campaign","tap the B-07 callout instead of the adjacent fuse"): return
	if not check(not dial.incident_lead(game,guide.current()),"the incident never hides an explicit route selection"): return
	await floor_test.shot("picked")
	await tap(KEY_R)
	if not await travel("supply_campaign"): return
	await look_at_site(chest.to_global(Vector3(0,.33,.319)),"box")
	if not check(p.aim_target()=="supply_campaign","looking at the serial plate hits the original cabinet"): return
	if not check(chest.amount==0 and not chest.displays.aid.visible,"contents stay inside until searched"): return
	await key_event(KEY_E,true); await floor_test.wait(.96)
	await floor_test.shot("partial")
	var search=game.hud.interaction_indicator
	if not check(search.visible and search.card_layout=="supply" and search.size.y<=34 and search.current.progress>0. and search.current.progress<1.,"the live search fits on one low strip with an in-flight progress line"): return
	if not check(chest.amount>.27 and not game.state.searched.has("supply_campaign"),"latch lifts before search commits"): return
	if not check(chest.clasps.levers[1].basis.z.y>.25 and chest.lock.position.y<.56 and chest.lid.basis.z.y>0.,"both catches and the sliding lock clear before the tray rises"): return
	await key_event(KEY_E,false); await floor_test.wait(.55)
	if not check(chest.amount==0. and not p.inventory.bag_open,"interrupting the search closes the lid"): return
	if not check(chest.clasps.bails[0].basis.is_equal_approx(Basis.IDENTITY) and chest.lid.basis.is_equal_approx(Basis.IDENTITY),"wire bail reseats on interrupted search"): return
	await key_event(KEY_E,true); await floor_test.wait(2.45); await key_event(KEY_E,false)
	var stock=game.state.containers.supply_campaign.items
	if not check(p.storage_key=="supply_campaign" and chest.amount==1. and chest.displays.battery.visible and stock.battery==3,"opened drawer and actual storage agree"): return
	if not check(guide.selected=="supply_9","finding the locker hands tracking back to the fuse"): return
	await floor_test.shot("storage")
	if "--inspect" in OS.get_cmdline_user_args() and not await inspect(chest,stock,left): return
	var event=InputEventKey.new(); event.keycode=KEY_ENTER; event.physical_keycode=KEY_ENTER; event.shift_pressed=true; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	await key_event(KEY_ENTER,false); await floor_test.wait(.18)
	if not check(p.has_meta("physical_container") and not p.inventory.bag_open and stock.battery==3,"Shift+Enter selects but does not remotely take the battery stack"): return
	var readout=preload("res://scripts/facility_readout.gd")
	var actions=readout.supply_actions(game,chest.KEY)
	if not check(actions.size()>=2 and actions.front()[0]=="E" and str(actions.front()[1])=="取出备用电池 ×3" and actions.back()==["V","查看箱内"],"show the real quantity and how to reopen the box"): return
	var label=actions.front()[1]
	if not check(label.verb=="取出" and label.item=="备用电池" and label.quantity==" ×3","the action, cell name and count are separate text runs"): return
	if not check(actions.size()==(2 if game.storage.held_item(p,chest.KEY).is_empty() else 3),"only advertise Q for a depositable item in hand"): return
	await floor_test.shot("reach")
	await tap(KEY_E); await floor_test.wait(.65)
	if not check(stock.battery==0 and p.inventory.amount("battery",p)==3 and not chest.displays.battery.visible and chest.displays.aid.visible,"physical pickup empties only the chosen well"): return
	await floor_test.shot("after")
	if "--inspect" in OS.get_cmdline_user_args() and not await deposit(chest,stock): return
	if not check(c.facility_story.checkpoint() and resumed_at_saved_position(),"save the current landing and exact position"): return
	var result=FileAccess.open(dir.path_join("checkout.json"),FileAccess.WRITE)
	result.store_string(FileAccess.get_file_as_string(c.model.save_path)); result.close()
	if not await operate("supply_9",2.): return
	await floor_test.wait(.42)
	check(game.state.team_fuses==1 and guide.selected=="supply_6" and Grades.number(p.position)==3 and not game.hud.notice.contains("已取出保险丝"),"the first tube fills one slot without a second banner")
	check(not dial.incident_lead(game,guide.current()),"taking the first fuse hands over to the real repair state")
	await floor_test.shot("fuse")

# Isolated pose fixture, not a source of route saves or stock.
func grips():
	game.director.automatic=false; game.monsters.automatic=false
	await floor_test.wait(2.7)
	for item in ["flashlight"]+preload("res://scripts/storage.gd").ITEMS:
		p.inventory.counts[item]=1
		game.request_action("inventory_equip",item)
		await floor_test.wait(.81)
		var shown=p.held_light if item=="flashlight" else p.held_detector if item=="detector" else p.arm_motion.item_models.get(item)
		var hand=p.arm_motion.hand
		if not check(is_instance_valid(shown) and shown.visible and hand.visible() and p.arm_motion.grip_error<.003 and p.equipment.current_item==item,"skinned hand and matching supply: "+item): return
		var wrist=hand.bone_pose(hand.wrist)
		var forearm=wrist.origin-hand.bone_pose(hand.forearm).origin
		check(forearm.angle_to(wrist.basis.y)<deg_to_rad(30.),"first-person wrist follows the forearm: "+item)
		check(touches(hand,shown,item),"grip meets the displayed housing: "+item)
		if item=="detector": check(shown.basis.y.dot((-shown.position).normalized())>.6,"reader faces the player")
		await floor_test.shot("palm-"+item)
	game.request_action("inventory_equip","none")
	await floor_test.wait(.65)
	check(not p.held_arms.visible and not p.held_detector.visible,"stowing supplies clears the hand")

# Check the rendered skin, independently of the wrist target. Build the
# prop BVH only in this drill, not on the game thread during an ordinary draw.
func touches(hand,shown: Node3D,item: String) -> bool:
	# Work in millimetres so a short normal probe against a small ring
	# or a knurled surface isn't rounded out by triangle intersections.
	var mm=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1000.),Vector3.ZERO)*shown.global_transform.affine_inverse()
	var faces=PackedVector3Array()
	for part in shown.find_children("*","MeshInstance3D",true,false):
		if part.mesh and part.is_visible_in_tree(): faces.append_array(mm*part.global_transform*part.mesh.get_faces())
	var prop=TriangleMesh.new()
	if faces.is_empty() or not prop.create_from_faces(faces): return false
	var held=hand.mesh as MeshInstance3D
	var baked=bake_hand(held)
	if not baked: return false
	var skin=baked.surface_get_arrays(0)
	var points=mm*held.global_transform*skin[Mesh.ARRAY_VERTEX]
	var normals=skin[Mesh.ARRAY_NORMAL]
	var bones=held.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES]
	var stride=int(bones.size()/points.size())
	var hits={}
	for i in points.size():
		var bind=held.skin.get_bind_name(bones[i*stride])
		var tag=String(bind).trim_suffix("Roll").trim_suffix("Base").trim_suffix("Mid").trim_suffix("Tip")
		if hits.has(tag) or tag in ["Forearm","UpperSleeve"]: continue
		var step=mm.basis*held.global_basis*normals[i]*.0025
		if not prop.intersect_segment(points[i]-step,points[i]+step).is_empty():
			hits[tag]=true
	print("SKIN_CONTACT ",item," ",hits.keys())
	if item=="aid": return hits.has("Wrist") or hits.size()>=2
	var count=0
	for digit in ["Index","Middle","Ring","Little"]:
		if hits.has(digit): count+=1
	return hits.has("Thumb") and count>=3

# --inspect spends additional live time at B-07. All input still passes
# through the game, including clicks on the projected wells.
func inspect(chest,stock: Dictionary,left: bool) -> bool:
	var view=game.hud.backpack.storage_view
	var monitor=chest.monitor
	var now=game.state.elapsed
	if not check(view.at_case() and chest.inspection.lens.current and not p.camera.current and monitor.occupants==1,"open on a single claimant in the real lid"): return false
	var pack=game.hud.backpack.pack
	if not check(pack.cells.slice(pack.POCKETS)==c.campaign_inventory.quick and pack.cells.size()==24,"drawer uses the same six belt positions as B"): return false
	for item in c.campaign_inventory.contents():
		if not check(pack.cells.count(item)==1,"one personal slot for "+item): return false
	for i in view.Storage.ITEMS.size():
		if not check(view.cell(i,0).end.x<846,"visible tray clears the bag "+str(i)): return false
	var rows=view.commands(true)
	if not check(view.selected==0 and rows.size()==1 and rows[0].key=="左键" and rows[0].title=="取出 ×3","empty pockets cannot offer deposit; stack uses the actual three cells"): return false
	await floor_test.wait(2.64)
	await floor_test.shot("claimants")
	if not check(game.state.elapsed>now+2. and game.players.size()==1 and monitor.occupants==2 and monitor.triggered,"the clock continues and a second face appears, not a second player"): return false
	if not check(monitor.reflection.body.appearance==p.avatar.appearance and monitor.reflection.item.has_node("RiceAndStew")==left,"the second claimant carries the morning choice"): return false
	var count=stock.aid
	await click(game.hud.canvas,view.cell(1,0).get_center())
	await floor_test.wait(.25)
	if not check(p.camera.current and not view.at_case() and not p.inventory.bag_open and stock.aid==count and game.storage.intent(p,chest.KEY).get("item","")=="aid","click a physical pouch, return to the original camera without taking it"): return false
	if not check(monitor.answered and monitor.occupants==0,"one sound behind the player as the screen goes out"): return false
	await floor_test.shot("pouch")
	await tap(KEY_V); await floor_test.wait(.26)
	if not check(view.at_case() and not p.has_meta("physical_container") and p.storage_key==chest.KEY,"V returns to the same live tray without taking anything"): return false
	await tap(KEY_ESCAPE)
	await floor_test.wait(.24)
	if not check(p.camera.current and not view.at_case() and not p.inventory.bag_open and not p.has_meta("physical_container") and stock.aid==count,"cancel clears both lens and intent"): return false
	await tap(KEY_E); await floor_test.wait(.26)
	return check(view.at_case() and view.selected==0,"return directly to available stock")

func deposit(chest,stock: Dictionary) -> bool:
	var view=game.hud.backpack.storage_view
	await tap(KEY_E); await floor_test.wait(.26)
	if not check(view.at_case() and view.selected==1,"open on a pouch instead of a depleted well"): return false
	await tap(KEY_LEFT); await floor_test.wait(.16)
	await floor_test.shot("full")
	var rows=view.commands(true)
	if not check(view.selected==0 and rows.size()==1 and rows[0].key=="左键" and rows[0].title=="放入 ×3","no withdrawal for a depleted well and full pockets"): return false
	await tap(KEY_E)
	if not check(view.at_case() and not p.has_meta("physical_container"),"hidden withdrawal cannot select an empty well"): return false
	await click(game.hud.canvas,rows[0].rect.get_center()); await floor_test.wait(.18)
	if not check(not view.at_case() and game.storage.intent(p,chest.KEY).get("equip",false),"only a deposit is armed"): return false
	await tap(KEY_E); await floor_test.wait(.56)
	await floor_test.shot("hand")
	if not check(p.held_arms.visible and p.arm_motion.grip_error<.01,"a drawn cell rests on the real sleeve"): return false
	if not check(p.inventory.equipped=="battery" and stock.battery==0,"draw one cell by hand"): return false
	var actions=preload("res://scripts/facility_readout.gd").supply_actions(game,chest.KEY)
	if not check(actions.size()==2 and actions[0][0]=="E" and str(actions[0][1])=="放入备用电池" and actions[1]==["V","查看箱内"],"no duplicate E or disabled command for a single cell in hand"): return false
	await tap(MOUSE_BUTTON_LEFT)
	if not check(stock.battery==0 and p.has_meta("physical_container"),"no second binding for a selected single deposit"): return false
	await tap(KEY_E); await floor_test.wait(.68)
	if not check(stock.battery==1 and p.inventory.amount("battery",p)==2 and chest.battery_rack.cells[0].visible and not chest.battery_rack.cells[1].visible,"deposit leaves one cell in the well"): return false
	await tap(KEY_E); await floor_test.wait(.28)
	await floor_test.shot("split")
	if not check(view.at_case() and view.commands(false).size()==2 and view.available(0)==1 and view.available(1)==2,"only one out or two back"): return false
	await tap(KEY_ENTER); await floor_test.wait(.16); await tap(KEY_E); await floor_test.wait(.67)
	return check(p.camera.current and stock.battery==0 and p.inventory.amount("battery",p)==3 and not chest.displays.battery.visible,"reclaim exactly the deposited cell before saving")

# Isolate the end of the main route from the longer maintenance playthrough.
# Only the jobs and case ownership are staged. Keep the actual call timer.
func call_lift():
	var s=game.state; var lift=c.facility_story.landing
	game.director.automatic=false; game.monsters.automatic=false
	await floor_test.wait(2.5)
	if lift.fault.quiet(s):
		if not check(s.intake_arrival.has("trip_at") and not lift.working,"trip disables the reader until the circuit settles"): return
		await floor_test.wait(lift.fault.GUIDE_DELAY-lift.fault.since_trip(s)+.12)
	var contact=game.world.targets.exit
	if not check(contact.position.distance_to(lift.intake.global_position)<.1 and contact.area.global_position.distance_to(contact.position)<.01,"the original interaction volume is on the installed reader"): return
	if not await reach_reader(): return
	await look_at_site(game.world.targets.exit.position,"before")
	if not check(p.aim_target()=="exit" and game.director.lift_step(p)=="off","real button in reach"): return
	check(on_glass(lift.car,"B1/来访核验"),"B1 stop on the lobby glass, not the car number")
	s.power_done=true; s.fuses_installed=true
	await floor_test.wait(.22)
	check(lift.status=="待交接" and not game.hud.interaction_indicator.visible,"reader requires more than power")
	s.reception_done=true; s.orders_done=s.orders_required; s.archive_done=true
	s.facility_done.facility_office=true; s.facility_done.facility_dense=true
	for order in s.orders: order.done=true
	for key in s.wing_relays: s.wing_relays[key]=true
	s.case_ground=true; s.case_pos=Vector3(0,.3,13)
	await floor_test.wait(.33)
	if not check(game.objectives_done() and game.director.lift_step(p)=="lost" and not game.hud.interaction_indicator.visible,"no hold when dossier is missing"): return
	s.case_ground=false; s.case_carrier=p.peer_id
	await floor_test.wait(.33)
	if not await move_to(Vector2(contact.position.x,contact.position.z-2.94)): return
	await look_at_site(contact.position,"edge")
	await tap(KEY_E)
	if not check(not game._near(p,"exit") and not game.hud.interaction_indicator.visible and p.inventory.equipped!="case","the edge of the hitbox is out of reach"): return
	if not await travel("exit"): return
	await floor_test.wait(.25)
	await floor_test.shot("take-file")
	await tap(KEY_E); await floor_test.wait(.85)
	if not check(p.inventory.equipped=="case" and not s.elevator_called and game.hud.interaction_indicator.visible,"one tap takes the owned dossier out, not into the lift"): return
	var file=preload("res://scripts/campaign/safe07_underprint.gd")
	if file.active(s) and file.signed(s) and not s.section_file.has("choice") and not s.section_file.has("last_call"):
		await key_event(KEY_E,true); await floor_test.wait(.34)
		if not check(p.station_latched and p.hold_progress==0. and not s.case_delivered and s.section_file.has("last_call"),"two witnesses ring once before the lift takes a file"): return
		await key_event(KEY_E,false); await floor_test.wait(.17)
	await key_event(KEY_E,true)
	await floor_test.wait(.48); await floor_test.shot("file")
	var reader=lift.intake
	if not check(reader.live and reader.framing() and reader.sheet.visible and reader.pressure>0. and not game.ui_block and reader.feed.find_world_3d()==p.get_world_3d(),"live rear corridor and physical intake, controls remain active"): return
	await key_event(KEY_E,false); await floor_test.wait(.2)
	if not check(not s.case_delivered and not s.elevator_called and p.hold_progress==0. and p.camera.current and p.inventory.equipped=="case" and s.case_carrier==p.peer_id and not reader.sheet.visible,"interrupted intake returns the file"): return
	await floor_test.shot("returned")
	await key_event(KEY_E,true); await floor_test.wait(.42)
	if not check(reader.framing(),"second attempt engages the tray"): return
	var yaw=p.yaw
	await tap(KEY_C); await floor_test.wait(.35)
	await key_event(KEY_E,false)
	if not check(absf(angle_difference(yaw,p.yaw))>3.1 and p.camera.current and not reader.live and not reader.sheet.visible and not s.elevator_called and s.case_carrier==p.peer_id and p.inventory.equipped=="case" and p.hold_progress==0.,"pivot with E held withdraws the file before turning"): return
	await floor_test.shot("withdrawn")
	await tap(KEY_C); await floor_test.wait(.38)
	for i in 6:
		face(game.world.targets.exit.position)
		await advance()
	await key_event(KEY_E,true); await floor_test.wait(1.19)
	await key_event(KEY_E,false)
	if not check(s.case_delivered and s.elevator_called and p.inventory.equipped!="case" and game.director.lift_step(p)=="wait","delivered and hands free"): return
	if not check(p.camera.current and not reader.live and reader.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED and reader.heading.text=="已入柜","receipt restores floor display and parks the feed"): return
	var deadline=s.elevator_ready_at
	await key_event(KEY_E,true); await floor_test.wait(2.25)
	check(p.hold_progress==0 and not game.hud.interaction_indicator.visible and deadline==s.elevator_ready_at and not game.subway.active(),"no progress, repeated call or early departure")
	await key_event(KEY_E,false)
	await floor_test.shot("waiting")
	var eta=lift.status.replace(" ","").trim_prefix("到站")
	check(eta.ends_with("秒") and on_glass(lift.sign,"到站"+eta) and on_glass(lift.car,"接驳梯"+eta) and on_glass(lift.tag,"来梯上行"),"reader and car show the same recall countdown")
	if not await move_to(Vector2(0,16.)): return
	await look_at_site(Vector3(0,1.52,20.),"en-route")
	Input.action_press("forward"); await floor_test.wait(1.85)
	Input.action_release("forward"); await floor_test.wait(.2)
	if not check(p.position.z<19.1 and p.position.z>18.3 and lift.stop.collision_layer==1,"shut threshold blocks walking"): return
	if not await move_to(Vector2(0,15.84)): return
	face(Vector3(0,1.43,20.))
	await floor_test.wait(maxf(.1,deadline-s.elapsed-.42))
	await floor_test.shot("opening")
	await floor_test.wait(.87)
	await floor_test.shot("arrived")
	if not check(lift.status=="已到站" and game.director.lift_step(p)=="enter" and not game.hud.interaction_indicator.visible,"walk in; arrival never enables E travel"): return
	for panel in [lift.car,lift.sign,lift.tag]:
		check(panel.face.is_visible_in_tree() and is_instance_valid(panel.depth_glass) and not panel.depth_glass.visible,"printed arrival replaces recall glass "+str(panel.get_path()))
	if not await reach_reader(): return
	await look_at_site(game.world.targets.exit.position,"after-call")
	if not check(p.aim_target()=="exit","reader remains physically targetable"): return
	await key_event(KEY_E,true); await floor_test.wait(2.4); await key_event(KEY_E,false)
	if not check(not game.subway.active() and p.hold_progress==0 and not game.hud.interaction_indicator.visible,"reader cannot teleport from lobby"): return
	if not await move_to(Vector2(0,17.35)): return
	if not await move_to(Vector2(0,20.56)): return
	if not check(s.has("lift_full_at") and game.world.layout.at(p.position).id=="elevator" and not game.monsters.eligible(p),"real car is inside the lift and out of the chase"): return
	face(Vector3(0,1.5,15))
	if not await move_to(Vector2(0,18.26)): return
	if not check(not s.has("lift_full_at") and not game.subway.active() and game.monsters.eligible(p),"stepping back cancels departure and protection"): return
	if not await move_to(Vector2(0,21.27)): return
	face(Vector3(0,1.56,22.41))
	await floor_test.shot("inside")
	if not check(c.facility_story.checkpoint() and resumed_at_saved_position(),"save the current landing and exact position"): return
	var result=FileAccess.open(dir.path_join("aboard.json"),FileAccess.WRITE)
	result.store_string(FileAccess.get_file_as_string(c.model.save_path)); result.close()
	face(Vector3(0,1.52,14.))
	await floor_test.wait(.94)
	await floor_test.shot("closing")
	face(Vector3(0,1.67,22.42))
	await floor_test.wait(1.2)
	await floor_test.shot("duplicate")
	if c.public.evidence.has("morning_return"):
		check(lift.cabin.reflection and lift.cabin.count_text.text.ends_with("02  /  01") and game.director.outside_lift()==0,"only the display counted an extra passenger")
	await floor_test.wait(1.55)
	check(game.subway.active(),"walk-in sends the actual party to the platform")

func on_glass(panel,legend: String) -> bool:
	var glass=panel.depth_glass
	return is_instance_valid(glass) and glass.is_visible_in_tree() and glass.text.replace(" ","")==legend and not panel.face.visible

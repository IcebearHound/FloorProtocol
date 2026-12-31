extends "res://dev/qa_five_day_continuous.gd"
## Both ends of the service line, continuing from the real inspection save.
func tap(code):
	key(code); key(code,false)

func route():
	await fifth_day_well_route()

func fifth_day_well_route():
	var u=c.five_day.underground
	if u.tools_line.state().mode=="ready" and c.residential_space.inside_home(c,p.global_position):
		var remote=u.aid.phone_step(c.public.five_day)
		if remote.is_empty():
			check(c.handbook.destination()=="five_bypass_indicator","indoor dispatch remains available without a handset")
		else:
			check(c.handbook.destination().is_empty() and "外墙喇叭" in c.goal_text(),"phone guidance does not send the player to the wall switch")
		if OS.get_environment("FLOOR_PROTOCOL_WELL_PHONE")=="1":
			if not await phone_app("家庭"): return
			if not await actual_button("开外墙喇叭"): return
			await step(6)
			if not check(u.aid.state().alarm_on and not c.public.five_day.world.preparation.alarm_on and c.handbook.destination()=="five_bypass_indicator","remote output starts before visiting the instrument; the next pin is for dispatch"): return
			key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
	await capture_endpoint("outset")
	if not await check_survey(): return
	await super.fifth_day_well_route()

func check_survey() -> bool:
	if not await phone_app("地图"): return false
	if not await actual_button("导航当前任务"): return false
	var chart
	for child in c.panel_body.find_children("*","Control",true,false):
		if child.get_script()==preload("res://scripts/campaign/phone_map.gd"): chart=child; break
	if not check(is_instance_valid(chart),"real district map is present"): return false
	chart.update_route()
	await step(8)
	var done=c.public.five_day.done
	var clue="侧院井底"
	if done.has("rubbing"): clue="回屋"
	elif done.has("crank"): clue="拓印"
	elif done.has("mark"): clue="从屋里开"
	elif done.has("module"): clue="到位"
	for lower in [false,true]:
		if chart.below()!=lower: chart.toggle_layer(); await step(5)
		var marks=chart.Survey.points(c,lower)
		if not check(marks.size()==2 and chart.route_readback().note.contains(clue),"map explains the fault above and below ground"): return false
		var u=c.five_day.underground
		var here=c.map.to_local(u.gates.metro.global_position if lower else c.ORIGIN+u.well.CENTER)
		if not check(marks[0].at.distance_to(Vector2(here.x,here.z))<.01,"circle belongs to the physical gate or shaft, not the toolbox"): return false
		if not done.has("cage"):
			var device="five_well_module" if lower else "five_bypass_indicator"
			var target=c.map.to_local(c.targets[device].global_position)
			if not check(marks[1].at.distance_to(Vector2(target.x,target.z))<.01,"second ring sits on the socket below or the instrument indoors"): return false
		for mark in marks:
			var pt=chart.screen_point(mark.at)
			if not check(pt.y>chart.HEADER and Rect2(Vector2.ZERO,chart.size).has_point(pt),"marks fit in initial task view"): return false
		await capture_endpoint("fault-underground" if lower else "repair-surface")
	tap(KEY_ESCAPE); await step(6)
	return check(not game.ui_block,"map leaves control with the operator")

func aim(target: Node3D):
	await super.aim(target)
	if target==c.targets.five_well_door and not c.public.five_day.done.has("cage"):
		check(c.handbook.destination()=="five_well_door","compass stops at the closed shutter instead of the hidden drive")
		var u=c.five_day.underground.well
		var q=u.shutter
		var parts=q.slats
		if not check(parts.size()==21 and parts.all(func(link):return link.get_node("OverlappingHem").mesh==parts[0].get_node("OverlappingHem").mesh),"all 21 pressed links use the same winding die"): return
		check(parts[11].get_node("Escutcheon").is_visible_in_tree() and u.door.get_node("TwinGuides").is_visible_in_tree(),"the pull travels on a real link between fixed runners")
		await capture_endpoint("shutter")
	if target==c.targets.five_well_toolbox:
		var lift=c.five_day.underground.lift
		check(c.handbook.destination() in [lift.CALL,lift.DOOR],"guidance stays on the cage instead of the moving box")
		check(c.aim()=="five_well_toolbox" and c.five_day.hint(c.aim()).begins_with("[ E ]"),"the optional manual pickup remains available before reaching the case")
		var shell=target.get_parent().get_node("Tooling07/Drawbolts")
		var badge=target.get_parent().get_node("Tooling07/CaseBadge07")
		check(shell.is_visible_in_tree() and badge.is_visible_in_tree() and badge.mesh.material.albedo_texture==preload("res://assets/fieldwork/refuge/case_07.png"),"draw catches and the 07 badge are on the actual moving guide load")
		await capture_endpoint("case")
		var line=c.five_day.underground.tools_line
		check(line.sling.is_visible_in_tree(),"four load cables still attached at pickup")
		p.pitch=.41
		await step(5)
		await capture_endpoint("roller")
		await super.aim(target)
		check(c.aim()=="five_well_toolbox","looking up at the carriage never consumes the case")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id=="cage":
		check(not c.item_intro.shown.has("well_toolbox") and not game.ui_block,"the guide case went straight to inventory")
		check(c.five_day.underground.lift.hint().contains("[ E ]"),"closed cage offers the actual takeover key")
		await capture_endpoint("cage")
	if task_id=="rubbing":
		check(c.aim()!="five_well_rubbing","wheel no longer advertises the adjacent paper")
		await step(27)
		var paper=c.five_day.underground.repair.paper
		await aim(c.targets.five_well_rubbing)
		if not check(paper.is_visible_in_tree() and paper.global_position.distance_to(c.targets.five_well_rubbing.global_position)<.035,"actual printed ticket sits at the pickup ray in the lower bank"): return false
		check(not c.five_day.physical_sources.has("D5-03/rubbing/plate_rubbing"),"no blank handheld proxy over the stamped section")
		await capture_endpoint("impression")
	if not await super.physical(task_id,move_to_station): return false
	var next_parts={"cage":"plate","plate":"module","module":"mark","mark":"crank","crank":"rubbing","rubbing":"screen"}
	if task_id in next_parts:
		var marks=preload("res://scripts/campaign/well_survey.gd").points(c,true)
		var state="已修好" if task_id in ["crank","rubbing"] else "待锁紧" if task_id in ["module","mark"] else "断电不通"
		if not check(marks.size()==2 and marks[0].label.contains(state),"gate reflects the power and latch separately after "+task_id): return false
		var part="five_well_"+next_parts[task_id]
		var part_at=c.map.to_local(c.targets[part].global_position)
		if not check(part in marks[1].anchors and marks[1].at.distance_to(Vector2(part_at.x,part_at.z))<.01,"action circle follows the real device: "+part): return false
	if task_id=="plate" and OS.get_environment("FLOOR_PROTOCOL_TRY_SPARE")=="1":
		if not await try_spare(): return false
	if task_id in ["mark","module","plate","crank","rubbing"]:
		await capture_endpoint(task_id)
	return true

# The same cabin can change hands between input devices without a UI reset.
func left_stick(value: float):
	var motion=InputEventJoypadMotion.new()
	motion.device=11; motion.axis=JOY_AXIS_LEFT_Y; motion.axis_value=value
	root.push_input(motion,true)

func drive_with_stick(lift) -> bool:
	var before=lift.state().height
	left_stick(.94); await step(22)
	var down=lift.state().height
	if not check(down<before-.3 and lift.sent_axis==-1 and p.traversing and absf(p.position.y-c.ORIGIN.y-down)<.002,"live stick lowers the cabin with the operator after a keyboard stop"): return false
	left_stick(.0); await step(2)
	var stopped=lift.state().height
	await step(12)
	if not check(absf(lift.state().height-stopped)<.001 and lift.sent_axis==0,"centering the stick holds depth on the actual line"): return false
	left_stick(-.95); await step(17)
	if not check(lift.state().height>stopped+.21 and lift.sent_axis==1,"the same stick reverses the moving wheel"): return false
	await capture_endpoint("shaft-pad")
	game.field_pad.connection(11,false); await step(2)
	stopped=lift.state().height
	await step(20)
	return check(absf(lift.state().height-stopped)<.001 and lift.sent_axis==0,"disconnect brakes before a host heartbeat expires")

func lift_drive(label: String,code: int,height: float) -> bool:
	var u=c.five_day.underground
	var gauge=u.well.depth
	if code==KEY_S:
		key(code,true,true); await step(158)
		if not check(p.held_arms.visible and p.arm_motion.shown_item=="none" and p.arm_motion.grip_error<.003,"operator stows the phone and grips the moving wheel"): return false
		if not check(p.arm_motion.surface.visible and p.arm_motion.viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"empty slot still draws the operating hand"): return false
		# A rendered frame may batch multiple fixed ticks. Measure all
		# four representations at the same presentation boundary.
		print("WELL_FIXED height=",u.lift.state().height," cabin=",u.well.cabin.position.y," digits=",gauge.digits.text)
		await RenderingServer.frame_post_draw
		var drop=u.well.CENTER.y-u.lift.state().height
		var rendered=u.well.CENTER.y-u.well.cabin.position.y
		var needle_depth=(.163-gauge.needle.position.y)/.326*gauge.range_m
		print("WELL_PRESENTED drop=",drop," cabin=",rendered," needle=",needle_depth," digits=",gauge.digits.text)
		if not check(absf(drop-rendered)<.001 and absf(drop-needle_depth)<.001 and gauge.digits.text=="%.1f m"%drop,"cabin, needle and numeric indicator match the actual depth on the displayed frame"): return false
		await capture_endpoint("drive")
		var stopped=u.lift.state().height
		key(code,false,true); await step()
		check(absf(stopped-u.lift.state().height)<.001,"release brakes on the next physics tick")
		await RenderingServer.frame_post_draw
		var contact=gauge.grip.global_position
		await step(32)
		if not check(absf(stopped-u.lift.state().height)<.001 and gauge.grip.global_position.distance_to(contact)<.001 and absf(gauge.needle.position.y)<.145,"let go halfway: both cabin and gauge stop between landings"): return false
		await capture_endpoint("shaft")
		if not await drive_with_stick(u.lift): return false
		stopped=u.lift.state().height
		await RenderingServer.frame_post_draw
		contact=gauge.grip.global_position
		key(KEY_W,true,true); await step(17)
		await RenderingServer.frame_post_draw
		var reversed=u.lift.state().height
		check(reversed>stopped+.18 and gauge.grip.global_position.distance_to(contact)>.16,"reverse lifts both the car and the rotating handle")
		key(KEY_S,true,true); await step(9)
		check(absf(reversed-u.lift.state().height)<.001,"opposing keys brake instead of silently driving down")
		key(KEY_S,false,true); key(KEY_W,false,true); await step(2)
	else:
		key(code,true,true); await step(278)
		if not check(p.held_arms.visible and u.lift.sent_axis==1,"the returning operator takes the handwheel back"): return false
		await capture_endpoint("up")
		key(code,false,true); await step(2)
	if not await super.lift_drive(label,code,height): return false
	await RenderingServer.frame_post_draw
	return check(absf(gauge.needle.position.y-(-.163 if code==KEY_S else .163))<.002,"depth needle reaches actual landing")

func try_spare() -> bool:
	var r=c.five_day.underground.repair
	check(c.aim() not in r.slots,"looking at the ID plate does not pick a nearby module")
	var index=r.expected(c.public)%3
	var key_name=r.slots[index]
	var tray=c.targets[key_name]
	if not await walk("different BP on the physical shelf",tray.get_parent().to_global(tray.get_meta("approach"))): return false
	await aim(tray)
	if not check(c.aim()==key_name,"aim selects the other physical BP"): return false
	tap(KEY_E)
	for i in 310:
		await step()
		if r.pickup_attached and Time.get_ticks_msec()-r.pickup_lift_started>=int(r.PICKUP_LIFT_MSEC): break
	if not check(p.inventory.equipped=="well_bypass" and r.pickup_attached and int(r.state().selected)==index+1 and not game.ui_block,"wrong BP is held, never auto-substituted"): return false
	check(c.goal_text().contains("拿错了") and not r.guard("module",1).is_empty() and not r.state().inserted,"incorrect module keeps socket empty and points back to plate")
	check(not c.item_intro.shown.has("well_bypass"),"pickup doesn't trigger a modal inventory receipt")
	var suit=p.equipment
	var grip=suit.well_module_pose
	if not check(suit.well_arm_root.is_visible_in_tree() and suit.sleeve_parts.size()==2 and suit.sleeve_parts[0].is_visible_in_tree(),"visible arc sleeve on the actual operating arm"): return false
	if is_instance_valid(p.avatar.detailed_face):
		check(suit.bypass_grip.active() and not suit.well_arm_meshes.is_empty() and not p.held_arms.visible,"one fitted BP grip, without the inventory view arm")
		for row in suit.well_arm_meshes:
			if row.source.get_ref()!=p.avatar.detailed_face: continue
			var mesh=row.copy.mesh
			for i in mesh.get_surface_count():
				var arrays=mesh.surface_get_arrays(i)
				var marks=arrays[Mesh.ARRAY_TEX_UV2]
				for vertex in arrays[Mesh.ARRAY_INDEX]:
					if marks[vertex].y>=0.:
						check(false,"no inner shirt or open shoulder pokes through the service sleeve")
						break
	var cuff=suit.sleeve_parts[0]
	var delta=cuff.to_global(Vector3.UP*.232).distance_to(grip.forearm.origin)
	var elbow=suit.sleeve_parts[1]
	var offset=elbow.to_global(Vector3.UP*.271).distance_to(grip.shoulder.origin)
	var wrist=cuff.global_position.distance_to(grip.skin_hand.origin)
	print("BANK cuff_mm=",wrist*1000.," elbow_mm=",1000.*delta," shoulder_mm=",offset*1000.)
	check(maxf(delta,maxf(offset,wrist))<.002,"insulated sleeve follows the three final joints")
	var bank=r.fittings.get_node("InstrumentBank")
	var guide=r.module_socket.get_node("BypassReceptacle")
	check(bank.mesh.get_surface_count()<=12 and guide.is_visible_in_tree(),"complete service cabinet on one body with recessed terminals")
	for i in 3:
		var cartridge=r.module_visuals[i]
		var id=cartridge.get_node("ModuleID")
		check(id.text=="BP-"+str(i+1) and id.is_visible_in_tree() and cartridge.get_node("VoltageMark").text=="24V","one bevel transfer for BP-"+str(i+1))
		check(cartridge.get_node("Detail").mesh==r.module_visuals[0].get_node("Detail").mesh,"shared cartridge casting "+str(i+1))
	var walls=c.five_day.underground.well.unlined
	print("BANK surfaces=",walls.size())
	var behind=false
	for row in walls:
		if str(row[0].name)=="AuthoredCutPart4" and row[1]==1 and row[0].get_active_material(1) is ShaderMaterial and row[0].get_active_material(0) is StandardMaterial3D: behind=true
	check(behind,"the recut brick behind the terminal carries mortar, leaving concrete intact")
	await capture_endpoint("wrong")
	var prior_pitch=p.pitch
	p.pitch=-1.08; await step(10)
	await capture_endpoint("bp-grip-down")
	p.pitch=prior_pitch; await step(3)
	return true

func operate_yard(u) -> bool:
	var face=u.watch.face
	if not check(is_instance_valid(face) and not face.online and not u.watch.feed.texture and face.caption.text.contains("离线"),"no image at unpowered home station"): return false
	if OS.get_environment("FLOOR_PROTOCOL_WELL_PHONE")=="1":
		if not check(face.ringing and face.buttons[0].disabled,"the wall control follows the handset"): return false
		tap(KEY_2); await step(5)
	check(c.field_panel.keys.size()==4 and face.buttons[1].disabled and face.buttons[3].disabled,"silent speaker and stowed box show their actual stops")
	await capture_endpoint("yard")
	if not await opening_click(face.buttons[0],"start the exterior speaker"): return false
	await step(5)
	if not check(face.ringing and face.buttons[0].disabled and u.aid.sound.playing,"speaker state and spatial source match pressed rocker"): return false
	tap(KEY_2); await step()
	if not check(not u.aid.state().alarm_on,"key 2 immediately turns off the shared output"): return false
	# In accelerated runs the mixer runs on a different clock from physics.
	for i in 32:
		if not face.ringing and not u.aid.sound.playing: break
		await process_frame
	if not check(not face.ringing and not u.aid.sound.playing,"both the speaker and the panel fall silent"): return false
	tap(KEY_3); await step(90)
	if not check(face.mode=="outbound" and face.carriage>.03 and not face.buttons[3].disabled,"carriage advances with the physical box"): return false
	var travel=face.carriage
	if not await opening_click(face.buttons[3],"recall mid-run"): return false
	await step(27)
	check(face.mode=="returning" and face.carriage<travel,"the same box reverses")
	tap(KEY_1); tap(KEY_3); await step(130)
	await capture_endpoint("sending")
	return check(face.ringing and face.mode=="outbound" and face.carriage>travel and not u.watch.feed.texture,"speaker and guide work independently of the camera")

func check_well_mouth(u) -> bool:
	var watch=u.watch
	var face=watch.face
	if not check(is_instance_valid(face) and face.online and not face.feed.texture and face.latched,"powered but no instant picture; mechanical lock is current"): return false
	check(face.mode=="taken" and face.buttons[2].disabled and face.buttons[3].disabled,"box in pack cannot move on the guide")
	await step(50)
	check(watch.displayed_at<0 and not watch.feed.texture and not watch.checked and c.handbook.destination()==watch.TARGET,"no early signal or premature change of destination")
	for i in 220:
		if not watch.frames.is_empty(): break
		await step()
	if not check(not watch.frames.is_empty(),"camera captures real optical samples"): return false
	var frame=watch.frames[0]
	for i in 210:
		if watch.displayed_at>=frame.time: break
		await step()
	if not check(watch.feed.texture==frame.texture and face.silhouette==frame.seen and face.age>=2.,"exposure and sighting travel together through delay buffer"): return false
	check(watch.checked and c.handbook.destination()==u.lift.CONTROL,"after seeing the delayed frame the operator is directed to the lower cage")
	await capture_endpoint("monitor")
	if not face.ringing: tap(KEY_1)
	await step(5*60)
	await capture_endpoint("return")
	return check(face.ringing and watch.displayed_at>frame.time and watch.feed.texture!=frame.texture,"optics advance while the shared alarm draws power")

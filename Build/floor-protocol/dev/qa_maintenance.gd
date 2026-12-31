extends SceneTree
## Resume a QA-only rolling facility save. Isolated interaction drill, not a walking speedrun:
## reposition at the original props using the shift and metro test rigs. Use real holds,
## checks, inventories, route preconditions, train draws and final campaign persistence.
class FloorProbe extends "res://scripts/shift_qa.gd":
	func _ready(): pass
class RailProbe extends "res://scripts/floor_qa.gd":
	func _ready(): pass

	func ready_docked():
		game.state.elapsed+=8; game.subway.tick(8); await wait(.8)

	func hold_at(key: String,pos: Vector3):
		pose(pos,game.world.targets[key].position)
		game.local_player.inventory.action_until=0
		check(game.local_player.aim_target()==key,"aim_"+key,game.local_player.aim_target())
		game.subway.hold(game.local_player,key,2.1)

class TestPointer extends "res://scripts/pointer_policy.gd":
	func _window_has_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false
	func gameplay() -> bool: return owns_focus()

var game
var c
var p
var floor_test=FloorProbe.new()
var rail=RailProbe.new()
var dir=""

func _initialize(): call_deferred("run")
func check(ok: bool,detail: String) -> bool:
	floor_test.check(ok,detail)
	return ok

# The engine's skeleton-only bake reads the bind mesh. Apply the same
# corrective as the renderer first, without changing the visible instance.
func bake_hand(held: MeshInstance3D) -> ArrayMesh:
	if held.get_blend_shape_count()==0 or held.get_blend_shape_value(0)==0.:
		return held.bake_mesh_from_current_skeleton_pose()
	var probe=MeshInstance3D.new()
	probe.hide()
	probe.mesh=held.bake_mesh_from_current_blend_shape_mix()
	probe.skin=held.skin
	probe.skeleton=held.skeleton
	held.get_parent().add_child(probe)
	var pose=probe.bake_mesh_from_current_skeleton_pose()
	probe.free()
	return pose

func run():
	root.unfocusable=true
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var source=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	if dir.is_empty() or source.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-maintenance.cfg"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign; game.reconnect_token="qa-five-day-continuous-v6".sha256_text(); game.display_name="流程验收"
	if not c.model.load_game(source) or c.model.data.stage!="facility": push_error("Supply a QA facility save"); quit(2); return
	c.model.save_path="user://qa-maintenance.json"
	if not c.model.save_game(): quit(2); return
	for probe in [rail,floor_test]:
		probe.game=game; probe.output_dir=dir; root.add_child(probe)
	await game.campaign_loading.begin(true)
	await process_frame
	await drill()
	var result={"checks":floor_test.checks+rail.checks,"failed":floor_test.failed+rail.failed}
	FileAccess.open(dir.path_join("handoff.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"  "))
	print("MAINTENANCE ",result.checks.size()," checks; ",result.failed," failures")
	game.request_quit()

func reach(key: String) -> bool:
	p.hold_progress=0
	game.state.elapsed=maxf(game.state.elapsed+.3,p.inventory.action_until+.2)
	return check(floor_test.find_approach(key),"physical ray: "+key)

func key_event(code: int,down: bool):
	var event=preload("res://dev/pointer_phone_input.gd").field_event(code,down)
	Input.parse_input_event(event)
	await process_frame; await process_frame

func tap(code: int):
	await key_event(code,true)
	await key_event(code,false)

func enter_carriage():
	var h=game.hud
	var movie=h.carriage.film
	if not game.state.campaign_closeout.get("premiere",false):
		check(not is_instance_valid(movie),"no forced screening for a legacy receipt")
		return
	if not check(is_instance_valid(movie) and movie.playing(),"screen the completed receipt before its keepsakes"): return
	await key_event(KEY_ESCAPE,true)
	var end=Time.get_ticks_msec()+5000
	while is_instance_valid(movie) and Time.get_ticks_msec()<end: await process_frame
	await key_event(KEY_ESCAPE,false)
	check(not is_instance_valid(movie) and h.carriage.nav[0].is_visible_in_tree(),"hold to skip returns control to the carriage")

func click(control: Control,where: Vector2=Vector2.INF,button=MOUSE_BUTTON_LEFT):
	var at=control.get_global_transform_with_canvas()*(control.size*.5 if where==Vector2.INF else where)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=at; event.global_position=at; event.button_index=button; event.pressed=down
		root.push_input(event,true)
		await process_frame
	await process_frame

func saved_feet(record: Dictionary) -> Vector3:
	var xyz=record.get("position",[])
	if xyz.size()!=3: return Vector3.INF
	return Vector3(xyz[0],xyz[1],xyz[2])

func verify_power_checkpoint() -> bool:
	var address=preload("res://scripts/campaign/section_relocation.gd")
	var token=c.member_tokens[p.peer_id]
	var pose=p.position
	var saved=c.State.new()
	if not check(address.G.number(pose)==3 and c.facility_story.checkpoint() and saved.load_game(c.model.save_path),"write live B3 power checkpoint"): return false
	var record=saved.data.facility_players[token]
	var snapshot=bytes_to_var(Marshalls.base64_to_raw(saved.data.facility_snapshot))
	if not check(record.section_revision==address.V and snapshot.section_revision==address.V and saved_feet(record).distance_to(pose)<.01,"member and world share the new section datum"): return false
	if not check(snapshot.power_done and snapshot.fuses_installed and snapshot.team_fuses==0 and snapshot.containers.supply_6.items.fuse==0 and snapshot.containers.supply_9.items.fuse==0,"both spent tubes and calibration survive the same save"): return false
	# An absent guest may have a pre-survey row in an already upgraded
	# world. Their old single-floor power room must relocate exactly once.
	var legacy=record.duplicate(true)
	legacy.erase("section_revision")
	legacy.position=[14.,0.,-8.]
	c.model.data.facility_players[token]=legacy
	var moved=c.facility_story.restore_member(p.peer_id,token) and p.position.is_equal_approx(address.PINS.power)
	c.model.data.facility_players[token]=record
	var back=c.facility_story.restore_member(p.peer_id,token)
	if not check(moved,"legacy power-room member returns on B3, not directly above it"): return false
	return check(back and p.position.distance_to(pose)<.01 and p.last_safe==p.position and p.target_pos==p.position,"restore surveyed B3 position without relocating twice")

func receivers() -> bool:
	if not check(game.monitoring.DECKS==[1,1,3,1,1,2,2,3],"fixed and portable feeds cover the three registered floors"): return false
	if not reach("security"): return false
	var before=p.battery
	var count=p.inventory.counts.terminal
	p.inventory.counts.terminal=0
	p.battery=0
	await tap(KEY_E)
	var fixed=c.phone_facility.station
	if not check(is_instance_valid(fixed) and p.monitor and game.ui_block and game.monitoring.fixed(p),"E opens hardwired desk without terminal battery"): return false
	await tap(KEY_2); await tap(KEY_V); await floor_test.wait(.25)
	check(p.channel==1 and p.battery==0 and game.state.monitor_probes.has(1),"desk routes keys and uses external power")
	await floor_test.shot("02a-desk")
	for i in [0,2,3,4,5,6,7]:
		await tap(KEY_1+i)
		await floor_test.wait(.15)
		if not check(p.channel==i and fixed.feed.channel==i,"live receiver CH-%02d"%(i+1)): return false
		await floor_test.shot("02a-feed-%d"%(i+1))
	await click(fixed.bank[4])
	if not check(p.channel==4,"pointer selects the on-screen office key"): return false
	await click(fixed.feed,Vector2.INF,MOUSE_BUTTON_WHEEL_UP)
	if not check(p.channel==3,"wheel changes the displayed feed"): return false
	await tap(KEY_E)
	if not check(not p.monitor and not game.ui_block,"disconnect releases controls"): return false
	await tap(KEY_E)
	if not check(p.monitor and is_instance_valid(c.phone_facility.station),"reconnect to desk without portable equipment"): return false
	var desk=p.position
	p.position=game.world.layout.SPAWN
	c.phone_facility.tick(0.)
	p.position=desk
	p.inventory.counts.terminal=count
	p.battery=before
	if not check(not is_instance_valid(c.phone_facility.station) and not p.monitor and not p.stationary_monitor and not game.pointer.blocked(),"leaving desk releases station and pointer"): return false
	c.handbook.open("terminal")
	await floor_test.wait(.3)
	var portable=c.phone_facility.receiver
	if not check(is_instance_valid(portable) and p.monitor and not game.monitoring.fixed(p) and c.handbook.page=="monitor","portable receiver bypasses home router screen"): return false
	await tap(KEY_4); await tap(KEY_F); await tap(KEY_V)
	await floor_test.wait(.25)
	check(p.channel==3 and portable.radar.visible and game.state.radar_scans.has(3) and p.battery==before-10,"portable radar takes 10% only once")
	await floor_test.shot("02a-scan")
	await click(portable.actions[KEY_ESCAPE])
	if not check(not p.monitor and not c.panel.visible and not game.ui_block,"click receiver exit and resume play"): return false
	var charge=p.battery
	var phone=c.phone_power.state(p.peer_id)
	var phone_level=phone.level
	for loss in ["terminal","battery","phone_battery","downed"]:
		c.handbook.open("terminal")
		if not check(p.monitor and c.panel.visible and is_instance_valid(c.phone_facility.receiver),"reconnect portable before "+loss): return false
		match loss:
			"terminal": p.inventory.counts.terminal=0
			"battery": p.battery=0.
			"phone_battery": phone.level=0.
			"downed": p.downed=true
		c.phone_facility.tick(0.)
		p.inventory.counts.terminal=count; p.battery=charge; phone.level=phone_level; p.downed=false
		if not check(not p.monitor and not c.panel.visible and not game.pointer.blocked(),"portable view and pointer released after "+loss): return false
	return true

func service_calls() -> bool:
	# Only pre-seal shifts use note jobs. The new sixth console opens at
	# reception, so its suppression of legacy prompts is part of the test.
	if not game.state.has("double_entry"): return await legacy_orders()
	if not reach("order_note_0"): return false
	await tap(KEY_E)
	if not check(not game.state.orders[0].seen and not game.orders.labels.order_note_0.visible,"sealed shift ignores old work notes"): return false
	var live=game.state
	game.state=live.duplicate(true)
	game.state.erase("double_entry")
	var passed=await legacy_orders()
	game.state=live
	await process_frame
	return passed

func legacy_orders() -> bool:
	# Inject isolated order variants after the normal circuit. Both use
	# real code generation, authority checks, controller keys and cooldowns.
	for i in 2:
		var job=game.state.orders[i]; var saved=job.duplicate(true); var prior=game.state.orders_done
		job.active=true; job.done=false; job.seen=false; job.next=0
		if not reach("order_note_"+str(i)): return false
		await tap(KEY_E)
		if not check(job.seen and reach("order_console_"+str(i)),"collect and reach "+str(i)): return false
		if i==0:
			for digit in job.code:
				game.state.elapsed+=1.1
				await tap(KEY_1+int(digit)-1)
		else:
			await floor_test.wait(.2); await floor_test.shot("02e-balance")
			for index in 3:
				for tick in int(job.code[index]):
					game.state.elapsed+=1.1
					await tap(KEY_1+index)
			if not check(not job.done and job.values==job.code,"three physical dials ready for confirmation"): return false
			game.state.elapsed+=1.1; await tap(KEY_E)
		if not check(job.done and game.state.orders_done==prior+1,"work order "+str(i)+" via keys"): return false
		game.state.orders[i]=saved; game.state.orders_done=prior
	return true

func originals() -> bool:
	var originals_held=["tape_0","tape_1"]
	for key in originals_held:
		if not reach(key): return false
		floor_test.held(key,2.9)
	if not check(p.inventory.tape_ids==originals_held and game.state.tapes==originals_held,"original tapes collected by owner"): return false
	game.state.elapsed+=1
	game.request_action("inventory_equip","tapes")
	var token=c.member_tokens[p.peer_id]
	c.facility_story.checkpoint()
	var saved=c.State.new()
	if not check(saved.load_game(c.model.save_path) and saved.data.facility_players.has(token),"saved the owner's bag"): return false
	var record=saved.data.facility_players[token]
	var legacy=record.duplicate(true)
	legacy.erase("tape_ids"); legacy.erase("equipped")
	c.model.data.facility_players[token]=legacy
	c.facility_story.restore_member(p.peer_id,token)
	if not check(p.inventory.tape_ids.is_empty() and game.state.tapes==originals_held,"legacy saves never claim team recordings"): return false
	c.model.data.facility_players[token]=record
	p.inventory.equipped="none"; p.inventory.bag_open=true
	p.set_meta("physical_container","take:supply_6:fuse:1")
	c.facility_story.restore_member(p.peer_id,token)
	if not check(p.inventory.equipped=="tapes" and p.inventory.tape_ids==originals_held and not p.inventory.busy(p) and not p.inventory.bag_open and not p.has_meta("physical_container"),"restore tapes and hand, retire stale interaction"): return false
	for number in [1,2,1]:
		c.phone_facility.use_item("tapes")
		# A belt replay no longer writes a HUD toast. Verify the actual
		# local stream and side rather than the retired text notification.
		var deck=game.hud.recorder
		var side=number-1
		var audible=deck.selected==side and deck.voice.playing and not deck.voice.stream_paused
		if not check(audible and deck.voice.stream.resource_path==deck.Tapes.SOURCES[side] and not deck.transmission and not deck.open,"play back tape %02d"%number): return false
	return true

func drill():
	p=game.local_player
	if not check(game.phase=="playing" and c.enabled and not c.active and game.guidance.campaign_facility() and is_instance_valid(p),"resume real SAFE-07 transfer"): return
	game.set_physics_process(false); p.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	var guide=game.guidance
	c.handbook.open("tasks"); await floor_test.wait(.45)
	await floor_test.shot("01-power")
	var map=c.panel_body.find_child("EvacuationPlan",true,false)
	if not check(is_instance_valid(map) and map.is_visible_in_tree() and map.pins.has("campaign_manifest") and not guide.route_points.is_empty(),"floor polygons and selected walking path are visible"): return
	if not check(map.floors.tabs.size()==4 and map.floors.chosen==1 and not map.pins.has("supply_9"),"public print starts on B1 and offers only the overview plus B1–B3"): return
	await click(map.floors.tabs[0]); await floor_test.wait(.24)
	if not check(map.compact and map.pins.has("supply_9") and map.pins.has("supply_6") and map.legs.map(func(leg): return leg.deck)==[1,2,3],"same route splits into three public sheets"): return
	for i in 2:
		if not check(map.legs[i].points[-1]==map.legs[i+1].points[0],"both stair symbols meet at half landing "+str(i+1)): return
	await floor_test.shot("01-section")
	await click(map.floors.tabs[3]); await floor_test.wait(.24)
	if not check(map.selected_floor==3 and map.pins.has("supply_9") and not map.pins.has("campaign_manifest"),"B3 isolates the two physical fuse racks"): return
	await click(map.floors.tabs[1]); await floor_test.wait(.24)
	if not check(map.selected_floor==1 and map.pins.has("campaign_manifest"),"return to B1 for the manifest"): return
	await click(map,map.pins.campaign_manifest); await floor_test.wait(.3)
	if not check(guide.selected=="campaign_manifest","select the archive pin"): return
	await tap(KEY_BRACKETRIGHT)
	check(guide.selected!="campaign_manifest","cycle without leaving the floor plan")
	var switcher=c.panel_body.find_child("FacilityRouteSwitch",true,false)
	if not check(is_instance_valid(switcher) and switcher.is_visible_in_tree(),"phone offers a local route switch"): return
	await click(switcher); await floor_test.wait(.28)
	if not check(guide.prefer_maintenance and not game.state.power_done and guide.selected.begins_with("supply_"),"shared fuse work before either route"): return
	await floor_test.shot("02-maintenance")
	var clock=preload("res://scripts/campaign/phone_clock.gd")
	check(clock.text({"stage":"morning","clock":0})=="08:20" and clock.text(c.public,true,120)=="08:32" and clock.text({},true,120)=="07:32","phone follows 08:20 incident; standalone clock unchanged")
	check(not c.objective_hud.visible,"no previous chapter background covers facility cues")
	c.close_panel()
	check(guide.entries.any(func(row):return row.key=="campaign_neighbor")== (not game.state.get("campaign_neighbors",[]).is_empty()),"no phantom neighbor request")
	for door in game.world.doors:
		game.world.doors[door].opened=true; game.state.doors[door]=true
	await floor_test.wait(.7); game._build_navigation()
	if not await receivers(): return
	for slot in 2:
		guide.refresh()
		var box=guide.selected
		if not check(box.begins_with("supply_") and game.storage.sealed_fuse(box),"guided to sealed fuse "+str(slot+1)): return
		if not reach(box): return
		floor_test.held(box,1.0)
		check(p.inventory.amount("fuse",p)==slot and not game.state.searched.has(box),"half search transfers nothing")
		if slot==0:
			await floor_test.wait(.1); await floor_test.shot("02b-pull")
		floor_test.held(box,1.25)
		if not check(p.storage_key.is_empty() and p.inventory.amount("fuse",p)==slot+1 and game.state.containers[box].items.fuse==0 and game.state.team_fuses==slot+1,"held search takes one physical piece"): return
		floor_test.held(box,2.1)
		check(not game.hud.backpack.visible and p.storage_key.is_empty() and p.hold_progress==0,"continued hold does not reopen")
		game.request_action("container_collect",box)
		check(p.storage_key==box,"tap reopens the empty tube for ordinary transfers")
		if slot==0:
			await floor_test.wait(.24)
			if not check(game.hud.backpack.visible,"tray is usable after removing the fuse"): return
			await tap(KEY_LEFT)
			if not check(game.hud.backpack.storage_view.selected==5,"select fuse with arrow"): return
			await floor_test.shot("02b-trays")
			await click(game.hud.canvas,game.hud.backpack.storage_view.commands(false)[0].rect.get_center())
			if not check(not game.hud.backpack.visible and game.storage.intent(p,box).get("equip",false),"click selects deposit, hand still empty"): return
			await floor_test.wait(.15); await floor_test.shot("02b-ready")
			await tap(KEY_E)
			if not check(p.inventory.equipped=="fuse" and p.inventory.amount("fuse",p)==1,"E draws selected piece before deposit"): return
			game.state.elapsed+=1
			await tap(KEY_E)
			if not check(game.state.containers[box].items.fuse==1 and game.state.team_fuses==0 and p.inventory.amount("fuse",p)==0,"aimed deposit clears the hand"): return
			game.state.elapsed+=1
			await tap(KEY_E)
			if not check(game.hud.backpack.storage_view.selected==5 and game.hud.backpack.storage_view.commands(false).size()==1,"restocked rack focuses the single fuse, withdrawal only"): return
			await floor_test.shot("02b-single")
			await tap(KEY_ENTER)
			if not check(not game.hud.backpack.visible and game.storage.intent(p,box).get("item","")=="fuse","reopen and select withdrawal"): return
			await tap(KEY_E)
			if not check(game.state.containers[box].items.fuse==0 and game.state.team_fuses==1 and p.inventory.amount("fuse",p)==1,"return to original physical stock"): return
		else:
			game.request_action("container_close"); game.hud.backpack.close(false)
	guide.refresh()
	if not check(guide.selected=="power" and reach("power"),"one trip with both fuses"): return
	await floor_test.wait(.25); await floor_test.shot("02c-equip")
	await tap(KEY_E)
	if not check(p.inventory.equipped=="fuse" and not game.state.fuses_installed,"take fuse into hand before fitting"): return
	for slot in 2:
		game.state.elapsed+=1
		await tap(KEY_E)
		if not check(game.state.get("fuses_inserted",0)==slot+1 and p.inventory.amount("fuse",p)==1-slot and game.state.team_fuses==1-slot,"press to fit one physical fuse"): return
	check(p.inventory.equipped!="fuse","empty hand after fitting pair")
	for number in game.state.sequence:
		game.state.elapsed+=1.3
		await tap(KEY_1+int(number)-1)
		if game.state.repair_step==1:
			await floor_test.wait(.25); await floor_test.shot("02d-circuit")
	if not check(game.state.power_done,"sequence restores power"): return
	if not verify_power_checkpoint(): return
	if not await service_calls(): return
	if not originals(): return
	for key in ["campaign_manifest","facility_inlet","facility_outlet","relay_pump","campaign_service"]:
		guide.refresh()
		if not check(guide.selected==key,"next "+key+" observed "+guide.selected): return
		if not reach(key): return
		if key=="campaign_service":
			game.roster[975]=game.roster[1].duplicate()
			game.connection_tokens[975]="restoring-to-service-room"
			game._spawn_player(975)
			var guest=game.players[975]
			guest.position=p.position
			guest.last_safe=p.position; guest.target_pos=p.position
		floor_test.held(key,5.1)
		if key=="campaign_service" and p.station_latched and game.state.get("section_file",{}).has("last_call"):
			if not check(not game.subway.active() and p.hold_progress==0,"first knock interrupts departure"): return
			game._accept_input(p.peer_id,{"pos":p.position,"yaw":p.yaw,"pitch":p.pitch,"hold":false,"target":key})
			floor_test.held(key,5.1)
		if key=="campaign_service":
			if not check(not game.subway.active() and game.state.campaign_route=="elevator" and game.network_session.waiting_for_play(975),"a restored pose in the phone room is not consent to leave during loading"): return
			game._peer_disconnected(975)
			game._accept_input(p.peer_id,{"pos":p.position,"yaw":p.yaw,"pitch":p.pitch,"hold":false,"target":key})
			floor_test.held(key,5.1)
		if key=="campaign_manifest":
			check(p.hold_progress==0 and preload("res://scripts/interaction_feedback.gd").facility(game,key).is_empty(),"completed manifest cannot restart a held task")
			await floor_test.wait(.25); await floor_test.shot("03-manifest")
	if not check(game.subway.active() and game.state.campaign_route=="maintenance","whole team reaches platform by maintenance exit"): return
	for attempt in 3:
		await rail.ready_docked()
		for item in [["metro_lights",45.],["metro_destination",52.],["metro_window",49.]]:
			rail.pose(Vector3(-.55,0,item[1]),game.world.targets[item[0]].position)
			p.task_target=item[0]
			game.subway.pulse.observe(game.subway,.6)
			if not check(game.state.metro.inspected.has(item[0]),"aim through the sight "+item[0]): return
		if not game.subway.unsafe_train(): break
		await rail.hold_at("metro_skip",Vector3(-4.45,0,52.8))
	if not check(not game.subway.unsafe_train(),"accepted an inspected service"): return
	await rail.hold_at("metro_register",Vector3(-5.9,0,60.5))
	var m=game.state.metro
	for a in m.actors:
		await rail.hold_at("person_n"+str(a.id),a.pos+Vector3.RIGHT*1.5)
		if not check(not a.sample.is_empty(),"pulse collected"): return
		if a.sample!=m.reference: await tap(MOUSE_BUTTON_LEFT)
	if not check(m.escort>=0,"chosen by pulse"): return
	rail.pose(Vector3(3,0,53.1),game.subway.refs.targets.metro_depart.position)
	for i in 180:
		game.state.elapsed+=.1; game.subway.tick(.1)
	await rail.hold_at("metro_depart",Vector3(3,0,53.1))
	if not check(game.state.metro.stage=="departing","confirmed passengers depart"): return
	for i in 46:
		game.state.elapsed+=.1; game.subway.tick(.1)
	await floor_test.wait(.5); await floor_test.shot("04-end")
	var saved=c.State.new()
	check(game.phase=="result" and game.state.result=="success" and saved.load_game(c.model.save_path) and saved.data.stage=="complete" and saved.data.route=="maintenance" and saved.data.get("facility_closeout",{}).get("train_checks",0)==3,"completed campaign receipt persists to disk")
	if not check(game.hud.carriage!=null,"completed train opens the carriage without a reload"): return
	await enter_carriage()
	var stage=game.hud.carriage.set_piece
	if not game.state.campaign_closeout.has("keepsake"): return
	if stage.kind=="bowl":
		if not check(is_instance_valid(stage.wet_ink) and is_zero_approx(stage.wet_ink.get_shader_parameter("bleed")),"the canteen bowl has a dry mark before inspection"): return
	await tap(KEY_E)
	await floor_test.wait(.95)
	check(stage.examining and stage.lean==1. and stage.kind==game.state.campaign_closeout.get("keepsake",""),"inspect the part taken from SAFE-07 after departure")
	await floor_test.shot("05-keepsake")
	if stage.kind=="bowl":
		check(is_equal_approx(stage.wet_ink.get_shader_parameter("bleed"),1.),"the second wet circle develops on the upturned base")
		await tap(KEY_E); await floor_test.wait(.95)
		check(not stage.examining and is_zero_approx(stage.wet_ink.get_shader_parameter("bleed")),"putting the bowl down releases the clue")

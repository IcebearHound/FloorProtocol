extends Node
const SurveyProbe=preload("res://scripts/section_probe.gd")

var game
var checks=[]
var failed=0
var output_dir="res://qa/v073-upgrade"
var acks={}
var done=false

func check(ok: bool,label: String,detail: Variant=""):
	checks.append({"name":label,"passed":ok,"detail":str(detail)})
	if not ok: failed+=1
	print("UPGRADE_","PASS " if ok else "FAIL ",label," ",detail)

func wait(t: float=.06): await get_tree().create_timer(t).timeout

func shot(name: String):
	if DisplayServer.get_name()=="headless": return
	await get_tree().process_frame; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_dir.path_join(name+".png"))

func finish(name: String="upgrade-report"):
	FileAccess.open(output_dir.path_join(name+".json"),FileAccess.WRITE).store_string(JSON.stringify({"release":"0.7.3","renderer":RenderingServer.get_current_rendering_method(),"checks":checks,"failed":failed},"  "))
	print("UPGRADE_COMPLETE ",checks.size()," checks; ",failed," failures")
	get_tree().quit(0 if failed==0 else 1)

func pose(p,pos: Vector3):
	p.position=pos; p.last_safe=pos; p.target_pos=pos; p.velocity=Vector3.ZERO
	p.yaw=0; p.pitch=0; p.rotation=Vector3.ZERO
	if p.local: p.camera.position=Vector3(0,1.64,0); p.camera.rotation=Vector3.ZERO

func by_case(p,second:=false):
	SurveyProbe.face(p,Vector3(-9.5,0.,7.75 if second else 8.5),game.world.targets.supply_0.position)

func arm(p,choice: String):
	game.state.elapsed=maxf(game.state.elapsed,p.inventory.action_until+.02)
	if choice.begins_with("put:"):
		game.request_action("inventory_equip",choice.get_slice(":",2))
		game.state.elapsed=maxf(game.state.elapsed,p.inventory.action_until+.02)
	game.storage.open(p,"supply_0")
	game.request_action("container_transfer",choice)

func exchange(p,choice: String):
	arm(p,choice)
	if p.has_meta("physical_container"): game.request_action("container_collect","supply_0")

func survey_walls():
	var layout=game.world.layout
	check(layout.floors.size()==4 and game.world.has_node("Floor07/Areas/B1/Bodies"),"game_loads_editable_scene")
	# Compare actual collision boxes per sheet. Stacked walls have the
	# same projection, but neither a shared plane nor shared height.
	var shared=0; var overlaps=0
	for i in layout.zones.size():
		var zone=layout.zones[i]
		var a: Rect2=zone.bounds
		for j in range(i+1,layout.zones.size()):
			if layout.zones[j].level!=zone.level: continue
			var b: Rect2=layout.zones[j].bounds
			var span=a.end.min(b.end)-a.position.max(b.position)
			if (absf(span.x)<.005 and span.y>.01) or (absf(span.y)<.005 and span.x>.01): shared+=1
	check(shared>100,"overlapping_wall_geometry_removed",shared)
	for sheet in layout.floors:
		var walls=[]
		for body in sheet.get_node("Bodies").get_children():
			if body.get_meta("fabric","")!="wall": continue
			for shape in body.get_children():
				if not shape is CollisionShape3D or not shape.shape is BoxShape3D: continue
				var side: Vector3=shape.shape.size*.5
				var basis: Basis=shape.global_basis
				var half=basis.x.abs()*side.x+basis.y.abs()*side.y+basis.z.abs()*side.z
				var axis=0 if half.x>half.z else 2
				for other in walls:
					if other.axis!=axis: continue
					var dist=(shape.global_position-other.center).abs()
					var sum=half+other.half
					if dist[2-axis]>.005 or sum.y-dist.y<.03: continue
					if sum[axis]-dist[axis]>.01: overlaps+=1
				walls.append({"center":shape.global_position,"half":half,"axis":axis})
		check(walls.size()>=40,"native_wall_segments_"+str(sheet.name),walls.size())
	check(overlaps==0,"no_remaining_collinear_wall_overlap",overlaps)

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.4)
	if game.boot_args.has("--upgrade-net-host") or game.boot_args.has("--upgrade-net-client"): await network(); return
	game.start_solo(); game.set_physics_process(false); game.director.automatic=false; game.monsters.automatic=false
	var p=game.local_player; var s=game.state; p.set_physics_process(false)
	s.elapsed=20; s.rules=[]; p.safe_until=0; p.inventory.action_until=0
	await wait(.5)
	survey_walls()
	check(game.world.order_labels.size()==12,"all_work_order_panels_in_editable_scene")
	var material=game.world.architecture.surfaces.plaster
	check(material.uv1_world_triplanar and material.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,"world_aligned_anisotropic_wall_material")
	for key in game.world.architecture.surfaces:
		check(game.world.architecture.surfaces[key].albedo_texture.get_image().has_mipmaps(),"architecture_texture_has_real_mip_chain_"+key)
	var holder=game.world.dressing.collected_nodes.supply_0
	var area=game.world.targets.supply_0.area
	check(holder==game.world.layout.frames.supply_0 and holder.get_parent().name=="Mounts" and holder.to_local(area.global_position).distance_to(Vector3(0,.225,0))<.001 and area.global_basis.is_equal_approx(holder.global_basis),"editable_supply_moves_model_and_interaction_together")
	game.hud.notice_until=0
	for x in [-.7,0,.7]:
		pose(p,Vector3(x,0,14)); p.yaw=.45; p.rotation.y=.45
		await wait(.06); await shot("wall-strafe-"+str(x))
	for key in p.inventory.ORDER:
		var texture=load("res://scripts/item_icons.gd").texture(key)
		var img=texture.get_image(); var solid=0
		for x in range(0,img.get_width(),8):
			for y in range(0,img.get_height(),8):
				if img.get_pixel(x,y).a>.5: solid+=1
		check(solid>8,"library_icon_contains_visible_model_"+key,solid)
	# Explicit pointer ownership: focus return and GUI closing never grab it.
	game.pointer.engaged=true; game.pointer.focused=true; game.pointer.refresh()
	game.pointer.lose_focus()
	check(not game.pointer.engaged and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"focus_loss_releases_cursor")
	Input.action_press("forward"); p._physics_process(.1); Input.action_release("forward")
	check(Vector2(p.velocity.x,p.velocity.z).length()<.01,"unfocused_player_cannot_move")
	game.pointer.gain_focus(); await wait()
	check(not game.pointer.engaged and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"focus_return_does_not_recapture")
	var mouse=InputEventMouseButton.new(); mouse.button_index=MOUSE_BUTTON_LEFT; mouse.pressed=true
	var light=p.flashlight; game._input(mouse)
	check(game.pointer.engaged and p.flashlight==light,"first_click_captures_without_using_item")
	game.hud.backpack.open(); game.pointer.refresh()
	check(not game.pointer.engaged and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"backpack_releases_cursor")
	game.hud.backpack.close(); game.pointer.refresh()
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"closing_backpack_requires_explicit_resume")
	p.monitor=true; game.pointer.refresh(); check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"monitor_keeps_cursor_free"); p.monitor=false
	var key_event=InputEventKey.new(); key_event.physical_keycode=KEY_F1; key_event.pressed=true
	game.pointer.engaged=true; game.pointer.input(key_event)
	check(not game.pointer.engaged,"F1_always_releases_cursor")
	# Search opens an empty/full-capable session; all transfers run on the host.
	by_case(p)
	check(game._near(p,"supply_0") and p.aim_target()=="supply_0","reach_dispatch_case_on_B1")
	s.containers.supply_0.items={"battery":1,"aid":2,"fuse":1}
	p.supplies.battery=0; p.supplies.aid=0; s.team_fuses=0
	game.storage.open(p,"supply_0")
	check(p.storage_key=="","unsearched_container_cannot_open")
	var plates=game.world.dressing.stock_plates
	var count=0
	for point in plates:
		if not plates[point].has("carrier"): continue
		count+=1
		var rig=plates[point].carrier
		check(rig.target_lid.get_parent()==game.world.targets[point].area and rig.label.get_parent()==rig.lid and rig.get_parent()==game.world.layout.frames[point] and rig.target_lid.global_position.distance_to(rig.lid.to_global(Vector3(0,.043,.219)))<.001,"hinged_case_"+point)
	check(count==8 and not plates.supply_6.has("carrier") and not plates.supply_9.has("carrier"),"fuse_stands_are_not_portable_cases")
	var crate=plates.supply_0.carrier
	p.hold_key="supply_0"; p.hold_progress=.76
	await wait(.24)
	check(crate.clasps.levers[0].basis.z.y>.25 and crate.clasps.levers[1].basis.is_equal_approx(Basis.IDENTITY) and crate.lid.basis.is_equal_approx(Basis.IDENTITY) and crate.wells.is_empty(),"first_catch_moves_before_search_commits")
	p.hold_key=""; p.hold_progress=0.
	await wait(.24)
	check(crate.amount==0. and crate.clasps.levers[0].basis.is_equal_approx(Basis.IDENTITY) and not s.searched.has("supply_0"),"interrupted_search_keeps_seal")
	game.expedition.on_hold(p,"supply_0",2.1); await wait(.61)
	check(crate.target_lid.global_position.distance_to(crate.lid.to_global(Vector3(0,.043,.219)))<.001 and crate.amount==1. and crate.lid.basis.z.y>.9 and crate.wells.size()==3 and crate.wells.battery.cells[0].visible and not crate.wells.battery.cells[1].visible,"shared_stock_appears_inside_open_case")
	check(p.storage_key=="supply_0" and game.hud.backpack.container=="supply_0" and game.hud.backpack.visible,"search_opens_storage_GUI")
	check(p.supplies.battery==0 and s.containers.supply_0.items.battery==1,"search_does_not_auto_take_loot")
	await shot("storage")
	var initial_revision=s.containers.supply_0.revision
	arm(p,"take:supply_0:battery:1")
	game.request_action("container_transfer","take:supply_0:battery:1")
	check(p.has_meta("physical_container") and not p.inventory.bag_open and p.supplies.battery==0,"tray_selection_requires_physical_reach")
	game.request_action("container_collect","supply_0")
	game.request_action("container_collect","supply_0")
	check(s.containers.supply_0.revision==initial_revision+1,"one_physical_transaction")
	check(p.supplies.battery==1 and s.containers.supply_0.items.battery==0,"repeated_take_cannot_duplicate")
	await wait()
	check(not crate.wells.battery.visible and crate.wells.aid.visible,"empty_well_tracks_shared_withdrawal")
	exchange(p,"put:supply_0:battery:1")
	check(p.supplies.battery==0 and s.containers.supply_0.items.battery==1,"deposit_returns_item_to_world")
	await wait()
	check(crate.wells.battery.visible and crate.amount==1.,"deposit_refills_original_well")
	exchange(p,"take:supply_0:aid:24")
	check(p.supplies.aid==2 and s.containers.supply_0.items.aid==0,"take_stack_transfers_available_amount")
	p.supplies.battery=3; exchange(p,"take:supply_0:battery:24")
	check(s.containers.supply_0.items.battery==1 and p.supplies.battery==3,"personal_capacity_respected")
	exchange(p,"take:supply_0:fuse:1")
	check(s.team_fuses==1 and p.inventory.amount("fuse",p)==1,"fuse_transfer_uses_shared_store")
	exchange(p,"put:supply_0:fuse:1")
	check(s.team_fuses==0 and p.inventory.amount("fuse",p)==0 and s.containers.supply_0.items.fuse==1,"shared_fuse_can_be_deposited")
	s.elapsed=maxf(s.elapsed,p.inventory.action_until+.02)
	game.storage.open(p,"supply_0")
	var revision=s.containers.supply_0.revision
	for value in ["take:supply_0:aid:-1","take:supply_0:aid:99","take:supply_0:unknown:1","hack:supply_0:aid:1","take:supply_1:aid:1","take:supply_0:aid:1:extra"]: game.storage.action(p,"container_transfer",value)
	check(p.storage_key=="supply_0" and not p.has_meta("physical_container") and revision==s.containers.supply_0.revision,"malformed_and_cross_session_transfers_rejected")
	s.containers.supply_0.items={"aid":24}; exchange(p,"put:supply_0:battery:1")
	check(p.storage_key=="supply_0" and s.containers.supply_0.items.aid==24 and p.supplies.battery==3,"container_capacity_respected")
	await wait(); check(game.hud.backpack.visible,"full_case_stays_open_until_walking_away")
	pose(p,Vector3(0,0,16)); game.storage.tick(); await wait()
	check(p.storage_key=="" and not game.hud.backpack.visible,"walking_away_closes_storage_session")
	game.storage.action(p,"container_transfer","take:supply_0:aid:1")
	check(s.containers.supply_0.items.aid==24,"distant_transfer_rejected")
	# Borrower is an additional entity; every original creature remains in deck.
	check(s.monsters.size()==4 and game.monsters.deck.size()==26,"borrower_added_without_removing_original_monsters")
	var borrower=s.monsters[3]; game.monsters.borrow_face(borrower,p)
	check(game.cast.allowed(borrower.key) and borrower.copied_peer==0,"solo_borrower_uses_selectable_human_skin")
	var other=load("res://scripts/player.gd").new(); other.game=game; other.peer_id=999
	other.skin=game.cast.pool("staff")[40].key; game.add_child(other); other.build(); other.set_physics_process(false)
	game.players[999]=other; pose(other,Vector3(1,0,16))
	borrower.disguise_target=-1; game.monsters.borrow_face(borrower,p)
	check(borrower.key==other.skin and borrower.copied_peer==999,"borrower_copies_teammate_not_victim")
	var identity=borrower.key; game.monsters.borrow_face(borrower,p)
	check(borrower.key==identity,"borrowed_face_stays_stable_during_pursuit")
	await wait(); var actor=game.monsters.views["3"]
	check(actor.appearance==other.avatar.appearance and is_instance_valid(actor.weapon),"borrower_visual_identity_and_weapon")
	check(actor.model.scale.is_equal_approx(other.avatar.model.scale),"borrower_has_employee_height")
	game.players.erase(999); other.queue_free(); await wait()
	# Gaze stops it, direct line of sight is necessary for every pursuit step.
	pose(p,Vector3(0,0,16)); p.focus_blocked=false; game.ui_block=false
	s.mimic_active=true; s.mimic=Vector3(0,0,13.5); s.mimic_started=10; s.mimic_reveal_until=100
	s.mimic_target=p.peer_id; p.safe_until=0; s.mimic_attack_after=0
	var before=s.mimic; game.director.tick_mimic(.1)
	check(s.mimic_watched and before==s.mimic,"looking_at_gaze_guest_freezes_it")
	p.yaw=PI; game.director.path_clock=1; game.director.tick_mimic(.1)
	check(before.distance_to(s.mimic)>.3,"gaze_guest_chases_faster_when_unobserved",before.distance_to(s.mimic))
	game.world.doors.door_entry.opened=false; await wait(.65)
	pose(p,Vector3(4,0,11.8)); s.mimic=Vector3(4,0,10.2); s.noise_active=true; s.noise_pos=p.position
	check(not game.clear_line(p.position+Vector3.UP,s.mimic+Vector3.UP),"closed_outbound_lock_blocks_sight")
	before=s.mimic; game.director.tick_mimic(.2)
	check(before==s.mimic and s.mimic_target==0 and game.director.path.is_empty(),"wall_blocks_pursuit_and_clears_remembered_path")
	game.world.doors.door_entry.opened=true; s.noise_active=false; s.mimic_active=false; await wait(.7)
	check(game.clear_line(p.position+Vector3.UP,before+Vector3.UP),"open_outbound_lock_restores_sight")
	# Regression at the former 1.45-1.55 m dead band, all 26 actual assets.
	var original=s.monsters.duplicate(true)
	for entry in game.cast.pool("threat"):
		pose(p,Vector3(0,0,16)); p.death_until=0; p.captured=false; p.safe_until=0; p.crouching=true; p.flashlight=false
		var m=original[0].duplicate(true); m.key=entry.key; m.kind=game.monsters.kind_for(entry.key)
		m.pos=p.position+Vector3(0,0,-1.5); m.target=0; m.mode="idle"; m.until=0; m.serial+=1000
		s.monsters=[m]; var begin=s.elapsed; game.monsters.automatic=true
		for i in range(55):
			s.elapsed+=.02; game.monsters.tick(.02)
			if p.death_until>s.elapsed: break
		game.monsters.automatic=false
		check(p.death_until>s.elapsed,"nearby_stationary_crouched_player_is_hit_"+entry.key,s.elapsed-begin)
		p.execution.prepare(p,entry.key)
		var weapon=p.execution.actor.weapon
		check(is_instance_valid(weapon) and weapon.hand>=0 and weapon.get_child_count()>=2,"real_weapon_bound_to_hand_"+entry.key)
		p.execution.update(.016); s.elapsed=p.death_started+.13; p.execution.update(.016)
		check(p.execution.blood.stains.size()>0 and weapon.burst_count>0,"weapon_hit_emits_blood_"+entry.key)
		var grip=(weapon.rig.global_transform*weapon.rig.get_bone_global_pose(weapon.hand)).origin
		check(grip.distance_to(weapon.global_position)<.005,"weapon_grip_follows_animated_hand_"+entry.key)
		p.death_until=0; p.execution.stop()
	s.monsters=original; p.captured=false; p.death_until=0
	game.start_solo(); game.set_physics_process(false); game.monsters.automatic=false; game.director.automatic=false
	p=game.local_player; p.set_physics_process(false); by_case(p)
	game.expedition.on_hold(p,"supply_0",2.1); await wait()
	check(game.hud.backpack.visible and game.hud.backpack.container=="supply_0","new_round_first_storage_session_opens")
	finish()

@rpc("any_peer","call_remote","reliable")
func acknowledge(stage: String):
	if game.authority: acks[stage]=true

@rpc("authority","call_remote","reliable")
func stop_client(): done=true

func network():
	if game.boot_args.has("--upgrade-net-client"):
		game.join_game("127.0.0.1"); var deadline=Time.get_ticks_msec()+45000; var stage=0
		while not done and Time.get_ticks_msec()<deadline:
			await wait(.04)
			if not is_instance_valid(game.local_player) or not game.state.get("storage_test",false): continue
			var p=game.local_player; p.set_physics_process(false); by_case(p)
			if stage==0:
				await wait(.3) # Let the authoritative position packet reach the host.
				game.request_action("container_open","supply_0"); stage=1
			elif stage==1 and p.storage_key=="supply_0":
				check(game.hud.backpack.container=="supply_0","remote_storage_GUI_opened")
				game.request_action("container_transfer","take:supply_0:aid:1")
				game.request_action("container_transfer","take:supply_0:aid:1"); stage=2
			elif stage==2 and p.has_meta("physical_container"):
				check(p.supplies.aid==0 and game.state.containers.supply_0.items.aid==1,"remote_selection_leaves_stock_on_shelf")
				game.request_action("container_collect","supply_0"); stage=3
			elif stage==3 and p.supplies.aid==1 and not p.inventory.busy(p):
				check(game.state.containers.supply_0.items.aid==0,"remote_take_no_duplicate")
				game.request_action("inventory_equip","aid"); stage=4
			elif stage==4 and p.inventory.equipped=="aid" and not p.inventory.busy(p):
				game.request_action("container_open","supply_0"); stage=5
			elif stage==5 and p.storage_key=="supply_0":
				game.request_action("container_transfer","put:supply_0:aid:1"); stage=6
			elif stage==6 and p.has_meta("physical_container"):
				game.request_action("container_collect","supply_0"); stage=7
			elif stage==7 and p.supplies.aid==0 and game.state.containers.supply_0.items.aid==1:
				check(game.state.containers.supply_0.revision==2,"remote_deposit_replicates")
				acknowledge.rpc_id(1,"deposited"); stage=8
			elif stage==8 and game.state.get("host_took",false):
				check(game.state.containers.supply_0.items.aid==0,"teammate_takes_deposited_supply")
				var m=game.state.monsters[3]
				check(m.kind=="borrower" and m.key==game.players[1].skin and m.copied_peer==1,"borrowed_teammate_identity_replicates")
				acknowledge.rpc_id(1,"complete"); stage=9
		if not done: check(false,"network_timeout")
		check(stage==9,"remote_storage_flow_completed",stage)
		finish("upgrade-client-report"); return
	game.host_game(); var deadline=Time.get_ticks_msec()+30000
	while game.roster.size()<2 and Time.get_ticks_msec()<deadline: await wait(.1)
	check(game.roster.size()==2,"storage_peers_connected")
	if game.roster.size()!=2: finish("upgrade-host-report"); return
	game.start_round(7373); game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]
	await wait(.6); var p
	for id in game.players:
		if id!=1: p=game.players[id]
	game.local_player.set_physics_process(false); by_case(game.local_player,true); by_case(p)
	p.remote_walk.reset(); p.position_revision+=1; game.local_player.supplies.aid=0
	game.state.searched.supply_0=1; game.state.containers.supply_0.items={"aid":1}; p.supplies.aid=0
	game.monsters.borrow_face(game.state.monsters[3],p); game.state.storage_test=true
	deadline=Time.get_ticks_msec()+15000
	while not acks.has("deposited") and Time.get_ticks_msec()<deadline: await wait(.05)
	check(acks.has("deposited") and p.supplies.aid==0,"host_validates_remote_transfers",{"key":p.storage_key,"pos":p.position,"held":p.supplies.aid,"container":game.state.containers.supply_0,"events":game.events.slice(-8)})
	game.storage.open(game.local_player,"supply_0")
	game.request_action("container_transfer","take:supply_0:aid:1")
	game.request_action("container_collect","supply_0")
	game.state.host_took=true
	check(game.local_player.supplies.aid==1 and game.state.containers.supply_0.items.aid==0,"host_takes_client_deposit_atomically")
	while not acks.has("complete") and Time.get_ticks_msec()<deadline: await wait(.05)
	check(acks.has("complete"),"remote_received_storage_and_borrower_state")
	stop_client.rpc_id(p.peer_id); await wait(.3); finish("upgrade-host-report")

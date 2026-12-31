extends Node

## Exercise the ordinary night shift, including the same E command and
## authoritative custody checks used by players. Reports stay in the QA profile.
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Ground=preload("res://scripts/ground_items.gd")
const Tapes=preload("res://scripts/shift_tapes.gd")

# An offscreen visual check must never acquire the user's desktop cursor.
class InventoryPointer extends "res://scripts/pointer_policy.gd":
	func _window_has_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false
	func gameplay() -> bool: return owns_focus()

# A cold client can apply several snapshots in one multiplayer poll. Observe
# the real inventory immediately after apply, before another snapshot can
# replace both the item and the server clock. Never extend an action window.
class ObservedInventory extends "res://scripts/inventory.gd":
	var holder
	var first={}

	func apply(data: Dictionary):
		super.apply(data)
		if not is_instance_valid(holder) or first.has(serial): return
		var g=holder.game
		first[serial]={"seq":g.last_snapshot_sequence,"at":g.state.elapsed,"busy":busy(holder),
			"action":action,"key":equipped,"start":action_started,"end_at":action_until}

	func live_snapshot(id: int,after: int,verb: String,key: String) -> bool:
		var seen=first.get(id,{})
		return not seen.is_empty() and seen.seq>after and seen.action==verb and seen.key==key \
			and seen.busy and seen.start<=seen.at and seen.at<seen.end_at \
			and is_equal_approx(seen.end_at-seen.start,ACTION_LENGTHS[verb]) \
			and serial==id and action_started==seen.start and action_until==seen.end_at

var game
var checks=[]
var failed=0
var output_dir="user://qa/inventory"
var acks={}
var done=false

func check(ok: bool,name: String,detail: Variant=""):
	checks.append({"name":name,"passed":ok,"detail":str(detail)})
	if not ok: failed+=1
	print("INV_","PASS " if ok else "FAIL ",name," ",detail)

func wait(t: float=.06): await get_tree().create_timer(t).timeout

func sync_floor():
	# A QA boot caches navigation, then hides the facility and disables
	# its physics. A cached grid does not mean the new round's Areas are
	# in space yet. In headless mode shot() yields no frames at all.
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame

func shot(name: String):
	if DisplayServer.get_name()=="headless": return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_dir.path_join(name+".png"))

func finish(name: String="inventory-report"):
	var data={"release":game.VERSION,"renderer":RenderingServer.get_current_rendering_method(),"headless":DisplayServer.get_name()=="headless","checks":checks,"failed":failed}
	var file=FileAccess.open(output_dir.path_join(name+".json"),FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data,"  "))
		file.close()
	else: check(false,"report_write",FileAccess.get_open_error())
	print("INV_COMPLETE ",checks.size()," checks; ",failed," failures")
	get_tree().quit(0 if failed==0 else 1)

func tap(code: int):
	for pressed in [true,false]:
		var event: InputEvent
		if code==MOUSE_BUTTON_LEFT:
			event=InputEventMouseButton.new(); event.button_index=MOUSE_BUTTON_LEFT
		else:
			event=InputEventKey.new(); event.keycode=code; event.physical_keycode=code
		event.pressed=pressed
		Input.parse_input_event(event)
		await get_tree().process_frame

func pose(pos: Vector3,look: Vector3):
	var p=game.local_player
	p.position=pos; p.last_safe=pos; p.target_pos=pos; p.velocity=Vector3.ZERO
	var d=look-pos-Vector3.UP*1.64
	p.yaw=atan2(-d.x,-d.z); p.target_yaw=p.yaw
	p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.rotation=Vector3(0,p.yaw,0)
	p.camera.position=Vector3.UP*1.64; p.camera.rotation=Vector3(p.pitch,0,0)

func on_floor():
	var at=game.world.layout.SPAWN
	pose(at,at+Vector3.FORWARD+Vector3.UP*1.64)

func approach(key: String) -> bool:
	if not game.world.targets.has(key):
		print("INV_MISSING_TARGET ",key)
		return false
	var hit=preload("res://scripts/section_probe.gd").find(game,key,false)
	if not hit.is_empty(): return true
	print("INV_RAY_MISS ",key," at=",game.world.targets[key].position," live=",Physical.live(game.local_player)," world=",game.world.visible)
	return false

# Solo time is stepped explicitly. Never reset the action or its cooldown.
func settle():
	var s=game.state
	s.elapsed=maxf(s.elapsed,game.local_player.inventory.action_until)+.02

func hold(seconds: float):
	var p=game.local_player
	for frame in ceili(seconds/.05):
		game._accept_input(p.peer_id,{"pos":p.position,"yaw":p.yaw,"pitch":p.pitch,"hold":true,"target":p.aim_target()})
		game._tick_players(.05)
		game.state.elapsed+=.05
	game._accept_input(p.peer_id,{"pos":p.position,"yaw":p.yaw,"pitch":p.pitch,"hold":false,"target":""})
	game._tick_players(0.)

func receipt(flow: String,item: String) -> bool:
	var slip=game.campaign.stock_slip
	return is_instance_valid(slip) and slip.flow==flow and slip.item==item and slip.amount==1

func search_box(key: String) -> bool:
	settle()
	if not approach(key):
		check(false,"storage_reachable_"+key)
		return false
	hold(2.1)
	game.hud.backpack.sync_storage()
	var p=game.local_player
	var opened=game.state.searched.has(key) and p.storage_key==key and game.hud.backpack.container==key and p.inventory.bag_open
	check(opened,"hold_opens_"+key,p.aim_target())
	return opened

func choose_stock(choice: String):
	game.request_action("container_transfer",choice)
	game.hud.backpack.sync_storage()

func test_storage():
	var p=game.local_player; var bag=p.inventory; var s=game.state
	var box=s.containers.supply_0
	box.items={"battery":1}; p.supplies.battery=3
	if not search_box("supply_0"): return
	choose_stock("take:supply_0:battery:1")
	check(box.items.battery==1 and p.supplies.battery==3 and bag.bag_open and not p.has_meta("physical_container"),"full_stack_leaves_world_supply_available")
	p.supplies.battery=2
	choose_stock("take:supply_0:battery:1")
	check(p.has_meta("physical_container") and not bag.bag_open and not game.ui_block and box.items.battery==1 and p.supplies.battery==2,"selection_only_arms_pickup")
	var eye=p.camera.global_position; var target=game.world.targets.supply_0.area.global_position
	pose(p.position,eye+(eye-target))
	game.request_action("container_collect","supply_0")
	check(box.items.battery==1 and p.supplies.battery==2 and p.has_meta("physical_container"),"cannot_collect_while_looking_away")
	pose(p.position,target)
	await tap(KEY_E)
	check(p.supplies.battery==3 and box.items.battery==0 and box.revision==1 and not p.has_meta("physical_container") and receipt("pull","battery"),"pickup_enters_inventory_exactly_once")
	var serial=bag.serial
	await tap(KEY_E)
	check(bag.serial==serial and bag.busy(p) and bag.action=="interact" and p.storage_key=="" and box.revision==1,"second_E_cannot_cancel_transfer_cooldown")
	settle()
	await tap(KEY_E)
	game.hud.backpack.sync_storage()
	choose_stock("put:supply_0:battery:1")
	await tap(KEY_E)
	check(bag.equipped=="battery" and bag.busy(p) and p.supplies.battery==3 and box.items.battery==0,"put_first_draws_the_item")
	game.request_action("container_collect","supply_0")
	check(box.items.battery==0 and p.has_meta("physical_container"),"equip_cooldown_blocks_early_deposit")
	settle()
	await tap(KEY_E)
	check(p.supplies.battery==2 and box.items.battery==1 and box.revision==2 and receipt("put","battery"),"deposit_returns_one_to_the_same_box")
	settle()
	game.request_action("inventory_equip","flashlight"); settle()
	p.battery=40
	game.request_action("use_supply","battery")
	serial=bag.serial
	await tap(KEY_E)
	game.request_action("use_supply","battery")
	check(bag.serial==serial and bag.action=="battery" and p.battery==85 and p.supplies.battery==1 and not bag.bag_open and p.storage_key=="","searched_box_does_not_override_use_cooldown")
	settle()
	box.items.aid=1
	game.request_action("inventory_equip","battery"); settle()
	await tap(KEY_E)
	game.hud.backpack.sync_storage()
	choose_stock("take:supply_0:aid:1")
	await tap(KEY_BACKSPACE)
	check(not bag.bag_open and game.storage.intent(p,"supply_0").get("item","")=="aid","backspace_no_longer_changes_tray")
	game.request_action("container_put_held","supply_0:tool")
	check(box.revision==2 and p.has_meta("physical_container"),"delayed_click_cannot_stow_other_gear")
	await tap(MOUSE_BUTTON_LEFT)
	check(box.items.aid==1 and box.items.battery==2 and p.supplies.battery==0 and bag.equipped=="none" and not p.has_meta("physical_container") and box.revision==3,"click_puts_held_cell_not_selected_aid")
	settle()
	await tap(MOUSE_BUTTON_LEFT)
	check(box.revision==3 and not bag.bag_open,"empty_hand_does_not_reopen_or_transfer")
	game.request_action("inventory_equip","tool"); settle()
	var tools=p.tool_charges
	check(tools>0,"issued_tool_for_direct_deposit")
	if tools:
		box.items.aid=22
		await tap(MOUSE_BUTTON_LEFT)
		check(p.tool_charges==tools and box.revision==3,"full_tray_refuses_direct_click")
		box.items.aid=1
		await tap(MOUSE_BUTTON_LEFT)
		check(p.tool_charges==tools-1 and box.items.get("tool",0)==1 and box.revision==4,"direct_click_needs_no_pending_selection")
		settle()
		await tap(KEY_E)
		game.hud.backpack.sync_storage()
		choose_stock("take:supply_0:tool:1")
		await tap(KEY_E); settle()
		check(p.tool_charges==tools,"tool_recovered_after_direct_deposit")
	game.request_action("inventory_equip","flashlight"); settle()
	on_floor()

func supplies():
	var p=game.local_player; var bag=p.inventory; var s=game.state
	game.request_action("inventory_equip","detector")
	check(bag.equipped=="flashlight","cannot_equip_unowned_item")
	p.supplies.battery=2; p.battery=40
	game.request_action("use_supply","battery")
	check(p.battery==85 and bag.amount("battery",p)==1 and bag.action=="battery","battery_consumes_authoritative_inventory")
	var serial=bag.serial
	game.request_action("inventory_bag","open"); game.request_action("use_supply","battery")
	check(bag.serial==serial and p.supplies.battery==1,"opening_bag_cannot_cancel_use_cooldown")
	game.request_action("inventory_bag","close")
	s.elapsed+=.4; p.arm_motion.update(.1); await shot("use-battery")
	s.elapsed+=2; p.battery=100
	game.request_action("use_supply","battery")
	check(p.supplies.battery==1 and bag.equipped=="flashlight","full_battery_does_not_waste_item")
	game.request_action("inventory_equip","battery"); settle()
	p.battery=55.
	game.request_action("use_supply","battery")
	check(p.supplies.battery==0 and bag.equipped=="none" and p.held_item.desired(p)=="battery","last_cell_releases_hand_but_keeps_use_animation")
	settle()
	check(p.held_item.desired(p)=="none","spent_cell_leaves_no_equipped_slot")
	p.supplies.aid=2; p.exposure=75
	game.request_action("use_supply","aid")
	check(p.exposure==35 and p.supplies.aid==1 and bag.action=="aid","aid_effect_and_action")
	s.elapsed+=.5; p.arm_motion.update(.1); await shot("use-aid")
	s.elapsed+=2; p.exposure=0; game.request_action("use_supply","aid")
	check(p.supplies.aid==1,"healthy_employee_keeps_aid")
	p.supplies.lure=2
	game.request_action("use_supply","lure")
	check(s.noise_at==s.elapsed+3 and p.supplies.lure==1 and bag.action=="lure","lure_arms_with_three_second_delay")
	s.elapsed+=.32; p.arm_motion.update(.1); await shot("use-lure")
	s.elapsed+=2; game.request_action("use_supply","lure")
	check(p.supplies.lure==1,"active_lure_does_not_consume_another")
	game.request_action("scan")
	check(p.emf_until==0,"unowned_scanner_cannot_be_used")
	p.detector=true; p.battery=50; game.request_action("scan")
	check(p.battery==45 and p.emf_until==6 and bag.action=="scan","scanner_owned_charge_and_action")
	p.held_item.update(p,.20); p.held_item.update(p,.24); p.arm_motion.update(.06)
	check(p.held_detector.visible and p.held_detector.basis.y.normalized().dot((-p.held_detector.position).normalized())>.6,"scanner_display_still_faces_player")
	p.emf_until=0; s.elapsed+=2
	game.request_action("inventory_equip","aid")
	check(bag.equipped=="aid" and bag.action=="equip","equipment_switch_authoritative")
	s.elapsed+=.3; p.arm_motion.update(.1); await shot("equip-aid")
	s.elapsed+=2

func drop_and_recover(key: String):
	var p=game.local_player; var bag=p.inventory; var s=game.state
	var amount=bag.amount(key,p); var fuses=s.team_fuses
	var archive=s.tapes.duplicate(); var originals=bag.tape_ids.duplicate()
	on_floor(); settle()
	game.request_action("inventory_equip",key); settle()
	await tap(KEY_G)
	var id=str(s.get("ground_serial",0))
	var row=s.get("ground",{}).get(id,{})
	check(row.get("item","")==key and bag.amount(key,p)==amount-1 and bag.equipped=="none" and receipt("drop",key),"G_drops_one_"+key)
	if row.is_empty(): return
	if key=="terminal":
		game._accept_input(p.peer_id,{"monitor":true})
		check(not p.monitor and p.battery>0,"stale_pose_cannot_use_a_dropped_terminal")
		game._accept_input(p.peer_id,{"monitor":true,"stationary":true})
		check(not p.monitor and not p.stationary_monitor,"a_station_flag_does_not_substitute_for_the_desk")
		var charge=p.battery
		p.battery=0.
		check(approach("security"),"security_desk_reachable_without_terminal")
		game._accept_input(p.peer_id,{"monitor":true,"stationary":true})
		check(p.monitor and p.stationary_monitor,"fixed_desk_needs_neither_handset_nor_battery")
		game._accept_input(p.peer_id,{})
		p.battery=charge
		on_floor()
	elif key=="tapes":
		check(row.get("tape","")==originals.back() and bag.tape_ids==[originals.front()] and s.tapes==archive,"dropping_last_original_keeps_all_team_evidence")
	else:
		check(s.team_fuses==fuses-1,"ground_fuse_is_not_a_carried_fuse")
		game.guidance.refresh()
		var pin="loose_fuse_"+id
		var power=preload("res://scripts/shift_log.gd").checklist(game)[1]
		check(power[5]==pin and power[2]==fuses-1,"independent_shift_checklist_points_to_the_missing_fuse")
		game.guidance.track(pin)
		var mark=game.guidance.destination(pin)
		check(mark.get("pickup")==id and game.guidance.current().get("pos")==Ground.position(row)+Vector3.UP*.09,"loose_fuse_guidance_uses_the_physical_ground_record")
	pose(p.position,Ground.position(row)+Vector3.UP*.09)
	check(game.ground.target(p)==id and p.aim_target()=="","loose_item_wins_reticle_"+key)
	game.request_action("ground_take",id)
	check(s.ground.has(id) and bag.amount(key,p)==amount-1,"drop_cooldown_blocks_instant_retake_"+key)
	settle()
	await tap(KEY_E)
	settle()
	game.request_action("ground_take",id)
	if key=="terminal":
		game._accept_input(p.peer_id,{"monitor":true})
		check(p.monitor and not p.stationary_monitor,"recovered_terminal_supports_mobile_monitoring")
		game._accept_input(p.peer_id,{})
	if key=="fuse":
		game.guidance.refresh()
		check(game.guidance.destination("loose_fuse_"+id).is_empty() and preload("res://scripts/shift_log.gd").checklist(game)[1][5]=="power","recovered_fuse_retires_the_pin_and_restores_the_breaker_stop")
	check(not s.ground.has(id) and bag.amount(key,p)==amount and bag.tape_ids==originals and s.tapes==archive and s.team_fuses==fuses and receipt("take",key),"recovered_once_without_changing_originals_"+key)

func quest_items():
	var p=game.local_player; var bag=p.inventory; var s=game.state
	for key in ["supply_6","supply_9"]:
		if not search_box(key): continue
		var before=bag.amount("fuse",p)
		choose_stock("take:"+key+":fuse:1")
		await tap(KEY_E)
		check(bag.amount("fuse",p)==before+1 and s.team_fuses==before+1 and s.containers[key].items.fuse==0,"personal_and_team_fuses_"+key)
	settle()
	for key in Tapes.KEYS.slice(0,2):
		settle()
		if not approach(key):
			check(false,"tape_reachable_"+key)
			continue
		hold(2.9)
		check(key in s.tapes and key in bag.tape_ids,"physical_original_archived_"+key)
	check(bag.amount("fuse",p)==2 and s.team_fuses==2 and bag.amount("tapes",p)==2 and bag.tape_ids==s.tapes and s.tapes==Tapes.KEYS.slice(0,2),"quest_inventory_tracks_physical_fuses_and_originals",[bag.amount("fuse",p),s.team_fuses,bag.tape_ids,s.tapes])
	await drop_and_recover("terminal")
	if bag.amount("fuse",p)>0: await drop_and_recover("fuse")
	if bag.tape_ids.size()==2: await drop_and_recover("tapes")
	on_floor(); settle()
	s.archive_done=true; s.case_carrier=p.peer_id; s.case_last_owner=p.peer_id
	game.request_action("inventory_equip","case"); settle()
	await get_tree().process_frame
	check(bag.amount("case",p)==1 and bag.equipped=="case" and not bag.busy(p) and not s.case_ground,"unique_case_is_in_hand_before_drop")
	await tap(KEY_G)
	check(bag.amount("case",p)==0 and s.case_ground and s.case_carrier==0 and s.case_pos.is_equal_approx(p.position) and bag.equipped=="none","unique_case_dropped_from_inventory",[s.case_carrier,s.case_ground,bag.equipped,game.pointer.gameplay(),game.ui_block])
	await sync_floor()
	var found=approach("dossier")
	if found: hold(.9)
	check(found and bag.amount("case",p)==1 and not s.case_ground,"dropped_case_can_be_recovered")

func reject_give(other,label: String):
	var p=game.local_player
	var before=[p.supplies.aid,other.supplies.aid,p.inventory.serial]
	var eligible=Physical.facility_give_target(p,"aid")
	# Send a stale client command even though the reticle has no offer.
	game.request_action("inventory_give","aid")
	check(eligible==0 and before==[p.supplies.aid,other.supplies.aid,p.inventory.serial],label)

func place_other(other,at: Vector3):
	other.position=at; other.target_pos=at; other.last_safe=at
	await get_tree().physics_frame

func guest(id: int,identity: String):
	game.roster[id]={"name":"周岚","role":3,"skin":game.local_player.skin}
	game.connection_tokens[id]=identity
	game._spawn_player(id)
	var other=game.players[id]
	other.set_physics_process(false)
	return other

func reconnect(identity: String):
	var stranger=guest(999,"another-employee".repeat(3))
	check(stranger.supplies.aid==0 and stranger.tool_charges==1,"same_name_and_recycled_peer_are_not_the_owner")
	game._peer_disconnected(999)
	var member=guest(995,identity)
	check(member.supplies.aid==1 and member.tool_charges==0 and member.battery==50 and not member.inventory.busy(member),"rejoin_restores_charges_and_items_without_reissuing_the_tool")
	check(member.inventory.tape_ids.is_empty() and member.inventory.amount("fuse",member)==0,"rejoin_cannot_reclaim_returned_originals_or_fuses")
	for gate in ["hidden","captured","downed"]:
		member.set(gate,true)
		member.last_packet=0.
		check(game.network_session.waiting_for_play(995),"new_pose_is_required_"+gate)
		game._accept_input(995,{"revision":member.position_revision,"busy":true})
		check(not game.network_session.waiting_for_play(995),"spectator_or_hidden_packet_acknowledges_arrival_"+gate)
		member.set(gate,false)
	member.exposure=55.
	game._action(995,"use_supply","aid")
	game._peer_disconnected(995)
	var again=guest(994,identity)
	check(again.supplies.aid==0 and again.tool_charges==0,"last_use_before_a_second_departure_supersedes_the_first_bag")
	game._peer_disconnected(994)

func handoffs():
	var p=game.local_player; var bag=p.inventory; var s=game.state
	on_floor()
	var identity="night-shift-guest".repeat(3)
	var other=guest(999,identity)
	var near=p.position+Vector3.RIGHT*1.65
	await place_other(other,near)
	p.supplies.aid=2
	game.request_action("inventory_equip","aid"); settle()
	await tap(KEY_E)
	check(p.supplies.aid==2 and other.supplies.aid==0,"nearby_is_not_aimed")
	reject_give(other,"server_rejects_unaimed_handoff")

	pose(p.position,near+Vector3.UP*1.15)
	check(Physical.peer_target(game.campaign,p)==999,"real_employee_capsule_in_sight")
	other.supplies.aid=3
	reject_give(other,"cannot_overfill_teammate")
	other.supplies.aid=0
	await place_other(other,p.position+Vector3.FORWARD*3.3)
	pose(p.position,other.position+Vector3.UP*1.15)
	check(game.clear_line(p.camera.global_position,other.position+Vector3.UP*1.15),"distant_employee_has_clear_sightline")
	reject_give(other,"distant_handoff_rejected")

	await place_other(other,near)
	pose(p.position,near+Vector3.UP*1.15)
	var wall=StaticBody3D.new(); wall.collision_layer=1
	var slab=CollisionShape3D.new(); slab.shape=BoxShape3D.new()
	slab.shape.size=Vector3(.10,2.,1.5); wall.add_child(slab)
	wall.position=p.position.lerp(near,.5)+Vector3.UP; game.add_child(wall)
	await get_tree().physics_frame
	check(not game.clear_line(p.camera.global_position,near+Vector3.UP*1.15),"test_partition_blocks_the_ray")
	reject_give(other,"wall_blocks_handoff")
	wall.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(Physical.facility_give_target(p,"aid")==999 and p.aim_target()=="","reticle_offers_aimed_held_pack")
	await shot("handoff")
	await tap(KEY_E)
	check(p.supplies.aid==1 and other.supplies.aid==1 and bag.equipped=="none" and receipt("give","aid"),"nearby_handoff_conserves_item_count")
	settle()
	reject_give(other,"stowed_second_pack_requires_drawing_again")
	if bag.tape_ids.size()==2:
		var archive=s.tapes.duplicate(); var originals=bag.tape_ids.duplicate()
		game.request_action("inventory_equip","tapes"); settle()
		await tap(KEY_E)
		check(other.inventory.tape_ids==[originals.front()] and bag.tape_ids==[originals.back()] and s.tapes==archive,"E_hands_over_first_original_without_changing_the_archive")
		settle()
	if bag.amount("fuse",p)>0:
		game.request_action("inventory_equip","fuse"); settle()
		await tap(KEY_E)
		check(bag.amount("fuse",p)==1 and other.inventory.amount("fuse",other)==1 and s.team_fuses==2,"handed_fuse_keeps_team_total")
		settle()
	var snapshot=game._player_snapshots()[999].inventory
	check(snapshot.tape_ids==other.inventory.tape_ids and snapshot.counts==other.supplies,"recipient_snapshot_includes_exact_physical_items")
	# The first rack now holds other supplies. A departing teammate must
	# leave the second fuse retrievable without removing the first from us.
	var full=s.containers.supply_6
	full.items={"battery":game.storage.CAPACITY}
	var rack=s.containers.supply_9
	var revision=rack.revision
	var returned=bag.tape_ids+other.inventory.tape_ids
	var archived=s.tapes.duplicate()
	other.battery=10.
	game._action(999,"inventory_equip","tool")
	s.elapsed=maxf(s.elapsed,other.inventory.action_until)+.02
	check(other.inventory.equipped=="tool","last_role_tool_in_hand")
	game._action(999,"tool","")
	check(other.inventory.equipped=="none" and other.held_item.desired(other)=="tool","last_tool_releases_hand_without_truncating_use")
	game._peer_disconnected(999)
	game._peer_disconnected(999)
	check(returned.size()==2 and bag.tape_ids==returned and s.tapes==archived,"host_receives_only_physical_originals_once_without_repeating_the_reward")
	reconnect(identity)
	check(not game.players.has(999) and s.team_fuses==1 and bag.amount("fuse",p)==1,"disconnect_only_debits_departing_fuse")
	check(full.items=={"battery":game.storage.CAPACITY} and rack.items.fuse==1 and rack.revision==revision+1 and s.searched.has("supply_9"),"disconnect_returns_fuse_once_to_available_rack")
	await sync_floor()
	if approach("supply_9"):
		await tap(KEY_E)
		game.hud.backpack.sync_storage()
		choose_stock("take:supply_9:fuse:1")
		await tap(KEY_E)
		settle()
	check(rack.items.fuse==0 and bag.amount("fuse",p)==2 and s.team_fuses==2,"remaining_player_can_recover_the_returned_fuse")
	# A full bank must neither swallow a pair nor create a third fuse.
	var drawers=s.containers
	s.containers=drawers.duplicate(true)
	for drawer in s.containers.values(): drawer.items={"battery":game.storage.CAPACITY}
	game.roster[998]=game.roster[1].duplicate()
	game._spawn_player(998)
	game.players[998].inventory.counts.fuse=bag.amount("fuse",p)
	bag.counts.fuse=0
	game._peer_disconnected(998)
	check(bag.amount("fuse",p)==2 and s.team_fuses==2 and s.containers.values().all(func(row):return not row.items.has("fuse")),"packed_drawers_leave_quest_pair_with_the_host_once")
	game.roster[997]=game.roster[1].duplicate()
	game._spawn_player(997)
	game.players[997].inventory.counts.fuse=1; bag.counts.fuse-=1
	p.downed=true
	game._peer_disconnected(997)
	p.downed=false
	var loose=str(s.get("ground_serial",0))
	var row=s.get("ground",{}).get(loose,{})
	check(bag.amount("fuse",p)==1 and s.team_fuses==1 and row.get("item")=="fuse","packed_drawers_and_downed_host_leave_fuse_in_lobby")
	if not row.is_empty():
		pose(game.world.layout.SPAWN,Ground.position(row)+Vector3.UP*.09)
		await tap(KEY_E)
		settle()
		check(not s.ground.has(loose) and bag.amount("fuse",p)==2 and s.team_fuses==2,"lobby_return_uses_an_ordinary_pickup")
	# Leave one place in the floor ledger for the first tube only.
	var old_ground=s.get("ground",{})
	s.ground={}
	for i in range(game.ground.LIMIT-1):
		s.ground[str(i+1)]={"region":"facility","item":"battery","at":[50.+i,0.,0.],"yaw":0.}
	s.ground_serial=s.ground.size()
	game.roster[996]=game.roster[1].duplicate()
	game._spawn_player(996)
	game.players[996].inventory.counts.fuse=bag.amount("fuse",p)
	bag.counts.fuse=0
	p.downed=true
	game._peer_disconnected(996)
	game.storage.tick()
	check(s.team_fuses==0 and game.storage.pending_shift_fuses==1 and s.ground.size()==game.ground.LIMIT and s.ground.get(str(s.ground_serial),{}).get("item")=="fuse","one_ground_slot_reserves_only_the_second_fuse")
	p.downed=false
	game.storage.tick(); game.storage.tick()
	check(bag.amount("fuse",p)==1 and s.team_fuses==1 and game.storage.pending_shift_fuses==0,"recovered_host_receives_only_the_unplaced_fuse_once")
	var last_id=str(s.ground_serial)
	var landed=s.ground.get(last_id,{})
	s.ground=old_ground
	if landed.get("item")=="fuse":
		s.ground[last_id]=landed
		pose(game.world.layout.SPAWN,Ground.position(landed)+Vector3.UP*.09)
		game.request_action("ground_take",last_id)
		settle()
		check(not s.ground.has(last_id) and s.team_fuses==2 and bag.amount("fuse",p)==2,"host_can_still_pick_up_the_landed_fuse")
	s.containers=drawers
	on_floor()
	game.request_action("inventory_equip","flashlight"); settle()

func bag_and_motion():
	var p=game.local_player; var bag=p.inventory; var s=game.state
	game.hud.backpack.open(); await wait(.15)
	check(game.hud.backpack.visible and game.ui_block and p.inventory.bag_open,"backpack_opens_without_pausing_round")
	game.hud.notice_until=0; await shot("backpack")
	var snapshot=game._player_snapshots()[p.peer_id]
	check(snapshot.has("inventory") and not snapshot.has("supplies") and snapshot.inventory.counts.aid==1,"single_inventory_snapshot_has_no_duplicate_store")
	var copy=load("res://scripts/inventory.gd").new(); copy.apply(snapshot.inventory)
	check(copy.snapshot()==bag.snapshot(),"inventory_snapshot_roundtrip")
	game.hud.backpack.close(); s.elapsed+=2
	check(not game.ui_block and not bag.bag_open,"backpack_closes_and_releases_controls")
	await tap(KEY_B)
	check(game.hud.backpack.visible,"B_input_opens_backpack")
	await tap(KEY_ESCAPE)
	check(not game.hud.backpack.visible and game.hud.modal=="","escape_closes_bag_without_opening_pause")
	for action in ["bag","equip","battery","aid","lure","scan","tool","interact","walk","run"]:
		if not p.avatar.animation.has_animation("motion/"+action):
			check(false,"missing_motion_"+action)
			continue
		var clip=p.avatar.animation.get_animation("motion/"+action)
		var changes=false
		for track in range(clip.get_track_count()):
			if clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D: continue
			var first=clip.track_get_key_value(track,0)
			for index in [5,11,19]:
				if first.angle_to(clip.rotation_track_interpolate(track,clip.length*index/32.))>.03: changes=true
		check(changes,"real_skeletal_movement_"+action)

	# Advance the held-item switch before sampling the action. The scanner
	# uses its own model; measuring the hidden torch would give a false pass.
	for action in ["bag","equip","battery","aid","lure","scan","interact"]:
		bag.begin(p,action)
		p.held_item.update(p,.20); p.held_item.update(p,.24)
		var start=s.elapsed; var poses=[]
		for fraction in [.02,.45]:
			s.elapsed=start+bag.ACTION_LENGTHS[action]*fraction
			p.arm_motion.update(.06)
			var prop=p.held_detector if action=="scan" else p.arm_motion.item_models.get(action,p.held_light)
			if prop.visible: poses.append(prop.position)
		check(poses.size()==2 and poses[0].distance_to(poses[1])>.004,"first_person_action_moves_equipment_"+action)
		# arm_motion.update hides the sleeve; skeleton_updated binds the real
		# skinned hand to the final prop pose later that frame. Observe that
		# callback, never manually call it or sample only the hidden interval.
		await get_tree().process_frame
		await get_tree().process_frame
		var hand=p.arm_motion.hand
		var attached=p.held_arms.get_child_count()==1 and p.held_arms.get_child(0)==hand.model
		check(attached and hand.rig is Skeleton3D and p.held_arms.visible and hand.visible() and p.arm_motion.grip_error<.003,"single_skinned_grip_"+action,[p.held_item.current,p.held_arms.get_child_count(),p.held_arms.visible,hand.visible(),p.arm_motion.grip_error])
		settle()
	var audio=game.sound
	check(not audio.moved("test",Vector3.ZERO,.6) and not audio.moved("test",Vector3.ZERO,.6),"stationary_actor_has_no_steps")
	check(not audio.moved("test",Vector3(.3,0,0),.6) and audio.moved("test",Vector3(.7,0,0),.6),"steps_follow_distance_travelled")
	check(not audio.moved("test",Vector3(50,0,0),.6),"teleport_does_not_trigger_step")
	if DisplayServer.get_name()!="headless":
		for key in ["bag_open","bag_close","cloth","switch","battery_insert","bandage","recorder_arm","scanner","pickup","work","step_metal","step_heavy","step_scrape","attack_grab","attack_hit","attack_fall","attack_breath"]:
			check(audio.samples.has(key) and audio.samples[key].get_length()>.05,"audio_loaded_"+key)
	game.hud.backpack.open()
	var m=s.monsters[0]; p.safe_until=0
	check(game.monsters.begin_execution(p,p.position+Vector3(0,0,-1),m),"execution_accepts_the_open_bag_target")
	p.execution.update(.016)
	check(not game.hud.backpack.visible and not game.ui_block and not bag.bag_open,"execution_forcibly_closes_backpack")
	s.elapsed+=.4; p.execution.update(.016)
	check(p.arm_motion.view_camera.fov<45 and p.camera.fov<55,"execution_still_forces_zoom_after_inventory")

func _ready():
	name="InventoryQA"
	print("INV_FIXTURE_250B_SNAPSHOT_EDGE")
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	if DisplayServer.get_name()!="headless":
		game.pointer=InventoryPointer.new()
		game.pointer.game=game; game.pointer.focused=true
	await wait(.4)
	if game.boot_args.has("--inventory-net-host") or game.boot_args.has("--inventory-net-client"):
		await network()
		return
	game.start_solo(); game.set_physics_process(false)
	game.director.automatic=false; game.director.set_physics_process(false); game.monsters.automatic=false
	game.local_player.set_physics_process(false)
	game.state.rules=[]; game.state.elapsed=20.; game.state.mimic_active=false
	await sync_floor()
	on_floor()
	var deadline=Time.get_ticks_msec()+20000
	while not game.nav_ready and Time.get_ticks_msec()<deadline: await wait()
	if not game.nav_ready:
		check(false,"facility_navigation_timeout"); finish(); return
	var p=game.local_player; var bag=p.inventory
	check(bag.amount("flashlight",p)==1 and bag.amount("terminal",p)==1 and bag.amount("badge",p)==1,"issued_equipment_in_backpack")
	check(bag.amount("battery",p)==0 and not bag.available("detector",p),"empty_consumables_and_uncollected_detector")
	await test_storage()
	await supplies()
	await quest_items()
	await handoffs()
	await bag_and_motion()
	game.start_solo(); await wait(.1)
	check(game.storage.shift_bags.is_empty(),"new_round_forgets_the_previous_shifts_parked_stock")
	check(game.local_player.supplies.aid==0 and game.local_player.inventory.equipped=="flashlight" and not game.hud.backpack.visible,"restart_resets_backpack_and_actions")
	finish()

@rpc("any_peer","call_remote","reliable")
func acknowledge(stage: String):
	if game.authority and game.players.has(multiplayer.get_remote_sender_id()): acks[stage]=true

@rpc("authority","call_remote","reliable")
func stop_client(): done=true

func until(test: Callable,label: String,ms: int=20000) -> bool:
	var deadline=Time.get_ticks_msec()+ms
	while not test.call():
		if Time.get_ticks_msec()>=deadline:
			check(false,"timeout_"+label,game.state.get("inventory_test",game.phase))
			return false
		await wait(.025)
	return true

func client():
	game.join_game("127.0.0.1:"+str(game.listen_port))
	if not await until(func(): return game.state.get("inventory_test","")=="equip" and is_instance_valid(game.local_player) and game.local_player.supplies.aid==2,"initial_snapshot",90000): return
	var p=game.local_player
	p.set_physics_process(false)
	await sync_floor()
	pose(p.position,p.position+Vector3.FORWARD+Vector3.UP*1.64)
	var bag=ObservedInventory.new()
	# Seed before attaching the observer: only new, received frames count.
	bag.apply(p.inventory.snapshot())
	p.inventory=bag; bag.holder=p
	var draw=bag.serial+1; var before=game.last_snapshot_sequence
	game.request_action("inventory_equip","aid")
	if not await until(func(): return bag.equipped=="aid" and bag.action=="equip","draw"): return
	check(bag.live_snapshot(draw,before,"equip","aid") and p.supplies.aid==2,"remote_equipment_action_replication",bag.first.get(draw,{}))
	acknowledge.rpc_id(1,"equip")
	if not await until(func(): return not bag.busy(p),"draw_ready"): return
	check(game.last_snapshot_sequence>bag.first.get(draw,{}).get("seq",-1) and game.state.elapsed>=bag.action_until and bag.serial==draw and bag.equipped=="aid","remote_draw_unlocks_on_later_server_frame",game.state.elapsed)
	before=game.last_snapshot_sequence
	game.request_action("use_supply","aid")
	if not await until(func(): return p.supplies.aid==1,"aid_use"): return
	check(p.exposure<=35 and bag.action=="aid" and bag.live_snapshot(draw+1,before,"aid","aid"),"remote_use_effect_count_and_animation",bag.first.get(draw+1,{}))
	acknowledge.rpc_id(1,"used")
	if not await until(func(): return not bag.busy(p),"aid_ready"): return

	# The stale command and this acknowledgement share reliable channel 0.
	# The host checks both bags before authorizing a change of aim.
	check(Physical.facility_give_target(p,"aid")==0,"client_looks_away")
	game.request_action("inventory_give","aid")
	acknowledge.rpc_id(1,"away")
	if not await until(func(): return game.state.get("inventory_test")=="aim","aim_permission"): return
	var receiver=game.players[1]
	pose(p.position,receiver.position+Vector3.UP*1.15)
	if not await until(func(): return Physical.facility_give_target(p,"aid")==1,"local_teammate_ray"): return
	acknowledge.rpc_id(1,"aimed")
	if not await until(func(): return game.state.get("inventory_test")=="pass","host_teammate_ray"): return
	before=game.last_snapshot_sequence
	await tap(KEY_E)
	if not await until(func(): return p.supplies.aid==0 and receiver.supplies.aid==1 and receipt("give","aid"),"handoff_snapshot_and_receipt"): return
	check(bag.action=="interact" and bag.equipped=="none" and receiver.inventory.equipped=="flashlight" and bag.live_snapshot(draw+2,before,"interact","none"),"remote_handoff_replicates_action",bag.first.get(draw+2,{}))
	game.request_action("inventory_give","aid")
	acknowledge.rpc_id(1,"give")
	await until(func(): return done,"host_finished")

func host():
	# Opt this QA process into the same loopback-only path as the shift tests.
	OS.set_environment("FLOOR_PROTOCOL_TEST_LOCAL_ONLY","1")
	game.host_game()
	if game.phase!="lobby":
		check(false,"host_listening",game.network_error)
		return
	if not await until(func(): return game.roster.size()==2,"two_inventory_peers_connected",90000): return
	check(game.roster.size()==2,"two_inventory_peers_connected")
	game.start_round(7272)
	game.director.automatic=false; game.director.set_physics_process(false)
	game.monsters.automatic=false; game.state.rules=[]
	var id=game.players.keys().filter(func(peer): return peer!=1)[0]
	var p=game.players[id]; var receiver=game.local_player
	receiver.set_physics_process(false)
	await sync_floor()
	var origin=game.world.layout.SPAWN
	pose(origin+Vector3.RIGHT*.85,origin+Vector3.UP*1.15)
	p.position=origin-Vector3.RIGHT*.85; p.last_safe=p.position; p.target_pos=p.position
	p.position_revision+=1
	p.supplies.aid=2; p.exposure=75
	game.state.inventory_test="equip"
	if not await until(func(): return acks.has("away"),"remote_equip_use_and_rejection",90000): return
	check(acks.has("equip") and acks.has("used") and p.exposure<=35,"host_accepts_remote_equip_and_use")
	check(p.inventory.equipped=="aid" and not p.inventory.busy(p) and Physical.peer_target(game.campaign,p)==0 and p.supplies.aid==1 and receiver.supplies.aid==0,"server_rejects_off_axis_request")
	game.state.inventory_test="aim"
	# Wait for the actual client input packet, not just the reliable RPC.
	# A fast press can otherwise race an older yaw on the movement channel.
	if not await until(func(): return acks.has("aimed") and Physical.facility_give_target(p,"aid")==1,"accepted_aim_packet"): return
	game.state.inventory_test="pass"
	if not await until(func(): return receiver.supplies.aid==1 and p.supplies.aid==0,"authoritative_handoff"): return
	check(receipt("receive","aid"),"host_receives_single_graphical_receipt")
	if not await until(func(): return acks.has("give"),"one_handoff"): return
	check(receiver.supplies.aid==1 and p.supplies.aid==0 and p.inventory.equipped=="none","network_transfer_conserves_remaining_item")
	stop_client.rpc_id(id)
	await wait(.35)

func network():
	var joining=game.boot_args.has("--inventory-net-client")
	var port=OS.get_environment("FLOOR_PROTOCOL_INVENTORY_PORT")
	if not port.is_empty():
		if not port.is_valid_int() or int(port)<1024 or int(port)>65535:
			check(false,"invalid_inventory_test_port",port); finish(); return
		game.listen_port=int(port)
	if joining: await client()
	else: await host()
	finish("inventory-client-report" if joining else "inventory-host-report")

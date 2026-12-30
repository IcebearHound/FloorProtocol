extends RefCounted

func hold(t,key: String,duration: float=2.3):
	await t.settle()
	if not t.approach(key): return
	await t.wait(.2)
	t.check(t.game.local_player.aim_target()==key,"new_raycast_"+key,t.game.local_player.aim_target())
	t.key(KEY_E,true)
	await t.wait(duration)
	t.key(KEY_E,false)
	await t.wait(.12)
	if key.begins_with("supply_"):
		var g=t.game
		var item=g.state.loot[key]
		g.hud.backpack.sync_storage()
		g.request_action("container_transfer","take:%s:%s:1"%[key,item])
		g.hud.backpack.sync_storage()
		g.request_action("container_collect",key)
		if g.local_player.inventory.bag_open: g.request_action("container_close")
		g.hud.backpack.sync_storage()
		await t.settle()

func run(t):
	var g=t.game
	var p=g.local_player
	var navigation=g.nav_ready
	g.nav_ready=false
	g.state.warden=Vector3(0,0,-17)
	for key in ["medical_station","coffee","supply_6"]:
		t.approach(key,true)
	var pieces=0
	for sheet in g.world.layout.floors: pieces+=sheet.get_node("Details").get_child_count()
	t.check(g.world.layout.floors.size()==4 and pieces>=70,"four_fitted_floors",str(pieces))
	t.approach("power")
	g.request_action("repair_digit",str(g.state.sequence[0]))
	t.check(g.state.repair_step==0,"calibration_requires_physical_fuses")
	await hold(t,"supply_6")
	t.check(g.state.team_fuses==1,"equipment_room_fuse_collected")
	await t.screenshot("10-supply-room")
	await hold(t,"supply_9")
	t.check(g.state.team_fuses==2,"power_room_fuse_collected")
	g.request_action("container_collect","supply_9")
	g.request_action("container_transfer","take:supply_9:fuse:1")
	g.request_action("container_close")
	g.hud.backpack.sync_storage()
	t.check(g.state.team_fuses==2,"searched_box_cannot_duplicate_loot")
	var item=g.state.loot.supply_3
	var prior=p.supplies.get(item,0)
	await hold(t,"supply_3")
	t.check(p.supplies.get(item,0)==prior+1,"warehouse_inventory_awarded")
	await t.screenshot("11-maintenance-stores")
	# Exercise server item adjudication, including an empty-inventory request.
	p.supplies={"battery":1,"aid":1,"lure":1}
	p.battery=20
	g.request_action("use_supply","battery")
	t.check(p.battery>=64 and p.supplies.battery==0,"battery_use_and_consumption")
	await t.settle()
	g.request_action("use_supply","battery")
	t.check(p.battery<=65,"empty_battery_cannot_be_reused")
	p.exposure=55
	g.request_action("use_supply","aid")
	t.check(p.exposure==15 and p.supplies.aid==0,"aid_reduces_exposure_and_consumes_item")
	await t.settle()
	t.pose(Vector3(0,0,14),Vector3(4,1.4,14))
	g.request_action("use_supply","lure")
	t.check(g.state.noise_at>g.state.elapsed,"lure_has_escape_delay")
	await t.wait(3.3)
	t.check(g.state.noise_active and p.supplies.lure==0,"lure_starts_authoritative_noise")
	g.state.noise_active=false
	g.state.noise_until=0
	g.state.warden=Vector3(0,0,-17)
	t.approach("hide_supply")
	await t.wait(.2)
	t.check(p.aim_target()=="hide_supply","locker_interaction_reachable",p.aim_target())
	t.key(KEY_E,true)
	await t.wait(.15)
	t.key(KEY_E,false)
	await t.wait(1.45)
	t.check(p.hidden and not g.sees_player(p),"unseen_hiding_breaks_visual_detection")
	g.roster[98]={"name":"柜位测试员工","role":1}
	g._spawn_player(98)
	var other=g.players[98]
	other.position=p.position
	other.target_pos=p.position
	g._action(98,"extra","hide_supply")
	t.check(not other.hidden,"locker_occupancy_rejects_second_employee")
	other.queue_free()
	g.players.erase(98)
	g.roster.erase(98)
	var before=p.position
	Input.action_press("forward")
	await t.wait(.4)
	Input.action_release("forward")
	t.check(p.position.distance_to(before)<.05,"hiding_blocks_movement")
	await t.screenshot("12-hiding")
	t.key(KEY_E,true)
	await t.wait(.1)
	t.key(KEY_E,false)
	await t.wait(1.45)
	t.check(not p.hidden and g.state.hide_spots.is_empty(),"E_releases_hiding_and_occupancy")
	t.approach("emf")
	g.request_action("extra","emf")
	t.check(p.detector,"detector_pickup")
	await t.settle()
	var battery=p.battery
	g.request_action("scan")
	t.check(p.emf_until>0 and p.battery<=battery-5,"detector_scan_cost_and_cooldown")
	g.state.overheat=true
	await hold(t,"valve",2.9)
	t.check(not g.state.overheat and g.state.next_overheat>g.state.elapsed,"cooling_valve_repair")
	p.exposure=55
	await hold(t,"medical_station",2.9)
	t.check(p.exposure<10 and g.state.medical_uses==1,"public_medical_station_shared_charge")
	# Three different real recorder targets, including low desk placement.
	await hold(t,"tape_0",2.9)
	await hold(t,"tape_3",2.9)
	await t.screenshot("13-ward-recorder")
	await hold(t,"tape_4",2.9)
	t.check(g.state.tapes.size()==3 and g.state.rescued_tapes,"three_recordings_reward")
	t.check(g.state.clean_until>g.state.elapsed,"recordings_suppress_replay_pollution")
	t.approach("coffee")
	g.request_action("extra","coffee")
	t.check(p.coffee_until>g.state.elapsed and g.state.coffee_next>g.state.elapsed,"coffee_buff_and_machine_cooldown")
	# Restore ordinary gameplay for the original complete-round suite.
	g.state.noise_at=0
	g.state.noise_active=false
	g.state.next_overheat=g.state.elapsed+150
	g.state.clean_until=0
	g.state.warden=Vector3(0,0,-14)
	g.nav_ready=navigation
	p.exposure=0

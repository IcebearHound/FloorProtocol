extends RefCounted

func hold(t,key: String,position: Vector3,duration: float=2.3):
	t.pose(position,t.game.world.targets[key].position)
	await t.wait(.2)
	t.check(t.game.local_player.aim_target()==key,"new_raycast_"+key,t.game.local_player.aim_target())
	t.key(KEY_E,true)
	await t.wait(duration)
	t.key(KEY_E,false)
	await t.wait(.12)

func run(t):
	var g=t.game
	var p=g.local_player
	var navigation=g.nav_ready
	g.nav_ready=false
	g.state.warden=Vector3(0,0,-17)
	for point in [["medical",Vector2i(12,-25)],["breakroom",Vector2i(-8,28)],["supplies",Vector2i(12,28)]]:
		t.check(g.nav.get_point_path(Vector2i(0,25),point[1]).size()>0,"new_room_connected_"+point[0])
	t.check(g.world.library.instances.size()>=70,"library_models_instantiated",str(g.world.library.instances.size()))
	t.pose(Vector3(0,0,-4),Vector3(2.2,1.3,-4))
	g.request_action("door","door_power")
	await t.wait(.7)
	t.pose(Vector3(6.3,0,-5.55),g.world.targets.power.position)
	g.request_action("repair_digit",str(g.state.sequence[0]))
	t.check(g.state.repair_step==0,"calibration_requires_physical_fuses")
	await hold(t,"supply_6",Vector3(6.5,0,14.1))
	t.check(g.state.team_fuses==1,"equipment_room_fuse_collected")
	await t.screenshot("10-supply-room")
	await hold(t,"supply_9",Vector3(6.1,0,-3.1))
	t.check(g.state.team_fuses==2,"power_room_fuse_collected")
	await hold(t,"supply_9",Vector3(6.1,0,-3.1))
	t.check(g.state.team_fuses==2,"searched_box_cannot_duplicate_loot")
	var item=g.state.loot.supply_3
	await hold(t,"supply_3",Vector3(6.5,0,-12.8))
	t.check(p.supplies.get(item,0)==1,"medical_supply_inventory_awarded")
	await t.screenshot("11-medical-room")
	# Exercise server item adjudication, including an empty-inventory request.
	p.supplies={"battery":1,"aid":1,"lure":1}
	p.battery=20
	g.request_action("use_supply","battery")
	t.check(p.battery>=64 and p.supplies.battery==0,"battery_use_and_consumption")
	g.request_action("use_supply","battery")
	t.check(p.battery<=65,"empty_battery_cannot_be_reused")
	p.exposure=55
	g.request_action("use_supply","aid")
	t.check(p.exposure==15 and p.supplies.aid==0,"aid_reduces_exposure_and_consumes_item")
	t.pose(Vector3(0,0,1),Vector3(0,1.4,-4))
	g.request_action("use_supply","lure")
	t.check(g.state.noise_at>g.state.elapsed,"lure_has_escape_delay")
	await t.wait(3.3)
	t.check(g.state.noise_active and p.supplies.lure==0,"lure_starts_authoritative_noise")
	g.state.noise_active=false
	g.state.noise_until=0
	g.state.warden=Vector3(0,0,-17)
	t.pose(Vector3(3.15,0,13.2),g.world.targets.hide_supply.position)
	await t.wait(.2)
	t.check(p.aim_target()=="hide_supply","locker_interaction_reachable",p.aim_target())
	t.key(KEY_E,true)
	await t.wait(.15)
	t.key(KEY_E,false)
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
	t.check(not p.hidden and g.state.hide_spots.is_empty(),"E_releases_hiding_and_occupancy")
	t.pose(Vector3(8.6,0,10.2),g.world.targets.emf.position)
	g.request_action("extra","emf")
	t.check(p.detector,"detector_pickup")
	var battery=p.battery
	g.request_action("scan")
	t.check(p.emf_until>0 and p.battery<=battery-5,"detector_scan_cost_and_cooldown")
	g.state.overheat=true
	await hold(t,"valve",Vector3(4.9,0,-1.6),2.9)
	t.check(not g.state.overheat and g.state.next_overheat>g.state.elapsed,"cooling_valve_repair")
	p.exposure=55
	await hold(t,"medical_station",Vector3(9.1,0,-12.3),2.9)
	t.check(p.exposure<10 and g.state.medical_uses==1,"public_medical_station_shared_charge")
	# Three different real recorder targets, including low desk placement.
	await hold(t,"tape_0",Vector3(-7.95,0,8.1),2.9)
	await hold(t,"tape_3",Vector3(-5.6,0,14.65),2.9)
	await t.screenshot("13-break-room")
	await hold(t,"tape_4",Vector3(7.6,0,14.3),2.9)
	t.check(g.state.tapes.size()==3 and g.state.rescued_tapes,"three_recordings_reward")
	t.check(g.state.clean_until>g.state.elapsed,"recordings_suppress_replay_pollution")
	t.pose(Vector3(-8.7,0,14.2),g.world.targets.coffee.position)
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
	t.pose(Vector3(0,0,-4),g.world.targets.door_power.position)
	g.request_action("door","door_power")
	await t.wait(.7)

extends "res://dev/qa_story_persistence.gd"
## D4 prerequisites are fixtures. UI buttons, live viewports, host control and
## Internet rejection are real interactions; this is not a campaign completion.
func find_button(node: Node,text: String) -> Button:
	if node is Button and node.text==text: return node
	for child in node.get_children():
		var found=find_button(child,text)
		if found: return found
	return null
func press(text: String):
	var button=find_button(c.panel_body,text)
	check(is_instance_valid(button),"actual phone button exists: "+text)
	if button: button.pressed.emit(); await frames(3)
func phone_reset():
	var s=c.phone_power.ensure(1); s.level=60; s.cellular_seconds=0; s.settings.wifi=true; s.settings.airplane=false
	p.global_position=c.Layout.spawn(c,1); p.target_pos=p.position; publish()
func robot_tick(count=1,motion=Vector3.ZERO):
	for i in count:
		c.model.data.total_time+=1.0/60; c.spiderbot.submit(1,motion); c.spiderbot.tick(1.0/60)
		publish(); await physics_frame
func settle_robot_link(ticks: int):
	var bot=c.spiderbot
	var granted=bot.controls(1)
	var focused=game.pointer.focused
	await robot_tick(ticks)
	if not bot.controls(1) or not bot.connected(1):
		print("LOCAL_DEVICE_JOIN peer=",game.multiplayer.get_unique_id()," granted=",granted,
			" focus=",focused,"->",game.pointer.focused," viewing=",bot.viewing()," link=",bot.local_link(1),
			" usable=",bot.usable(1)," sessions=",bot.sessions.keys()," connected=",bot.connected(1))
func monitor_open():
	c.handbook.phone.open("terminal",false); await frames(2)
	var linked=c.handbook.phone.device_online("monitor")
	if not linked: check(find_button(c.panel_body,"打开实时画面")==null,"a broken link never promises a live feed")
	await press("打开实时画面" if linked else "检查连接")
	c.update_cameras(); await frames(2)
func disconnected(label: String,mode: String):
	phone_reset(); c.spiderbot.release(0)
	c.request("spider","connect",""); await settle_robot_link(1)
	check(c.spiderbot.controls(1),label+": live local session exists before loss")
	var s=c.phone_power.ensure(1)
	if mode=="wifi": s.settings.wifi=false
	elif mode=="airplane": s.settings.airplane=true
	elif mode=="empty": s.level=0
	elif mode=="range": p.global_position=c.spiderbot.actor.global_position+Vector3.UP*(c.spiderbot.Rules.RANGE+1); p.target_pos=p.position
	publish(); await robot_tick()
	check(not c.spiderbot.sessions.has(1) and c.spiderbot.input_vector==Vector3.ZERO,label+": loss revokes existing controls and clears held input")
	c.request("spider","connect","")
	check(not c.spiderbot.sessions.has(1) and not c.spiderbot.controls(1),label+": host denies local robot connection")
	c.spiderbot.input_vector=Vector3.ZERO; c.spiderbot.submit(1,Vector3.ONE)
	check(c.spiderbot.input_vector==Vector3.ZERO,label+": unauthorized motion cannot reach chassis")
	c.handbook.phone.open("spiderbot",false); await robot_tick()
	check(c.handbook.page!="spiderbot" or c.spiderbot.viewport.render_target_update_mode!=SubViewport.UPDATE_ALWAYS,label+": phone does not show a live robot feed")
	if mode=="empty":
		c.handbook.phone.open("monitor",false); await frames(2); c.update_cameras()
	else: await monitor_open()
	check(not c.handbook.phone.device_online("monitor") and (not c.optical_views.has(c.channel) or c.optical_views[c.channel].render_target_update_mode!=SubViewport.UPDATE_ALWAYS),label+": actual monitor is disconnected")
func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output="res://qa"
	DirAccess.make_dir_recursive_absolute(output)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-story-local-devices-settings.cfg"; root.add_child(game)
	# Leave the real startup HUD running through game and campaign bootstrap.
	await frames(15); c=game.campaign
	check(game.hud.is_processing(),"startup HUD processes before campaign without a QA freeze")
	check(c.vitals.target(null)==null,"first-frame unbound vitals target safely returns null")
	c.model.save_path="user://qa-story-local-devices.json"; c.model.begin_five_day(26141003); c.model.save_game()
	await game.campaign_loading.begin(true); await frames(15)
	check(game.hud.is_processing() and c.vitals.target(game.local_player)==null,"startup campaign HUD and no-patient vitals remain live")
	game.set_process(false); game.set_physics_process(false); c.set_process(false); c.social.set_process(false)
	p=game.local_player; p.set_physics_process(false); root.gui_disable_input=true
	# Closing settings or marking a lens rechecks focus. The hidden QA window
	# cannot own desktop focus, so model it separately from the robot link.
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.setup(game)
	await fixture("D4-02"); var f=c.model.data.five_day; var prep=f.world.preparation
	for task in ["route","order","pickup","cameras","power"]: f.done[task]=true
	f.history=["D1-01","D2-01","D3-01","D4-01"]
	f.branches.network_repaired=true; f.branches.backup_charged=true; f.items.portable_power=true
	prep.stock_received=true; prep.backup_connected=true; prep.backup_seconds=600.0
	f.local_order={"status":"received","fulfillment":"community_stock"}
	c.model.data.power=0; c.model.data.flags.terminal_unlocked=true
	c.model.data.cameras["room0"]={"battery":120.0,"online":true,"installed_at":0.0,"yaw":0.0}
	var robot=c.model.data.spiderbot; robot.owned=true; robot.paired=true; robot.packed=false; robot.battery=90
	robot.house="HouseA"; robot.layout_revision=c.spiderbot.Rules.initial().get("layout_revision","huaiyin-v6")
	var bot=c.spiderbot.actor; bot.position=c.spiderbot.dock(); bot.rotation.y=-PI/2; bot.safe=bot.global_position; bot.ready_to_restore=false
	robot.position=[bot.position.x,bot.position.y,bot.position.z]; robot.yaw=bot.rotation.y
	c.phone_power.peers.clear(); phone_reset(); c.channel="room0"
	c.handbook.phone.lock.load_profile(); c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true
	check(not c.phone_power.mains(c.public) and c.model.data.power==0 and c.phone_power.cellular_remaining()==0,"D4 fixture has no mains and no mobile data package")
	check(c.phone_power.household_link() and not c.phone_power.online(),"backup-powered repaired House network links devices while Internet stays offline")
	await monitor_open()
	check(c.handbook.page=="monitor" and is_instance_valid(c.camera_feed) and c.camera_feed.is_visible_in_tree(),"family button opens actual monitor and visible optical feed")
	check(c.optical_views.room0.render_target_update_mode==SubViewport.UPDATE_ALWAYS and c.optical_views.room0.world_3d==game.get_world_3d(),"monitor uses real world optical viewport under portable backup")
	c.handbook.phone.open("terminal",false); await frames(2); await press("查看设备")
	check(c.handbook.page=="spiderbot" and c.handbook.phone.device_online("spiderbot"),"family device button opens locally linked SpiderBot page")
	var console=c.spiderbot.console
	var connect=console.buttons.get("connect") if is_instance_valid(console) else null
	var reachable=is_instance_valid(connect) and connect.is_visible_in_tree() and not connect.disabled
	check(reachable,"real SpiderBot connect control is present")
	if reachable: connect.pressed.emit()
	await settle_robot_link(3)
	check(c.spiderbot.controls(1) and c.spiderbot.connected(1),"phone control connects through authoritative robot request")
	check(is_instance_valid(c.spiderbot.viewport) and c.spiderbot.viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS and c.spiderbot.viewport.world_3d==game.get_world_3d(),"SpiderBot live optical viewport does not require Internet or mains")
	var yaw=bot.rotation.y; await robot_tick(8,Vector3(0,0,1))
	check(absf(angle_difference(yaw,bot.rotation.y))>.1,"authorized local direction input steers the physical chassis")
	var position=bot.position; await robot_tick(15,Vector3(0,-1,0))
	check(Vector2(bot.position.x-position.x,bot.position.z-position.z).length()>.12,"authorized local direction input drives the physical chassis")
	c.spiderbot.release(0); phone_reset()
	var funds=c.social.cents(); var count=int(c.model.data.supplies.get("bread",0)); var orders=c.model.data.get("phone_orders",[]).size()
	c.request("phone_buy","bread"); check(int(c.model.data.supplies.get("bread",0))==count and c.social.cents()==funds and c.model.data.get("phone_orders",[]).size()==orders,"local household network cannot bypass Internet shopping guard")
	c.social.error=""; c.social.perform(1,"friend","invalid-code")
	check(c.social.error.contains("需要联网"),"local device link cannot bypass social Internet guard")
	# A paid SIM top-up uses carrier service, not the household ISP.
	# With no carrier neither a data grant nor a debit is possible.
	c.phone_power.ensure(1).settings.airplane=true; publish()
	c.social.perform(1,"pack","2")
	check(not c.phone_power.voice_online() and c.phone_power.cellular_remaining()==0 and c.social.cents()==funds,"no charge or plan without carrier service")
	phone_reset()
	check(c.phone_power.household_link() and not c.phone_power.online() and c.phone_power.voice_online(),"the local network and SIM are distinct services")
	c.social.perform(1,"pack","2")
	check(c.phone_power.cellular_remaining()==120 and c.social.cents()==funds-100 and not c.phone_power.wifi_online(),"a two-minute carrier plan costs exactly one yuan and does not restore the ISP")
	for test in [["Wi-Fi disabled","wifi"],["airplane mode","airplane"],["zero phone battery","empty"],["outside 60m device range","range"]]: await disconnected(test[0],test[1])
	phone_reset(); prep.backup_seconds=0; publish(); await monitor_open()
	check(not c.phone_power.household_link() and c.optical_views.room0.render_target_update_mode!=SubViewport.UPDATE_ALWAYS,"exhausted portable backup stops real household monitor")
	check(c.spiderbot.local_link(),"robot direct local link still uses its own battery when router backup is exhausted")
	prep.backup_seconds=600; f.branches.network_repaired=false; publish(); await monitor_open()
	check(not c.phone_power.household_link() and not c.handbook.phone.device_online("monitor"),"unrepaired House wiring cannot expose household monitor")
	f.branches.network_repaired=true; phone_reset(); await monitor_open()
	check(c.optical_views.room0.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"restoring valid local conditions recovers actual monitor feed")
	check(c.model.valid(c.model.data),"D4 devices and radio settings remain save-valid")
	FileAccess.open(output.path_join("persistence-local-devices.json"),FileAccess.WRITE).store_string(JSON.stringify({"scope":"D4 prerequisite fixture; actual phone controls, real optical viewports, physical SpiderBot drive, host rejection and live startup HUD; not full campaign","checks":checks,"failures":failures},"\t"))
	print("STORY_LOCAL_DEVICES checks=",checks.size()," failures=",failures.size())
	# Exit with the restored live monitor open. GameShutdown retires the
	# optical views and syncs the renderer before releasing shared materials.
	if failures.is_empty():
		game.request_quit()
		return
	# A normal game exit returns zero. Preserve the fixture's failure status.
	game.return_menu()
	await game.campaign_loading.drain_requests()
	await frames()
	quit(1)

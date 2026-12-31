extends "res://dev/qa_story_home_return.gd"
## D4-night preparation is an explicit fixture; E/左键 operate real targets.
var power
var surveillance
func aim_target(key: String):
	var direction=c.targets[key].global_position-p.camera.global_position
	p.yaw=atan2(-direction.x,-direction.z); p.pitch=atan2(direction.y,Vector2(direction.x,direction.z).length())
	p.rotation.y=p.yaw; p.camera.rotation.x=p.pitch; c.aim_frame=-1
func key(code: int):
	for pressed in [true,false]:
		game._input(preload("res://dev/pointer_phone_input.gd").field_event(code,pressed))
func approach_dock() -> bool:
	var target=c.targets.charger_3
	for i in 32:
		var angle=TAU*i/32; var at=target.global_position+Vector3(cos(angle)*1.1,-.94,sin(angle)*1.1)
		p.global_position=at; p.target_pos=p.position; await frames()
		if c.Reach.accessible(p,target,2.4) and not p.test_move(p.global_transform,Vector3(.01,0,0)):
			aim_target("charger_3")
			if c.aim()=="charger_3": return true
	return false
func advance(seconds: float):
	for i in int(round(seconds*10)):
		c.model.data.total_time+=.1; power.advance(1,.1); surveillance.tick(.1); publish()
		if i%20==0: await frames(1)
	power.world._process(.1); await frames()
func shot(name: String):
	c.aim_frame=-1
	c.update_interaction_prompt()
	c.icon_hints._process(.016)
	if DisplayServer.get_name()=="headless": return
	await frames(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(output.path_join(name+".webp"),true,.95)

func run():
	root.unfocusable=true
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output="res://qa"
	DirAccess.make_dir_recursive_absolute(output)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-story-backup-charging-settings.cfg"; root.add_child(game); await frames()
	c=game.campaign; c.model.save_path="user://qa-story-backup-charging.json"
	c.model.begin_five_day(26141003); c.model.save_game(); await game.campaign_loading.begin(true)
	game.set_process(false); game.set_physics_process(false); game.set_process_input(false); game.set_process_unhandled_input(false)
	c.set_process(false); c.social.set_process(false); game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	p=game.local_player; p.set_physics_process(false); p.set_process_input(false); p.set_process_unhandled_input(false); root.gui_disable_input=true
	await fixture("D4-04"); var f=c.model.data.five_day; var prep=f.world.preparation
	f.branches.network_repaired=true; f.branches.backup_charged=true; f.items.portable_power=true
	prep.backup_connected=true; prep.backup_seconds=600.0; c.model.data.power=0
	c.model.data.cameras["entry"]={"battery":120.0,"online":true,"installed_at":0.0,"yaw":0.0}
	c.model.data.cameras["room0"]={"battery":120.0,"online":true,"installed_at":0.0,"yaw":0.0}
	power=c.phone_power; power.peers.clear(); var phone=power.ensure(1); phone.level=0; phone.cellular_seconds=0; phone.settings.wifi=true; phone.settings.airplane=false
	publish(); power._process(0); power.set_process(false); surveillance=c.five_day.preparation.surveillance
	check(not power.mains(c.public) and power.chargers_powered(c.public),"night outage has no mains but connected finite backup powers real charging pads")
	check(power.world.docks.size()==4,"original four physical charging pads exist")
	check(await approach_dock(),"collision-free standing position and real view ray reach ground-floor charger")
	check(c.actions.collect("charger_3",true).any(func(option):return option.action=="phone_dock"),"physical charging pad exposes ordinary E dock action")
	ordinary_e(); await frames(3)
	check(phone.source=="charger_3" and phone.level==0,"ordinary E assigns depleted phone to actual backup-powered charging pad")
	var before=prep.backup_seconds; await advance(40)
	check(is_equal_approx(phone.level,40*power.WIRELESS_RATE) and phone.level>0,"production dock advance charges dead phone at actual eight-game-hour rate")
	check(is_equal_approx(prep.backup_seconds,before-40*(.3+.08*2+.08)),"finite backup loses exact router, two-camera and one-charging-phone load")
	check(power.world.docks.charger_3.label.text=="充电中" and power.world.props.has(1),"physical charging label and handset prop show real active charging")
	check(power.household_link() and not power.online() and power.cellular_remaining()==0,"recovered phone gets only night household LAN without purchased cellular Internet")
	var by_pad=p.global_position
	p.global_position+=Vector3(500,0,0)
	check(power.household_link() and not power.can_operate(1) and not power.can_pickup(),"walking away neither takes the handset off its home LAN nor grants remote control")
	p.global_position=by_pad
	var funds=c.social.cents(); var orders=c.model.data.get("phone_orders",[]).size(); c.request("phone_buy","bread")
	check(c.social.cents()==funds and c.model.data.get("phone_orders",[]).size()==orders,"backup charger and LAN cannot unlock Internet shopping")
	prep.care_camera_paused=true; publish(); before=prep.backup_seconds; var level=phone.level; await advance(10)
	check(is_equal_approx(prep.backup_seconds,before-.08*10) and is_equal_approx(phone.level,level+10*power.WIRELESS_RATE),"pausing cameras preserves monitor load while charging phone still consumes backup energy")
	await shot("reserve")
	check(is_instance_valid(c.icon_hints.meter) and c.icon_hints.meter.available,"docked phone presents its quick-charge limit and energy cost")
	before=prep.backup_seconds; level=phone.level
	power.perform(1,"rapid_on","charger_1")
	check(not phone.get("rapid",false),"a different charger cannot spend house energy")
	key(MOUSE_BUTTON_LEFT); await advance(2)
	await shot("boost")
	check(phone.get("rapid",false) and is_equal_approx(phone.level,level+power.RAPID_RATE*2) and c.icon_hints.meter.rapid,"左键 at the live handset engages the regulator and advances its gauge")
	check(is_equal_approx(prep.backup_seconds,before-.08*2-power.RAPID_RATE*2*power.RAPID_PRICE),"only actual delivered energy plus idle pad load is spent")
	level=phone.level; key(MOUSE_BUTTON_LEFT); await advance(1)
	check(not phone.get("rapid",false) and is_equal_approx(phone.level,level+power.WIRELESS_RATE),"a second 左键 releases the circuit without picking up the phone")
	key(MOUSE_BUTTON_LEFT); await advance(1)
	ordinary_e(); await frames(2); power.world._process(.1)
	check(not phone.get("rapid",false),"pickup opens the rapid circuit immediately")
	check(phone.source=="" and power.world.docks.charger_3.label.text=="无线充电","ordinary E takes phone off pad and restores available-pad label")
	before=prep.backup_seconds; await advance(10)
	check(is_equal_approx(prep.backup_seconds,before),"paused cameras plus no docked phones consume no backup energy")
	prep.care_camera_paused=false; publish(); ordinary_e(); await frames()
	check(phone.source=="charger_3","ordinary E can dock phone again after pickup")
	var saved_level=phone.level; var saved_energy=prep.backup_seconds
	await reload_state("backup charging")
	f=c.model.data.five_day; prep=f.world.preparation; phone=power.state(1)
	check(is_equal_approx(phone.level,saved_level) and is_equal_approx(prep.backup_seconds,saved_energy),"disk restore retains earned phone charge and exact finite backup energy")
	check(phone.source=="","restore clears unattended physical docking assignment while retaining earned charge")
	check(await approach_dock(),"restored player can reach real pad again"); ordinary_e(); await frames()
	check(phone.source=="charger_3","restored phone resumes charging only through real E interaction")
	key(MOUSE_BUTTON_LEFT); await advance(.5)
	check(phone.get("rapid",false),"a restored device can be switched back to rapid")
	# A retry replaces the profile dictionary while retaining the peer id.
	# Simulate that bind independently of the cold-load check above.
	var rebound=phone.duplicate(true)
	c.model.data.phone_profiles[c.member_tokens[1]]=rebound
	phone=power.ensure(1)
	check(is_same(phone,rebound) and phone.source=="charger_3" and not phone.get("rapid",false),"checkpoint rebind keeps the pad but disarms the live regulator")
	key(MOUSE_BUTTON_LEFT)
	check(phone.get("rapid",false),"the rebound profile accepts a deliberate local reactivation")
	before=prep.backup_seconds; level=phone.level
	p.traversing=true
	power.advance(1,.15)
	power.perform(1,"rapid_on","charger_3")
	power.perform(1,"pickup","")
	check(phone.source=="charger_3" and not phone.get("rapid",false) and level==phone.level and before==prep.backup_seconds,"a traversal cuts the regulator and cannot remotely reactivate or collect")
	p.traversing=false
	key(MOUSE_BUTTON_LEFT)
	check(phone.get("rapid",false),"returning to the same position permits a fresh boost")
	p.global_position+=Vector3(4,0,0); p.target_pos=p.position; await advance(1)
	check(phone.source=="charger_3" and not phone.get("rapid",false),"walking away leaves the physical handset behind but releases rapid power")
	power.perform(1,"rapid_on","charger_3")
	check(not phone.get("rapid",false),"a remote reactivation is denied")
	check(await approach_dock(),"player returns to actual pad after walking away")
	key(MOUSE_BUTTON_LEFT)
	for i in 120:
		if not phone.get("rapid",false): break
		await advance(.1)
	check(is_equal_approx(phone.level,power.RAPID_LIMIT) and not phone.get("rapid",false),"the regulator stops exactly at its cut-off")
	await shot("stop")
	check(is_instance_valid(c.icon_hints.meter) and not c.icon_hints.meter.available,"no useless boost action above the cut-off")
	ordinary_e(); await frames(3)
	prep.backup_seconds=0; publish(); ordinary_e(); await frames(); power.world._process(.1)
	check(phone.source=="" and not power.chargers_powered(c.public) and power.world.docks.charger_3.label.text=="已断电","empty backup rejects ordinary E docking and marks physical pad unpowered")
	prep.backup_seconds=100; prep.backup_connected=false; publish(); ordinary_e(); await frames()
	check(phone.source=="" and not power.chargers_powered(c.public),"disconnected backup cannot charge despite remaining stored energy")
	# Supply mutations establish finite refill input; actual 左键 at pantry consumes it.
	prep.backup_connected=true; prep.backup_seconds=100; c.model.data.supplies["battery"]=2; publish()
	await at("pantry"); aim_target("pantry"); check(c.aim()=="pantry","real pantry ray reaches backup refill interaction")
	key(MOUSE_BUTTON_LEFT); await frames(3)
	check(is_equal_approx(prep.backup_seconds,700) and int(c.model.data.supplies.battery)==1,"actual pantry 左键 consumes one battery and adds exactly 600 backup units")
	key(MOUSE_BUTTON_LEFT); await frames(3)
	check(is_equal_approx(prep.backup_seconds,1200) and int(c.model.data.supplies.battery)==0,"second real 左键 refill caps energy at 1200 and consumes last battery")
	key(MOUSE_BUTTON_LEFT); await frames(3)
	check(is_equal_approx(prep.backup_seconds,1200) and int(c.model.data.supplies.battery)==0,"full reserve rejects extra refill without creating energy or inventory")
	prep.backup_seconds=100; publish(); key(MOUSE_BUTTON_LEFT); await frames(3)
	check(is_equal_approx(prep.backup_seconds,100) and int(c.model.data.supplies.battery)==0,"empty battery inventory cannot refill finite backup")
	check(await approach_dock(),"player returns from pantry to charging pad"); prep.backup_seconds=.02; publish(); ordinary_e(); await frames(); await advance(1)
	check(prep.backup_seconds==0 and phone.source=="charger_3" and not power.chargers_powered(c.public),"an exhausted pad cannot charge but still holds the phone")
	level=phone.level; await advance(1.)
	check(phone.level<=level,"no free charge during an outage")
	ordinary_e(); await frames()
	check(phone.source=="","physical retrieval works even when the reserve is empty")
	check(not power.online() and not power.household_link(),"exhausted backup grants neither household LAN nor Internet")
	check(c.model.valid(c.model.data),"earned charge, finite energy and battery stock remain save-valid")
	FileAccess.open(output.path_join("persistence-backup-charging.json"),FileAccess.WRITE).store_string(JSON.stringify({"scope":"D4-night prerequisite fixture; physical E charging pad, real 左键 pantry refill, production charging/load advance and disk restore; not campaign completion","checks":checks,"failures":failures},"\t"))
	print("STORY_BACKUP_CHARGING checks=",checks.size()," failures=",failures.size())
	c.stop(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

extends "res://dev/qa_economy_phone.gd"
## Reuse the handset/PIN and the actual ride, ground and camera handlers.
## Use an isolated campaign profile, as for qa_flight_deck.
const Registry=preload("res://scripts/campaign/watch_round.gd")
const Bay=preload("res://scripts/campaign/fleet_load.gd")
const Drive=Registry.Power
var screen

func stand(at: Vector3,yaw: float,pitch: float):
	p.global_position=at; p.target_pos=at; p.last_safe=at; p.velocity=Vector3.ZERO
	p.yaw=yaw; p.target_yaw=yaw; p.face_yaw(yaw); p.pitch=pitch

func button_on_deck(id: String) -> bool:
	var b=screen.hud.find_child(id,true,false) if is_instance_valid(screen.hud) else null
	if not check(b is Button and b.is_visible_in_tree() and not b.disabled,"deck control "+id): return false
	b.pressed.emit()
	await step(18)
	return true

func put_away():
	c.close_panel(); c.actions.finish(true); game.ui_block=false; game.pointer.engaged=true
	await step(32)

func deck():
	handset.open("drone",false)
	await step(9)
	if not await ready_phone(): return false
	if not check(is_instance_valid(screen.hud) and handset.app_title("drone")=="载具与设备","one device app after unlock"): return false
	for name in ["drone","spiderbot","motorcycle","board"]:
		if not check(screen.hud.buttons.has("Fleet_"+name),"selector: "+name): return false
	return true

func cargo_checkpoint(key: String):
	var state=c.State.new()
	var path="user://fleet-checkpoint.json"
	if not check(c.model.save_game(path) and state.load_game(path),"real save and reload while loaded"): return
	check(Bay.hold(state.data,key)==Bay.hold(c.model.data,key) and Bay.revision(state.data)==Bay.revision(c.model.data),"saved custody and revision: "+key)
	for unit in c.model.data.watch_round:
		var before=c.model.data.watch_round[unit]
		var after=state.data.watch_round.get(unit,{})
		var motor=Registry.kind(unit)=="motorcycle"
		if not check(after.has("fuel" if motor else "charge") and is_equal_approx(Drive.level(before,motor),Drive.level(after,motor)),"saved gauge: "+unit): return
		check(after.park.size()==4 and Registry.decode(after.park).distance_to(Registry.decode(before.park))<.005 and is_equal_approx(float(after.park[3]),float(before.park[3])),"saved parking: "+unit)

func board_route():
	var d=c.model.data
	var v=c.rides.vehicles.board
	var row=d.watch_round.board
	var bag=d.physical_items.bags[c.member_tokens[1]]
	var before=int(bag.water)
	check(Drive.bay(v.frame.origin-c.ORIGIN)==0 and v.frame.basis.z.z<-.99,"default in garage facing shutter")
	var service=c.rides.service
	check(service.open_bays(c.rides)==[true,false],"one starter board exposes only one coil")
	var cradle=c.map.get_node("Buildings/HouseA/Gameplay/Dock")
	check(not cradle.visible and c.targets.spider_dock.collision_layer==0 and cradle.get_node("Base/Collision").collision_layer==0,"no robot hardware or invisible obstacles before delivery")
	if is_instance_valid(service.station):
		check(service.station.slots[0].root.visible and not service.station.slots[1].root.visible,"spare plate, guides and readout are stowed together")
	var old=d.five_day.world.get("preparation")
	var isolated=d.home_tasks.get("isolated")
	d.home_tasks.isolated=true
	var prep=d.five_day.world.get("preparation",{}).duplicate(true)
	d.five_day.world.preparation=prep
	prep.backup_connected=false; row.charge=35.
	await step(26)
	check(row.charge==35.,"blackout stops parked charge")
	prep.backup_connected=true; prep.backup_seconds=600.
	await step(60)
	check(row.charge>35. and row.charge<36. and prep.backup_seconds<600.,"garage induction draws from backup")
	if old==null: d.five_day.world.erase("preparation")
	else: d.five_day.world.preparation=old
	if isolated==null: d.home_tasks.erase("isolated")
	else: d.home_tasks.isolated=isolated
	stand(v.frame.origin+Vector3(1.22,.04,0),PI*.5,0.); c.sync_state()
	await step(5)
	check(c.rides.nearest(p,true)!=v and "平衡车" not in c.rides.hint(p),"no boarding chip when looking over a nearby board")
	stand(v.frame.origin+Vector3(1.22,.04,0),PI*.5,-.78); c.sync_state()
	await step(5)
	check(c.rides.nearest(p,true)==v and "上车" in c.rides.hint(p),"looking at the deck restores E")
	await step(10)
	if not await deck() or not await button_on_deck("Fleet_board"): return
	check(screen.hud.info.key=="board" and screen.hud.info.near and screen.hud.info.energy<100.,"plate reads the physical vehicle")
	await photo("board-coil")
	if not await button_on_deck("RideView"): return
	check(screen.stream and screen.camera.is_current() and not root.disable_3d,"single live vehicle camera")
	if not await button_on_deck("Back"): return
	check(not screen.stream and screen.camera==null and p.camera.is_current(),"camera ownership restored")
	if not await button_on_deck("FleetCargo"): return
	var version=Bay.revision(d)
	if not await button_on_deck("Freight_load_water"): return
	c.request("fleet","board","load:water:"+str(version))
	c.request("fleet","board","load:sealed_file:"+str(Bay.revision(d)))
	c.request("fleet","board","load:defibrillator:"+str(Bay.revision(d)))
	check(bag.water==before-1 and Bay.hold(d,"board").size()==1 and screen.hud.info.mass==550,"real debit; no stale, quest or overweight cargo")
	await photo("freight")
	cargo_checkpoint("board")
	if not await button_on_deck("Freight_take_water"): return
	check(bag.water==before and Bay.hold(d,"board").is_empty(),"unload once")
	if not await button_on_deck("Dismiss"): return
	if not await button_on_deck("RideFind"): return
	check(v.locate_until>d.total_time,"remote locator")
	if not await button_on_deck("RideMount"): return
	check(v.seats[0]==1 and not c.panel.visible,"mount next to charging bay closes phone")
	var beside=c.ORIGIN+Drive.PAD+Vector3.BACK*.78
	v.relocate(Transform3D(Basis(Vector3.UP,PI-.18),beside))
	v.meters=13.; v.clean=false
	var unplugged=row.charge
	await step(18)
	check(v.frame.origin.distance_to(beside)<.03 and row.charge==unplugged,"a stationary rider keeps control inside capture range")
	c.request("ride_park",v.key,str(v.generation))
	await step(15)
	if not check(v.seats[0]==0,"parked before recovery"): return
	check(Drive.coupled(v.frame.origin-c.ORIGIN)==0 and v.frame.basis.z.z<-.999 and row.charge>unplugged,"dismount pulls the board squarely onto the live coil")
	check(Drive.coupled(Registry.decode(row.park))==0 and v.meters==13. and not v.clean,"save the aligned pose without crediting a new trip")
	var street=c.rides.road.candidate(false,c.ORIGIN+Drive.OLD_BOARD,0.,c.rides.road.except(v))
	if not check(street.origin.is_finite(),"old spawn is still usable as pavement"): return
	v.relocate(street); row.charge=0.; v.powered=false
	stand(c.ORIGIN+Vector3(-13.5,.17,-9.8),PI,0.)
	c.sync_state(); await step(12)
	check(row.charge==0.,"driveway cannot wirelessly charge")
	if not await deck() or not await button_on_deck("Fleet_board") or not await button_on_deck("RideRecall"): return
	check(Drive.bay(v.frame.origin-c.ORIGIN)>=0 and row.charge<1.,"flat board recovered, no refill by recall")
	await put_away()

func pump_route():
	var d=c.model.data
	c.social.account(1).cents=900000
	c.request("ride_order","motorcycle","buy:6899:1")
	if not check(c.rides.vehicles.has("motorcycle"),"actual motorcycle order"): return
	var v=c.rides.vehicles.motorcycle
	var row=d.watch_round.motorcycle
	var service=c.rides.service
	c.request("ride_order",v.key,"tow")
	check(not service.in_lane(c,v) and row.fuel==Drive.TANK,"tow cannot be used as powered fast travel")
	row.fuel=0.; v.powered=false; c.sync_state()
	if not await deck() or not await button_on_deck("Fleet_motorcycle"): return
	check(screen.hud.buttons.has("RideRecall") and screen.hud.buttons.has("RideTow"),"a dry bike can return home or be towed to 02")
	if not await button_on_deck("RideTow"): return
	check(service.in_lane(c,v) and row.fuel==0.,"empty tow ends beside 02 without fuel")
	await put_away()
	var cap=v.frame*Drive.CAP
	c.request("ride_fuel",v.key,"hold:"+str(v.generation))
	check(service.session.is_empty(),"reject remote pumping")
	stand(Vector3(cap.x-1.,v.frame.origin.y+.04,cap.z),-PI*.5,-.56)
	await step(20)
	if not check(c.rides.nearest(p)==v and service.can_fill(c.rides,p,v),"walk-up line of sight at 02"): return
	Input.action_press("rules"); key(KEY_R); await step(20)
	check(service.busy(v.key) and row.fuel==0.,"hose in flight, valve closed")
	var meter=service.meter(c,p)
	check(meter.get("progress",-1.)==0. and meter.get("key","")=="R","lifting the gun does not advance the tank ring")
	Input.action_release("rules"); key(KEY_R,false); await step(58)
	check(service.session.is_empty() and row.fuel==0.,"early release stows without filling")
	Input.action_press("rules"); key(KEY_R); await step(98)
	check(service.busy(v.key) and row.fuel>0. and row.fuel<2.,"fuel only while connected")
	check(is_equal_approx(service.meter(c,p).get("progress",-1.),row.fuel/Drive.TANK),"hold ring reads actual litres")
	c.update_interaction_prompt()
	check(c.interaction_indicator.current.get("source")=="ride_fuel" and c.interaction_indicator.card_layout=="short_side","one unobstructed progress card beside the tank")
	if DisplayServer.get_name()!="headless":
		check(service.pump.reach>.95 and service.pump.cap.visible and service.grip(1)==service.pump.handle,"real gun and hand target")
		await photo("pump")
	var at=v.frame.origin
	c.request("ride_mount",v.key,str(v.generation)); c.request("ride_order",v.key,"recall")
	check(v.seats[0]==0 and v.frame.origin==at,"no riding or recalling with hose attached")
	Input.action_release("rules"); key(KEY_R,false)
	var partial=row.fuel
	await step(66)
	check(service.session.is_empty() and row.fuel==partial and service.meter(c,p).is_empty(),"partial amount persists after return and meter clears")
	cargo_checkpoint(v.key)
	Input.action_press("rules"); key(KEY_R); await step(550)
	Input.action_release("rules"); key(KEY_R,false); await step(15)
	check(service.session.is_empty() and row.fuel==Drive.TANK and v.powered,"automatic stop and gun return")
	stand(c.ORIGIN+Vector3(-13.5,.17,-9.8),PI,0.)
	if not await deck() or not await button_on_deck("Fleet_motorcycle") or not await button_on_deck("RideRecall"): return
	check(v.frame.origin.distance_to(c.ORIGIN+Registry.INFO.motorcycle.bay)<.2 and row.fuel==Drive.TANK,"motorcycle returns to driveway")
	await put_away()

func robot_route():
	var d=c.model.data
	var bot=c.spiderbot
	var dog=d.spiderbot
	var bag=d.physical_items.bags[c.member_tokens[1]]
	var before=bag.sandwich
	dog.owned=true; dog.paired=true; dog.packed=false; dog.battery=67.
	var start=Vector3(-13.5,.17,-9.8)
	bot.actor.position=start; bot.actor.rotation.y=PI; bot.actor.velocity=Vector3.ZERO; bot.actor.safe=bot.actor.global_position
	dog.position=[start.x,start.y,start.z]; dog.yaw=PI
	stand(c.ORIGIN+start+Vector3(1.21,.02,0),PI*.5,-.7)
	c.sync_state(); await step(26)
	var cradle=c.map.get_node("Buildings/HouseA/Gameplay/Dock")
	check(cradle.visible and c.targets.spider_dock.collision_layer!=0 and cradle.get_node("Base/Collision").collision_layer!=0,"robot delivery opens the single physical dock and its target")
	if not await deck() or not await button_on_deck("Fleet_spiderbot") or not await button_on_deck("FleetCargo"): return
	if not await button_on_deck("Freight_load_sandwich"): return
	check(bag.sandwich==before-1 and Bay.hold(d,"spiderbot").size()==1,"real package on carrier")
	if not await button_on_deck("Dismiss") or not await button_on_deck("RobotConnect"): return
	if not check(bot.controls(1) and bot.console.live and "kg" in bot.console.cargo_text and bot.console.buttons.lamp.visible,"pilot sees cargo and controls"): return
	bot.transact(1,"jump","")
	check(bot.actor.jump_buffer>0.,"jump queued for the next drive tick")
	var phone=c.phone_power.ensure(1)
	phone.settings.wifi=false
	bot.mix_inputs()
	check(bot.actor.jump_buffer==0. and dog.operator==0 and bot.sessions.is_empty(),"losing the last pilot cancels the jump before it can move the cargo")
	phone.settings.wifi=true
	bot.transact(1,"connect","")
	await step(8)
	key(KEY_W,true,true); await step(35); key(KEY_W,false,true); await step(14)
	check(dog.battery<67. and bot.actor.position.distance_to(start)>.25,"loaded travel drains battery")
	await photo("robot")
	var cargo=c.panel_body.find_child("SpiderFreight",true,false)
	if not check(cargo is Button and cargo.is_visible_in_tree(),"return to manifest from pilot"): return
	cargo.pressed.emit(); await step(26)
	if not await button_on_deck("Freight_drop_sandwich"): return
	check(bag.sandwich==before-1 and Bay.hold(d,"spiderbot").is_empty(),"delivery is a ground item, not a remote transfer")
	if not await button_on_deck("RobotPick"): return
	check(Bay.hold(d,"spiderbot").size()==1,"gripper retrieves a loose ordinary package")
	if not await button_on_deck("Dismiss") or not await button_on_deck("RobotRecall"): return
	check(bot.actor.position.distance_to(bot.dock())<.2 and Bay.hold(d,"spiderbot").size()==1,"summon robot without losing contents")
	c.request("fleet","spiderbot","take:sandwich:"+str(Bay.revision(d)))
	check(bag.sandwich==before-1,"no remote transfer into a distant bag")
	bot.actor.position=bot.dock()+Vector3.FORWARD*1.22
	bot.actor.velocity=Vector3.ZERO; dog.battery=0.
	await step(20)
	check(not bot.dock_contact(dog) and dog.battery==0.,"flat robot outside the capture zone stays put")
	bot.actor.position=bot.dock()+Vector3.FORWARD*.76
	await step(60)
	check(bot.dock_contact(dog) and dog.battery>0. and Bay.hold(d,"spiderbot").size()==1,"dock pulls in a depleted robot without losing its parcel")
	cargo_checkpoint("spiderbot")
	await put_away()

func route():
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP","D1-05")
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	handset=c.handbook.phone; screen=c.aircraft.screen
	var d=c.model.data; var f=d.five_day
	f.branches.network_repaired=true
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	f.history=["D1-01","D1-02","D1-03","D1-04"]
	Rules.enter(c.model,"D1-05")
	var bag=d.physical_items.bags[c.member_tokens[1]]
	for item in ["sandwich","water","defibrillator"]:
		bag[item]=int(bag.get(item,0))+2
		d.supplies[item]=int(d.supplies.get(item,0))+2
	var phone=c.phone_power.ensure(1)
	phone.settings.airplane=false; phone.settings.wifi=true; phone.settings.cellular=true; phone.cellular_seconds=600.
	c.phone_power.publish(); c.sync_state()
	handset.open("home",false); await step(6)
	if not await ready_phone(): return
	await put_away()
	await board_route()
	if not failures.is_empty(): return
	await pump_route()
	if failures.is_empty(): await robot_route()

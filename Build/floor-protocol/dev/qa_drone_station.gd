extends "res://dev/qa_economy_phone.gd"
## Campaign save + real handset/flight controls. Step cells on the host rather
## than waiting twenty wall-clock minutes between individual boundary cases.
const Power=preload("res://scripts/campaign/drone_power.gd")
const Dock=preload("res://scripts/campaign/drone_dock.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")

func migration():
	var owner="a".repeat(64)
	var old={"bags":{owner:{"drone":2}},"members":{"1":owner},
		"ground_serial":1,"ground":{"1":{"at":[2,0,3],"region":"home","item":"drone"}},
		"airlift":{owner:{"at":[0,6,0],"yaw":0.,"pitch":-.1,"load":"bread"}}}
	check(Physical.valid({"physical_items":old}),"accept legacy inventory, aircraft and ground drop")
	Power.reconcile(old)
	var packed=Power.packed(old,owner)
	packed[0].charge=29.75
	Power.reconcile(old)
	check(old.air_serial==4 and Power.selected(old,owner)==old.airlift[owner].unit and packed[0].charge==29.75,"migrate once and keep individual energy")
	check(Physical.valid({"physical_items":JSON.parse_string(JSON.stringify(old))}),"migrated fleet crosses JSON boundary")
	var bad=old.duplicate(true)
	bad.airlift[owner].unit.id=packed[0].id
	check(not Physical.valid({"physical_items":bad}),"reject duplicated unit")
	bad=old.duplicate(true); bad.ground["1"].unit.charge=100.1
	check(not Physical.valid({"physical_items":bad}),"reject invalid dropped charge")
	bad=old.duplicate(true); bad.airlift[owner].phase="free_charge"
	check(not Physical.valid({"physical_items":bad}),"reject unknown flight state")
	bad.airlift[owner].phase="docked"
	check(not Physical.valid({"physical_items":bad}),"an airborne pose cannot claim pad power")
	check(Power.duration(100,0,false)==1500 and Power.duration(100,11,false)==1200 and Power.duration(100,23,false)==800 and Power.duration(100,23,true)<800,"hover, cruise, sport and cargo estimates")
	check(Power.clock(1200)=="20:00" and Power.clock(1)=="00:01","minute clock")
	var home={"stage":"home","day":1}
	check(is_equal_approx(Power.rate(c.phone_power,home)*30.,100.),"mains full charge in 30 seconds")
	home["home_tasks"]={"isolated":true}
	home["five_day"]={"world":{"preparation":{"backup_connected":true,"backup_seconds":120.}}}
	check(is_equal_approx(Power.rate(c.phone_power,home)*60.,100.),"backup full charge in 60 seconds")
	var reserve={"backup_seconds":.075}
	var pads={"a":{"phase":"docked","unit":{"charge":49.}},"b":{"phase":"docked","unit":{"charge":99.75}},"c":{"phase":"grounded","unit":{"charge":0.}}}
	Power.charge_backup(pads,reserve,.6)
	check(reserve.backup_seconds==0. and is_equal_approx(pads.a.unit.charge,49.5) and is_equal_approx(pads.b.unit.charge,99.875) and pads.c.unit.charge==0.,"short pulse is shared by actual demand, not granted in full to each pad")
	reserve.backup_seconds=1.
	Power.charge_backup(pads,reserve,.6)
	check(pads.b.unit.charge==100. and is_equal_approx(reserve.backup_seconds,.865),"a nearly full pack pays only for the last fraction")

func face(at: Vector3,yaw: float,pitch: float):
	p.global_position=c.ORIGIN+at; p.last_safe=p.global_position; p.target_pos=p.global_position
	p.yaw=yaw; p.face_yaw(yaw); p.pitch=pitch; p.velocity=Vector3.ZERO

func save_copy(label: String,expected: Dictionary,mode: String):
	var path="user://cell-"+label+".json"
	if not check(c.model.save_game(path),"write "+label): return
	var copy=c.State.new()
	if not check(copy.load_game(path) and not copy.loaded_backup,"read "+label): return
	var store=copy.data.physical_items
	var owner=c.member_tokens[1]
	var unit=Power.selected(store,owner)
	var phase=str(store.airlift.get(owner,{}).get("phase","packed"))
	check(phase==mode and not unit.is_empty() and unit.id==expected.id and unit.site==expected.site and absf(unit.charge-expected.charge)<.001,"preserve phase, serial, site and battery: "+label)
	if label=="freight":
		check(store.airlift[owner].load=="sealed_file" and not store.bags[owner].get("sealed_file",0) and c.State.Civic.Archive.state(copy.data).step==1,"restore the same airborne case, not a bag copy")

func route():
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	handset=c.handbook.phone
	var d=c.model.data
	var f=d.five_day
	var link=c.aircraft
	var owner=c.member_tokens[1]
	var ledger=d.physical_items
	var bag=ledger.bags[owner]
	migration()
	f.branches.network_repaired=true
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	f.history=["D1-01","D1-02","D1-03","D1-04"]
	Rules.enter(c.model,"D1-05")
	var phone=c.phone_power.ensure(1)
	phone.settings.airplane=false; phone.settings.cellular=true; phone.cellular_seconds=600.
	for key_name in ["drone","sandwich","drone_cell"]:
		d.supplies[key_name]=int(d.supplies.get(key_name,0))+2
	c.sync_state()
	handset.open("home",false)
	await step(6)
	if not await ready_phone(): return
	c.close_panel()
	var start=Vector3(-13.5,.17,-9.8)
	face(start,PI,0.)
	await step(18)
	var clear=true
	for site in Power.SITES:
		for n in range(1,13):
			var pad=Dock.touchdown({"id":n,"site":site})
			if not link.pilot.corridor(link,pad+Vector3.UP*20.,pad):
				clear=false; print("BLOCKED ",site,n,pad)
	check(clear,"24 clear landing columns at porch and garage")
	var first=Power.selected(ledger,owner)
	if not check(Power.packed(ledger,owner).size()==2 and link.pads.size()==1 and link.pads.has(first.id),"one exposed pad for the selected unit, no spare clutter"): return
	face(Vector3(6.,-10.,-74.),PI,0.)
	c.request("drone","launch")
	check(link.fleet(d).is_empty() and bag.drone==2 and Power.selected(ledger,owner)==first,"an underground launch cannot remove the unit or create an unsaveable pose")
	face(start,PI,0.)
	first.charge=51.3
	c.sync_state()
	c.campaign_inventory.use("drone")
	await photo("preflight")
	var hud=link.screen.hud
	if not check(is_instance_valid(hud) and hud.serial==first.id and hud.seconds==616 and hud.cells==2,"preflight selected serial, estimated range and spare count"): return
	hud.buttons.Next.pressed.emit()
	await step(18)
	check(hud.serial!=first.id and hud.energy==100. and first.charge==51.3,"switch between units without sharing charge")
	check(link.pads.size()==1 and link.pads.has(hud.serial),"switch pad with the selected serial")
	c.request("drone","launch",str(first.id))
	c.request("drone","place",str(first.id))
	check(link.fleet(d).is_empty() and bag.drone==2,"late launch or park from the previous serial cannot commandeer the new selection")
	hud.buttons.Previous.pressed.emit()
	await step(18)
	await press_named("DroneSite")
	await photo("site")
	hud.popup.get_node("Site_garage").pressed.emit()
	await step(20)
	var pad=Dock.touchdown(first)
	check(first.site=="garage" and link.pads[first.id].global_position.distance_to(c.ORIGIN+pad)<.35,"choose real garage pad")
	await press_named("DroneLaunch")
	if not check(link.fleet(d).has(owner),"launch selected airframe"): return
	var row=link.fleet(d)[owner]
	if not check(hud.live and hud.serial==first.id and absf(phone.level-hud.battery)<1. and hud.energy<51.3 and hud.energy>50. and hud.seconds>755,"live phone and airframe independent; hover estimate"): return
	c.request("drone","pack",str(Power.packed(ledger,owner).front().id))
	check(link.fleet(d).has(owner) and bag.drone==1,"old deck cannot recall a different aircraft")
	var held=bag.sandwich
	c.request("drone","load","sandwich")
	await step(18)
	check(row.load=="sandwich" and hud.seconds<650,"payload shortens remaining time")
	var before=first.charge
	c.paused=true
	link.tick(30.)
	check(first.charge==before,"pause suspends drain")
	c.paused=false
	c.request("drone","swap","9999")
	check(bag.drone_cell==2 and first.charge==before,"cannot redirect a swap to a stale serial")
	row.at=[-13.5,17.35,4.1]; row.yaw=-PI; row.pitch=-.4
	first.charge=20.001
	c.sync_state()
	await step(24)
	if not check(Power.percent(hud.energy)==20 and row.phase=="manual" and c.notice.text.contains("20%"),"warning at 20 percent without taking control"): return
	check(link.rigs[owner].warning==1,"amber warning beacon")
	await photo("low")
	await press_named("DroneSwap")
	await photo("swap")
	hud.popup.get_node("SwapCell").pressed.emit()
	c.request("drone","swap",str(first.id))
	check(first.charge==100. and bag.drone_cell==1 and d.supplies.drone_cell==1 and row.load=="sandwich","one hot swap consumes one real cell; replay ignored")
	await step(20)
	key(KEY_R); key(KEY_R,false)
	await step(16)
	if not check(row.phase=="return" and hud.buttons.has("DroneResume"),"R engages return; pilot may take over"): return
	await press_named("DroneResume")
	check(row.phase=="manual","manual takeover before low battery lock")
	first.charge=10.001
	await step(10)
	if not check(row.phase=="return" and hud.phase=="return" and not hud.buttons.has("DroneResume"),"10 percent locks automatic return"): return
	link.steer(1,c.session_clock_epoch,Vector3.DOWN,Vector2.ZERO,true)
	c.request("drone","resume")
	check(row.phase=="return" and not link.commands.has(owner),"no steering through failsafe")
	save_copy("return",first,"return")
	await photo("return")
	for i in 120:
		if row.phase in Power.STOPPED: break
		await step(4)
	print("FLIGHT_RETURN ",row)
	if not check(row.phase=="docked" and link.point(row).distance_to(pad)<.02 and row.load=="sandwich" and bag.sandwich==held-1,"fly to pad and land with cargo exactly once"): return
	check(link.rigs[owner].motor.stream_paused and not hud.live and p.camera.is_current() and link.screen.camera==null,"rotors stop and handset returns to preflight")
	await photo("off")
	var prep=f.world.get("preparation",{})
	var saved_prep=prep.duplicate(true)
	var isolated=bool(d.home_tasks.get("isolated",false))
	d.home_tasks["isolated"]=true
	f.world["preparation"]=prep
	prep["backup_connected"]=false
	before=first.charge
	await step(30)
	check(first.charge==before and hud.rate==0.,"blackout: an unpowered pad never charges")
	c.request("drone","launch")
	check(row.phase=="docked","cannot arm at or below 10 percent")
	prep["backup_connected"]=true
	var watch=c.five_day.preparation.surveillance
	prep["backup_seconds"]=watch.house_load(prep)+.06
	link.pilot.advance(link,owner,row,1.)
	check(first.charge==before,"the flight tick cannot pre-credit unbilled backup energy")
	watch.tick(1.)
	check(is_zero_approx(prep.backup_seconds) and is_equal_approx(first.charge,before+.5),"camera and handset loads are paid first; the pad gets the remaining half percent")
	before=first.charge
	prep["backup_seconds"]=600.
	await step(60)
	check(first.charge>before+.3 and prep.backup_seconds<599.81 and hud.rate>0.,"powered backup runs the pad and draws from shared reserve")
	await photo("charging")
	prep.backup_seconds=0.
	before=first.charge
	await step(20)
	check(first.charge==before and hud.rate==0.,"backup cutoff and UI agree")
	prep.backup_seconds=500.
	await step(30)
	check(first.charge>before and link.pads[first.id].state=="charging","automatic restart after power is restored")
	c.close_panel()
	face(pad+Vector3(0,-.3,1.32),0.,-.86)
	await step(16)
	if not check(link.touch(p)=="pack" and game.ground.hint(p).contains("收回无人机"),"look at landed aircraft to recover it"): return
	await photo("station")
	first.charge=99.6
	await step(100)
	check(first.charge==100. and link.pads[first.id].state=="full","ceiling at 100 percent and full status ring")
	first.charge=47.
	prep.backup_seconds=0.
	f.world.preparation=saved_prep; d.home_tasks.isolated=isolated
	c.sync_state()
	save_copy("docked",first,"docked")
	phone.level=0.
	await step(5)
	key(KEY_E); key(KEY_E,false)
	await step(20)
	check(link.fleet(d).is_empty() and bag.drone==2 and bag.sandwich==held and first.charge>=47. and first.charge<48.,"walk-up E recovers cargo and charge with a dead phone")
	if not check(link.touch(p)=="place","empty pad offers physical parking"): return
	key(KEY_E); key(KEY_E,false)
	await step(18)
	if not check(link.fleet(d).get(owner,{}).get("phase")=="docked" and bag.drone==1,"E places packed airframe without handset"): return
	phone.level=62.
	face(start,PI,0.)
	await step(8)
	c.request("drone","launch")
	await step(6)
	row=link.fleet(d)[owner]
	check(row.phase=="manual","relaunch from pad")
	row.at=[pad.x,pad.y+.7,pad.z+.6]
	link.pilot.advance(link,owner,row,1./60.)
	check(row.phase=="manual","overflight above the capture zone")
	row.at[1]=pad.y+.2
	link.steer(1,c.session_clock_epoch,Vector3.UP,Vector2.ZERO,false)
	link.pilot.advance(link,owner,row,1./60.)
	check(row.phase=="manual","a deliberate climb wins over magnetic capture")
	link.steer(1,c.session_clock_epoch,Vector3.ZERO,Vector2.ZERO,false)
	for i in 6: link.pilot.advance(link,owner,row,1./60.)
	if not check(row.phase=="docked" and link.point(row).distance_to(pad)<.01 and not link.velocities.has(owner),"low hover off centre locks and stops the rotors"): return
	before=first.charge
	link.pilot.advance(link,owner,row,.1)
	check(first.charge>before,"capture feeds the actual battery")
	c.request("drone","launch")
	var departing=first.charge
	row.at=[-13.5,14.,-7.]
	handset.open("drone",false)
	await step(12)
	phone.level=0.
	await step(16)
	check(row.phase=="return" and link.screen.camera==null,"dead handset releases lens and triggers autonomous return")
	c.close_panel()
	for i in 130:
		if row.phase in Power.STOPPED: break
		await step(4)
	check(row.phase=="docked" and first.charge<departing and phone.level<=0.,"returns even with handset switched off")
	phone.level=61.
	c.request("drone","launch")
	row.at=[-13.5,9.,-9.8]; first.charge=3.001
	await step(4)
	check(row.phase=="emergency" and link.rigs[owner].warning==2,"3 percent forces emergency descent with red beacon")
	var horizontal=link.point(row)
	for i in 80:
		if row.phase in Power.STOPPED: break
		await step(4)
	check(row.phase=="grounded" and absf(link.point(row).x-horizontal.x)<.01 and link.point(row).y<1. and link.rigs[owner].motor.stream_paused,"descends vertically, cuts motors on ground")
	before=first.charge
	await step(30)
	check(first.charge==before,"does not charge off the pad")
	handset.open("drone",false)
	await photo("emergency")
	await press_named("DronePack")
	check(Power.selected(ledger,owner).charge==before and not hud_live() and bag.drone==2,"emergency recovery never refills a battery")
	save_copy("packed",first,"packed")
	c.close_panel()
	face(start,0.,-1.07)
	await step(20)
	game.ground.transact(p,"ground_bag","drone")
	# The standard put-down animation owns the hands for 0.6 s.
	for i in 60:
		if not p.inventory.busy(p): break
		await step()
	var object=game.ground.target(p)
	if not check(object!="" and ledger.ground[object].item=="drone" and ledger.ground[object].unit.charge==before,"G drop retains serial and flat cell"): return
	check(c.model.valid(JSON.parse_string(JSON.stringify(d))),"persist model with a dropped drone")
	key(KEY_E); key(KEY_E,false)
	await step(18)
	check(Power.selected(ledger,owner).charge==before and bag.drone==2 and not ledger.ground.has(object),"E pickup restores the same unit")
	face(pad+Vector3(0,-.3,1.32),0.,-.86)
	await step(46)
	var loose=ledger.ground.size()
	game.ground.transact(p,"ground_bag","drone")
	if not check(link.fleet(d).get(owner,{}).get("phase")=="docked" and ledger.ground.size()==loose and bag.drone==1,"putting a flat unit down beside its pad creates one docked craft, not loose loot"): return
	await step(24)
	check(first.charge>before and link.fleet(d)[owner].unit.id==first.id,"dropped serial gains charge on its own pad")
	c.request("drone","pack")
	face(start,0.,-1.07)
	await step(20)
	c.request("drone","swap",str(first.id))
	check(first.charge==100 and bag.drone_cell==0,"replace a stowed battery")
	first.charge=30.
	c.request("drone","swap",str(first.id))
	check(first.charge==30. and bag.drone_cell==0,"no free charge with empty bag")
	first.charge=0.
	c.request("drone","site","door")
	handset.open("drone",false)
	await step(10)
	await press_named("DronePlace")
	if not check(link.fleet(d).has(owner),"flat airframe can still be put on its pad"): return
	row=link.fleet(d)[owner]
	check(row.phase=="docked" and first.site=="door" and link.point(row).distance_to(Dock.touchdown(first))<.02,"place at the selected doorstep pad")
	# Isolate one real mains charging interval without advancing the story.
	var event=f.event
	f.event="D1-01"
	link.pilot.advance(link,owner,row,15.)
	check(absf(first.charge-50.)<.001,"half charge in 15 seconds on mains")
	link.pilot.advance(link,owner,row,15.)
	f.event=event
	check(is_equal_approx(first.charge,100.),"a completely flat airframe recharges on mains")
	await archive_route(owner)
	c.close_panel()
	check(c.model.valid(JSON.parse_string(JSON.stringify(d))),"final campaign save valid")

func archive_route(owner: String):
	var archive=c.State.Civic.Archive
	var d=c.model.data
	var bag=d.physical_items.bags[owner]
	c.model.act("civic_visit",archive.NAME,{"id":1,"station":archive.KEEP,"token":owner})
	c.sync_state()
	c.request("drone","launch")
	await step(20)
	var row=c.aircraft.fleet(d)[owner]
	var hud=c.aircraft.screen.hud
	c.request("drone","exchange",archive.ROOM)
	check(row.load=="" and archive.state(d).step==0,"cannot lift the case from the home pad")
	for target in [archive.ROOM,archive.DESK]:
		var at=c.targets[target].global_position-c.ORIGIN+Vector3.UP*.72
		row.at=[at.x,at.y,at.z]
		c.sync_state()
		await step(18)
		if not check(hud.at_station() and hud.offer.key==target and hud.buttons.DroneExchange.visible,"flight handoff: "+target): return
		await photo("freight-"+target)
		key(KEY_F); key(KEY_F,false); await step(18)
		c.request("drone","exchange",target)
		if target==archive.ROOM:
			check(row.load==archive.FILE and archive.state(d).step==1 and not bag.get(archive.FILE,0),"only the airframe holds 07")
			c.request("drone","unload")
			c.request("drone","exchange",archive.DESK)
			check(row.load==archive.FILE and archive.follow(d,1)==archive.DESK,"neither a drop nor a distant handoff can lose 07")
			save_copy("freight",row.unit,"manual")
		else:
			check(row.load=="" and archive.state(d).step==2 and not archive.state(d).paid,"one delivery; keeper still owes the fee")

func hud_live() -> bool:
	return is_instance_valid(c.aircraft.screen.hud) and c.aircraft.screen.hud.live

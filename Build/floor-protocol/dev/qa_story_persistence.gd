extends SceneTree
## Isolated scene fixtures. Save/load is real; this is not a five-day playthrough.
var game
var c
var p
var checks=[]
var failures=[]
var output=""
func _initialize():
	root.unfocusable=true
	call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func frames(count=2):
	for i in count: await physics_frame
func publish(): c.public=c.model.public_view(); c.five_day.update_visuals(0)
func settle():
	c.update_doors(10); c.five_day.reinforcement.inputs(.1,{}); publish(); await frames()
func at(station: String):
	p.global_position=c.five_day.approach(station); p.target_pos=p.position; await frames()
func face(point: Vector3):
	var look=point-p.camera.global_position
	p.yaw=atan2(-look.x,-look.z); p.pitch=atan2(look.y,Vector2(look.x,look.z).length())
	p.rotation.y=p.yaw; p.camera.rotation=Vector3(p.pitch,0,0)
	c.aim_frame=-1
	await frames(4)
func fixture(event: String,done: Array=[]):
	c.close_panel(); c.actions.finish(true); c.failure=false; c.paused=false
	c.model.begin_five_day(26141002)
	var f=c.model.data.five_day
	var order=c.State.FiveDay.catalog().keys()
	f.history=order.slice(0,order.find(event))
	c.State.FiveDay.enter(c.model,event)
	f.world={"actors":{},"cargo":{},"serial":0}
	for task in done: f.done[task]=true
	if event=="D4-04": c.model.data.five_day.world.preparation={"alarm_on":false,"bot_alarm":false}
	c.five_day.last_event=""; c.five_day.interaction.reset()
	# Build the visit before the renderer ever consumes its public snapshot.
	c.public=c.model.public_view()
	c.five_day.initialize_event()
	publish(); await frames()
func reload_state(label: String):
	c.remember_members()
	check(c.model.save_game(),label+": atomic save writes")
	# Inventory uses StringName keys at runtime. Validate the actual JSON
	# on disk, before load_game normalizes or attempts recovery.
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
	check(c.model.valid(parsed),label+": primary save passes schema validation")
	var fresh=c.State.new()
	var loaded=fresh.load_game(c.model.save_path) and not fresh.loaded_backup
	check(loaded,label+": current disk save loads without using the previous visit")
	if not loaded: return
	c.model.data=fresh.data; c.model.local_wallet_token=c.member_tokens[1]
	c.phone_power.peers.clear(); c.phone_power.ensure(1); c.five_day.interaction.reset(); publish(); await settle()
func illuminate_bag():
	var w=c.five_day
	var seq=w.visitors.shop_sequence
	p.inventory.equipped="flashlight"
	for i in 4: p.held_item.update(p,.25)
	p.flashlight=true
	await at("shop_window")
	w.visitors.tick()
	if not c.model.data.five_day.world.actors.has("shop_customer"):
		check(false,"the lamp brought the shopper to the window")
		return
	c.model.data.five_day.world.actors.shop_customer.shop_line=seq.LINES.size()
	publish()
	seq.face_window(w.actors.shop_customer,.2)
	var bag=seq.evidence_bag()
	if not is_instance_valid(bag):
		check(false,"the customer is holding the transparent bag")
		return
	p.global_position.z=c.targets.five_shop_window.global_position.z-.72
	p.target_pos=p.position
	await face(bag.global_position)
	check(seq.bag_lit(p) and w.interaction.looking(p,c.targets.five_shop_window,true,bag),"real beam through shop glass")
func observe(seconds: float):
	for i in int(ceil(seconds/.11)): c.five_day.interaction.tick(.11)
	publish()
func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output="user://qa"
	DirAccess.make_dir_recursive_absolute(output)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-story-persistence-settings.cfg"; root.add_child(game); await frames()
	c=game.campaign; c.model.save_path="user://qa-story-persistence.json"
	c.model.begin_five_day(26141002); c.model.save_game(); await game.campaign_loading.begin(true)
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	p=game.local_player; p.set_physics_process(false); c.social.set_process(false); c.close_panel(); c.actions.finish(true)
	# Every automatic task is rejected on the transaction boundary, even when
	# its story prerequisites have been provided by an explicit scene fixture.
	var w=c.five_day
	for event in c.State.FiveDay.catalog():
		var automatic=c.State.FiveDay.catalog()[event].tasks.filter(func(task): return w.interaction.automatic(event,task))
		if automatic.is_empty(): continue
		await fixture(event)
		for task in automatic:
			var f=c.model.data.five_day
			for required in task.needs:
				if str(required).begins_with("@"): f.branches[str(required).trim_prefix("@")]=task.get("when",{}).get(str(required).trim_prefix("@"),"qa")
				else: f.done[required]=true
			for branch in task.get("when",{}): f.branches[branch]=task.when[branch]
			publish(); await at(task.station)
			for action in ["five_act","five_phone"]: w.transact(1,action,event+"/"+str(task.id),task.station)
			check(not f.done.has(task.id),event+"/"+task.id+": task buttons cannot replace automatic world proof")
	await fixture("D3-05")
	var f=c.model.data.five_day
	f.done.materials=true; f.items.repair_stock=4
	f.world.reinforcement.materials=true
	for door in w.reinforcement.DOORS:
		w.set_door(w.reinforcement.DOORS[door],false)
	publish(); await settle()
	for door in w.reinforcement.DOORS:
		var key=w.reinforcement.DOORS[door]
		var station=w.reinforcement.BINDINGS.find_key("five_frame_"+door)
		await at(station)
		check(w.action_key(station)==key and w.station_target(station).collision_layer==0,door+": only the native handle accepts input")
		c.door_action(1,key); await settle()
		check(c.model.flag(key+"_open") and w.reinforcement.opening(door)>.98,door+": ordinary frame operation opens physical leaf")
		# A fitted spring catches on the first full closure. Install just
		# this fixture after opening, so other leaves cannot auto-seat.
		f=c.model.data.five_day
		f.done[door+"_check"]=true; f.done[door+"_fit"]=true
		var state=f.world.reinforcement.doors[door]
		state.inspected=true; state.fitted=true; state.phase="fitted"
		publish(); await settle()
		check(not f.done.has(door+"_test"),door+": opening alone does not finish test")
		await reload_state(door+" opened")
		f=c.model.data.five_day
		state=f.world.reinforcement.doors[door]
		check(state.phase=="fitted" and c.model.flag(key+"_open") and not state.tested,door+": fitted open leaf survives disk restore")
		await at(station); c.door_action(1,key); await settle()
		check(not f.done.has(door+"_test"),door+": the spring cannot catch in a single frame")
		for i in 3: w.reinforcement.inputs(.2,{})
		check(f.done.has(door+"_test") and f.done.has(door) and state.tested and state.locked,door+": real closure tests and latches after restore")
		await reload_state(door+" latched")
		check(c.model.data.five_day.world.reinforcement.doors[door].locked and w.interaction.closed(key),door+": tested latch and closed leaf survive disk restore")
	await fixture("D1-05",["map","flashlight"])
	f=c.model.data.five_day
	preload("res://scripts/campaign/physical_items.gd").reconcile(c)
	publish()
	await illuminate_bag()
	observe(.55)
	check(not f.done.has("bag"),"partial view does not finish visual evidence")
	await reload_state("partial visual evidence")
	await illuminate_bag()
	observe(.6)
	check(not c.model.data.five_day.done.has("bag"),"restore restarts transient sight time rather than crediting hidden progress")
	observe(.8); check(c.model.data.five_day.done.has("bag"),"real continued view completes after restore")
	await reload_state("completed visual evidence"); check(c.model.data.five_day.done.has("bag"),"completed visual evidence survives disk restore")
	await fixture("D1-01",["wifi_check","data_pack","repair_sms","ask","slip","callback","admit","pliers"])
	f=c.model.data.five_day
	f.branches.network_repaired=true; f.world.actors.repair.phase="repairing"; publish(); await at("router")
	var phone=c.phone_power.ensure(1); phone.level=60; phone.settings.wifi=false
	w.transact(1,"five_network_view","D1-01/network","phone"); check(not f.done.has("network"),"network settings request cannot bypass disabled House Wi-Fi")
	phone.settings.wifi=true; phone.settings.airplane=true
	w.transact(1,"five_network_view","D1-01/network","phone"); check(not f.done.has("network"),"network settings request cannot bypass airplane mode")
	phone.settings.airplane=false; phone.cellular_seconds=0; publish()
	check(c.phone_power.wifi_online(1) and c.phone_power.voice_online(1),"repaired home network and voice service are real with no purchased mobile data")
	w.transact(1,"five_network_view","D1-01/network","phone"); check(f.done.has("network"),"available House Wi-Fi allows network settings completion")
	await reload_state("network settings"); check(c.model.data.five_day.done.has("network") and c.phone_power.wifi_online(1),"network completion and phone settings survive disk restore")
	await fixture("D1-02"); f=c.model.data.five_day; f.branches.network_repaired=true; publish()
	check(f.messages.size()==3 and not f.done.has("sms"),"three timestamped SMS arrive before reading")
	await reload_state("unread SMS"); f=c.model.data.five_day
	check(f.messages.size()==3 and not f.done.has("sms"),"unread SMS survive disk restore without marking read")
	w.transact(1,"five_phone","D1-02/sms","phone"); check(not f.done.has("sms"),"generic phone button cannot mark actual conversation read")
	w.transact(1,"five_sms_read","D1-02/sms","phone"); await reload_state("read SMS")
	check(c.model.data.five_day.done.has("sms") and c.model.data.five_day.messages.size()==3,"SMS read status restores without duplicate messages")
	await fixture("D2-01"); f=c.model.data.five_day
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	for task in ["ask","label","station","reject","real_label"]: f.done[task]=true
	f.branches.courier="reject"; f.world.actors.fake_courier.phase="left"
	w.spawn_actor("real_courier",4,c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,4),"waiting")
	f.world.delivery_placed=false; publish(); await at("delivered_parcel")
	w.transact(1,"five_act","D2-01/receive","delivered_parcel")
	check(not f.done.has("receive"),"cannot claim an invisible box before courier places it")
	f.world.delivery_placed=true; publish(); await reload_state("uncollected delivery"); f=c.model.data.five_day
	check(w.visitors.delivery.visible and c.targets.five_delivered_parcel.collision_layer==4,"uncollected physical box restores visibly and interactably")
	var cameras=int(c.model.data.supplies.camera)
	w.transact(1,"five_act","D2-01/receive","home_door"); check(not f.done.has("receive"),"opening door or sending old door station cannot claim parcel")
	await at("home_door")
	if not c.model.flag("home_door_open"): c.door_action(1,"home_door")
	await settle()
	check(c.model.flag("home_door_open") and not f.done.has("receive"),"the door opens after the genuine label but the box remains outside")
	await at("delivered_parcel")
	await face(p.camera.global_position+Vector3.RIGHT)
	w.transact(1,"five_act","D2-01/receive","delivered_parcel")
	check(not f.done.has("receive") and w.visitors.delivery.visible,"standing beside the parcel does not collect it without aiming")
	var box=w.station_target("delivered_parcel")
	await face(box.global_position)
	check(preload("res://scripts/campaign/physical_items.gd").aimed(p,box,c.Reach.RANGE),"the physical carton is under the interaction ray")
	w.transact(1,"five_act","D2-01/receive","delivered_parcel"); publish()
	check(f.done.has("receive") and f.world.delivery_received and not w.visitors.delivery.visible,"real package pickup removes physical box")
	await reload_state("collected delivery"); w.transact(1,"five_act","D2-01/receive","delivered_parcel")
	check(int(c.model.data.supplies.camera)==cameras+2 and c.model.data.five_day.order.status=="received" and not w.visitors.delivery.visible,"received parcel remains consumed and cannot duplicate cameras after restore")
	FileAccess.open(output.path_join("persistence-scene.json"),FileAccess.WRITE).store_string(JSON.stringify({"scope":"explicit scene fixtures; physical doors, host validation and real disk save/load; not full campaign","checks":checks,"failures":failures},"\t"))
	print("STORY_PERSISTENCE checks=",checks.size()," failures=",failures.size())
	c.stop(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

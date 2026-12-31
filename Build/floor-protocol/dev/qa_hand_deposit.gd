extends SceneTree
## Hand changes start writes asynchronously. Normal saves, loads, book
## changes and shutdown must remain barriers to a previous hand snapshot.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Fixture=preload("res://dev/facility_save_fixture.gd")
var failures=0
var checks=0
var receipt=[]
var slot="user://hand-"+str(Time.get_ticks_usec())+".json"

func check(ok:bool,what:String):
	checks+=1
	if ok: return
	failures+=1
	print("FAIL ",what)

func _initialize(): call_deferred("run")

func reads(path:String,food:int) -> bool:
	var reader=State.new()
	return reader.load_game(path) and not reader.loaded_backup and reader.data.supplies.food==food

func run():
	var host=State.new()
	host.save_path=slot
	host.begin(1608)
	host.deposit_changed.connect(func(): receipt.append([OS.get_main_thread_id()==OS.get_thread_caller_id(),host.deposit.ok,host.deposit.path]))
	host.data.supplies.food=2
	check(host.save_game(),"initial deposit")
	host.data.supplies.food=3
	host.save_hand()
	host.data.supplies.food=4
	check(host.hand_writer!=null and receipt.size()==1,"a worker cannot publish a premature stamp")
	for i in 120:
		host.finish_hand(false)
		if host.hand_writer==null: break
		await process_frame
	check(host.hand_writer==null and receipt.size()==2 and receipt[-1]==[true,true,slot],"nonblocking completion on main thread")
	check(reads(slot,3) and reads(slot+".bak",2),"nested contents captured at the key edge")
	host.save_hand()
	host.data.supplies.food=5
	check(host.save_game() and reads(slot,5) and reads(slot+".bak",4),"manual deposit cannot be overtaken")
	for n in [6,7,8]:
		host.data.supplies.food=n
		host.save_hand()
	check(host.load_game() and host.data.supplies.food==8 and reads(slot+".bak",7),"load joins all hand changes in order")
	host.data.supplies.food=9
	host.save_hand()
	host.save_path=slot+".other"
	check(host.hand_writer==null and reads(slot,9) and not FileAccess.file_exists(host.save_path),"changing books keeps the old destination")
	host.begin(987)
	host.data.supplies.food=1
	host.save_hand()
	host.finish_hand()
	check(reads(host.save_path,1) and reads(slot,9),"new volume has an independent primary")
	host.save_path=slot
	var file=FileAccess.open(slot,FileAccess.WRITE)
	file.store_string("broken")
	file.close()
	check(host.load_game() and host.loaded_backup and host.data.supplies.food==8,"recover old good copy")
	host.data.supplies.food=10
	host.save_hand()
	host.finish_hand()
	check(reads(slot,10) and reads(slot+".bak",8),"do not rotate damaged bytes over a rescued backup")
	# A valid but unexpected on-disk primary must still become the backup.
	var writer=State.new()
	writer.begin(6709)
	writer.data.supplies.food=4
	check(writer.save_game(slot),"simulate another valid save")
	host.data.supplies.food=5
	host.save_hand()
	host.finish_hand()
	check(reads(slot,5) and reads(slot+".bak",4),"validate unknown primary and preserve it on success")
	var blocked=ProjectSettings.globalize_path(slot+".bak.tmp")
	check(DirAccess.make_dir_absolute(blocked)==OK,"simulate interrupted backup")
	host.data.supplies.food=7
	host.save_hand()
	host.finish_hand()
	check(not host.deposit.ok and receipt[-1]==[true,false,slot] and "备份" in host.error,"failed rotation reports a failure instead of a green stamp")
	check(reads(slot,5) and reads(slot+".bak",4),"failed rotation preserves both readable copies")
	check(DirAccess.remove_absolute(blocked)==OK and host.save_game() and reads(slot,7) and reads(slot+".bak",5),"manual retry recovers after a storage error")
	var primary=FileAccess.get_file_as_bytes(slot)
	var backup=FileAccess.get_file_as_bytes(slot+".bak")
	host.data.supplies.food=-1
	check(not host.save_game() and not host.deposit.ok and "校验" in host.error,"an invalid manual save returns a failed stamp")
	host.save_hand()
	host.finish_hand()
	check(not host.deposit.ok and "校验" in host.error and receipt[-1]==[true,false,slot],"a second invalid hand save also refuses the snapshot")
	check(primary==FileAccess.get_file_as_bytes(slot) and backup==FileAccess.get_file_as_bytes(slot+".bak"),"neither invalid write rotates the last playable copies")
	host.data.supplies.food=8
	host.data.supplies[&"flashlight"]=1
	host.save_hand()
	check(host.hand_writer!=null and host.data.supplies.keys().any(func(k): return k is StringName and str(k)=="flashlight"),"native stock keys stay untouched and the valid hand write stays asynchronous")
	host.begin(17)
	check(host.hand_writer==null and host.deposit.is_empty() and reads(slot,8),"new game drains and clears its last receipt")
	road_snapshot(host)
	floor_snapshot(host)
	old_receipts()
	for link in host.deposit_changed.get_connections(): host.deposit_changed.disconnect(link.callable)
	for suffix in ["",".bak",".other"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot+suffix))
	print("HAND_DEPOSIT ",checks," checks; ",failures," failures")
	quit(0 if failures==0 else 1)

func old_receipts():
	var writer=State.new()
	writer.begin(813)
	writer.save_path=slot
	State.FiveDay.enter(writer,"D4-02")
	var data=writer.data
	var owner="7".repeat(64)
	State.Accounts.ensure(data,owner).cents=45637
	for i in 100: State.Accounts.record_yuan(data,1,"older "+str(i),true)
	writer._checkpoint()
	if not writer.save_game(): check(false,"baseline receipt book"); return
	var prior=FileAccess.get_file_as_bytes(slot)
	data.wallet_log.append({"title":"社区悬赏 · 远程诱离测试","day":4,"delta":780,"balance":798})
	data.wallet_log.append({"title":"饭店 · 面包 ×2","day":4,"delta":-18,"balance":780})
	data.checkpoint.wallet_log=data.wallet_log.duplicate(true)
	check(not writer.valid(data) and not writer.save_game() and prior==FileAccess.get_file_as_bytes(slot),"a live overflow is still a refused save, not an implicit repair")
	var old=FileAccess.open(slot,FileAccess.WRITE)
	if not old: check(false,"prepare previous writer"); return
	old.store_string(JSON.stringify(data)); old.close()
	var reader=State.new()
	reader.save_path=slot
	var cache={}
	if not reader.load_entry(cache) or reader.loaded_backup: check(false,"recognized older rewards rescue the primary"); return
	var log_rows=reader.data.wallet_log
	check(log_rows.size()==100 and log_rows.front().id==3 and log_rows[-2].delta==780 and log_rows[-1].delta==-18 and reader.data.wallet_serial==100,"old book keeps the latest hundred in the same order without renumbering")
	check(reader.data.checkpoint.wallet_log==log_rows and reader.data.personal_wallets[owner].cents==45637 and reader.data.personal_wallets[owner].ledger.is_empty(),"repairing both logs does not replay a single payment")
	if not reader.restore_checkpoint() or not reader.save_game(): check(false,"retry and resave the recovered book"); return
	var bad=data.duplicate(true)
	bad.wallet_log[0].delta="invalid"
	var damaged=FileAccess.open(slot,FileAccess.WRITE)
	if not damaged: check(false,"prepare bad oldest record"); return
	damaged.store_string(JSON.stringify(bad)); damaged.close()
	check(reader.load_entry(cache) and reader.loaded_backup and reader.data.wallet_log==log_rows,"a malformed discarded row still requires the readable backup")
	data.wallet_log.back().title="unknown"
	check(reader._decode(JSON.stringify(data).to_utf8_buffer()).is_empty(),"unexplained overflow cannot displace a known-good save")

func nested_records(source: Dictionary,world: Dictionary):
	var data=source.duplicate(false)
	var saved=world.duplicate(true)
	var m=saved.metro
	m.reference=[8,32,57,84]
	m.actors[0].sample=[14,36,58,80]
	m.actors[1].sample=m.reference.duplicate()
	data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(saved))
	check(State.Review.Facility.valid(data),"legacy four-peak tickets and samples stay readable")
	m.actors[0].sample[1]=INF
	data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(saved))
	check(not State.Review.Facility.valid(data),"nonfinite peaks never reach the ticket renderer")
	m.stage="floor"; m.actors[0].sample=[]
	data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(saved))
	check(not State.Review.Facility.valid(data),"a floor cannot carry an active escort")
	m.stage="docked"
	for key in ["reference","issued","escort"]: m.erase(key)
	m.actors=[{"claim":1,"verified":"valid"}]
	m.verified={"p1":true,"n0":false}
	data.erase("facility_runtime")
	data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(saved))
	check(State.Review.Facility.valid(data),"pre-escort transfer can still issue the new tickets on restore")
	m.actors.append(null)
	data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(saved))
	check(not State.Review.Facility.valid(data),"old actor claims must be readable before migration")
	saved=Fixture.floor_state()
	saved.monsters=[{"key":"guard","kind":"stalker","mode":"inspect","pos":Vector3.ONE,"yaw":0.,"until":35.,"serial":7,"target":1,"home":0,"seen":22.}]
	saved.hide_spots={"hide_supply":1}
	saved.locker_checks={"monster_7":{"peer":1,"key":"hide_supply","stage":"look","until":28.,"door":Vector3.ONE,"front":Vector3.BACK}}
	saved.monitor_probes={2:{"by":1,"until":26.,"expires":46.,"good":true,"result":"pending"}}
	saved.monitor_marks={1:{"ch":2,"target":"","until":28.,"pos":Vector3.ZERO}}
	data.facility_players={"owner":{"counts":{},"yaw":0.,"platform_signed":true,"shelter":{"leaving":false}}}
	data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(saved))
	check(State.Review.Facility.valid(data),"a live inspection and pending pulse survive remapping")
	for fault in [{"elapsed":NAN},{"monsters":[{}]},{"locker_checks":{"monster_7":{}}},{"monitor_probes":{2:null}},{"monitor_marks":{1:{}}}]:
		var damaged=saved.duplicate(false)
		damaged.merge(fault,true)
		data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(damaged))
		check(not State.Review.Facility.valid(data),"reject broken restore input: "+str(fault.keys()[0]))
	data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(saved))
	for fault in [{"yaw":null},{"platform_signed":"true"},{"shelter":[]},{"steps":false},{"steps":{"landings":1}}]:
		data.facility_players={"owner":{"counts":{}}}
		data.facility_players.owner.merge(fault)
		check(not State.Review.Facility.valid(data),"reject broken locker or player value: "+str(fault.keys()[0]))

func floor_snapshot(host):
	host.begin(703)
	host.transition("facility")
	check(host.save_game(),"an actual first visit can start at the facility entrance")
	var world=Fixture.floor_state()
	host.data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(world))
	check(host.save_game(),"legacy floor without a runtime table remains readable")
	var floor_bytes=FileAccess.get_file_as_bytes(slot)
	world.metro=Fixture.arrival()
	world.metro.stage="docked"; world.metro.escort=0; world.metro.issued=1
	world.metro.actors[0].sample=Fixture.Rail.Pulse.sample(world.metro,false)
	world.metro.actors[0].step=2; world.metro.actors[0].mode="boarding"
	host.data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(world))
	host.data.facility_runtime=Marshalls.raw_to_base64(var_to_bytes({"rng_state":57,"metro_truth":{0:false,1:true}}))
	var cache={}
	if not host.save_game() or not host.load_entry(cache) or host.loaded_backup:
		check(false,"a valid train and its private identity resume together")
		return
	var primary=FileAccess.get_file_as_bytes(slot)
	var good=host.data.facility_snapshot
	nested_records(host.data,world)
	world.metro.actors[0].step=5
	host.data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(world))
	check(not host.save_game() and FileAccess.get_file_as_bytes(slot)==primary and FileAccess.get_file_as_bytes(slot+".bak")==floor_bytes,"an out-of-path boarding step cannot displace either file")
	host.data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes({"campaign_mode":true}))
	check(not host.save_game() and not host.deposit.ok,"a malformed nested world cannot replace the primary")
	host.data.facility_snapshot=good
	host.data.facility_runtime=Marshalls.raw_to_base64(var_to_bytes({"rng_state":57,"metro_truth":{1:true}}))
	host.save_hand()
	host.finish_hand()
	check(not host.deposit.ok and primary==FileAccess.get_file_as_bytes(slot) and floor_bytes==FileAccess.get_file_as_bytes(slot+".bak"),"missing escort truth cannot rotate the playable pair")
	var broken=FileAccess.open(slot,FileAccess.WRITE)
	if not broken: check(false,"prepare damaged primary"); return
	broken.store_string(JSON.stringify(host.data,"",true,true)); broken.close()
	if not host.load_entry(cache) or not host.loaded_backup:
		check(false,"changed bytes invalidate the preview; use the readable floor backup")
		return
	var record=State.Review.Facility.read(host.data)
	check(not record.is_empty() and record.world.elapsed==24. and not record.world.has("metro"),"the recovered world is the original floor, not a new lobby")
	check(host.save_game() and FileAccess.get_file_as_bytes(slot+".bak")==floor_bytes,"bad primary never rotates over its rescue")
	host.data.facility_players={"host":{"counts":{"fuse":1},"position":[0.,null,0.]}}
	check(not host.save_game(),"a broken player position cannot replace a good world")

func road_snapshot(host):
	host.FiveDay.enter(host,"D2-03")
	var f=host.data.five_day
	f.done.cart=true
	f.event_seconds=2.
	f.world={"fuel":{"road_version":true,"road":{"opened":1.,"wave":-1.,"called":false,"witnesses":[1,2048]}}}
	var reader=State.new()
	if not host.save_game() or not reader.load_game(slot) or reader.loaded_backup:
		check(false,"save and reopen an in-progress road sequence from primary")
		return
	var resumed=reader.data.five_day
	check(resumed.event=="D2-03" and resumed.world.fuel.road.witnesses==[1,2048] and not resumed.done.has("empty"),"only the original observers have seen the traffic; resume before the clerk calls")
	reader.tv_lamps=[1]
	reader.watch_link={"event":"D2-03","posts":{"1":"entry"}}
	check(reader.restore_checkpoint() and reader.tv_lamps.is_empty() and reader.watch_link.is_empty(),"retry clears connection-only lamps and camera seats")
	check(reader.data.supplies.get("flashlight",0)==1,"same legacy torch rule applies to the older second-day checkpoint")
	reader.data.checkpoint.supplies.flashlight=0
	check(reader.restore_checkpoint() and reader.data.supplies.flashlight==0,"a recorded empty stack is not a missing legacy field")
	reader.tv_lamps=[1]
	check(reader.load_game(slot) and reader.tv_lamps.is_empty(),"loading another snapshot also ends the old TV session")
	resumed=reader.data.five_day
	for bad in [0,-1,1.5,2147483648,"2",null]:
		resumed.world.fuel.road.witnesses=[bad]
		check(not reader.valid(reader.data),"invalid witness still refused: "+str(bad))
	resumed.world.fuel.road.erase("witnesses")
	check(reader.valid(reader.data),"older road records can omit the observer list")

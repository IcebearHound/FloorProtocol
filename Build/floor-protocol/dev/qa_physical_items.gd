extends SceneTree
## Production menu/map/repair and queued voices, with isolated save and staged admission.
const Pace=preload("res://scripts/dialogue/dialogue_pace.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Repair=preload("res://scripts/campaign/five_day_repair_tool.gd")
class IsolatedGame extends "res://scripts/game.gd":
	func _load_settings(_path: String="user://preferences.cfg"): super._load_settings("user://qa-repair-surveillance.cfg")
	func save_settings(_path: String="user://preferences.cfg"): pass
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func owns_focus(): return true
	func gameplay(): return focused and not game.ui_block
	func _desktop_capture_allowed(): return false
var game
var c
var output=""
var checks=[]
var failures=[]
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
var menu_started=false
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func _process(_delta: float) -> bool:
	if is_instance_valid(game) and game.campaign_loading.busy and DisplayServer.get_name()!="headless": RenderingServer.force_draw(false)
	return false
func frames(count=2):
	for i in count: await process_frame
func capture(name: String):
	if DisplayServer.get_name()=="headless": return
	for i in 4:
		await process_frame; RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(output.path_join(name+".png"))
func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR"); DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.size=Vector2i(1440,900); root.position=Vector2i(-2400,-1400)
	game=IsolatedGame.new(); root.add_child(game); current_scene=game; await frames()
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c=game.campaign; c.model.save_path="user://qa-repair-surveillance-"+str(OS.get_process_id())+".json"
	var deadline=Time.get_ticks_msec()+30000
	while not game.menu_stage.room_interactive() and Time.get_ticks_msec()<deadline: await process_frame
	check(game.phase=="menu" and game.menu_stage.room_interactive(),"production menu ready")
	game.menu_stage.choose("chair",game.hud)
	deadline=Time.get_ticks_msec()+120000
	while (not c.active or game.campaign_loading.busy) and Time.get_ticks_msec()<deadline: await process_frame
	menu_started=c.active and not game.campaign_loading.busy and c.public.get("five_day",{}).get("event","")=="D1-01"
	check(menu_started,"production menu Start enters D1-01")
	if not menu_started: finish(); return
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	var p=game.local_player; p.set_physics_process(false); p.set_process_unhandled_input(false)
	c.handbook.phone.lock.configured=true; c.handbook.phone.lock.unlocked=true; c.item_intro.pending.clear(); c.actions.finish(true); c.close_panel()
	check(p.inventory.amount("repair_pliers",p)==1 and not c.targets.has("five_repair_pliers"),"start equipped with a personal pair in the bag; no pickup area")
	var f=c.model.data.five_day
	for key in ["wifi_check","data_pack","repair_sms","ask","slip","callback","admit"]: f.done[key]=true
	c.public=c.model.public_view(); c.five_day.initialize_event()
	var rig=c.wardrobe.cabinets.rig(Repair.CABINET); rig.opening=1; rig.advance(1,0); c.wardrobe.cabinets.write_state(rig.key,{"open":true})
	if not f.world.actors.has("repair"): c.five_day.spawn_actor("repair",2,Vector3.ZERO,"repairing")
	var s=f.world.actors.repair; s.phase="repairing"
	var at=rig.exit_position()-c.ORIGIN+rig.global_basis.x*.65; s.position=[at.x,at.y,at.z]; s.yaw=rig.view_yaw()
	var actor=c.five_day.actor_node("repair",s); actor.position=at; actor.rotation.y=s.yaw
	p.global_position=rig.exit_position(); p.target_pos=p.position
	p.camera.position=Vector3(0,1.55,0); p.camera.look_at(c.targets.five_router.global_position)
	c.public=c.model.public_view(); c.dialogue_audio.reset(); c.dialogue_audio.c=c; c.dialogue_audio.tick()
	var repair=c.five_day.repair_tool; repair.tick(0); repair.visuals(); await physics_frame; await physics_frame

	Physical.reconcile(c,p.peer_id); c.public=c.model.public_view()
	var found=false
	for frame in 100:
		rig.advance(1,.025); await physics_frame
	repair.visuals(); await physics_frame
	check(rig.reached_opening(1),"real cabinet leaves physically finish opening")
	check(not repair.visual.visible and not c.targets.has("five_repair_pliers"),"no visible or interactable pliers in the cabinet")
	var key=InputEventKey.new(); key.physical_keycode=KEY_E; key.pressed=true
	check(repair.state().mode=="packed" and Catalog.contents(c.public,p.peer_id).get("repair_pliers",0)==1,"opening the door does not award a second pair")
	check(p.inventory.equipped!="repair_pliers" and p.held_item.desired(p)!="repair_pliers","initial pliers are stowed")
	c.campaign_inventory.reconcile()
	check(c.campaign_inventory.order.has("repair_pliers") and not c.campaign_inventory.quick.has("repair_pliers"),"new pliers appear in backpack partition")
	if OS.get_environment("FLOOR_PROTOCOL_QA_STOP")=="pickup": await finish(); return
	if DisplayServer.get_name()!="headless": c.handbook.open("inventory"); await capture("00-pliers-backpack"); c.close_panel()
	if OS.get_environment("FLOOR_PROTOCOL_QA_STOP")=="backpack": await finish(); return
	# A late arrival gets their own tool without taking the first one.
	game.practice=true
	game.roster[2]=game.roster[1].duplicate(true); game.roster[2].name="测试队友"; game._spawn_player(2)
	var ally=game.players[2]; ally.set_physics_process(false); c.member_tokens[2]="qa-physical-receiver".sha256_text()
	Physical.reconcile(c,p.peer_id); c.public=c.model.public_view()
	found=false
	for offset in [rig.global_basis.z*1.4,Vector3(0,0,-1.2),Vector3(0,0,1.2),Vector3(1.2,0,0),Vector3(-1.2,0,0)]:
		ally.global_position=p.global_position+offset; aim_at(p,ally.global_position+Vector3.UP*1.2); await physics_frame
		if Physical.peer_target(c,p)==2: found=true; break
	check(Physical.peer_target(c,p)==2,"actual player capsule is aimed for teammate E")
	check(not Physical.transfer(c,p.peer_id,2,"repair_pliers"),"unequipped pliers cannot be passed")
	c.campaign_inventory.equip("repair_pliers"); p.inventory.action_until=0; p.held_item.update(p,1); p.held_item.update(p,1)
	check(p.held_item.desired(p)=="repair_pliers","manual backpack selection produces pliers hand state")
	check(not Physical.transfer(c,p.peer_id,2,"repair_pliers") and Physical.give_target(c,p)==0,"personal tools cannot intercept another interaction or stack by transfer")
	check(Catalog.contents(c.public,p.peer_id).get("repair_pliers",0)==1 and Catalog.contents(c.public,2).get("repair_pliers",0)==1,"new arrival has an independent pair")
	p.inventory.equipped="none"
	ally.global_position+=Vector3(5,0,0); p.inventory.action_until=0
	# This fixture freezes the main loop. Sync the same visible target layers
	# that normal play updates after each change of custody.
	repair.visuals(); await physics_frame
	# Aim at the actual moving NPC anchor; stage no received-tool state.
	var worker=c.targets[Repair.WORKER]; found=false
	for offset in [Vector3(0,0,1.1),Vector3(.65,0,1),Vector3(-.65,0,1),Vector3(0,0,-1.1)]:
		p.global_position=actor.global_position+offset; aim_at(p,worker.global_position); await physics_frame
		if Physical.aimed(p,worker,2.5) and c.Reach.accessible(p,worker,2.2): found=true; break
	check(found,"real worker has reachable aimed handoff surface")
	repair.handoff(p.peer_id); check(repair.state().mode=="packed","NPC refuses pliers still in backpack")
	check(c.aim()==Repair.WORKER and c.five_day.hint(Repair.WORKER)=="[ E ] 拿出电线钳","worker offers to draw personal pliers")
	c.input(key)
	check(repair.state().mode=="packed" and p.inventory.equipped=="repair_pliers","first worker E draws stowed pliers without committing the handoff")
	p.inventory.action_until=0
	var xyz=p.global_position; p.global_position+=Vector3(0,0,6); aim_at(p,worker.global_position)
	repair.handoff(p.peer_id); check(repair.state().mode=="packed","distant NPC handoff rejected")
	p.global_position=xyz; aim_at(p,worker.global_position); await physics_frame
	c.input(key)
	check(repair.state().mode=="repairing" and Catalog.contents(c.public,p.peer_id).get("repair_pliers",0)==0,"E hands selected physical pliers to Zhou and starts repair")
	check(p.inventory.equipped=="none" and ally.inventory.amount("repair_pliers",ally)==1,"only the lender has an empty hand and no pliers during the loan")
	check(Repair.valid(repair.state()),"repair custody schema remains valid")
	await capture("01-pliers-handoff")
	if OS.get_environment("FLOOR_PROTOCOL_QA_STOP")=="handoff": await finish(); return
	# Asset-indexed hand models must contain geometry, including paper and glass.
	var lib=preload("res://scripts/asset_library.gd").new()
	for item in Physical.TITLES.keys()+["spiderbot"]:
		if item in ["window_boards","well_bypass"]: continue
		var model=preload("res://scripts/held_prop_factory.gd").create(item,lib)
		var meshes=model.find_children("*","MeshInstance3D",true,false)
		check(not meshes.is_empty(),"physical model has geometry: "+item)
		# Unbind the folded walker's surface overrides before the dummy
		# renderer releases its last material during node teardown.
		if item=="spiderbot":
			for mesh in meshes: mesh.mesh=null
		model.free()
	if OS.get_environment("FLOOR_PROTOCOL_QA_STOP")=="models": await finish(); return
	# Every grant/consume mapping preserves a unique saved bag and rejects absence.
	var ledger=c.model.data.physical_items
	for path in Physical.GRANTS:
		var event=path.get_slice("/",0); var task=path.get_slice("/",1)
		if path=="D3-02/cargo": c.five_day.clinic.initialize(event)
		Physical.effect(c.five_day,event,task,p.peer_id)
		var received=Physical.grants(c.model.data,path)
		for item in received: check(int(Physical.bag(c.model.data,c.member_tokens[p.peer_id]).get(item,0))>=int(received[item]),"owned quest grant: "+path+"/"+item)
	check(Physical.valid(c.model.data),"physical ledger validates after all grant types")
	var encoded=JSON.parse_string(JSON.stringify(c.model.data)); check(Physical.valid(encoded),"JSON saved custody round trips")
	check(c.model.valid(encoded),"full campaign save validator accepts physical custody")
	var bad=encoded.duplicate(true); bad.physical_items.bags[c.member_tokens[p.peer_id]].cloth=-1; check(not Physical.valid(bad),"invalid saved negative item count rejected")
	await adapter_checks(p)
	if OS.get_environment("FLOOR_PROTOCOL_QA_STOP")=="care": await finish(); return
	if not is_instance_valid(game): return
	await facility_checks(p)
	check(preload("res://scripts/dialogue/dialogue_pace.gd").SPEECH_RATE==1.2,"prior 1.2x dialogue pace retained")
	check(ResourceLoader.exists("res://scripts/campaign/repair_surveillance_cg.gd"),"prior surveillance CG retained in exported package")
	finish()
func approach_target(p,target) -> bool:
	if not is_instance_valid(target): return false
	var points=[c.ORIGIN+target.get_meta("approach",target.position)]
	for offset in [Vector3(0,-1,1),Vector3(0,-1,-1),Vector3(1,-1,0),Vector3(-1,-1,0)]: points.append(target.global_position+offset)
	for at in points:
		p.global_position=at; p.inventory.action_until=0; aim_at(p,target.global_position); await physics_frame
		if Physical.aimed(p,target,4.6) and c.Reach.accessible(p,target): return true
	return false
func adapter_checks(p):
	# Stage individual transactions on actual production-map colliders. This
	# verifies adapters, without claiming an end-to-end five-day walkthrough.
	var saved=c.model.data.duplicate(true); var token=c.member_tokens[p.peer_id]
	for path in ["D3-01/place","D2-02/load","D2-01/glass","D3-05/front_fit","E-02/medical"]:
		var event=path.get_slice("/",0); var task=path.get_slice("/",1); c.model.data.five_day.event=event; c.public=c.model.public_view()
		if event=="D3-01":
			c.five_day.hospital.initialize(event)
			c.model.data.five_day.world.actors.hospital_logistics.phase="backed_off"
			c.public=c.model.public_view(); c.five_day.hospital.visuals(0)
		if event=="D3-05":
			c.five_day.reinforcement.initialize(event)
			c.public=c.model.public_view(); c.five_day.reinforcement.visuals()
		if event=="E-02": c.five_day.evacuation.initialize(); c.public=c.model.public_view(); c.five_day.evacuation.visuals(0)
		var job=c.five_day.Rules.find_task(c.model.data,task); var target=c.five_day.station_target(str(job.station))
		var found=await approach_target(p,target); check(found,"real aimed handoff surface: "+path)
		var item=Physical.REQUIRED[path]; Physical.bag(c.model.data,token)[item]=1
		p.inventory.equipped="none"; check(not Physical.task_guard(c.five_day,event,task,p.peer_id).is_empty(),"task rejects packed item: "+path)
		p.inventory.equipped=item; p.inventory.action_until=0
		check(Physical.task_guard(c.five_day,event,task,p.peer_id).is_empty(),"task accepts held and aimed item: "+path)
		var yaw=p.yaw; var pitch=p.pitch; p.yaw+=PI; p.pitch=0; check(not Physical.task_guard(c.five_day,event,task,p.peer_id).is_empty(),"task rejects wrong aim: "+path); p.yaw=yaw; p.pitch=pitch
		Physical.effect(c.five_day,event,task,p.peer_id); check(Physical.owned(c.model.data,p.peer_id).get(item,0)==0,"task conserves consumed item: "+path)
	c.model.data=saved.duplicate(true); c.model.data.day=4; c.model.data.five_day.event="D4-02"; c.model.data.five_day.items.medical_kit=true; c.public=c.model.public_view()
	var reserve=c.five_day.preparation.reserve; var target=c.targets.five_lower_stock
	check(await approach_target(p,target),"real reserve has reachable E handoff surface")
	Physical.bag(c.model.data,token).medical_kit=1; p.inventory.equipped="none"; reserve.store_gear("medical_kit",p.peer_id)
	check(not reserve.state().gear.get("medical_kit",false),"reserve rejects packed gear")
	p.inventory.equipped="medical_kit"; p.inventory.action_until=0; reserve.store_gear("medical_kit",p.peer_id)
	check(reserve.state().gear.get("medical_kit",false) and Physical.owned(c.model.data,p.peer_id).get("medical_kit",0)==0,"aimed reserve deposit moves original kit out of bag")
	reserve.request(p.peer_id,"gear_take:medical_kit"); check(not reserve.state().gear.has("medical_kit") and Physical.owned(c.model.data,p.peer_id).get("medical_kit",0)==1,"E reserve withdrawal restores exactly one owned kit")
	var night=c.model.data.five_day
	# Before the patrol, "power" means receipt at the fuel window, not wiring.
	var initial_done=night.done.duplicate(true)
	for early in [true,false]:
		c.model.data.day=2; night.event="D2-03"; night.done={"isolate":true,"power":true}
		night.items.portable_power=true
		if early: night.world.erase("preparation")
		else: night.world.preparation={}
		Physical.bag(c.model.data,token).portable_power=1
		p.inventory.equipped="portable_power"; p.inventory.action_until=0
		reserve.store_gear("portable_power",p.peer_id)
		c.public=c.model.public_view()
		check(c.five_day.charge_blocker_hint({"id":"charge"}).contains("储备箱"),"charger routes the real unit to its early case deposit")
		p.inventory.equipped="none"
		reserve.request(p.peer_id,"gear_take:portable_power")
		check(night.done.has("power") and not reserve.state().gear.has("portable_power") and Physical.owned(c.model.data,p.peer_id).portable_power==1,"D2 withdrawal never reopens a spent fuel tray")
		check(night.world.has("preparation")!=early,"D2 withdrawal does not create a wiring job")
	c.model.data.day=4; night.done=initial_done
	night.event="D4-03"; night.items.portable_power=true
	night.world.preparation={"backup_seconds":37.5,"backup_connected":false}
	Physical.bag(c.model.data,token).portable_power=1
	p.inventory.equipped="none"
	reserve.store_gear("portable_power",p.peer_id)
	check(not night.world.preparation.backup_connected,"a stowed power unit cannot be wired remotely")
	p.inventory.equipped="portable_power"; p.inventory.action_until=0
	reserve.store_gear("portable_power",p.peer_id)
	check(night.world.preparation.backup_connected and night.world.preparation.backup_seconds==37.5 and reserve.state().gear.get("portable_power",false) and not Physical.owned(c.model.data,p.peer_id).get("portable_power",0),"reconnect the unique held supply once, without refilling it")
	night.event="D4-02"; p.inventory.equipped="none"
	night.done.power=true; c.public=c.model.public_view()
	reserve.request(p.peer_id,"gear_take:portable_power")
	check(not night.done.has("power") and not night.world.preparation.backup_connected and night.world.preparation.backup_seconds==37.5,"D4 withdrawal must reopen wiring without spending or filling the unit")
	var restored=c.model.data.duplicate(true); restored.physical_items.erase("migrated"); restored.physical_items.bags[token].medical_kit=0; restored.five_day.world.reserve.gear.medical_kit=true
	c.model.data=restored; Physical.reconcile(c,p.peer_id); check(Physical.owned(c.model.data,p.peer_id).get("medical_kit",0)==0,"legacy migration does not clone stored gear")
	c.model.data=saved.duplicate(true); var f=c.model.data.five_day; f.event="D1-05"; var paper=c.five_day.Rules.find_task(c.model.data,"paper_map")
	for needed in paper.get("needs",[]): f.done[needed]=true
	c.public=c.model.public_view(); Physical.sources(c.five_day)
	check(is_instance_valid(c.five_day.physical_sources.get("D1-05/paper_map/paper_map")),"indexed paper map exists at physical pickup source")
	f.done.paper_map=true; c.public=c.model.public_view(); Physical.sources(c.five_day)
	check(not c.five_day.physical_sources["D1-05/paper_map/paper_map"].visible,"paper pickup source disappears after acquisition")
	if OS.get_environment("FLOOR_PROTOCOL_QA_STOP")=="paper": await finish(); return
	f.event="D3-02"; f.done={"cargo":true}; c.five_day.clinic.initialize("D3-02"); f.world.clinic.collected=true; c.public=c.model.public_view(); c.five_day.clinic.visuals()
	check(await approach_target(p,c.targets.five_medical_trolley),"real medical trolley has aimed crate loading surface")
	Physical.bag(c.model.data,token).clinic_crate=1; p.inventory.equipped="none"; c.perform(p.peer_id,"physical_clinic_load","","hospital_trolley")
	check(not f.world.clinic.get("crate_loaded",false),"trolley refuses a crate still packed in bag")
	p.inventory.equipped="clinic_crate"; p.inventory.action_until=0; c.perform(p.peer_id,"physical_clinic_load","","hospital_trolley"); c.five_day.clinic.visuals()
	check(f.world.clinic.get("crate_loaded",false) and Physical.owned(c.model.data,p.peer_id).get("clinic_crate",0)==0 and c.five_day.clinic.cart.get_child(1).visible,"E seats the original crate on the trolley and removes bag custody")
	check(Physical.task_guard(c.five_day,"D3-02","trolley",p.peer_id).is_empty(),"seated crate allows actual handle pushing with free hands")
	if OS.get_environment("FLOOR_PROTOCOL_QA_STOP")=="clinic": await finish(); return
	var ally=game.players[2]; var found=false
	for offset in [Vector3(0,0,-1.2),Vector3(0,0,1.2),Vector3(1.2,0,0),Vector3(-1.2,0,0)]:
		ally.global_position=p.global_position+offset; aim_at(p,ally.global_position+Vector3.UP*1.2); await physics_frame
		if Physical.peer_target(c,p)==2: found=true; break
	check(found,"real teammate remains targetable for charged powerbank")
	var source=c.phone_power.ensure(p.peer_id); var receiver=c.phone_power.ensure(2); source.bank_uses=1; source.source=""; receiver.bank_uses=0; receiver.source=""
	Physical.bag(c.model.data,token).powerbank=0; c.model.data.supplies.powerbank=0; Physical.reconcile(c,p.peer_id); c.public=c.model.public_view(); p.inventory.equipped="powerbank"; p.inventory.action_until=0
	check(c.campaign_inventory.contents().get("powerbank",0)==1,"backpack displays one partially used bank without double counting")
	source.level=37.
	var give_key=InputEventKey.new(); give_key.physical_keycode=KEY_E; give_key.pressed=true
	var bank_yaw=p.yaw
	p.yaw+=PI
	check(c.phone_power.ready_bank(p),"looking away still offers E to connect a usable bank")
	p.yaw=bank_yaw
	check(not c.phone_power.ready_bank(p) and "递给队友" in Physical.hint(c),"direct teammate aim replaces the charging prompt")
	check(not c.phone_power.input(give_key) and source.bank_uses==1 and source.source=="","early E leaves the last use for the handoff")
	check(Physical.transfer(c,p.peer_id,2,"powerbank") and source.bank_uses==0 and receiver.bank_uses==1,"charged powerbank transfers its remaining use without a new battery")
	check(Catalog.contents(c.public,2).get("powerbank",0)==1 and Catalog.contents(c.public,p.peer_id).get("powerbank",0)==0,"charged bank ownership survives public inventory snapshots")
	source.bank_uses=1; source.source="bank"; Physical.reconcile(c,p.peer_id); c.public=c.model.public_view(); p.inventory.equipped="powerbank"; p.inventory.action_until=0
	check("正在给手机充电" in Physical.hint(c) and not Physical.transfer(c,p.peer_id,2,"powerbank"),"connected powerbank refuses transfer")
	source.source=""
	check("队友手里的充电宝" in Physical.hint(c) and not Physical.transfer(c,p.peer_id,2,"powerbank") and receiver.bank_uses==1 and source.bank_uses==1,"an occupied partial bank cannot be overwritten or spend the sender's charge")
	source.source="bank"
	Physical.bag(c.model.data,token).powerbank=1; c.model.data.supplies.powerbank=1; c.sync_state()
	check("递给队友" in Physical.hint(c) and Physical.transfer(c,p.peer_id,2,"powerbank"),"a sealed spare still passes while both opened banks are occupied")
	var received=Physical.bag(c.model.data,c.member_tokens[2])
	check(received.powerbank==1 and c.model.data.supplies.powerbank==1 and source.source=="bank" and source.bank_uses==1 and receiver.bank_uses==1 and p.inventory.equipped=="none","only the sealed spare changes owner")
	received.powerbank=0; c.model.data.supplies.powerbank=0
	f.event="D5-07"; f.injury={"actor":p.peer_id,"token":token,"time":600,"part":"前臂","treated":true}; c.model.data.supplies.water=0
	c.five_day.preparation.reserve.state().goods.water=1; c.five_day.medical_care.initialize(); Physical.reconcile(c,p.peer_id); c.public=c.model.public_view(); c.five_day.medical_care.visuals()
	var care=c.five_day.medical_care; p.inventory.equipped="none"; p.inventory.action_until=0
	check(await approach_target(p,c.targets.five_care_water),"real bedside water has reachable pickup surface")
	care.supplies.request(p.peer_id,"five_care_water")
	check(care.state().get("water_reserved",false) and c.five_day.preparation.reserve.state().goods.water==0 and Physical.owned(c.model.data,p.peer_id).get("care_water",0)==1,"bedside pickup allocates exactly one actual reserve bottle")
	check(not Physical.task_guard(c.five_day,"D5-07","comfort",p.peer_id).is_empty(),"giving patient water requires manually selected bottle")
	care.effect("comfort",{"id":p.peer_id})
	check(care.state().water_spent and Physical.owned(c.model.data,p.peer_id).get("care_water",0)==0 and c.five_day.preparation.reserve.state().goods.water==0,"patient consumes reserved bottle once without double spending")
	check(not care.supplies.available("water"),"consumed bedside bottle cannot be picked up again")
	care.state().comfort_method="position"; check(Physical.task_guard(c.five_day,"D5-07","comfort",p.peer_id).is_empty(),"posture assistance remains available without an item")
	p.inventory.equipped="none"; p.inventory.action_until=0
	check(not Physical.task_guard(c.five_day,"D5-07","record",p.peer_id).is_empty(),"writing medical record requires the original held card")
	Physical.bag(c.model.data,token).medical_card=1; p.inventory.equipped="medical_card"
	var record_task=c.five_day.Rules.find_task(c.model.data,"record")
	check(await approach_target(p,c.five_day.station_target(str(record_task.station))),"medical record has an actual aimed writing surface")
	check(Physical.task_guard(c.five_day,"D5-07","record",p.peer_id).is_empty(),"held original medical card allows aimed recording")
	c.model.data=saved; c.phone_power.ensure(p.peer_id); c.phone_power.ensure(2); c.public=c.model.public_view(); p.inventory.equipped="none"
func facility_checks(p):
	# Production facility functions on real actors; map stations are aliased.
	var old_active=c.active; var old_state=game.state.duplicate(true); var old_targets=game.world.targets.duplicate(); var ally=game.players[2]
	var one=p.inventory.snapshot(); var two=ally.inventory.snapshot(); c.active=false
	p.inventory.counts.fuse=2; ally.inventory.counts.fuse=0; game.state.team_fuses=2
	p.inventory.tape_ids=["tape_1"]; ally.inventory.tape_ids=[]; game.state.tapes=["tape_1"]
	var found=false
	for offset in [Vector3(0,0,-1.2),Vector3(0,0,1.2),Vector3(1.2,0,0),Vector3(-1.2,0,0)]:
		ally.global_position=p.global_position+offset; aim_at(p,ally.global_position+Vector3.UP*1.2); await physics_frame
		if Physical.peer_target(c,p)==2: found=true; break
	check(found,"facility adapter uses real teammate ray")
	p.inventory.equipped="none"; p.inventory.action_until=0
	check(not Physical.facility_give(p,"fuse"),"facility refuses packed fuse transfer")
	p.inventory.equipped="fuse"
	check(Physical.facility_give(p,"fuse") and p.inventory.amount("fuse",p)==1 and ally.inventory.amount("fuse",ally)==1 and game.state.team_fuses==2,"facility fuse transfer conserves personal and team counts")
	p.inventory.equipped="tapes"; p.inventory.action_until=0
	check(Physical.facility_give(p,"tapes") and p.inventory.tape_ids.is_empty() and ally.inventory.tape_ids==["tape_1"] and game.state.tapes==["tape_1"],"recording transfers original ID while team evidence persists")
	check(not Physical.facility_give(p,"tapes"),"recording cannot be duplicated by repeated give")
	var snapshot=ally.inventory.snapshot(); ally.inventory.tape_ids=[]; ally.inventory.restore(snapshot,float(game.state.elapsed))
	check(ally.inventory.tape_ids==["tape_1"],"recording IDs survive inventory snapshot restoration")
	ally.global_position+=Vector3(5,0,0)
	var target=c.targets.five_lower_stock
	var station={"area":target,"position":target.global_position}
	game.world.targets.power=station; game.world.targets.supply_qa=station
	check(await approach_target(p,target),"facility adapters have actual aimed collider")
	game.state.power_done=false; game.state.fuses_installed=false; game.state.fuses_inserted=0; game.state.repair_next=0
	p.inventory.equipped="none"; p.inventory.action_until=0; game._action(p.peer_id,"repair_digit","1")
	check(not game.state.fuses_installed and game.state.team_fuses==2,"calibration cannot silently consume shared fuses")
	p.inventory.equipped="fuse"; game._action(p.peer_id,"install_fuse","")
	check(game.state.fuses_inserted==1 and p.inventory.amount("fuse",p)==0 and game.state.team_fuses==1,"E insertion consumes exactly the actor's held fuse")
	game.state.containers={"supply_qa":{"items":{"fuse":1},"revision":0}}; game.state.searched={"supply_qa":p.peer_id}
	p.inventory.action_until=0; p.inventory.equipped="none"; p.storage_key="supply_qa"; p.inventory.bag_open=true
	game.storage.action(p,"container_transfer","take:supply_qa:fuse:1")
	check(p.inventory.amount("fuse",p)==0 and p.storage_key.is_empty(),"container selection closes bag without remotely acquiring item")
	var yaw=p.yaw; p.yaw+=PI; p.inventory.action_until=0; game.storage.action(p,"container_collect","supply_qa")
	check(p.inventory.amount("fuse",p)==0,"container E rejects wrong aim")
	p.yaw=yaw; game.storage.action(p,"container_collect","supply_qa")
	check(p.inventory.amount("fuse",p)==1 and game.state.containers.supply_qa.items.fuse==0 and game.state.team_fuses==2,"aimed E withdraws original fuse to personal inventory")
	game.state=old_state; game.world.targets=old_targets; c.active=old_active; p.inventory.restore(one,float(game.state.elapsed)); ally.inventory.restore(two,float(game.state.elapsed))
func aim_at(p,target: Vector3):
	var d=(target-p.global_position-Vector3.UP*1.64).normalized(); p.yaw=atan2(-d.x,-d.z); p.pitch=asin(d.y); p.rotation.y=p.yaw; 
	if is_instance_valid(p.camera): p.camera.position=Vector3.UP*1.64; p.camera.rotation=Vector3(p.pitch,0,0)
func finish():
	var file=FileAccess.open(output.path_join("report.json"),FileAccess.WRITE); file.store_string(JSON.stringify({"checks":checks,"failures":failures,"fiveDayMenuStart":menu_started,"scope":"Production map, manual pliers and teammate custody, asset geometry and saved quest grants"},"  ")); file.close()
	if is_instance_valid(game):
		if DisplayServer.get_name()!="headless": RenderingServer.force_draw(false)
		# This fixture is about to free its manual scene. Do not schedule a new
		# residential preload on the final return to menu.
		if current_scene==game: current_scene=null
		game.return_menu(); await game.campaign_loading.drain_requests()
		await process_frame
		if DisplayServer.get_name()!="headless": RenderingServer.force_draw(false)
		game.free()
	preload("res://scripts/asset_library.gd").cache.clear()
	preload("res://scripts/asset_library.gd").material_cache.clear()
	for i in 8:
		await process_frame
		if DisplayServer.get_name()!="headless": RenderingServer.force_draw(false)
	quit(0 if failures.is_empty() else 1)

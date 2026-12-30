extends SceneTree
var checks=[]
var failures=[]
var game
var c
var p
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func shot(label: String):
	if DisplayServer.get_name()=="headless": return
	c.survival.tick(0); c.handbook.tick(); c.campaign_inventory.tick()
	c.prompt.text=""; c.crosshair.hide(); c.title.hide(); c.objective.hide(); c.notice.hide()
	if not c.active: c.phone_facility.tick(0)
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/evmeshpro-"+label+".png")
func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame; await process_frame
	game.pointer=load("res://dev/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-evmeshpro.json"; game.start_campaign(false)
	game.set_physics_process(false); p=game.local_player; p.set_physics_process(false)
	c.set_process(false); c.residential_life.set_process(false); c.household_view.update()
	game.pointer.focused=true; game.pointer.engaged=true
	await process_frame; await process_frame
	var box=c.actions.textbox
	box.show(); box.present("测试员","中文逐字显示 [img] [WAVE]原样[/WAVE]","plain")
	await create_timer(.12).timeout
	check(box.body.visible_characters>0 and box.body.visible_characters<box.body.get_total_character_count(),"Chinese text reveals progressively")
	check(box.body.get_parsed_text()==box.source_text,"player text cannot inject BBCode or animation")
	check(box.complete() and box.body.visible_characters==-1,"skip reveals complete line")
	box.present("测试员","[WAVE]波浪[/WAVE][SCALE]缩放[/SCALE][RAINBOW]彩虹[/RAINBOW][ROTATE]旋转[/ROTATE]","effects",false,true)
	check(box.body.get_parsed_text()=="波浪缩放彩虹旋转" and box.body.custom_effects.size()==4,"four EvMeshPro effects registered")
	box.hide()
	for key in ["hospital_reception","hospital_pharmacy","diner_service","laundry_service","gas_service","civic_security","civic_water","civic_abandoned","civic_park","parcel_desk","records","pet_keeper","neighbor_0","neighbor_1","neighbor_2","neighbor_3","neighbor_4","neighbor_5"]:
		if not c.targets.has(key): check(false,key+" target exists"); continue
		var actor=c.actions.DialogueActor.for_station(c,key)
		check(is_instance_valid(actor),key+" resolves actual animated speaker")
		if not is_instance_valid(actor): continue
		actor.show(); var yaw=actor.rotation.y; var at=actor.global_position
		p.global_position=at+Vector3(.7,0,-1.9); p.camera.rotation=Vector3.ZERO
		c.actions.begin(key); c.actions.reply("请先核对登记信息。我们会在这里等你。"); box.details("","E 继续交谈 · 空格 显示全文 · Esc 结束")
		await process_frame; await process_frame
		var toward=c.actions.camera.global_position-actor.global_position; toward.y=0
		check(actor.global_basis.z.normalized().dot(toward.normalized())>.999,key+" faces active camera while animated")
		check(actor.global_position.distance_to(at)<.001,key+" preserves world position")
		if key=="hospital_reception":
			box.complete(); await shot("hospital")
			c.actions.camera.global_position=at+Vector3(-2,1.65,-.8); actor.rotation.y=.4
			await process_frame; await process_frame
			toward=c.actions.camera.global_position-actor.global_position; toward.y=0
			check(actor.global_basis.z.normalized().dot(toward.normalized())>.999,"camera tracking overrides competing scene yaw")
		c.actions.finish()
		check(absf(angle_difference(actor.rotation.y,yaw))<.001 and not is_instance_valid(actor.dialogue_camera),key+" restores facing on close")
	c.actions.begin("phone"); c.actions.reply("这里是社区值守台，请讲。")
	check(not is_instance_valid(c.actions.dialogue_actor) and box.visible,"telephone shares textbox without binding unrelated NPC")
	c.actions.finish()
	c.handbook.open("dialogue"); game.speech.Textbox.history(c.panel_body,"对话测试员","已登记。中文与 [color=red]输入[/color] 按原文保存。")
	await shot("history"); c.close_panel()
	for stage in ["convoy","intake"]:
		c.model.data.stage=stage; c.public=c.model.public_view(); c.update_stage(true)
		await process_frame; await process_frame
		for key in (["convoy_0"] if stage=="convoy" else ["register","medical","meal"]):
			c.actions.begin(key); await process_frame; await process_frame
			var actor=c.actions.dialogue_actor
			check(is_instance_valid(actor),key+" resolves stage speaker")
			if is_instance_valid(actor):
				var toward=c.actions.camera.global_position-actor.global_position; toward.y=0
				check(actor.global_basis.z.normalized().dot(toward.normalized())>.999,key+" faces camera")
			c.actions.finish()
	c.model.data.stage="facility"; c.public=c.model.public_view(); c.enter_facility()
	game.set_physics_process(false)
	game.director.automatic=false; game.monsters.automatic=false; game.state.rules=[]; game.state.reception_done=false
	p=game.local_player; p.set_physics_process(false); p.position=Vector3(-9.,0.,12.54)
	game.pointer.focused=true; game.pointer.engaged=true; game.hud.rules_visible=false
	await physics_frame; await physics_frame
	game.reception.begin(); await process_frame; await process_frame
	check(game.reception.talking and game.reception.textbox.visible,"reception uses EvMeshPro presentation")
	if game.reception.talking:
		game.reception.textbox.complete(); await shot("reception")
		var actor=game.world.reception_npc; var toward=game.reception.camera.global_position-actor.global_position; toward.y=0
		check(actor.global_basis.z.normalized().dot(toward.normalized())>.999,"reception animated visitor faces camera")
	game.reception.finish(true)
	game.speech.emit_line("visitor","来访员工","请核对我的预约。")
	p.camera.look_at(game.world.reception_npc.global_position+Vector3.UP*1.5)
	await process_frame; await process_frame; await process_frame
	check(game.speech.captions.has("visitor"),"nearby speech uses same textbox")
	await shot("ambient")
	game.state.speech.clear(); game.speech.pending.clear(); game.speech.next_idle=INF
	await process_frame; await process_frame
	check(game.speech.captions.is_empty() and game.speech.facing.is_empty(),"expired speech releases caption and facing")
	game.return_menu(); await process_frame
	check(not game.reception.overlay.visible and not box.visible,"menu clears conversation UI")
	FileAccess.open("res://qa/evmeshpro-report.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	game.free(); await process_frame; quit(0 if failures.is_empty() else 1)

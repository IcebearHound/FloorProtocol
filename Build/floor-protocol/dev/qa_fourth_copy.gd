extends "res://dev/qa_maintenance.gd"
## Receipts are fixtures. Exercise the real result canvas, unhandled keys,
## mouse capture on the wet fold, details, focus and both original endings.
const Record=preload("res://scripts/campaign/meter_record.gd")
const Result=preload("res://scripts/campaign/facility_closeout.gd")

func run():
	root.unfocusable=true
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): quit(2); return
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign
	for probe in [rail,floor_test]:
		probe.game=game; probe.output_dir=dir; root.add_child(probe)
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true
	game.phase="result"; game.hud.canvas.show()
	await journey("seal","seam")
	await journey("strip","bowl")
	await journey("","bowl")
	game.hud.clear_menu()
	await process_frame; await process_frame
	print("FOURTH_COPY ",floor_test.checks.size()," checks ",floor_test.failed," failures")
	game.request_quit()

func photo(label: String):
	if DisplayServer.get_name()=="headless": return
	await process_frame; await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(dir.path_join(label+".webp"),false,.95)==OK,"render "+label)

func drag_paper(card: Control):
	var from=card.get_global_transform_with_canvas()*Vector2(236,209)
	var to=from-Vector2(0,185)
	for i in 8:
		var where=from.lerp(to,clampf((i-1.)/5.,0.,1.))
		var e
		if i in [0,7]:
			e=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.pressed=i==0
		else:
			e=InputEventMouseMotion.new(); e.button_mask=MOUSE_BUTTON_MASK_LEFT
		e.position=where; e.global_position=where
		root.push_input(e,true)
		await process_frame
		if i==4: await photo("crease")
	await process_frame

func journey(verb: String,kind: String):
	var book=c.State.new(); book.begin(1000043)
	book.data.stage="complete"
	book.data.route="elevator"
	book.data.outcome="末班车驶离站台。所有乘客均已完成交接。"
	book.data.facility_closeout={"train_checks":3,"registered_aboard":1,"transfer_aboard":0,"grade":"A / 可靠员工","facility_seconds":875}
	check(not Result.present(book.data).has("ninth"),"older shifts have no duplicate")
	if not verb.is_empty():
		var attendance={"at":73.44,"signed":"房主"}
		if verb=="seal": attendance["spent"]=371.65
		var finish={"spare_09":attendance,"elapsed":875.3,"shift_grade":book.data.facility_closeout.grade}
		book.data.facility_closeout=Result.at_completion(book.data.facility_closeout,finish)
		var stub=Result.present(book.data).get("ninth",{})
		check(stub.get("on")==73 and (stub.get("off")==371 if verb=="seal" else not stub.has("off")) and not stub.has("signed"),"two punched times without staff names")
		var broken_stamp={"ninth_start":68,"ninth_end":54,"facility_seconds":72}
		check(not Result.sanitize(broken_stamp).has("ninth_start"),"reject out-of-order signatures")
	if kind=="bowl": book.fact("morning_bowl","SAFE-07","早餐")
	else:
		book.data.five_day.branches.donation="donate"
		book.fact("line_receipt","SAFE-07","夏禾")
		book.fact("line_brake","07 回线","接通")
		book.fact("morning_stub","SAFE-07","早餐")
	check(not Result.present(book.data).has("water_bill"),"no invented bill on an older shift")
	for action in ["take","copy","heard",verb]:
		if action.is_empty(): break
		var receipt=Record.receipt(book.data,action)
		book.fact(receipt[0],receipt[1],receipt[2])
	var original=book.data.duplicate(true)
	c.apply_completed_result(book.data)
	var h=game.hud
	h.show_result()
	await process_frame; await process_frame
	await enter_carriage()
	var stage=h.carriage.set_piece
	var paper=h.carriage.bill
	var size=root.get_visible_rect().size
	var image=Vector2(stage.view.size)
	check(absf(size.aspect()-image.aspect())<.002,"the window in the carriage has the real display aspect")
	var center=stage.camera.unproject_position(Vector3(.5,0,-1.5))
	var normalized=900./minf(size.y,size.x/1.6)
	var x=(center.x/image.x-.5)*size.x*normalized
	check(absf(x-150./tan(deg_to_rad(26.)))<1.,"keepsake aligns with centered controls")
	check(stage.kind==kind and is_instance_valid(h.carriage.target),"the other keepsake still belongs to this carriage")
	if kind=="seam":
		var change=h.menu_controls.get_node_or_null("ExchangeKeepsake")
		if not check(is_instance_valid(change),"one receipt keeps both the cloth and the breakfast"): return
		await click(change)
		await click(h.carriage.target); await create_timer(.94).timeout
		check(stage.kind=="stub" and stage.examining and stage.lean==1.,"the breakfast can still be joined")
		await click(change)
		check(stage.kind=="seam" and not stage.examining and is_instance_valid(stage.hem),"the thread survives the exchange")
	if verb=="":
		await tap(KEY_J)
		check(not is_instance_valid(paper) and not h.carriage.reading() and not h.menu_controls.has_node("LastWaterBill"),"an abandoned slip has no fourth copy")
		return
	if not check(is_instance_valid(paper),"both finished decisions supply a copy"): return
	check(paper.old.black=="0256" and paper.old.red==Record.tenth(original) and paper.old.sealed==(verb=="seal"),"same four drums, red tenth and choice as the house")
	var broken=original.duplicate(true); broken.stage="home"
	check(Record.closing_copy(broken).is_empty(),"no end receipt during a shift")
	broken.stage="complete"
	broken.evidence[Record.SEAL if verb=="strip" else Record.PARTS]={}
	check(Record.closing_copy(broken).is_empty(),"contradictory finishes produce no epilogue")
	await click(h.carriage.target)
	await create_timer(.93).timeout
	check(stage.examining,"original prop opened")
	await photo("carriage-"+verb)
	if verb=="seal": await tap(KEY_J)
	else: await click(paper.jump)
	if not check(h.carriage.reading() and paper.turn.has_focus() and not h.carriage.target.visible and stage.details,"only the copy receives input"): return
	check(not paper.opened and not paper.turn.accessibility_name.contains("一百升"),"no hidden text announced before lifting")
	await photo("receipt-"+verb)
	if verb=="strip": await drag_paper(paper.tug)
	else: await click(paper.turn)
	await create_timer(.79).timeout
	check(paper.opened and paper.depth==1. and paper.turn.accessibility_name.contains("一百升"),"the fourth copy and its spoken text agree")
	check(paper.reply()[0].contains("铜") and stage.examining,"no click through the paper")
	await photo("reveal-"+verb)
	await click(paper.turn)
	await create_timer(.75).timeout
	check(not paper.opened and paper.depth==0.,"a second lift puts the carbon back")
	await tap(KEY_ESCAPE)
	check(not h.carriage.reading() and paper.jump.has_focus() and stage.examining and h.carriage.target.visible,"escape restores focus and the exact prop")
	await click(h.closeout_more); await tap(KEY_J); await tap(KEY_E)
	check(h.closeout_expanded and not h.carriage.reading() and stage.examining,"no spill into the existing details")
	check(h.closeout_more.accessibility_description.contains("01:13"),"attendance stub also reaches accessibility text")
	await photo("stub-"+verb)
	await tap(KEY_ESCAPE)
	await tap(KEY_J); await tap(KEY_J)
	check(not h.closeout_expanded and not h.carriage.reading() and not h.menu_controls.get_node("LastWaterBill").disabled,"J can reopen and close the final page")
	check(book.data==original,"presentation never rewrites evidence or the frozen grade")

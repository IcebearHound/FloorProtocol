extends "res://dev/qa_maintenance.gd"
## Presentation drill only. Supply FLOOR_PROTOCOL_QA_DIR for stills; run once
## on the unified candidate. No seed, player save or authority branch required.
const Film=preload("res://scripts/campaign/last_frame.gd")
const Lost=preload("res://scripts/campaign/lost_departure.gd")

func run():
	root.unfocusable=true
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-last-shift.cfg"
	root.add_child(game)
	await process_frame; await process_frame
	for probe in [rail,floor_test]:
		probe.game=game; probe.output_dir=dir; root.add_child(probe)
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true
	game.hud.clear_menu()
	game.phase="result"
	game.hud.fit_canvas()
	game.hud.canvas.show()
	for tag in ["early","companion","south","erased","standin","off_duty"]:
		await screen(tag)
	await window_handover()
	await interrupted()
	print("LAST_SHIFT ",floor_test.checks.size()," checks; ",floor_test.failed," failures")
	game.request_quit()

func still(tag: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(dir.path_join(tag+".webp"),false,.95)==OK,"still "+tag)

func controller(button: int):
	for down in [true,false]:
		var e=InputEventJoypadButton.new()
		e.button_index=button; e.pressed=down
		root.push_input(e,true)
		await process_frame

func screen(tag: String):
	var h=game.hud
	var lost=tag in ["early","companion"]
	var receipt={"finale":tag,"premiere":true,"subject":"槐荫里夜班员","serial":"S-321","keepsake":"seam","overview":[["楼层","07"]]}
	if tag=="companion": receipt.appearance="cast/psx/Character_Female_04"
	var before=receipt.duplicate(true)
	var film
	var again
	if lost:
		h.menu_controls=Control.new()
		h.canvas.add_child(h.menu_controls)
		var end=Lost.new()
		again=Lost.replay_button(end.play)
		h.menu_controls.add_child(again)
		end.install(h,h.menu_controls,receipt,[again])
		film=end.get_node("LastShiftFilm")
	else:
		game.state.campaign_closeout=receipt
		game.state.result="success"
		h.show_result()
		film=h.carriage.film
		again=h.carriage.replay
	await process_frame; await process_frame
	if not check(is_instance_valid(film) and film.finale==tag and not again.is_visible_in_tree(),"only the film can take input: "+tag): return
	if tag=="companion": check(film.twin=="double_bob","projection follows the public band portrait")
	if tag=="off_duty":
		check(film.handover=="stitches" and film.art.get("stitches") is Texture2D and film.t<0.,"the returned canvas precedes dawn")
		await still("off_duty-stitches")
	for key in (["pulse","double_bob"] if tag=="companion" else Film.PLATES[tag]):
		check(film.art[key] is Texture2D,tag+": "+key)
	await tap(KEY_ESCAPE)
	await tap(KEY_SPACE)
	check(is_instance_valid(film) and film.skip_hold.started<0,"a tap does not skip")
	var deadline=Time.get_ticks_msec()+46000
	var gates=0
	var next=1.6
	var knocks=0
	while is_instance_valid(film) and Time.get_ticks_msec()<deadline:
		knocks=film.knocks
		if film.waiting:
			await still(tag+"-stop"+str(gates))
			var held=film.t
			await tap(KEY_SPACE)
			check(film.waiting and film.t==held and film.action==gates,"Space cannot double as a stopped-frame gesture")
			await tap(KEY_J)
			check(film.waiting and film.t==held,"J cannot steal a stopped frame")
			if gates==1 or tag=="erased": await click(film)
			elif gates==2 or tag=="standin": await controller(JOY_BUTTON_A)
			else: await tap(KEY_ENTER)
			gates+=1
			if not check(not film.waiting and film.action==gates,"one action: "+tag+str(gates)): break
		elif film.t>=next:
			await still(tag+"-frame"+str(roundi(next*10)))
			next+=3.
		await process_frame
	check(gates==Film.STOPS.get(tag,[]).size(),"all gestures performed: "+tag)
	check(knocks==(3 if tag=="off_duty" else 0),"knock count: "+tag)
	if not check(not is_instance_valid(film) and again.is_visible_in_tree(),"end releases the projection: "+tag): return
	if not lost:
		check(not h.carriage.set_piece.examining,"no input leaks to the old keepsake")
		check(h.carriage.set_piece.other.get_child(1).text.contains("接班")== (tag=="off_duty"),"the cloth holds the earned message")
	await click(again)
	await process_frame
	check(has_group("last_shift_film"),"local replay: "+tag)
	await key_event(KEY_SPACE,true)
	var until=Time.get_ticks_msec()+4500
	while has_group("last_shift_film") and Time.get_ticks_msec()<until: await process_frame
	await key_event(KEY_SPACE,false)
	check(not has_group("last_shift_film") and again.is_visible_in_tree() and before==receipt,"skip and replay leave the receipt intact")
	h.clear_menu()
	await process_frame; await process_frame

func window_handover():
	var panel=Control.new()
	game.hud.canvas.add_child(panel)
	var frame=Film.new()
	frame.install(game.hud,panel,{"finale":"off_duty","keepsake":"window"},func(): pass)
	await process_frame; await process_frame
	check(frame.handover=="signature" and frame.art.get("signature") is Texture2D and not frame.art.has("stitches"),"undonated cloth never reappears")
	await still("off_duty-signature")
	panel.queue_free()
	await process_frame; await process_frame

func interrupted():
	var h=game.hud
	var parent=Control.new()
	h.canvas.add_child(parent)
	var frame=Film.new()
	var calls=[]
	frame.install(h,parent,{"finale":"early"},func(): calls.append(1))
	await process_frame
	parent.queue_free()
	await process_frame; await process_frame
	check(not is_instance_valid(frame) and calls.is_empty() and not has_group("last_shift_film"),"a scene change has no stale completion callback")

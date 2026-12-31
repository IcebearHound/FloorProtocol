extends SceneTree
## Small projection-room check for the real loader, decoder, input and cancellation.
## For a real transition, use Start-MetroPreview.ps1 -Stage Arrival -CheckViews.
const Loader=preload("res://scripts/campaign/loading_screen.gd")
const Movie=preload("res://scripts/campaign/safe07_film.gd")

class Theatre extends Node:
	var phase="playing"
	var quitting=false
	var ui_block=false
	var authority=true
	# This projection room stands in for an already assembled intake floor.
	var facility_ready=true
	var paused=false
	var failure=false
	var active=true
	var public={"stage":"home","code":627,"five_day":{"history":[]}}
	var handbook={"phone":{"camera_app":null}}
	var hud={"theme":null,"canvas":CanvasLayer.new(),"menu_controls":null}
	var panel=Control.new()
	var menu_stage=Node.new()
	var focused=true
	var suspended=false
	var releases=0
	var campaign
	var pointer
	var sound
	func _ready():
		campaign=self; pointer=self; sound=self
		add_child(menu_stage); add_child(hud.canvas); add_child(panel); panel.hide()
	func prepare_field_props(): pass
	func hold_breath(_weight): pass
	func effect(key,_volume,_pitch):
		if key=="lift_seal": releases+=1
	func owns_focus(): return focused
	func suspend(): suspended=true
	func resume_from_ui(): suspended=false
	func refresh(): suspended=false

var game=Theatre.new()
var loader=Loader.new()
var errors=[]
var old_street: WeakRef
var old_heat: WeakRef
var capture_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func _initialize():
	run.call_deferred()

func check(ok: bool,what: String):
	if not ok: errors.append(what)

func save_frame(tag: String):
	if capture_dir.is_empty() or "--captures" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(capture_dir.path_join("film-"+tag+".png"))==OK,"capture "+tag)

func key(code: Key,pressed: bool=true,echo: bool=false):
	var event=InputEventKey.new()
	event.pressed=pressed; event.keycode=code; event.echo=echo
	root.push_input(event)

func hold_skip(film):
	var start=Time.get_ticks_msec()
	key(KEY_SPACE)
	await create_timer(.43).timeout
	key(KEY_SPACE,true,true)
	check(film.phase==Movie.SHOWING and not film.skipped,"repeat neither submits nor cancels a hold")
	while film.phase==Movie.SHOWING and Time.get_ticks_msec()-start<1600: await process_frame
	check(film.skipped and loader.busy and Time.get_ticks_msec()-start>=1000,"one full hold skips before release and keeps the latch")
	key(KEY_SPACE,false)

func street(blocks: int):
	var map=Node3D.new()
	game.add_child(map)
	for i in blocks:
		var block=Node3D.new()
		map.add_child(block)
		for j in 24: block.add_child(Node3D.new())
	old_street=weakref(map)
	return map

func play(blocks: int=1):
	game.public.stage="intake"; game.public.five_day.history=["E-02"]
	var former=street(blocks)
	var camera=game.handbook.phone.camera_app
	camera.source_roots=[former]
	camera.ensure_sensor(true,former.get_world_3d())
	var heat=camera.sensors[true]
	old_heat=weakref(heat.view)
	for i in blocks: heat.stage.add_child(Node3D.new())
	loader.leave_street(former)
	check(loader.departing_heat==old_heat.get_ref() and heat.view.render_target_update_mode==SubViewport.UPDATE_DISABLED and camera.sensors.is_empty() and camera.source_roots.is_empty(),"old thermal view no longer draws or belongs to the live phone")
	var film=loader.arrival_film
	check(is_instance_valid(film) and loader.busy and game.ui_block and game.suspended,"input lock on arrival")
	await process_frame
	await process_frame
	check(not old_street.get_ref() or not old_street.get_ref().is_inside_tree(),"only the new physics world is live")
	return film

func settled():
	var start=Time.get_ticks_msec()
	while loader.busy and Time.get_ticks_msec()-start<5000: await process_frame
	check(not loader.busy and not loader.visible and not is_instance_valid(loader.arrival_film),"retire projection")
	check(not old_street.get_ref(),"no retired street left after a skip or cancellation")
	check(not old_heat or not old_heat.get_ref(),"no retired thermal world after a skip or cancellation")
	check(not game.ui_block and not game.suspended and not root.disable_3d and loader.panel.visible,"restore viewport and controls")

func run():
	root.add_child(game); game.add_child(loader); loader.setup(game)
	await process_frame
	loader.gate_approach(3.5)
	if DisplayServer.get_name()=="headless":
		game.public.stage="intake"; game.public.five_day.history=["E-02"]
		loader.leave_street(street(1))
		await process_frame
		check(not loader.busy and not is_instance_valid(loader.arrival_film),"no decoder on a headless server")
		check(not old_street.get_ref(),"headless retirement remains immediate")
	else:
		var camera=preload("res://scripts/campaign/phone_camera.gd").new()
		camera.process_mode=Node.PROCESS_MODE_DISABLED
		game.add_child(camera)
		game.handbook.phone.camera_app=camera
		check(not loader.arrival_film.visible and not loader.busy,"keep the gate and the last receipt in view")
		loader.gate_approach(.62)
		check(loader.arrival_film.is_visible_in_tree() and loader.arrival_film.aperture>0.,"shutters in motion")
		loader.gate_approach(0.,true)
		check(not loader.arrival_film.visible and not loader.visible,"never cover a missing passenger")
		loader.gate_approach(.1)
		var film=loader.arrival_film
		check(film.aperture==0. and film.is_visible_in_tree() and not loader.busy,"cover before the old scene retires")
		await save_frame("shut")
		film=await play(500)
		if "--full-reel" in OS.get_cmdline_user_args():
			var marks=[2.3,9.98,26.8,Movie.MEAL_AT+Movie.MEAL_LENGTH*.82,44.,Movie.BEDSIDE_TICKET.y-.3,
				45.625,45.8,46.12,46.83,Movie.LENGTH-1.]
			var shots=marks.size()
			var frames=0
			var start=Time.get_ticks_msec()
			while film.phase==Movie.SHOWING and Time.get_ticks_msec()-start<100000:
				if film.has_picture() and film.position_s>.4: frames+=1
				if not marks.is_empty() and film.position_s>=marks[0]:
					marks.pop_front()
					await save_frame(str(shots-marks.size()))
				await process_frame
			check(frames>120 and marks.is_empty() and not film.skipped and film.serial=="S-627","natural projection and personal ticket")
			print("ARRIVAL_FILM frames=",frames," seconds=",film.position_s," elapsed=",film.elapsed)
			await settled()
			film=await play()
		game.focused=false
		key(KEY_SPACE)
		game.focused=true
		key(KEY_SPACE,true,true)
		check(film.phase==Movie.SHOWING and not film.skipped,"ignore background input and key repeats")
		key(KEY_SPACE,false)
		key(KEY_ESCAPE); key(KEY_ESCAPE,false)
		var click=InputEventMouseButton.new()
		click.position=film.picture.position+film.picture.size*Vector2(.91,.92)
		click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true
		root.push_input(click,true)
		click.pressed=false; root.push_input(click,true)
		var pad=InputEventJoypadButton.new()
		pad.button_index=JOY_BUTTON_A; pad.pressed=true
		root.push_input(pad)
		pad.pressed=false; root.push_input(pad)
		check(film.phase==Movie.SHOWING and not film.skipped,"no Escape, mouse hotspot or controller shortcut")
		for i in 2:
			key(KEY_SPACE)
			await create_timer(.56).timeout
			key(KEY_SPACE,false)
		check(film.phase==Movie.SHOWING and not film.skipped,"partial presses cannot accumulate")
		key(KEY_SPACE)
		game.focused=false
		await process_frame; await process_frame
		game.focused=true
		key(KEY_SPACE,true,true)
		await create_timer(1.06).timeout
		key(KEY_SPACE,false)
		check(film.phase==Movie.SHOWING and not film.skipped,"focus loss cancels a hold until a fresh press")
		await hold_skip(film)
		await settled()
		film=await play(500)
		var ticket=loader.generation
		var before=game.releases
		key(KEY_SPACE)
		loader.cancel()
		key(KEY_SPACE,false)
		await process_frame
		check(ticket!=loader.generation and game.releases==before,"invalidate pending callbacks without a false arrival cue")
		await settled()
		# Simulate a package without a decoder. The ordinary paper instructions
		# must also give control back; don't let a silent player block the door.
		loader.gate_approach(.1)
		if is_instance_valid(loader.arrival_film.player): loader.arrival_film.player.free()
		film=await play()
		await create_timer(.91).timeout
		await save_frame("notice")
		check(not film.has_picture() and film.aperture>.96,"written route without decoder")
		await hold_skip(film)
		await settled()
		check(game.releases==before+1,"one door cue after the written route")
		game.public.five_day.history.clear()
		loader.crossing("intake","槐荫里")
		check(not is_instance_valid(loader.arrival_film) and loader.plate.visible,"ordinary non-trip transfer")
		await settled()
	game.queue_free()
	await process_frame
	if errors.is_empty(): print("SAFE07_FILM_OK")
	else: push_error(str(errors))
	quit(0 if errors.is_empty() else 2)

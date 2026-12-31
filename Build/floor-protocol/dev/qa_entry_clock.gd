extends SceneTree
## Wall-clock entry probe. Keep this independent of game/HUD preloads: even
## referencing the campaign here would warm its script graph before the clock.
## Run with a fresh development profile. Optionally copy a continuous QA save
## into the sandbox, never the reverse. Frame times are real post-draw gaps.
const SLOT="user://campaign-five-day-v2-dev.json"
const LIMIT_MS=180000

class DeskPointer extends "res://scripts/pointer_policy.gd":
	func owns_focus() -> bool: return true
	# Let the usual click arm movement without ever capturing the desktop.
	func refresh(): pass

var game
var args=OS.get_cmdline_user_args()
var data={}
var failures=[]
var source={}
var frames={}
var span=""
var previous_us=0
var origin=0
var chosen=0
var hover_at=Vector2.ZERO
var book=SLOT
var evidence=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func _initialize(): run.call_deferred()

func check(ok: bool,line: String) -> bool:
	if not ok:
		failures.append(line)
		print("FAIL ",line)
	return ok

func prepare_profile() -> bool:
	if evidence.is_empty() or not args.has("--development") or DisplayServer.get_name()=="headless": return false
	var prefs="user://preferences-five-day-v6-preview.cfg" if OS.has_feature("five-day-original-v6-preview") else "user://preferences.cfg"
	if FileAccess.file_exists(prefs): return false
	for suffix in ["","-case02","-case03"]:
		var path=SLOT.get_basename()+suffix+".json"
		if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak"): return false
	var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	var cfg=ConfigFile.new()
	cfg.set_value("display","fps",60)
	if not path.is_empty():
		var bytes=FileAccess.get_file_as_bytes(path)
		var saved=JSON.parse_string(bytes.get_string_from_utf8())
		if not saved is Dictionary or saved.get("stage","")!="home": return false
		var identity="qa-five-day-continuous-v6".sha256_text()
		var member=saved.get("members",{}).get(identity.sha256_text(),{})
		if not member.has("personal_inventory") or not member.has("position"): return false
		source={"event":saved.five_day.event,"seed":saved.seed,"position":member.position,
			"equipped":member.personal_inventory.equipped,"day":saved.day,
			"hospital":member.get("hospital_landing",false)}
		cfg.set_value("identity","reconnect_token",identity)
		if "--second" in args: book=SLOT.get_basename()+"-case02.json"
		var file=FileAccess.open(book+(".bak" if "--backup" in args else ""),FileAccess.WRITE)
		if not file or not file.store_buffer(bytes): return false
		file.close()
	return cfg.save(prefs)==OK

func observe():
	var now=Time.get_ticks_usec()
	# Time the first fully uncovered game draw, not the progress bar, the
	# first hidden render, or the physics step consumed by the input probe.
	if span=="entry" and not data.has("confirm_to_scene_ms") and game.phase=="playing":
		var loader=game.campaign_loading
		if not loader.visible and not root.disable_3d and is_instance_valid(game.local_player) and game.local_player.camera.current:
			data.confirm_to_scene_ms=elapsed()-chosen
	# The hidden objective HUD once constructed the whole story while its
	# worker was still compiling it. Observe the backing field, not the getter.
	if game.campaign_loading.story_job and is_instance_valid(game.campaign) and game.campaign._five_day!=null and not data.has("premature_story_ms"):
		data.premature_story_ms=elapsed()
		check(false,"story constructed before the script worker joined")
	if not span.is_empty():
		if not frames.has(span): frames[span]=[]
		frames[span].append(now-previous_us)
		if now-previous_us>33333 and span!="entry":
			print("DESK_GAP ",span," t=",elapsed()," us=",now-previous_us,
				" action=",game.menu_stage.pending_action," modal=",game.hud.modal,
				" progress=",game.campaign_loading.progress.value," label=",game.campaign_loading.caption.text)
	previous_us=now

func distribution(gaps: Array) -> Dictionary:
	gaps.sort()
	var n=gaps.size()
	return {"n":n,"fps":n*1000000./gaps.reduce(func(a,b):return a+b,0),
		"p95_ms":gaps[ceili(.95*n)-1]*.001,"p99_ms":gaps[ceili(.99*n)-1]*.001,
		"max_ms":gaps.back()*.001,"over33":gaps.filter(func(x):return x>33333).size(),
		"over50":gaps.filter(func(x):return x>50000).size()}

func elapsed() -> int:
	return Time.get_ticks_msec()-origin

func hover(pos: Vector2):
	var event=InputEventMouseMotion.new()
	event.position=pos; event.global_position=pos
	event.relative=pos-hover_at
	hover_at=pos
	root.push_input(event,true)

func click(pos: Vector2):
	hover(pos)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT; event.position=pos; event.global_position=pos
		event.pressed=down; root.push_input(event,true)

func press(button) -> bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled: return false
	var flag=[false]
	button.pressed.connect(func():flag[0]=true,CONNECT_ONE_SHOT)
	click(button.get_global_transform_with_canvas()*(.5*button.size))
	return flag[0]

func dismiss():
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=KEY_ESCAPE; event.physical_keycode=KEY_ESCAPE; event.pressed=down
		root.push_input(event,true)

func until(condition: Callable,timeout_ms: int=8000) -> bool:
	var stop=elapsed()+timeout_ms
	while not condition.call() and elapsed()<stop: await process_frame
	return condition.call()

func exercise():
	span="actions"
	var start=elapsed()
	var stage=game.menu_stage
	for cycle in 2:
		var until_ms=elapsed()+1800
		while elapsed()<until_ms:
			var rail=stage.buttons[stage.PRIMARY[int((elapsed()-start)/150.)%stage.PRIMARY.size()]]
			hover(rail.get_global_transform_with_canvas()*(rail.size*Vector2(.5+.28*sin(elapsed()*.008),.5)))
			await process_frame
		var at=elapsed()
		if not check(press(stage.buttons.settings),"settings press"): return
		if not check(await until(func():return game.hud.modal=="settings"),"settings opens"): return
		await RenderingServer.frame_post_draw
		data["settings_%d_ms"%cycle]=elapsed()-at
		await create_timer(.5).timeout
		dismiss()
		if not check(await until(func():return game.hud.modal=="" and stage.room_interactive()),"settings closes"): return
		await process_frame
	data.actions_ms=elapsed()-start
	span=""

func choose() -> bool:
	chosen=elapsed()
	var loader=game.campaign_loading
	data.at_click=loader.progress.value
	data.click_ms=chosen
	if not check(press(game.menu_stage.buttons.new),"desk accepts Start"): return false
	if not source.is_empty():
		if not check(await until(func():return game.hud.modal==game.hud.CAMPAIGN_OVERWRITE,30000),"live archive chooser"): return false
		await RenderingServer.frame_post_draw
		var tray=game.hud.modal_controls
		var entry=tray.cards[tray.index].record
		if not check(entry.ready and entry.path==book and entry.backup==("--backup" in args),"saved volume validated"): return false
		data.chose_before_chapter=not is_instance_valid(game.campaign)
		data.chooser_ms=elapsed()-chosen
		chosen=elapsed()
		if not check(press(tray.take),"accept Continue"): return false
	return true

func verify_play():
	var c=game.campaign
	var player=game.local_player
	check(c.active and c.map_kind=="home" and not root.disable_3d,"street and room gameplay active")
	check(c.model.save_path==book,"bound the selected volume")
	data.event=c.public.five_day.event
	data.hand=player.inventory.equipped
	if source.is_empty():
		check(data.event=="D1-01","new volume starts at day one")
	else:
		check(data.event==source.event and c.model.data.seed==source.seed and c.model.data.day==source.day,"event, day and seed restored")
		var pos=source.position
		data.spawn_error_m=player.position.distance_to(Vector3(pos[0],pos[1],pos[2]))
		check(data.spawn_error_m<.8,"position restored")
		check(data.hand==source.equipped,"equipped item restored")
		if source.hospital:
			data.hospital=load("res://scripts/campaign/huaiyin_hospital.gd").contains(c.map,player.position)
			check(data.hospital,"saved inside the hospital and resumed inside it")
	var start=player.position
	var ground=Vector2(start.x,start.z)
	click(root.get_visible_rect().get_center())
	check(game.pointer.gameplay(),"first click arms controls")
	for action in ["forward","back","right"]:
		Input.action_press(action)
		for i in 16:
			await physics_frame
			if Vector2(player.position.x,player.position.z).distance_to(ground)>.08: break
		Input.action_release(action)
		if Vector2(player.position.x,player.position.z).distance_to(ground)>.08: break
	var step=player.position-start
	data.walk_m=Vector2(step.x,step.z).length()
	check(data.walk_m>.05,"physical movement accepted")
	data.moved_ms=elapsed()
	data.click_to_move_ms=data.moved_ms-data.click_ms
	data.confirm_to_move_ms=data.moved_ms-chosen
	if "--clock-photo" in args:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(evidence.path_join("play.png"))

# A D3-02 route marker can still be outside the hospital. Write a real
# indoor save from the live world after, never during, the timed interval.
# Feed route-hospital-save.json to a fresh --case clock --save process.
func clinic_checkpoint():
	if not check(source.get("event","")=="D3-02","clinic checkpoint needs the D3-02 route save"): return
	var c=game.campaign
	var player=game.local_player
	var lobby=c.map.get_node(load("res://scripts/campaign/neighborhood_life.gd").LOBBY)
	var floor_at=lobby.to_global(Vector3(-6.92,.04,8.22))
	player.velocity=Vector3.ZERO
	player.global_position=floor_at
	for i in 18: await physics_frame
	if not check(player.global_position.distance_to(floor_at)<.32 and player.is_on_floor(),"clinic window 02 has a walkable landing"): return
	c.remember_member(1,false)
	if not check(c.model.data.members[c.member_tokens[1]].get("hospital_landing",false),"live snapshot records hospital landing"): return
	if not check(c.model.save_game(),"commit clinic checkpoint"): return
	var target=evidence.path_join("route-hospital-save.json")
	check(DirAccess.copy_absolute(ProjectSettings.globalize_path(book),target)==OK,"copy isolated clinic checkpoint")

func report():
	span=""
	if RenderingServer.frame_post_draw.is_connected(observe): RenderingServer.frame_post_draw.disconnect(observe)
	for part in frames: data[part]=distribution(frames[part])
	print("ENTRY_CLOCK ",JSON.stringify({"times":data,"failures":failures}))

func finish():
	report()
	game.request_quit()

func run():
	if not prepare_profile(): quit(2); return
	root.unfocusable=true
	origin=Time.get_ticks_msec()
	var boot=load("res://scenes/startup.tscn").instantiate()
	root.add_child(boot); current_scene=boot
	await RenderingServer.frame_post_draw
	data.card_ms=elapsed()
	game=await boot.completed
	data.handoff_ms=elapsed()
	game.pointer=DeskPointer.new(); game.pointer.game=game; game.pointer.focused=true
	await RenderingServer.frame_post_draw
	data.menu_ms=elapsed()
	data.engine_menu_ms=Time.get_ticks_msec()
	data.size=str(root.size)
	var stage=game.menu_stage
	if not check(game.boot_ready and stage.camera.current and stage.room_interactive() and stage.buttons.new.is_visible_in_tree(),"interactive desk drawn"): finish(); return
	var loader=game.campaign_loading
	print("CLOCK_DESK ",JSON.stringify(data))
	previous_us=Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(observe)
	var delay=0
	for arg in args:
		if arg.begins_with("--linger-ms="): delay=int(arg.get_slice("=",1))
	if "--traffic" in args: await exercise()
	if delay>0:
		span="idle"
		var stop=elapsed()+delay
		while elapsed()<stop: await process_frame
		span=""
	if "--late-traffic" in args: await exercise()
	if "--exit-desk" in args:
		if not check(press(stage.buttons.exit),"exit press"): finish(); return
		if not check(await until(func():return stage.page=="exit"),"exit panel ready"): finish(); return
		await RenderingServer.frame_post_draw
		var end=game.hud.menu_controls.find_child("EndShift",true,false)
		if not check(press(end) and game.quitting,"menu exit accepted"): finish(); return
		report()
		return
	if "--retry-picker" in args:
		if not check(not source.is_empty() and press(stage.buttons.new),"open the existing ledger"): finish(); return
		if not check(await until(func():return game.hud.modal==game.hud.CAMPAIGN_OVERWRITE,30000),"picker opens before quick retry"): finish(); return
		await RenderingServer.frame_post_draw
		dismiss()
		if not check(await until(func():return stage.room_interactive() and game.hud.modal.is_empty()),"close the ledger before retry"): finish(); return
		await process_frame
	if "--reenter" in args:
		if not await choose(): finish(); return
		if not check(await until(func():return loader.plate.cancel_button.is_visible_in_tree()),"curtain cancellable"): finish(); return
		await process_frame
		if "--during-assembly" in args:
			if not check(await until(func():return is_instance_valid(loader.prepared_map),LIMIT_MS),"map staged before cancel"): finish(); return
		var before_cancel=elapsed()
		dismiss()
		if not check(await until(func():return not loader.visible and stage.room_interactive() and not game.ui_block),"back at desk"): finish(); return
		data.cancel_to_desk_ms=elapsed()-before_cancel
		check(game.players.is_empty() and (not source.is_empty() or not FileAccess.file_exists(SLOT)),"cancel leaves no new save or players")
		await process_frame
	span="entry"
	if not await choose(): finish(); return
	if not check(await until(func():return game.phase=="playing" and not loader.busy and not loader.preloading and not game.pointer.blocked(),LIMIT_MS),"playable before timeout"): finish(); return
	await RenderingServer.frame_post_draw
	span=""
	data.play_ms=elapsed()
	data.engine_play_ms=Time.get_ticks_msec()
	data.start_to_play_ms=data.play_ms-data.click_ms
	data.confirm_to_play_ms=data.play_ms-chosen
	check(data.has("confirm_to_scene_ms") and data.confirm_to_scene_ms<=data.confirm_to_play_ms,"uncovered player camera drawn before the movement check")
	check(loader.resources.has_all(loader.Runtime.STREET_FINISH) and loader.script_job==null and loader.story_job==null,"no pending street compiler on the first playable frame")
	data.cache=loader.startup_package_path
	await verify_play()
	if "--clinic-checkpoint" in args and failures.is_empty(): await clinic_checkpoint()
	finish()

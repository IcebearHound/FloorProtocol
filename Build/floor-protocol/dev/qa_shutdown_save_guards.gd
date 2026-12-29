extends SceneTree
const State=preload("res://scripts/campaign/campaign_state.gd")
const Shutdown=preload("res://scripts/game_shutdown.gd")
const SLOT="user://qa-exit-save.json"

class RejectState extends RefCounted:
	var error="QA 存档写入失败"
	var calls=0
	func save_game() -> bool:
		calls+=1
		return false
class Facility extends Node:
	var writable=false
	var calls=0
	var model: RejectState
	func can_write_rolling_checkpoint(): return writable
	func checkpoint() -> bool:
		calls+=1
		return model.save_game()
class Chapter extends Node:
	var enabled=true
	var active=true
	var facility_story=Facility.new()
	var model=RejectState.new()
	var remembered=false
	func _init():
		facility_story.model=model
		add_child(facility_story)
	func remember_members(persist: bool=true):
		remembered=true
		if persist: model.save_game()
class Hud extends Node:
	var theme=Theme.new()
	var notice=""
	func notify(message,_duration): notice=message
class FakeGame extends Node:
	var hud=Hud.new()
	var campaign=Chapter.new()
	var authority=true
	var quitting=true
	var phase="playing"
	var reject_settings=false
	func _init(): add_child(hud); add_child(campaign)
	func save_settings(): return ERR_CANT_CREATE if reject_settings else OK

func saved_on_exit() -> bool:
	# An in-flight hand save must retire before the final snapshot. A guest
	# never writes the host's archive. Read back with the real save validator.
	var game=FakeGame.new()
	var shutdown=Shutdown.new()
	var state=State.new()
	state.save_path=SLOT
	game.campaign.model=state
	state.begin_five_day(128)
	var revision=13
	state.data.revision=revision-1
	state.save_hand()
	state.data.revision=revision
	var error=shutdown.persist(game)
	var ok=error.is_empty() and state.hand_writer==null and state.pending_leaf==null and game.campaign.remembered
	game.authority=false
	state.data.revision=revision+1
	ok=ok and shutdown.persist(game).is_empty()
	var reader=State.new()
	ok=ok and reader.load_game(SLOT) and not reader.loaded_backup and reader.data.revision==revision
	ok=ok and reader.load_game(SLOT+".bak") and reader.data.revision==revision-1
	game.free()
	shutdown.free()
	return ok

func close_before_first_draw(boot):
	# Queued just after wait_for_card, in the same message queue flush.
	# Closing even earlier would miss the stuck signal subscription.
	if not RenderingServer.frame_post_draw.is_connected(boot.start) or boot.read_job or boot.game:
		push_error("Missed the first card draw wait"); quit(1); return
	var frame=Engine.get_process_frames()
	root.close_requested.emit()
	root.close_requested.emit()
	var stopped=boot.closing and not RenderingServer.frame_post_draw.is_connected(boot.start) and not boot.read_job and not boot.game
	if OS.get_name()=="Windows": stopped=stopped and root.mode==Window.MODE_MINIMIZED and not RenderingServer.render_loop_enabled
	if not stopped:
		push_error("Close did not disarm startup before the first draw"); quit(1); return
	# Allow the current loop to finish, but never count --quit-after as success.
	process_frame.connect(func():
		if Engine.get_process_frames()>frame+1:
			push_error("Waiting for a frame after closing the launch card"); quit(1))
	print("EXIT_BEFORE_FIRST_DRAW passed=true")

func _initialize(): call_deferred("run")
func run():
	if OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty() or FileAccess.file_exists(SLOT) or FileAccess.file_exists(SLOT+".bak"):
		quit(2); return
	if "--before-first-draw" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled: quit(2); return
		var boot=load("res://scenes/startup.tscn").instantiate()
		root.add_child(boot); current_scene=boot
		close_before_first_draw.call_deferred(boot)
		return
	if not saved_on_exit():
		push_error("Final campaign or preceding hand save lost"); quit(1); return
	print("EXIT_ARCHIVE_READBACK_PASSED")
	for scenario in ["settings","campaign","facility","frozen"]:
		var settings_failure=scenario=="settings"
		var game=FakeGame.new(); game.reject_settings=settings_failure
		game.campaign.active=not scenario in ["facility","frozen"]
		game.campaign.facility_story.writable=scenario=="facility"
		var mode=root.mode
		var rendering=RenderingServer.render_loop_enabled
		root.add_child(game); game.process_mode=Node.PROCESS_MODE_DISABLED
		var shutdown=Shutdown.new(); root.add_child(shutdown)
		await shutdown.finish(game,"playing",Node.PROCESS_MODE_INHERIT)
		var ok=not game.quitting and game.phase=="playing" and game.process_mode==Node.PROCESS_MODE_INHERIT and "退出已取消" in game.hud.notice and game.campaign.model.calls==(0 if settings_failure else 1)
		ok=ok and mode==root.mode and rendering==RenderingServer.render_loop_enabled
		ok=ok and game.campaign.remembered==(scenario=="campaign") and game.campaign.facility_story.calls==int(scenario=="facility")
		print("EXIT_SAVE_GUARD ",scenario," passed=",ok)
		if not ok: quit(1); return
		game.queue_free()
		for frame in 3: await process_frame
	print("EXIT_SAVE_GUARDS_PASSED")
	var server=ENetMultiplayerPeer.new(); server.set_bind_ip("127.0.0.1")
	var port=54000+OS.get_process_id()%1000
	var server_error=server.create_server(port,2)
	if server_error!=OK: push_error("QA loopback server could not start"); quit(1); return
	root.multiplayer.multiplayer_peer=server
	var client=ENetMultiplayerPeer.new()
	if client.create_client("127.0.0.1",port)!=OK: quit(1); return
	var deadline=Time.get_ticks_msec()+3000
	while (client.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED or root.multiplayer.get_peers().is_empty()) and Time.get_ticks_msec()<deadline:
		client.poll(); await process_frame
	if root.multiplayer.get_peers().size()!=1: push_error("QA loopback did not connect"); quit(1); return
	var coordinator=Shutdown.new(); root.add_child(coordinator)
	coordinator.leave_network(root)
	deadline=Time.get_ticks_msec()+3000
	while client.get_connection_status()!=MultiplayerPeer.CONNECTION_DISCONNECTED and Time.get_ticks_msec()<deadline:
		client.poll(); await process_frame
	var left=client.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED
	client.close(); server.close(); root.multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	coordinator.queue_free()
	print("EXIT_NETWORK_LEAVE_GUARD passed=",left)
	if not left: quit(1); return
	quit()

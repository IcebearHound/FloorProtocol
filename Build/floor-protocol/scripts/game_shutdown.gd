extends Node
## Own the exit UI outside the game being closed.
class ExitCurtain extends CanvasLayer:
	var caption: Label
	var clock=0.0
	func _process(delta):
		clock+=delta
		caption.text="正在退出"+"·".repeat(1+int(clock*3.0)%3)

func show_curtain(theme: Theme):
	var curtain=ExitCurtain.new(); curtain.name="ExitCurtain"; curtain.layer=1000
	curtain.process_mode=Node.PROCESS_MODE_ALWAYS; add_child(curtain)
	var background=ColorRect.new(); background.color=Color("100e10")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); curtain.add_child(background)
	var center=CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); background.add_child(center)
	var caption=Label.new(); caption.text="正在退出…"; caption.theme=theme
	caption.add_theme_font_size_override("font_size",28); caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(caption); curtain.caption=caption

func draw_boundary(tree: SceneTree):
	if DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled and get_window().mode!=Window.MODE_MINIMIZED:
		await RenderingServer.frame_post_draw
	await tree.process_frame
	RenderingServer.force_sync()

func needs_windows_workaround() -> bool:
	var version=Engine.get_version_info()
	return OS.get_name()=="Windows" and not Engine.is_editor_hint() and version.major==4 and version.minor==5 and version.patch==1

func abort_exit(game,previous_phase: String,previous_process_mode: int,message: String):
	game.quitting=false; game.phase=previous_phase; game.process_mode=previous_process_mode
	game.hud.notify(message,10)
	queue_free()

func persist(game) -> String:
	# Saving is synchronous: campaign_state writes, flushes, closes its temp file
	# and atomically replaces the destination before returning success.
	var settings_result=game.save_settings()
	if settings_result is int and settings_result!=OK: return "设置保存失败，退出已取消。"
	var chapter=game.campaign
	if is_instance_valid(chapter) and chapter.enabled and game.authority:
		if chapter.active: chapter.remember_members()
		elif is_instance_valid(chapter.facility_story): chapter.facility_story.checkpoint()
		if not chapter.model.save_game(): return chapter.model.error+" 退出已取消，请重试保存。"
	return ""

func leave_network(game):
	var transport=game.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if transport:
		for id in game.multiplayer.get_peers(): transport.disconnect_peer(id)
		transport.host.flush()

func finish(game: Node,previous_phase: String="menu",previous_process_mode: int=Node.PROCESS_MODE_INHERIT):
	process_mode=Node.PROCESS_MODE_ALWAYS
	var tree=get_tree()
	show_curtain(game.hud.theme)
	await draw_boundary(tree)
	var error=persist(game)
	if not error.is_empty():
		abort_exit(game,previous_phase,previous_process_mode,error)
		return
	leave_network(game)
	if needs_windows_workaround():
		# Godot 4.5.1's RD material/shader destruction can race and crash or spin
		# during shutdown (upstream godotengine/godot#116203). Persistent writes
		# and ENet departure are complete; background loaders only read files.
		# Terminate only this game process. Windows reclaims its graphics handles;
		# do not run the defective destructor path or invoke a crash handler.
		# Existing driver/pipeline caches are retained, but this close does not
		# write new engine pipeline-cache data. Newer engines use normal teardown.
		var result=OS.kill(OS.get_process_id())
		if result!=OK:
			abort_exit(game,previous_phase,previous_process_mode,"无法结束游戏进程，退出已取消。")
		return
	game.campaign_loading.cancel()
	await game.campaign_loading.drain_requests()
	var resources=game.campaign_loading.resources.duplicate()
	await tree.process_frame
	if is_instance_valid(game.campaign) and game.campaign.enabled: game.campaign.stop()
	await tree.process_frame
	game.queue_free()
	await tree.process_frame
	await tree.physics_frame
	await draw_boundary(tree)
	preload("res://scripts/resource_cache_lifecycle.gd").release()
	resources.clear()
	await draw_boundary(tree)
	tree.quit()

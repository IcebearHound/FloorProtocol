extends Node
## Own the exit UI outside the game being closed.
var spans_ms={}
var last_us: int

func mark(stage: String):
	var now=Time.get_ticks_usec()
	spans_ms[stage]=(now-last_us)/1000.
	last_us=now

class ExitCurtain extends CanvasLayer:
	# The game scene and its clocks can be gone before the renderer is
	# drained. Keep the closing doors and their indicator on this layer.
	var face: Control
	var clock=0.
	var caption: Label

	func _process(delta):
		clock+=delta
		face.queue_redraw()

	func doors():
		var light=Color("f2bf89")
		var brass=Color("9c7956")
		var center=Vector2(face.size.x*.5,face.size.y*.5-29)
		var opening=31.*(1.-smoothstep(.0,.51,clock))
		face.draw_rect(Rect2(center-Vector2(54,72),Vector2(108,144)),Color("09090a"))
		face.draw_rect(Rect2(center-Vector2(51,69),Vector2(102,138)),brass,false,1.)
		face.draw_rect(Rect2(center-Vector2(47,65),Vector2(94,130)),Color("302822"))
		for side in [-1.,1.]:
			var width=46.-opening
			var leaf=center+Vector2(-47 if side<0 else 1.+opening,-64)
			face.draw_rect(Rect2(leaf,Vector2(width,128)),Color("17191a"))
			face.draw_line(center+Vector2(side*(opening+2.),-64),center+Vector2(side*(opening+2.),64),light,1.6)
			for k in 2:
				var x=center.x+side*(opening+5.+4.*k)
				face.draw_line(Vector2(x,center.y-64),Vector2(x,center.y+64),Color("4b4033"),1.)
		var count=posmod(int(clock*7.),7)
		for i in 7:
			var at=center+Vector2(12.*(i-3),-84)
			face.draw_circle(at,2.5,light if i==count else Color("473e33"))

func show_curtain(theme: Theme):
	var curtain=ExitCurtain.new(); curtain.name="ExitCurtain"; curtain.layer=1000
	curtain.process_mode=Node.PROCESS_MODE_ALWAYS; add_child(curtain)
	var background=ColorRect.new(); background.color=Color("100e10")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); curtain.add_child(background)
	curtain.face=background
	background.draw.connect(curtain.doors)
	var caption=Label.new(); caption.text="正在离开"; caption.theme=theme
	caption.add_theme_font_size_override("font_size",22); caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color",Color("edc394"))
	background.add_child(caption); curtain.caption=caption
	caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	caption.offset_left=-350; caption.offset_right=350; caption.offset_top=64; caption.offset_bottom=110
	return curtain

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
		# Snapshot every participant before a single atomic write. A live
		# facility checkpoint already saves the world and its players together.
		var saved: bool
		if not chapter.active and is_instance_valid(chapter.facility_story) and chapter.facility_story.can_write_rolling_checkpoint():
			saved=chapter.facility_story.checkpoint()
		else:
			if chapter.active: chapter.remember_members(false)
			saved=chapter.model.save_game()
		if not saved: return chapter.model.error+" 退出已取消，请重试保存。"
	return ""

func leave_network(game):
	var transport=game.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if transport:
		for id in game.multiplayer.get_peers(): transport.disconnect_peer(id)
		transport.host.flush()

# Only before Main exists or once persistence and network departure succeeded.
static func retire_windows_view(window: Window) -> RID:
	window.mode=Window.MODE_MINIMIZED
	if not RenderingServer.has_method(&"begin_shutdown"): return RID()
	# Finish the last submitted frame and skip unstarted 3D compilations.
	RenderingServer.call(&"begin_shutdown")
	if not RenderingServer.get_rendering_device(): return RID()
	# FP7 still draws non-presenting frames to retire RD resources.
	# Removing the root from the active viewport tree also excludes
	# its inset cameras, without walking or freeing any game nodes.
	var view=window.get_viewport_rid()
	RenderingServer.viewport_set_active(view,false)
	return view

func finish(game: Node,previous_phase: String="menu",previous_process_mode: int=Node.PROCESS_MODE_INHERIT):
	var profile="--profile-loading" in OS.get_cmdline_user_args()
	var started_ms=int(Time.get_unix_time_from_system()*1000) if profile else 0
	last_us=Time.get_ticks_usec()
	process_mode=Node.PROCESS_MODE_ALWAYS
	var tree=get_tree()
	# Capture the still-playable phase before any delayed transition or
	# another expensive 3D frame. A failed write must leave the scene intact.
	var error=persist(game)
	if not error.is_empty():
		await tree.process_frame
		abort_exit(game,previous_phase,previous_process_mode,error)
		return
	# Windows minimizes in this callback, before a curtain could be shown.
	# Do not keep animating a hidden CanvasLayer through the disposal frames.
	var windows=OS.get_name()=="Windows" and DisplayServer.get_name()!="headless"
	if not windows and DisplayServer.get_name()!="headless":
		var curtain=show_curtain(game.hud.theme)
		if is_instance_valid(game.campaign) and game.campaign.enabled and game.authority:
			curtain.caption.text="进度已保存"
	game.phase="closing"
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
	mark("persist_and_leave")
	var loader=game.campaign_loading
	loader.retire_requests()
	# On Windows the root window cannot be hidden. Return the desktop after
	# the save and network flush, before freeing the street and GPU caches.
	var retiring_view=retire_windows_view(tree.root) if windows else RID()
	mark("desktop_and_render_stop")
	# Leave the window/input callback before retiring scene and load owners.
	await tree.process_frame
	if game.render_quality_ticket!=null: game.render_quality_ticket.cancel()
	var staged=is_instance_valid(loader.prepared_map)
	loader.finish_cancel()
	tree.root.disable_3d=true
	mark("cancel")
	if retiring_view.is_valid():
		# Use the renderer's unallocated viewport size. Queue the full-size
		# targets, FSR history and shadow atlas for the existing drain frames,
		# not the last device flush. Keep the window and viewport RID alive.
		RenderingServer.viewport_set_size(retiring_view,0,0,0)
		RenderingServer.viewport_set_positional_shadow_atlas_size(retiring_view,0)
		mark("release_targets")
	await loader.drain_requests()
	var resources=loader.resources
	mark("drain_reads")
	# Keep the disposal barrier for a cancelled staged map. In live play
	# there is no staged tree to retire before stopping the chapter.
	if staged: await tree.process_frame
	if is_instance_valid(game.campaign) and game.campaign.enabled: game.campaign.stop(true)
	mark("stop_chapter")
	await tree.process_frame
	mark("retire_world")
	game.queue_free()
	await tree.process_frame
	await tree.physics_frame
	await draw_boundary(tree)
	mark("retire_game")
	var cached=resources.size()
	preload("res://scripts/resource_cache_lifecycle.gd").release()
	var split_us=Time.get_ticks_usec()-last_us
	resources.clear()
	mark("clear_resources")
	# Keep the original aggregate for historical profiles; do not include
	# these two subdivisions a second time in the shutdown clock.
	if profile:
		print("CLOSE_CACHE ",JSON.stringify({"entries":cached,"static_ms":split_us/1000.,
			"loader_ms":spans_ms.clear_resources-split_us/1000.}))
	await draw_boundary(tree)
	mark("final_sync")
	if profile:
		var synced_ms=int(Time.get_unix_time_from_system()*1000)
		print("CLOSE_PROFILE ",JSON.stringify(spans_ms))
		print("CLOSE_CLOCK_UNIX_MS ",started_ms," ",synced_ms)
	tree.quit()

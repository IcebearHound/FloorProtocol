extends Node
## Local camera media; never changes authoritative evidence or guesses identities.
var phone
var view: SubViewport
var camera: Camera3D
var preview: TextureRect
var finder
var front=false
var thermal=false
var zoom=1.0
var bearing=Vector2.ZERO
var busy=false
var generation=0
var album=""
var photos=[]
var pending_print: Callable
var selected=""
var clip=preload("res://scripts/campaign/phone_clip.gd").new()
var latest_video=false
var avatar_was_visible=false
var selfie_actor: Node3D
var portrait=preload("res://scripts/campaign/phone_portrait.gd").new()
var thermal_stage: Node3D
var saved_flash: ColorRect
var live=false
var scanning=false
var scan_clock=0.0
var overlay: CanvasLayer
var sensors={}
var source_world: World3D
var source_roots=[]
var thermal_scene=preload("res://scripts/campaign/phone_thermal_scene.gd").new()
# Compatibility snapshots for inspection. Rendering uses the registry directly;
# don't allocate an array per visible object at every proximity scan.
var heat_pairs: Array:
	get: return thermal_scene.pairs() if thermal and is_instance_valid(view) else []
var thermal_materials: Dictionary:
	get: return thermal_scene.materials
var main_suspended=false
var previous_disable_3d=false
const PREVIEW_HZ=[24.,30.,60.]
var preview_clock:=0.0
var quality_seen=-1
var scan_ui

func _ready():
	process_priority=10
	if not source_roots.is_empty(): watch_sources()
	# Skeleton modifiers move the held phone after ordinary _process calls.
	if DisplayServer.get_name()!="headless": RenderingServer.frame_pre_draw.connect(update_camera)

func _exit_tree():
	if pending_print.is_valid(): pending_print.call()
	if RenderingServer.frame_pre_draw.is_connected(update_camera): RenderingServer.frame_pre_draw.disconnect(update_camera)
	release_sensors()

func watch_sources():
	# Only a bound scene can consume these events. Before installation and
	# after release, avoid a callback for every node in the whole street.
	if not is_inside_tree(): return
	var tree=get_tree()
	if not tree.node_added.is_connected(thermal_scene.added): tree.node_added.connect(thermal_scene.added)
	if not tree.node_removed.is_connected(thermal_scene.removed): tree.node_removed.connect(thermal_scene.removed)

static func album_path(view: Dictionary) -> String:
	return "user://phone/"+str(view.get("evidence_album",view.get("seed",0)))

func storage():
	# A fresh gallery or a different save must see the previous roll complete.
	if pending_print.is_valid(): pending_print.call()
	var path=album_path(phone.c.public)
	if album==path: return
	stop(); album=path; photos=[]; selected=""; latest_video=false
	DirAccess.make_dir_recursive_absolute(album)
	if FileAccess.file_exists(album+"/album.json"):
		var data=JSON.parse_string(FileAccess.get_file_as_string(album+"/album.json"))
		if data is Array:
			var seen={}
			for item in data:
				if not item is Dictionary: continue
				var file=str(item.get("file",""))
				if not file.is_valid_filename() or seen.has(file) or not FileAccess.file_exists(album.path_join(file)): continue
				# The newest row owns the pixels when an old roll reused a name.
				seen[file]=true
				photos.append(item)

func page(wants_scan: bool=false):
	if wants_scan: front=false; thermal=false; zoom=1.0; bearing=Vector2.ZERO
	storage(); start(); live=true; scanning=wants_scan; scan_clock=0
	phone.c.panel.hide()
	phone.c.game.ui_block=false
	var p=phone.c.game.local_player; p.monitor=false; p.stationary_monitor=false
	if not main_suspended:
		previous_disable_3d=phone.c.game.get_viewport().disable_3d
		phone.c.game.get_viewport().disable_3d=true; main_suspended=true
	if scanning:
		scan_ui=preload("res://scripts/campaign/phone_scan_view.gd").new()
		phone.device.add_child(scan_ui)
		scan_ui.setup(phone,view.get_texture()); preview=scan_ui.preview
		resize_sensor(); phone.c.game.pointer.resume_from_ui(); return
	phone.device.dismiss(false); phone.backdrop.hide()
	overlay=CanvasLayer.new(); overlay.name="CameraOverlay"; overlay.layer=9; add_child(overlay)
	var root=Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter=Control.MOUSE_FILTER_IGNORE; root.theme=phone.c.panel.theme; overlay.add_child(root)
	preview=TextureRect.new(); preview.name="LandscapeViewfinder"; preview.texture=view.get_texture(); preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; preview.stretch_mode=TextureRect.STRETCH_SCALE; preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); preview.mouse_filter=Control.MOUSE_FILTER_IGNORE; root.add_child(preview)
	finder=preload("res://scripts/campaign/phone_viewfinder.gd").new()
	root.add_child(finder); finder.setup(self)
	phone.c.services.notifications.place_banner(root)
	saved_flash=ColorRect.new(); saved_flash.color=Color(1,1,1,0); saved_flash.mouse_filter=Control.MOUSE_FILTER_IGNORE; saved_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(saved_flash)
	resize_sensor(); phone.c.game.pointer.resume_from_ui()

func switch_mode():
	generation+=1; busy=false
	var was_live=live
	if is_instance_valid(view): view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	activate_sensor()
	live=was_live
	if is_instance_valid(preview): preview.texture=view.get_texture()
	resize_sensor(); update_camera()

# Visible controls and shortcuts always run the same camera action.
func command(key: Key):
	if not live or scanning or not phone.c.game.pointer.owns_focus(): return
	if is_instance_valid(finder): finder.message=""
	match key:
		KEY_ESCAPE: phone.open("home"); return
		KEY_TAB: phone.c.close_panel(); return
		KEY_G: phone.open("gallery"); return
		KEY_V:
			if clip.output: finish_clip()
			elif not can_expose(): return
			elif DisplayServer.get_name()=="headless": finder.notify("当前无法录像",true)
			elif thermal and not thermal_scene.is_ready(): finder.notify("请等待热成像校准")
			elif not clip.begin(self): finder.notify("无法保存录像，请检查磁盘空间",true)
			else:
				preview_clock=0
				finder.notify("开始录像 · 最长 20 秒")
			finder.refresh()
			return
		KEY_P,KEY_ENTER,KEY_KP_ENTER: capture(); return
		KEY_T:
			if clip.output: finish_clip()
			thermal=not thermal; switch_mode(); phone.c.game.sound.ui("tab")
		KEY_C:
			if clip.output: finish_clip()
			generation+=1; busy=false; front=not front; bearing=Vector2.ZERO
			if not front: portrait.clear()
			update_fov(); update_camera(); phone.c.game.sound.ui("tab")
		KEY_Z:
			generation+=1; busy=false
			zoom=2.0 if zoom==1 else 1.0; update_fov(); phone.c.game.sound.ui("adjust")
	if is_instance_valid(finder):
		finder.refresh()

func update_fov():
	# A wider front lens fits a face at arm's length.
	camera.fov=(72.0 if front else 65.0)/zoom

func resize_sensor():
	if not is_instance_valid(view): return
	var dimensions=scan_ui.PREVIEW.size*2.0 if scanning and is_instance_valid(scan_ui) else get_viewport().get_visible_rect().size
	var factor=minf(1.0,1280.0/maxf(dimensions.x,1.0))
	var extent=Vector2i(maxi(2,roundi(dimensions.x*factor)),maxi(2,roundi(dimensions.y*factor)))
	if view.size!=extent: view.size=extent

func input(event: InputEvent) -> bool:
	if not live: return false
	var pointer=phone.c.game.pointer
	var feed=phone.c.services.notifications
	if feed.skip_preview_input(event): return true
	if event is InputEventMouse and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and is_instance_valid(feed.toast) and feed.toast.get_global_rect().has_point(event.position): return false
	# Released mouse clicks on scanner navigation belong to native GUI controls.
	if scanning and is_instance_valid(scan_ui) and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
		if event is InputEventMouseMotion: return false
		if event is InputEventMouseButton and scan_ui.ui_hit(event.position): return false
	# F1 releases the pointer. A click on a control must not also resume
	# mouse look or fire the captured-pointer shutter.
	if is_instance_valid(finder) and not pointer.gameplay() and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
		if event is InputEventMouseMotion: return false
		if event is InputEventMouseButton and (not event.pressed or finder.ui_hit(event.position)): return false
	if pointer.input(event): return true
	if event.is_action_pressed("fullscreen"):
		phone.c.game.display_settings.toggle(get_window()); phone.c.game.save_settings(); return true
	if event is InputEventKey:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if event.pressed and not event.echo:
			if scanning and key==KEY_ESCAPE: phone.open("juxin"); return true
			if scanning and key in [KEY_P,KEY_ENTER,KEY_KP_ENTER,KEY_T,KEY_C,KEY_Z,KEY_G,KEY_V]: return true
			if scanning and key==KEY_TAB: phone.c.close_panel(); return true
			if key in [KEY_ESCAPE,KEY_TAB,KEY_G,KEY_P,KEY_ENTER,KEY_KP_ENTER,KEY_T,KEY_C,KEY_Z,KEY_V]:
				command(key); return true
		# Only movement actions are forwarded; camera shortcuts cannot activate world items.
		for action in ["left","right","forward","back","jump","crouch","sprint"]:
			if event.is_action(action): return false
		return true
	if event is InputEventMouseButton:
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and pointer.gameplay() and not scanning: capture()
		return true
	if event is InputEventMouseMotion:
		if pointer.gameplay():
			var player=phone.c.game.local_player
			var seat=phone.c.rides.riders.get(player.peer_id)
			if seat: phone.c.rides.Rider.look(player,seat,event.screen_relative)
			else: player.screen_look(event.screen_relative)
		return true
	return false

func start():
	stop(); generation+=1
	prepare_scene()
	activate_sensor()
	selfie_actor=phone.c.game.local_player.avatar; avatar_was_visible=selfie_actor.visible
	if front: selfie_actor.show()
	update_camera()

func scene_roots() -> Array:
	var game=phone.c.game
	var chapter=game.get("campaign")
	if is_instance_valid(chapter) and is_instance_valid(chapter.map):
		var result=[chapter.map]
		for player in game.players.values(): result.append(player)
		return result
	return [game]

func prepare_scene():
	if phone.c.game.get("campaign_loading")!=null and phone.c.game.campaign_loading.busy: return
	var next=scene_roots()
	if next==source_roots: return
	if source_roots.is_empty() or next.is_empty() or source_roots[0]!=next[0]:
		release_sensors()
		source_roots=next; thermal_scene.reset(next)
		watch_sources()
	else:
		source_roots=next; thermal_scene.replace_roots(next)

func activate_sensor():
	var source=phone.c.game.local_player.camera
	var world=source.get_world_3d()
	if source_world!=null and source_world!=world: release_sensors(); prepare_scene()
	source_world=world
	ensure_sensor(thermal,world)
	view=sensors[thermal].view; camera=sensors[thermal].camera; thermal_stage=sensors[thermal].stage
	update_fov(); camera.far=minf(source.far,thermal_range()) if thermal else source.far
	if not thermal: camera.environment=source.environment; camera.attributes=source.attributes
	apply_sensor_quality(); view.render_target_update_mode=SubViewport.UPDATE_ONCE

func ensure_sensor(heat: bool,world: World3D):
	if not sensors.has(heat):
		var sensor=SubViewport.new(); sensor.name="PhoneThermalSensor" if heat else "PhoneSensor"; sensor.size=Vector2i(1280,800)
		sensor.render_target_update_mode=SubViewport.UPDATE_DISABLED; sensor.use_occlusion_culling=true
		if heat: sensor.own_world_3d=true
		else: sensor.world_3d=world
		add_child(sensor)
		var lens=Camera3D.new(); lens.near=.04; lens.current=true; sensor.add_child(lens)
		var holder: Node3D
		if heat:
			var env=Environment.new(); env.background_mode=Environment.BG_COLOR; env.background_color=Color("060a24"); lens.environment=env
			# Only the unlit thermal proxies are independent of the optical
			# material pass. Keep the viewport and its lens in the traversal.
			holder=Node3D.new()
			holder.set_meta(preload("res://scripts/render_quality.gd").THERMAL_PROXIES,true)
			sensor.add_child(holder); thermal_scene.bind(holder)
		sensors[heat]={"view":sensor,"camera":lens,"stage":holder}

func prime_direct_map(map: Node3D,scene_path: String):
	# Synchronous chapter transitions already assemble their scene in one step.
	# Reuse the same authored cache there; ordinary boots use chunked loading.
	if DisplayServer.get_name()=="headless": return
	if source_roots.size()>0 and source_roots[0]==map:
		sync_refits(map)
		return
	if preload("res://scripts/campaign/offline_preparation.gd").recording or preload("res://scripts/campaign/thermal_preparation.gd").recording: return
	var entry=preload("res://scripts/campaign/thermal_preparation.gd").entry(scene_path)
	if entry.is_empty(): return
	if entry.origin!=map.global_transform: push_error("Prepared thermal map origin differs"); return
	begin_prepared(map,entry)
	for item in entry.chunks:
		var chunk=item.scene.instantiate()
		if not thermal_scene.install_chunk(map,chunk,item.rows):
			chunk.free(); release_sensors(); push_error("Prepared thermal map binding differs"); return
	sync_refits(map)

func sync_refits(map: Node3D):
	# The static capture precedes the final room fittings. Share their
	# replacement meshes once at handover, never rescan the district or
	# rebuild a thermal proxy each time the phone is raised.
	if not thermal_scene.prepared: return
	for source in map.get_meta("thermal_refits",[]):
		var row=thermal_scene.entries.get(source.get_instance_id())
		if not row:
			thermal_scene.register(source)
		elif row.proxy.mesh!=source.mesh:
			row.proxy.mesh=source.mesh

func begin_prepared(map: Node3D,entry: Dictionary):
	release_sensors()
	source_roots=[map]; source_world=map.get_world_3d()
	thermal_scene.reset(source_roots,true)
	watch_sources()
	ensure_sensor(false,source_world); ensure_sensor(true,source_world)
	thermal_scene.materials=entry.materials.duplicate()
	apply_sensor_quality()

func discard_prepared(map: Node3D):
	if source_roots.size()>0 and source_roots[0]==map: release_sensors()

func begin_prepared_transfer(map: Node3D):
	if source_roots.size()>0 and source_roots[0]==map and thermal_scene.prepared:
		thermal_scene.begin_map_transfer(map)

func rebind_prepared_world(map: Node3D):
	# The menu stages its map in an isolated world; ordinary play uses the main one.
	if source_roots.is_empty() or source_roots[0]!=map: return
	source_world=map.get_world_3d()
	if sensors.has(false): sensors[false].view.world_3d=source_world
	thermal_scene.finish_map_transfer(map)

func load_prepared(map: Node3D,entry: Dictionary,loading,ticket: int) -> bool:
	if entry.is_empty() or entry.origin!=map.global_transform: return false
	begin_prepared(map,entry)
	var budget_start=Time.get_ticks_usec()
	for i in entry.chunks.size():
		var item=entry.chunks[i]; var chunk=item.scene.instantiate()
		if not thermal_scene.install_chunk(map,chunk,item.rows):
			chunk.free(); release_sensors(); return false
		loading.caption.text="校准现场镜头"
		loading.progress.value=maxf(loading.progress.value,86.+float(i+1)/entry.chunks.size()*4.)
		if Time.get_ticks_usec()-budget_start>=mini(4000,loading.FRAME_BUDGET_US):
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation: discard_prepared(map); return false
			budget_start=Time.get_ticks_usec()
	if thermal_scene.entries.size()!=entry.count: discard_prepared(map); return false
	return true

func finish_preparation(loading,ticket: int,preview_camera: Camera3D=null) -> bool:
	# Current actor roots and any objects spawned during chapter activation are
	# already known; never traverse the prepared map again.
	var next=scene_roots()
	if source_roots.is_empty() or source_roots[0]!=next[0]: return true
	source_roots=next; thermal_scene.replace_roots(next)
	var lens: Camera3D=sensors[true].camera
	var player=phone.c.game.local_player
	var source=preview_camera if is_instance_valid(preview_camera) else player.camera if is_instance_valid(player) else null
	if not is_instance_valid(source): return false
	lens.global_transform=source.global_transform; lens.cull_mask=source.cull_mask
	lens.far=minf(source.far,thermal_range())
	# Populate new actors before selecting the first thermal view. Sweeping
	# thousands of live proxies after each 1.5 ms registration slice used to
	# repeat most of the same work while the camera was still offscreen.
	var start=Time.get_ticks_usec()
	while not thermal_scene.pending.is_empty():
		thermal_scene.pump_registry()
		if Time.get_ticks_usec()-start>=loading.FRAME_BUDGET_US:
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation or not is_instance_valid(source): return false
			start=Time.get_ticks_usec()
	thermal_scene.selection_clock=0.
	while true:
		thermal_scene.update(.016,source.global_position,thermal_range())
		if thermal_scene.is_ready(): break
		await loading.next_work_frame(ticket)
		if ticket!=loading.generation: return false
	if ticket!=loading.generation or not sensors.has(true) or not is_instance_valid(source): return false
	# A real draw warms device-specific shaders while the loading screen is up.
	# Driver pipelines cannot be distributed portably from the developer GPU.
	sensors[true].view.render_target_update_mode=SubViewport.UPDATE_ONCE
	if DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled:
		await RenderingServer.frame_post_draw
	else:
		await get_tree().process_frame
	if ticket!=loading.generation or not sensors.has(true) or not is_instance_valid(source): return false
	if DisplayServer.get_name()!="headless" and not RenderingServer.render_loop_enabled: RenderingServer.force_draw(false)
	thermal_scene.update(0,source.global_position,thermal_range())
	sensors[true].view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	return ticket==loading.generation

func graphics_quality() -> int:
	var value=phone.c.game.get("graphics_quality")
	return clampi(int(value),0,2) if value!=null else 1

func thermal_range() -> float: return [40.0,64.0,90.0][graphics_quality()]

func preview_scale() -> float:
	return .65 if quality_seen==0 else .85 if quality_seen==1 else 1.0

func apply_sensor_quality():
	quality_seen=graphics_quality()
	preview_clock=0.
	for sensor in sensors.values():
		var target: SubViewport=sensor.view
		target.scaling_3d_scale=preview_scale()
		target.msaa_3d=Viewport.MSAA_DISABLED
		target.mesh_lod_threshold=4.0 if quality_seen==0 else 2.0
		target.positional_shadow_atlas_size=512 if quality_seen==0 else 1024
		target.use_occlusion_culling=true

func temperature_material(degrees: float) -> ShaderMaterial:
	return thermal_scene.material(degrees)

func copy_heat_geometry(node: Node,temperature: float):
	# Compatibility entry point; registration is incremental and never recurses here.
	thermal_scene.added(node)

func update_camera():
	if not is_instance_valid(camera): return
	var source=phone.c.game.local_player.camera
	var pose: Transform3D=source.global_transform
	var mask=(source.cull_mask|4) if front else source.cull_mask
	if is_instance_valid(selfie_actor): selfie_actor.visible=front or avatar_was_visible
	if front:
		var player=phone.c.game.local_player
		var handset=phone.c.social.handsets.get(player.peer_id)
		var seat=phone.c.rides.riders.get(player.peer_id)
		if seat:
			# Keep the complete resident in the selfie. The eye-only set of
			# sleeves and boots must not be photographed over it a second time.
			mask&=~2
			pose=seat.cabin.portrait(player,seat)
		elif is_instance_valid(handset):
			pose=handset.front_camera_pose()
			# Frame the face from the lens, not the forward axis of the wrist.
			var target=portrait.focus if portrait.focus.is_finite() else source.global_position+Vector3.UP*.012
			var to_face=target-pose.origin
			if to_face.length_squared()>.01 and to_face.normalized().dot(-pose.basis.z)>.72:
				pose=pose.looking_at(target,Vector3.UP)
	if camera.cull_mask!=mask: camera.cull_mask=mask
	if bearing!=Vector2.ZERO:
		pose=pose.rotated_local(Vector3.UP,-bearing.x).rotated_local(Vector3.RIGHT,-bearing.y)
	if camera.global_transform!=pose:
		camera.global_transform=pose
		# frame_pre_draw runs after SceneTree flushes transform notifications.
		# Submit this lens for the current exposure, not the following frame.
		camera.force_update_transform()

# Carry fractional time across draws (e.g. alternate 2/3 ticks at 24 on 60).
# Never replay missed exposures after a stall or a sensor switch.
func preview_due(delta: float) -> bool:
	if preview_clock>0.: preview_clock-=delta
	if preview_clock>.000001: return false
	var period=1./PREVIEW_HZ[quality_seen]
	preview_clock=period if preview_clock<=-period else preview_clock+period
	return true

func _process(delta):
	var game=phone.c.game
	# A minimized window may not deliver frame_post_draw until focus returns.
	if (busy or clip.output) and not can_expose():
		if busy: cancel_exposure()
		if clip.output: finish_clip()
	if game.get("campaign_loading")!=null and game.campaign_loading.busy: return
	if is_instance_valid(game.local_player) and is_instance_valid(game.local_player.camera):
		prepare_scene()
		if not thermal or not is_instance_valid(view): thermal_scene.pump_registry()
	if live:
		var c=phone.c; var p=c.game.local_player
		if not c.enabled or c.game.phase!="playing" or not is_instance_valid(p) or p.captured or p.downed or p.death_until>c.game.state.get("elapsed",0) or c.game.ui_block or not c.actions.talking.is_empty():
			stop(); return
		if front: portrait.advance(p,delta)
		resize_sensor()
		if scanning:
			if not phone.online(): phone.open("juxin",false); return
			scan_clock+=delta
			if not game.pointer.gameplay():
				scan_clock=0.
				scan_ui.read_sample({})
			elif scan_clock>=.1:
				scan_clock=0.
				update_camera() # The scanner consumes the pose before frame_pre_draw.
				var result=scan_ui.read_sample(c.social.scan_sample(camera,scan_ui.sensor_region()))
				if not result.is_empty():
					phone.c.game.sound.ui("tab")
					phone.juxin.scanned(result)
					return
		if quality_seen!=graphics_quality(): apply_sensor_quality()
	if not is_instance_valid(view): return
	var drawing=preview_due(delta)
	if thermal:
		# A full-resolution shutter draw also needs current poses, even
		# between two 24/30/60 Hz previews. Update pumps the registry once.
		var extent=thermal_range()
		thermal_scene.update(delta,game.local_player.camera.global_position,extent,drawing or busy)
		var far_limit=minf(game.local_player.camera.far,extent)
		if camera.far!=far_limit: camera.far=far_limit
	if drawing:
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		if clip.output:
			if clip.elapsed()>=clip.LIMIT_MS: finish_clip()
			elif clip.elapsed()>=clip.next and not RenderingServer.frame_post_draw.is_connected(record_frame):
				RenderingServer.frame_post_draw.connect(record_frame,CONNECT_ONE_SHOT)
	# On a live renderer, follow the final wrist pose once in frame_pre_draw.
	if DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled: update_camera()

func record_frame():
	if not clip.output: return
	if not can_expose(): finish_clip(); return
	if not clip.take(view.get_texture().get_image()):
		finish_clip(false)

func finish_clip(ok: bool=true):
	if RenderingServer.frame_post_draw.is_connected(record_frame):
		RenderingServer.frame_post_draw.disconnect(record_frame)
	var saved=clip.finish(ok)
	if saved: latest_video=true
	if is_instance_valid(finder):
		finder.notify("已存入「视频」" if saved else "录像未保存",not saved)
		finder.refresh()

func stop():
	if clip.output: finish_clip()
	portrait.clear()
	if is_instance_valid(scan_ui):
		scan_ui.dismiss()
		phone.device.dismiss(false); phone.backdrop.hide()
	scanning=false
	generation+=1; busy=false; live=false
	if is_instance_valid(overlay):
		phone.c.services.notifications.place_banner(phone.c.panel.get_parent())
		# queue_free alone leaves the old lens buttons clickable until frame end.
		overlay.hide()
		overlay.queue_free()
	overlay=null; finder=null; scan_ui=null; preview=null; saved_flash=null
	if is_instance_valid(selfie_actor): selfie_actor.visible=avatar_was_visible
	selfie_actor=null
	for sensor in sensors.values():
		if is_instance_valid(sensor.view): sensor.view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if main_suspended:
		phone.c.game.get_viewport().disable_3d=previous_disable_3d; main_suspended=false
	view=null; camera=null; thermal_stage=null

# Only the covered trip to SAFE-07 can take ownership of the old world.
# Do not leave a live lens or registry pointing at the retired proxies.
func take_street_heat(map: Node3D) -> SubViewport:
	if source_roots.is_empty() or source_roots[0]!=map or not sensors.has(true): return null
	var old: SubViewport=sensors[true].view
	release_sensors(old)
	return old

func release_sensors(keep: SubViewport=null):
	if is_inside_tree():
		var tree=get_tree()
		if tree.node_added.is_connected(thermal_scene.added): tree.node_added.disconnect(thermal_scene.added)
		if tree.node_removed.is_connected(thermal_scene.removed): tree.node_removed.disconnect(thermal_scene.removed)
	stop(); thermal_scene.clear(true)
	for sensor in sensors.values():
		if is_instance_valid(sensor.view) and sensor.view!=keep: sensor.view.queue_free()
	sensors.clear(); source_world=null; source_roots.clear()

func rear_frame() -> Array:
	var frame=[]
	if not front:
		var pose=camera.get_camera_transform()
		for axis in [pose.origin,pose.basis.z,pose.basis.y]:
			frame.append_array([axis.x,axis.y,axis.z])
	return frame

func can_expose() -> bool:
	if not live or scanning or not is_instance_valid(finder) or not is_instance_valid(view): return false
	var c=phone.c
	if album!=album_path(c.public): return false
	return c.game.pointer.owns_focus() and not c.game.campaign_loading.busy and not c.game.ui_block and c.phone_power.carried() and c.phone_power.level()>0

func cancel_exposure():
	generation+=1; busy=false
	if is_instance_valid(finder): finder.refresh()

func capture():
	if busy or not can_expose(): return
	if photos.size()>=60: finder.notify("相册已满，请先删除照片",true); phone.c.game.sound.ui("error"); return
	if DisplayServer.get_name()=="headless": finder.notify("当前没有图形渲染，无法拍照",true); phone.c.game.sound.ui("error"); return
	busy=true; var token=generation
	finder.refresh()
	# Keep the same sensor while the queued exposure waits for calibration.
	if thermal and not thermal_scene.is_ready():
		finder.notify("校准完成后拍摄")
		while not thermal_scene.is_ready():
			await get_tree().process_frame
			if token!=generation: return
			if not can_expose(): cancel_exposure(); return
	var captured_view=view
	captured_view.scaling_3d_scale=1.0; captured_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	# Zoom and another shutter can share a draw. Never cache the first
	# exposure's temporary full scale as the second one's preview quality.
	if is_instance_valid(captured_view): captured_view.scaling_3d_scale=preview_scale()
	if token!=generation: return
	if not can_expose(): cancel_exposure(); return
	var picture=captured_view.get_texture().get_image()
	# Record the actual sensor (including free look), not the player's feet.
	var problem=store_picture(picture,"前置" if front else "后置",thermal,zoom,rear_frame())
	if not problem.is_empty():
		finder.notify(problem,true); phone.c.game.sound.ui("error")
	else:
		finder.saved(picture)
		phone.c.game.sound.ui("confirm")
		saved_flash.color.a=.58; saved_flash.create_tween().tween_property(saved_flash,"color:a",0.0,.18)
	busy=false; finder.refresh()

const ROLL_FULL="相册已满，请先删除不需要的照片。"
const SAVE_FAILED="照片保存失败，请检查磁盘空间。"

# Capture metadata at shutter time. Never query the next scene's player
# when a background print finishes.
func picture_entry(lens: String,infrared: bool=false,magnification: float=1.0,frame: Array=[]) -> Dictionary:
	var at=phone.c.game.local_player.global_position
	var filename="IMG_%s_%s.png"%[int(Time.get_unix_time_from_system()),Time.get_ticks_msec()]
	var entry={"file":filename,"day":phone.c.public.get("day",1),"time":phone.story_time(),"lens":lens,"thermal":infrared,"zoom":magnification,"position":[at.x,at.y,at.z]}
	if not frame.is_empty():
		entry.frame=frame
		entry.scene=phone.c.public.get("stage","home")
		entry.taken=int(Time.get_unix_time_from_system())
	return entry

# The shutter and a developed print can share the same millisecond. Choose
# a free name at write time, including files not present in the index.
func new_picture_path(entry: Dictionary) -> String:
	var stem=str(entry.file).get_basename()
	var indexed={}
	for item in photos: indexed[item.file]=true
	var suffix=0
	while indexed.has(entry.file) or FileAccess.file_exists(album.path_join(entry.file)):
		suffix+=1
		entry.file="%s_%d.png"%[stem,suffix]
	return album.path_join(entry.file)

# A local picture, not proof for a host-side mission.
func store_picture(picture: Image,lens: String,infrared: bool=false,magnification: float=1.0,frame: Array=[]) -> String:
	storage()
	if photos.size()>=60: return ROLL_FULL
	if picture==null or picture.is_empty(): return SAVE_FAILED
	var entry=picture_entry(lens,infrared,magnification,frame)
	if picture.save_png(new_picture_path(entry))!=OK: return SAVE_FAILED
	return index_picture(entry)

func begin_print(lens: String,finish: Callable) -> Dictionary:
	storage()
	pending_print=finish
	return picture_entry(lens)

func store_print(entry: Dictionary,png: PackedByteArray) -> String:
	pending_print=Callable()
	if photos.size()>=60: return ROLL_FULL
	if png.is_empty(): return SAVE_FAILED
	var path=new_picture_path(entry)
	var file=FileAccess.open(path,FileAccess.WRITE)
	if not file: return SAVE_FAILED
	file.store_buffer(png); file.flush()
	var error=file.get_error(); file.close()
	if error!=OK:
		DirAccess.remove_absolute(path)
		return SAVE_FAILED
	return index_picture(entry)

func index_picture(entry: Dictionary) -> String:
	photos.push_front(entry)
	if save_index(): selected=entry.file; latest_video=false; return ""
	photos.pop_front(); DirAccess.remove_absolute(album+"/"+entry.file)
	return "相册索引写入失败，照片未保存。"

func save_index() -> bool:
	var file=FileAccess.open(album+"/album.tmp",FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(photos)); file.flush(); var error=file.get_error(); file.close()
	if error!=OK: return false
	return DirAccess.rename_absolute(album+"/album.tmp",album+"/album.json")==OK

func gallery():
	storage()
	var sheet=preload("res://scripts/campaign/phone_album.gd").new()
	phone.c.panel_body.add_child(sheet)
	sheet.setup(self)

func delete_photo(filename: String) -> bool:
	if album!=album_path(phone.c.public): return false
	if filename!=filename.get_file() or not filename.ends_with(".png") or selected!=filename: return false
	var index=photos.find_custom(func(item): return item.file==filename)
	if index<0: return false
	var item=photos.pop_at(index)
	if not save_index():
		photos.insert(index,item); return false
	var path=album.path_join(filename)
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK:
		photos.insert(index,item); save_index(); return false
	selected="" if photos.is_empty() else photos[mini(index,photos.size()-1)].file
	return true

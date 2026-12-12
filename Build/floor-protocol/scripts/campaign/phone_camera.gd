extends Node
## Local camera media; never changes authoritative evidence or guesses identities.
var phone
var view: SubViewport
var camera: Camera3D
var preview: TextureRect
var feedback: Label
var shutter: Button
var gallery_button: Button
var front=false
var thermal=false
var zoom=1.0
var bearing=Vector2.ZERO
var busy=false
var generation=0
var album=""
var photos=[]
var selected=""
var delete_pending=false
var avatar_was_visible=false
var selfie_actor: Node3D
var heat_pairs=[]
var thermal_stage: Node3D
var thermal_materials={}
var saved_flash: ColorRect
var live=false
var scanning=false
var scan_clock=0.0
var overlay: CanvasLayer
var mode_label: Label
var heat_seen={}
var heat_refresh=0.0
var sensors={}
var source_world: World3D
var source_roots=[]
var thermal_scene=preload("res://scripts/campaign/phone_thermal_scene.gd").new()
var main_suspended=false
var previous_disable_3d=false
var pair_revision=Vector2i(-1,-1)
var preview_clock=0.0
var quality_seen=-1
var scan_ui

func _ready():
	process_priority=10
	get_tree().node_added.connect(thermal_scene.added)
	get_tree().node_removed.connect(thermal_scene.removed)
	# Skeleton modifiers move the held phone after ordinary _process calls.
	RenderingServer.frame_pre_draw.connect(update_camera)

func _exit_tree():
	if RenderingServer.frame_pre_draw.is_connected(update_camera): RenderingServer.frame_pre_draw.disconnect(update_camera)
	if get_tree().node_added.is_connected(thermal_scene.added): get_tree().node_added.disconnect(thermal_scene.added)
	if get_tree().node_removed.is_connected(thermal_scene.removed): get_tree().node_removed.disconnect(thermal_scene.removed)
	release_sensors()

func storage():
	var path="user://phone/"+str(phone.c.public.get("evidence_album",phone.c.public.get("seed",0)))
	if album==path: return
	stop(); album=path; photos=[]; selected=""; delete_pending=false
	DirAccess.make_dir_recursive_absolute(album)
	if FileAccess.file_exists(album+"/album.json"):
		var data=JSON.parse_string(FileAccess.get_file_as_string(album+"/album.json"))
		if data is Array:
			for item in data:
				if item is Dictionary and str(item.get("file","")).is_valid_filename() and FileAccess.file_exists(album+"/"+str(item.file)): photos.append(item)

func page(wants_scan: bool=false):
	if wants_scan: front=false; thermal=false; zoom=1.0; bearing=Vector2.ZERO
	storage(); start(); live=true; scanning=wants_scan; scan_clock=0
	phone.c.panel.hide(); phone.device.dismiss(false); phone.backdrop.hide()
	phone.c.game.ui_block=false
	var p=phone.c.game.local_player; p.monitor=false; p.stationary_monitor=false
	if not main_suspended:
		previous_disable_3d=phone.c.game.get_viewport().disable_3d
		phone.c.game.get_viewport().disable_3d=true; main_suspended=true
	overlay=CanvasLayer.new(); overlay.name="CameraOverlay"; overlay.layer=9; add_child(overlay)
	if scanning:
		scan_ui=preload("res://scripts/campaign/phone_scan_view.gd").new(); overlay.add_child(scan_ui); scan_ui.setup(phone,view.get_texture()); preview=scan_ui.preview
		resize_sensor(); phone.c.game.pointer.resume_from_ui(); return
	var root=Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter=Control.MOUSE_FILTER_IGNORE; root.theme=phone.c.panel.theme; overlay.add_child(root)
	preview=TextureRect.new(); preview.name="LandscapeViewfinder"; preview.texture=view.get_texture(); preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; preview.stretch_mode=TextureRect.STRETCH_SCALE; preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); preview.mouse_filter=Control.MOUSE_FILTER_IGNORE; root.add_child(preview)
	var frame=preload("res://scripts/campaign/phone_viewfinder.gd").new(); frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); frame.mouse_filter=Control.MOUSE_FILTER_IGNORE; root.add_child(frame)
	mode_label=overlay_label(root,Vector2(42,30),Vector2(1100,36),22)
	var power_status=preload("res://scripts/campaign/phone_status.gd").new(); power_status.phone=phone; power_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); power_status.position=Vector2(-154,33); root.add_child(power_status)
	feedback=overlay_label(root,Vector2(42,77),Vector2(1050,36),18)
	var controls=overlay_label(root,Vector2.ZERO,Vector2.ZERO,18)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); controls.offset_left=42; controls.offset_right=-42; controls.offset_top=-88; controls.offset_bottom=-24
	controls.text="WASD 移动 · 鼠标 环顾    左键 / P / Enter 拍照    T 热成像    C 前后镜头    Z 变焦\nG 相册    Esc 返回手机    Tab 收起    F1 释放鼠标"
	if scanning: controls.text="将队友手机上的二维码放入中央取景框 · 靠近至 3 米内\nWASD 移动 · 鼠标 环顾 · Esc 返回巨信 · Tab 收起"
	saved_flash=ColorRect.new(); saved_flash.color=Color(1,1,1,0); saved_flash.mouse_filter=Control.MOUSE_FILTER_IGNORE; saved_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(saved_flash)
	resize_sensor(); refresh_mode_label(); phone.c.game.pointer.resume_from_ui()

func switch_mode():
	generation+=1; busy=false
	var was_live=live
	if is_instance_valid(view): view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	activate_sensor()
	live=was_live
	if is_instance_valid(preview): preview.texture=view.get_texture()
	resize_sensor(); update_camera(); refresh_mode_label()

func overlay_label(parent: Control,at: Vector2,dimensions: Vector2,font_size: int) -> Label:
	var label=Label.new(); label.position=at; label.size=dimensions; label.mouse_filter=Control.MOUSE_FILTER_IGNORE; label.add_theme_font_size_override("font_size",font_size); label.add_theme_color_override("font_color",Color("f2f8ff")); label.add_theme_color_override("font_shadow_color",Color.BLACK); label.add_theme_constant_override("shadow_offset_x",2); label.add_theme_constant_override("shadow_offset_y",2); parent.add_child(label); return label

func refresh_mode_label():
	if scanning:
		if is_instance_valid(mode_label): mode_label.text="巨信 · 扫一扫"
		return
	if is_instance_valid(mode_label): mode_label.text="相机  /  %s  ·  %s  ·  %.0f×      %s      相册 %s / 60"%["热成像 · 模拟表面温度 12–40°C" if thermal else "照片","前置" if front else "后置",zoom,phone.time_text(),photos.size()]

func resize_sensor():
	if not is_instance_valid(view): return
	var dimensions=scan_ui.PREVIEW.size*2.0 if scanning and is_instance_valid(scan_ui) else get_viewport().get_visible_rect().size
	var factor=minf(1.0,1280.0/maxf(dimensions.x,1.0))
	var extent=Vector2i(maxi(2,roundi(dimensions.x*factor)),maxi(2,roundi(dimensions.y*factor)))
	if view.size!=extent: view.size=extent

func input(event: InputEvent) -> bool:
	if not live: return false
	var pointer=phone.c.game.pointer
	# Released mouse clicks on scanner navigation belong to native GUI controls.
	if scanning and is_instance_valid(scan_ui) and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
		if event is InputEventMouseMotion: return false
		if event is InputEventMouseButton and scan_ui.ui_hit(event.position): return false
	if pointer.input(event): return true
	if event.is_action_pressed("fullscreen"):
		phone.c.game.display_settings.toggle(get_window()); phone.c.game.save_settings(); return true
	if event is InputEventKey:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if event.pressed and not event.echo:
			if scanning and key==KEY_ESCAPE: phone.open("juxin"); return true
			if scanning and key in [KEY_P,KEY_ENTER,KEY_KP_ENTER,KEY_T,KEY_C,KEY_Z,KEY_G]: return true
			match key:
				KEY_ESCAPE: phone.open("home"); return true
				KEY_TAB: phone.c.close_panel(); return true
				KEY_G: phone.open("gallery"); return true
				KEY_P,KEY_ENTER,KEY_KP_ENTER:
					if pointer.gameplay(): capture()
					return true
				KEY_T: thermal=not thermal; switch_mode(); phone.c.game.sound.ui("tab"); return true
				KEY_C: generation+=1; busy=false; front=not front; bearing=Vector2.ZERO; update_camera(); refresh_mode_label(); phone.c.game.sound.ui("tab"); return true
				KEY_Z: zoom=2.0 if zoom==1 else 1.0; camera.fov=65.0/zoom; refresh_mode_label(); phone.c.game.sound.ui("adjust"); return true
		# Only movement actions are forwarded; camera shortcuts cannot activate world items.
		for action in ["left","right","forward","back","jump","crouch","sprint"]:
			if event.is_action(action): return false
		return true
	if event is InputEventMouseButton:
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and pointer.gameplay() and not scanning: capture()
		return true
	if event is InputEventMouseMotion:
		if pointer.gameplay():
			var p=phone.c.game.local_player
			if p.hidden and not p.hide_cabinet.is_empty():
				var look=event.screen_relative*phone.c.game.sensitivity
				p.hide_look.x=clampf(p.hide_look.x-look.x,-.44,.44); p.hide_look.y=clampf(p.hide_look.y-look.y,-.26,.26)
			elif not p.hidden:
				p.apply_mouse_look(event.screen_relative)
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
	else:
		source_roots=next; thermal_scene.replace_roots(next)

func activate_sensor():
	var source=phone.c.game.local_player.camera
	var world=source.get_world_3d()
	if source_world!=null and source_world!=world: release_sensors(); prepare_scene()
	source_world=world
	ensure_sensor(thermal,world)
	view=sensors[thermal].view; camera=sensors[thermal].camera; thermal_stage=sensors[thermal].stage
	camera.fov=65.0/zoom; camera.far=minf(source.far,thermal_range()) if thermal else source.far
	if not thermal: camera.environment=source.environment; camera.attributes=source.attributes
	apply_sensor_quality(); view.render_target_update_mode=SubViewport.UPDATE_ONCE; preview_clock=0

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
			holder=Node3D.new(); sensor.add_child(holder); thermal_scene.bind(holder)
		sensors[heat]={"view":sensor,"camera":lens,"stage":holder}

func prime_direct_map(map: Node3D,scene_path: String):
	# Synchronous chapter transitions already assemble their scene in one step.
	# Reuse the same authored cache there; ordinary boots use chunked loading.
	if DisplayServer.get_name()=="headless" or source_roots.size()>0 and source_roots[0]==map: return
	if preload("res://scripts/campaign/offline_preparation.gd").recording or preload("res://scripts/campaign/thermal_preparation.gd").recording: return
	var entry=preload("res://scripts/campaign/thermal_preparation.gd").entry(scene_path)
	if entry.is_empty(): return
	if entry.origin!=map.global_transform: push_error("Prepared thermal map origin differs"); return
	begin_prepared(map,entry)
	for item in entry.chunks:
		var chunk=item.scene.instantiate()
		if not thermal_scene.install_chunk(map,chunk,item.rows):
			chunk.free(); release_sensors(); push_error("Prepared thermal map binding differs"); return

func begin_prepared(map: Node3D,entry: Dictionary):
	release_sensors()
	source_roots=[map]; source_world=map.get_world_3d()
	thermal_scene.reset(source_roots,true)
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
		loading.caption.text="正在准备画面 · 现场镜头 %s/%s"%[i+1,entry.chunks.size()]
		loading.progress.value=94.0+float(i+1)/entry.chunks.size()*4.0
		if Time.get_ticks_usec()-budget_start>=4000:
			await get_tree().process_frame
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
	while true:
		thermal_scene.update(.016,source.global_position,thermal_range())
		if thermal_scene.is_ready(): break
		await get_tree().process_frame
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

func apply_sensor_quality():
	quality_seen=graphics_quality()
	for sensor in sensors.values():
		var target: SubViewport=sensor.view
		target.scaling_3d_scale=.65 if quality_seen==0 else .85 if quality_seen==1 else 1.0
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
	camera.global_transform=source.global_transform
	camera.cull_mask=(source.cull_mask|4) if front else source.cull_mask
	if is_instance_valid(selfie_actor): selfie_actor.visible=front or avatar_was_visible
	if front:
		var handset=phone.c.social.handsets.get(phone.c.game.local_player.peer_id)
		if is_instance_valid(handset): camera.global_transform=handset.front_camera_pose()
		if is_instance_valid(selfie_actor): selfie_actor.show()
	camera.rotate_object_local(Vector3.UP,-bearing.x); camera.rotate_object_local(Vector3.RIGHT,-bearing.y)

func _process(delta):
	var game=phone.c.game
	if game.get("campaign_loading")!=null and game.campaign_loading.busy: return
	if is_instance_valid(game.local_player) and is_instance_valid(game.local_player.camera):
		prepare_scene(); thermal_scene.pump_registry()
	if live:
		var c=phone.c; var p=c.game.local_player
		if not c.enabled or c.game.phase!="playing" or not is_instance_valid(p) or p.captured or p.downed or p.death_until>c.game.state.get("elapsed",0) or c.game.ui_block or not c.actions.talking.is_empty():
			stop(); return
		resize_sensor(); refresh_mode_label()
		if scanning:
			if not phone.online(): phone.open("juxin",false); return
			scan_clock+=delta
			if scan_clock>=.15:
				scan_clock=0; var result=c.social.scan(camera,scan_ui.sensor_region()) if is_instance_valid(scan_ui) else {}
				if not result.is_empty(): phone.juxin.scanned(result); return
		if quality_seen!=graphics_quality(): apply_sensor_quality()
	if not is_instance_valid(view): return
	if thermal:
		thermal_scene.update(delta,game.local_player.camera.global_position,thermal_range())
		camera.far=minf(game.local_player.camera.far,thermal_range())
		var revision=Vector2i(thermal_scene.counters.scans,thermal_scene.counters.created)
		if pair_revision!=revision:
			pair_revision=revision; heat_pairs=thermal_scene.pairs(); thermal_materials=thermal_scene.materials
	preview_clock-=delta
	if preview_clock<=0:
		preview_clock=1.0/[24.0,30.0,60.0][graphics_quality()]
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
	update_camera()

func stop():
	scanning=false
	generation+=1; busy=false; live=false
	if is_instance_valid(overlay): overlay.queue_free()
	overlay=null; mode_label=null; shutter=null; gallery_button=null; scan_ui=null; preview=null
	if is_instance_valid(selfie_actor): selfie_actor.visible=avatar_was_visible
	selfie_actor=null; heat_pairs.clear(); heat_refresh=0
	for sensor in sensors.values():
		if is_instance_valid(sensor.view): sensor.view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if main_suspended:
		phone.c.game.get_viewport().disable_3d=previous_disable_3d; main_suspended=false
	view=null; camera=null; thermal_stage=null

func release_sensors():
	stop(); thermal_scene.clear()
	for sensor in sensors.values():
		if is_instance_valid(sensor.view): sensor.view.queue_free()
	sensors.clear(); source_world=null; source_roots.clear(); thermal_materials.clear(); pair_revision=Vector2i(-1,-1)

func capture():
	if busy or not is_instance_valid(view): return
	if photos.size()>=60: feedback.text="相册已满，请先删除不需要的照片。"; phone.c.game.sound.ui("error"); return
	if DisplayServer.get_name()=="headless": feedback.text="当前没有图形渲染，无法拍照。"; phone.c.game.sound.ui("error"); return
	busy=true; var token=generation
	if is_instance_valid(shutter): shutter.disabled=true
	# Let the budgeted scene finish without blocking movement or the UI.
	if thermal and not thermal_scene.is_ready():
		feedback.text="热成像正在准备，完成后拍照…"
		while not thermal_scene.is_ready():
			await get_tree().process_frame
			if token!=generation or not is_instance_valid(view): return
	var captured_view=view
	var saved_scale=captured_view.scaling_3d_scale; captured_view.scaling_3d_scale=1.0; captured_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	# A cancelled capture must also restore its cached, possibly inactive sensor.
	if is_instance_valid(captured_view): captured_view.scaling_3d_scale=saved_scale
	if token!=generation or not is_instance_valid(view): return
	var picture=captured_view.get_texture().get_image()
	var problem=store_picture(picture,"前置" if front else "后置",thermal,zoom)
	if not problem.is_empty():
		feedback.text=problem; phone.c.game.sound.ui("error")
	else:
		feedback.text="已保存到相册 · 第 %s 天 %s"%[photos.front().day,photos.front().time]; phone.c.game.sound.ui("confirm")
		if is_instance_valid(gallery_button): gallery_button.text="相册 · %s / 60"%photos.size()
		saved_flash.color.a=.8; create_tween().tween_property(saved_flash,"color:a",0.0,.22)
	busy=false
	if is_instance_valid(shutter): shutter.disabled=false

# A local picture, not proof for a host-side mission. Share the same limit,
# index transaction and rollback for the phone shutter and received frames.
func store_picture(picture: Image,lens: String,infrared: bool=false,magnification: float=1.0) -> String:
	storage()
	if photos.size()>=60: return "相册已满，请先删除不需要的照片。"
	var filename="IMG_%s_%s.png"%[int(Time.get_unix_time_from_system()),Time.get_ticks_msec()]
	if picture==null or picture.is_empty() or picture.save_png(album+"/"+filename)!=OK:
		return "照片保存失败，请检查磁盘空间。"
	var at=phone.c.game.local_player.global_position
	photos.push_front({"file":filename,"day":phone.c.public.get("day",1),"time":phone.time_text(),"lens":lens,"thermal":infrared,"zoom":magnification,"position":[at.x,at.y,at.z]})
	if save_index(): return ""
	photos.pop_front(); DirAccess.remove_absolute(album+"/"+filename)
	return "相册索引写入失败，照片未保存。"

func save_index() -> bool:
	var file=FileAccess.open(album+"/album.tmp",FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(photos)); file.flush(); var error=file.get_error(); file.close()
	if error!=OK: return false
	return DirAccess.rename_absolute(album+"/album.tmp",album+"/album.json")==OK

func gallery():
	storage(); var ui=phone.apps
	ui.heading("相册","%s 张照片 · 保存在此战役的本机相册"%photos.size())
	if photos.is_empty(): ui.card(phone.c.panel_body,"留住眼前的一刻","前后镜头及热成像照片都会保存在这里。"); ui.action(phone.c.panel_body,"打开相机",func(): phone.open("camera")); return
	if not selected.is_empty():
		for item in photos:
			if item.file!=selected: continue
			show_photo(phone.c.panel_body,item,360)
			ui.action(phone.c.panel_body,"返回全部照片",func(): selected=""; delete_pending=false; phone.open("gallery",false))
			ui.action(phone.c.panel_body,"确认删除这张照片" if delete_pending else "删除照片",func():
				if not delete_pending: delete_pending=true; phone.open("gallery",false); return
				var old=photos.duplicate(true); photos=photos.filter(func(p): return p.file!=selected)
				if save_index(): DirAccess.remove_absolute(album+"/"+selected); selected=""; delete_pending=false; phone.open("gallery",false)
				else: photos=old; phone.line("删除失败，请检查保存位置。",14))
			return
	var listing=ui.grid(phone.c.panel_body,190)
	for item in photos:
		var card=ui.card(listing); show_photo(card,item,130)
		ui.action(card,"查看照片",func(): selected=item.file; delete_pending=false; phone.open("gallery",false))

func show_photo(parent: Control,item: Dictionary,height: int):
	var image=Image.load_from_file(album+"/"+str(item.file))
	if image==null or image.is_empty(): phone.apps.text(parent,"照片文件无法读取",14); return
	if height<200: image.resize(maxi(1,roundi(180.0*image.get_width()/image.get_height())),180,Image.INTERPOLATE_BILINEAR)
	var texture=TextureRect.new(); texture.texture=ImageTexture.create_from_image(image); texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; texture.custom_minimum_size.y=height; parent.add_child(texture)
	phone.apps.text(parent,"第 %s 天 · %s\n%s · %s · %s×"%[item.day,item.time,item.lens,"热成像" if item.thermal else "照片",item.zoom],13)

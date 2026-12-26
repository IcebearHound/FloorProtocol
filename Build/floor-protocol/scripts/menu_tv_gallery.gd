extends Node
## Warm the screen UI with the menu; defer lazy media until after the dissolve.
const SCREEN_SIZE=Vector2i(1152,864)
const CENTER=Vector3(-.052,.232,.248)
const FRAMING=Vector3(-.004,.232,.248)
const DAMPING=5.5
var stage
var hud
var screen: MeshInstance3D
var television: Node3D
var idle_material: ShaderMaterial
var viewport: SubViewport
var panel
var faces=PackedVector3Array()
var active=false
var opening=false
var input_ready=false
var blend=0.0
var screen_mix=0.0
var panel_pending=false
var drawn_frames=0
var origin: Transform3D
var origin_aim: Vector3
var origin_fov=57.0
var target: Transform3D
var target_fov=40.0
var last_pointer=Vector2.ZERO
var dials=preload("res://scripts/menu_tv_dials.gd").new()

func build(owner):
	stage=owner; name="MenuTVGallery"
	television=stage.scene.get_node("TRAPPEDDressing/TRAPPED_CRT")
	dials.receiver=stage.office.receiver
	screen=stage.scene.get_node("TRAPPEDDressing/Static_")
	idle_material=screen.material_override.duplicate()
	screen.material_override=idle_material
	var local=television.global_transform.affine_inverse()*screen.global_transform
	for vertex in screen.mesh.get_faces(): faces.append(local*vertex)

func open(owner):
	hud=owner
	if not active:
		origin=stage.camera.global_transform; origin_fov=stage.camera.fov; blend=0.0
		origin_aim=origin.origin-origin.basis.z*origin.origin.distance_to(stage.to_global(stage.focus))
	frame_receiver()
	active=true; opening=true; input_ready=false; drawn_frames=0
	stage.select(""); Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func frame_receiver():
	# Frame the two shafts, not just the 4:3 glass. Recalculate on resize
	# even when the player is already watching a recording.
	var aspect=stage.get_viewport().get_visible_rect().size.aspect()
	var distance=maxf(.407,.66/aspect/.965)/(2.0*tan(deg_to_rad(target_fov)*.5))
	target=Transform3D(television.global_basis.orthonormalized(),television.to_global(FRAMING+Vector3(0,0,distance)))

func warmup(owner):
	hud=owner
	prepare_panel(true)
	panel.suspend_playback()
	# Draw the layout during menu preparation, never on the first TV approach.
	await get_tree().process_frame
	await get_tree().process_frame
	if not active and is_instance_valid(viewport):
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		panel.hide()

func prepare_panel(warming: bool=false):
	panel_pending=false
	if not warming and (not active or not opening): return
	if not is_instance_valid(viewport):
		viewport=SubViewport.new(); viewport.name="TVArchiveViewport"; viewport.size=SCREEN_SIZE
		viewport.disable_3d=true; viewport.transparent_bg=false
		add_child(viewport)
		panel=preload("res://scripts/menu_cg_panel.gd").new(); panel.theme=hud.menu_theme()
		viewport.add_child(panel); panel.build(hud,true)
		idle_material.set_shader_parameter("archive",viewport.get_texture())
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	panel.show()

func close(animated: bool=true):
	if not active:
		if not animated: release_cache()
		return
	opening=false; input_ready=false
	dials.release()
	if is_instance_valid(panel) and panel.scrubbing:
		var release=InputEventMouseButton.new(); release.button_index=MOUSE_BUTTON_LEFT
		release.position=last_pointer
		viewport.push_input(release,true)
	if is_instance_valid(panel): panel.suspend_playback()
	if is_instance_valid(viewport): viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if animated and blend>0:
		if is_instance_valid(hud.menu_controls): hud.menu_controls.hide()
	else:
		finish_close(); release_cache()

func finish_close():
	blend=0.0; screen_mix=0.0; active=false; opening=false
	input_ready=false
	stage.camera.global_transform=origin; stage.camera.fov=origin_fov
	idle_material.set_shader_parameter("archive_mix",0.0)
	if is_instance_valid(panel): panel.hide()
	# Seed marker positions at the restored room view before revealing them.
	stage.object_labels.reset_layout()
	if stage.game.phase=="menu" and stage.page=="": stage._layout_objects(0)
	if is_instance_valid(hud) and is_instance_valid(hud.menu_controls): hud.menu_controls.show()

func release_cache():
	if not is_instance_valid(viewport): return
	if is_instance_valid(panel): panel.stop_playback()
	panel=null
	idle_material.set_shader_parameter("archive",null)
	if is_instance_valid(viewport): viewport.queue_free()
	viewport=null

func apply_camera(delta: float):
	# Match menu_stage.drawer_blend, including its long-frame delta cap.
	frame_receiver()
	blend=lerpf(blend,1.0 if opening else 0.0,1.0-exp(-minf(delta,.05)*DAMPING))
	if opening and blend>.99999: blend=1.0
	if not opening and blend<.005: blend=0.0
	stage.camera.global_position=origin.origin.lerp(target.origin,blend)
	stage.camera.look_at(origin_aim.lerp(television.to_global(FRAMING),blend))
	stage.camera.fov=lerpf(origin_fov,target_fov,blend)
	if opening and blend>.995:
		if not is_instance_valid(viewport) or viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED:
			if not panel_pending: panel_pending=true; call_deferred("prepare_panel")
		else:
			drawn_frames+=1
			if drawn_frames>=2: screen_mix=move_toward(screen_mix,1.0,delta/.30)
			if screen_mix==1.0 and not input_ready and blend>.999:
				input_ready=true; panel.start_playback()
	elif not opening:
		screen_mix=move_toward(screen_mix,0.0,delta/.22)
	idle_material.set_shader_parameter("archive_mix",smoothstep(0.0,1.0,screen_mix))
	if input_ready:
		if not stage.game.pointer.owns_focus(): dials.release()
		dials.follow(panel,delta)
	if not opening and blend==0.0:
		stage.camera.global_transform=origin
		finish_close()

func screen_point(at: Vector2,clamp_outside: bool=false) -> Vector2:
	var inverse=television.global_transform.affine_inverse()
	var start=inverse*stage.camera.project_ray_origin(at)
	var direction=inverse.basis*stage.camera.project_ray_normal(at)
	for i in range(0,faces.size(),3):
		var hit=Geometry3D.ray_intersects_triangle(start,direction,faces[i],faces[i+1],faces[i+2])
		if hit!=null: return local_to_pixel(hit)
	if clamp_outside and absf(direction.z)>.0001:
		return local_to_pixel(start+direction*((CENTER.z-start.z)/direction.z)).clamp(Vector2.ZERO,Vector2(SCREEN_SIZE))
	return Vector2(-100,-100)

func local_to_pixel(point: Vector3) -> Vector2:
	return Vector2((point.x+.052)/.432+.5,.5-(point.y-.232)/.326)*Vector2(SCREEN_SIZE)

func television_contains(at: Vector2) -> bool:
	var inverse=television.global_transform.affine_inverse()
	return AABB(Vector3(-.33,-.01,-.21),Vector3(.66,.50,.48)).intersects_ray(inverse*stage.camera.project_ray_origin(at),inverse.basis*stage.camera.project_ray_normal(at))!=null

func left_blank_contains(at: Vector2) -> bool:
	# The dark left bezel belongs to the casing AABB but contains no controls.
	# Use the screen's left edge, so this whole blank strip also exits the TV.
	var inverse=television.global_transform.affine_inverse()
	var start=inverse*stage.camera.project_ray_origin(at)
	var direction=inverse.basis*stage.camera.project_ray_normal(at)
	if absf(direction.z)<.0001: return false
	var distance=(CENTER.z-start.z)/direction.z
	return distance>0 and (start+direction*distance).x<-.268

func input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if not opening:
			finish_close(); return true
		if not input_ready:
			hud.close_modal(); return true
		if left_blank_contains(event.position) or not television_contains(event.position):
			hud.close_modal(); return true
	if not input_ready or not is_instance_valid(viewport): return true
	if event is InputEventMouse:
		if dials.input(self,event): return true
		var copy=event.duplicate()
		copy.position=screen_point(event.position,panel.scrubbing)
		copy.global_position=copy.position
		if copy is InputEventMouseMotion: copy.relative=copy.position-last_pointer
		last_pointer=copy.position
		viewport.push_input(copy,true)
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if dials.hand==dials.NONE: viewport.push_input(event,true)
	return true

func _exit_tree():
	if is_instance_valid(panel): panel.stop_playback()

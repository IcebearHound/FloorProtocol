extends "res://dev/qa_mixer.gd"
## Run with an isolated APPDATA and FLOOR_PROTOCOL_QA_DIR. Uses the real
## desk, renderer and campaign panel, without starting a save slot.
var area: Control

func find_item(key: String) -> Control:
	return area.find_child(key,true,false)

func stroke(code: int):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event,true)
	await frames()

func choose(key: String,i: int):
	var picker=find_item("Select_"+key)
	check(picker.is_visible_in_tree() and not picker.disabled,"available: "+key)
	picker.select(i)
	picker.item_selected.emit(i)
	await frames(2)

func exercise_fsr2():
	var picker=find_item("Select_fsr2")
	var slider=find_item("Slider_锐化强度")
	var labels=["原生分辨率","FSR 2.2 原生抗锯齿","FSR 2.2 质量","FSR 2.2 平衡","FSR 2.2 性能"]
	check(picker.selected==2 and picker.text==labels[2] and slider.editable,"quality survives a preset change")
	await choose("fsr2",0)
	await click(find_item("Quality2"))
	check(picker.item_count==labels.size() and picker.selected==-1,"112.5% is not labelled native")
	var size=root.get_texture().get_size()
	for i in labels.size():
		await click(picker.get_parent().get_node("Next"))
		await frames()
		check(picker.selected==i and picker.text==labels[i],"mode: "+labels[i])
		var mode=Viewport.SCALING_3D_MODE_BILINEAR if i==0 else Viewport.SCALING_3D_MODE_FSR2
		check(root.scaling_3d_mode==mode and is_equal_approx(root.scaling_3d_scale,[1.,1.,1./1.5,1./1.7,.5][i]) and root.get_texture().get_size()==size,"internal scale only: "+labels[i])
		check(slider.editable==(i>0) and find_item("Select_scale").is_visible_in_tree()==(i==0),"one active scale control")
		if i==0:
			await shot("native")
			continue
		check(not root.use_taa and root.screen_space_aa==Viewport.SCREEN_SPACE_AA_DISABLED and root.msaa_3d==Viewport.MSAA_DISABLED,"single temporal AA pass")
	await choose("fsr2",2)
	await click(find_item("Quality0"))
	check(picker.selected==2 and is_equal_approx(root.scaling_3d_scale,1./1.5) and not game.custom_quality(),"FSR independent of quality")
	slider.value=0.
	check(is_equal_approx(root.fsr_sharpness,2.),"0% bypasses sharpening")
	slider.value=1.
	check(is_zero_approx(root.fsr_sharpness),"100% maximum sharpening")
	var writes=game.writes
	var point=slider.get_global_rect().get_center()
	for down in [true,false]:
		var button=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT
		button.pressed=down
		button.position=point; button.global_position=point
		root.push_input(button,true)
		if down:
			var motion=InputEventMouseMotion.new()
			motion.button_mask=MOUSE_BUTTON_MASK_LEFT
			motion.relative=Vector2(slider.size.x*.2,0)
			point+=motion.relative
			motion.position=point; motion.global_position=point
			root.push_input(motion,true)
			check(is_zero_approx(root.fsr_sharpness),"drag does not rebuild render buffers mid-frame")
		await process_frame
	check(game.writes==writes+1 and slider.value>.65 and slider.value<.75 and is_equal_approx(root.fsr_sharpness,2.*(1.-slider.value)),"sharpness drag applies and saves once")
	check(is_equal_approx(find_item("SettingsGuide").surface.get_shader_parameter("sharpen"),.94*slider.value),"temporal sharpness reaches the landing")
	await shot("fsr2")
	game.fsr2.sharpness=0.
	game.set_fsr2_mode(0)
	game._load_settings()
	check(game.fsr2.mode==2 and root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 and is_equal_approx(game.fsr2.sharpness,slider.value),"reload temporal preferences")
	await choose("fsr2",0)
	await click(find_item("RevertDetail"))
	check(game.fsr2.mode==2 and slider.editable and slider.value==.5 and root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2,"undo restores quality and sharpness")
	await choose("fsr2",0)
	await click(find_item("Quality2"))

func filter_undo(surface):
	var film=find_item("Toggle_horror_fx")
	var revert=find_item("RevertDetail")
	var writes=game.writes
	check(film.button_pressed and revert.disabled,"fresh graphics have nothing to undo")
	await click(film)
	check(not game.horror_fx and film.text=="关闭" and not surface.get_shader_parameter("interference") and not revert.disabled,"changing only the filter enables undo")
	await stroke(KEY_R)
	check(game.writes==writes+2 and game.horror_fx and film.button_pressed and film.text=="开启" and surface.get_shader_parameter("interference") and revert.disabled,"R restores preview and switch with one additional write")
	game.horror_fx=false
	game._load_settings()
	check(game.horror_fx,"undo persisted the original filter")

func reopen_from_keyboard() -> bool:
	var stage=game.menu_stage
	var motion=InputEventMouseMotion.new()
	var exit_button=stage.buttons.exit
	motion.position=exit_button.get_global_transform_with_canvas()*(exit_button.size*.5)
	motion.global_position=motion.position
	root.push_input(motion,true)
	await stroke(KEY_ESCAPE)
	check(game.hud.modal.is_empty() and stage.buttons.settings.has_focus() and stage.hover=="settings","Esc restores Settings, not the exit underneath the pointer")
	await stroke(KEY_ENTER)
	await create_timer(.45).timeout
	if game.hud.modal!="settings":
		check(false,"Enter reopens Settings")
		return false
	area=game.hud.modal_controls
	check(find_item("SettingsTab0").has_focus() and find_item("Toggle_horror_fx").button_pressed,"reopened sheet restores focus and saved filter")
	await stroke(KEY_PAGEUP)
	check(find_item("SettingsTab5").has_focus() and find_item("LightingPage").is_visible_in_tree(),"Page Up selects and focuses the previous tab")
	await stroke(KEY_PAGEDOWN)
	check(find_item("SettingsTab0").has_focus() and find_item("AudioPage").is_visible_in_tree(),"Page Down returns focus to sound")
	await click(find_item("SettingsBack"))
	await frames()
	return true

func retry_hold():
	var hold=preload("res://scripts/watch_break.gd").RetryHold.new()
	var attempts=0
	for i in 25:
		if hold.step("R",.1): attempts+=1
	check(attempts==0,"opening pause with R already held does not retry")
	hold.step("",.1)
	for i in 18:
		if hold.step("R",.1): attempts+=1
	hold.step("",.1)
	for i in 18:
		if hold.step("X:0",.1): attempts+=1
	for i in 22:
		if hold.step("X:1",.1): attempts+=1
	check(attempts==0,"release and changing pad cannot pool their hold times")
	hold.step("",.1)
	hold.step("R",.1)
	hold.step("R",4.)
	hold.cancel()
	for i in 24:
		if hold.step("R",.1): attempts+=1
	check(attempts==0 and not hold.ready,"stalls or focus loss never complete a retry")
	hold.step("",.1)
	for i in 50:
		if hold.step("X:0",.1): attempts+=1
	check(attempts==1,"continuous press after release retries once, not once per frame")

func exercise():
	retry_hold()
	area=game.hud.modal_controls
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	var scale_key="scale" if forward else "gl_scale"
	var aa_key="aa" if forward else "msaa"
	var tier=game.graphics_quality
	var original=root.scaling_3d_scale
	if forward:
		check(game.fsr2.mode==2 and root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 and is_equal_approx(original,1./1.5),"fresh profile starts in FSR quality")
	await click(find_item("SettingsTab1"))
	await frames()
	await choose("fps",game.display_settings.LIMITS.find(60))
	await choose("vsync",0)
	check(Engine.max_fps==60 and not game.display_settings.vsync,"pacing")
	var grade=game.display_adjustment
	var copy=grade.find_children("*","BackBufferCopy",false,false).front()
	check(copy is BackBufferCopy and not copy.is_visible_in_tree(),"neutral grade skips its screen copy")
	find_item("Slider_游戏亮度").value=1.10
	check(copy.is_visible_in_tree() and is_equal_approx(grade.material.get_shader_parameter("brightness"),1.10),"brightness alone wakes the world grade")
	find_item("Slider_游戏亮度").value=1.
	find_item("Slider_对比度").value=1.15
	check(grade.visible,"contrast alone wakes the world grade")
	find_item("Slider_饱和度").value=.73
	var surface=find_item("SettingsGuide").surface
	check(not find_item("InspectDetail") and not find_item("LiveView"),"no separate scene preview")
	check(surface.get_shader_parameter("grade").is_equal_approx(Vector3(1.,1.15,.73)),"landing tracks the display grade")
	var mat=game.display_adjustment.material
	check(is_equal_approx(mat.get_shader_parameter("saturation"),.73) and is_equal_approx(mat.get_shader_parameter("contrast"),1.15),"world grade")
	await shot("display")
	await click(find_item("ResetGrade"))
	check(is_equal_approx(game.display_settings.saturation,1.) and is_equal_approx(game.display_settings.contrast,1.),"reset color")
	check(not grade.visible and not copy.is_visible_in_tree(),"reset color parks the entire layer")
	find_item("Slider_饱和度").value=.73
	check(grade.visible and copy.is_visible_in_tree(),"saturation alone restores the post-film grade")
	await click(find_item("SettingsTab4"))
	await frames()
	await filter_undo(surface)
	await click(find_item("Quality2"))
	check(game.graphics_quality==2 and not game.custom_quality() and game.neighborhood_shadows==0,"preset")
	if forward:
		await exercise_fsr2()
	else:
		check(not find_item("Select_fsr2") and not find_item("Slider_锐化强度"),"no temporal controls on Compatibility")
		game.fsr2.mode=3
		game.save_settings()
		game._load_settings()
		check(game.fsr2.mode==3 and root.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR,"fallback preserves Forward+ choice without using it")
	await choose(scale_key,game.RenderQuality.SCALES.find(85.))
	if forward:
		await choose("upscale",2)
		check(root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR and is_equal_approx(root.fsr_sharpness,.6),"spatial upscale and sharpness")
		await choose(scale_key,game.RenderQuality.SCALES.find(100.))
		check(find_item("Select_upscale").disabled and root.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR,"no upscaler at native")
		await choose(scale_key,game.RenderQuality.SCALES.find(85.))
		check(root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR,"recover low-resolution preference")
	await choose(aa_key,1)
	await choose("filter",4)
	var lod=find_item("Select_lod")
	await click(lod.get_parent().get_node("Previous"))
	check(lod.selected==0,"stepper reduces detail")
	check(is_equal_approx(root.scaling_3d_scale,.85) and root.mesh_lod_threshold==2. and root.anisotropic_filtering_level==Viewport.ANISOTROPY_16X,"independent scene detail")
	check(root.msaa_3d==Viewport.MSAA_DISABLED and root.screen_space_aa==Viewport.SCREEN_SPACE_AA_FXAA if forward else root.msaa_3d==Viewport.MSAA_2X,"renderer-specific AA")
	check(game.custom_quality() and not find_item("Quality2").button_pressed,"custom state")
	check(is_equal_approx(surface.get_shader_parameter("render_scale"),.85),"landing tracks internal resolution")
	check(is_equal_approx(surface.get_shader_parameter("far_detail"),0.),"detail step reaches the misty corridor")
	await click(find_item("Toggle_horror_fx"))
	check(not surface.get_shader_parameter("interference"),"disable lamp flicker")
	await click(find_item("Toggle_horror_fx"))
	check(surface.get_shader_parameter("interference"),"restore lamp flicker")
	var right=InputEventKey.new()
	right.keycode=KEY_RIGHT
	right.pressed=true
	lod.grab_focus()
	root.push_input(right,true)
	right.pressed=false
	root.push_input(right,true)
	await frames()
	check(lod.selected==1 and root.mesh_lod_threshold==1.,"keyboard steps the focused value")
	check(find_item("DetailPage").get_global_rect().encloses(find_item("Toggle_horror_fx").get_global_rect()),"all graphics options visible")
	await shot("detail")
	await click(find_item("Toggle_horror_fx"))
	await click(find_item("SettingsTab5"))
	await frames()
	await click(find_item("Shadows2"))
	await choose("atlas",0)
	await choose("softness",0)
	check(root.positional_shadow_atlas_size==1024 and game.neighborhood_shadows==2,"local shadows independent of sun")
	if forward:
		await choose("ao",0)
		await choose("indirect",0)
		await choose("glow",1)
		await choose("fog",0)
	else:
		check(not find_item("Select_ao"),"no unavailable effects")
	if game.render_quality_ticket and not game.render_quality_ticket.done: await game.render_quality_ticket.finished
	var env=game.menu_stage.camera.environment
	check(not env.ssao_enabled and not env.ssil_enabled and env.glow_enabled==forward,"deferred environment")
	check(is_zero_approx(surface.get_shader_parameter("shadow").x),"shadow range reaches the landing")
	check(is_zero_approx(surface.get_shader_parameter("occlusion")),"occlusion reaches the landing")
	await shot("light")
	var edits=game.graphics_detail.duplicate()
	await click(find_item("RevertDetail"))
	check(not game.custom_quality() and game.graphics_quality==tier and is_equal_approx(root.scaling_3d_scale,original),"undo to entry values")
	check(game.horror_fx and find_item("Toggle_horror_fx").button_pressed and surface.get_shader_parameter("interference"),"lighting undo also restores the graphics filter")
	check(is_equal_approx(game.display_settings.saturation,.73),"undo preserves display")
	if forward: game.set_fsr2_mode(0)
	game.set_graphics_quality(2)
	for key in edits: game.set_graphics_detail(key,edits[key])
	game.save_settings()
	game.set_graphics_quality(0)
	if forward: game.set_fsr2_mode(2)
	game._load_settings()
	if forward: check(game.fsr2.mode==0,"saved opt-out wins over quality default")
	check(game.graphics_detail==edits and game.graphics_quality==2 and is_equal_approx(root.scaling_3d_scale,.85) and not env.ssao_enabled,"preferences restored")
	check(Engine.max_fps==60 and is_equal_approx(mat.get_shader_parameter("saturation"),.73),"display saved")
	if not await reopen_from_keyboard(): return
	root.size=Vector2i(1280,720)
	var c=game.campaign
	if not is_instance_valid(c.panel): c.build_ui()
	c.wardrobe.cabinets.c=c
	c.public={"stage":"home"}
	# No player, world or CCTV entities are spawned in this panel fixture.
	game.monitoring.set_process(false)
	game.set_physics_process(false)
	game.hud.hide()
	game.phase="playing"
	game.practice=false
	c.ui.show()
	c.open_panel("pause")
	area=c.panel_body
	await frames()
	await click(find_item("PauseSettings"))
	await frames()
	check(c.panel.get_global_rect().encloses(find_item("SettingsActions").get_global_rect()),"co-op controls fit")
	check(root.get_visible_rect().encloses(c.panel.get_global_rect()),"pause fits at 720p")
	check(find_item("DetailPage").is_visible_in_tree(),"campaign click opens graphics")
	check(find_item("Select_"+scale_key).selected==game.RenderQuality.SCALES.find(85.),"shared selections")
	check(c.panel.get_global_rect().get_center().distance_to(root.get_visible_rect().get_center())<2.,"center on wide display")
	await shot("pause")
	surface=find_item("SettingsGuide").surface
	check(Vector2i(Vector2(root.size)*surface.get_shader_parameter("render_scale"))==Vector2i(1088,612),"85% of 1280x720 without applying UI stretch twice")
	if forward:
		await choose("fsr2",3)
		check(Vector2i(Vector2(root.size)*surface.get_shader_parameter("render_scale"))==Vector2i(752,423),"balanced input resolution updates with the selection")
		check(not find_item("Select_upscale").is_visible_in_tree() and not find_item("Select_aa").is_visible_in_tree(),"temporal mode replaces spatial controls")
		await shot("pause-fsr2")
		await choose("fsr2",0)
		check(is_equal_approx(root.scaling_3d_scale,1.) and root.screen_space_aa==Viewport.SCREEN_SPACE_AA_FXAA,"native restores the chosen edge filter at 100%")
		await click(find_item("RevertDetail"))
		check(root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR and is_equal_approx(root.fsr_sharpness,.6) and is_equal_approx(root.scaling_3d_scale,.85),"undo restores manual spatial scaling")
	await click(find_item("SettingsTab6"))
	await frames()
	var chart=find_item("PadPage")
	check(chart.is_visible_in_tree() and not chart.get_v_scroll_bar().visible,"extended controller chart fits at 720p")
	for label in ["PadStation","Slider_右摇杆灵敏度","Slider_震动强度","PadToggle_tap_to_crouch"]:
		check(chart.get_global_rect().encloses(find_item(label).get_global_rect()),"controller visible: "+label)
	check(find_item("SettingsGuide").get_global_rect().encloses(find_item("PadDeskGuide").get_global_rect()),"live legend under monitor")
	check(c.panel.get_global_rect().encloses(find_item("SettingsActions").get_global_rect()),"save, vote and resume controls stay reachable")
	await shot("pause-pad")
	c.close_panel()
	check(c.panel.material!=surface,"leaving settings releases the landing material")
	check(not c.panel.visible and c.panel.z_index==0,"closed panel releases HUD priority")
	c.ui.hide()
	game.practice=true
	game.phase="menu"
	game.hud.show()
	game.set_physics_process(true)
	game.monitoring.set_process(true)

extends "res://dev/qa_registry_duty.gd"
## Verify rendered pixels and the physical light, not just animation state.
## Door strikes, pointer-to-caption travel and forms are in qa_registry_duty.
var samples=[]

func pose():
	for i in 120: stage.update_view(1.0/60,Vector2.ZERO)
	stage._layout_objects()
	for i in 5: await process_frame
func luminance(color: Color) -> float: return .2126*color.r+.7152*color.g+.0722*color.b
func sign_pixel(picture: Image,uv: Vector2) -> Color:
	var mesh=stage.props.items.sign.meshes[0]
	var bounds=mesh.get_aabb()
	var local=Vector3(lerpf(bounds.position.x,bounds.end.x,uv.x),lerpf(bounds.end.y,bounds.position.y,uv.y),bounds.end.z)
	var pixel=stage.camera.unproject_position(mesh.to_global(local))
	return picture.get_pixelv(Vector2i(pixel)) if Rect2(Vector2.ZERO,Vector2(picture.get_size())).has_point(pixel) else Color(-1,-1,-1)
func capture(label: String) -> Image:
	await RenderingServer.frame_post_draw
	var picture=root.get_texture().get_image(); picture.save_webp(output.path_join(label+".webp"))
	return picture

func run():
	await open_office()
	game.set_game_brightness(1.0); game.set_graphics_quality(1)
	await key(KEY_V); await settle(.8)
	stage.set_process(false); stage.pointer_mode=false; stage.select("")
	stage.exit_flicker.configure(7717)
	var events=stage.exit_flicker.schedule(0)
	var red_at=float(events.red_start)
	var foot_start=red_at-stage.exit_flicker.TRANSITION
	var outage=float(events.outage_start)
	var recovery_start=outage+stage.exit_flicker.OUTAGE_DURATION
	stage.time=0; stage.update_clock(0); stage.update_exit_light(0); await pose()
	check(stage.props.items.size()==21,"twenty-one physical interactions")
	var prints=stage.anomalies.find_children("Footprint_*","MeshInstance3D",false,false)
	check(prints.size()==3,"only three unusual footprints remain")
	check(prints.all(func(p): return absf(p.position.x-1.39)<.14 and is_equal_approx(p.position.y,.003)),"footprints lead through the aisle, clear of the door")
	check(prints.all(func(p): return not p.visible),"footprints are absent by default")
	check(prints[0].material_override!=prints[1].material_override and prints[1].material_override!=prints[2].material_override and prints[0].material_override!=prints[2].material_override,"each footprint has independent opacity control")
	verify_records()
	stage.update_clock(0); await capture("01-registry")
	for frame in 13:
		var at=recovery_start+2.65+frame/60.
		stage.update_exit_light(at)
		stage.door.advance(at,1./60.,stage.exit_state,true,true,true)
	check(stage.door.visitor.visible and stage.door.openness>.4,"automatic power restoration pulls the visitor through the door gap")
	await capture("02-recovery")
	stage.door.cancel()
	stage.update_exit_light(red_at+.04)
	check(stage.exit_state.glimpse==0 and not stage.door.visitor.visible,"red fault does not summon a visitor")
	var sign_material=stage.exit_sign_material
	check(sign_material.get_shader_parameter("sign_texture").resource_path.ends_with("User/exit1.png"),"normal sign retains the unchanged supplied green artwork")
	var red_artwork=sign_material.get_shader_parameter("alarm_texture")
	check(red_artwork is Texture2D and red_artwork.resource_path.ends_with("ExitAnomaly/Exit_Anomaly_Red.png"),"red fault binds a separate complete abnormal sign texture")
	var red_artwork_image=red_artwork.get_image()
	var head_ink=0.0
	for u in [.78,.81,.84]:
		for v in [.18,.22,.26]:
			head_ink+=luminance(red_artwork_image.get_pixelv(Vector2i(Vector2(u,v)*Vector2(red_artwork_image.get_size()))))
	check(head_ink/9.0<.2,"abnormal escape pictogram has no head in the former round-head region")
	var red_glow=stage.scene.get_node("ExitGlow")
	check(sign_material.get_shader_parameter("alarm")==1.0 and red_glow.light_color==Color("ed0903") and red_glow.light_energy>1.5,"whole abnormal sign and physical red corridor lamp activate together")
	var red_sign=await capture("02b-exit-red-anomaly")
	var red_samples=0; var sign_samples=0
	for u in [.1,.3,.5,.7,.9]:
		for v in [.12,.5,.88]:
			var pixel=sign_pixel(red_sign,Vector2(u,v))
			if pixel.r<0: continue
			sign_samples+=1
			if pixel.r>.035 and pixel.r>pixel.g*2 and pixel.r>pixel.b*2: red_samples+=1
	check(sign_samples==15 and red_samples>=12,"actual rendered red fault covers the sign face across text, background and pictogram")
	stage.update_exit_light(red_at+stage.exit_flicker.RED_DURATION+.1)
	check(sign_material.get_shader_parameter("power")==0.0 and sign_material.get_shader_parameter("alarm")==0.0 and red_glow.light_energy==0.0,"red fault ends with a fully extinguished transition")
	await capture("02d-exit-post-blackout")
	stage.update_exit_light(red_at+stage.exit_flicker.RED_DURATION+stage.exit_flicker.TRANSITION+.04)
	check(sign_material.get_shader_parameter("alarm")==0.0 and red_glow.light_color==Color("779079") and red_glow.light_energy>.25,"fault restores the normally lit green sign and green light")
	var restored_sign=await capture("02c-exit-green-restored")
	var wall_gain=0.0; var wall_samples=0
	for x in [1.576,1.67,1.805]:
		for y in [2.15,2.85]:
			var point=Vector2i(stage.camera.unproject_position(stage.to_global(Vector3(x,y,-3.0325))))
			if Rect2i(Vector2i.ZERO,red_sign.get_size()).has_point(point):
				wall_gain+=red_sign.get_pixelv(point).r-restored_sign.get_pixelv(point).r; wall_samples+=1
	check(wall_samples==6 and wall_gain/wall_samples>.005,"red lamp visibly illuminates concrete above and below the changing sign")
	samples.append({"red_sign_samples":red_samples,"total_sign_samples":sign_samples,"red_wall_gain":wall_gain/maxi(wall_samples,1)})
	stage.update_exit_light(foot_start+.26)
	check(prints[0].visible and not prints[1].visible and not prints[2].visible and prints[0].material_override.get_shader_parameter("reveal")>.99,"first footprint lands alone at the far end")
	await capture("03a-footprint-first")
	stage.update_exit_light(foot_start+.86)
	check(prints[0].visible and prints[1].visible and not prints[2].visible and prints[1].material_override.get_shader_parameter("reveal")>.99,"second footprint lands while the first remains")
	await capture("03b-footprint-second")
	stage.update_exit_light(foot_start+1.56)
	check(stage.anomalies.footprint_reveal>.99 and prints.all(func(p): return p.visible),"third footprint completes the short trail towards the player")
	await capture("03c-footprint-third")
	stage.update_exit_light(foot_start+2.85)
	check(prints.all(func(p): return p.visible and p.material_override.get_shader_parameter("reveal")>0 and p.material_override.get_shader_parameter("reveal")<.8),"completed trail fades without another landing")
	stage.update_exit_light(foot_start+3.40)
	check(stage.anomalies.footprint_reveal==0 and prints.all(func(p): return not p.visible),"footprints disappear after brief appearance")
	await capture("03d-footprint-gone")
	stage.update_exit_light(red_at-.12)
	check(sign_material.get_shader_parameter("power")==0.0 and red_glow.light_energy==0.0 and prints[0].visible,"green-to-red transition extinguishes both sign and light while first footprint lands")
	await capture("03e-exit-pre-blackout")
	stage.update_exit_light(outage+1.56)
	check(prints.all(func(p): return p.visible) and red_glow.light_energy==0.0 and stage.exit_state.alarm==0.0,"green-only blackout also reveals the sequential footprint trail")
	await capture("03f-blackout-footprints")
	verify_cycle()
	stage.update_exit_light(0)
	var board_spot=stage.anomalies.board_spot
	var light_point=stage.camera.unproject_position(board_spot.global_position)
	check(board_spot is SpotLight3D and (stage.camera.is_position_behind(board_spot.global_position) or not Rect2(Vector2.ZERO,Vector2(root.size)).has_point(light_point)),"board spotlight source stays outside the screen")
	var quiet_energy=board_spot.light_energy
	var board_dim=await capture("11-board-dim")
	stage.anomalies.update_board_light(14.16)
	check(quiet_energy<.15 and board_spot.light_energy>quiet_energy*2.0 and board_spot.light_energy<.4,"board spotlight briefly flickers while remaining low energy")
	var board_bright=await capture("12-board-flicker")
	var board_delta=0.0; var board_samples=0
	var board=stage.scene.get_node("NoticeBoard")
	for x in [-.19,-.1,.1,.19]:
		for y in [-.2,.0,.20]:
			var point=Vector2i(stage.camera.unproject_position(board.to_global(Vector3(x,y,.10))))
			if Rect2i(Vector2i.ZERO,board_dim.get_size()).has_point(point):
				board_delta+=luminance(board_bright.get_pixelv(point))-luminance(board_dim.get_pixelv(point)); board_samples+=1
	check(board_samples>0 and board_delta/board_samples>.0004,"spotlight flicker visibly illuminates the physical board")
	samples.append({"board_flicker_delta":board_delta/maxi(board_samples,1),"quiet_energy":quiet_energy,"peak_energy":board_spot.light_energy})
	stage.anomalies.update_board_light(16.0)
	check(board_spot.light_energy<.15,"board lighting returns to its dim resting level")
	stage.update_exit_light(0)
	game.hud.open_modal("settings"); await process_frame
	var toggle=game.hud.modal_controls.find_child("Toggle_music_enabled",true,false)
	var music=AudioServer.get_bus_index("Music"); var sfx=AudioServer.get_bus_index("SFX")
	var sfx_volume=AudioServer.get_bus_volume_db(sfx); var music_volume=AudioServer.get_bus_volume_db(music)
	toggle.button_pressed=false; await process_frame
	check(AudioServer.is_bus_mute(music) and is_equal_approx(AudioServer.get_bus_volume_db(music),music_volume),"settings switch preserves volume")
	var slider=game.hud.modal_controls.find_child("Slider_背景音乐",true,false); slider.value=.61
	check(AudioServer.is_bus_mute(music) and is_equal_approx(AudioServer.get_bus_volume_db(sfx),sfx_volume),"volume adjustment preserves music mute and other buses")
	AudioServer.set_bus_mute(music,false); game._load_settings()
	check(AudioServer.is_bus_mute(music),"music disabled preference survives reload")
	toggle.button_pressed=true; await capture("04-settings"); game.hud.close_modal()
	stage.set_process(true)
	await click(stage.buttons.cabinet); await settle(1.45)
	check(stage.drawer_inspecting and stage.props.drawer_open,"drawer opens with inspection camera")
	await capture("05-drawer")
	for id in ["identity","modes"]:
		var point=stage.camera.unproject_position(stage.props.center(id))
		check(stage.props.pick(point)==id and stage.props.drawer_contains(point),"document remains inside drawer click region: "+id)
		move(point); await frames()
		var other=stage.room_buttons["modes" if id=="identity" else "identity"]
		check(stage.room_buttons[id].hot and not other.hot and other.visible,"only the chosen file expands: "+id)
		await capture("05-hover-"+id)
	var outside=Vector2(1380,120)
	move(outside); await frames()
	check(not stage.room_buttons.identity.hot and not stage.room_buttons.modes.hot,"action lines withdraw when leaving the drawer")
	await tap(outside); await settle(1.4)
	check(not stage.drawer_inspecting and not stage.props.drawer_open and stage.camera.fov>48,"outside click closes drawer and returns to main camera")
	stage.set_process(false)
	verify_audio(red_at)
	var file=FileAccess.open(output.path_join("anomalies.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"pixels":samples},"  ")); file.close()
	print("MENU_ANOMALIES_QA checks=",checks.size()," failures=",failures.size())
	if failures.size(): quit(1); return
	game.request_quit()

func verify_records():
	var register=stage.props.items.new.meshes[0].get_active_material(0)
	check(register is StandardMaterial3D and register.albedo_texture.resource_path.ends_with("Binder/Binder_Base_Color.png"),"registration retains the original Binder asset")
	var archive=stage.props.items.continue.meshes
	check(archive[0].mesh.resource_path.contains("SealedEnvelope/") and archive[0].get_active_material(0).albedo_texture.resource_path.ends_with("Redacted_Dossier.png"),"sealed archive retains the authored folded covers and original UV texture")
	check(archive[1].mesh.resource_path.ends_with("ArchiveRecords.obj") and archive[1].get_active_material(0).albedo_texture.resource_path.ends_with("ArchivePages/PaperStack_Base_Color.png"),"sealed archive uses the solid indexed PaperStack asset and its original page-edge texture")
	var cover_bounds=archive[0].transform*archive[0].get_aabb()
	var page_bounds=archive[1].transform*archive[1].get_aabb()
	check(cover_bounds.size.y>.075 and cover_bounds.size.y<.095 and page_bounds.size.y>.065,"sealed archive has substantial cover and page-body thickness")
	check(is_equal_approx(cover_bounds.position.y,0) and page_bounds.position.y>.006 and page_bounds.end.y<.078,"bottom cover contacts the desk and page signatures fit between the covers")
	check(archive[1].mesh.surface_get_array_index_len(0)==144 and page_bounds.size.x<cover_bounds.size.x and page_bounds.size.z<cover_bounds.size.z,"three solid paper signatures retain exposed inset page edges")
	check(archive.size()==4 and archive[2].name=="SealingBand" and archive[2].get_aabb().size.x<.04 and archive[3].name=="FoldedSpine" and archive[3].get_aabb().size.x<.02,"narrow seal and one folded spine bind the dossier without tray or enclosing walls")
	var seal_top=archive[2].position.y+archive[2].get_aabb().end.y
	var stamp=stage.scene.get_node("Baked_Node3D_7/SealedStamp")
	check(seal_top>=cover_bounds.end.y and stamp.position.y>seal_top and stamp.position.y-seal_top<.002,"seal and physical stamp follow the thick top cover")
	check(stage.props.pick(stage.camera.unproject_position(stage.props.center("continue")))=="continue","thick dossier remains selectable from the main menu")
	var radio=stage.props.items.settings.node
	check(radio.is_visible_in_tree() and not stage.props.items.settings.meshes.is_empty() and stage.props.items.settings.title=="收音机","current indexed radio remains present with its settings action")
	var model=stage.scene.get_node("office_wall_clock/IndexedModel")
	for at in [0.0,60.0,2581.0,43201.0,86399.0]:
		stage.update_clock(at)
		var seconds=preload("res://scripts/menu_clock.gd").seconds_at(at)
		check(stage.clock_label.text.begins_with(preload("res://scripts/menu_clock.gd").display_at(at)) and is_equal_approx(model.get_node("MinuteHand").rotation.z,-TAU*fposmod(float(seconds),3600)/3600),"clock and time agree across minute/hour/day: "+str(at))
	check(stage.clock_label.get_theme_font("font")==preload("res://scripts/registry_skin.gd").BODY and not stage.clock_label.has_theme_constant_override("shadow_outline_size"),"time uses clean digits without block shadow")
	var music_buttons=game.hud.menu_controls.find_children("*","Button",true,false).filter(func(b): return b.text.begins_with("音乐  /"))
	check(music_buttons.is_empty(),"footer music button removed")

func verify_cycle():
	var flicker=stage.exit_flicker
	var print_events=[]; var visitor_events=[]
	var prior_print=false; var prior_visitor=false
	var print_samples=0; var visitor_samples=0; var synchronized=true
	for tick in 3760:
		var at=tick*.05
		var state=flicker.sample(at)
		stage.anomalies.update_at(at,state)
		var print_visible=stage.anomalies.footprint_reveal>.001
		var visitor_visible=state.glimpse>0
		if print_visible and not prior_print: print_events.append(at)
		if visitor_visible and not prior_visitor: visitor_events.append(at)
		if print_visible: print_samples+=1
		if visitor_visible: visitor_samples+=1
		if visitor_visible and (state.power<=.75 or state.alarm>0): synchronized=false
		if print_visible and state.power>0 and state.alarm==0: synchronized=false
		prior_print=print_visible; prior_visitor=visitor_visible
	var regular_steps=true; var frequent_glimpses=true
	for i in range(1,print_events.size()):
		var gap=print_events[i]-print_events[i-1]
		if gap<6.0 or gap>21.0: regular_steps=false
	for i in range(1,visitor_events.size()):
		if visitor_events[i]-visitor_events[i-1]>60.0: frequent_glimpses=false
	check(print_events.size()>=15 and regular_steps,"short footprint trails accompany random red episodes and green blackouts")
	check(visitor_events.size()>=14 and frequent_glimpses,"automatic door glimpses never leave a 60-second gap")
	check(synchronized and print_samples>0 and visitor_samples>0,"footsteps and door glimpses follow the light sequence")

func verify_audio(red_at: float):
	var audio=stage.horror_audio
	var stage_cues=[]
	audio.cue_played.connect(func(key,at,event_id): stage_cues.append({"key":key,"at":at,"id":event_id}))
	audio.set_active(false); stage.time=0; stage._process(.025)
	stage.time=red_at-stage.exit_flicker.TRANSITION-.05; stage._process(.025)
	for i in 19: stage._process(.025)
	check(audio.active and stage_cues.filter(func(c): return c.key=="red_fault").size()==1 and stage_cues.any(func(c): return c.key=="footstep"),"actual menu process synchronizes exit and footprint audio")
	var before_loading=stage.time
	game.campaign_loading.busy=true; stage._process(.025)
	check(not audio.active and audio.pool.all(func(p): return not p.playing) and stage.time==before_loading and not stage.door.visitor.visible,"loading early return stops menu voices and freezes the anomaly clock")
	game.campaign_loading.busy=false; game.phase="playing"; stage._process(.025)
	check(not audio.active and not stage.visible,"gameplay keeps menu horror audio inactive")
	var count_before=stage_cues.size()
	game.phase="menu"; stage._process(.025)
	check(audio.active and stage_cues.size()==count_before,"returning to the menu resumes ambience without replaying the current red cue")

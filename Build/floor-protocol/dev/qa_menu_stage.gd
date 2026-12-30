extends "res://dev/qa_registry_duty.gd"
## Menus and a full switchboard fixture; no sockets or LAN addresses.
func run():
	await open_office()
	var hud=game.hud
	check(stage.active and stage.buttons.size()==22 and stage.buttons.has("tape") and stage.buttons.has("achievements"),"twenty-one room controls and achievement index")
	var camera_before=stage.camera.position
	await create_timer(.4).timeout
	check(stage.camera.position.distance_to(camera_before)>.0001,"idle camera motion is active")
	check(stage.scene.get_node("RoomDust").emitting,"foreground particles animate")
	check(stage.navigation.panel.choices.get_child_count()==7 and not stage.navigation.panel.choices.has_node("Menu_continue"),"one campaign entry on the rail")
	check(stage.buttons.new.get_node(stage.buttons.new.focus_neighbor_bottom)==stage.buttons.network,"keyboard navigation goes straight from Start to Network")
	if is_instance_valid(game.sound.music_a):
		check(game.sound.music_mode=="menu" and game.sound.music_a.playing,"menu BGM starts automatically")
		check(game.sound.music_a.stream==game.sound.music_streams.register and game.sound.music_a.stream.loop,"menu BGM loops")
		var music_bus=AudioServer.get_bus_index("Music")
		var muted_before=AudioServer.is_bus_mute(music_bus)
		hud.open_modal("settings"); await process_frame
		var toggle=hud.modal_controls.find_child("Toggle_music_enabled",true,false)
		toggle.button_pressed=muted_before; await process_frame
		check(AudioServer.is_bus_mute(music_bus)!=muted_before,"settings switch changes only music mute")
		toggle.button_pressed=not muted_before; await process_frame
		check(AudioServer.is_bus_mute(music_bus)==muted_before,"settings switch restores playback")
		hud.close_modal()
	for key in stage.buttons:
		var b=stage.buttons[key]
		if b.is_visible_in_tree(): check(root.get_visible_rect().encloses(b.get_global_rect()),"click target on screen: "+key)
	await shot("01-night-registry")
	stage.pointer_mode=false; stage.select("new"); await shot("02-register-hover")
	stage.buttons.network.pressed.emit(); await create_timer(.4).timeout
	check(stage.page=="network" and not is_instance_valid(hud.ip_field),"telephone opens network choices")
	hud.menu_controls.get_node("NetworkPanel").find_child("NetworkChooseJoin",true,false).pressed.emit(); await process_frame
	check(is_instance_valid(hud.ip_field) and stage.page=="network_join","join choice opens room form")
	hud.ip_field.text="127.0.0.1:24572"; hud.ip_field.text_changed.emit(hud.ip_field.text)
	check(game.join_address=="127.0.0.1:24572","network address retained")
	await shot("03-network-register")
	hud.show_menu(); await process_frame; stage.buttons.identity.pressed.emit(); await create_timer(.4).timeout
	check(stage.page=="identity","identity plaque opens name and role settings")
	await shot("04-identity")
	hud.show_menu(); await process_frame; stage.buttons.settings.pressed.emit(); await create_timer(.4).timeout
	check(hud.modal=="settings","equipment opens existing settings")
	hud.close_modal(); hud.show_menu(); await process_frame; stage.buttons.modes.pressed.emit(); await create_timer(.4).timeout
	check(stage.page=="modes","timetable opens independent game modes")
	game.phase="lobby"; game.authority=true
	game.boot_args.append("--host-test")
	var names=["这是一个很长的值班员名字","阿郑","通宵加班的维修工","小槐","W. Ashley B-007","楠","白荔","夜班员工"]
	for i in names.size(): game.roster[i+1]={"name":names[i],"role":i%4}
	hud.show_menu(); await frames()
	check(stage.page=="lobby","lobby displays the roster")
	for viewport in [Vector2i(1024,768),Vector2i(1920,810),Vector2i(1280,720)]:
		root.size=viewport; await frames()
		var panel=hud.menu_controls.get_node("NetworkPanel")
		check(root.get_visible_rect().encloses(panel.get_global_rect()),"switchboard fits "+str(viewport))
		for i in 8:
			var label=panel.find_child("NetworkMember_"+str(i+1),true,false)
			var role=panel.find_child("Seat"+str(i),true,false)
			# The switchboard elides the middle of long names, retaining
			# both ends and the full name on the socket and screen reader.
			var room=label.size.x-2.
			var width=label.get_theme_font("font").get_string_size(names[i],HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
			var fits=label.text==names[i] if width<=room else label.text.begins_with(names[i].left(1)) and "…" in label.text and label.text.ends_with(names[i].right(2))
			check(fits and label.accessibility_name==names[i] and label.get_parent().tooltip_text.begins_with(names[i]+"  /  ") and label.clip_text and not label.get_global_rect().intersects(role.get_global_rect()),"name and job have separate slots: "+str(i+1))
		await shot("05-lobby-%d"%viewport.x)
	game.roster.clear(); game.phase="menu"
	hud.show_menu(); await settle(.6)
	check(stage.buttons.size()==22,"leaving the roster restores every control")
	for id in stage.buttons:
		var button=stage.buttons[id]
		if button.is_visible_in_tree(): check(root.get_visible_rect().encloses(button.get_global_rect()),"720p click target fits: "+id)
	await shot("06-menu-720p")
	var f=FileAccess.open(output.path_join("stage.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures},"  ")); f.close()
	print("MENU_STAGE: ",checks.size()," checks, failures=",failures.size())
	if not failures.is_empty(): quit(1); return
	game.request_quit()

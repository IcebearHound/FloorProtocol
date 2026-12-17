extends "res://dev/qa_registry_interface.gd"
## Launch through the desk. Only real clicks and a drag control the receiver.
class CountingSession extends Session:
	var writes=0
	func save_settings(path: String=""):
		writes+=1
		super.save_settings(path)

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true
	game=CountingSession.new(); root.add_child(game); await frames(5)
	game.campaign.model.save_path="user://qa-mixer.json"
	game.pointer=Pointer.new(); game.pointer.setup(game)
	game.pointer.focused=true; game.pointer.engaged=true
	await create_timer(.7).timeout
	await click(game.menu_stage.buttons.settings); await create_timer(.5).timeout
	check(game.hud.modal=="settings","the menu reaches the settings receiver")
	if game.hud.modal=="settings": await exercise()
	print("MIXER_QA ",checks.size()," checks failures=",failures.size())
	game.request_quit()

func exercise():
	var area=game.hud.modal_controls
	var shell=area.find_child("BloodlinesSettings",true,false)
	var meter=area.find_child("StereoMeter",true,false)
	var master=area.find_child("Slider_主音量",true,false)
	var source=area.find_child("Toggle_music_enabled",true,false)
	var effects=area.find_child("Listen_SFX",true,false)
	var voice=area.find_child("Listen_Voice",true,false)
	var page=area.find_child("SettingsTab1",true,false)
	var window=root.get_visible_rect()
	check(shell and meter and master and source and effects and voice and page,"all channel controls present")
	if failures: return
	check(window.encloses(shell.get_global_rect()),"all settings fit on screen")
	check(meter.is_visible_in_tree() and meter.is_processing(),"stereo meter follows live output only on the mix page")
	var ears=area.find_child("Toggle_noise_cues",true,false)
	check(ears and not ears.button_pressed and area.find_child("AudioPage",true,false).get_global_rect().encloses(ears.get_global_rect()),"optional sound bearings fit under the faders")
	await click(ears); await frames()
	check(game.noise_cues,"sound bearings enabled")
	await shot("audio")
	await click(ears); await frames()
	check(not game.noise_cues,"sound bearings disabled again")
	var initial=source.button_pressed
	var music=AudioServer.get_bus_index("Music")
	var volume=AudioServer.get_bus_volume_db(music)
	await click(source); await frames()
	check(AudioServer.is_bus_mute(music)==initial and is_equal_approx(AudioServer.get_bus_volume_db(music),volume),"switch mutes only the selected bus and remembers its level")
	await click(source)
	var start=master.get_global_rect().get_center()
	var writes=game.writes
	for down in [true,false]:
		var e=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.pressed=down
		e.position=start; e.global_position=start; root.push_input(e,true)
		if down:
			var m=InputEventMouseMotion.new(); m.button_mask=MOUSE_BUTTON_MASK_LEFT
			m.relative=Vector2(master.size.x*.20,0)
			start+=m.relative; m.position=start; m.global_position=start; root.push_input(m,true)
		await process_frame
	check(game.writes-writes==1,"a whole drag commits preferences once")
	check(master.value>=.69 and master.value<.75 and absf(db_to_linear(AudioServer.get_bus_volume_db(0))-master.value)<.001,"drag moves the master fader and the actual bus together")
	var gain=master.value
	master.value=0.
	check(effects.disabled and voice.disabled and voice.text=="静音","silent bus does not offer playback")
	master.value=gain
	await click(effects)
	check(meter.player.playing and meter.player.bus=="SFX","hear the exact battery latch on the effects bus")
	await click(voice)
	check(meter.player.playing and meter.player.bus=="Voice" and effects.text=="试听","voice replaces the previous sample")
	await shot("listen")
	await click(page); await frames()
	check(not meter.is_processing() and not meter.player.playing and voice.text=="试听","leaving stops both the monitor and the audition")
	var mode=area.find_child("DisplayMode",true,false)
	var size_picker=area.find_child("DisplayResolution",true,false)
	var original=game.display_settings.mode
	game.display_settings.mode=2
	check(mode.selected==2 and size_picker.disabled,"display picker tracks external fullscreen changes")
	game.display_settings.mode=original
	var brightness=area.find_child("Slider_游戏亮度",true,false)
	var exposure=area.find_child("Exposure",true,false)
	brightness.value=1.23
	check(exposure.is_visible_in_tree() and is_equal_approx(exposure.level,1.23) and is_equal_approx(game.game_brightness,1.23),"dark print tracks the same gain as the world")
	await shot("display")
	await click(area.find_child("SettingsTab2",true,false)); await frames()
	var sweep=area.find_child("SightGlass",true,false)
	var sight=area.find_child("Slider_垂直视野",true,false)
	var invert=area.find_child("Toggle_invert_y",true,false)
	check(sight.value==79 and not invert.button_pressed,"existing settings retain original angle and axis")
	await click(sight)
	await click(invert)
	check(game.walking_fov==76 and game.invert_y,"physical fader selects whole degrees; click flips the Y axis")
	var m=InputEventMouseMotion.new()
	m.position=sweep.get_global_rect().get_center()+Vector2(22,-20)
	m.global_position=m.position; root.push_input(m,true); await frames()
	check(sweep.offset.length()>10. and sweep.is_visible_in_tree() and not exposure.is_visible_in_tree(),"aim glass receives actual pointer motion")
	var mark=sweep.displacement()
	check(mark.y>0. and mark.x>sweep.offset.x,"narrower lens enlarges the aim mark movement and matches inversion")
	await shot("controls")
	game.walking_fov=79; game.invert_y=false
	game._load_settings()
	check(game.walking_fov==76 and game.invert_y,"preferred field of view and axis survive reload")
	await click(area.find_child("SettingsBack",true,false)); await frames()
	check(game.hud.modal!="settings","desk regains control")

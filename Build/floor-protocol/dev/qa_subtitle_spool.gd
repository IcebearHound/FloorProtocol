extends "res://dev/qa_mixer.gd"
## Walk-in settings, reveal clock, saved link to the campaign and facility.
func exercise():
	var area=game.hud.modal_controls
	var sample=area.find_child("MonitorCaption",true,false)
	var page=area.find_child("SubtitlesPage",true,false)
	var hear=area.find_child("HearCaption",true,false)
	var dark=area.find_child("Toggle_dark_subtitles",true,false)
	check(sample and page and hear and dark,"caption controls under one tab")
	if failures: return
	await click(area.find_child("SettingsTab3",true,false)); await frames()
	var view=sample.caption
	check(view.body.get_theme_font_size("normal_font_size")==25 and not game.dark_subtitles,"previous scale and feather are the default")
	await shot("normal")
	var writes=game.writes
	await click(hear); await frames()
	check(sample.sample.playing and sample.sample.bus=="Voice" and view.elapsed>0 and view.identity!="still","plays a real local voice with letter reveal")
	var id=view.identity
	var at=sample.sample.get_playback_position()
	await click(area.find_child("SubtitleSize1",true,false)); await frames()
	check(id==view.identity and sample.sample.get_playback_position()>at and view.letter_size==30,"resizing does not restart the voice")
	await click(area.find_child("SubtitleSize2",true,false)); await frames()
	await click(dark); await frames(7)
	check(view.dark_backing and game.dark_subtitles and game.subtitle_size==2 and view.letter_size==35,"largest type with solid backing")
	check(game.writes==writes+3,"only three changed settings were persisted")
	var rect=sample.get_global_rect()
	check(rect.grow(1).encloses(view.get_global_rect()) and view.body.get_content_height()<=view.body.size.y+2,"the sample wraps within the monitor")
	check(root.get_visible_rect().encloses(area.find_child("BloodlinesSettings",true,false).get_global_rect()),"receiver fits the viewport on the caption tab")
	await shot("large")
	await click(area.find_child("SettingsTab0",true,false))
	await frames(9)
	check(not sample.sample.playing and not view.reveal and hear.text=="试听","hiding the test stops it")
	game.subtitle_size=0; game.dark_subtitles=false
	game._load_settings()
	check(game.subtitle_size==2 and game.dark_subtitles and view.letter_size==35,"isolated preferences restore without a campaign save")
	var pages=preload("res://scripts/settings_ui.gd").PAGES
	var live=area.find_child("LiveView",true,false)
	check(not live.is_visible_in_tree(),"landing artwork is clear on entry")
	for pressed in [true,false]:
		var v=InputEventKey.new()
		v.keycode=KEY_V
		v.pressed=pressed
		root.push_input(v,true)
		await process_frame
	await frames()
	check(live.is_visible_in_tree(),"V reveals the live monitor")
	var frame=live.get_global_rect()
	for i in pages.size():
		await click(area.find_child("SettingsTab"+str(i),true,false)); await frames()
		check(root.get_visible_rect().encloses(area.find_child("BloodlinesSettings",true,false).get_global_rect()),"monitor under the tab strip fits page "+str(i))
		var tab=area.find_child(pages[i],true,false)
		check(tab.is_visible_in_tree() and not tab.get_v_scroll_bar().visible,"all controls fit on page "+str(i))
		check(frame.is_equal_approx(live.get_global_rect()),"preview stays in place on page "+str(i))

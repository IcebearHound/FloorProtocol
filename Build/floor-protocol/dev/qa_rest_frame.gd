extends "res://dev/qa_field_instruments.gd"
## Time user input, separately from the cost of presenting the first frame.
## Never assert a hardware timing. Exercise one fresh pause, a quick return,
## every tab on both sides of the sheet, a cross-page change and manual save.
const Desk=preload("res://scripts/settings_ui.gd")

func at(key:String):
	return c.panel_body.find_child(key,true,false)

func stroke(k:int):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=k
		event.physical_keycode=k
		event.pressed=down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func press(call:Callable,title:String):
	await process_frame
	var start=Time.get_ticks_usec()
	call.call()
	var answered=Time.get_ticks_usec()
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	var drawn=Time.get_ticks_usec()
	var nodes=c.panel_body.find_children("*","Control",true,false).size()
	print("REST_EDGE ",title," sync=",(answered-start)*.001," draw=",(drawn-start)*.001," controls=",nodes)
	for step in 6: await process_frame

func turn(id:int,k:int) -> bool:
	await press(stroke.bind(k),"tab"+str(id))
	var page=at(Desk.PAGES[id])
	return check(is_instance_valid(page) and page.is_visible_in_tree() and page.get_child(0).get_child_count()>0 and at("SettingsTab"+str(id)).button_pressed,"turned onto "+Desk.TABS[id])

func plate(id:int):
	if DisplayServer.get_name()!="headless": await capture(Desk.PAGES[id])

func drill():
	await create_timer(.65).timeout
	var buttons=[]
	for index in 3:
		await press(stroke.bind(KEY_ESCAPE),"enter"+str(index))
		if not check(c.paused and at("WatchBreak").is_visible_in_tree() and not at("AudioPage").visible,"duty page active on first frame"): return
		if not check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="继续游戏","safe first Enter"): return
		if not check(not at("SettingsTabs").is_visible_in_tree() and at("PauseSettings").is_visible_in_tree(),"only the settings entry appears on the landing"): return
		var menu=at("SettingsActions")
		if not check(at("PauseResume").get_global_rect().end.y<=at("PauseSettings").global_position.y and menu.get_global_rect().end.y<=at("WatchBreak").global_position.y,"vertical commands above the log"): return
		if not check(c.panel_body.get_parent().get_global_rect().encloses(menu.get_global_rect()) and not c.panel_body.get_parent().get_v_scroll_bar().visible,"pause fits without scrolling"): return
		if index==0:
			await plate(7)
			await press(stroke.bind(KEY_ESCAPE),"resume")
		if index==1:
			var original=game.tap_to_run
			for id in [3,6,8,2,0,5,1,4,7]:
				if not await turn(id,KEY_Q): return
				if id==6:
					var change=at("PadToggle_tap_to_run")
					if not check(is_instance_valid(change) and change.button_pressed==original,"pad recalls preferred stance"): return
					await click(change)
					if not check(game.tap_to_run!=original,"pad changes running"): return
				if id==2:
					if not check(at("Toggle_tap_to_run").button_pressed==game.tap_to_run,"keyboard and pad share tap setting"): return
					await click(at("Toggle_tap_to_run"))
					if not check(game.tap_to_run==original,"restore running"): return
				if id in [3,6,2,0,1,4]: await plate(id)
				check(at("SettingsActions").is_visible_in_tree(),"footer kept")
			for id in [4,1,5,0,2,8,6,3,7]:
				if not await turn(id,KEY_E): return
			await click(at("PauseSettings"))
			if not check(at("DetailPage").is_visible_in_tree() and not at("PauseSettings").is_visible_in_tree(),"open settings with the mouse"): return
			await click(at("SettingsTab7"))
			if not check(at("WatchBreak").is_visible_in_tree() and root.gui_get_focus_owner()==at("PauseResume"),"return restores safe focus"): return
			var holder=at("SettingsContent")
			for n in ["ResetGrade","RevertDetail","KeyDeck","Slider_游戏亮度","Slider_震动强度"]:
				check(holder.find_children(n,"",true,false).size()==1,"built only once: "+n)
			await press(stroke.bind(KEY_ESCAPE),"after-loop")
		if index==2:
			for b in c.panel_body.find_children("*","Button",true,false):
				if b.text=="保存进度": buttons.append(b)
			if not check(buttons.size()==1 and not buttons[0].disabled,"one save"): return
			await press(func(): buttons[0].pressed.emit(),"save")
			if not check(c.model.deposit.ok and FileAccess.file_exists(c.model.save_path),"written before resume"): return
			if c.paused: await press(stroke.bind(KEY_ESCAPE),"after-save")
		if not check(not c.paused and not game.ui_block,"hands back to the room"): return
		await create_timer(.44).timeout

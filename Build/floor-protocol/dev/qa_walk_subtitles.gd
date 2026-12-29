extends "res://dev/qa_appointment.gd"
## Set the captions from the pause panel; carry them over to the real handset.
var presented={}
var stable=0
var serial=""
var misses=[]
var split=false

func options() -> bool:
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(9)
	var area=c.panel_body
	var footer=area.find_child("SettingsActions",true,false)
	if not check(is_instance_valid(footer) and area.get_parent().get_global_rect().encloses(footer.get_global_rect()),"pause menu fits save and exit"): return false
	if not await opening_click(area.find_child("PauseSettings",true,false),"game settings"): return false
	if not await opening_click(area.find_child("SettingsTab3",true,false),"caption tab"): return false
	if not await opening_click(area.find_child("SubtitleSize1",true,false),"middle type size"): return false
	if not await opening_click(area.find_child("Toggle_dark_subtitles",true,false),"dark backing"): return false
	await step(7)
	await capture_endpoint("pause-captions")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(33)
	if not await phone_app("设置"): return false
	if not await opening_click(area.find_child("Settings_声音",true,false),"phone sound"): return false
	await step(9)
	var dark=area.find_child("GameToggle_dark_subtitles",true,false)
	if not check(is_instance_valid(dark) and dark.button_pressed and c.actions.textbox.letter_size==30,"phone and in-world dialogue receive the pause choice"): return false
	var largest: Button
	for b in area.find_children("*","Button",true,false):
		if b.tooltip_text=="字幕大小 · 特大": largest=b
	if not await opening_click(largest,"largest size"): return false
	await step(8)
	await capture_endpoint("phone-captions")
	var view=c.actions.textbox
	if not check(game.subtitle_size==2 and view.letter_size==35 and view.dark_backing,"phone switches the actual walking captions"): return false
	key(KEY_TAB); key(KEY_TAB,false); await step(33)
	return check(not c.panel.visible and not game.ui_block,"camera and movement restored")

func observe():
	var view=c.actions.textbox
	if not view.is_visible_in_tree() or view.source_text.is_empty():
		stable=0; return
	var optic=is_instance_valid(c.actions.lens) and c.actions.lens.visible
	var kind="optic" if optic else "decision" if view.reply_height>0 else "phone" if c.panel.visible else "walker"
	var key_id=kind+view.identity
	if key_id!=serial:
		stable=0; serial=key_id
	stable+=1
	if stable!=17: return
	var window=root.get_visible_rect()
	var frame=view.body.get_global_rect()
	if view.letter_size!=35 or not view.dark_backing or view.body.get_content_height()>frame.size.y+2 or not window.grow(2.).encloses(frame):
		misses.append([key_id,frame,view.body.get_content_height(),view.letter_size])
	if view.source_text.ends_with("连不上。"):
		split=view.row_break>0 and view.body.get_line_count()==2 and view.body.get_parsed_text().replace("
","")==view.source_text
		print("CUE ",view.body.get_line_count()," | ",view.row_break," | ",view.body.get_parsed_text().replace("
"," / "))
	if not presented.has(kind):
		presented[kind]=view.identity
		capture_endpoint("caption-"+kind)

func route():
	if not await options(): return
	process_frame.connect(observe)
	await super.route()
	process_frame.disconnect(observe)
	if failures.is_empty():
		check(presented.has("walker") and presented.has("optic"),"free walking and actual optical dialogue have distinct lanes: "+str(presented.keys()))
		check(split,"the work-order line wraps at a pause without losing words or leaving a widow")
		check(misses.is_empty(),"opening captions fit through the repair visit: "+str(misses))

extends "res://dev/qa_hallway_hud.gd"
## Real phone controls over the physical shell. Keep shell decoration passive.
func drill():
	var phone=c.handbook.phone
	await tap(KEY_TAB); await create_timer(.64).timeout
	if not check(c.panel.visible and phone.device.raised,"Tab raises the handset"): return
	await floor_test.shot("launcher")
	var records=c.panel_body.find_children("*","Button",true,false).filter(func(b):return b.text=="记录与核验")
	if check(records.size()==1,"launcher retains the archive"):
		var b=records[0]
		var width=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
		check(b.size.x>=width+4 and c.panel.get_global_rect().encloses(b.get_global_rect()),"longest launcher title has space on one line")
	var settings=c.panel_body.find_children("*","Button",true,false).filter(func(b):return b.text=="设置")
	if not check(settings.size()==1,"native settings button reachable"): return
	await click(settings[0])
	await create_timer(.23).timeout
	check(c.handbook.page=="settings","native settings responds through glass")
	await floor_test.shot("settings")
	await click(phone.device.get_node("PhoneHomeGesture"))
	check(c.handbook.page=="home","home gesture returns to the launcher")
	await create_timer(.23).timeout
	check(phone.device.viewport.render_target_update_mode in [SubViewport.UPDATE_ONCE,SubViewport.UPDATE_DISABLED],"stationary shell has no continuous viewport work")
	await tap(KEY_TAB); await create_timer(.74).timeout
	check(not c.panel.visible and not phone.device.raised,"Tab lowers the handset")
	await aim_at(c.Layout.home_point(c,"EntryInside","HouseA"),"home_door")
	await floor_test.shot("door")
	var held=p.arm_motion.item_models.get("phone")
	if not check(is_instance_valid(held) and held.visible,"held model visible after stowing UI"): return
	var clock=held.get_node("PhoneShell/StandbyClock")
	check(clock.visible and clock.text==phone.time_text() and not held.get_node("PhoneItemScreen").visible,"live lock clock, no blank QR")
	var stand=c.social.handsets.get(p.peer_id)
	if is_instance_valid(stand):
		var lens=stand.to_global(Vector3(.48,3.54,.32)*stand.BODY_SCALE)
		check(stand.front_camera_pose().origin.distance_to(lens)<.0001,"selfie lens registered")
	await tap(KEY_TAB); await create_timer(.58).timeout
	check(c.panel.visible and not held.visible,"no duplicate handset when open")
	c.close_panel()

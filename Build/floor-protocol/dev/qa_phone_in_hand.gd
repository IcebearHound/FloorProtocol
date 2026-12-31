extends "res://dev/qa_hallway_hud.gd"
## Real phone controls over the physical shell. Keep shell decoration passive.
var launcher_builds=0
var sample_count=0
var moving_count=0
var drift=0.0
var lift_shot=false

func inspect_glass():
	var device=c.handbook.phone.device
	if not is_instance_valid(device) or not device.raised or not c.panel.is_visible_in_tree(): return
	sample_count+=1
	if absf(device.rotation)>.00001: moving_count+=1
	if not lift_shot and device.lift>.36 and device.lift<.93:
		lift_shot=true
		root.get_texture().get_image().save_png(dir.path_join("lift.png"))
	for corner in [Vector2.ZERO,device.SCREEN.size]:
		var glass=device.get_global_transform_with_canvas()*(device.SCREEN.position+corner)
		var app=c.panel.get_global_transform_with_canvas()*corner
		drift=maxf(drift,glass.distance_to(app))

func drill():
	var phone=c.handbook.phone
	var watch=func(child):
		if child.name=="PhoneAppHeader": launcher_builds+=1
	c.panel_body.child_entered_tree.connect(watch)
	RenderingServer.frame_post_draw.connect(inspect_glass)
	await tap(KEY_TAB); await create_timer(.64).timeout
	RenderingServer.frame_post_draw.disconnect(inspect_glass)
	c.panel_body.child_entered_tree.disconnect(watch)
	check(launcher_builds==1,"first Tab builds one screen without a launcher flash")
	print("PHONE_GLASS frames=",sample_count," lifting=",moving_count," max_drift=",drift)
	check(moving_count>0 and sample_count>moving_count and drift<.75,"native UI stays registered to the glass on every rendered lift frame")
	if not check(c.panel.visible and phone.device.raised,"Tab raises the handset"): return
	if not check(c.handbook.page=="settings" and phone.settings.section=="network","the first raise shows the network problem"): return
	await click(phone.device.get_node("PhoneHomeGesture")); await create_timer(.23).timeout
	if not check(c.handbook.page=="home","a manual Home survives the active phone task"): return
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
	sample_count=0; moving_count=0; drift=0.
	RenderingServer.frame_post_draw.connect(inspect_glass)
	await key_event(KEY_TAB,true)
	var amount=phone.device.lift
	phone.open("home",false)
	check(amount>0. and amount<1. and is_equal_approx(phone.device.lift,amount),"a live refresh preserves the in-flight pickup")
	await key_event(KEY_TAB,false)
	await create_timer(.58).timeout
	RenderingServer.frame_post_draw.disconnect(inspect_glass)
	check(moving_count>0 and sample_count>moving_count and drift<.75,"glass remains registered across a live refresh")
	check(c.panel.visible and not held.visible,"no duplicate handset when open")
	c.close_panel()

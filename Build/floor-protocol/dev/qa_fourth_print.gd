extends "res://dev/qa_five_day_continuous.gd"
## Reuse the real west bedroom checkpoint, or walk there from collection.
func route():
	var f=c.public.five_day
	var installed=f.done.has("board_west_front")
	var screen=c.five_day.preparation.boarding.boards.west_front
	if not installed:
		if not check(screen.prints.is_empty(),"the bare glass has no marks"): return
		for id in ["board_east","board_north","board_entry_side","board_west_front"]:
			if not c.public.five_day.done.has(id) and not await physical(id): return
		await step(49)
		await capture_endpoint("first")
		check(screen.prints.size()==1 and c.aim()!="five_warm_print","first knock: one palm, no premature action")
		await step(107)
	else:
		await aim(c.targets.five_board_west_front)
		check(screen.replies==0 and screen.seated_at<0.,"no second knocking on load")
	await step(20)
	await capture_endpoint("bedroom")
	print("PRINT ",screen.prints.size()," eye=",p.camera.global_position-c.ORIGIN," aim=",c.aim()," prompt=",c.prompt.text)
	if not check(screen.secured and screen.prints.size()==4 and c.aim()=="five_warm_print" and "掌印" in c.prompt.text,"sealed wood exposes the trace, not more work"): return
	var kits=c.public.five_day.world.preparation.board_kits
	var done=c.public.five_day.done.duplicate()
	var sensor=c.handbook.phone.camera_app
	sensor.storage()
	var count=sensor.photos.size()
	dispatched_key(MOUSE_BUTTON_LEFT); dispatched_key(MOUSE_BUTTON_LEFT,false)
	await step(8)
	if not check(sensor.live and sensor.thermal and not sensor.front and sensor.zoom==1.,"左键 reaches the actual rear thermal sensor"): return
	for i in 1800:
		if sensor.thermal_scene.is_ready(): break
		await process_frame
	await step(9)
	await capture_endpoint("heat")
	print("PRINT registry ",sensor.thermal_scene.counters)
	if "--prepared" in OS.get_cmdline_user_args():
		check(sensor.thermal_scene.prepared and sensor.thermal_scene.counters.map_walks==0 and sensor.thermal_scene.counters.baked_rebuilds==0,"the anomaly never rescans or rebuilds the street")
	for mark in screen.prints:
		var row=sensor.thermal_scene.entries.get(mark.get_instance_id(),{})
		check(is_instance_valid(row.get("proxy")) and row.proxy.is_visible_in_tree() and row.proxy.material_override==mark.infrared,"bound thermal response: "+mark.name)
	if not await take_photo(sensor,count,true): return
	dispatched_key(KEY_T); dispatched_key(KEY_T,false); await step(23)
	await capture_endpoint("optical")
	if not await take_photo(sensor,count+1,false): return
	dispatched_key(KEY_G); dispatched_key(KEY_G,false); await step(24)
	await capture_endpoint("album")
	check(c.handbook.page=="gallery" and not sensor.live,"both photos in the real gallery")
	if not await compare_photos(sensor): return
	key(KEY_TAB); key(KEY_TAB,false); await step(18)
	check(not game.ui_block and c.public.five_day.done==done and c.public.five_day.world.preparation.board_kits==kits,"optional discovery spends no kit or task and releases input")
	p.yaw+=PI; await step(10)
	check(c.aim()!="five_warm_print" and "掌印" not in c.prompt.text,"turning away removes the action")
	var inventory=c.campaign_inventory
	var stock=inventory.contents()
	key(KEY_B); key(KEY_B,false); await step(18)
	check(c.panel.visible and c.handbook.page=="inventory","normal B opens the bag after inspection")
	await capture_endpoint("bag")
	for item in ["aid","battery"]:
		var texture=inventory.item_icon(item)
		check(texture.resource_path=="res://assets/fieldwork/"+item+".png" and texture.get_width()<=320 and texture.get_image().has_mipmaps(),"field cutout and small-size mip chain: "+item)
	key(KEY_B); key(KEY_B,false); await step(8)
	check(not c.panel.visible and stock==inventory.contents(),"bag preview preserves the stacks")

func compare_photos(sensor) -> bool:
	var sheet=c.panel_body.get_node_or_null("ContactSheet")
	if not check(sheet!=null and sheet.compare.visible and sheet.partner==1,"two matched exposures enable comparison"): return false
	var saved=JSON.parse_string(FileAccess.get_file_as_string(sensor.album+"/album.json"))
	check(sheet.matches(saved[0],saved[1]),"pose pairing survives album reload")
	var changed=saved[1].duplicate(true)
	changed.frame[0]+=.12
	check(not sheet.matches(saved[0],changed),"reject moved camera")
	changed=saved[1].duplicate(true); changed.frame[5]+=.12
	check(not sheet.matches(saved[0],changed),"reject a different aim")
	changed=saved[1].duplicate(true); changed.erase("frame")
	check(not sheet.matches(saved[0],changed) and not sheet.matches(saved[0],saved[0]),"reject legacy photos or same sensor")
	if not await opening_click(sheet.compare,"open registered pair"): return false
	var wipe=sheet.wipe
	if not check(wipe.visible and not sheet.remove.visible and not sheet.picture.visible,"full pair replaces single image and hides deletion"): return false
	drag_split(wipe,.5,.46)
	await step(7)
	if not check(absf(wipe.split-.46)<.01,"drag moves the split over the real photograph"): return false
	await capture_endpoint("wipe")
	drag_split(wipe,.46,.76)
	await step(6)
	check(absf(wipe.split-.76)<.01,"drag across the anomaly")
	await capture_endpoint("cross")
	dispatched_key(KEY_LEFT); dispatched_key(KEY_LEFT,false); await step(4)
	check(absf(wipe.split-.72)<.01,"focused wipe accepts arrow keys")
	if not await opening_click(sheet.rows[1],"switch to thermal frame"): return false
	check(sheet.selected==1 and sensor.selected==saved[1].file and sheet.picture.visible and not wipe.visible and sheet.remove.visible,"changing the selected photo closes the wipe")
	if not await opening_click(sheet.remove,"arm deletion"): return false
	check(not sheet.compare.visible and sheet.cancel.visible,"no comparison during deletion")
	if not await opening_click(sheet.cancel,"keep thermal frame"): return false
	if not await opening_click(sheet.compare,"compare from thermal frame"): return false
	check(wipe.infrared==sheet.picture.texture,"heat always appears on the right")
	if not await opening_click(sheet.compare,"return to thermal frame"): return false
	return check(sheet.selected==1 and sheet.picture.visible and not wipe.visible and sensor.photos.size()==saved.size(),"leaving comparison keeps both shots")

func drag_split(wipe,from: float,to: float):
	var rect=wipe.bounds()
	var transform=wipe.get_global_transform_with_canvas()
	var begin=transform*(rect.position+rect.size*Vector2(from,.74))
	var end=transform*(rect.position+rect.size*Vector2(to,.74))
	for down in [true,false]:
		var at=begin if down else end
		var motion=InputEventMouseMotion.new()
		motion.position=at; motion.global_position=at
		if not down: motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		var button=InputEventMouseButton.new()
		button.position=at; button.global_position=at
		button.button_index=MOUSE_BUTTON_LEFT; button.pressed=down
		root.push_input(button,true)

func take_photo(sensor,count: int,thermal: bool) -> bool:
	dispatched_key(KEY_P); dispatched_key(KEY_P,false)
	for i in 240:
		await process_frame
		if not sensor.busy: break
	if not check(sensor.photos.size()==count+1 and sensor.photos.front().thermal==thermal,"shutter saved the selected sensor"): return false
	var frame=Image.load_from_file(sensor.album+"/"+sensor.photos.front().file)
	if not check(frame!=null and not frame.is_empty(),"actual shutter image readable"): return false
	frame.save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR")+("/infrared.png" if thermal else "/daylight.png"))
	await step(24)
	return true

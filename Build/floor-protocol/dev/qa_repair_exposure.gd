extends "res://dev/qa_five_day_continuous.gd"
## Real D3-05 save. Set FLOOR_PROTOCOL_EARLY_PHOTO=1 before fitting
## the rear door to use 左键, otherwise E after the four locks engage.
const Print=preload("res://scripts/campaign/repair_exposure.gd")
var early=false
var first=""
var reviewed=false

func image_at(site: String) -> bool:
	await step(3)
	var s=c.services
	var printout=c.panel.get_parent().get_node_or_null("InspectionPrint")
	var sensor=c.handbook.phone.camera_app
	if not check(is_instance_valid(printout) and is_instance_valid(s.photo(site)),"print and evidence preview arrive together: "+site): return false
	var deadline=Time.get_ticks_msec()+2000
	while is_instance_valid(printout) and printout.developing and Time.get_ticks_msec()<deadline: await step()
	if not check(is_instance_valid(printout) and not printout.developing and not sensor.pending_print.is_valid(),"both copies developed before confirmation: "+site): return false
	await step(14)
	print("PRINT ",site," evidence=",s.photos.get(site)," roll=",sensor.photos.size()," shown=",is_instance_valid(printout))
	await capture_endpoint(site)
	var picture=s.photo(site)
	if not check(s.known.has(site) and is_instance_valid(picture) and picture.get_size()==Vector2(960,540),"actual close-up in the evidence index: "+site): return false
	if not check(is_instance_valid(printout) and printout.site==Print.LABELS[site] and printout.is_visible_in_tree() and printout.warning.is_empty(),"one live print identifies the captured surface"): return false
	if not check(not sensor.photos.is_empty() and sensor.photos[0].lens==Print.LABELS[site] and FileAccess.file_exists(sensor.album+"/"+sensor.photos[0].file),"camera roll holds a local copy: "+site): return false
	var local=sensor.album+"/"+sensor.photos[0].file
	var original=s.photos[site].path
	var data=FileAccess.get_file_as_bytes(original)
	if not check(local!=original and not data.is_empty() and data==FileAccess.get_file_as_bytes(local),"separate, identical PNG in evidence and filmstrip: "+site): return false
	if site==Print.REAR: first=sensor.photos[0].file
	return true

func aim(target: Node3D):
	await super.aim(target)
	if target in [c.targets.garden_door_left,c.targets.five_garage_release] and c.public.five_day.event=="D3-05" and c.public.five_day.done.has("back"):
		await step(3)
		var frame=c.panel.get_parent().get_node_or_null("InspectionFocus")
		check(not is_instance_valid(frame),"no extra camera brackets over the native prompt: "+target.name)
		await capture_endpoint("aim-"+target.name)

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if not await super.physical(task_id,move_to_station): return false
	if task_id=="back_test" and early:
		await aim(c.targets.garden_door_left)
		if not check(c.aim()=="garden_door_left" and "[ 左键 ] 拍下锁扣" in c.five_day.hint(c.aim()) and c.five_day.reinforcement.rear_photo_offered(c.public,c.aim()),"closed rear door offers an early photograph"): return false
		await capture_endpoint("early-aim")
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false)
		if not await image_at(Print.REAR): return false
		if not check(not c.public.five_day.done.has("weakness") and c.public.five_day.world.reinforcement.get("rear_photo_pending",false) and not c.five_day.reinforcement.rear_photo_offered(c.public,c.aim()),"receipt without premature callback or another 左键 offer"): return false
		await save_checkpoint("early")
	if task_id=="weakness":
		if early: return check(false,"左键 should remove the return trip")
		if not await image_at(Print.REAR): return false
	if task_id=="release":
		if not await image_at(Print.GARAGE): return false
		if not await review(): return false
	return true

func input_key(code):
	dispatched_key(code); dispatched_key(code,false)
	await step(6)

func review() -> bool:
	var sensor=c.handbook.phone.camera_app
	sensor.storage()
	var pictures=sensor.photos.filter(func(x): return x.lens in Print.LABELS.values())
	if not check(pictures.size()==2 and (first=="" or pictures[1].file==first),"exactly two captures; later checks do not replace the original"): return false
	for key_name in Print.LABELS:
		if not check(is_instance_valid(c.services.photo(key_name)),"photo decodes from disk "+key_name): return false
	await step(145)
	if not await phone_app("记录与核验"): return false
	var desk=c.panel_body.find_child("RecordDesk",true,false)
	if not check(is_instance_valid(desk),"phone opens evidence desk"): return false
	print("CONTACT ",desk.selected," quotes=",desk.book.quotes)
	await capture_endpoint("desk")
	if c.public.five_day.event=="D4-01":
		var start=c.public.five_day.world.group_visit.frames.size()
		await step(95)
		print("PASSIVE_CAMERA ",start," -> ",c.public.five_day.world.group_visit.frames.size())
		if start<6 and not check(c.public.five_day.world.group_visit.frames.size()>start and is_instance_valid(desk),"live arrival frames do not interrupt yesterday's photo"): return false
	if not check(is_instance_valid(desk),"equipping the phone does not replace the active record desk"): return false
	if not check(desk.book.quotes.has(Print.REAR) and desk.book.quotes.has(Print.GARAGE),"both photographs find their own callback"): return false
	if not check(desk.selected=="fact:"+Print.GARAGE,"last photograph is on top"): return false
	await input_key(KEY_F)
	if not check(desk.zoom==desk.selected,"F inspects a real stored photograph"): return false
	await capture_endpoint("enlarge")
	await input_key(KEY_F); await input_key(KEY_Q)
	if not check(desk.fixed=="fact:"+Print.GARAGE and desk.selected=="fact:"+Print.REAR,"Q pins both views side by side"): return false
	await capture_endpoint("pair")
	if not await actual_button("找到原话"): return false
	await step(8)
	var other=c.panel_body.find_child("RecordDesk",true,false)
	if not check(is_instance_valid(other) and other.book.rows[other.selected].entry.station=="five_frame_back","the selected latch links to the glass reply"): return false
	if not check(other.fixed=="fact:"+Print.REAR,"reading the reply keeps its own photographed subject in view"): return false
	await input_key(KEY_R)
	await step(35)
	if not check(is_instance_valid(other) and other.track==other.selected and other.voice.active and other.voice.player.playing,"play back the glass callback from its photograph"): return false
	await capture_endpoint("reply")
	key(KEY_TAB); key(KEY_TAB,false); await step(6)
	if not await phone_app("相机"): return false
	await step(15); await input_key(KEY_G)
	var album=c.panel_body.find_child("ContactSheet",true,false)
	if not check(is_instance_valid(album) and album.items.size()>=2,"camera opens its saved filmstrip"): return false
	await step(9); await capture_endpoint("album")
	key(KEY_TAB); key(KEY_TAB,false); await step(5)
	reviewed=true
	return check(not c.game.ui_block,"back to normal movement after inspecting both copies")

func route():
	early=OS.get_environment("FLOOR_PROTOCOL_EARLY_PHOTO")=="1"
	if c.public.five_day.done.has("release") and c.public.five_day.event=="D3-05":
		if not await review(): return
	await super.route()
	if c.public.five_day.event=="D4-01" and failures.is_empty():
		await step(10)
		await capture_endpoint("window")
		check(c.aim()!="bedroom_door","looking out of the window does not operate a closed bedroom door off to the side")
		await aim(c.targets.bedroom_door)
		check(c.aim()=="bedroom_door","the bedroom door can still be operated with a direct look")
		await capture_endpoint("bedroom-door")
		if not reviewed: await review()
	check(reviewed,"inspected the archived plates in the phone")

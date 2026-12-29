extends "./qa_story_local_devices.gd"
## Run against the same real controls, range/power loss and chassis
## as the household test. No online permission or camera frame is faked.
var tested=false
var outage=false

func photograph(label: String):
	if DisplayServer.get_name()=="headless": return
	c.refresh_loaded_hud()
	await frames(18)
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	image.save_webp(output.path_join(label+".webp"),false,.96)
	print("LINK_VIEW ",label," ",c.panel.size," ",c.panel_body.size)

func fixture(event: String,done: Array=[]):
	await super.fixture(event,done)
	if event!="D4-02": return
	phone_reset()
	var lock=c.handbook.phone.lock
	lock.load_profile(); lock.configured=true; lock.unlocked=true
	c.handbook.phone.open("terminal",false); await frames(5)
	var page=c.panel_body.get_node("HomeLink")
	check(page.has_node("Network") and not page.has_node("Camera") and not page.has_node("FixedAlarm"),"no phantom cameras or alarm before collection")
	check(find_button(page,"打开实时画面")==null,"no inactive monitor command")
	await photograph("before")
	await press("网络设置")
	check(c.handbook.page=="settings" and c.handbook.phone.settings.section=="network","house line opens actual network preferences")
	c.close_panel(); await frames(3)

func monitor_open():
	if not tested:
		tested=true
		c.handbook.phone.open("terminal",false); await frames(5)
		var page=c.panel_body.get_node("HomeLink")
		var site=c.five_day.preparation.surveillance
		var sockets=[]
		for lens_id in ["room0","room1","room2","garage","yard","entry","backyard"]:
			sockets.append([lens_id,page.short_name(lens_id),true,true,false,c.Layout.camera_label(lens_id)])
		var grid=page.lens_grid(sockets)
		grid.size.x=381; grid.position.x=-1024; root.add_child(grid)
		await frames(3)
		check(grid.columns==4 and grid.size.x<=381 and grid.get_child(6).position.y>grid.get_child(3).position.y and grid.get_child(6).get_rect().end.x<=381,"seven lenses wrap onto two rows at three-bedroom capacity")
		grid.queue_free()
		await photograph("backup")
		var key=page.find_child("Lens_yard",true,false)
		var bedroom=page.find_child("Lens_room0",true,false)
		check(page.has_node("Spiderbot") and page.has_node("FixedAlarm") and page.has_node("Camera") and page.has_node("Network"),"actual camera, bot, independent alarm and router")
		check(key!=null and bedroom!=null and not key.status[2] and bedroom.status[3],"only installed online camera carries a live lens")
		var sig=c.handbook.phone.signature()
		c.model.data.total_time+=.1; publish()
		check(c.handbook.phone.signature()==sig,"clock tick does not tear down a focused device")
		if key:
			key.pressed.emit(); await frames(3)
			check(not c.panel.visible and site.guided_key()=="camera_yard","select an empty socket to mark the physical side yard and close phone")
			check(not c.public.cameras.has("yard") and not site.mark_site("room0") and not site.mark_site("entry"),"no remote installation or invalid waypoint")
		# mark_site puts a protected phone back in the pocket. Give this
		# in-memory fixture a temporary PIN. Never read or write a user PIN.
		var lock=c.handbook.phone.lock
		var code=str(randi_range(100000,999999))
		lock.salt=Crypto.new().generate_random_bytes(16).hex_encode()
		lock.pin_hash=(lock.salt+code).sha256_text()
		c.handbook.phone.open("terminal",false); await frames(4)
		check(c.handbook.page=="lock" and not lock.unlocked,"putting the phone away after marking still locks a protected profile")
		lock.edit_pin(code); await frames(4)
		page=c.panel_body.get_node("HomeLink")
		bedroom=page.find_child("Lens_room0",true,false)
		await photograph("pinned")
		if bedroom:
			c.channel="garage"; bedroom.pressed.emit(); await frames(4); c.update_cameras()
			check(c.handbook.page=="monitor" and c.channel=="room0" and is_instance_valid(c.camera_feed) and c.camera_feed.texture==c.optical_views.room0.get_texture(),"tap fitted bedroom lens, open the correct physical feed")
			await photograph("channel")
		c.handbook.phone.open("terminal",false); await frames(4)
		c.handbook.map_route_mode="pin"; c.handbook.tracked_event="D3-05"
		await press("定位设备")
		check(c.handbook.page=="map" and c.handbook.map_route_mode=="task" and c.handbook.destination()=="five_fixed_alarm","alarm selection replaces an old task and pin, without moving the saved pin")
		var notices=c.services.notifications
		var unseen=notices.unread()
		notices.push("test:map-overlap","值班室","门外有人。","messages")
		notices.advance_pending()
		check(not is_instance_valid(notices.toast) and notices.unread()==unseen+1 and notices.pending.any(func(row):return row[0]=="值班室"),"an incoming message stays available without covering the map header")
		check(notices.entries.filter(func(row):return str(row.key).begins_with("robot:")).size()==1,"pairing a live camera produces only one receipt")
		await photograph("alarm")
	await super.monitor_open()
	if not outage and c.handbook.page=="monitor" and not c.handbook.phone.device_online("monitor"):
		outage=true
		var loss=c.panel_body.get_node_or_null("LinkBreak")
		check(is_instance_valid(loss) and loss.size.y>c.panel.size.y*.62 and not is_instance_valid(c.camera_feed),"loss of signal replaces live image with connection test")
		await photograph("loss")
		await press("返回家庭")
		check(c.handbook.page=="terminal","connection test returns directly to installed devices")

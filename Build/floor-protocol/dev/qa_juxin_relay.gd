extends "res://dev/qa_bedside_relay.gd"
## Real ENet residents and original pose callbacks. Stage only the cellular
## time and the starting separation in an isolated first-day apartment.
func expected_event(): return "D1-01"

func owner_route():
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","loopback lobby"): return
	write("lobby")
	if not await wait_for(func():return game.roster.size()==2,"real client joined"): return
	await game.campaign_loading.begin(false)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both residents present",180.): return
	await play_scene()

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"new guest arrives",180.): return
	await play_scene()

func residents() -> bool:
	p=game.local_player; game.pointer.engaged=true
	if not await wait_for(func():return game.players.size()==2,"two residents in the apartment",15.): return false
	if "--prepared" in OS.get_cmdline_user_args(): check(not game.campaign_loading.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"prepared map")
	if not await join_at("arrived"): return false
	if host:
		for id in game.players:
			var profile=c.phone_power.ensure(id)
			profile.settings.cellular=true
			profile.cellular_seconds=180.0
		c.phone_power.publish()
	if not await wait_for(func():return c.handbook.phone.online(),"active mobile data",10.): return false
	var other=game.players.keys().filter(func(id):return id!=p.peer_id)[0]
	if host: c.rehouse_player(other,p.global_position-p.global_basis.z*1.72)
	await step(40)
	if not await join_at("close"): return false
	var diff=game.players[other].global_position-p.global_position
	p.apply_mouse_look(Vector2(wrapf(p.yaw-atan2(-diff.x,-diff.z),-PI,PI),p.pitch+.11)/game.sensitivity)
	await step(14)
	c.handbook.phone.open("juxin",false)
	await step(22)
	if not await ready_phone(): return false
	await step(15)
	return await join_at("online")


func tap_control(node: Control,label: String) -> bool:
	if not check(is_instance_valid(node) and node.is_visible_in_tree(),"visible "+label): return false
	var at=node.get_global_transform_with_canvas()*(node.size*.5)
	var move=InputEventMouseMotion.new()
	move.position=at; move.global_position=at; root.push_input(move,true)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=at; event.global_position=at; event.pressed=down; event.button_index=MOUSE_BUTTON_LEFT
		root.push_input(event,true)
	await step(5)
	return true

func choose(action: String) -> bool:
	var menu=c.handbook.phone.juxin
	if not await tap_control(menu.chrome.find_child("JuxinPlus",true,false),"exchange"): return false
	await step(14)
	if not check(is_instance_valid(menu.tools),"exchange tray"): return false
	if not marked(side+"-tray-done"):
		await shot("tray")
		write(side+"-tray-done")
	return await tap_control(menu.tools.find_child("Juxin_"+action,true,false),action)


func play_scene():
	if not await residents(): return
	var tel=c.handbook.phone
	if not await tap_control(tel.juxin.chrome.find_child("JuxinPlus",true,false),"quick actions"): return
	await take(KEY_ESCAPE)
	if not check(c.panel.visible and not is_instance_valid(tel.juxin.tools),"Esc dismisses the tray only"): return
	var credited=c.social.cents()
	for kind in ["friend","receive","pay"]:
		if host:
			if not await show_code(kind): return
		else:
			if not await aim_code(kind): return
		if not await join_at(kind+"-done"): return
		check(credited==c.social.cents() and c.social.pending.is_empty(),"reading alone cannot transfer funds: "+kind)
		if host:
			await take(KEY_TAB)
			if not check(not tel.juxin.world_show and c.panel.visible,"Tab withdraws "+kind): return
			await step(10)
			tel.open("juxin",false)
			await step(12)
		if not await wait_for(func():return c.social.views.get(1,{}).get("kind","").is_empty(),"retire "+kind,10.): return
		if not await join_at(kind+"-away"): return
	if not host:
		if not await choose("scan"): return
		await step(10)
		await take(KEY_ESCAPE)
		check(c.handbook.page=="juxin" and c.panel.visible and not tel.camera_app.live and not root.disable_3d,"Esc returns to messages and restores the room")
	if not await join_at("scans-complete"): return
	await correspondence()

func chat_button(key: String) -> Button:
	return c.panel.find_child(key.validate_node_name(),true,false) as Button

func has_reply(message: String) -> bool:
	var body=c.handbook.phone.apps.chat_body
	return is_instance_valid(body) and body.find_children("*","Label",true,false).any(func(entry):return entry.text==message)

# Use the same two residents after they exchange codes. The new message
# typed before the server replies must survive both the ACK and Back.
func correspondence():
	var tel=c.handbook.phone
	var apps=tel.apps
	var peer=game.players.keys().filter(func(id):return id!=p.peer_id)[0]
	var thread="peer:"+str(peer)
	var row="JuxinConversation_"+thread
	var body="在门口等我。"
	var draft="还要去拿手电。"
	var response=c.services.QUICK[1]
	tel.juxin.go("chat")
	await step(12)
	if not await join_at("messages-open"): return
	if host:
		if not await wait_for(func():return c.services.unread.get(thread,0)==1 and is_instance_valid(chat_button(row)) and chat_button(row).accessibility_name.contains(body),"private row displays guest text and one unread",12.): return
		if not await tap_control(chat_button("JuxinUnread"),"unread filter"): return
		if not check(not chat_button("JuxinConversation_team").is_visible_in_tree(),"private message does not mark the group unread"): return
		if not await tap_control(chat_button(row),"guest's message"): return
		if not check(has_reply(body) and not c.services.unread.has(thread),"opening just the sender clears the badge"): return
		if not await tap_control(chat_button("JuxinEmojiToggle"),"reply drawer"): return
		var choices=apps.composer.extras.find_children("*","Button",true,false).filter(func(item):return item.text==response)
		if not check(choices.size()==1,"one matching reply"): return
		if not await tap_control(choices[0],"answer privately"): return
	else:
		if not await tap_control(chat_button(row),"message the host"): return
		if not check(is_instance_valid(apps.entry) and apps.contact==thread,"direct message composer"): return
		var field=apps.entry
		if not await tap_control(field,"focus the private editor"): return
		field.text=body; field.text_changed.emit(body)
		for down in [true,false]:
			root.push_input(preload("res://dev/pointer_phone_input.gd").field_event(KEY_ENTER,down),true)
		if not check(apps.pending_drafts.has(thread),"Enter submits the private draft before the next frame"): return
		# The user can correct a draft and undo that edit before receipt.
		# Equal text does not give the old ACK ownership of the new draft.
		field.text=draft; field.text_changed.emit(draft)
		field.text=body; field.text_changed.emit(body)
		if not await wait_for(func():return not apps.pending_drafts.has(thread) and has_reply(body),"server acknowledged the original message",12.): return
		if not check(field.text==body and apps.drafts.get(thread)==body,"the later identical draft survives the reply acknowledgement"): return
		field.text=draft; field.text_changed.emit(draft)
	if not await wait_for(func():return has_reply(response),"reply visible to both residents",12.): return
	if not check(c.services.messages.size()==2 and not c.services.unread.has(thread),"each direct message delivered once, no false unread in the open chat"): return
	await shot("private")
	if not await tap_control(chat_button("JuxinBack"),"back to the inbox"): return
	if not await tap_control(chat_button("JuxinConversation_team"),"team thread"): return
	if not check(not has_reply(body) and not has_reply(response) and apps.entry.text.is_empty(),"no private messages or drafts in group chat"): return
	if not host:
		if not await tap_control(chat_button("JuxinBack"),"leave team"): return
		if not await tap_control(chat_button(row),"reopen host chat"): return
		check(apps.entry.text==draft,"unsent draft restored only for the host conversation")
	await join_at("end")

func show_code(kind: String) -> bool:
	var menu=c.handbook.phone.juxin
	if not await join_at(kind+"-aim"): return false
	if not await choose(kind): return false
	if not await wait_for(func():return is_instance_valid(menu.present_code) and not menu.present_code.disabled,"world code assigned "+kind,5.): return false
	await step(18)
	var key=menu.present_code
	check(menu.chrome.get_global_rect().encloses(key.get_global_rect()) and not menu.c_scroll().visible,"show control fits without scrolling "+kind)
	await shot(kind)
	if not await tap_control(key,"present "+kind): return false
	if not check(menu.world_show and not c.panel.visible and not c.handbook.phone.device.visible,"single handset raised: "+kind): return false
	if not await wait_for(func():return p.equipment.current_item=="phone" and c.social.handsets[1].screen.is_visible_in_tree(),"sender grip "+kind,6.): return false
	check("收回"+menu.CODES[kind][0] in c.handbook.quickbar.text,"holding HUD identifies "+kind)
	if kind=="friend": await shot("raised")
	return true

func aim_code(kind: String) -> bool:
	var tel=c.handbook.phone
	var menu=tel.juxin
	var camera=tel.camera_app
	if not await choose("scan"): return false
	if not check(camera.scanning and camera.scan_ui.is_visible_in_tree() and tel.device.raised,"physical scanner"): return false
	if game.pointer.gameplay(): await take(KEY_F1)
	if not check(not game.pointer.gameplay(),"release pauses scanning"): return false
	if not await join_at(kind+"-aim"): return false
	var prop=c.social.handsets[1]
	if not await wait_for(func():return c.social.views.get(1,{}).get("kind","")==kind and prop.screen.is_visible_in_tree() and prop.screen.get_meta("payload","")==c.social.payload(1),"visible remote code "+kind,10.): return false
	var reader=camera.scan_ui
	look(p,prop.screen)
	await step(35)
	if not check(camera.live and reader.passes==0 and c.social.scan(camera.camera,reader.sensor_region()).get("kind","")==kind,"centered code stays inert while released: "+kind): return false
	if kind=="friend":
		check(not c.handbook.quickbar.visible and not c.campaign_inventory.slots.visible and not c.handbook.stamina.visible and not c.survival.health_bar.visible,"scanner owns the whole display")
		await shot("released")
		if not await occlusion(camera,prop): return false
		p.apply_mouse_look(Vector2(.40/game.sensitivity,0))
		await step(6)
	if not await tap_control(reader.preview,"take the lens"): return false
	if kind=="friend":
		if not await wait_for(func():return camera.scanning and reader.sample.get("state","")=="center","guides a partially framed code",3.): return false
		await shot("align")
		look(p,prop.screen)
		if not await wait_for(func():return camera.scanning and reader.passes>0,"shows lock before resolving",2.): return false
		await shot("locked")
	if not await wait_for(func():return not camera.live and c.handbook.page=="juxin" and c.panel.visible,"read "+kind,5.): return false
	if kind=="friend":
		if not await wait_for(func():return c.social.own.friends.any(func(friend): return int(friend.peer)==1),"host confirmed contact",5.): return false
		await step(12)
		check(menu.last_contact=="peer:1" and menu.tab=="contacts","scanned resident comes first")
		await shot("friend")
	else:
		check(menu.transfer_peer==1 and menu.transfer_kind==kind and menu.amount.text.is_empty(),"right direction, blank amount: "+kind)
		await step(14)
		await shot(kind)
		if not await tap_control(menu.chrome.find_child("JuxinBack",true,false),"cancel "+kind): return false
		check(menu.transfer_peer==0,"closed transfer "+kind)
	return true

func occlusion(camera,prop) -> bool:
	var lens=camera.camera
	var wall=StaticBody3D.new(); wall.collision_layer=1; c.add_child(wall)
	wall.global_transform=lens.global_transform
	wall.global_position=(lens.global_position+prop.code_center())*.5
	var block=CollisionShape3D.new(); block.shape=BoxShape3D.new()
	block.shape.size=Vector3(.45,.45,.04); wall.add_child(block)
	await physics_frame; await physics_frame
	var obscured=c.social.scan_sample(lens,camera.scan_ui.sensor_region())
	wall.queue_free(); await physics_frame; await physics_frame
	if not check(obscured.is_empty(),"no scan or marker through a wall"): return false
	var back=Camera3D.new()
	c.add_child(back)
	back.global_position=prop.code_center()-prop.global_basis.z*.8
	back.look_at(prop.code_center())
	var reversed=c.social.scan_sample(back,camera.scan_ui.sensor_region())
	back.queue_free()
	return check(reversed.is_empty(),"the back of the phone has no readable code")

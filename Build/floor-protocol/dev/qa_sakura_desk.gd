extends "res://dev/qa_switchboard_relay.gd"
## Only a loopback ENet room and the offline console fixture. No clipboard
## writes, launcher automation or network account is required.
var copied=[]

func owner_route():
	var session=game.network_session
	var tunnel=session.tunnel
	dir=dir.replace("\\","/")
	var client=dir.path_join("frpc.exe")
	if not check(OS.get_environment("FLOOR_PROTOCOL_TEST_LOCAL_ONLY")=="1" and FileAccess.file_exists(client) and not tunnel.configured(),"fresh test profile with offline fixture"): return
	tunnel.bridge_path=client
	OS.set_environment("FLOOR_FIXTURE_MODE","normal")
	session.copy_invitation=func(value): copied.append(value)
	session.toggle_mapping()
	if not check(not tunnel.running() and not session.has_node("SakuraSetup"),"no mapping from the title screen"): return
	game.listen_port=port
	game.boot_args.append("--host-test")
	game.menu_stage.present_network(game.hud,"host")
	await process_frame; await process_frame
	if not await click_key("NetworkHost"): return
	if not check(game.phase=="lobby" and session.can_map(),"only host in an ENet room"): return
	check(panel().map_key.text=="樱花一键联机" and not panel().has_node("NetworkMapSetup"),"single launcher action")
	await shot("before")
	if not await click_key("NetworkMap"): return
	if not check(tunnel.running() and not session.has_node("SakuraSetup"),"first click starts without setup"): return
	if tunnel.phase=="starting": check(panel().copy_key.disabled,"no LAN address offered as public while waiting")
	if not await wait_for(func():return panel().endpoint.text=="edge.example:33301","confirmed public address and external port",10.): return
	check(session.invite_addresses()[0]==panel().endpoint.text,"phone and lobby share the same public address")
	check(panel().map_key.text.contains("停止") and "外网" in panel().get_node("LineType").text,"active mapping controls")
	await shot("online")
	if not await click_key("NetworkCopy"): return
	check(copied==["edge.example:33301"] and panel().copy_key.text=="已复制","copy only the public endpoint")
	# The campaign has not set up the handheld yet. Mount its real invitation
	# card with the same host, without starting a five-day save.
	var phone=preload("res://scripts/campaign/phone_ui.gd").new()
	phone.c=c; phone.apps.phone=phone; phone.network.phone=phone
	var card=VBoxContainer.new(); card.size.x=456; card.position=Vector2(40,210)
	panel().add_child(card)
	card.theme=phone.apps.Glass.create(game.hud.theme.default_font)
	phone.network.invitation(card)
	await process_frame; await process_frame
	check(not phone.network.manual_row.visible and phone.network.address_choice.text=="edge.example:33301","phone shows public endpoint without manual field")
	card.find_child("NetworkCopyInvite",true,false).pressed.emit()
	check(copied==["edge.example:33301","edge.example:33301"],"phone copies same address")
	await shot("phone")
	card.queue_free()
	phone.apps.phone=null; phone.network.phone=null
	if not await click_key("NetworkCycle"): return
	check(panel().endpoint.text=="127.0.0.1:"+str(port),"LAN invitation remains available")
	if not await click_key("NetworkMap"): return
	if not await wait_for(func():return not tunnel.running() and not panel().get_node("NetworkCycle").visible,"helper stopped",8.): return
	check(not tunnel.running() and not panel().get_node("NetworkCycle").visible and not session.invite_addresses().has("edge.example:33301"),"stopping removes stale public invitation")
	if not await click_key("NetworkMap"): return
	if not await wait_for(func():return panel().endpoint.text=="edge.example:33301","one click restarts the mapping",10.): return
	var pid=int(tunnel._child.pid)
	if not await click_key("NetworkBack"): return
	if not await wait_for(func():return not tunnel.running(),"release on room exit",8.): return
	check(game.phase=="menu" and not tunnel.running() and not OS.is_process_running(pid),"return to menu closes the owned tunnel")

extends "res://dev/qa_switchboard_relay.gd"
## Only a loopback ENet room and the offline console fixture. No clipboard
## writes, launcher automation or network account is required.
const Sample=preload("res://dev/qa_sakura_tunnel.gd")

func owner_route():
	var session=game.network_session
	var tunnel=session.tunnel
	dir=dir.replace("\\","/")
	var client=dir.path_join("frpc.exe")
	if not check(OS.get_environment("FLOOR_PROTOCOL_TEST_LOCAL_ONLY")=="1" and FileAccess.file_exists(client) and not tunnel.configured(),"fresh test profile with offline fixture"): return
	session.toggle_mapping()
	if not check(not tunnel.running() and not session.has_node("SakuraSetup"),"no mapping from the title screen"): return
	game.listen_port=port
	game.boot_args.append("--host-test")
	game.menu_stage.present_network(game.hud,"host")
	await process_frame; await process_frame
	if not await click_key("NetworkHost"): return
	if not check(game.phase=="lobby" and session.can_map(),"only host in an ENet room"): return
	if not await click_key("NetworkMap"): return
	var dialog=session.get_node_or_null("SakuraSetup")
	if not check(is_instance_valid(dialog) and dialog.visible and dialog.get_ok_button().disabled,"first run asks for the two local files"): return
	await shot("setup")
	var ini=dir.path_join("联机 UDP.ini")
	var file=FileAccess.open(ini,FileAccess.WRITE)
	file.store_string(Sample.PROFILE.replace("24572",str(port))); file.close()
	dialog.client=client; dialog.config=ini; dialog.refresh()
	if not check(not dialog.get_ok_button().disabled and dialog.status.text.contains(str(port)),"correct UDP port before confirmation"): return
	dialog.get_ok_button().pressed.emit()
	if not await wait_for(func():return tunnel.running() and not session.has_node("SakuraSetup"),"confirm starts one client",5.): return
	if not await wait_for(func():return panel().endpoint.text=="edge.example:33301","address displayed only after the frpc notice",10.): return
	check(session.invite_addresses()[0]==panel().endpoint.text,"phone and lobby share the same public address")
	check(panel().map_key.text.contains("停止") and panel().get_node("NetworkMapSetup").disabled,"active mapping controls")
	await shot("online")
	if not await click_key("NetworkCycle"): return
	check(panel().endpoint.text=="127.0.0.1:"+str(port),"LAN invitation remains available")
	if not await click_key("NetworkMap"): return
	check(not tunnel.running() and not panel().get_node("NetworkCycle").visible and not session.invite_addresses().has("edge.example:33301"),"stopping removes stale public invitation")
	if not await click_key("NetworkMap"): return
	if not await wait_for(func():return panel().endpoint.text=="edge.example:33301","one click starts the saved mapping",10.): return
	var pid=int(tunnel._child.pid)
	if not await click_key("NetworkBack"): return
	check(game.phase=="menu" and not tunnel.running() and not OS.is_process_running(pid),"return to menu closes the owned tunnel")

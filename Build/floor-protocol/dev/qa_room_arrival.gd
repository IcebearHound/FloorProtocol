extends "res://dev/qa_registry_interface.gd"
## Real title room and controls. Use isolated preferences, a loopback-only
## host, a closed local port, and no access to the system clipboard.
func part(id: String):
	return game.hud.menu_controls.find_child(id,true,false)

func click(control: Control):
	if not is_instance_valid(control):
		check(false,"missing control"); quit(1); return
	var rect=control.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,control.size)
	check(control.is_visible_in_tree() and root.get_visible_rect().encloses(rect),str(control.name)+" reachable")
	var hover=InputEventMouseMotion.new(); hover.position=rect.get_center(); hover.global_position=hover.position
	root.push_input(hover,true); await frames(2)
	for pressed in [true,false]:
		var button=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT; button.pressed=pressed
		button.position=rect.get_center(); button.global_position=button.position
		root.push_input(button,true)
	await frames(3)

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty() or not "--development" in OS.get_cmdline_user_args(): quit(2); return
	root.unfocusable=true
	root.size=Vector2i(1440,900)
	game=Session.new()
	root.add_child(game); await frames(4)
	game.campaign.model.save_path="user://qa-network-desk-%s.json"%Time.get_ticks_usec()
	game.pointer=Pointer.new(); game.pointer.setup(game); game.pointer.focused=true; game.pointer.engaged=true
	game.boot_args.append("--host-test"); game.listen_port=39859
	var desk=game.menu_stage
	await create_timer(.75).timeout
	await click(desk.buttons.network); await create_timer(.5).timeout
	check(desk.page=="network" and game.hud.ip_field==null,"no open form until a line is chosen")
	await shot("dial")
	await click(part("Handset")); await create_timer(1.46).timeout
	var panel=part("NetworkPanel")
	check(panel.beats==3 and panel.echo and panel.ringing>0 and game.roster.is_empty(),"three unanswered strokes, nobody joins")
	await shot("return")
	await click(part("NetworkChooseJoin")); await frames()
	await shot("join")
	var entry=part("NetworkAddress")
	enter(entry,"")
	check(part("NetworkJoin").disabled,"blank cannot dial")
	enter(entry,"http://localhost")
	check(part("NetworkJoin").disabled and "UDP" in part("NetworkStatus").text,"reject web address")
	await shot("invalid")
	enter(entry,"udp://[::1]：39859/")
	check(not part("NetworkJoin").disabled and "[::1]:39859" in part("NetworkStatus").text,"normalized IPv6 endpoint")
	await click(part("Role2"))
	enter(part("NetworkName"),"  范琴  ")
	enter(entry,"127.0.0.1:39859")
	await click(part("NetworkJoin"))
	check(game.phase=="connecting" and part("NetworkPanel").meter.value>0 and game.selected_role==2,"dial and show remaining wait")
	await shot("call")
	await click(part("NetworkBack"))
	check(game.phase=="menu" and desk.page=="network_join" and game.connection_deadline==0 and part("NetworkAddress").text=="127.0.0.1:39859" and part("NetworkName").text=="范琴","cancel back to same endpoint and identity")
	await click(part("NetworkJoin"))
	var esc=InputEventKey.new(); esc.physical_keycode=KEY_ESCAPE; esc.keycode=KEY_ESCAPE; esc.pressed=true
	root.push_input(esc,true); await frames()
	check(game.phase=="menu" and desk.page=="network_join","escape cancels to form")
	await click(part("NetworkJoin"))
	game.connection_deadline=Time.get_ticks_msec()-1
	await frames(6)
	check(game.phase=="menu" and "超时" in part("NetworkStatus").text,"inline timeout")
	await shot("timeout")
	await click(part("NetworkBack")); await frames()
	await click(part("NetworkChooseHost")); await frames()
	await shot("host")
	await click(part("NetworkHost")); await create_timer(.4).timeout
	await shot("lobby")
	check(game.phase=="lobby" and part("NetworkAddresses").text=="127.0.0.1:39859" and part("NetworkResume").disabled,"custom host port; no checkpoint")
	await click(part("NetworkReady")); await frames(6)
	check(game.network_session.has_reported(1) and part("NetworkPanel").total==1 and not part("NetworkPanel").echo,"single lamp")
	await click(part("Handset")); await frames(6)
	check(not game.network_session.has_reported(1) and not part("NetworkStartCampaign").disabled,"undo and voluntary start")
	part("NetworkReady").pressed.emit()
	part("Handset").pressed.emit()
	game.network_session.refresh()
	await frames()
	check(not game.network_session.has_reported(1) and part("NetworkPanel").total==0,"second press cancels before the first status heartbeat")
	var path=game.campaign.model.save_path
	var saved=game.campaign_loading.resume_reader()
	saved.begin_five_day(1947)
	check(saved.save_game(path+".bak"),"isolated backup checkpoint")
	var original=FileAccess.get_file_as_string(path+".bak")
	game.hud.show_menu(); await frames()
	check(not part("NetworkResume").disabled,"lobby can use a valid backup")
	await click(part("NetworkStartCampaign"))
	check(game.hud.modal==game.hud.CAMPAIGN_OVERWRITE,"new game protects existing save")
	var chooser=game.hud.modal_controls
	game.roster[2]={"name":"临时来宾","role":1}
	game._refresh_lobby_seats()
	check(game.hud.modal_controls==chooser and game.ui_block and part("NetworkPanel").sockets.size()==2,"new seat does not dismiss the save chooser")
	game._peer_disconnected(2)
	check(game.hud.modal_controls==chooser and game.ui_block and part("NetworkPanel").sockets.size()==1,"departure preserves the same confirmation and updates the count")
	await click(game.hud.modal_controls.find_child("CancelCampaignOverwrite",true,false))
	check(game.phase=="lobby" and game.hud.modal=="" and not FileAccess.file_exists(path) and FileAccess.get_file_as_string(path+".bak")==original,"keep existing save and lobby")
	for i in range(2,9): game.roster[i]={"name":"这是第%s位测试队员的十六字姓名"%i,"role":i%4}
	game.hud.show_menu(); await frames()
	root.size=Vector2i(1152,720); await frames()
	for i in [1,2,6,8]: game.network_session.mark(i,true)
	await frames(10)
	check(part("NetworkPanel").find_children("NetworkMember_*","Label",true,false).size()==8 and part("NetworkPanel").total==4,"eight members, four checked in")
	await shot("full")
	await click(part("NetworkBack"))
	check(game.phase=="menu" and game.network_session.checked.is_empty(),"leave resets check-ins")
	print("SWITCHBOARD checks=",checks.size()," failures=",failures.size())
	game.request_quit()

func enter(f: LineEdit,value: String):
	f.text=value
	f.text_changed.emit(value)

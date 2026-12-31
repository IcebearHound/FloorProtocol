extends "res://scripts/floor_qa.gd"

func _ready():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output_dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await wait(.3)
	var valid=[
		["","127.0.0.1",24572], [" 192.168.1.20 ","192.168.1.20",24572],
		["127.0.0.1:30000","127.0.0.1",30000], ["frp.example.net:45678","frp.example.net",45678],
		["frp.example.net","frp.example.net",24572], ["localhost:31000","localhost",31000],
		["udp://frp.example.net:45678","frp.example.net",45678], ["UDP://frp.example.net:45678/","frp.example.net",45678],
		["frp.example.net：45678","frp.example.net",45678], ["[::1]:30000","::1",30000],
		["[2001:db8::1]","2001:db8::1",24572], ["2001:db8::1","2001:db8::1",24572],
		["example.net:1","example.net",1], ["example.net:65535","example.net",65535]
	]
	for i in range(valid.size()):
		var test=valid[i]; var result=game.JoinEndpoint.parse(test[0])
		check(result.error.is_empty() and result.get("host","")==test[1] and result.get("port",0)==test[2],"parse_supported_endpoint_"+str(i),result)
	var invalid=["example.net:",":30000","example.net:0","example.net:65536","example.net:-1","example.net:+80","example.net:abc","tcp://example.net:30000","https://example.net:30000","example.net/path","bad host:4000","[::1]:","[::1]garbage","[hello]:30000","foo:bar:30000","999.999.1.1","example..net:80","-bad.example:80"]
	for i in range(invalid.size()): check(not game.JoinEndpoint.parse(invalid[i]).error.is_empty(),"reject_invalid_endpoint_"+str(i),invalid[i])
	game.join_address="frp.example.net:45678"; game.hud.show_menu()
	game.menu_stage.present_network(game.hud,"join")
	check(game.hud.ip_field.text==game.join_address,"menu_retains_tunnel_address")
	await shot("00-join-address")
	game.host_game()
	var server=game.multiplayer.multiplayer_peer
	game.join_game("tcp://example.net:4000")
	check(game.phase=="lobby" and game.multiplayer.multiplayer_peer==server,"invalid_endpoint_does_not_destroy_open_room")
	await shot("01-udp-host-lobby")
	game.return_menu()
	game.join_game("127.0.0.1:65123")
	check(game.phase=="connecting" and game.connecting_endpoint=="127.0.0.1:65123","client_uses_custom_target_port")
	game._connection_failed()
	check(game.phase=="menu" and game.multiplayer.multiplayer_peer is OfflineMultiplayerPeer and game.hud.ip_field.text=="127.0.0.1:65123","failed_connection_cleans_up_and_keeps_address")
	var address=game.join_address
	for event in ["registration","removal"]:
		game.join_game(address)
		if event=="registration": game._message("旧房间拒绝登记。",8.)
		else: game.network_session._removed("已离开旧房间。")
		game.return_menu()
		game.join_game(address)
		var retry=game.multiplayer.multiplayer_peer
		await get_tree().process_frame
		await get_tree().process_frame
		check(game.phase=="connecting" and game.multiplayer.multiplayer_peer==retry and game.network_error.is_empty() and game.connection_deadline>0,"redial_survives_deferred_"+event)
		game.return_menu()
	game.join_game(address)
	game.connection_deadline=Time.get_ticks_msec()-1
	game._message("请使用独立客户端身份。",8.)
	game._physics_process(0.)
	check(game.connection_deadline==0 and game.phase=="connecting","registration_answer_stops_expired_dial")
	game._server_disconnected()
	await get_tree().process_frame
	check(game.phase=="menu" and game.network_error=="请使用独立客户端身份。" and game.hud.ip_field.text==address and not game.world.visible,"server_close_does_not_replace_denial_or_reveal_floor")
	game.join_game(address)
	game.wait_for_join(game.JoinStep.REGISTER)
	game.connection_deadline=Time.get_ticks_msec()-1
	game._physics_process(0.)
	check(game.phase=="menu" and "确认加入超时" in game.network_error and game.hud.ip_field.text==address,"registration_timeout_is_not_a_bad_endpoint")
	game.join_game(address)
	game.wait_for_join(game.JoinStep.REGISTER)
	var employee=game.multiplayer.get_unique_id()
	var admitted={employee:{"name":game.display_name,"role":game.selected_role}}
	game.connection_deadline=Time.get_ticks_msec()+1
	game._lobby_update(admitted,"playing")
	check(game.join_step==game.JoinStep.ROUND and game.connection_deadline-Time.get_ticks_msec()>game.DIAL_MS,"accepted_guest_waits_for_round_not_dial")
	game.connection_deadline=Time.get_ticks_msec()+game.DIAL_MS
	var deadline=game.connection_deadline
	game._lobby_update(admitted,"playing")
	game._message("应急供电。",2.)
	await get_tree().process_frame
	check(game.phase=="connecting" and game.connection_deadline==deadline and game.network_session.pending_reason.is_empty(),"live_notices_do_not_reject_and_roster_refresh_does_not_extend_round_wait")
	game.connection_deadline=Time.get_ticks_msec()-1
	game._physics_process(0.)
	check(game.phase=="menu" and "同步进度超时" in game.network_error and game.roster.is_empty() and game.connection_deadline==0,"round_timeout_is_retryable")
	finish("endpoint-report")

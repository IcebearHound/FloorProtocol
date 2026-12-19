extends "res://dev/qa_registry_interface.gd"
## Eight separate profiles, one real loopback server. A file barrier only
## schedules departure; membership and lamps are received over ENet.
var seat=-1
var port=0

func mark(id: String):
	var f=FileAccess.open(output.path_join(id),FileAccess.WRITE)
	f.store_line("ready")

func seen(id: String) -> bool:
	return FileAccess.file_exists(output.path_join(id))

func wait_for(test: Callable,id: String) -> bool:
	var deadline=Time.get_ticks_msec()+120000
	while not test.call():
		if Time.get_ticks_msec()>deadline or seen("abort"):
			check(false,"seat %d waiting for %s, roster %d, phase %s"%[seat,id,game.roster.size(),game.phase])
			return false
		await process_frame
	check(true,id)
	return true

func accounted(label: String,count: int) -> bool:
	for i in count:
		if not seen(label+str(i)): return false
	return true

func agree(label: String,count: int) -> bool:
	mark(label+str(seat))
	return await wait_for(func():return accounted(label,count),label)

func lit(total: int,reported: int) -> bool:
	if game.phase!="lobby" or game.roster.size()!=total: return false
	var net=game.network_session
	if net.statuses.size()!=total: return false
	var ready=0
	var names={}
	for id in game.roster:
		if not net.statuses.has(id): return false
		names[game.roster[id].name]=true
		if net.has_reported(id): ready+=1
	return names.size()==total and ready==reported

func test_room():
	var address="127.0.0.1:"+str(port)
	if seat==0:
		game.listen_port=port
		# Bind only to loopback. Remove the legacy eight-seat practice
		# switch before the first connection, as this is a campaign lobby.
		game.boot_args.append("--host-test")
		game.host_game()
		game.boot_args.remove_at(game.boot_args.size()-1)
		if not await wait_for(func():return game.phase=="lobby","private server"): return
		mark("dial")
	else:
		if not await wait_for(func():return seen("dial"),"dial"): return
		game.join_game(address)
	if not await wait_for(func():return game.phase=="lobby" and game.roster.size()==8,"eight distinct sockets"): return
	game.network_session.report(true)
	if not await wait_for(func():return lit(8,8),"all lamps on"): return
	if seat==0:
		var table=game.hud.menu_controls.get_node_or_null("NetworkPanel")
		if not await wait_for(func():return is_instance_valid(table) and table.total==8 and table.sockets.size()==8,"all seats on the same board"): return
		for id in game.roster:
			var label=table.find_child("NetworkMember_"+str(id),true,false)
			var full=game.roster[id].name
			check(is_instance_valid(label) and label.text.ends_with(full.right(2)) and label.accessibility_name==full,"distinct names and complete accessible name: "+full)
		await shot("eight")
	if not await agree("counted",8): return
	if seat==7:
		game.return_menu()
		if not await wait_for(func():return seen("open"),"one seat free"): return
		game.join_game(address)
	else:
		if not await wait_for(func():return lit(7,7),"one departed and seven remain"): return
		if not await agree("seven",7): return
		if seat==0: mark("open")
	if not await wait_for(func():return lit(8,7),"the returning resident has not reported"): return
	if seat==7: check(not game.network_session.has_reported(game.multiplayer.get_unique_id()),"old lamp not inherited")
	if not await agree("returned",8): return
	if seat==7: game.network_session.report(true)
	if not await wait_for(func():return lit(8,8),"same eight after another call"): return
	if not await agree("complete",8): return
	if seat==0:
		await wait_for(func():return lit(1,1),"host remains alone")

func run():
	var raw=OS.get_environment("FLOOR_RELAY_SEAT")
	seat=int(raw)
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	port=int(OS.get_environment("FLOOR_RELAY_PORT"))
	if "--host-test" in OS.get_cmdline_user_args() or not raw.is_valid_int() or seat<0 or seat>7 or port<1024 or port>65535 or OS.get_environment("FLOOR_PROTOCOL_TEST_LOCAL_ONLY")!="1" or output.is_empty() or not DirAccess.dir_exists_absolute(output) or FileAccess.file_exists("user://qa-registry-prefs.cfg") or not "--development" in OS.get_cmdline_user_args():
		quit(2); return
	root.unfocusable=true
	game=Session.new()
	game.name="FloorProtocol"
	root.add_child(game)
	await frames()
	game.reconnect_token="%064x"%(200+seat)
	game.display_name="槐荫巷的夜班住户%02d"%(seat+1)
	game.selected_role=seat%4
	await test_room()
	if not failures.is_empty(): mark("abort")
	if game.phase!="menu": game.return_menu()
	await frames()
	print("FULL_TABLE seat=",seat," checks=",checks.size()," failures=",failures.size())
	game.request_quit()

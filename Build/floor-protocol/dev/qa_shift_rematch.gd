extends "res://dev/qa_admission_relay.gd"
## Same isolated loopback setup as qa_admission_relay. Exercise two rematches
## on one transport, then a new socket on the running shift.
const SHIFT_SEED=7707
const AGAIN="重新交接 · 再值一班"
const LEAVE="返回主菜单"

func shift_button(caption: String):
	for child in game.hud.menu_controls.get_children():
		if child is Button and child.text==caption: return child
	return null

func receipt(won: bool) -> bool:
	if not await wait_for(func():return game.phase=="result","result on "+side,10.): return false
	check(game.state.result==("success" if won else "failed") and (game.state.shift_grade=="未完成")==(not won),"settlement and grade agree")
	check(not game.spectator.active and not game.hud.monitor_panel.visible and not game.local_player.monitor,"no spectator or terminal over receipt")
	return check(is_instance_valid(shift_button(AGAIN))==host and is_instance_valid(shift_button(LEAVE)),"only the owner can restart")

func replay_snapshot() -> PackedByteArray:
	var fields=game.state.duplicate()
	fields.doors=game.Sliding.pack(game.world,fields.doors)
	if fields.has("door_reverse"): fields.door_reverse=game.Sliding.pack(game.world,fields.door_reverse)
	var raw=var_to_bytes([fields,game._player_snapshots()])
	var payload=PackedByteArray()
	payload.resize(8); payload.encode_u32(0,raw.size()); payload.encode_u32(4,65535)
	payload.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return payload

# Deliver both streams in a chosen order before polling the next real RPC.
func crossed_actions(id: int):
	var other=game.players[id]
	check(game.shift_action_peers.has(id),"first shift advertised the reliable stream")
	game._accept_input(id,{"revision":other.position_revision,"pos":other.last_safe})
	game._action(id,"inventory_bag","open")
	check(other.last_packet>0. and not other.inventory.bag_open,"new pose cannot admit an old reliable action")

	# Emulate a peer which never marked its stream. Restore support with a
	# delayed first-shift marker, not with the real restart marker still en route.
	game.shift_action_peers.erase(id)
	var stamp=other.last_packet
	other.last_packet=0.
	game._action(id,"inventory_bag","open")
	check(not other.inventory.bag_open,"unmarked peer still needs its first pose")
	other.last_packet=stamp
	game._action(id,"inventory_bag","open")
	check(other.inventory.bag_open,"unmarked peer can act after a valid pose")
	game._action(id,"inventory_bag","close")
	game._action(id,game.SHIFT_ACTION_BOOT,"0")
	game._action(id,"inventory_bag","open")
	check(not other.inventory.bag_open,"late old boot cannot acknowledge the next shift")

func owner_route():
	if not open_room(): return
	write("open")
	if not await wait_for(func():return game.roster.size()==2,"guest admitted"): return
	game.start_round(SHIFT_SEED)
	var id=game.room_peers()[0]
	var other=game.players[id]
	game.capture_player(game.local_player)
	if not await wait_for(func():return game.spectator.target_id==id and other.monitor,"host spectates terminal operator",45.): return
	if not await join_at("views"): return
	# A correction the guest cannot have seen: no snapshot between it and finish.
	other.position_revision+=7
	var final_revision=other.position_revision
	var stamp=other.last_packet
	var guide=game.guidance
	guide.manual_target="power"; guide.medical_detour=true; guide.prefer_maintenance=true
	game.finish(false,"本班结束")
	check(guide.entries.is_empty() and guide.manual_target.is_empty() and not guide.medical_detour and not guide.prefer_maintenance,"receipt releases every route preference without waiting for a frame")
	game._accept_input(id,{"revision":final_revision,"pos":other.last_safe,"monitor":true,"hold":true})
	game._action(id,"inventory_bag","open")
	check(other.last_packet==stamp and not other.task_hold and not other.monitor and not other.inventory.bag_open,"settled employee ignores input")
	if not await receipt(false) or not await join_at("failed"): return

	# No snapshots yet. The reliable boot must suffice even with the same seed.
	game.set_physics_process(false)
	guide.medical_detour=true
	game.start_round(SHIFT_SEED)
	check(not guide.medical_detour and guide.route_points.is_empty() and guide.waypoint==Vector3.ZERO,"boot independently clears a previous medical route")
	other=game.players[id]
	check(other.position_revision>final_revision and not game.state.has("position_revision"),"host-only correction included in boot, not live state")
	for rev in [0,final_revision]:
		game._accept_input(id,{"revision":rev,"pos":other.last_safe,"hold":true,"monitor":true})
	game._accept_input(id,{"pos":other.last_safe,"hold":true})
	game._accept_input(id,{"pos":other.last_safe+Vector3.RIGHT*8.,"revision":other.position_revision})
	game._action(id,"inventory_bag","open")
	check(game.network_session.waiting_for_play(id) and not other.monitor and not other.task_hold and not other.inventory.bag_open,"invalid first samples cannot unlock actions")
	crossed_actions(id)
	if not await join_at("legacy"): return
	game.set_physics_process(true)
	if not await wait_for(func():return other.last_packet>0. and other.monitor,"snapshot releases a revision-zero guest",10.): return
	write("linked")
	if not await wait_for(func():return game.state.monitor_probes.has(0),"operator can verify after the first valid sample",10.): return
	if not await join_at("verified"): return
	game.finish(true,"交接完成")
	if not await receipt(true) or not await join_at("won"): return
	shift_button(AGAIN).pressed.emit()
	if not await wait_for(func():return game.state.speech.has("p"+str(id)),"reliable marker and key arrive before motion",10.): return
	check(game.players[id].last_packet<=0. and game.network_session.waiting_for_play(id),"fresh key is not a fabricated motion sample")
	write("first-key")
	if not await wait_for(func():return game.players[id].last_packet>0.,"normal restart accepts returning operator",10.): return
	if not await join_at("replayed"): return
	if not await wait_for(func():return game.players.size()==1,"guest released",10.): return
	check(not game.shift_action_peers.has(id) and not game.shift_action_pending.has(id),"departed socket leaves no marker")
	game.set_physics_process(false)
	game.speech.emit_line("p1","房主","这次留在这一班")
	game.toggle_monitor(); game.request_action("verify","1")
	write("vacant")
	if not await wait_for(func():return game.players.size()==2,"new socket admitted",15.): return
	var visitor=game.players[game.room_peers()[0]]
	if not await wait_for(func():return visitor.last_packet>0.,"new socket starts moving",10.): return
	check(visitor.position_revision==0,"late arrival independent of earlier sockets")
	if not await wait_for(func():return game.state.speech.has("p"+str(visitor.peer_id)),"late arrival can act without a rematch marker",10.): return
	if not await join_at("late"): return
	game.state.case_carrier=visitor.peer_id
	game.finish(false,"封楼")
	if not await wait_for(func():return game.players.size()==1,"guest leaves receipt",10.): return
	check(not game.state.case_ground and game.hud.notice_until==0.,"no new lost-case announcement over receipt")
	shift_button(LEAVE).pressed.emit()
	check(game.phase=="menu" and game.players.is_empty() and game.shift_restart_revision==0,"room teardown clears the restart barrier")
	game.set_physics_process(true)
	if not open_room(): return
	write("reopened")
	if not await wait_for(func():return game.roster.size()==2,"guest returns through the lobby",15.): return
	game.start_round(SHIFT_SEED)
	var arrival=game.players[game.room_peers()[0]]
	if not await wait_for(func():return arrival.last_packet>0.,"new room accepts a first pose",15.): return
	await join_at("fresh")

func guest_route():
	if not await wait_for(func():return marked("open"),"listening"): return
	var endpoint="127.0.0.1:"+str(port)
	game.join_game(endpoint)
	if not await wait_for(func():return game.phase=="playing" and game.players[1].captured,"first shift"): return
	game.request_action("say","旧班")
	if not await wait_for(func():return game.speech.echo_until>0.,"old echo",10.): return
	game.speech.open(true); game.speech.on_draft("旧草稿"); game.speech.close()
	game.toggle_monitor()
	var panel=game.hud.monitor_panel
	panel.radar_mode=true
	if not await wait_for(func():return panel.radar.is_visible_in_tree(),"old radar open",10.): return
	var stale=replay_snapshot()
	if not await join_at("views") or not await receipt(false): return
	game.start_round(11)
	check(game.phase=="result","guest cannot force a rematch")
	game.set_physics_process(false)
	if not await join_at("failed"): return
	if not await wait_for(func():return game.phase=="playing","same-seed boot",10.): return
	var revision=game.local_player.position_revision
	check(revision>=8 and game.last_snapshot_sequence==0,"reliable boot carries unseen correction before any snapshot")
	check(game.speech.draft.is_empty() and game.speech.echo_until==0. and not panel.radar_mode and game.local_player.camera.current,"clean local views and chat")
	game._apply_snapshot(stale)
	check(game.last_snapshot_sequence==0 and game.local_player.position_revision==revision and not game.players[1].captured,"old snapshot cannot rewind the repeated seed")
	# Missing optional field: a host omitting it still boots us at zero.
	# A guest ignoring the field also starts at zero until a normal snapshot.
	game._round_boot(game.roster,game.state.duplicate(),false)
	check(game.local_player.position_revision==0 and game.shift_restart_revision==0,"boot without optional field")
	game.set_physics_process(true)
	if not await join_at("legacy"): return
	if not await wait_for(func():return game.local_player.position_revision==revision,"standard snapshot repairs position revision",10.): return
	game.toggle_monitor()
	if not await wait_for(func():return marked("linked"),"terminal pose accepted",10.): return
	game.request_action("verify","0")
	if not await wait_for(func():return game.state.verified==1,"fresh operator action replicated",10.): return
	if not await join_at("verified") or not await receipt(true): return
	game.set_physics_process(false)
	if not await join_at("won"): return
	if not await wait_for(func():return game.phase=="playing","host clicked rematch",10.): return
	game.request_action("say","新一班")
	if not await wait_for(func():return marked("first-key"),"early reliable action accepted",10.): return
	game.set_physics_process(true)
	if not await wait_for(func():return game.last_snapshot_sequence>0,"receiving new snapshots",10.): return
	check(game.local_player.position_revision>revision and game.state.verified==0 and game.state.monitor_probes.is_empty(),"second rematch advances and clears probes")
	if not await join_at("replayed"): return
	game.return_menu()
	if not await wait_for(func():return marked("vacant"),"old seat released",10.): return
	game.join_game(endpoint)
	if not await wait_for(func():return game.phase=="playing","reconnected",15.): return
	check(game.local_player.position_revision==0 and game.state.speech.has("p1") and game.state.monitor_probes.has(1),"late join preserves live speech and probes before snapshots")
	game.request_action("say","重新接入")
	if not await join_at("late") or not await receipt(false): return
	shift_button(LEAVE).pressed.emit()
	check(game.phase=="menu" and game.players.is_empty(),"guest can leave completed shift")
	if not await wait_for(func():return marked("reopened"),"new lobby",10.): return
	game.join_game(endpoint)
	if not await wait_for(func():return game.phase=="playing","fresh shift",15.): return
	check(game.local_player.position_revision==0 and game.state.speech.is_empty() and game.state.monitor_probes.is_empty(),"new room starts clean")
	await join_at("fresh")

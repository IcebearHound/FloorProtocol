extends Node
## Host-owned moderation and transport telemetry. No client can change membership.
var game
var statuses={}
var bans={}
var ban_path="user://network-bans.cfg"
var clock=0.0
var generation=0
var pending_reason=""
var removing={}
var registration_deadlines={}
var invitation_address=""
var local_choice=""
var copy_invitation: Callable=DisplayServer.clipboard_set
var tunnel=preload("res://scripts/sakura_tunnel.gd").new()
var revision=0
# A voluntary roll call, scoped to one lobby. Never part of a saved member
# identity or the campaign loading barrier (ready_peers).
var checked={}
var requested_check=false
var changed=false

func setup(owner):
	game=owner; name="NetworkSession"
	tunnel.load_settings()
	var config=ConfigFile.new()
	if config.load(ban_path)==OK:
		var saved=config.get_value("moderation","bans",{})
		if saved is Dictionary: bans=saved

func can_map() -> bool:
	return is_instance_valid(game) and game.authority and not game.practice and game.phase in ["lobby","playing"] and multiplayer.get_remote_sender_id()==0 and multiplayer.multiplayer_peer is ENetMultiplayerPeer

func toggle_mapping():
	if not can_map(): return
	if tunnel.running(): tunnel.stop()
	else: tunnel.one_click(game.listen_port)

func _exit_tree():
	tunnel.stop()

func reset():
	tunnel.stop()
	pending_reason=""
	generation+=1; statuses.clear(); removing.clear(); invitation_address=""; local_choice=""; clock=0; revision+=1
	checked.clear(); requested_check=false; changed=false
	registration_deadlines.clear()

func blocked(token: String) -> bool:
	return bans.has(token.sha256_text())

func save_bans() -> bool:
	var config=ConfigFile.new(); config.set_value("moderation","bans",bans)
	return config.save(ban_path)==OK

func open_session() -> bool:
	if not game.authority or game.phase!="playing": return false
	if not game.practice: return true
	var peer=ENetMultiplayerPeer.new()
	var result=peer.create_server(game.listen_port,7)
	if result!=OK:
		game.hud.notify("开启联机失败：UDP %s 端口被占用。"%game.listen_port,7); return false
	game.multiplayer.multiplayer_peer=peer; game.multiplayer.server_relay=false
	game.practice=false; refresh()
	game.hud.notify("已开启联机，当前进度保留。可以复制地址邀请队友。",6)
	return true

func invite_addresses() -> Array[String]:
	var result: Array[String]=[]
	if game.authority and not tunnel.address.is_empty(): result.append(tunnel.address)
	if not invitation_address.is_empty() and invitation_address not in result: result.append(invitation_address)
	if game.authority:
		if not local_choice.is_empty() and local_choice not in result: result.append(local_choice)
		if not game.boot_args.has("--host-test"):
			for address in preload("res://scripts/network_panel.gd").local_endpoints(game.listen_port):
				if address not in result: result.append(address)
		var loopback="127.0.0.1:"+str(game.listen_port)
		if loopback not in result: result.append(loopback)
	elif not game.connecting_endpoint.is_empty(): result.append(game.connecting_endpoint)
	return result

func moderate(id: int,ban: bool=false) -> bool:
	if not game.authority or game.multiplayer.get_remote_sender_id()!=0 or id<=1 or not game.roster.has(id) or removing.has(id): return false
	if not game.multiplayer.multiplayer_peer is ENetMultiplayerPeer: return false
	var member_name=str(game.roster[id].name)
	if ban:
		var token=str(game.connection_tokens.get(id,""))
		if token.is_empty(): return false
		var key=token.sha256_text(); var old=bans.get(key)
		bans[key]={"name":member_name,"at":int(Time.get_unix_time_from_system())}
		if not save_bans():
			if old==null: bans.erase(key)
			else: bans[key]=old
			game.hud.notify("无法保存封禁名单，请检查本地存储。",6); return false
	var reason="你已被房主封禁。需要房主解除封禁后才能再次加入。" if ban else "你已被房主剔出游戏，可再次申请加入。"
	_removed.rpc_id(id,reason)
	disconnect_later(id,generation)
	game._peer_disconnected(id)
	game.hud.notify(("已封禁 " if ban else "已剔出 ")+member_name,5)
	refresh()
	return true

# Transport keepalives are not registration. An unregistered guest still
# consumes one of the server's seven physical ENet connections.
func begin_registration(id: int):
	removing.erase(id)
	registration_deadlines[id]=Time.get_ticks_msec()+game.ADMISSION_MS

func registration_expired(id: int) -> bool:
	if not registration_deadlines.has(id) or Time.get_ticks_msec()<registration_deadlines[id]: return false
	refuse_registration(id,"等待登记超时，请重新加入房间。",8.)
	return true

func refuse_registration(id: int,reason: String,duration: float):
	registration_deadlines.erase(id)
	if not game.authority or game.roster.has(id) or removing.has(id) or id not in game.multiplayer.get_peers(): return
	game._message.rpc_id(id,reason,duration)
	disconnect_later(id,generation)

func disconnect_later(id: int,epoch: int):
	# A redial can reuse the same peer number before the old grace period ends.
	var grace=get_tree().create_timer(.35)
	removing[id]=grace
	await grace.timeout
	if epoch!=generation or removing.get(id)!=grace: return
	if game.multiplayer.multiplayer_peer is ENetMultiplayerPeer and id in game.multiplayer.get_peers():
		game.multiplayer.multiplayer_peer.disconnect_peer(id)
	removing.erase(id)

func unban(key: String) -> bool:
	if not game.authority or game.multiplayer.get_remote_sender_id()!=0 or not bans.has(key): return false
	var previous=bans[key]; bans.erase(key)
	if not save_bans(): bans[key]=previous; return false
	revision+=1; return true

@rpc("authority","call_remote","reliable")
func _removed(reason: String):
	refused(reason)

# Never replace ENet inside the RPC. Record the host's reason immediately:
# a timeout or disconnect can arrive before deferred callbacks are drained.
func refused(reason: String):
	if game.authority or game.phase in ["menu","closing"] or not pending_reason.is_empty(): return
	pending_reason=reason
	game.connection_deadline=0
	finish_removal.call_deferred(generation)

func finish_removal(epoch: int):
	if epoch!=generation or game.authority or game.phase in ["menu","closing"]: return
	leave_with_reason(pending_reason)

func leave_with_reason(reason: String):
	# Follow the ordinary cancel path, including a graceful departure. The
	# host can release the old connection before a same-room redial.
	game.return_menu(); game.network_entry_mode="join"; game.network_error=reason
	game.menu_stage.present_network(game.hud,"join")

func forget(id: int):
	checked.erase(id)
	statuses.erase(id)
	revision+=1

func report(value: bool):
	if game.phase!="lobby": return
	# Two taps can precede the same host heartbeat. Toggle the last intent,
	# while the visible lamps and counts still come from the host.
	requested_check=value
	if game.authority: mark(1,value)
	else: _report.rpc_id(1,value)

@rpc("any_peer","call_remote","reliable")
func _report(value: bool):
	# No peer id on the wire: a caller can operate only their own lamp.
	mark(game.multiplayer.get_remote_sender_id(),value)

func mark(id: int,value: bool):
	if not game.authority or game.phase!="lobby" or not game.roster.has(id): return
	if checked.get(id,false)==value: return
	checked[id]=value
	changed=true

func has_reported(id: int) -> bool:
	return game.phase=="lobby" and game.roster.has(id) and statuses.get(id,{}).get("checked",false)

static func quality(rtt: int,loss: float) -> String:
	if rtt>250 or loss>5: return "不稳定"
	if rtt>120 or loss>2: return "延迟较高"
	return "良好"

# Residential arrivals have a reliable ready barrier. On the floor, the
# first accepted pose is the acknowledgement of this particular spawn.
# An idle guest stays admitted; the packet's age is not a second timeout.
func waiting_for_play(id: int) -> bool:
	if id==1 or game.phase!="playing": return false
	if not game.authority: return statuses.get(id,{}).get("state")=="加载中"
	if game.campaign.active: return not game.campaign.ready_peers.has(id)
	return game.connection_tokens.has(id) and (not game.players.has(id) or game.players[id].last_packet<=0.)

func refresh():
	if not game.authority: return
	var next={}
	var peers=game.multiplayer.get_peers()
	for id in game.roster:
		var rtt=0; var loss=0.0; var state="本地单人" if game.practice else "本地主机" if id==1 else "在线"
		if id in peers and game.multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			var peer=game.multiplayer.multiplayer_peer.get_peer(id)
			if peer:
				rtt=maxi(0,int(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)))
				loss=clampf(float(peer.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS))*100.0/65536.0,0,100)
				state=quality(rtt,loss)
				if waiting_for_play(id): state="加载中"
			next[id]={"rtt":rtt,"loss":snappedf(loss,.1),"state":state}
		else: next[id]={"rtt":rtt,"loss":loss,"state":state}
		if game.phase=="lobby": next[id].checked=checked.get(id,false)
	statuses=next; changed=false; revision+=1
	for peer in game.room_peers(): _status.rpc_id(peer,statuses)

@rpc("authority","call_remote","unreliable_ordered")
func _status(data: Dictionary):
	if game.authority: return
	statuses=data; revision+=1

func _process(delta: float):
	if tunnel.running(): tunnel.poll()
	if not is_instance_valid(game) or game.phase not in ["playing","lobby","result"]: return
	clock+=delta
	# Coalesce a burst of button presses, then repeat on the normal status
	# heartbeat so a missed packet cannot leave a stale lamp.
	if clock>=1.0 or (changed and clock>=.10):
		clock=0
		for id in registration_deadlines.keys(): registration_expired(id)
		refresh()

extends Node
const Accounts=preload("res://scripts/campaign/phone_accounts.gd")
const QR=preload("res://scripts/campaign/phone_qr.gd")
const PACKS={"2":{"seconds":120.0,"price":100},"3":{"seconds":180.0,"price":150},"5":{"seconds":300.0,"price":200}}
var c
const Bank=preload("res://scripts/campaign/neighborhood_bank.gd")
var bank=Bank.new()
var own={"cents":Accounts.INITIAL_CENTS,"ledger":[],"friends":[]}
var views={}
var requests={}
var pending=[]
var handsets={}
var stamps={}
var clock=0.0
var revision=0
var serial=0
var seen={}
var session=-1
var local_pose=""
var error=""
var stowed_items={}
var payment_bindings={}
var payment_seats={}
var wallet_generation=-1
var wallet_identity=""
var wallet_baseline_id=0
var wallet_latest_id=0

func wallet_receipt_context() -> Dictionary:
	if wallet_generation!=c.boot_generation: return {}
	return {"generation":wallet_generation,"identity":wallet_identity,"baseline_id":wallet_baseline_id,"latest_id":wallet_latest_id,"wallet":own}

static func wallet_marker(wallet: Dictionary) -> int:
	var marker=0
	var serial_value=wallet.get("serial",0)
	if Accounts.integer(serial_value) and serial_value>0: marker=int(serial_value)
	for row in wallet.get("ledger",[]):
		if not row is Dictionary: continue
		var entry_id=row.get("id",0)
		if Accounts.integer(entry_id) and entry_id>0: marker=maxi(marker,int(entry_id))
	return marker

func token(id: int) -> String: return str(c.member_tokens.get(id,""))
func account(id: int) -> Dictionary:
	return Accounts.ensure(c.model.data,token(id)) if not token(id).is_empty() else {}
func cents() -> int:
	if c.game.authority:
		var a=account(c.game.multiplayer.get_unique_id())
		if not a.is_empty(): return int(a.cents)
	return int(own.get("cents",Accounts.INITIAL_CENTS))
func money() -> float: return cents()/100.0
func formatted() -> String: return Accounts.money(cents())

# Peer numbers can be reused. Bind both ends of a payment to this seating,
# without sending another resident's reconnect identity to the client.
func sync_payment_seats():
	var changed=false
	var current={}
	for id in c.game.players:
		var owner=token(id)
		if owner.is_empty(): continue
		var player=c.game.players[id]
		current[id]=[owner,c.boot_generation,player.get_instance_id() if player is Object else 0]
	for id in payment_bindings:
		if current.has(id) and payment_bindings[id]==current[id]: continue
		payment_seats.erase(id); stamps.erase(id)
		views.erase(id); stowed_items.erase(id); seen.erase(id)
		for key in requests.keys():
			if id in [requests[key].from,requests[key].payer]: requests.erase(key)
		changed=true
	for id in current:
		if payment_seats.has(id): continue
		payment_seats[id]=Crypto.new().generate_random_bytes(12).hex_encode()
		changed=true
	# The team gift is split among the people shown when composing it.
	if changed: payment_seats[0]=Crypto.new().generate_random_bytes(12).hex_encode()
	payment_bindings=current

func payment_pair(sender: int,target: int) -> String:
	var seats=payment_seats if c.game.authority else own.get("payment_seats",{})
	if not seats.has(sender) or not seats.has(target): return ""
	return seats[sender]+":"+seats[target]

func local_pair(target: int) -> String:
	return payment_pair(c.game.multiplayer.get_unique_id(),target)

static func payment_target(action: String,value: String) -> int:
	var first=value.get_slice("|",0)
	if action=="collect": first=first.get_slice(",",2)
	return int(first) if first.is_valid_int() else -1

func request(action: String,value: String=""):
	if action in ["packet","transfer","collect"]:
		value+="|"+local_pair(payment_target(action,value))
	if c.game.authority: perform(c.game.multiplayer.get_unique_id(),action,value)
	else: _request.rpc_id(1,action,value)
@rpc("any_peer","call_remote","reliable")
func _request(action: String,value: String):
	if c.game.authority: perform(multiplayer.get_remote_sender_id(),action,value,true)
func fail(id: int,message: String):
	c.send_message(id,message)
	if id==c.game.multiplayer.get_unique_id(): error=message; revision+=1
func perform(id: int,action: String,value: String,from_owner: bool=false):
	if not c.enabled or not c.game.authority or c.game.phase!="playing" or not c.game.players.has(id) or token(id).is_empty() or value.length()>256: return
	sync_payment_seats()
	var a=account(id)
	if action=="pose":
		if value not in ["","reading","camera","friend","receive","pay"]: return
		var player=c.game.players[id]
		if not value.is_empty():
			if not c.phone_power.carried(id): return
			if player.downed or player.hidden or player.captured or player.carrying_cargo(): return
			# The rider's hands remain attached to the vehicle. Publish the
			# screen state, but do not replace their walking equipment.
			if not c.rides.riders.has(id):
				if not stowed_items.has(id): stowed_items[id]=player.inventory.equipped
				if player.inventory.equipped!="phone":
					player.inventory.equipped="phone"; player.inventory.begin(player,"equip")
		elif player.inventory.equipped=="phone" and stowed_items.has(id):
			var previous=str(stowed_items.get(id,"none"))
			player.inventory.equipped=previous if player.inventory.available(previous,player) else "none"; player.inventory.begin(player,"equip")
		if value.is_empty(): stowed_items.erase(id)
		var old=views.get(id,{})
		views[id]={"pose":value,"kind":value if value in ["friend","receive","pay"] else "","nonce":str(old.get("nonce","")) if old.get("pose")==value else Crypto.new().generate_random_bytes(6).hex_encode()}
		# A player can close another app and lift the monitor before the
		# reliable echo arrives. Only an independent stow (dock, gear, etc.)
		# should take the new screen away from that player.
		if value.is_empty() and from_owner: views[id].owner_stowed=true
		publish(); return
	if c.paused or c.failure or c.game.players[id].downed: return
	var custody=c.phone_power.custody_hint(id)
	if not custody.is_empty(): fail(id,custody); return
	if action=="pack":
		if not PACKS.has(value): return
		if not c.phone_power.voice_online(id): fail(id,"运营商服务不可用。请关闭飞行模式并保持手机有电。"); return
		var pack=PACKS[value]
		if not Accounts.credit(c.model.data,token(id),-int(pack.price),"蜂窝时长包 · "+value+" 分钟",true): fail(id,"个人钱包余额不足。"); return
		var profile=c.phone_power.ensure(id); profile.cellular_seconds=float(profile.get("cellular_seconds",0))+float(pack.seconds)
		# A paid plan includes one booking text, even if the buyer spends
		# its last seconds reading. This confers no data on other services.
		if c.five_day.enabled() and not c.five_day.phone_intro.current(c.model.data).is_empty():
			profile["repair_text"]=true
		commit(); c.phone_power.publish()
		if c.five_day.enabled(): c.five_day.phone_intro.complete(id,"data_pack")
		return
	if not c.phone_power.online(id): fail(id,"巨信需要联网，请连接 Wi-Fi 或购买蜂窝时长包。"); return
	var parts=value.split("|")
	if action in ["packet","transfer","collect"]:
		if parts[-1].is_empty() or parts[-1]!=payment_pair(id,payment_target(action,value)):
			fail(id,"队友已变更，请重新核对收付款人。"); return
		parts.remove_at(parts.size()-1)
	if action in ["trade","borrow","repay","packet","unpack"]:
		if not c.active or c.game.players[id].captured: return
		var d=c.model.data
		var result=""
		if action=="trade":
			result=Bank.Market.trade(d,token(id),parts)
		elif action=="packet":
			if parts.size()!=3 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or parts[1].length()>9: return
			if parts[2].length()!=24 or parts[2] in seen.get(id,[]): return
			if not seen.has(id): seen[id]=[]
			seen[id].append(parts[2])
			if seen[id].size()>100: seen[id].pop_front()
			result=Bank.send(self,id,int(parts[0]),int(parts[1]))
		elif action=="unpack":
			result=Bank.unpack(d,token(id),value)
		else:
			result=Bank.loan(d,token(id),action,value)
		if not result.is_empty():
			c.send_message(id,result)
			commit()
		return
	if action=="friend":
		var target=verify_code(value,"friend")
		if target==0 or target==id or not c.phone_power.online(target): fail(id,"好友二维码已失效或对方手机离线。"); return
		var other_token=token(target)
		if not a.friends.any(func(friend): return friend.token==other_token): a.friends.append({"token":other_token,"name":player_name(target)})
		commit(); return
	if action=="transfer":
		if parts.size()!=3 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): return
		var target=int(parts[0]); var amount=int(parts[1]); var nonce=str(parts[2])
		if nonce.length()<8 or nonce.length()>64 or seen.get(id,[]).has(nonce): return
		if not send_money(id,target,amount): return
		if not seen.has(id): seen[id]=[]
		seen[id].append(nonce)
		if seen[id].size()>100: seen[id].pop_front()
		commit(); return
	if action=="collect":
		if parts.size()!=2 or not parts[1].is_valid_int(): return
		var payer=verify_code(parts[0],"pay"); var amount=int(parts[1])
		if payer==0 or payer==id or not c.phone_power.online(payer) or amount<=0 or amount>100000000: return
		if requests.values().any(func(item): return item.from==id and item.payer==payer): return
		serial+=1; requests[serial]={"id":serial,"from":id,"payer":payer,"cents":amount,"name":player_name(id),"expires":float(c.public.get("total_time",0))+60}
		publish(); c.send_message(payer,player_name(id)+" 请求收款 "+Accounts.money(amount)+"，请在巨信钱包确认。"); return
	if action in ["approve","decline"]:
		if not value.is_valid_int() or not requests.has(int(value)): return
		var item=requests[int(value)]
		if int(item.payer)!=id: return
		requests.erase(int(value))
		if action=="approve" and float(item.expires)>float(c.public.get("total_time",0)): send_money(id,int(item.from),int(item.cents))
		commit()
func send_money(sender: int,target: int,amount: int) -> bool:
	if sender==target or not c.game.players.has(target) or token(target).is_empty() or token(sender)==token(target) or not c.phone_power.online(target) or amount<=0 or amount>100000000:
		fail(sender,"收款人离线或转账金额无效。"); return false
	# Prepare the receiving entry with the same rules as a real credit. An
	# exhausted legacy journal can reject a deposit even with room for cash.
	var destination=account(target)
	var incoming=destination.duplicate()
	incoming.ledger=destination.ledger.duplicate()
	var book={"day":c.model.data.get("day",1),"personal_wallets":{token(target):incoming}}
	if not Accounts.credit(book,token(target),amount,"收到 "+player_name(sender)+" 的转账"): fail(sender,"对方钱包暂时无法收款。"); return false
	if not Accounts.credit(c.model.data,token(sender),-amount,"转账给 "+player_name(target)): fail(sender,"个人钱包余额不足。"); return false
	destination.merge(incoming,true)
	c.send_message(sender,"已转账 "+Accounts.money(amount)); c.send_message(target,"收到 "+player_name(sender)+" 转账 "+Accounts.money(amount)); return true
func player_name(id: int) -> String: return str(c.game.roster.get(id,{}).get("name","玩家 "+str(id)))
func payload(id: int,kind: String="") -> String:
	var v=views.get(id,{})
	if kind.is_empty(): kind=str(v.get("kind",""))
	return "JX1,%s,%s,%s,%s"%[int(c.public.get("seed",0)),id,v.get("nonce",""),kind]
func verify_code(code: String,kind: String) -> int:
	var p=code.split(",")
	if p.size()!=5 or p[0]!="JX1" or not p[2].is_valid_int() or p[1]!=str(int(c.public.get("seed",0))) or p[4]!=kind: return 0
	var id=int(p[2]); var v=views.get(id,{})
	return id if c.game.players.has(id) and v.get("kind","")==kind and v.get("nonce","")==p[3] and not p[3].is_empty() else 0
func commit():
	c.model.data.revision=int(c.model.data.get("revision",0))+1; c.public=c.model.public_view(); c.model.save_game(); c.sync_state(); publish()
func wallet_view(id: int) -> Dictionary:
	var wallet=account(id).duplicate(true)
	wallet.erase("field_cost"); wallet.erase("field_refund")
	if not wallet.is_empty(): Bank.view(self,id,wallet)
	for friend in wallet.get("friends",[]):
		friend["peer"]=0; friend["online"]=false
		for peer in c.game.players:
			if token(peer)==str(friend.token):
				friend.peer=peer; friend.name=player_name(peer); friend.online=c.phone_power.online(peer); break
	return wallet
func publish():
	if not c.game.authority: return
	sync_payment_seats()
	for id in c.game.players:
		var a=wallet_view(id)
		if a.is_empty(): continue
		a["payment_seats"]=payment_seats
		var inbound=requests.values().filter(func(item): return item.payer==id)
		var signature=hash([a,views,inbound])
		if stamps.get(id)==signature: continue
		stamps[id]=signature
		if id==c.game.multiplayer.get_unique_id(): _view(a.duplicate(true),views.duplicate(true),inbound)
		elif id in c.ready_peers: _view.rpc_id(id,a,views,inbound)
@rpc("authority","call_remote","reliable")
func _view(wallet: Dictionary,presentation: Dictionary,inbound: Array):
	var id=c.game.multiplayer.get_unique_id()
	var next=presentation.get(id,{})
	if not local_pose.is_empty() and not str(views.get(id,{}).get("pose","")).is_empty() and str(next.get("pose","")).is_empty() and not next.get("owner_stowed",false):
		var phone=c.handbook.phone
		phone.juxin.world_show=false; phone.juxin.showing_code=false; phone.juxin.transfer_peer=0
		if c.panel.visible and c.modal_key=="handbook" and phone.needs_phone(c.handbook.page): c.close_panel()
		local_pose=""
	# Capture the first current account on receipt, not on the next render.
	# Several wallet payloads may arrive before the HUD gets its first tick.
	var identity=str(id)+":"+str(c.game.get("reconnect_token")).sha256_text()
	var marker=wallet_marker(wallet)
	var first_view=wallet_generation!=c.boot_generation or wallet_identity!=identity
	if first_view:
		wallet_generation=c.boot_generation; wallet_identity=identity; wallet_baseline_id=marker
	if (first_view or marker!=wallet_latest_id) and wallet.has("auto_orders"):
		c.game.hud.achievements.ledger.motors(wallet,first_view)
	wallet_latest_id=marker
	own=wallet; views=presentation; pending=inbound; revision+=1
func scan(lens: Camera3D,region: Rect2=Rect2()) -> Dictionary:
	return scan_sample(lens,region).get("result",{})

func scan_sample(lens: Camera3D,region: Rect2) -> Dictionary:
	# Only give a bearing for an actual lit code inside this camera. No
	# through-wall marker, even if the host already knows a peer's pose.
	if region.size.x<=0 or region.size.y<=0: return {}
	var extent=Vector2(lens.get_viewport().size)
	var bounds=Rect2(region.position*extent,region.size*extent)
	var best={}
	var closest=INF
	for id in handsets:
		if id==c.game.multiplayer.get_unique_id() or not is_instance_valid(handsets[id]): continue
		var handset=handsets[id]
		var kind=str(views.get(id,{}).get("kind",""))
		if kind.is_empty() or not handset.visible or not handset.screen.is_visible_in_tree(): continue
		var code=payload(int(id))
		if verify_code(code,kind)==0 or handset.screen.get_meta("payload","")!=code: continue
		var at=handset.code_center(); var distance=at.distance_to(lens.global_position)
		if distance>3. or lens.is_position_behind(at) or distance<.15: continue
		if handset.global_basis.z.dot((lens.global_position-at).normalized())<.55: continue
		var center=lens.unproject_position(at)
		if not Rect2(Vector2.ZERO,extent).has_point(center) or obstructed(lens,at): continue
		var corners=handset.code_corners()
		var projected=PackedVector2Array()
		var fits=true
		for corner in corners:
			if lens.is_position_behind(corner) or obstructed(lens,corner): break
			var point=lens.unproject_position(corner)
			projected.append(point)
			if not bounds.has_point(point): fits=false
		if projected.size()!=4: continue
		var size=Rect2(projected[0],Vector2.ZERO)
		var edge=INF
		for i in 4:
			size=size.expand(projected[i])
			edge=minf(edge,projected[i].distance_to(projected[(i+1)%4]))
		var state="read"
		if size.size.x>=bounds.size.x or size.size.y>=bounds.size.y: state="back"
		elif not fits: state="center"
		elif edge<24: state="near"
		var rank=center.distance_squared_to(bounds.get_center())
		if state!="read": rank+=extent.length_squared()
		if rank>=closest: continue
		closest=rank
		best={"state":state,"center":center/extent,"size":size.size/extent}
		if state=="read":
			best.result={"peer":int(id),"kind":kind,"payload":code,"name":player_name(int(id)),"payment_pair":local_pair(int(id))}
	return best

func obstructed(lens: Camera3D,at: Vector3) -> bool:
	var origin=lens.global_position
	var ray=PhysicsRayQueryParameters3D.create(origin,at,9)
	var hit=lens.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and origin.distance_to(hit.position)<origin.distance_to(at)-.025

func attach_handsets():
	for id in handsets.keys():
		if not c.game.players.has(id) or not is_instance_valid(handsets[id]):
			if is_instance_valid(handsets[id]): handsets[id].queue_free()
			handsets.erase(id)
	for id in c.game.players:
		if not handsets.has(id):
			var prop=preload("res://scripts/campaign/world_phone.gd").new(); prop.social=self; prop.player=c.game.players[id]; c.game.players[id].add_child(prop); handsets[id]=prop

func _process(delta: float):
	if not c.enabled or c.game.phase!="playing" or c.game.campaign_loading.busy: return
	if session!=c.boot_generation:
		session=c.boot_generation; views.clear(); stamps.clear(); requests.clear(); seen.clear(); pending.clear(); stowed_items.clear(); local_pose=""; revision+=1
	attach_handsets()
	var phone=c.handbook.phone
	if phone.juxin.world_show and not c.phone_power.online():
		phone.juxin.world_show=false; phone.juxin.showing_code=false
	var next="camera" if phone.camera_app.live else "reading" if c.panel.visible and c.modal_key=="handbook" and phone.needs_phone(c.handbook.page) else ""
	if phone.juxin.showing_code and (c.panel.visible or phone.juxin.world_show): next=phone.juxin.code_kind
	if next!=local_pose: local_pose=next; request("pose",next)
	clock+=delta
	if clock>=1:
		clock=0
		for key in requests.keys():
			if requests[key].expires<float(c.public.get("total_time",0)): requests.erase(key)
		publish()

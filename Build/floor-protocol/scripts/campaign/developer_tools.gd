extends Node
## The room owner grants access for this session. Only the authority changes
## a wallet, a physical bag or the movement rules for the requesting pawn.
const Accounts=preload("res://scripts/campaign/phone_accounts.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Storage=preload("res://scripts/storage.gd")
const CASH=[10,100,1000]
const AMOUNTS=[1,5,10]
var c
var teleport=preload("res://scripts/campaign/developer_teleport.gd").new()
var shared=false
var section="补给"
var item="battery"
var receipt=""

func available() -> bool:
	return c.enabled and is_instance_valid(c.game.local_player) and (c.game.authority or shared)

func open():
	c.handbook.open("debug")

func refresh():
	if c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="debug":
		c.handbook.open("debug",false)

func toggle_share():
	if not c.game.authority or c.game.practice or not available(): return
	shared=not shared
	if not shared:
		for p in c.game.players.values():
			if p.local: continue
			if p.has_meta("debug_return"): p.remove_meta("debug_return")
			if p.dev_flying or p.dev_noclip or p.dev_speed!=1.0: change_motion(p,"reset")
	if c.active: c.sync_state()
	refresh()

func receive_access(value: bool):
	if c.game.authority or shared==value: return
	if not value: reset()
	shared=value
	refresh()

func items() -> Array:
	if not c.active: return Storage.ITEMS
	# Only stackable supply records. Unique actors and quest props have
	# separate world ownership and cannot be synthesized as stock.
	return Catalog.DEFINITIONS.keys().filter(func(key): return key!="spiderbot" and Catalog.DEFINITIONS[key].has("price"))

func grant(key: String,count: int):
	submit("grant",key,count)

func travel(key: String):
	teleport.travel(c,key)

func act(key: String):
	if not available(): return
	var p=c.game.local_player
	match key:
		"third": p.dev_third_person=not p.dev_third_person
		"home": travel("spawn"); return
		"jacob":
			var parent=teleport.scene(c)
			var existing=parent.get_node_or_null("DebugJacob")
			if existing: parent.remove_child(existing); existing.queue_free()
			else:
				var at=parent.to_local(p.global_position)+Vector3.FORWARD.rotated(Vector3.UP,p.yaw)*2.1
				var actor=load("res://scripts/asset_library.gd").new().place(parent,"neighborhood/jacob",at,1.82,1,p.yaw,false)
				actor.name="DebugJacob"; actor.set_meta("debug_only",true)
		_: submit("motion",key); return
	refresh()

func submit(action: String,key: String,count: int=0,task: String="") -> bool:
	if not available(): return false
	if c.game.authority: return perform(c.game.local_player.peer_id,action,key,count,task)
	_request.rpc_id(1,c.session_clock_epoch,c.map_kind,action,key,count,task)
	return true

@rpc("any_peer","call_remote","reliable")
func _request(epoch: int,kind: String,action: String,key: String,count: int,task: String):
	if not c.game.authority or not shared or epoch!=c.session_clock_epoch or kind!=c.map_kind: return
	var id=multiplayer.get_remote_sender_id()
	if id<=1 or (c.active and not c.ready_peers.has(id)): return
	perform(id,action,key,count,task)

func perform(id: int,action: String,key: String,count: int,task: String) -> bool:
	if not c.game.authority or not c.enabled or c.game.phase!="playing" or c.receiving_boot or c.failure: return false
	if not c.game.players.has(id) or not c.member_tokens.has(id) or (id!=1 and not shared): return false
	var p=c.game.players[id]
	if not c.active and c.game.subway.frozen(): return false
	match action:
		"grant":
			if p.downed or p.captured or p.death_until>c.game.state.elapsed: return false
			return add_stock(p,key,count)
		"motion":
			if key not in ["speed","fly","noclip"] or teleport.busy(c,p): return false
			change_motion(p,key)
			return true
		"travel":
			var result=teleport.resolve(c,p,key,task)
			if not result.has("at"):
				respond(p,{"error":result.error})
				return false
			move_to(p,result.at,result.yaw,result.title)
			return true
	return false

func add_stock(p,key: String,count: int) -> bool:
	var data=c.model.data
	var token=c.member_tokens[p.peer_id]
	var text=""
	if key=="money":
		if count not in CASH: return false
		var cents=count*100
		if int(Accounts.ensure(data,token).cents)+cents>100000000 or not Accounts.credit(data,token,cents,"开发调试"):
			respond(p,{"receipt":"未入账，请检查钱包余额上限。"}); return false
		text="已到账  "+Accounts.money(cents)
	elif key in items() and count in AMOUNTS:
		if c.active:
			if int(data.supplies.get(key,0))+count>10000:
				respond(p,{"receipt":"物资已达上限，请减少数量。"}); return false
			Catalog.Physical.reconcile(c)
			data.supplies[key]=int(data.supplies.get(key,0))+count
			Catalog.Physical.reconcile(c,p.peer_id)
			text=Catalog.title(key)
		else:
			var total=int(p.inventory.counts.get(key,0))+count
			if total>Storage.limit(key):
				respond(p,{"receipt":"背包放不下更多"+p.inventory.NAMES[key]+"。"}); return false
			p.inventory.counts[key]=total
			if key=="fuse": c.game.state.team_fuses+=count
			text=p.inventory.NAMES[key]
		text+="  × %d  已放入背包"%count
	else: return false
	if c.active:
		data.revision=int(data.get("revision",0))+1
		c.sync_state()
	else: c.social.publish()
	respond(p,{"receipt":text})
	return true

func change_motion(p,key: String):
	var free=p.dev_flying or p.dev_noclip
	match key:
		"fly": p.dev_flying=not p.dev_flying
		"noclip": p.dev_noclip=not p.dev_noclip
		"speed": p.dev_speed=2.0 if p.dev_speed==1 else 4.0 if p.dev_speed==2 else 1.0
		"reset": p.dev_flying=false; p.dev_noclip=false; p.dev_speed=1.0
	if not free and (p.dev_flying or p.dev_noclip):
		p.set_meta("debug_origin",p.global_position)
	if free and not (p.dev_flying or p.dev_noclip) and not teleport.busy(c,p):
		# On revocation, land back at takeoff rather than on a ceiling or
		# roof crossed in noclip. Voluntary landings prefer the current spot.
		var origin=p.get_meta("debug_origin",p.last_safe)
		var safe=teleport.landing(c,origin if key=="reset" else p.global_position,p)
		if not safe.is_finite(): safe=teleport.landing(c,origin,p) if key!="reset" else Vector3.INF
		if not safe.is_finite(): safe=origin
		move_to(p,safe,p.yaw,"")
	else:
		p.velocity=Vector3.ZERO
		respond(p,{"motion":true})

func move_to(p,at: Vector3,yaw: float,title: String):
	if not title.is_empty(): teleport.remember(c,p)
	if c.active: p.trail_revision+=1
	else: p.position_revision+=1
	teleport.place(p,at,yaw)
	respond(p,{"motion":true,"at":at,"yaw":yaw,"title":title,"revision":p.trail_revision if c.active else p.position_revision})

func respond(p,result: Dictionary):
	if result.has("motion"):
		result.motion=[p.dev_flying,p.dev_noclip,p.dev_speed]
	if p.local: _reply(c.session_clock_epoch,c.map_kind,result)
	else: _reply.rpc_id(p.peer_id,c.session_clock_epoch,c.map_kind,result)

@rpc("authority","call_remote","reliable")
func _reply(epoch: int,kind: String,result: Dictionary):
	if not available() or epoch!=c.session_clock_epoch or kind!=c.map_kind: return
	var p=c.game.local_player
	if result.has("receipt"):
		receipt=result.receipt
		return
	if result.has("error"): teleport.status=result.error
	if result.has("motion") and not c.game.authority:
		p.dev_flying=result.motion[0]; p.dev_noclip=result.motion[1]; p.dev_speed=result.motion[2]
		p.campaign_pose_history.clear(); p.velocity=Vector3.ZERO
		if result.has("at"):
			if result.revision<(p.trail_revision if c.active else p.position_revision): return
			if not result.title.is_empty(): teleport.remember(c,p)
			if c.active: p.trail_revision=result.revision
			else: p.position_revision=result.revision
			teleport.place(p,result.at,result.yaw)
	if not result.get("title","").is_empty():
		if c.modal_key=="handbook" and c.handbook.page=="debug": c.close_panel()
		teleport.status="已传送至 "+result.title
		c.send_message(p.peer_id,teleport.status)
	else: refresh()

func reset(keep_access: bool=false):
	teleport.reset()
	if not keep_access: shared=false
	item="battery"; receipt=""; section="补给"
	if not is_instance_valid(c) or not is_instance_valid(c.game.local_player): return
	var parent=teleport.scene(c)
	var actor=parent.get_node_or_null("DebugJacob") if is_instance_valid(parent) else null
	if actor: parent.remove_child(actor); actor.queue_free()
	for p in c.game.players.values():
		p.dev_flying=false; p.dev_noclip=false; p.dev_third_person=false; p.dev_speed=1.0
		if p.has_meta("debug_origin"): p.remove_meta("debug_origin")
		if p.has_meta("debug_return"): p.remove_meta("debug_return")
	c.game.local_player.camera.position=Vector3(0,1.64,0)

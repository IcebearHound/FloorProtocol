extends SceneTree
## Two ENet processes use production Chapter.request/_request/perform and inventory.
## Only map, pawn movement and UI delivery are small fixtures.
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Inventory=preload("res://scripts/inventory.gd")
const RAW="qa-physical-items-persistent-client"
class Social extends RefCounted:
	func publish(): pass
	func perform(_id,_action,_value): pass
class Pointer extends RefCounted:
	var focused=true
	func gameplay(): return true
class Pawn extends CharacterBody3D:
	var game
	var peer_id=0
	var local=false
	var downed=false
	var hidden=false
	var captured=false
	var traversing=false
	var crouching=false
	var monitor=false
	var stationary_monitor=false
	var yaw=0.0
	var pitch=0.0
	var revive_target=0
	var lift_riding=false
	var inventory=Inventory.new()
	var camera: Camera3D
	func carrying_cargo(): return false
class Game extends Node3D:
	var campaign
	var authority=false
	var players={}
	var local_player
	var practice=false
	var enabled=true
	var ui_block=false
	var phase="playing"
	var pointer=Pointer.new()
	var state={"elapsed":0.0}
	func _process(delta): state.elapsed+=delta
class Chapter extends "res://scripts/campaign/chapter_director.gd":
	var harness
	func remember_member(_id): pass
	func update_stage(_force: bool=false): pass # No map or HUD in this transport fixture.
	func sync_state(_reliable: bool=true):
		Physical.reconcile(self); public=model.public_view()
		if game.authority and harness.remote>0:
			var inventories={}
			for id in game.players: inventories[str(id)]=game.players[id].inventory.snapshot()
			harness.snapshot.rpc_id(harness.remote,public,inventories)
	func send_message(_id,_text,_kind=""): pass
	func _introduce_items(_entries: Array): pass
	var meals=[]
	func nutrition_feedback(id: int,item: String,station: String="",mode: String="drink"):
		nutrition_cooldowns[id]=float(model.data.total_time)+1.9
		meals.append([id,item]) # No 3D body rig here.
class Harness extends Node:
	var main
	var remote=0
	@rpc("authority","call_remote","reliable")
	func command(seq: int,action: String,key: String): main.client_action(seq,action,key)
	@rpc("any_peer","call_remote","reliable")
	func receipt(seq: int): main.receipts[seq]=multiplayer.get_remote_sender_id()
	@rpc("authority","call_remote","reliable")
	func snapshot(view: Dictionary,inventories: Dictionary):
		main.c.public=view
		for id in inventories:
			if not main.game.players.has(int(id)): main.make_pawn(int(id))
			main.game.players[int(id)].inventory.apply(inventories[id])
var harness=Harness.new()
var game=Game.new()
var c=Chapter.new()
var host=false
var port=28967
var folder=""
var checks=[]
var failures=[]
var receipts={}
var sequence=0
var connected_ids=[]
var closed_ids=[]
var initial_id=0
var finished=false
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func make_pawn(id: int):
	var p=Pawn.new(); p.game=game; p.peer_id=id; p.local=id==harness.multiplayer.get_unique_id(); p.name="Player"+str(id); p.collision_layer=2; game.add_child(p)
	var shape=CollisionShape3D.new(); shape.shape=CapsuleShape3D.new(); shape.shape.height=1.72; shape.shape.radius=.29; shape.position.y=.86; p.add_child(shape)
	p.camera=Camera3D.new(); p.add_child(p.camera); p.camera.position=Vector3.UP*1.64
	p.position=Vector3(0,0,-1.5) if id==1 else Vector3.ZERO; p.yaw=PI if id==1 else 0.0
	game.players[id]=p
	if p.local: game.local_player=p
	return p
func join(id: int):
	if not host: return
	harness.remote=id; connected_ids.append(id); var p=make_pawn(id); c.member_tokens[id]=RAW.sha256_text()
	Physical.reconcile(c,id); c.sync_state()
func drop(id: int):
	if not host: return
	closed_ids.append(id); preload("res://scripts/campaign/five_day_emergency_boards.gd").recover(c.model.data)
	if game.players.has(id): game.players[id].queue_free(); game.players.erase(id)
	c.member_tokens.erase(id); harness.remote=0; Physical.reconcile(c)
func client_action(seq: int,action: String,key: String):
	if action=="archive":
		c.request("five_line",key,"phone"); c.request("five_line",key,"phone")
	elif action=="ration": c.request("field_ration",key); c.request("field_ration",key)
	elif action=="reserve": c.request("physical_reserve",key,"five_lower_stock")
	elif action=="equip": c.request("equip_item",key)
	elif action=="give": c.request("physical_give",key,"1")
	elif action=="duplicate": c.request("physical_give",key,"1"); c.request("physical_give",key,"1")
	elif action=="forged": c.request("physical_give",key,"999999")
	elif action=="reconnect":
		harness.receipt.rpc_id(1,seq); await create_timer(.1).timeout; harness.multiplayer.multiplayer_peer.close()
		await create_timer(.25).timeout; var next=ENetMultiplayerPeer.new(); next.create_client("127.0.0.1",port); harness.multiplayer.multiplayer_peer=next; return
	elif action=="finish":
		harness.receipt.rpc_id(1,seq); finished=true; return
	await create_timer(.2).timeout; harness.receipt.rpc_id(1,seq)
func send(action: String,key: String=""):
	sequence+=1; var seq=sequence; harness.command.rpc_id(harness.remote,seq,action,key)
	var deadline=Time.get_ticks_msec()+5000
	while not receipts.has(seq) and Time.get_ticks_msec()<deadline: await process_frame
	check(receipts.has(seq),"ENet receipt: "+action+" "+key)
	await create_timer(.1).timeout
func stock_transfer(id: int):
	var w=c.five_day; var box=w.preparation.reserve
	w.root=game; box.w=w; box.c=c
	w.anchor("five_lower_stock","备品",Vector3(1.15,1.64,0),Vector3.ZERO)
	var data=c.model.data; var f=data.five_day
	f.event="D4-02"; data.day=4
	var peer=game.players[id]; var token=c.member_tokens[id]
	var mine=Physical.bag(data,token); var owner=Physical.bag(data,c.member_tokens[1])
	data.supplies.water=7; mine.water=5; owner.water=2
	var s=box.state(); s.goods.water=1
	c.sync_state(); await physics_frame
	check(box.line_for(c.public,id,"water").mine==5 and box.line_for(c.public,1,"water").mine==2,"each sheet shows only that member's bottles")
	peer.yaw=-PI/2
	await send("reserve","fill:water")
	check(s.goods.water==1,"empty hand cannot fill a deficit")
	await send("equip","water"); await create_timer(.55).timeout
	peer.yaw=0
	await send("reserve","fill:water")
	check(s.goods.water==1 and mine.water==5,"looking away blocks the physical request")
	peer.yaw=-PI/2
	await send("reserve","put:water:extra")
	check(s.goods.water==1 and mine.water==5,"malformed stack request does not use the whole bag")
	await send("reserve","store_all")
	check(s.goods.water==1 and mine.water==5,"no remote store_all bypass")
	# A colleague placed a bottle since the client last saw a three-unit gap.
	owner.water-=1; data.supplies.water-=1; s.goods.water+=1
	await send("reserve","fill:water")
	check(s.goods.water==4 and owner.water==1 and mine.water==3 and data.supplies.water==4 and peer.inventory.equipped=="none","host caps a stale request at the two remaining bottles and stows surplus")
	await send("reserve","fill:water")
	check(s.goods.water==4 and mine.water==3,"repeat after success cannot deposit again")
	await send("reserve","take:water")
	check(mine.water==4 and owner.water==1 and s.goods.water==3 and box.total(data,"water")==8,"guest receives exactly one bottle without touching host's bag")
	var saved=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
	check(Physical.owned(saved,id).get("water",0)==4 and box.total(saved,"water")==8,"guest custody survives immediate disk snapshot")
	# Neither a nearby host nor an offline bag can pay for this radio.
	mine.battery=0; owner.battery=2; data.flags.radio_location="bathroom"; c.sync_state()
	await send("reserve","radio")
	check(not s.radio_cell and owner.battery==2,"an unowned installed cell cannot be charged to another person")
	owner.battery=1; mine.battery=1
	c.Nutrition.bind(data,id,token)
	var n=c.Nutrition.state(data,id); n.hydration=9.0
	c.sync_state()
	await send("ration","bread")
	check(c.meals.is_empty() and n.hydration==9.0,"stale guest choice is rejected without substituting water")
	await send("ration","water")
	saved=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
	check(c.meals==[[id,"water"]] and n.hydration==54.0 and mine.water==3 and owner.water==1 and s.goods.water==3,"guest drinks once without touching host or cabinet")
	check(Physical.owned(saved,id).get("water",0)==3 and Physical.owned(saved,1).get("water",0)==1 and c.Nutrition.state(saved,id).hydration==54.0,"guest nutrition and personal water balance saved together")
	f.event="D1-01"; data.day=1
	peer.yaw=0; c.sync_state()

func run():
	if OS.has_environment("FLOOR_RELAY_PORT"): port=int(OS.get_environment("FLOOR_RELAY_PORT"))
	host="--physical-host" in OS.get_cmdline_user_args(); folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR"); DirAccess.make_dir_recursive_absolute(folder)
	harness.name="Harness"; harness.main=self; root.add_child(harness); game.name="Game"; harness.add_child(game); c.name="Chapter"; game.add_child(c); c.set_process(false); c.game=game; c.harness=harness; game.campaign=c; game.authority=host; c.active=true; c.enabled=true; c.social=Social.new()
	c.model.save_path="user://qa-physical-enet-"+str(OS.get_process_id())+".json"; c.model.begin_five_day(96701); c.five_day.c=c
	c.model.data.five_day.world={"cargo":{},"actors":{},"serial":0,"repair_tool":{"mode":"cabinet","holder":0,"token":"","elapsed":0.0,"operator":0,"operator_token":"","requested":false,"work_line":0}}
	c.phone_power=preload("res://scripts/campaign/phone_power.gd").new()
	c.phone_power.c=c; c.add_child(c.phone_power); c.phone_power.set_process(false)
	c.public=c.model.public_view()
	harness.multiplayer.peer_connected.connect(join); harness.multiplayer.peer_disconnected.connect(drop)
	var peer=ENetMultiplayerPeer.new()
	if host:
		c.member_tokens[1]="qa-physical-host".sha256_text(); make_pawn(1); peer.set_bind_ip("127.0.0.1"); peer.create_server(port,2)
	else: peer.create_client("127.0.0.1",port)
	harness.multiplayer.multiplayer_peer=peer
	if not host:
		var client_deadline=Time.get_ticks_msec()+40000
		while not finished and Time.get_ticks_msec()<client_deadline: await process_frame
		if not finished: check(false,"host did not finish within deadline")
		await create_timer(.35).timeout
		await finish()
		return
	var deadline=Time.get_ticks_msec()+10000
	while harness.remote==0 and Time.get_ticks_msec()<deadline: await process_frame
	check(harness.remote>0,"real ENet client connects to host")
	if harness.remote==0: finish(); return
	initial_id=harness.remote; var sender=game.players[initial_id]; var receiver=game.players[1]; var token=c.member_tokens[initial_id]
	preload("res://scripts/campaign/five_day_repair_tool.gd").recover(c.model.data)
	var tool={"mode":"held","holder":initial_id,"token":token,"position":[0,0,0],"yaw":0.,"settle":false}
	c.model.data.five_day.world.emergency_boards=tool
	c.model.data.supplies.battery=2; Physical.reconcile(c,initial_id); c.sync_state()
	await physics_frame; await physics_frame
	await send("equip","repair_pliers"); await create_timer(.55).timeout; await send("duplicate","repair_pliers")
	check(sender.inventory.equipped=="repair_pliers" and sender.inventory.amount("repair_pliers",sender)==1 and receiver.inventory.amount("repair_pliers",receiver)==1,"personal pliers stay with each member even on duplicate give")
	await send("give","window_boards"); check(tool.holder==initial_id,"production RPC rejects unselected unique bundle")
	await send("equip","window_boards"); await create_timer(.55).timeout
	sender.yaw=PI; await send("give","window_boards"); check(tool.holder==initial_id,"host rejects remote wrong aim")
	sender.yaw=0; sender.position=Vector3(0,0,4); await send("give","window_boards"); check(tool.holder==initial_id,"host rejects remote distance")
	sender.position=Vector3.ZERO
	var wall=StaticBody3D.new(); game.add_child(wall); wall.position=Vector3(0,1.25,-.7); wall.collision_layer=1; var block=CollisionShape3D.new(); block.shape=BoxShape3D.new(); block.shape.size=Vector3(1,2,.1); wall.add_child(block); await physics_frame
	await send("give","window_boards"); check(tool.holder==initial_id,"solid wall rejects remote transfer")
	wall.free(); await physics_frame
	await send("duplicate","window_boards"); check(tool.holder==1 and tool.token==c.member_tokens[1],"duplicate reliable RPC yields exactly one conserved bundle")
	check(sender.inventory.equipped=="none" and receiver.inventory.equipped!="window_boards","network recipient is not auto equipped")
	check(Physical.owned(c.model.data,initial_id).get("window_boards",0)==0 and Physical.owned(c.model.data,1).get("window_boards",0)==1,"host authoritative ownership moves between peers")
	c.request("equip_item","window_boards"); await create_timer(.55).timeout; c.request("physical_give","window_boards",str(initial_id))
	check(tool.holder==initial_id,"host can return bundle to actual network client")
	await send("equip","battery"); await create_timer(.55).timeout; await send("give","battery")
	check(Physical.bag(c.model.data,token).battery==1 and Physical.bag(c.model.data,c.member_tokens[1]).battery==1 and c.model.data.supplies.battery==2,"network stack transfer conserves quantity and separates personal bags")
	await send("forged","battery"); check(c.model.data.supplies.battery==2,"forged recipient creates no quantity")
	c.model.data.spiderbot.owned=true; c.model.data.spiderbot.packed=true; c.model.data.spiderbot.inventory_holder=token; c.sync_state()
	await send("equip","spiderbot"); await create_timer(.55).timeout; await send("duplicate","spiderbot")
	check(c.model.data.spiderbot.inventory_holder==c.member_tokens[1] and Physical.owned(c.model.data,initial_id).get("spiderbot",0)==0 and Physical.owned(c.model.data,1).get("spiderbot",0)==1,"packed robot RPC moves its single custody without clone")
	var saved=JSON.parse_string(JSON.stringify(c.model.data)); check(Physical.valid(saved),"network custody serializes to valid save")
	var guest=c.phone_power.ensure(initial_id); var owner=c.phone_power.ensure(1)
	var guest_before=guest.level; var host_before=owner.level
	await send("archive","parcel:A")
	check(not c.model.has_fact("line_parcel") and guest.level==guest_before,"remote cannot restore a track before the shared clue exists")
	c.model.fact("five_aunt_sms","通讯录","别送去 101。"); c.sync_state()
	await send("archive","parcel:B")
	check(c.model.has_fact("line_parcel") and c.model.data.five_day.get("night_line",{}).get("parcel")=="B","remote choice is committed by the authoritative host")
	check(guest_before-guest.level==3.0 and owner.level==host_before,"two network packets pay once with the guest phone")
	await stock_transfer(initial_id)
	await send("reconnect"); deadline=Time.get_ticks_msec()+7000
	while connected_ids.size()<2 and Time.get_ticks_msec()<deadline: await process_frame
	check(connected_ids.size()==2 and not closed_ids.is_empty(),"real client disconnect and reconnect complete")
	if harness.remote>0:
		check(Physical.owned(c.model.data,harness.remote).get("battery",0)==1,"same member token retains personal stack under new peer ID")
		check(Physical.owned(c.model.data,harness.remote).get("water",0)==3 and c.five_day.preparation.reserve.state().goods.water==3,"reconnected member and shared storage retain separate balances")
		check(tool.mode=="ground" and Physical.owned(c.model.data,harness.remote).get("window_boards",0)==0,"disconnected unique bundle returns to physical source without clone")
		check(Physical.owned(c.model.data,harness.remote).get("repair_pliers",0)==1,"reconnection restores exactly one personal pair")
		await send("archive","parcel:A")
		check(c.model.data.five_day.get("night_line",{}).get("parcel")=="B" and c.phone_power.ensure(harness.remote).level==guest_before-3.0,"new peer ID cannot replace a tape or duplicate its cost")
		await send("finish")
	finish()
func finish():
	var f=FileAccess.open(folder.path_join("report.json" if host else "report-guest.json"),FileAccess.WRITE); f.store_string(JSON.stringify({"checks":checks,"failures":failures,"connected":connected_ids,"disconnected":closed_ids,"scope":"Two real ENet processes; production item request/perform and authoritative transfer; physical pawn, movement and UI snapshot fixtures"},"  ")); f.close()
	if is_instance_valid(harness): harness.multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new(); harness.queue_free()
	for i in 5: await process_frame
	quit(0 if failures.is_empty() else 1)

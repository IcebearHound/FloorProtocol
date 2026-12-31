extends SceneTree
## Two SceneMultiplayer branches, one local ENet connection. Production chapter
## snapshots, actors' public projections and cue controls. Map/roster, the
## sound sink and the map are fixtures. Real health, control and RPC paths.
const Pursuit=preload("res://scripts/campaign/five_day_pursuit.gd")
class Chapter extends "res://scripts/campaign/chapter_director.gd":
	var live_bytes=0
	var drop_next=false
	func apply_live(packet: PackedByteArray):
		live_bytes=packet.size()
		if drop_next:
			drop_next=false
			return
		super.apply_live(packet)
	func update_stage(_force: bool=false): pass
	func close_panel(_teardown: bool=false): panel.hide()
class Game extends Node3D:
	var authority=false
	var quitting=false
	var players={}
	var roster={}
	var local_player
	var practice=false
	var ui_block=false
	var hud={"rules_visible":false}
	var pointer=self
	var engaged=true
	var state={"elapsed":0.0}
	var sound=self
	var cues=[]
	var game=self
	var campaign
	var phase="playing"
	var clock=0.
	var throats=preload("res://scripts/enemy_voices.gd").new()
	var calls=[]
	var effects=[]
	var head_bob=true
	var sensitivity=.004
	var invert_y=false
	func gameplay() -> bool: return engaged
	func effect(key,_volume,_rate=1.): effects.append(key)
	func room_peers(): return multiplayer.get_peers()
	func spatial(key,pos,_level,source=null):
		if source!=null: calls.append([key,source])
		else: cues.append([key,pos])
	func clear_line(a: Vector3,b: Vector3) -> bool:
		return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,9)).is_empty()
class Visitor extends Node3D:
	var moving=false
	var hopping=false
	var velocity=Vector3.ZERO
	var avatar={"animation":null,"locomotion":"idle"}
	var pursuit=Pursuit.new()
	var actions=[]
	func play_action(key,_duration): actions.append(key)

var host
var guest
var remote=0
var failed=[]
var checks=0
var peers=[]
func _initialize(): call_deferred("run")
func check(ok: bool,why: String) -> bool:
	checks+=1
	if not ok: failed.append(why); print("FAIL ",why)
	return ok

func branch(server: bool):
	var game=Game.new(); game.authority=server; game.name="Host" if server else "Guest"
	game.process_mode=Node.PROCESS_MODE_DISABLED; root.add_child(game)
	var api=SceneMultiplayer.new(); set_multiplayer(api,game.get_path())
	var c=Chapter.new(); c.name="Chapter"; c.game=game; game.add_child(c)
	c.map=Node3D.new(); game.add_child(c.map)
	game.campaign=c; c.rides.c=c
	c.enabled=true; c.active=true; c.furniture.c=c; c.wardrobe.c=c; c.wardrobe.reset()
	c.five_day.c=c; c.vitals.c=c; c.survival.c=c
	c.model.save_path="user://impact-enet.json"
	c.survival.blood=preload("res://scripts/blood_overlay.gd").new()
	c.survival.impact=ColorRect.new()
	c.add_child(c.survival.blood); c.add_child(c.survival.impact)
	c.panel=PanelContainer.new(); c.add_child(c.panel); c.panel.hide()
	c.model.begin_five_day(8911)
	var f=c.model.data.five_day
	f.world={"actors":{"visitor":{"phase":"waiting","hit_at":-100.0,"chasing":true}}}
	var body=Visitor.new(); game.add_child(body); c.five_day.actors.visitor=body
	var screen=Control.new(); game.add_child(screen)
	c.survival.close_call=preload("res://scripts/campaign/close_call.gd").new(); c.survival.close_call.setup(c,screen)
	c.public=c.model.public_view()
	return c

func roster(c):
	for id in [1,remote]:
		var p=preload("res://scripts/player.gd").new()
		p.peer_id=id; p.game=c.game; p.local=id==c.multiplayer.get_unique_id()
		if p.local: c.game.local_player=p
		c.game.add_child(p); p.position=Vector3(0,0,1.2); p.health=100
		c.game.players[id]=p; c.game.roster[id]={}
	host.ready_peers[remote]=true

func sync(reliable=false):
	host.sync_state(reliable)
	for i in 150:
		await process_frame
		if guest.received_clock_sequence==host.session_clock_sequence: break
	check(guest.received_clock_sequence==host.session_clock_sequence,"client consumed snapshot %d"%host.session_clock_sequence)
	for c in [host,guest]:
		var b=c.five_day.actors.visitor
		b.pursuit.present(c,b,c.public.five_day.world.actors.visitor)
		c.game.clock=maxf(c.game.clock+.01,c.public.total_time)
		c.game.throats.update(c.game)
		c.survival.close_call.present(c,c.game.local_player,true)

func act(now: float):
	var b=host.five_day.actors.visitor; var row=host.model.data.five_day.world.actors.visitor
	host.model.data.total_time=now
	b.pursuit.present_target(host,b,host.game.players[remote],1.6)
	b.pursuit.resolve(host.five_day,"visitor",b,row)

func connect_pair() -> bool:
	if not InputMap.has_action("shoulder_check"): InputMap.add_action("shoulder_check")
	host=branch(true); guest=branch(false)
	var server=ENetMultiplayerPeer.new(); var client=ENetMultiplayerPeer.new(); peers=[server,client]
	var port=31000+OS.get_process_id()%15000
	server.set_bind_ip("127.0.0.1")
	if not check(server.create_server(port,2,8)==OK,"local server bind"): return false
	host.multiplayer.multiplayer_peer=server
	if not check(client.create_client("127.0.0.1",port,8)==OK,"local client starts"): return false
	guest.multiplayer.multiplayer_peer=client
	for i in 180:
		if host.multiplayer.get_peers().size()==1 and client.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED: break
		await process_frame
	remote=guest.multiplayer.get_unique_id()
	if not check(remote>1 and remote in host.multiplayer.get_peers(),"connected as an independent ENet peer"): return false
	roster(host); roster(guest)
	await sync(true)
	return true

func run():
	if not await connect_pair(): finish(); return
	act(10.0); await sync()
	check(guest.survival.close_call.visible and not host.survival.close_call.visible,"only the intended person gets the prompt")
	check(guest.five_day.actors.visitor.actions==["windup"] and guest.game.cues.size()==1,"guest hears and sees one buildup")
	await sync()
	check(guest.game.cues.size()==1,"repeated snapshots do not repeat the breath")
	for c in [host,guest]:
		var actor=c.five_day.actors.visitor
		check(c.game.calls==[["enemy_visitor_find",actor],["enemy_visitor_strike",actor]],"one cry per transition, attached to this peer's visitor")
	host.game.players[remote].position.z=3
	act(10.6); await sync()
	check(guest.game.local_player.health==100 and guest.public.five_day.world.actors.visitor.tell.phase=="miss","defender leaves reach; miss arrives without damage")
	check(not guest.game.local_player.restrained() and not host.game.local_player.restrained(),"no control seizure on a miss")
	check(guest.game.cues.back()[0]=="cloth" and host.game.local_player.health==100,"miss does not spill over to a nearer player")
	# Lose the first recovery datagram on purpose. The next regular
	# 10 Hz update must remove the cue without another reliable action.
	var before=guest.received_clock_sequence
	guest.drop_next=true
	act(11.5); host.sync_state(false)
	for i in 150:
		await process_frame
		if not guest.drop_next: break
	check(not guest.drop_next and guest.live_bytes<=1200 and guest.received_clock_sequence==before and guest.survival.close_call.visible,"a lost recovery datagram leaves the previous local state intact")
	act(11.61); await sync()
	check(not guest.survival.close_call.visible,"recovery removes local cue")
	host.game.players[remote].position.z=1.2
	act(12.6); await sync()
	check(guest.survival.close_call.visible and guest.game.local_player.health==100,"a second attempt gets its own warning")
	act(13.2); await sync(true)
	check(not guest.survival.close_call.visible and guest.game.local_player.health==75 and host.game.local_player.health==100,"hit and health agree on both sides")
	check(host.game.cues.back()[0]=="attack_hit" and guest.game.cues.back()[0]=="attack_breath","only observers need the remote impact sound")
	var struck=guest.game.local_player
	var owner=host.game.players[remote]
	check(struck.restrained() and owner.restrained() and not host.game.local_player.restrained(),"one reliable hit holds guest and server capsule only")
	check("attack_hit" in guest.game.effects and host.game.effects.is_empty(),"private impact sound stays with the victim")
	var sample=Vector2(struck.yaw,struck.pitch)
	struck.apply_mouse_look(Vector2(140,70))
	check(sample==Vector2(struck.yaw,struck.pitch),"cannot accumulate an unseen turn")
	var original=owner.position
	guest._pose.rpc_id(1,guest.session_clock_epoch,struck.trail_revision,original+Vector3.RIGHT*.13,.55,.23,true,false,PackedVector3Array(),9912,false)
	await sync()
	check(owner.position==original and owner.yaw!=.55,"locked guest motion is rejected by authority")
	check(not host.vitals.damage(owner,25,"visitor") and owner.health==75,"second attacker cannot chain the contact")
	for body in [owner,struck]: body.impact.tick(body,1.12)
	struck.apply_mouse_look(Vector2(140,70))
	check(not struck.restrained() and not owner.restrained() and sample!=Vector2(struck.yaw,struck.pitch),"turning returns while harm protection is still in force")
	check(not host.vitals.damage(owner,25,"visitor"),"a real gap to leave after the cut")
	host.model.data.total_time=15.
	check(host.vitals.damage(owner,1),"non-enemy health debit still applies")
	await sync()
	check(not struck.restrained() and not owner.restrained(),"ordinary damage and repeated clocks never replay a grab")
	var life=owner.health
	guest.game.effects.clear()
	host.survival.emit_feedback(owner,"grip",{"kind":"wrist","skin":""})
	await sync()
	check(struck.impact.kind=="wrist" and owner.restrained() and not host.game.local_player.restrained(),"wrist contact belongs to the actual receiver")
	check(struck.health==life and owner.health==life and not struck.has_meta("counterstrike_until") and "attack_hit" not in guest.game.effects,"an actual latch is neither harm nor a counter")
	for body in [owner,struck]: body.impact.tick(body,.67)
	check(not owner.restrained() and not struck.restrained(),"release into the physical struggle")
	var glass=preload("res://scripts/watch_glass.gd").KEY
	host.active=false; guest.active=false
	host.survival.emit_feedback(owner,"hurt",{"kind":"borrower","skin":glass})
	# This is a reliable contact event. A facility has no residential
	# snapshot stream; the lens and its timing must not wait for one.
	for i in 150:
		await process_frame
		if struck.restrained(): break
	check(struck.impact.kind=="gaze" and owner.impact.kind=="gaze","both sides recognise the reverse glass inside a borrowed-face packet")
	for body in [owner,struck]: body.impact.tick(body,.95)
	check(struck.restrained() and owner.restrained() and not host.game.local_player.restrained(),"the longer second blink holds only the guest")
	for body in [owner,struck]: body.impact.tick(body,.15)
	check(not owner.restrained() and not struck.restrained(),"both hands lift together")
	host.active=true; guest.active=true
	# Late chapters retain two recorded clips. A large movement update
	# must leave both in place, not resend the dialogue archive each tick.
	var world=host.model.data.five_day.world
	var plain={"world":{"actors":world.actors}}
	check(is_same(Chapter.motion_day(plain),plain),"live serialization without clips uses the existing day")
	world.group_visit={"frames":["upper landing"]}
	world.intrusion={"frames":["lower landing"]}
	host.model.data.dialogue_log=[]
	host.model.data.revision=int(host.model.data.get("revision",0))+1
	await sync()
	check(guest.public.five_day.world.intrusion.frames==["lower landing"],"a new revision sends the reliable baseline before deltas")
	var baseline=guest.public.get("dialogue_log")
	var samples=PackedInt32Array()
	var random=RandomNumberGenerator.new(); random.seed=771
	for i in 12000: samples.append(random.randi_range(0,2147483647))
	world.evacuation={"route":{"gate_secured":true},"samples":samples}
	host.game.players[remote].position.z=4.5
	guest.live_bytes=0
	await sync()
	var source=host.public.five_day
	var wire=Chapter.motion_day(source)
	var expected=source.duplicate(true)
	for key in ["group_visit","intrusion"]: expected.world[key].erase("frames")
	check(wire==expected and is_same(wire.world.actors,source.world.actors) and is_same(wire.world.evacuation,source.world.evacuation),"movement payload only forks the two clip paths")
	check(source.world.group_visit.frames==["upper landing"] and source.world.intrusion.frames==["lower landing"],"sending motion must retain both host originals")
	var live=guest.public.five_day.world
	check(guest.live_bytes>1200 and baseline is Array and is_same(baseline,guest.public.get("dialogue_log")),"large live packet leaves historical dialogue untouched")
	check(live.has("evacuation") and live.evacuation.route.gate_secured and live.evacuation.samples==samples and guest.game.players[remote].target_pos.z==4.5,"gate and capsule arrive in the same compressed tick")
	check(live.group_visit.get("frames",[])==["upper landing"] and live.intrusion.get("frames",[])==["lower landing"],"both original clips survive a large update")
	finish()

func finish():
	print("CLOSE_CALL_ENET ",checks," checks, failures=",failed)
	for p in peers: p.close()
	for c in [guest,host]:
		c.five_day.c=null; c.game.free()
	quit(0 if failed.is_empty() else 1)

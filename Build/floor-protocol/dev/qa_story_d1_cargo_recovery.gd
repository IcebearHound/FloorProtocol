extends SceneTree
## Lightweight physics fixture, no authored scene or real user save.
## Executes the production disconnect callback, cargo pickup, identity attach,
## member snapshot, parcel world effect and disk validator/round trip.
const State=preload("res://scripts/campaign/campaign_state.gd")
class GameFixture extends "res://scripts/game.gd":
	func _ready(): set_process(false); set_physics_process(false)
	func _sync_lobby(): pass
	func _refresh_campaign_housing(): pass
class DirectorFixture extends "res://scripts/campaign/chapter_director.gd":
	var syncs=0
	func sync_state(_reliable: bool=true): syncs+=1
class PlayerFixture extends "res://scripts/player.gd":
	func _ready(): set_process(false); set_physics_process(false)
class SurroundingServices extends Node:
	func drop_case(_p): pass
	func exit_hiding(_p): pass
class InvitationWorld extends RefCounted:
	var commits=0
	func commit(): commits+=1
var checks=[]
var failures=[]
var game
var c
var target: Area3D
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks.append({"pass":ok,"detail":title}); print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
func member(id: int,token: String,at: Vector3):
	var p=PlayerFixture.new(); p.peer_id=id; p.game=game; p.position=c.ORIGIN+at; game.add_child(p)
	game.players[id]=p; game.roster[id]={"name":"cargo fixture "+str(id),"role":1,"skin":""}
	game.connection_tokens[id]=token; c.member_tokens[id]=token.sha256_text()
	return p
func pickup(id: int):
	var row=c.model.data.five_day.world.cargo
	target.position=c.ORIGIN+Vector3(row.position[0],row.position[1],row.position[2])
	c.five_day.pickup_cargo(id)

func reused_grip():
	var invite=preload("res://scripts/campaign/five_day_invitation.gd").new()
	var world=InvitationWorld.new()
	invite._world=weakref(world); invite.unit=c.map; invite.contact.setup(invite)
	var saved=c.model.data.duplicate(true)
	var slot=7; var token=c.member_tokens[slot]
	invite.c={"game":game,"model":{"data":saved},"member_tokens":c.member_tokens.duplicate(),"public":c.model.public_view()}
	invite.initialize()
	var s=invite.state(); var aunt=saved.five_day.world.actors.aunt
	s.grabbed=slot; s.grab_token=token; s.contact_phase="holding"; aunt.phase="invitation_grab"
	invite.c.public.five_day.world.invitation=s.duplicate(true)
	check(invite.speed(slot)==.65 and is_inf(invite.speed(1)),"a saved grip only slows the actual holder")
	invite.c.member_tokens[slot]="f".repeat(64)
	check(is_inf(invite.speed(slot)),"a replacement is free even before the next invitation tick")
	invite.tick(.1); invite.tick(.1)
	check(world.commits==1 and s.contact_phase=="released" and int(s.grabbed)==0 and aunt.chasing,"losing the original hand commits the release once and resumes pursuit")
	invite.c.game={"authority":false,"players":game.players,"roster":game.roster}
	invite.c.public.five_day.world.invitation={"grabbed":slot,"grab_token":token,"contact_phase":"holding"}
	invite.c.public.physical_items={"members":{str(slot):"f".repeat(64)}}
	check(is_inf(invite.speed(slot)),"a remote snapshot never poses a replacement as the former receiver")

func run():
	game=GameFixture.new(); root.add_child(game)
	game.network_session=preload("res://scripts/network_session.gd").new()
	game.network_session.setup(game)
	game.add_child(game.network_session)
	game.network_session.set_process(false)
	game.storage=preload("res://scripts/storage.gd").new(); game.storage.game=game
	c=DirectorFixture.new(); game.add_child(c); game.campaign=c; c.game=game; c.enabled=true; c.active=true
	c.map_kind="home"; c.map=Node3D.new(); game.add_child(c.map)
	var spawn=Node3D.new(); spawn.name="Spawn"; spawn.position=c.ORIGIN; c.map.add_child(spawn)
	var floor=StaticBody3D.new(); floor.position=c.ORIGIN-Vector3(0,.1,0); game.add_child(floor)
	var floor_shape=CollisionShape3D.new(); floor_shape.shape=BoxShape3D.new(); floor_shape.shape.size=Vector3(40,.2,40); floor.add_child(floor_shape)
	var service=SurroundingServices.new(); game.add_child(service); game.director=service; game.expedition=service
	c.vitals.c=c; c.elevator.c=c; c.access.c=c; c.furniture.c=c; c.five_day.c=c; c.five_day.visitors.c=c
	c.five_day.underground.c=c
	c.model.begin_five_day(26141003); c.model.save_path="user://qa-story-d1-cargo-recovery.json"
	State.FiveDay.enter(c.model,"D1-02")
	c.model.data.five_day.history=["D1-01"]
	c.model.data.flags.network_repaired=true
	c.model.data.five_day.world={"actors":{"aunt":{"position":[4,0,4],"phase":"inviting","chasing":false}},"cargo":{},"serial":1}
	c.public=c.model.public_view()
	member(1,"d1-cargo-host",Vector3(1,0,1))
	var original=member(2,"d1-cargo-returning",Vector3(2,0,2))
	var who={"id":2,"online":[1,2],"station":"phone"}
	check(State.FiveDay.act(c.model,"D1-02","sms",who).ok,"real rules accept SMS before collection")
	who.station="parcel_desk"
	check(State.FiveDay.act(c.model,"D1-02","parcel",who).ok,"real rules accept unique parcel collection")
	c.five_day.apply_world_effect("D1-02","parcel",who)
	var checkpoint=c.model.data.checkpoint.duplicate(true)
	check(checkpoint.five_day.done.has("parcel") and checkpoint.five_day.items.parcel,"collection checkpoint already records task and unique item")
	check(checkpoint.five_day.world.cargo.holder==2 and checkpoint.five_day.world.cargo.position==[2.0,0.0,2.0],"collection checkpoint includes actual carrier and parcel position")
	check(checkpoint.members.has("d1-cargo-returning".sha256_text()) and checkpoint.members["d1-cargo-returning".sha256_text()].position==[3002.0,0.0,2.0],"collection checkpoint includes actual member snapshot")
	check(checkpoint.five_day.history.has("D1-01") and checkpoint.flags.network_repaired,"checkpoint retains completed repair")
	check(c.model.valid(c.model.data),"collected parcel state passes complete State.valid")
	check(not c.model.public_view().five_day.world.cargo.has("token"),"public cargo omits persistent identity token")
	target=Area3D.new(); game.add_child(target); target.set_meta("campaign_target","five_cargo")
	var box=CollisionShape3D.new(); box.shape=BoxShape3D.new(); box.shape.size=Vector3(.65,.55,.55); target.add_child(box)
	c.five_day.moving_parcel=target
	# Register the same authoritative target as update_visuals does in the map.
	# Pickup now reuses request_context; a detached fixture target is not enough.
	c.targets.five_cargo=target
	original.position=c.ORIGIN+Vector3(3,0,3)
	await physics_frame; await physics_frame
	game.network_session.checked[2]=true
	game._peer_disconnected(2)
	check(not game.network_session.checked.has(2),"disconnect retires the original peer from the session")
	var cargo=c.model.data.five_day.world.cargo
	check(not game.players.has(2) and not c.member_tokens.has(2),"production disconnect callback removes departed peer and identity binding")
	check(cargo.holder==0 and cargo.token=="" and cargo.position==[3.0,.15,3.0],"production disconnect releases five-day box at departing player's actual feet")
	check(c.model.data.cargo.is_empty(),"production disconnect leaves legacy cargo empty")
	check(c.model.valid(c.model.data),"complete State.valid passes after production disconnect")
	check(c.model.save_game(),"actual atomic save succeeds after disconnect")
	var loaded=State.new(); check(loaded.load_game(c.model.save_path),"disk load accepts the disconnected cargo save")
	var disk_cargo=loaded.data.five_day.world.cargo
	var disk_at=Vector3(disk_cargo.position[0],disk_cargo.position[1],disk_cargo.position[2])
	check(disk_cargo.holder==0 and disk_cargo.token=="" and not disk_cargo.stored and disk_at.is_equal_approx(Vector3(3,.15,3)) and loaded.data.cargo.is_empty(),"disk round trip preserves one ground box and empty legacy cargo")
	var teammate=game.players[1]; teammate.position=c.ORIGIN+Vector3(3,0,3)
	await physics_frame
	pickup(1)
	check(cargo.holder==1 and cargo.token==c.member_tokens[1],"teammate takes released unique box through production pickup and real Reach ray")
	c.five_day.drop_cargo(1)
	var returned=member(7,"d1-cargo-returning",Vector3(3,0,3)); c.public=c.model.public_view()
	await c.attach_member(7,"d1-cargo-returning")
	await physics_frame
	check(c.member_tokens[7]=="d1-cargo-returning".sha256_text() and c.model.data.members.has(c.member_tokens[7]),"production identity attachment reconnects original token under new peer id")
	pickup(7)
	check(cargo.holder==7 and cargo.token==c.member_tokens[7],"returned identity takes the same physical box through production pickup")
	pickup(1)
	check(cargo.holder==7,"second pickup cannot duplicate or steal an already held box")
	check(c.model.valid(c.model.data) and c.model.save_game(),"reconnected custody remains fully valid and saveable")
	check(loaded.load_game(c.model.save_path) and loaded.data.five_day.world.cargo.holder==7,"reconnected custody survives actual disk round trip")
	c.model.data.five_day.world.actors.aunt.chasing=true
	c.model.data.five_day.world.cargo.position=[9,0,9]
	c.model.data.five_day.failed=true
	c.model.restore_checkpoint()
	check(c.model.data.five_day.done.has("sms") and c.model.data.five_day.done.has("parcel"),"real checkpoint restore keeps collection done without repeating station trip")
	check(c.model.data.five_day.world.cargo.position==checkpoint.five_day.world.cargo.position and not c.model.data.five_day.world.actors.aunt.chasing,"retry restores pre-invitation parcel and non-chasing actor position")
	check(c.model.valid(c.model.data),"restored collection checkpoint passes full save validation")
	c.five_day.update_cargo(0)
	check(c.model.data.five_day.world.cargo.holder==0 and c.model.data.five_day.world.cargo.token=="","offline checkpoint carrier becomes recoverable ground cargo")
	reused_grip()
	var payload={"scope":"Lightweight physics fixture; real production disconnect callback, identity attachment, pickup/Reach, world collection effect, member snapshot and disk save/load. No authored scene, actual ENet transport, continuous D1 route or exported package certification.","checks":checks,"failures":failures}
	var fixture_result=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if fixture_result.is_empty(): fixture_result="user://qa-story-d1-cargo-recovery-result.json"
	payload["source_pins"]={"qa":FileAccess.get_sha256("res://dev/qa_story_d1_cargo_recovery.gd"),"world":FileAccess.get_sha256("res://scripts/campaign/five_day_world.gd"),"state":FileAccess.get_sha256("res://scripts/campaign/campaign_state.gd")}
	var out=FileAccess.open(fixture_result,FileAccess.WRITE); out.store_string(JSON.stringify(payload,"  ")); out.close()
	print("STORY_D1_CARGO_RECOVERY checks=",checks.size()," failures=",failures.size())
	# The fixture suppresses Game._ready, which normally adopts this CanvasLayer.
	game.campaign_loading.free()
	game.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)

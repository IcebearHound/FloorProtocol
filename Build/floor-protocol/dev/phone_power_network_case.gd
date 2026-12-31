extends Node
var root
class Fixture:
 extends Node
 const Reach=preload("res://scripts/interaction_reach.gd")
 var enabled=true
 var active=true
 var paused=false
 var failure=false
 var game
 var map_kind="home"
 var social=Social.new()
 var model=Model.new()
 var public={}
 var member_tokens={}
 var ready_peers={}
 var targets={}
 func sync_state(): pass
 func send_message(_id,_text): pass
class Social:
 extends RefCounted
 func perform(_id,_action,_at): pass
class Model:
 extends RefCounted
 var data={"supplies":{"powerbank":1},"day":4,"stage":"home","five_day":{"event":"D4-04","world":{"preparation":{"backup_connected":true,"backup_seconds":126.25}}}}
 func public_view(): return data.duplicate(true)
 func save_game(): pass
class World:
 extends Node
 var authority=false
 var practice=false
 var phase="playing"
 var players={}
class Player:
 extends CharacterBody3D
 var downed=false
 var hidden=false
 var captured=false
 var traversing=false
 var lift_riding=false
 var inventory={"equipped":"powerbank"}
 func carrying_cargo(): return false
var role=""
var c
var power
var joined=[]
var failures=[]
var complete=false
signal commands_seen
var replies={}

# These acknowledgements share the reliable channel with the phone RPCs.
# Wait for both actual clients, regardless of machine or rendering speed.
@rpc("any_peer","call_remote","reliable")
func received():
 var id=get_multiplayer().get_remote_sender_id()
 if role!="host" or not c.ready_peers.has(id): return
 replies[id]=true
 if replies.size()==2:
  replies.clear()
  commands_seen.emit()

func _ready():
 root=get_tree().root; call_deferred("run")
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--role="): role=arg.trim_prefix("--role=")
 c=Fixture.new(); c.name="Fixture"; root.add_child(c); c.game=World.new(); c.add_child(c.game); c.game.authority=role=="host"
 power=load("res://scripts/campaign/phone_power.gd").new(); power.name="PhonePower"; power.c=c; c.add_child(power); power.set_process(false)
 var peer=ENetMultiplayerPeer.new()
 var port=int(OS.get_environment("FLOOR_PROTOCOL_POWER_PORT"))
 if port<=0: port=28759
 if role=="host": peer.set_bind_ip("127.0.0.1"); peer.create_server(port,3)
 else: peer.create_client("127.0.0.1",port)
 get_multiplayer().multiplayer_peer=peer
 if role!="host":
  await get_multiplayer().connected_to_server; registered.rpc_id(1,role)
 await get_tree().create_timer(25).timeout
 if not complete: finish(["timeout"])
@rpc("any_peer","call_remote","reliable")
func registered(label: String):
 if role!="host": return
 joined.append({"id":get_multiplayer().get_remote_sender_id(),"role":label})
 if joined.size()!=2: return
 var ids=[1,joined[0].id,joined[1].id]
 configure(ids); configure.rpc(ids)
 send.rpc(); await commands_seen
 var using=0
 for id in ids:
  if power.state(id).get("source","")=="bank": using+=1
 if using!=1 or c.model.data.supplies.powerbank!=0: failures.append("atomic shared stock assignment failed")
 if power.state(1).source!="" or power.state(1).bank_uses!=0: failures.append("client mutated host phone")
 for id in ids:
  if id==1: continue
  if power.modes.get(id,"")!="thermal": failures.append("sender-authenticated mode invalid")
  power.advance(id,5)
 power.publish()
 verify.rpc(ids)
 # Fully use the one portable cell, then run the two cameras on battery.
 var initial=0.
 for id in ids.slice(1):
  power.advance(id,25)
  power.advance(id,150)
  initial+=power.state(id).level
 power.publish()
 boost.rpc(ids)
 await commands_seen
 var prep=c.model.data.five_day.world.preparation
 for id in ids.slice(1):
  if not power.state(id).get("rapid",false) or power.state(id).source!="charger_"+str(ids.find(id)): failures.append("live pad or owner mismatch")
 if not is_equal_approx(prep.backup_seconds,126.25): failures.append("requests cannot buy charge without ticking")
 for delta in [.25,.25,0.]:
  for id in ids.slice(1): power.advance(id,delta)
 if not is_equal_approx(prep.backup_seconds,power.RESERVE_FLOOR): failures.append("shared reserve crossed its floor")
 check_boost(ids,initial)
 power.publish()
 verify_boost.rpc(ids,initial)
 await commands_seen
 check_final_fill(ids[1],ids[2])
 finish(failures)

func check_final_fill(owner: int,other: int):
 var phone=power.state(owner)
 var player=c.game.players[owner]
 var token=c.member_tokens[owner]
 var saved={"equipped":"powerbank"}
 c.model.data["members"]={token:{"personal_inventory":saved}}
 var spare=preload("res://scripts/campaign/physical_items.gd").bag(c.model.data,c.member_tokens[other])
 spare.powerbank=1; c.model.data.supplies.powerbank=1
 phone.level=99.8; phone.source="bank"; phone.bank_uses=0
 power.advance(owner,.2)
 if phone.source!="" or phone.level!=100. or player.inventory.equipped!="none" or saved.equipped!="none": failures.append("last fill left a phantom connected pack")
 if spare.powerbank!=1 or c.game.players[other].inventory.equipped!="powerbank": failures.append("another member's spare changed")
 var full=power.state(other)
 full.source="bank"; full.level=99.8; full.bank_uses=0
 power.advance(other,.2)
 if c.game.players[other].inventory.equipped!="powerbank" or spare.powerbank!=1: failures.append("the next sealed pack must stay available")
@rpc("authority","call_remote","reliable")
func configure(ids: Array):
 for id in ids:
  c.game.players[id]=Player.new(); c.member_tokens[id]="identity-"+str(id)
  c.game.add_child(c.game.players[id])
  c.game.players[id].position=Vector3(ids.find(id)*8.,0.,0.)
  if id!=1:
   c.ready_peers[id]=true
   var pad=Node3D.new()
   c.game.add_child(pad)
   pad.position=c.game.players[id].position+Vector3(0.,.8,-1.)
   c.targets["charger_"+str(ids.find(id))]=pad
  if role=="host": power.ensure(id).level=40
 # Only this sender owns the sole physical power bank.
 var owner=c.member_tokens[ids[1]]
 preload("res://scripts/campaign/physical_items.gd").bag(c.model.data,owner).powerbank=1
 c.public=c.model.public_view()
@rpc("authority","call_remote","reliable")
func send():
 power.request("mode","thermal"); power.request("mode","invalid")
 power.request("bank"); power.request("bank"); power.request("dock","charger_forged")
 received.rpc_id(1)
@rpc("authority","call_remote","reliable")
func verify(ids: Array):
 if power.state(1).level!=40: failures.append("host battery changed from client requests")
 if power.peers.size()!=3: failures.append("authoritative snapshot missing players")
 var charged=0; var drained=0
 for id in ids:
  if id==1: continue
  var s=power.state(id)
  if s.source=="bank" and s.bank_uses==1 and is_equal_approx(s.level,50): charged+=1
  elif s.source=="" and s.bank_uses==0 and is_equal_approx(s.level,39.1): drained+=1
 if charged!=1 or drained!=1: failures.append("separate power/charges were not replicated")
 if power.state(ids[1]).source!="bank": failures.append("only the actual carrier can spend a cell")
@rpc("authority","call_remote","reliable")
func boost(ids: Array):
 var slot=ids.find(get_multiplayer().get_unique_id())
 var pad="charger_"+str(slot)
 power.request("dock",pad)
 power.request("rapid_on",pad)
 power.request("rapid_on",pad)
 power.request("rapid_off","charger_"+str(3-slot))
 received.rpc_id(1)
func check_boost(ids: Array,initial: float):
 var combined=0.
 for id in ids.slice(1):
  if power.state(id).get("rapid",false): failures.append("regulator remained open at the reserve floor")
  combined+=power.state(id).level
 if not is_equal_approx(combined-initial,5.): failures.append("both players must share only five points")
 if power.state(1).level!=40: failures.append("remote boost changed the host")
@rpc("authority","call_remote","reliable")
func verify_boost(ids: Array,initial: float):
 check_boost(ids,initial)
 received.rpc_id(1)
 # The server closes only once both peers have verified its final snapshot.
 await get_multiplayer().server_disconnected
 finish(failures)
func finish(errors: Array):
 complete=true; print("POWER_NETWORK_RESULT ",role," ",errors)
 var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
 if dir.is_empty(): dir="res://qa/phone-power"
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
 FileAccess.open(dir.path_join("network-"+role+".json"),FileAccess.WRITE).store_string(JSON.stringify({"role":role,"failures":errors}))
 await get_tree().process_frame
 get_multiplayer().multiplayer_peer.close()
 get_tree().quit(0 if errors.is_empty() else 1)

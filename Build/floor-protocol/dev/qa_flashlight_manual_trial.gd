extends SceneTree
## Small authoritative-state/physics fixture; does not drive a rendered F key.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const World=preload("res://scripts/campaign/five_day_world.gd")
const Feedback=preload("res://scripts/campaign/five_day_story_feedback.gd")
class TrialWorld extends World:
	# Keep the real effect, tick, record and actor spawn; never write player saves.
	var commits=0
	func commit(): commits+=1
class Inventory extends RefCounted:
	var equipped="none"
	var count=1
	func amount(_key,_player): return count
class Player extends CharacterBody3D:
	var downed=false
	var hidden=false
	var traversing=false
	var flashlight=false
	var inventory=Inventory.new()
	func effective_flashlight() -> bool: return flashlight and inventory.equipped=="flashlight"
class Game extends RefCounted:
	var players={}
class Context extends RefCounted:
	const ORIGIN=Vector3(-6,0,76)
	var model=State.new()
	var game=Game.new()
	var map: Node3D
	var targets={}
	var Reach=preload("res://scripts/interaction_reach.gd")
	var RESIDENT_SKINS=["fixture","fixture","fixture","fixture","fixture"]
var context=Context.new()
var world=TrialWorld.new()
var players=[]
var checks=0
var failures=[]
func check(ok: bool,label: String):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func present() -> bool: return context.model.data.five_day.world.actors.has("shop_customer")
func clear_customer(): context.model.data.five_day.world.actors.erase("shop_customer")
func _initialize(): call_deferred("run")
func run():
	context.map=Node3D.new(); root.add_child(context.map)
	context.model.begin_five_day(5417); Rules.enter(context.model,"D1-05")
	context.model.data.five_day["world"]={"actors":{}}
	world.c=context; world.visitors.c=context; world.visitors.w=world; world.visitors.shop_sequence.setup(world.visitors)
	var counter=Node3D.new(); context.map.add_child(counter); counter.position=Vector3(0,1.5,-2)
	context.targets.shop=counter
	for id in [1,2]:
		var player=Player.new(); context.map.add_child(player); context.game.players[id]=player; players.append(player)
	var player=players[0]
	await physics_frame
	player.flashlight=true # Native player default, before owning a usable lamp.
	world.visitors.effect("D1-05","flashlight",{"id":1})
	Feedback.record(context.model,"D1-05","flashlight","",{"id":1},"shop")
	check(context.model.data.dialogue_log.back().text=="电池装好了，你按一下。","purchase speech asks for the trial without claiming it happened")
	check(player.inventory.equipped=="flashlight","handoff equips the actual delivered lamp")
	check(not player.flashlight,"purchase does not press the player's F switch")
	check(not present(),"purchase does not prematurely stage the window encounter")
	world.visitors.tick(); check(not present(),"a lamp before the actual purchase completion cannot stage the encounter")
	context.model.data.five_day.done.flashlight=true
	world.visitors.tick(); check(not present(),"ownership and proximity alone do not replace the real light state")
	check(context.model.data.dialogue_log.size()==1 and world.commits==0,"unlit lamp does not publish the post-trial response")
	player.flashlight=true; player.position.x=20
	world.visitors.tick(); check(not present(),"trying a lamp far from the shop does not stage the shop encounter")
	player.position=Vector3.ZERO; player.downed=true
	world.visitors.tick(); check(not present(),"downed player cannot perform the trial")
	player.downed=false; player.hidden=true
	world.visitors.tick(); check(not present(),"hidden player cannot perform the trial")
	player.hidden=false; player.traversing=true
	world.visitors.tick(); check(not present(),"traversing player cannot perform the trial")
	player.traversing=false; player.inventory.equipped="phone"
	world.visitors.tick(); check(not present(),"a stale light flag with the phone in hand is insufficient")
	player.inventory.equipped="flashlight"; player.inventory.count=0
	world.visitors.tick(); check(not present(),"an absent lamp is insufficient")
	player.inventory.count=1
	var wall=StaticBody3D.new(); wall.collision_layer=1; context.map.add_child(wall); wall.position=Vector3(0,1.5,-1)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(2,2,.1); wall.add_child(shape)
	await physics_frame
	world.visitors.tick(); check(not present(),"a real wall blocks trial proximity through actual Reach")
	check(context.model.data.dialogue_log.size()==1,"rejected remote or obstructed trials remain silent")
	wall.free(); await physics_frame
	world.visitors.tick(); check(present(),"actual lit lamp at the reachable counter stages the original customer")
	var reply=context.model.data.dialogue_log.back()
	check(reply.text=="别照我眼睛。对，就这个。" and reply.speaker=="许店长","post-trial response follows the actual light state")
	check(reply.actor==1 and reply.station=="shop" and reply.voice_source=="node" and reply.source_key=="shop_staff","shopkeeper response belongs to the actual tester and physical counter")
	check(world.commits==1,"natural response and customer state are committed together")
	var saved=context.model.data.five_day.world.actors.shop_customer.duplicate(true)
	world.visitors.tick(); check(context.model.data.five_day.world.actors.shop_customer==saved,"trial does not respawn an existing customer")
	check(context.model.data.dialogue_log.size()==2 and world.commits==1,"continued lighting and an existing legacy customer do not replay the reply")
	clear_customer(); player.flashlight=false
	var ally=players[1]; ally.inventory.equipped="flashlight"; ally.flashlight=true
	world.visitors.tick(); check(present(),"a present companion may perform the shared shop trial")
	check(context.model.data.dialogue_log.back().actor==2 and world.commits==2,"companion trial uses the companion's actual id")
	clear_customer(); ally.flashlight=false; player.flashlight=true
	world.visitors.effect("D1-05","flashlight",{"id":1,"owns_flashlight":true})
	check(player.flashlight,"existing valid light state is preserved rather than forced off")
	context.model.data.five_day.event="D2-01"; context.model.data.five_day.world.actors.fake_courier={"phase":"waiting"}
	world.visitors.tick(); check(not present(),"trial is confined to the authored first-night event")
	context.game.players.clear(); context.targets.clear(); players.clear()
	world.c=null; world.visitors.c=null
	context.map.free(); context.map=null
	print("FLASHLIGHT_MANUAL_TRIAL checks=",checks," failures=",failures.size()," scope=production_effect_tick_real_reach_fixture_only")
	world=null; context=null
	quit(0 if failures.is_empty() else 1)

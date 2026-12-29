extends SceneTree
## Bounded production Rules/World/outcome fixture. Mount geometry is injected;
## no main scene, assets, image rendering, full story or ENet certification.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Household=preload("res://scripts/campaign/household_tasks.gd")
class Player extends CharacterBody3D:
	var game
	var captured=false
	var crouching=false
	var monitor=false
	var yaw=0.
	var pitch=0.
	var inventory=preload("res://scripts/inventory.gd").new()
	var downed=false
	var hidden=false
	var traversing=false
class Game extends RefCounted:
	var state={}
	var authority=true
	var players={}
class FixtureLayout extends RefCounted:
	static func assignment(_c,id: int) -> Dictionary: return {"room":mini(id-1,2)}
class FixtureReach extends RefCounted:
	static func accessible(p,target) -> bool: return p.global_position.distance_to(target.global_position)<2
class Phone extends RefCounted:
	var peers={}
	static func mains(view: Dictionary) -> bool: return preload("res://scripts/campaign/phone_power.gd").mains(view)
	func household_link(_id) -> bool: return true
	func online(_id) -> bool: return true
	func state(_id) -> Dictionary: return {"level":100}
class Context extends RefCounted:
	var model=State.new()
	var public={}
	var game=Game.new()
	var Layout=FixtureLayout
	var Reach=FixtureReach
	var phone_power=Phone.new()
	var member_tokens={1:"a".repeat(64),2:"b".repeat(64),3:"c".repeat(64)}
	var targets={}
	var cameras={}
	var optical_views={}
	var map: Node3D
	var ORIGIN=Vector3.ZERO
	var messages=[]
	func send_message(_id,line,kind=""): messages.append({"text":line,"kind":kind})
class World extends "res://scripts/campaign/five_day_world.gd":
	var effects=0
	var commits=0
	func request_context(_id: int,_station: String) -> Dictionary: return {}
	func apply_world_effect(event: String,task: String,who: Dictionary):
		effects+=1; preparation.effect(event,task,who)
	func dialogue(_event: String,_task: String) -> String: return ""
	func initialize_event(): pass
	func commit(): commits+=1; c.public=c.model.public_view()
var c=Context.new()
var w=World.new()
var p=Player.new()
var s
var checks=0
var failures=[]
func _initialize():
	create_timer(25).timeout.connect(func(): print("CAMERA_OUTCOME watchdog"); quit(2))
	call_deferred("run")
func check(ok: bool,label: String):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func clear_optics():
	for node in c.cameras.values(): node.free()
	for node in c.optical_views.values(): node.free()
	c.cameras={}; c.optical_views={}
func rebuild(key: String):
	if c.cameras.has(key): c.cameras[key].free(); c.optical_views[key].free()
	var housing=Node3D.new(); root.add_child(housing); housing.position=c.targets["camera_"+key].position; c.cameras[key]=housing
	var view=SubViewport.new(); view.size=Vector2i(1,1); view.render_target_update_mode=SubViewport.UPDATE_DISABLED; root.add_child(view); c.optical_views[key]=view
	var lens=Camera3D.new(); lens.name="OpticalCamera"; view.add_child(lens); lens.position=housing.position; lens.look_at(s.SITES[key][1])
func reset_fixture():
	clear_optics(); c.model.begin_five_day(7412); Rules.enter(c.model,"D4-02")
	c.model.data.five_day["world"]={"actors":{},"preparation":{"stock_received":true}}
	c.model.data.five_day.local_order={"status":"received","fulfillment":"community_stock"}
	c.model.data.five_day.done.pickup=true; c.model.data.supplies.camera=3
	c.game.players={1:p}; c.game.authority=true; p.downed=false; p.hidden=false; p.traversing=false
	p.position=Vector3(100,100,100); w.effects=0; w.commits=0; c.messages=[]; s.sessions={}; w.interaction.reset(); w.commit()
func install_all():
	for key in s.required():
		p.position=c.targets["camera_"+key].position; s.install(1,key); rebuild(key)
	p.position=Vector3(100,100,100); w.commit()
func done() -> bool: return c.model.data.five_day.done.has("cameras")
func run():
	root.add_child(p); w.c=c; s=w.preparation.surveillance
	w.preparation.c=c; w.preparation.w=w; s.c=c; s.w=w
	w.preparation.boarding.c=c; w.preparation.robot.c=c; w.visitors.c=c
	w.interaction.setup(w)
	for key in s.SITES:
		var target=Node3D.new(); root.add_child(target); target.position=s.SITES[key][0]; c.targets["camera_"+key]=target
	var console=Node3D.new(); root.add_child(console); c.targets.five_camera_console=console
	reset_fixture()
	var feet={"yard":Vector3(1,0,0),"garage":Vector3(7,0,0),"room":Vector3(0,3.2,0)}
	check(s.nearest(Vector3.ZERO,feet,"")=="yard","the yard mount is first beside the shutter")
	feet.erase("yard")
	check(s.nearest(Vector3.ZERO,feet,"yard")=="garage","a finished outdoor seat gives way to the ground-floor socket")
	check(s.nearest(Vector3(0,3.2,0),feet,"garage")=="room","reaching the landing prioritizes a vacant bedroom mount")
	feet.erase("room"); feet.erase("garage")
	check(s.nearest(Vector3.ZERO,feet,"garage").is_empty(),"no phantom camera goal once the last seat is full")
	check(w.interaction.automatic("D4-02",Rules.find_task(c.model.data,"cameras")),"camera coverage is a production automatic outcome")
	check(w.interaction.primary("five_camera_console").is_empty(),"console has no registration primary")
	check(not "[ E ]" in s.hint("five_camera_console"),"console hint removes installation registration")
	w.interaction.tick(.1)
	check(not done() and w.effects==0,"inventory alone cannot complete camera coverage")
	install_all()
	check(c.model.data.supplies.camera==0,"real installation spends exactly three units")
	check(s.guard("cameras").is_empty(),"installed fixture housings and calibrated optics satisfy production guard")
	var housing=c.cameras.yard; c.cameras.erase("yard"); w.interaction.tick(.1)
	check(not done() and w.effects==0,"saved device entry without runtime housing cannot complete")
	c.cameras.yard=housing; housing.position+=Vector3.ONE; w.interaction.tick(.1)
	check(not done(),"device outside physical mount cannot complete")
	housing.position=c.targets.camera_yard.position
	var lens=c.optical_views.yard.get_node("OpticalCamera"); lens.rotate_y(PI); w.interaction.tick(.1)
	check(not done(),"lens facing away from coverage cannot complete")
	lens.look_at(s.SITES.yard[1]); lens.position+=Vector3.RIGHT; w.interaction.tick(.1)
	check(not done(),"detached live lens cannot complete")
	lens.position=housing.position; lens.look_at(s.SITES.yard[1])
	c.model.data.cameras.yard.online=false; w.interaction.tick(.1)
	check(not done(),"offline individual device cannot complete")
	c.model.data.cameras.yard.online=true; c.model.data.five_day.done.erase("pickup"); w.commit(); w.interaction.tick(.1)
	check(not done() and w.effects==0,"actual Rules prerequisite rejects unreceived equipment")
	c.model.data.five_day.done.pickup=true; w.commit(); c.game.authority=false; w.interaction.tick(.1)
	check(not done(),"client cannot submit automatic coverage")
	c.game.authority=true
	for prop in ["downed","hidden","traversing"]:
		p.set(prop,true); w.interaction.tick(.1); check(not done(),prop+" player cannot submit outcome"); p.set(prop,false)
	c.game.players[2]=p; c.model.data.supplies.camera=2; w.commit(); w.interaction.tick(.1)
	check(not done(),"new occupied bedroom must have its own actual camera")
	p.position=c.targets.camera_room1.position; s.install(1,"room1"); rebuild("room1"); p.position=Vector3(100,100,100); w.commit()
	w.interaction.tick(.1)
	check(not done() and c.model.data.supplies.camera==1,"a pair must mount the street lens too; bedroom coverage alone fails")
	p.position=c.targets.camera_post.position; s.install(1,"post"); rebuild("post"); p.position=Vector3(100,100,100); w.commit()
	var before=w.commits; w.interaction.tick(.1)
	check(done() and w.effects==1 and w.commits==before+1,"last actual mount naturally commits once from away from console")
	check(c.model.wallet_actor.is_empty(),"automatic completion releases wallet scope")
	w.interaction.tick(.1)
	w.finish_task("D4-02","cameras",{"id":1,"online":[1,2],"station":"indoor_camera","token":c.member_tokens[1]})
	check(w.effects==1 and w.commits==before+1,"repeated ticks and legacy registration cannot repeat completion")
	c.game.players[3]=p; s.tick(.1)
	check(not done() and not c.model.data.five_day.done.has("pickup"),"late required bedroom reopens coverage and pickup")
	check(c.model.data.five_day.world.preparation.supplement==1,"late join reserves exactly missing device")
	c.model.data.five_day.done.pickup=true; c.model.data.five_day.world.preparation.stock_received=true; c.model.data.supplies.camera=1
	p.position=c.targets.camera_room2.position; s.install(1,"room2"); rebuild("room2"); p.position=Vector3(100,100,100); w.commit(); w.interaction.tick(.1)
	check(done() and w.effects==2,"late actual installation naturally recompletes once")
	reset_fixture(); install_all(); c.model.data.power=0; w.commit(); w.interaction.tick(.1)
	check(done() and not Household.cameras_online(c.model.data),"blackout does not deadlock installation before backup prerequisite")
	check(not s.guard("power").is_empty(),"missing portable charged power remains rejected")
	c.model.data.five_day.items.portable_power=true; c.model.data.five_day.branches.backup_charged=true
	# Use a real aimed supply instead of relying on the pre-inventory task shortcut.
	p.game=c.game; p.inventory.equipped="portable_power"
	w.preparation.reserve.c=c
	preload("res://scripts/campaign/physical_items.gd").bag(c.model.data,c.member_tokens[1]).portable_power=1
	c.model.data.physical_items.members["1"]=c.member_tokens[1]
	var supply=Area3D.new(); root.add_child(supply); supply.collision_layer=4
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); supply.add_child(shape)
	supply.position=p.position+Vector3(0,1.64,-1.3)
	c.targets.pantry=supply; await physics_frame; await physics_frame
	w.finish_task("D4-02","power",{"id":1,"online":[1],"station":"pantry","token":c.member_tokens[1]})
	check(c.model.data.five_day.done.has("power") and Household.cameras_online(c.model.data),"production power outcome connects actual finite backup")
	check(not s.guard("cache").is_empty(),"backup alone cannot bypass real feed observations")
	for key in s.required():
		s.viewed(1,"start",key)
		for i in 6: c.model.data.total_time+=.25; s.viewed(1,"watch",key)
	check(s.guard("cache").is_empty(),"production timed feed observations satisfy surveillance coverage")
	c.model.data.cameras.yard.online=false
	check(not s.guard("cache").is_empty(),"previously viewed but now offline individual camera still blocks cache")
	c.model.data.cameras.yard.online=true; c.model.data.five_day.world.preparation.backup_seconds=0
	check(not s.guard("cache").is_empty(),"exhausted backup remains a real refusal")
	reset_fixture(); install_all(); w.interaction.tick(.1)
	c.game.players[2]=p; s.tick(.1)
	var order=c.model.data.five_day.local_order
	var prep=c.model.data.five_day.world.preparation
	check(prep.supplement==2 and order.camera_count==5,"second resident reserves their bedroom plus one street lens")
	c.game.players[3]=p; s.tick(.1)
	check(prep.supplement==3 and order.camera_count==6,"a second late arrival grows the same parcel")
	c.game.players.erase(3); s.tick(.1)
	check(prep.supplement==2,"a smaller roster only needs two cameras again")
	c.game.players.erase(2); s.tick(.1); w.commit(); w.interaction.tick(.1)
	check(not prep.has("supplement") and order.status=="received" and c.model.data.five_day.done.has("pickup") and done(),"departure cancels a surplus parcel and restores real coverage")
	c.game.players[2]=p
	var physical=c.model.data.get("physical_items",{})
	physical.ground={"1":{"item":"camera","region":"home"}}
	c.model.data.physical_items=physical
	c.model.data.supplies.camera=1
	s.tick(.1)
	check(not prep.has("supplement") and not done(),"a dropped camera stays in circulation but never counts as a fitted lens")
	reset_fixture(); install_all()
	for key in c.model.data.cameras:
		c.model.data.cameras[key].erase("installed_at"); c.model.data.cameras[key].erase("yaw")
	check(c.model.valid(c.model.data),"old camera entries without optional metadata remain valid")
	var path="user://qa-camera-install-outcome.json"; var loaded=State.new()
	check(c.model.save_game(path) and loaded.load_game(path),"real JSON save and load accepts legacy camera entries")
	c.model.data=loaded.data; clear_optics(); w.commit(); w.interaction.tick(.1)
	check(not done(),"loaded entries wait for runtime camera reconstruction")
	for key in s.required(): rebuild(key)
	w.interaction.tick(.1)
	check(done() and w.effects==1,"restored legacy camera scene naturally completes without new save fields")
	check(c.model.valid(c.model.data),"completed automatic outcome passes production validator")
	clear_optics(); p.free()
	for node in c.targets.values(): node.free()
	print("CAMERA_INSTALL_OUTCOME ",checks," checks ",failures.size()," failures; injected geometry, no rendered-world claim")
	quit(0 if failures.is_empty() else 1)

extends SceneTree
## Actual Chapter.aim and Reach over native physics, without main-map or E claims.
const Chapter=preload("res://scripts/campaign/chapter_director.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
class Game extends RefCounted:
	var players={}
	var local_player
	var campaign
class Player extends CharacterBody3D:
	var camera=Camera3D.new()
	var peer_id=1
	var inventory={"equipped":"none","bag_open":false}
	var monitor=false
	var local=true
	var game
	var yaw=0.0
	var pitch=0.0
	var crouching=false
	var downed=false
	var hidden=false
	var captured=false
	var traversing=false
	func _init():
		collision_layer=0; add_child(camera); camera.position=Vector3(0,1.64,0)
var c
var p
var stage
var checks=0
var failures=[]
var observations=[]
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label)
	print("CARE_STOCK_RAY ","PASS " if ok else "FAIL ",label)
func area(key: String,at: Vector3,size: Vector3=Vector3(.45,.42,.22)):
	var node=Area3D.new(); node.collision_layer=4; node.collision_mask=0; node.position=at; node.set_meta("campaign_target",key)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=size; node.add_child(shape); stage.add_child(node); c.targets[key]=node
	return node
func solid(at: Vector3,key: String=""):
	var node=StaticBody3D.new(); node.position=at; node.collision_layer=1
	if not key.is_empty(): node.set_meta("campaign_target",key); c.targets[key]=node
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.45,.42,.12); node.add_child(shape); stage.add_child(node)
func reset(event: String="D5-07"):
	for node in stage.get_children(): node.free()
	c.targets={}; c.public={"stage":"home","five_day":{"version":Rules.VERSION,"event":event,"world":{}}}
	p.camera.rotation=Vector3.ZERO
	await physics_frame; await physics_frame
func expect(label: String,expected: String,first: String):
	await physics_frame; await physics_frame
	var q=PhysicsRayQueryParameters3D.create(p.camera.global_position,p.camera.global_position-p.camera.global_basis.z*c.Reach.RANGE,13); q.collide_with_areas=true; q.exclude=[p.get_rid()]
	var hit=p.get_world_3d().direct_space_state.intersect_ray(q)
	var raw=str(hit.collider.get_meta("campaign_target","solid")) if not hit.is_empty() else ""
	var selected=c.aim()
	var forward=-p.camera.global_basis.z
	p.yaw=atan2(-forward.x,-forward.z); p.pitch=atan2(forward.y,Vector2(forward.x,forward.z).length())
	observations.append({"label":label,"raw":raw,"selected":selected,"expected":expected})
	check(raw==first,label+" raw first hit")
	check(selected==expected,label+" production selection")
	for key in c.targets:
		if key=="five_lower_stock" and expected!=key: continue # The original broad panel can still receive its own direct request.
		if key.begins_with("five_"): check(Physical.aimed(p,c.targets[key],4.6)==(expected==key),label+" authoritative physical ray: "+key)
func solid_partner():
	var other=Player.new()
	other.local=false; other.peer_id=2; other.collision_layer=2
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new()
	other.add_child(shape); stage.add_child(other)
	other.position=Vector3(0,1.5,-1)
	return other

func run():
	stage=Node3D.new(); root.add_child(stage); p=Player.new(); root.add_child(p); p.position.y=-.14
	var chapter_source=Chapter
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--care-ray-source="): chapter_source=load(arg.trim_prefix("--care-ray-source="))
	c=chapter_source.new(); c.game=Game.new(); c.game.local_player=p; c.game.campaign=c; p.game=c.game; c.five_day.c=c
	for key in ["five_care_kit","five_care_dressing","five_care_water","five_care_dirty"]:
		await reset(); area("five_lower_stock",Vector3(0,1.5,-1)); area(key,Vector3(0,1.5,-1.3),Vector3(.17,.18,.17))
		await expect("active direct "+key,key,"five_lower_stock")
	for event in ["D5-07","E-01"]:
		await reset(event); area("bath",Vector3(0,1.5,-.35)); area("five_lower_stock",Vector3(0,1.5,-.7)); area("five_evac_cargo",Vector3(0,1.5,-1))
		await expect(event+" case on the back of the shelf","five_evac_cargo" if event=="E-01" else "five_lower_stock","bath")
	await reset("E-01"); area("five_lower_stock",Vector3(0,1.5,-.7)); solid(Vector3(0,1.5,-1)); area("five_evac_cargo",Vector3(0,1.5,-1.4))
	await expect("covered case leaves the reserve accessible","five_lower_stock","five_lower_stock")
	await reset(); area("five_lower_stock",Vector3(0,1.05,-1.5)); var kit=area("five_care_kit",Vector3(0,.79617065,-1.5),Vector3(.17,.18,.17)); p.camera.look_at(kit.global_position)
	await expect("authored stock and kit overlap","five_care_kit","five_lower_stock")
	await reset(); area("five_lower_stock",Vector3(0,1.5,-1))
	await expect("empty reserve keeps panel","five_lower_stock","five_lower_stock")
	await reset(); area("five_lower_stock",Vector3(0,1.5,-1)); area("five_unrelated",Vector3(0,1.5,-1.3))
	await expect("reserve does not prefer unrelated story prop","five_lower_stock","five_lower_stock")
	await reset(); area("five_lower_stock",Vector3(0,1.5,-1)); solid(Vector3(0,1.5,-1.3)); var blocked=area("five_care_kit",Vector3(0,1.5,-1.6))
	await expect("solid behind reserve blocks supply","five_lower_stock","five_lower_stock"); check(not c.Reach.accessible(p,blocked),"solid remains authoritative Reach blocker")
	await reset(); solid(Vector3(0,1.5,-.5)); area("five_lower_stock",Vector3(0,1.5,-1)); area("five_care_kit",Vector3(0,1.5,-1.3))
	await expect("solid in front blocks all selection","","solid")
	await reset(); area("five_lower_stock",Vector3(0,1.5,-1)); var distant=area("five_care_kit",Vector3(0,1.5,-6))
	await expect("supply beyond range keeps reserve","five_lower_stock","five_lower_stock"); check(not c.Reach.accessible(p,distant),"distant supply fails authoritative Reach")
	for event in ["D5-06","D4-02"]:
		await reset(event); area("five_lower_stock",Vector3(0,1.5,-1)); area("five_care_kit",Vector3(0,1.5,-1.3))
		await expect("no reserve penetration in "+event,"five_lower_stock","five_lower_stock")
	await reset(); c.public.five_day.version=0; area("five_lower_stock",Vector3(0,1.5,-1)); area("five_care_kit",Vector3(0,1.5,-1.3))
	await expect("disabled five-day keeps reserve","five_lower_stock","five_lower_stock")
	for key in ["five_care_kit","five_care_dressing","five_care_water","five_care_dirty"]:
		await reset(); area("bath",Vector3(0,1.5,-.5)); area("pipe",Vector3(0,1.5,-1)); area("five_lower_stock",Vector3(0,1.5,-1.5)); area(key,Vector3(0,1.5,-2),Vector3(.17,.18,.17))
		await expect("three broad layers to "+key,key,"bath")
	await reset(); area("bath",Vector3(0,1.5,-.5)); area("pipe",Vector3(0,1.5,-1)); area("five_lower_stock",Vector3(0,1.5,-1.5)); solid(Vector3(0,1.5,-2))
	await expect("three broad layers retain reserve behind solid","five_lower_stock","bath")
	await reset("D5-06"); area("bath",Vector3(0,1.5,-.5)); area("pipe",Vector3(0,1.5,-1)); area("five_original_prop",Vector3(0,1.5,-1.5))
	await expect("original bath pipe story preference","five_original_prop","bath")
	await reset("D5-06"); area("bath",Vector3(0,1.5,-.5)); area("pipe",Vector3(0,1.5,-1)); area("five_lower_stock",Vector3(0,1.5,-1.5)); area("five_care_kit",Vector3(0,1.5,-2))
	await expect("original bath pipe reserve preference outside care","five_lower_stock","bath")
	await reset(); solid(Vector3(0,1.5,-1),"five_lower_stock"); area("five_care_kit",Vector3(0,1.5,-1.3))
	await expect("named solid reserve is never excluded","five_lower_stock","five_lower_stock")
	await reset(); area("unrelated_area",Vector3(0,1.5,-.6)); var guarded=area("five_care_kit",Vector3(0,1.5,-1.3),Vector3(.17,.18,.17))
	await physics_frame; await physics_frame
	check(not Physical.aimed(p,guarded,4.6),"unrelated interaction area remains an authoritative blocker")
	await reset(); var direct=area("five_care_kit",Vector3(0,1.5,-1.3),Vector3(.17,.18,.17)); await physics_frame; await physics_frame
	p.yaw=0; p.pitch=0
	check(Physical.aimed(p,direct,4.6),"unobstructed exact supply ray still works")
	for field in ["downed","hidden","captured","traversing"]:
		p.set(field,true); check(not Physical.aimed(p,direct,4.6),"unavailable player cannot acquire supplies: "+field); p.set(field,false)
	check(not Physical.aimed(p,direct,.8),"short explicit range still rejects distant supply")
	await reset(); area("original_cabinet",Vector3(0,1.5,-.6)); var cabinet_prop=area("five_window_boards",Vector3(0,1.5,-1.3),Vector3(.17,.18,.17)); cabinet_prop.set_meta("cabinet_proxy","original_cabinet")
	await physics_frame; await physics_frame
	check(Physical.aimed(p,cabinet_prop,4.6),"original explicit cabinet proxy actually advances its physical ray")
	solid(Vector3(0,1.5,-.9)); await physics_frame; await physics_frame
	check(not Physical.aimed(p,cabinet_prop,4.6),"cabinet proxy never excludes its solid shelf or leaf")
	for key in ["five_medical_surface","five_medical_lamp","five_medical_card","five_medical_power","five_care_dirty"]:
		await reset(); area("bath",Vector3(0,1.5,-.5)); area("pipe",Vector3(0,1.5,-1)); area(key,Vector3(0,1.5,-1.5),Vector3(.17,.18,.17))
		await expect("original bath pipe layers to "+key,key,"bath")
		await reset(); area("bath",Vector3(0,1.5,-.5)); area("pipe",Vector3(0,1.5,-1)); solid(Vector3(0,1.5,-1.3)); var surface_blocked=area(key,Vector3(0,1.5,-1.6),Vector3(.17,.18,.17))
		await physics_frame; await physics_frame
		check(not Physical.aimed(p,surface_blocked,4.6),"solid still blocks original care destination: "+key)
	await reset(); area("five_lower_stock",Vector3(0,1.5,-.5)); var unrelated_surface=area("five_medical_surface",Vector3(0,1.5,-1.3),Vector3(.17,.18,.17)); await physics_frame; await physics_frame
	check(not Physical.aimed(p,unrelated_surface,4.6),"care reserve overlap exception does not extend to work surface")
	await reset()
	var partner=solid_partner()
	c.game.players={1:p,2:partner}
	c.public.physical_items={"members":{"1":"a","2":"b"},"bags":{"a":{"medical_card":1}}}
	await physics_frame;await physics_frame
	check(Physical.peer_target(c,p)==2 and Physical.give_target(c,p)==0,"empty hands do not steal the prompt or E")
	p.inventory.equipped="medical_card"
	check(Physical.give_target(c,p)==2,"a real carried item retains its teammate transfer")
	p.inventory.equipped="phone"
	check(Physical.give_target(c,p)==0,"personal phone cannot be offered")
	p.inventory.equipped="medical_card"
	c.public.five_day.injury={"actor":2}; c.public.five_day.done={"kit":true}
	check(Physical.treating(c,2,"five_patient") and not Physical.treating(c,2,"five_lower_stock"),"patient workspace has priority only on the patient")
	c.public.five_day.done.dress=true
	check(Physical.give_target(c,p)==0,"after dressing the original card cannot be given back to the patient to fill")
	c.public.five_day.injury={"actor":1}
	check(Physical.give_target(c,p)==2,"an uninjured helper can still receive the sheet")
	c.game.players.clear()
	var report={"status":"passed" if failures.is_empty() else "failed","checks":checks,"failures":failures,"observations":observations,"chapter_source":chapter_source.resource_path,"scope":"Native physics over production Chapter.aim, Physical.aimed and unchanged Reach; authored stock dimensions plus synthetic multi-layer areas, work destinations and explicit cabinet proxy. No main-map E, render or ENet proof. Direct reserve requests are valid even when HUD prefers the small supply."}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--care-ray-report="):
			var file=FileAccess.open(arg.trim_prefix("--care-ray-report="),FileAccess.WRITE); file.store_string(JSON.stringify(report,"\t")); file.close()
	print("CARE_STOCK_RAY_RESULT ",JSON.stringify(report)); p.game=null; c.game.campaign=null; c.free(); p.free(); stage.free(); quit(0 if failures.is_empty() else 1)

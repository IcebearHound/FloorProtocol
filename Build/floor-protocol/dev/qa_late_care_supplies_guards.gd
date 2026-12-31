extends SceneTree
## Small actual physics and host request fixture; no map/main scene or ENet.
const Care=preload("res://scripts/campaign/five_day_medical_care.gd")
const Supplies=preload("res://scripts/campaign/five_day_care_supplies.gd")
const Reach=preload("res://scripts/interaction_reach.gd")
var checks=0
var failures=0
class Avatar extends Node3D:
	var skeleton=null
	func play_action(_action,_duration): pass
class Player extends CharacterBody3D:
	var peer_id=1
	var local=true
	var yaw=0.0
	var target_yaw=0.0
	var pitch=-.30
	var crouching=false
	var downed=false
	var hidden=false
	var traversing=false
	var monitor=false
	var equipment=null
	var focus_blocked=false
	var light_on=true
	var flashlight=true
	var lamp=null
	var game
	var inventory=Bag.new()
	var captured=false
	var death_until=0.0
	var revive_target=0
	var hold_key=""
	var name_tag="同伴"
	var jump_consumed=false
	func consume_jump(): jump_consumed=true
	var avatar=Avatar.new()
	func _init(): add_child(avatar); collision_layer=0
	func effective_flashlight(): return light_on
	func in_convoy(): return false
	func carrying_cargo(): return false
class Bag extends RefCounted:
	var bag_open=false
	var equipped="flashlight"
	func available(_key,_p): return true
	func busy(_p): return false
class Effects extends RefCounted:
	var effects={}
class Game extends RefCounted:
	var players={}
	var local_player
	var campaign
	var authority=true
	var state={"elapsed":0.0}
class Model extends RefCounted:
	var data={}
class Context extends RefCounted:
	var active=true
	var enabled=true
	var nutrition_view=Effects.new()
	var game=Game.new()
	var model=Model.new()
	var public={}
	var member_tokens={}
	var targets={}
	var ORIGIN=Vector3.ZERO
	var Reach=preload("res://scripts/interaction_reach.gd")
	var messages=[]
	var five_day={"hold_event":""}
	func remember_member(_id: int,_persist: bool=true): pass
	func equip_owned_item(id: int,key: String):
		if preload("res://scripts/campaign/physical_items.gd").owned(model.data,id).has(key):
			game.players[id].inventory.equipped=key
	func send_message(_id,text): messages.append(text)
class World extends RefCounted:
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var c=Context.new()
	var preparation
	var care
	var commits=0
	var inputs={}
	func commit(): commits+=1
	func finish_task(_event,task,who):
		if care.guard(task,who.id).is_empty(): c.model.data.five_day.done[task]=true; care.effect(task,who)
	func request_context(_id,_station): return {"id":_id}
class Preparation extends RefCounted:
	var reserve=preload("res://scripts/campaign/five_day_reserve.gd").new()
func check(ok,label):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func _initialize(): call_deferred("run")
func supply_model(item: String) -> Node3D:
	match item:
		"medical_kit":return preload("res://scripts/campaign/field_clinic.gd").kit(.26)
		"dressing":return preload("res://scripts/campaign/field_clinic.gd").packet(.071)
		"water":return preload("res://scripts/campaign/spring_bottle.gd").make()
		_:return preload("res://scripts/campaign/five_day_assets.gd").instantiate("canvas")

func aim(care,p,key):
	var at=care.c.targets[care.supplies.pickup_target(key)].global_position-(p.global_position+Vector3.UP*1.64)
	p.yaw=atan2(-at.x,-at.z); p.pitch=atan2(at.y,Vector2(at.x,at.z).length())

func reach(care,p,key,pair: bool=false):
	aim(care,p,key)
	var held=care.supplies.carried(care.c.member_tokens[1])
	if not held.is_empty(): p.inventory.equipped=preload("res://scripts/campaign/physical_items.gd").CARE[held]
	care.supplies.request(p.peer_id,key,pair)

func check_lamp_relay():
	var w=World.new(); var care=Care.new(); w.care=care; care._world=weakref(w); care.c=w.c; care.supplies._care=weakref(care)
	w.preparation=Preparation.new(); w.preparation.reserve.c=w.c
	var a="lamp-owner".sha256_text(); var b="lamp-relief".sha256_text()
	var p=Player.new(); var q=Player.new(); q.peer_id=2
	w.c.game.players={1:p,2:q}; w.c.member_tokens={1:a,2:b}
	var s={"clean":true,"dirty_separated":true,"lamp_fixed":false,"light_seconds":0.0,"opened":true,"consumed":true,"record":{"token":b,"time":45,"part":"前臂","used":[],"treated":true},"comfort":true,"water_spent":true,"priority":"light","outside_voice":false,"rested":false,"guidance":"card","light_method":"handheld"}
	var reserve={"goods":{"battery":1},"gear":{},"radio_cell":true}
	var bags={a:{"flashlight":1},b:{"flashlight":1}}
	w.c.model=preload("res://scripts/campaign/campaign_state.gd").new()
	w.c.model.data={"supplies":{"flashlight":2},"physical_items":{"members":{"1":a,"2":b},"bags":bags},"five_day":{"event":"D5-07","done":{"surface":true,"light":true},"world":{"medical_care":s,"reserve":reserve}}}
	var stock=w.c.model.data.supplies
	care.request(1,"fix_light"); care.request(1,"fix_light"); care.request(2,"take_light")
	check(s.lamp_fixed and s.mounted_flashlight.token==a and stock.flashlight==1 and bags[a].flashlight==0 and p.inventory.equipped=="none" and reserve.goods.battery==1,"duplicate fixation and a different owner cannot detach the mounted torch")
	s.light_seconds=47.5
	care.request(1,"take_light"); care.request(1,"take_light")
	check(not s.lamp_fixed and stock.flashlight==2 and bags[a].flashlight==1 and Care.valid(s),"only one original goes back on explicit retrieval, keeping old detached saves valid")
	w.c.game.players.erase(1); w.c.member_tokens.erase(1)
	care.request(2,"fix_light")
	check(s.mounted_flashlight.token==b and s.lamp_fixed and s.light_seconds==1200. and bags[b].flashlight==0 and bags[a].flashlight==1 and stock.flashlight==1 and reserve.goods.battery==1 and care.rest.missing(s).is_empty(),"a second real torch can satisfy mandatory watch lighting after the first owner leaves")
	s.light_seconds=123.
	s=JSON.parse_string(JSON.stringify(s))
	w.c.model.data.five_day.world.medical_care=s
	check(Care.valid(s),"the active and returned cell clocks survive a JSON round trip")
	var invalid=s.duplicate(true); invalid.returned_cells[a]=-1
	check(not Care.valid(invalid),"a saved detached clock cannot be negative")
	care.request(2,"take_light")
	w.c.game.players[7]=p; w.c.member_tokens[7]=a; p.peer_id=7
	p.inventory.equipped="flashlight"; p.flashlight=true
	care.request(7,"fix_light")
	check(s.lamp_fixed and s.light_seconds==47.5 and s.returned_cells[b]==123. and bags[a].flashlight==0 and bags[b].flashlight==1,"a reconnected owner gets their remaining time, not a fresh or borrowed cell")
	care.request(7,"take_light")
	w.c.game.players.erase(7); w.c.member_tokens.erase(7)
	q.light_on=false
	care.request(2,"fix_light"); care.request(2,"fix_light"); care.request(2,"take_light")
	check(s.lamp_fixed and not s.has("mounted_flashlight") and reserve.goods.battery==0 and reserve.radio_cell and Care.valid(s) and care.rest.missing(s).is_empty(),"one spare cell lights the watch after a return; it is not a detachable personal torch")
	check(not care.return_mounted_flashlight() and stock.flashlight==2 and bags[a].flashlight==1 and bags[b].flashlight==1,"ending the watch cannot return any extra torches")
	p.free(); q.free()

func check_dressing_relay(w,care):
	var c=w.c; var f=c.model.data.five_day
	var former=c.member_tokens[2]; var relief="other-dresser".sha256_text()
	var helper=Player.new(); helper.peer_id=3; root.add_child(helper); helper.position=Vector3(-.15,0,1.2)
	c.game.players[3]=helper; c.member_tokens[3]=relief
	c.model.data.stage="home"; f.version=w.Rules.VERSION; f.done.kit=true
	var held={"actor":2,"progress":2.25,"station":"injured_player","released":false,"token":former}
	f.holds={"dress":held}
	var who={"id":3,"task":"dress","held":true,"station":"injured_player","token":relief,"online":[1,2,3]}
	w.inputs[2]={"task":"dress"}
	care.update_wound(0.)
	check(not held.released and w.inputs.has(2) and not w.Rules.start_hold(c.model,"D5-07","dress",who).ok,"a live original dresser retains exclusive work")
	c.member_tokens[2]="replacement-on-same-peer".sha256_text()
	care.request(2,"handoff")
	check(not held.released and w.inputs.has(2),"a reused peer number cannot offer the old helper's bandage")
	care.update_wound(0.)
	check(held.released and not w.inputs.has(2) and held.progress==2.25 and held.token==former,"a reused number releases the stale pulse, not the work")
	# Also cover a new request arriving before the first wound tick.
	held.released=false; w.inputs[2]={"task":"dress"}
	check(care.guard("dress",3).is_empty() and w.Rules.start_hold(c.model,"D5-07","dress",who).ok and not w.inputs.has(2) and held.actor==3 and held.token==relief and held.progress==2.25,"another helper can take over immediately with the full wrap intact")
	w.Rules.hold_tick(c.model,.25,{3:who})
	w.inputs[3]={"task":"dress"}; care.request(3,"handoff")
	check(held.released and not w.inputs.has(3) and held.progress==2.5,"the new helper can progress and explicitly hand off")
	held.released=false; held.erase("token")
	care.update_wound(0.)
	check(held.released and held.progress==2.5,"an unbound legacy wrap is available without guessing an owner")
	f.holds.clear(); c.member_tokens[2]=former; c.member_tokens.erase(3); c.game.players.erase(3); helper.free()

func run():
	check_lamp_relay()
	var w=World.new(); var care=Care.new(); w.care=care; care._world=weakref(w); care.c=w.c; care.surface=Vector3(0,1,0); care.supplies._care=weakref(care)
	var token="patient".sha256_text(); var helper="helper".sha256_text()
	var s={"clean":false,"dirty_separated":false,"lamp_fixed":false,"light_seconds":0.0,"opened":false,"consumed":false,"record":{},"comfort":false,"water_spent":false,"priority":"","outside_voice":false,"rested":false,"guidance":"card"}
	w.c.model.data={"supplies":{"water":1,"battery":1},"physical_items":{"members":{"1":token},"bags":{token:{"water":1}}},"five_day":{"event":"D5-07","failed":false,"branches":{},"done":{},"items":{"medical_kit":true},"injury":{"token":token,"time":45,"part":"前臂"},"world":{"medical_care":s,"reserve":{"goods":{},"gear":{"medical_kit":true}}}}}
	w.c.public=w.c.model.data
	w.preparation=Preparation.new(); w.preparation.reserve.c=w.c
	var p=Player.new(); root.add_child(p); p.position=Vector3(0,0,1.2); w.c.game.players[1]=p; w.c.member_tokens[1]=token; w.c.game.local_player=p
	p.game=w.c.game; w.c.game.campaign=w.c
	for key in Supplies.KEYS.values()+["five_medical_surface","five_care_dirty"]:
		var area=Area3D.new(); root.add_child(area); area.position=Vector3((w.c.targets.size()-2.5)*.28,1,0); area.collision_layer=4; w.c.targets[key]=area
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.15,.15,.15); area.add_child(shape)
	await physics_frame; await physics_frame
	w.c.model.data.physical_items.bags[token].medical_kit=1
	w.c.model.data.members={token:{"personal_inventory":{"equipped":"medical_kit"}}}
	w.preparation.reserve.state().gear.erase("medical_kit")
	p.inventory.equipped="medical_kit"
	care.supplies.prepare()
	check(p.inventory.equipped=="none" and w.c.model.data.members[token].personal_inventory.equipped=="none" and not w.c.model.data.physical_items.bags[token].has("medical_kit") and w.preparation.reserve.state().gear.medical_kit,"the one kit carried into care moves onto the reserve lid and leaves both live and saved hands")
	var ledger=w.c.model.data.physical_items
	var dropped={"item":"medical_kit","region":"home","at":[0.,0.,1.]}
	var other={"item":"medical_card","region":"home","at":[1.,0.,1.]}
	ledger.ground_serial=2; ledger.ground={"1":other,"2":dropped}; ledger.bags[token].medical_kit=0
	w.preparation.reserve.state().gear.erase("medical_kit")
	care.supplies.prepare(); care.supplies.prepare()
	check(ledger.ground=={"1":other} and ledger.ground_serial==3 and ledger.bags[token].medical_kit==0 and w.preparation.reserve.state().gear.medical_kit,"a withdrawn and dropped case moves to the lid once, invalidating its old pickup without moving the card")
	check(Care.valid(s) and Supplies.valid(s.supplies),"fresh care layout valid and old semantic state retained")
	check(s.supplies.values().all(func(row):return row.mode=="stock") and not care.supplies.ready(),"fresh kit and dressing stay at real stock until picked up")
	check(not care.guard("surface",1).is_empty(),"one shelf action cannot claim pollution already separated")
	reach(care,p,"five_care_canvas")
	check(s.supplies.dirty_canvas.mode=="held" and s.supplies.dirty_canvas.holder==token,"actual host reach request takes original canvas with patient token")
	reach(care,p,"five_medical_surface")
	check(not s.dirty_separated and s.supplies.dirty_canvas.mode=="held" and not w.c.model.data.five_day.done.has("surface"),"wrong clean destination rejects canvas without damage or fake completion")
	reach(care,p,"five_care_dirty")
	check(s.dirty_separated and s.clean and s.supplies.dirty_canvas.mode=="dirty" and w.c.model.data.five_day.done.surface,"actual dirty placement completes surface outcome without extra confirmation")
	reach(care,p,"five_care_kit",true)
	check(s.supplies.medical_kit.holder==token and s.supplies.dressing.mode=="clipped" and Supplies.valid(s.supplies),"take both as one carried case, with only one holder")
	ledger.ground_serial=4; ledger.ground["4"]=dropped
	care.supplies.prepare()
	check(ledger.ground=={"1":other} and ledger.ground_serial==5 and not w.preparation.reserve.state().gear.medical_kit and s.supplies.medical_kit.holder==token and s.supplies.dressing.mode=="clipped","an older duplicated ground record cannot refill the lid or displace a held bedside case")
	var orphan=s.supplies.duplicate(true); orphan.medical_kit={"mode":"stock","holder":""}
	check(not Supplies.valid(orphan),"clipped dressing requires the original case in hand")
	reach(care,p,"five_care_dirty")
	check(s.supplies.dressing.mode=="clipped" and not care.supplies.ready(),"dirty bin cannot detach the clean packet")
	w.c.member_tokens.erase(1); care.supplies.tick()
	check(w.preparation.reserve.state().gear.medical_kit and Supplies.together(s.supplies) and Supplies.valid(s.supplies),"disconnect returns both original objects to their slots")
	w.c.member_tokens[1]=token
	reach(care,p,"five_care_kit",true); reach(care,p,"five_care_kit")
	check(w.preparation.reserve.state().gear.medical_kit and Supplies.together(s.supplies) and care.supplies.carried(token).is_empty(),"putting the case back also releases the clipped dressing")
	reach(care,p,"five_care_kit")
	reach(care,p,"five_medical_surface")
	check(s.supplies.medical_kit.mode=="clean" and not care.supplies.ready(),"original kit on clean surface alone does not invent sealed dressing")
	reach(care,p,"five_care_dressing")
	reach(care,p,"five_care_dirty")
	check(s.supplies.dressing.mode=="held","wrong dirty destination keeps sealed material in original hand")
	reach(care,p,"five_medical_surface")
	check(care.supplies.ready() and s.supplies.dressing.mode=="clean","individual sealed dressing placement readies original kit without spending it")
	var bottles=w.c.model.data.supplies.water
	reach(care,p,"five_care_water"); reach(care,p,"five_care_water")
	check(s.supplies.water.mode=="stock" and not s.water_reserved and w.c.model.data.supplies.water==bottles and w.c.model.data.physical_items.bags[token].water==1,"putting an unused personal bottle back cancels the reservation")
	reach(care,p,"five_care_water"); reach(care,p,"five_medical_surface")
	check(s.supplies.water.mode=="clean" and w.c.model.data.supplies.water==bottles-1 and care.supplies.water_count(w.c.model.data)==bottles,"physical water placement conserves original counted bottle")
	reach(care,p,"five_care_water"); w.c.member_tokens.erase(1); care.supplies.tick()
	check(s.supplies.water.mode=="stock" and s.supplies.water.holder.is_empty(),"lost original holder returns one item to retrievable stock")
	w.c.member_tokens[1]=token
	var invalid=s.supplies.duplicate(true); invalid.medical_kit={"mode":"held","holder":token}; invalid.dressing={"mode":"held","holder":token}
	check(not Supplies.valid(invalid),"one original identity cannot hold two medical objects")
	invalid=s.supplies.duplicate(true); invalid.dressing.mode="dirty"
	check(not Supplies.valid(invalid),"clean sealed supplies cannot be saved as contamination placement")
	var old=s.duplicate(true); old.erase("supplies"); old.clean=true; old.dirty_separated=true; old.opened=true; old.lamp_fixed=true
	check(Care.valid(old),"pre-patch opened fixed-light care save remains accepted")
	check(not care.ready_light(),"solo torch does not count as a separate light holder")
	p.light_on=false
	var light=Player.new(); light.peer_id=2; root.add_child(light); light.position=Vector3(.15,0,1.2); w.c.game.players[2]=light; w.c.member_tokens[2]=helper
	await physics_frame; await physics_frame
	check(care.lamp_holder(1)==2 and care.ready_light(1),"actual second player's held torch cone and unobstructed ray illuminate shelf")
	check(not care.ready_light(2),"caregiver's own torch does not substitute for the other occupied hand")
	light.light_on=false
	check(not care.ready_light(1),"actual torch off pauses companion illumination")
	light.light_on=true; light.yaw=PI
	check(not care.ready_light(1),"turning actual torch away pauses illumination")
	light.yaw=0
	light.local=false; light.yaw=PI; light.target_yaw=0
	check(care.ready_light(1),"remote torch uses actual replicated target yaw rather than stale local yaw")
	light.target_yaw=PI
	check(not care.ready_light(1),"remote replicated turn away pauses caregiver light")
	light.target_yaw=0
	var wall=StaticBody3D.new(); root.add_child(wall); wall.position=Vector3(.2,1.2,.6); wall.collision_layer=1
	var box=CollisionShape3D.new(); box.shape=BoxShape3D.new(); box.shape.size=Vector3(.8,1,.16); wall.add_child(box)
	await physics_frame; await physics_frame
	check(not care.ready_light(1),"actual intervening collision blocks handheld illumination")
	wall.queue_free(); await physics_frame; await physics_frame
	var battery=w.c.model.data.supplies.battery; care.effect("light",{"id":1}); w.c.model.data.five_day.done.light=true
	check(s.get("light_method","")=="handheld" and not s.lamp_fixed and w.c.model.data.supplies.battery==battery,"companion illumination leaves fixed-lamp battery and radio cell untouched")
	check(care.guard("kit",1).is_empty(),"real placed sealed kit opens with actual companion-held beam")
	care.effect("kit",{"id":1})
	check(s.opened and Care.valid(s),"saved opened kit with handheld lighting remains valid")
	light.light_on=false
	check(not care.guard("dress",1).is_empty(),"unfinished original treatment pauses when actual helper beam stops")
	care.request(1,"fix_light")
	check(s.lamp_fixed and s.light_seconds==1200 and w.c.model.data.supplies.battery==battery-1 and care.ready_light(1),"ordinary lamp fixation restores solo-ready light and spends original battery once")
	care.request(1,"fix_light")
	check(w.c.model.data.supplies.battery==battery-1,"repeat fixation cannot spend second battery")
	check(not care.guard("dress",1).is_empty() and care.guard("dress",2).is_empty(),"lit and supplied: only the teammate may dress a multiplayer wound")
	w.c.game.players.erase(2)
	check(care.guard("dress",1).is_empty(),"sole remaining patient can finish the wound")
	w.c.game.players[2]=light
	check_dressing_relay(w,care)
	check(Care.beam_geometry(Vector3(0,1,1),Vector3.FORWARD,Vector3(0,1,0)) and not Care.beam_geometry(Vector3(0,1,4),Vector3.FORWARD,Vector3(0,1,0)),"care beam respects actual bedside distance")
	for item in Supplies.KEYS:
		var object=supply_model(item); root.add_child(object); care.models[item]=object; care.supplies.resting_bases[item]=object.basis
		care.supplies.homes[item]=Vector3(-1,1,0); care.supplies.clean_points[item]=Vector3(1,1,0)
	var original_kit=care.models.medical_kit
	care.supplies.visuals()
	check(original_kit.get_node("LowerHinge").rotation.x>.95,"both latches and the lid follow the opened state")
	check(care.models.medical_kit==original_kit and original_kit.visible and original_kit.position==care.supplies.clean_points.medical_kit,"production visuals keep same existing kit object on actual clean position")
	check(w.c.targets.five_care_kit.collision_layer==0 and w.c.targets.five_care_dressing.collision_layer==0,"placed item rays no longer intercept ordinary clean-shelf opening action")
	p.inventory.equipped="care_kit"; s.supplies.medical_kit={"mode":"held","holder":token}; care.supplies.visuals()
	check(original_kit.global_position.distance_to(care.supplies.hand(p))<.001,"production pickup visuals carry original object at actual player's hand")
	var held=preload("res://scripts/held_item_state.gd").new()
	check(held.desired(p)=="none","carrying original medical object lowers existing torch equipment instead of showing two objects in one hand")
	reach(care,p,"five_medical_surface")
	check(s.supplies.medical_kit.mode=="clean" and p.inventory.equipped=="none","placing medical object frees the hand for another item")
	p.inventory.equipped="flashlight"
	check(held.desired(p)=="flashlight","previous torch is visible when selected after putting down the kit")
	s.supplies.medical_kit={"mode":"clean","holder":""}; w.c.model.data.five_day.event="D4-04"; original_kit.show(); care.supplies.visuals()
	check(original_kit.get_node("LowerHinge").rotation.x==0,"reset the lid on leaving care")
	check(original_kit.visible and original_kit.position==care.supplies.homes.medical_kit and not care.models.dressing.visible,"outside D5-07 original reserve kit remains under reserve visibility and returns home")
	original_kit.hide(); care.supplies.visuals()
	check(not original_kit.visible and not w.c.targets.five_care_kit.collision_layer,"idle care cannot re-show the case or leave a pickup ray")
	w.c.model.data.five_day.event="D5-07"; s.opened=true; care.supplies.visuals()
	check(original_kit.get_node("LowerHinge").rotation.x>.95 and original_kit.position==care.supplies.clean_points.medical_kit,"the same case resumes on the clean shelf")
	s.opened=false; care.supplies.visuals()
	check(original_kit.get_node("LowerHinge").rotation.x==0,"an interrupted opening rewinds immediately")
	for object in care.models.values(): object.queue_free()
	for node in w.c.targets.values(): node.queue_free()
	p.queue_free(); light.queue_free()
	w.c.game.campaign=null; p.game=null
	print("LATE_CARE_SUPPLIES_GUARDS ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)

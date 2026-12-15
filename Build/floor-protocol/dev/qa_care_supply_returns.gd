extends "res://dev/qa_late_care_supplies_guards.gd"
## Original medical request dispatcher, real Reach/colliders and save/load.
## Small surrogate shelf, real carry props only; no main/map, rendering or audio playback.
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Campaign=preload("res://scripts/campaign/campaign_state.gd")
const StoryRules=preload("res://scripts/campaign/five_day_rules.gd")
func mesh_ids_for(objects: Array) -> Array:
	var ids=[]
	for model in objects:
		for part in model.find_children("*","MeshInstance3D",true,false):
			ids.append(part.mesh.get_instance_id())
	return ids

func move(care,peer: int,command: String):
	aim(care,care.c.game.players[peer],command.trim_prefix("move:"))
	care.request(peer,command)

func run():
	var w=World.new(); var care=Care.new(); w.care=care; care._world=weakref(w); care.c=w.c; care.surface=Vector3(0,1,0); care.supplies._care=weakref(care)
	var token="review-patient".sha256_text(); var helpers=["helper1".sha256_text(),"helper2".sha256_text()]
	w.c.model=Campaign.new(); w.c.model.begin_five_day(81531); StoryRules.enter(w.c.model,"D5-07")
	w.c.model.data.supplies.flashlight=1
	var s={"clean":false,"dirty_separated":false,"lamp_fixed":false,"light_seconds":0.0,"opened":false,"consumed":false,"record":{},"comfort":false,"water_spent":false,"priority":"","outside_voice":false,"rested":false,"guidance":"card"}
	w.c.model.data.five_day.world={"medical_care":s,"reserve":{"goods":{"water":2,"battery":1},"gear":{"medical_kit":true},"radio_cell":true}}
	w.c.model.data.five_day.injury={"actor":1,"token":token,"time":45.0,"part":"前臂","used":[],"treated":false}; w.c.model.data.five_day.items.medical_kit=true
	w.c.public=w.c.model.public_view(); w.preparation=Preparation.new(); w.preparation.reserve.c=w.c
	var p=Player.new(); root.add_child(p); p.position=Vector3(0,0,1.2); w.c.game.players[1]=p; w.c.member_tokens[1]=token; w.c.game.local_player=p
	p.game=w.c.game; w.c.game.campaign=w.c
	Physical.reconcile(w.c,1)
	var objects=[]; var index=0
	for item in Supplies.KEYS:
		var model=supply_model(item); root.add_child(model); care.supplies.resting_bases[item]=model.basis; model.position=Vector3((index-1.5)*.4,1,0); index+=1; care.models[item]=model; objects.append(model)
		care.supplies.homes[item]=model.position; care.supplies.clean_points[item]=Vector3((index-1.5)*.15,1,-.25)
		var area=Area3D.new(); root.add_child(area); area.position=model.position+Vector3.UP*.1; area.collision_layer=4; w.c.targets[Supplies.KEYS[item]]=area
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.15,.15,.15); area.add_child(shape)
	for key in ["five_medical_surface","five_care_dirty"]:
		var area=Area3D.new(); root.add_child(area); area.position=Vector3(.32 if key=="five_medical_surface" else -.32,1.36,-.4); area.collision_layer=4; w.c.targets[key]=area
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.15,.15,.15); area.add_child(shape)
	care.supplies.ensure(); await physics_frame; await physics_frame
	var stock_bytes=JSON.stringify(w.c.model.data.supplies); var reserve_bytes=JSON.stringify(w.c.model.data.five_day.world.reserve); var item_bytes=JSON.stringify(w.c.model.data.five_day.items)
	var mesh_ids=mesh_ids_for(objects); check(mesh_ids.size()>objects.size(),"exercise the actual articulated kit, packet and bottle"); var object_ids=objects.map(func(model):return model.get_instance_id())
	for first in ["medical_kit","dressing","water"]:
		s.clean=false; s.dirty_separated=false; s.erase("supplies"); care.supplies.ensure(); w.c.model.data.five_day.done={}
		move(care,1,"move:"+Supplies.KEYS[first]); w.c.public=w.c.model.public_view(); care.supplies.visuals()
		check(care.supplies.carried(token)==first,"single ordinary request can mis-pick "+first)
		var anchor=w.c.targets[Supplies.KEYS[first]]
		check(anchor.collision_layer==4 and anchor.position.is_equal_approx(care.supplies.homes[first]+Vector3.UP*.1) and care.models[first].global_position.distance_to(care.supplies.hand(p))<.001,"held object stays in hand while fixed original stock anchor remains selectable: "+first)
		check(care.supplies.hint(Supplies.KEYS[first]).contains("放回"),"same ordinary E at original stock advertises return: "+first)
		move(care,1,"move:five_medical_surface")
		check(care.supplies.carried(token)==first and not s.clean,"dirty clean-surface destination still rejects without losing object: "+first)
		p.position=Vector3(10,0,10); await physics_frame; move(care,1,"move:"+Supplies.KEYS[first])
		check(care.supplies.carried(token)==first,"return rejects outside original anchor Reach: "+first)
		p.position=Vector3(0,0,1.2); await physics_frame
		var wall=StaticBody3D.new(); root.add_child(wall); wall.position=Vector3(0,1.2,.6); wall.collision_layer=1
		var wall_shape=CollisionShape3D.new(); wall.add_child(wall_shape); wall_shape.shape=BoxShape3D.new(); wall_shape.shape.size=Vector3(1.8,1.5,.15)
		await physics_frame; await physics_frame; move(care,1,"move:"+Supplies.KEYS[first])
		check(care.supplies.carried(token)==first,"actual collider blocks original-anchor return Reach: "+first)
		wall.free(); await physics_frame; await physics_frame
		move(care,1,"move:"+Supplies.KEYS[first]); w.c.public=w.c.model.public_view(); care.supplies.visuals()
		check(care.supplies.carried(token).is_empty() and s.supplies[first].mode=="stock" and s.supplies[first].holder.is_empty() and care.models[first].position.is_equal_approx(care.supplies.homes[first]),"same E returns mis-picked object to original physical stock: "+first)
		move(care,1,"move:five_care_canvas"); move(care,1,"move:five_care_dirty")
		check(s.clean and s.dirty_separated and w.c.model.data.five_day.done.has("surface"),"single player clears dirty canvas after ordinary return: "+first)
	check(JSON.stringify(w.c.model.data.supplies)==stock_bytes and JSON.stringify(w.c.model.data.five_day.world.reserve)==reserve_bytes and JSON.stringify(w.c.model.data.five_day.items)==item_bytes,"single mis-pick/return cycles preserve inventory, reserve and story equipment bytes")
	# All three players can make the same ordering mistake without a free hand.
	s.clean=false; s.dirty_separated=false; s.erase("supplies"); care.supplies.ensure(); w.c.model.data.five_day.done={}
	for i in 2:
		var helper=Player.new(); root.add_child(helper); helper.peer_id=i+2; helper.position=Vector3(.15*(i+1),0,1.2); helper.game=w.c.game; w.c.game.players[i+2]=helper; w.c.member_tokens[i+2]=helpers[i]
	Physical.reconcile(w.c,1)
	await physics_frame; await physics_frame
	for i in 3: move(care,i+1,"move:"+Supplies.KEYS[["medical_kit","dressing","water"][i]])
	check(care.supplies.state().values().filter(func(row):return row.mode=="held").size()==3,"three real players can all mis-pick sealed supplies before cleaning")
	move(care,2,"move:five_care_kit")
	check(s.supplies.medical_kit.holder==token and s.supplies.dressing.holder==helpers[0],"helper cannot return another original holder's item")
	move(care,1,"move:five_care_kit"); move(care,1,"move:five_care_canvas"); move(care,1,"move:five_care_dirty")
	move(care,2,"move:five_medical_surface"); move(care,3,"move:five_medical_surface")
	move(care,1,"move:five_care_kit"); move(care,1,"move:five_medical_surface")
	check(s.clean and s.dirty_separated and care.supplies.ready() and s.supplies.water.mode=="clean","one same-key return frees hand and all three players recover original placement workflow")
	# The water on the clean surface is reserved, unlike a mis-pick. Put
	# that exact unopened bottle back before constructing the older save.
	check(s.water_reserved and w.preparation.reserve.state().goods.water==1,"placement reserves one bottle, not a free copy")
	care.supplies.return_unused_water()
	check(not s.water_reserved and w.preparation.reserve.state().goods.water==2 and not w.preparation.reserve.state().gear.medical_kit,"the staged bottle returns before rewinding")
	# Simulate an actual pre-fix saved held item with untouched semantic state.
	s.clean=false; s.dirty_separated=false; s.erase("supplies"); care.supplies.ensure(); w.c.model.data.five_day.done={}
	move(care,1,"move:five_care_kit")
	var restored=Campaign.new(); var save_path="user://qa-care-supply-return.json"; var saved=w.c.model.save_game(save_path); var loaded=restored.load_game(save_path)
	check(saved and loaded and restored.data.five_day.world.medical_care.supplies.medical_kit.holder==token,"actual old-shaped held-supply save/load preserves original holder and object")
	if loaded:
		w.c.model=restored; Physical.reconcile(w.c,1); s=restored.data.five_day.world.medical_care; w.c.public=restored.public_view(); care.supplies.visuals(); move(care,1,"move:five_care_kit")
		check(s.supplies.medical_kit.mode=="stock" and s.supplies.medical_kit.holder.is_empty(),"loaded pre-fix held item returns by same E at original fixed anchor")
		move(care,1,"move:five_care_canvas"); move(care,1,"move:five_care_dirty")
		check(s.clean and s.dirty_separated,"loaded former soft-lock resumes original dirty-canvas task")
	check(JSON.stringify(w.c.model.data.supplies)==stock_bytes and JSON.stringify(w.c.model.data.five_day.world.reserve)==reserve_bytes and JSON.stringify(w.c.model.data.five_day.items)==item_bytes,"multiplayer and save/restore recovery preserve inventory/reserve/equipment bytes")
	check(objects.map(func(model):return model.get_instance_id())==object_ids and mesh_ids_for(objects)==mesh_ids,"return reuses every original prop and mesh identity without replacement")
	for player in w.c.game.players.values(): player.game=null; player.free()
	w.c.game.players={}; w.c.game.local_player=null; w.c.game.campaign=null
	for target in w.c.targets.values(): target.free()
	for object in objects: object.free()
	print("CARE_SUPPLY_RETURNS ",checks," checks ",failures," failures; tiny production request/physics/save only; render/full-map/ENet unverified")
	quit(0 if failures==0 else 1)

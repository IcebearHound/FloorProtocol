extends Node
var game
var c
var p
var checks=[]
var failures=[]
var out="res://qa/v088-foundation"
func _ready(): call_deferred("run")
func check(ok: bool,title: String):
	checks.append({"name":title,"passed":ok})
	if not ok: failures.append(title)
	print("NEIGHBORHOOD_QA ",ok," ",title)
func settle():
	await get_tree().physics_frame; await get_tree().physics_frame
func use(station: String,action: String,value: String,at: Vector3):
	p.position=c.ORIGIN+at; c.perform(1,action,value,station)
func shot(title: String):
	if DisplayServer.get_name()=="headless": return
	await get_tree().create_timer(.3).timeout; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(title+".png"))
func run():
	DirAccess.make_dir_recursive_absolute(out)
	game.campaign.model.save_path="user://qa-neighborhood-v088.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false)
	await settle()
	check(c.environment.background_mode==Environment.BG_SKY,"live camera uses Godot Skies")
	check(not c.map.has_node("NeighborhoodGrass"),"no procedural grass cards on roads or paving")
	check(not c.map.has_node("DebugJacob"),"Jacob absent from normal campaign spawn")
	for key in ["home_door","bedroom_door","bath_door"]:
		var pivot=c.map.get_node(key); var at=c.targets[key].global_position; at.y=0
		p.position=at+Vector3(0,0,-1); c.model.data.flags[key+"_open"]=false; c.public=c.model.public_view(); pivot.rotation.y=0; await settle()
		c.door_action(1,key); c.update_doors(2)
		check(c.model.flag(key+"_open"),key+" opens")
		p.position=at; await settle(); c.door_action(1,key); c.update_doors(2)
		check(not c.model.flag(key+"_open") and absf(pivot.rotation.y)<.01,key+" closes through occupancy without stopping")
	var key="npc_302"; p.position=c.targets[key].global_position+Vector3(0,-1,-1); await settle()
	c.door_action(1,key); check(not c.model.flag(key+"_open"),"neighbor door locked without invitation and key")
	c.model.data.flags[key+"_invited"]=true; c.door_action(1,key); check(not c.model.flag(key+"_open"),"invitation alone cannot unlock")
	c.model.data.flags.erase(key+"_invited"); c.model.data.flags[key+"_key"]=true; c.door_action(1,key); check(not c.model.flag(key+"_open"),"key alone cannot unlock")
	c.model.data.flags[key+"_invited"]=true; c.door_action(1,key); check(c.model.flag(key+"_open"),"matching invitation and key unlock")
	c.model.data.flags[key+"_open"]=false; c.public=c.model.public_view(); c.update_doors(2)
	var courier_at=c.targets.parcel_desk.global_position-c.ORIGIN-Vector3(0,1.15,0)
	use("parcel_desk","home_parcel","",courier_at); check(c.model.data.cargo.is_empty(),"parcel cannot be taken before verification")
	use("parcel_desk","home_manifest","",courier_at)
	use("parcel_desk","home_parcel","",courier_at); check(c.Household.carrying(c.public,1),"actual courier station gives cargo")
	p.position=c.ORIGIN+courier_at; c.perform(1,"home_drop","","")
	check(not c.model.data.home_tasks.get("parcel_done",false) and c.model.data.cargo.get("holder",-1)==0,"drop at courier leaves pickup, no delivery reward")
	c.perform(1,"home_pickup","","errand_cargo"); check(c.Household.carrying(c.public,1),"dropped cargo can be picked up without menu")
	var funds=c.model.data.funds; var food=c.model.data.supplies.food
	p.position=c.ORIGIN+Vector3(-4.75,0,8.6); await settle(); c.perform(1,"home_drop","","")
	check(c.model.data.home_tasks.get("parcel_done",false) and c.model.data.cargo.is_empty(),"drop at 302 completes parcel")
	check(c.model.data.funds==funds+3 and c.model.data.supplies.food==food+1,"302 pays money and food once")
	c.perform(1,"home_drop","",""); c.perform(1,"home_delivery","","door_302")
	check(c.model.data.funds==funds+3 and c.model.data.supplies.food==food+1,"repeated E cannot duplicate reward")
	check(c.model.data.get("dialogue_log",[]).size()>=2,"courier and recipient dialogue recorded")
	use("fridge","fridge","open",Vector3(-1,0,-5.9)); use("fridge","fridge","store",Vector3(-1,0,-5.9))
	check(c.public.flags.get("fridge_food",0)==1,"fridge stores real food")
	c.handbook.open("fridge"); check(c.panel.visible and c.modal_key=="handbook","fridge uses item grid notebook")
	await shot("fridge-grid"); c.close_panel()
	use("fridge","fridge","take",Vector3(-1,0,-5.9)); check(c.public.supplies.food==food+1,"fridge transfer conserves food")
	use("fridge","fridge","store",Vector3(5,0,2)); check(c.public.flags.fridge_food==0,"remote inventory cannot access fridge")
	use("phone","observe","witness",Vector3(-1,0,2.5)); c.open_panel("phone")
	check(not c.panel.visible and c.actions.talking=="phone","phone opens subtitle conversation without panel")
	c.message("已接通社区值守台。请核对今天的到访时间。"); await shot("telephone"); c.actions.finish()
	p.position=c.ORIGIN+Vector3(-3,0,7.3); c.actions.begin("neighbor_0"); c.request("talk","0","neighbor_0")
	check(is_instance_valid(c.actions.camera) and c.actions.camera.current and not c.panel.visible,"face to face uses real world camera")
	await shot("conversation"); c.actions.finish()
	check(p.camera.current and not game.ui_block,"ending conversation restores player view")
	for station in ["pantry","bed","parcel_desk","door_302","portable_radio","diagram_home","power_home","camera_living"]:
		var choices=c.actions.collect(station,true)
		check(not c.panel.visible and choices.size()>0 and (choices.size()<=c.actions.KEYS.size() or c.actions.conversation(station) or "更多操作" in c.actions.hints(station)),station+" accessible from field keys or choices")
	c.handbook.open("terminal"); check(not c.public.flags.get("terminal_unlocked",false),"portable terminal initially locked")
	c.close_panel(); use("camera_living","install","living",Vector3(4,0,3.8)); check(c.public.flags.get("terminal_unlocked",false),"installing camera unlocks terminal")
	c.handbook.open("map"); await shot("map"); c.close_panel()
	c.handbook.open("dialogue"); await shot("dialogue-log"); c.close_panel()
	c.close_panel(); c.model.data.health=60; c.public=c.model.public_view()
	var available_food=c.public.supplies.food
	c.perform(1,"use_item","food",""); check(c.public.health==72 and c.public.supplies.food==available_food-1,"hotbar use consumes and restores actual supply")
	c.model.data.health=100; c.public=c.model.public_view(); c.perform(1,"use_item","food",""); check(c.public.supplies.food==available_food-1,"full health does not waste food")
	c.developer_tools.open(); c.developer_tools.act("fly"); c.developer_tools.act("noclip"); c.developer_tools.act("speed"); c.developer_tools.act("third")
	check(p.dev_flying and p.dev_noclip and p.dev_speed==2 and p.dev_third_person,"developer toggles enable flight noclip speed and third person")
	c.developer_tools.act("jacob"); check(c.map.has_node("DebugJacob") and c.map.get_node("DebugJacob").get_meta("debug_only",false),"only debug action spawns actual Jacob asset")
	c.close_panel(); p.camera.look_at(c.map.get_node("DebugJacob").global_position+Vector3.UP*1.3); await shot("jacob-debug")
	c.developer_tools.act("jacob"); check(not c.map.has_node("DebugJacob"),"debug Jacob can be removed")
	c.developer_tools.reset(); c.close_panel()
	check(not p.dev_flying and not p.dev_noclip and p.dev_speed==1 and not p.dev_third_person,"developer settings reset when leaving")
	var saved=c.model.data.get("dialogue_log",[]).duplicate(true); c.model.save_game(); var restored=c.State.new()
	var loaded=restored.load_game(c.model.save_path)
	check(loaded and JSON.stringify(restored.data.get("dialogue_log",[]))==JSON.stringify(saved),"dialogues survive save/load")
	var corrupt=c.model.data.duplicate(true); corrupt.dialogue_log=[{"text":17}]; check(not c.model.valid(corrupt),"malformed dialogue save rejected")
	p.position=c.ORIGIN+Vector3(19,-6.4,22); p.camera.position=Vector3(0,1.64,0); p.camera.look_at(c.ORIGIN+Vector3(4,2,8)); c.tick(.01); await shot("street-sky")
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failed":failures,"details":checks},"  "))
	print("NEIGHBORHOOD_QA_RESULT ",JSON.stringify({"checks":checks.size(),"failed":failures}))
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)

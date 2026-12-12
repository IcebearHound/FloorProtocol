extends Node
var game
var c
var p
var checks=[]
var failures=[]
var output="res://qa/v087-home"
func _ready(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"name":label,"passed":ok})
	if not ok: failures.append(label)
	print("HOME_QA ",ok," ",label)
func settle():
	await get_tree().physics_frame; await get_tree().physics_frame
func walk(to: Vector3,label: String):
	var end=c.ORIGIN+to; var network_ok=true; var start=p.position
	for frame in range(1100):
		await get_tree().physics_frame
		var d=end-p.position; d.y=0
		if d.length()<.12: break
		var dt=p.get_physics_process_delta_time(); var before=p.position
		p.velocity=d.normalized()*minf(2.5,d.length()/dt); p.velocity.y=-.5 if p.is_on_floor() else -4.5
		p.try_step(dt); p.move_and_slide()
		if frame%6==0 and not p.motion_guard.accept(p,before,p.position,dt,5.6,float(frame)*dt): network_ok=false
	check(Vector2(p.position.x,p.position.z).distance_to(Vector2(end.x,end.z))<.2 and absf(p.position.y-end.y)<.25,label+" capsule reaches destination "+str(p.position-c.ORIGIN))
	check(network_ok,label+" server validates collision movement")
	if p.position.distance_to(start)<.15: print("STUCK ",label)
func use(station: String,action: String,value: String,at: Vector3):
	p.position=c.ORIGIN+at; c.perform(1,action,value,station)
func shot(name: String,at: Vector3,look: Vector3):
	if DisplayServer.get_name()=="headless": return
	p.position=c.ORIGIN+at; p.camera.global_position=p.position+Vector3(0,1.64,0); p.camera.look_at(c.ORIGIN+look)
	await get_tree().create_timer(.3).timeout; await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(name+".png"))
func run():
	if OS.has_environment("FLOOR_PROTOCOL_QA_DIR"): output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output)
	game.campaign.model.save_path="user://qa-home-v087.json"; game.start_campaign(); c=game.campaign; p=game.local_player; p.set_physics_process(false)
	await settle()
	check(c.targets.size()==95,"85 authored and resident targets including wardrobe, lift and all neighbor doors")
	check(c.map.get_meta("housing_slots",0)==1 and c.map.get_meta("neighbor_apartments",0)==30,"one player home and thirty actual neighbor apartments")
	for block in ["BlockA","BlockB"]:
		var n=c.map.get_node("ResidentialShells/"+block)
		check(n.get_meta("floor_count")==4,block+" four storeys")
		check(n.find_children("Floor*Homes","Node3D",false,false).size()==(3 if block=="BlockA" else 4),block+" non-player floors each contain four homes")
	for key in c.door_keys():
		if key.begins_with("npc_"): c.model.data.flags[key+"_invited"]=true; c.model.data.flags[key+"_key"]=true
		var pivot=c.door_pivot(key); var center=c.targets[key].global_position-c.ORIGIN-Vector3(0,1.2,0)
		for side in [-1,1]:
			c.model.data.flags[key+"_open"]=false; pivot.rotation.y=0; c.public=c.model.public_view()
			p.position=c.ORIGIN+center+Vector3(0,0,side*1.3); await settle()
			c.door_action(1,key); c.update_doors(2); await settle()
			check(c.model.flag(key+"_open") and signf(pivot.rotation.y)==side,key+" opens away from side "+str(side))
			check(not p.test_move(p.global_transform,Vector3(0,0,-side*2.6)),key+" open passage side "+str(side))
			p.position=c.ORIGIN+center; await settle()
			c.model.data.flags[key+"_open"]=false; c.public=c.model.public_view(); c.update_doors(2)
			check(absf(pivot.rotation.y)<.01,key+" closes regardless of player occupancy")
		c.model.data.flags[key+"_open"]=true; c.model.data.flags[key+"_angle"]=PI*.52; p.position=c.ORIGIN+Vector3(-3,0,3.5); c.public=c.model.public_view(); c.update_doors(2)
	# Q is the only entry to visitor selection; E continues operating the door.
	c.model.data.flags.home_door_open=false; c.map.get_node("home_door").rotation.y=0; c.public=c.model.public_view()
	p.position=c.ORIGIN+Vector3(0,0,4.9); p.camera.look_at(c.ORIGIN+Vector3(0,1.4,6)); await settle()
	check(c.near_peephole() and c.aim()=="home_door","door and peephole coexist at one position")
	p.position=c.ORIGIN+Vector3(0,0,5.35); p.velocity=Vector3(0,0,2); c.push_clock=0; await settle(); c.tick(.16)
	check(c.model.flag("home_door_open"),"walking into an unlocked door pushes it open")
	c.model.data.stage="bathroom"; c.model.data.flags.bath_door_open=false; c.public=c.model.public_view(); p.position=c.ORIGIN+Vector3(5,0,-2.8); c.door_action(1,"bath_door",true)
	check(not c.model.flag("bath_door_open"),"push cannot bypass the refuge lock")
	c.model.data.stage="home"; p.velocity=Vector3.ZERO
	c.model.data.flags.home_door_open=true; c.public=c.model.public_view(); c.update_doors(2)
	for at in [Vector3(-4.5,0,-6),Vector3(-5.9,0,-4.8),Vector3(-7.3,0,-5.5)]:
		p.position=c.ORIGIN+at; p.camera.look_at(c.ORIGIN+Vector3(-5.9,.6,-6.3)); await settle(); check(c.aim()=="bed","whole bed reachable from "+str(at))
	var initial=c.model.data.supplies.food
	use("fridge","fridge","open",Vector3(-1.0,0,-5.9))
	use("fridge","fridge","store",Vector3(-1.0,0,-5.9))
	check(c.model.data.flags.get("fridge_food",0)==1 and c.model.data.supplies.food==initial-1,"store transfers one actual food")
	use("fridge","fridge","take",Vector3(-1.0,0,-5.9)); use("fridge","fridge","take",Vector3(-1.0,0,-5.9))
	check(c.model.data.supplies.food==initial,"empty fridge cannot duplicate food")
	use("fridge","fridge","store",Vector3(4,0,3)); check(c.model.data.supplies.food==initial,"remote refrigerator transaction denied")
	use("portable_radio","radio","pickup",Vector3(-5.5,0,4.4))
	check(c.Domestic.radio_location(c.public)=="packed","living room radio picked up")
	use("pipe","radio","place",Vector3(3.4,0,-4.5))
	check(c.Domestic.radio_location(c.public)=="bathroom","radio deployed to bathroom")
	c.model.save_game(); var reload=c.State.new(); check(reload.load_game(c.model.save_path) and reload.data.flags.radio_location=="bathroom" and reload.data.flags.fridge_food==0 and reload.data.flags.fridge_open,"domestic devices survive save round trip")
	check(not c.permitted("radio","pickup","fridge"),"cross-station domestic request denied")
	p.stamina=p.MAX_STAMINA; p.update_stamina(9,true); check(p.stamina==0 and p.sprint_exhausted,"extended sprint exhausts at zero")
	p.update_stamina(2,false); check(p.stamina>0 and p.sprint_exhausted,"empty sprint has a recovery interval")
	p.update_stamina(1,false); check(p.stamina<p.MAX_STAMINA and not p.sprint_exhausted,"sprint re-arms at the marked reserve before full recovery")
	p.update_stamina(5,false); check(p.stamina==p.MAX_STAMINA and not p.sprint_exhausted,"full recovery rearms held sprint")
	# Low risers use the same real capsule and movement guard as gameplay.
	c.paused=true
	var curb=StaticBody3D.new(); game.add_child(curb); curb.position=c.ORIGIN+Vector3(3,.10,3)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(1,.2,1); curb.add_child(shape)
	p.position=c.ORIGIN+Vector3(3,0,1.8); await settle(); await walk(Vector3(3,.2,3),"20 cm obstacle without jump")
	curb.queue_free(); await settle()
	var obstacle=StaticBody3D.new(); game.add_child(obstacle); obstacle.position=c.ORIGIN+Vector3(3,.35,3)
	var wall_shape=CollisionShape3D.new(); wall_shape.shape=BoxShape3D.new(); wall_shape.shape.size=Vector3(1,.7,1); obstacle.add_child(wall_shape)
	p.position=c.ORIGIN+Vector3(3,0,2.2); p.velocity=Vector3(0,-.5,2); p.move_and_slide(); await settle()
	check(not p.try_step(1.0/60),"70 cm obstacle cannot be stepped through")
	obstacle.queue_free(); await settle()
	# Ground to fourth floor and back, with actual enclosed two-flight stairs.
	p.position=c.ORIGIN+Vector3(6.5,0,8); await settle()
	var route=[Vector3(12.4,0,8.7),Vector3(12.4,-1.6,15.35),Vector3(9.6,-1.6,15.35),Vector3(9.6,-3.2,8.7),Vector3(12.4,-3.2,8.7),Vector3(12.4,-4.8,15.35),Vector3(9.6,-4.8,15.35),Vector3(9.6,-6.4,8.7),Vector3(17,-6.4,8.55),Vector3(17,-6.4,21),Vector3(17,-6.4,23.5),Vector3(-18,-6.4,23.5),Vector3(-18,-6.55,28),Vector3(-18,-6.4,32),Vector3(10,-6.4,34),Vector3(10,-6.4,40),Vector3(13,-6.4,41)]
	for i in range(route.size()): await walk(route[i],"internal stair and courier route "+str(i))
	p.position=c.ORIGIN+Vector3(9.6,0,8.7); await settle()
	for at in [Vector3(9.6,1.6,15.35),Vector3(12.4,1.6,15.35),Vector3(12.4,3.2,8.7)]: await walk(at,"fourth floor "+str(at))
	check(c.residential_space.contains(c,p.position),"fourth floor lies within authoritative bounds")
	p.position=c.ORIGIN+Vector3(-14.4,-6.4,-11.3); await settle()
	for at in [Vector3(-14.4,-4.8,-4.65),Vector3(-11.6,-4.8,-4.65),Vector3(-11.6,-3.2,-11.3)]: await walk(at,"block B stairs "+str(at))
	c.paused=false
	use("power_block_b","block_power","toggle",Vector3(-11,-6.4,-12.8))
	check(c.model.data.flags.get("block_b_off",false),"second building has independent working distribution box")
	await shot("living",Vector3(-3,0,4.5),Vector3(-1,1,-.5))
	await shot("bedroom",Vector3(-4.2,0,-3.2),Vector3(-5.5,.8,-6.2))
	await shot("stairs",Vector3(11,0,8.6),Vector3(11,1,14))
	use("camera_living","install","living",Vector3(4,0,3.8)); c.update_cameras()
	check(c.cameras.has("living") and c.cameras.living.get_child_count()>0,"new CCTV assembled resource instantiated")
	check(not c.map.get_node("CCTVBase_living").visible,"installed assembly replaces empty socket")
	if DisplayServer.get_name()!="headless":
		c.open_panel("monitor"); await get_tree().create_timer(1.2).timeout; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output.path_join("monitor.png")); c.close_panel()
		p.position=c.ORIGIN+Vector3(0,0,4.9); c.open_panel("visitor"); await get_tree().create_timer(.3).timeout; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output.path_join("peephole.png")); c.close_panel()
	var report={"checks":checks.size(),"failed":failures,"passed":failures.is_empty(),"details":checks}
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	print("HOME_QA_RESULT ",JSON.stringify({"checks":checks.size(),"failed":failures}))
	game.return_menu(); await settle(); get_tree().quit(0 if failures.is_empty() else 1)

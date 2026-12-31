extends "res://dev/qa_hallway_hud.gd"
## Run with an isolated user directory and FLOOR_PROTOCOL_QA_DIR.
## Use the actual A02 porch, live counters, player camera and physics.
const Physical=preload("res://scripts/campaign/physical_items.gd")

func point_from(at: Vector3,point: Vector3):
	p.global_position=at
	p.camera.global_position=at+Vector3.UP*1.64
	p.camera.look_at(point)
	var dir3=-p.camera.global_basis.z
	p.yaw=atan2(-dir3.x,-dir3.z); p.pitch=asin(dir3.y)

func look(at: Vector3,point: Vector3,key: String):
	point_from(at,point)
	var chosen=c.aim()
	print("FOCUS ",key," -> ",chosen," layer=",c.targets[key].collision_layer)
	check(chosen==key and c.presentation_aim()==key,"HUD and input resolve "+key)
	check(Physical.aimed(p,c.targets[key]),"physical handoff accepts "+key)

func clearance(box: Node3D,key: String):
	var shell=box.get_node("SealedCarton")
	var bounds=shell.global_transform*shell.get_aabb()
	var probe=PhysicsShapeQueryParameters3D.new()
	probe.shape=BoxShape3D.new()
	probe.shape.size=bounds.size-Vector3.UP*.01
	probe.transform=Transform3D(Basis.IDENTITY,bounds.get_center()+Vector3.UP*.005)
	probe.collision_mask=9
	var space=box.get_world_3d().direct_space_state
	check(space.intersect_shape(probe).is_empty(),key+" sides clear of walls")
	for x in [bounds.position.x,bounds.end.x]:
		for z in [bounds.position.z,bounds.end.z]:
			var foot=Vector3(x,bounds.position.y,z)
			var ray=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.03,foot-Vector3.UP*.03,9)
			var hit=space.intersect_ray(ray)
			check(not hit.is_empty() and hit.normal.y>.98 and absf(hit.position.y-foot.y)<.012,key+" corner rests on the slab")
	check(c.Reach.first_box(c.targets[key]).shape.size.x>=bounds.size.x,key+" full width covered")
	check(c.Reach.nearest(c.targets[key],box.global_position).is_equal_approx(box.global_position),key+" target follows the box")

func dispenser_distance():
	var key="water_HouseA_0"
	var tap=c.targets[key]
	var near_at=tap.get_parent().to_global(tap.get_meta("approach"))
	var n=c.Nutrition.state(c.model.data,p.peer_id)
	var original=n.hydration
	n.hydration=60.
	c.public=c.model.public_view()
	point_from(near_at,tap.global_position)
	c.update_interaction_prompt()
	check(c.aim()==key and c.icon_hints.tap.get("drink",false) and c.icon_hints.tap.get("fill",false),"E and Q available beside the dispenser")
	var away=near_at-tap.global_position
	away.y=0.
	point_from(near_at+away.normalized()*1.5,tap.global_position)
	c.update_interaction_prompt()
	check(c.aim()!=key and c.presentation_aim()!=key and c.icon_hints.tap.is_empty(),"stepping back clears the dispenser even when aimed at the spout")
	var left=c.Nutrition.source(c.model.data,key).remaining
	for mode in ["drink","fill"]:
		c.perform(p.peer_id,"water_source",mode,key)
		check(c.Nutrition.source(c.model.data,key).remaining==left and not c.Nutrition.drawn(c.model.data,p.peer_id,key),"stale "+mode+" does not spend the daily portion")
	n.hydration=original
	c.public=c.model.public_view()

func ladder_covers():
	var w=c.five_day
	var u=w.underground
	w.Rules.enter(c.model,"D2-04")
	c.public=c.model.public_view()
	w.initialize_event()
	c.public=c.model.public_view()
	u.visuals()
	for shaft in ["H","N","P"]:
		var key="access_"+shaft+"_down"
		var lid=c.targets[key]
		point_from(lid.global_position+Vector3(0,-.65,1.2),lid.global_position)
		c.update_interaction_prompt()
		check(c.Reach.accessible(p,lid),key+" within mounting distance on the street")
		check(c.aim()!=key and c.presentation_aim()!=key and c.actions.hints(key).is_empty() and "梯道" not in c.prompt.text,key+" no ladder target or prompt during Zhou's call")
		c.access.request(p.peer_id,key)
		check(not p.traversing and c.access.shafts.is_empty(),key+" host rejects a stale request")
		check(c.targets["access_"+shaft+"_up"].collision_layer!=0,shaft+" underground return is still active")
	var ladder=c.targets[u.DESCENT]
	check(ladder.collision_layer==0,"the bathroom is not an early shortcut")
	# A stale snapshot may still show an open route after the host has closed it.
	var f=c.public.five_day
	f.event="D5-05"
	f.world.false_platform={"opened":true}
	u.visuals()
	check(ladder.collision_layer!=0 and not u.access_reason(u.DESCENT).is_empty(),"replicated latch controls selection, host facts control admission")
	f.world.false_platform.opened=false
	u.visuals()
	check(ladder.collision_layer==0,"closing the hatch releases the ray")
	w.Rules.enter(c.model,"E-01")
	c.public=c.model.public_view()
	w.initialize_event()
	c.model.data.five_day.done={"radio":true,"observe":true,"open":true}
	c.public=c.model.public_view()
	u.visuals()
	point_from(w.approach("hatch"),c.targets.five_hatch.global_position)
	check("[ E ]" in c.actions.hints(u.DESCENT) and "[ E ]" in w.hint("five_hatch"),"cleared ladder and hatch both offer descent")
	c.access.request(p.peer_id,u.DESCENT)
	check(p.traversing and c.access.riders.has(p.peer_id),"host accepts the advertised ladder")
	c.access.finish(p.peer_id,true)
	c.public.five_day.event="E-02"
	c.public.five_day.done={}
	u.visuals()
	check("[ E ]" in w.hint("five_hatch"),"the hatch still leads to the station before departure")
	c.public.five_day.world.evacuation.departed=true
	u.visuals()
	check(ladder.collision_layer==0 and c.actions.hints(u.DESCENT).is_empty(),"departure removes the ladder again")

func drill():
	await create_timer(.35).timeout
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	dispenser_distance()
	var w=c.five_day; var visits=w.visitors; var orders=w.delivery
	var vis=c.Layout.home_point(c,"Visitor")
	var memory=c.home_lighting.memory
	if is_instance_valid(memory):
		p.global_position=c.Layout.house_node(c,"HouseA").to_global(Vector3(2.65,.51,1.474))
		p.camera.global_position=p.global_position+Vector3.UP*1.64
		p.camera.look_at(memory.second_hand.global_position)
		check(c.aim().is_empty(),"the clock face is still clear of the switch and telephone")
		p.camera.look_at(c.Reach.nearest(c.targets.home_light_living,p.camera.global_position))
		check(c.aim()=="home_light_living","the switch plate itself remains operable")
	c.public.five_day.world.delivery_placed=true
	visits.visuals()
	clearance(visits.delivery,"five_delivered_parcel")
	clearance(orders.parcel,orders.PACKAGE)
	clearance(orders.rush_box,orders.RUSH)
	check(visits.delivery.global_position.distance_to(orders.rush_box.global_position)>.62,"express and story cartons have separate footprints")
	var lens=Camera3D.new(); root.add_child(lens); lens.fov=105; lens.near=.04
	lens.global_transform=visits.peek.lens_transform()
	check(visits.peek.camera_visible(lens,p.peer_id),"waybill still visible from the actual peephole")
	lens.free()
	var desk=c.targets.diner_service
	var host=c.map.get_node(c.civic_view.SPEAKERS.diner_service)
	look(desk.get_parent().to_global(desk.get_meta("approach")),host.global_position+Vector3.UP*1.67,"diner_service")
	c.update_interaction_prompt()
	check("点餐" in c.prompt.text,"the vendor's face shows the order action")
	look(p.global_position,host.global_position+Vector3.UP*1.55+p.camera.global_basis.x*.52,"diner_service")
	c.update_interaction_prompt()
	check("点餐" in c.prompt.text,"the order prompt persists beside the vendor's shoulder")
	await tap(KEY_E)
	check(c.panel.visible and is_instance_valid(c.counter) and c.counter.station=="diner_service","E opens the same vendor")
	c.close_panel()
	var counter=c.targets.parcel_desk
	look(counter.get_parent().to_global(counter.get_meta("approach")),c.household_view.courier.global_position+Vector3.UP*1.63,"parcel_desk")
	var carton=visits.delivery
	# The presentation tick owns both layers. Supply the real appearance
	# conditions rather than forcing colliders on for a single frame.
	c.public.five_day.event="D2-01"
	c.public.five_day.world.delivery_placed=true
	orders.state(c.public).orders=[{"id":1,"number":"HY-EX-411-001","status":"express","express":true}]
	visits.visuals(); orders.visuals()
	await physics_frame; await physics_frame
	check(carton.is_visible_in_tree() and orders.rush_box.is_visible_in_tree(),"both live deliveries visible at once")
	var stand=vis+Vector3(0,-.1,2.1)
	look(stand,carton.global_position+Vector3(-.415,0,0),"five_delivered_parcel")
	look(stand,orders.rush_box.global_position,orders.RUSH)
	look(stand,orders.rush_box.global_position-Vector3.RIGHT*.56,orders.RUSH)
	if DisplayServer.get_name()!="headless":
		var cam=Camera3D.new(); root.add_child(cam); cam.current=true; cam.fov=67; cam.environment=p.camera.environment
		cam.global_position=vis+Vector3(-1.8,1.4,2.64)
		cam.look_at(vis+Vector3(0,.4,.9))
		for t in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp(dir.path_join("porch-clearance.webp"))
		cam.free()
	# A verified home delivery, with the courier already gone. Use the real
	# dispatch path, not a direct claim or a synthetic inventory increase.
	var before=int(c.model.data.supplies.get("battery",0))
	var ledger=orders.state(c.model.data)
	ledger.serial=1
	ledger.orders=[{"id":1,"number":"HY-EX-411-001","day":1,"delivery_day":2,"goods":{"battery":1},"paid":5,"status":"door","attempts":1}]
	ledger.visit={"order":1,"mimic":false,"examined":true,"checked":true,"event":"D2-02","box":"灰纸箱"}
	w.spawn_actor(orders.ACTOR,4,vis-c.ORIGIN,"left")
	c.public=c.model.public_view()
	visits.visuals(); orders.visuals()
	await physics_frame; await physics_frame
	look(stand,orders.parcel.global_position+Vector3(-.343,0,0),orders.PACKAGE)
	c.update_interaction_prompt()
	check("签收门边包裹" in c.prompt.text,"edge of the grey carton advertises signing")
	await key_event(KEY_E,true)
	for frame in 144: c.signatures.tick(c,1./60.)
	await key_event(KEY_E,false)
	c.signatures.tick(c,1./60.)
	check(ledger.orders[0].status=="claimed" and int(c.model.data.supplies.get("battery",0))==before+1,"E collects one verified order")
	ladder_covers()

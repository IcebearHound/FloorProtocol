extends "res://dev/qa_door_hunt.gd"
## Real map, doors and order ledger, with time and arrivals placed at the
## decision boundaries. The long uninterrupted waits run in qa_door_hunt.
func at_door():
	w.set_door("home_door",false)
	c.public=c.model.public_view()
	c.update_doors(2.)
	stand(w.approach("home_door"),PI)
	p.impact.release(); p.hurt_until=0.; p.health=100.
	await step(12)
	await face(c.targets.home_door.global_position)
	await face(c.targets.home_door.global_position)
	return check(c.aim()=="home_door","physical entrance handle in reach")

func prepare(event: String):
	var f=c.model.data.five_day
	for row in f.world.actors.values(): row.phase="left"
	w.Rules.enter(c.model,event)
	c.public=c.model.public_view()
	w.initialize_event()
	f.done.ask=true
	c.public=c.model.public_view()
	c.update_stage()
	await step(2)

func break_sight():
	var upper=c.wardrobe.cabinets.rig("cabinet_housea_upper")
	stand(upper.exit_position(),upper.view_yaw())
	p.impact.release()
	w.Hunt.tick(w,9.99)
	var hunt=c.model.data.five_day.world.door_hunts.get("home_door",{})
	if not check(hunt.get("mode","")=="corner" and hunt.seconds>=9.98,"a true floor and wall keep the target out of sight"): return
	w.Hunt.tick(w,.011)
	check(c.model.flag("home_door_open") and c.model.data.five_day.world.door_hunts.is_empty(),"no latch or return to handle required")

func story(event: String,keys: Array):
	await prepare(event)
	var rows=c.model.data.five_day.world.actors
	for i in keys.size():
		var key=keys[i]; var actor=w.actor_node(key,rows[key])
		actor.global_position=c.Layout.home_point(c,"Visitor")+Vector3((i-1)*.6,0,.1)
		rows[key].phase="waiting"
	if not await at_door(): return
	c.actions.begin("visitor")
	await step(2)
	check(c.actions.talking=="visitor" and w.visitors.peek.watching(p.peer_id),event+" non-waybill optical view counts")
	c.actions.finish(true)
	check(not w.visitors.peek.watching(p.peer_id),event+" leaving the real lens removes priority immediately")
	await face(c.targets.home_door.global_position)
	key(KEY_E)
	await step(3)
	var f=c.model.data.five_day
	if not check(p.health==75. and p.restrained() and f.done.has("open") and keys.all(func(k):return rows[k].chasing and rows[k].target==p.peer_id),event+" one bite for the whole encounter"): return
	check(keys.filter(func(k):return rows[k].has("tell")).size()==1,event+" only one attacker plays the admission cue")
	check(w.Hunt.replaces_objective(c.public,999) and w.Hunt.for_player(c.public,999).is_empty(),"no false door route or personal warning for a bystander")
	var copy=preload("res://scripts/campaign/campaign_state.gd").new()
	check(c.model.save_game() and copy.load_game(c.model.save_path) and copy.data.five_day.world.door_hunts.home_door.keys.size()==keys.size(),"active hunt survives a normal save and load")
	w.Hunt.begin(w,"home_door",keys)
	check(p.health==75.,"a repeated open decision cannot strike twice")
	break_sight()
	if event=="D1-03":
		check(f.event=="D1-04" and not rows.aunt.chasing and not f.branches.get("broken_window",false),"aunt advances to call without window damage")
	else:
		check(f.done.has("escape") and keys.all(func(k):return not rows[k].chasing and rows[k].phase=="leaving"),"all three withdraw and the shade remains playable")

func appointment(via: String):
	if not await at_door(): return
	var d=c.model.data; var f=d.five_day; var delivery=w.delivery; var s=delivery.state(d)
	var goods={"water":1}
	s.serial+=1
	var order={"id":s.serial,"number":"HY-EX-TEST-%03d"%s.serial,"day":1,"delivery_day":2,"goods":goods,"paid":delivery.total(goods),"tariff":2,"status":"station","attempts":0}
	s.orders.append(order)
	delivery.launch(c.model,order)
	s.visit.mimic=via!="real"
	var row=f.world.actors[delivery.ACTOR]; row.phase="waiting"
	var body=w.actor_node(delivery.ACTOR,row)
	body.global_position=c.Layout.home_point(c,"Visitor")+Vector3(0,0,.39)
	c.public=c.model.public_view()
	var funds=d.funds
	if via=="menu": c.request("five_delivery","admit","visitor")
	elif via=="ajar":
		w.set_door("home_door",true,p.peer_id); delivery.tick(.016)
	else: key(KEY_E)
	await step(2)
	if not check(c.model.flag("home_door_open"),"appointment "+via+" opens the front door"): return
	if via=="real":
		check(p.health==100 and not row.chasing and not p.restrained(),"the real delivery is harmless")
		return
	if not check(row.chasing and p.health==75 and row.target==p.peer_id,"false appointment "+via+" uses normal admission"): return
	break_sight()
	check(order.status=="station" and d.funds==funds and not row.chasing and delivery.valid(s),"a paid order returns once without a charge or grant")
	row.phase="left"; delivery.tick(.016)
	check(s.visit.is_empty(),"the appointment slot is released")

# These later scenes have their own scripts and no visitor menu. Exercise
# the same authoritative physical handle with a guard at the right post,
# not an automatic break-in. No chapter or alarm time passes between cases.
func guarded_handle(door: String,key_name: String,phase: String,post: Vector3):
	var d=c.model.data; var f=d.five_day; var front=key_name in w.refuge.ACTORS
	var rows=f.world.actors
	w.spawn_actor(key_name,0,post,phase)
	var row=rows[key_name]; row.room=0
	var body=w.actor_node(key_name,row); body.position=post
	p.impact.release(); p.health=100.; p.hurt_until=0.
	w.set_door(door,false)
	c.public=c.model.public_view()
	var at=c.targets[door].global_position
	at.y=c.ORIGIN.y+post.y
	stand(at,0.)
	w.Hunt.opened(w,"bath_door")
	if not check(not row.chasing and p.health==100.,"unrelated handle cannot summon "+key_name): return
	if front:
		var latch=w.refuge.state().doors[w.refuge.ACTORS[key_name]]
		latch.charge=1.
		c.door_action(p.peer_id,door)
		check(not c.model.flag(door+"_open") and not row.chasing,"bolted "+door+" refuses without a hit")
		latch.charge=0.
	c.door_action(p.peer_id,door)
	if not check(c.model.flag(door+"_open") and row.chasing and row.get("door_hunt","")==door and p.health==(80. if front else 75.),"successful "+door+" admits "+key_name): return
	if not check(w.Hunt.valid(f.world) and row.has("hunt_post"),"a scripted guard retains its post"): return
	p.impact.release()
	var wardrobe=c.wardrobe.cabinets.rig("cabinet_housea_upper" if post.y<2 else "cabinet_housea_foyer")
	stand(wardrobe.exit_position(),wardrobe.view_yaw())
	w.Hunt.tick(w,10.01)
	if not check(not row.chasing and not row.has("door_hunt"),key_name+" stops without waiting for a chapter task"): return
	check(w.Hunt.returning(w,body,row,.016) and not row.has("hunt_post"),"the guard can resume its original route")
	row.phase="left"

func late_doors():
	var d=c.model.data; var f=d.five_day
	f.history.append("D4-01"); f.event="D4-03"; d.day=4
	f.world.intrusion={"shutter_broken":false,"inner_broken":false}
	guarded_handle(w.intrusion.DOORS[0],"intruder_0","pounding",w.intrusion.POSTS[0])
	if not failed.is_empty(): return
	guarded_handle("hall_door","intruder_0","inner",w.Space.point(c,"A02",Vector3(-13.6,.57,-25.6)))
	if not failed.is_empty(): return
	guarded_handle("garage_front","intruder_0","shutter",w.Space.point(c,"A02",Vector3(-17.2,.15,-18.25)))
	if not failed.is_empty(): return
	f.event="D5-04"; d.day=5
	w.refuge.initialize()
	for key_name in w.refuge.ACTORS:
		var side=w.refuge.ACTORS[key_name]
		guarded_handle(w.refuge.DOORS[side],key_name,"siege_wait",w.refuge.OUTSIDE[side])
		if not failed.is_empty(): return

func receipt():
	await story("D1-03",["aunt"])
	if not failed.is_empty(): return
	await story("D4-01",["group_0","group_1","group_2"])
	if not failed.is_empty(): return
	await prepare("D2-02")
	for via in ["menu","handle","ajar","real"]:
		await appointment(via)
		if not failed.is_empty(): return
	late_doors()

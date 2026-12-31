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
	var hunt=w.Hunt.for_player(c.model.data,p.peer_id)
	if not check(hunt.get("mode","")=="corner" and hunt.seconds>=9.98,"a true floor and wall keep the target out of sight"): return
	w.Hunt.tick(w,.011)
	check(c.model.flag("home_door_open") and c.model.data.five_day.world.door_hunts.is_empty(),"no latch or return to handle required")

# Distinguish the porch (included in the home AABB) from the real foyer.
# Stand at the handle so a shortcut through the player or the swinging leaf
# would also show up as lost clearance.
func check_entry(keys: Array):
	var rows=c.model.data.five_day.world.actors; var spare=keys.filter(func(k):return not rows[k].chasing)
	if not check(spare.size()==2 and spare.all(func(k):return rows[k].has("entry_slot") and rows[k].target==0),"both spare visitors have a route, not a player"): return
	var porch=c.Layout.home_point(c,"Visitor"); var inside=c.Layout.home_point(c,"EntryInside")
	var inward=inside-porch; inward.y=0; inward=inward.normalized()
	var closest=INF; var spacing=INF; var quiet=true
	for i in 134:
		await step()
		for k in keys:
			var at=w.actors[k].global_position
			closest=minf(closest,p.global_position.distance_to(at))
			for other in keys:
				if other!=k: spacing=minf(spacing,at.distance_to(w.actors[other].global_position))
		for k in spare:
			if rows[k].chasing or rows[k].target!=0 or rows[k].has("tell"): quiet=false
		if i==65: await take("group-threshold")
		if spare.all(func(k):return not rows[k].has("entry_slot")): break
	print("GROUP_ENTRY closest=",closest," spacing=",spacing," inside=",spare.map(func(k):return w.actors[k].global_position-inside))
	check(quiet and p.health>=75.,"no second admission, swing or retarget from an entrant")
	check(closest>.55 and spacing>.45,"visitors pass through the opening without walking through the camera or each other")
	for k in spare:
		var at=w.actors[k].global_position
		check(not rows[k].has("entry_slot") and (at-porch).dot(inward)>1.55 and c.residential_space.inside_home(c,at),k+" walks into the foyer before the pursuit is over")
	if visual:
		await face(w.actors[spare[1]].global_position+Vector3.UP*1.38)
		await take("group-foyer")

func story(event: String,keys: Array):
	if event=="D4-01": w.set_door("home_door",true)
	await prepare(event)
	if event=="D4-01" and not check(not c.model.flag("home_door_open"),"last night's open door must not bypass this morning's decision"): return
	var rows=c.model.data.five_day.world.actors
	for i in keys.size():
		var key=keys[i]; var actor=w.actor_node(key,rows[key])
		actor.global_position=w.group_visit.waiting_point(i) if event=="D4-01" else c.Layout.home_point(c,"Visitor")+Vector3(-.6,0,.1)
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
	if not check(p.health==75. and p.restrained() and f.done.has("open") and keys.filter(func(k):return rows[k].chasing and rows[k].target==p.peer_id).size()==1,event+" the sole resident has one attacker"): return
	check(keys.filter(func(k):return rows[k].has("tell")).size()==1,event+" only one attacker plays the admission cue")
	check(w.Hunt.replaces_objective(c.public,999) and w.Hunt.for_player(c.public,999).is_empty(),"no false door route or personal warning for a bystander")
	var copy=preload("res://scripts/campaign/campaign_state.gd").new()
	check(c.model.save_game() and copy.load_game(c.model.save_path) and copy.data.five_day.world.door_hunts.home_door.keys.size()==keys.size() and copy.data.five_day.world.door_hunts.home_door.tracks.size()==1,"active hunt survives a normal save and load")
	w.Hunt.begin(w,"home_door",keys)
	check(p.health==75.,"a repeated open decision cannot strike twice")
	if event=="D4-01": await check_entry(keys)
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
	if via=="menu": c.request("five_delivery",delivery.visit_id(order,"admit"),"visitor")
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
	w.set_door("bath_door",true)
	w.Hunt.opened(w,"bath_door")
	w.set_door("bath_door",false)
	if not check(not row.chasing and p.health==100.,"unrelated handle cannot summon "+key_name): return
	if front:
		var latch=w.refuge.state().doors[w.refuge.ACTORS[key_name]]
		latch.charge=1.
		c.door_action(p.peer_id,door)
		check(not c.model.flag(door+"_open") and not row.chasing,"bolted "+door+" refuses without a hit")
		latch.charge=0.
	c.door_action(p.peer_id,door)
	if phase=="upstairs":
		if not check(not row.chasing and p.health==100.,"an early opening does not hit across the stairs"): return
		w.intrusion.move(key_name,body,row,1./60.)
	var alert=door=="bedroom_door" or phase=="upstairs"
	var health=100. if alert else 80. if front else 75.
	if not check(c.model.flag(door+"_open") and row.chasing and row.get("door_hunt","")==door and p.health==health,"successful "+door+" admits "+key_name+" from "+phase): return
	if not check(w.Hunt.valid(f.world) and row.has("hunt_post"),"a scripted guard retains its post"): return
	p.impact.release()
	var wardrobe=c.wardrobe.cabinets.rig("cabinet_housea_upper" if post.y<2 else "cabinet_housea_foyer")
	stand(wardrobe.exit_position(),wardrobe.view_yaw())
	w.Hunt.tick(w,10.01)
	if not check(not row.chasing and not row.has("door_hunt"),key_name+" stops without waiting for a chapter task"): return
	if door==w.intrusion.DOORS[0]:
		# Reappear on the guard's side of the same door without touching
		# the handle, both during the walk back and once back on station.
		for returning in [true,false]:
			if not returning: w.Hunt.returning(w,body,row,.016)
			w.Hunt.tick(w,.016)
			if not check(not row.chasing and row.has("hunt_post")==returning,"losing sight still protects the resident"): return
			stand(body.global_position.lerp(at,.45),0.)
			d.total_time+=10.01
			w.Hunt.tick(w,.016)
			var track=w.Hunt.for_player(d,p.peer_id)
			if not check(row.chasing and row.target==p.peer_id and track.get("seconds",-1)==0. and w.Hunt.valid(f.world),"visible resident starts a fresh bedroom pursuit"): return
			if not check(p.health==health and not row.has("tell") and c.model.flag(door+"_open"),"reacquisition does not replay opening damage"): return
			stand(wardrobe.exit_position(),wardrobe.view_yaw())
			w.Hunt.tick(w,9.99)
			if not check(row.chasing,"second chase requires its own ten seconds of cover"): return
			w.Hunt.tick(w,.02)
			if not check(not row.chasing and not row.has("door_hunt"),"fresh cover releases the same guard again"): return
	check(w.Hunt.returning(w,body,row,.016) and not row.has("hunt_post"),"the guard can resume its original route")
	row.phase="left"

# The same real handles must reject an exit without preventing a resident
# loaded on the landing from returning. Do this before placing any guards.
func bedroom_watch():
	var f=c.model.data.five_day
	f.world.intrusion={"rooms":[0,1,2],"shutter_broken":true,"inner_broken":false}
	f.world.preparation={"backup_connected":true,"backup_seconds":300.}
	f.done={"wake":true}
	for door in w.intrusion.DOORS+["bedroom_door"]:
		var room=0 if door=="bedroom_door" else w.intrusion.DOORS.find(door)
		var bed=c.targets[w.preparation.sleep.BEDS[room]]
		w.set_door(door,false)
		c.public=c.model.public_view()
		c.update_doors(2.)
		var handle=c.targets[door].global_position
		var inward=(handle-c.door_pivot(door).global_position).cross(Vector3.UP).normalized()
		if inward.dot(bed.global_position-handle)<0: inward=-inward
		handle.y=bed.get_parent().to_global(bed.get_meta("approach",bed.position)).y
		stand(handle+inward*.62,0.)
		var hint=c.actions.hints(door)
		if not check("Tab" in hint and "开关门" not in hint and "[ E ]" not in hint,door+" points directly to the monitor"): return
		c.door_action(p.peer_id,door)
		if not check(not c.model.flag(door+"_open"),door+" stays shut during the camera assignment"): return
		stand(handle-inward*.62,0.)
		c.door_action(p.peer_id,door)
		if not check(c.model.flag(door+"_open"),door+" can still be opened to return"): return
		stand(handle+inward*.62,0.)
		c.door_action(p.peer_id,door)
		if not check(not c.model.flag(door+"_open"),door+" can be shut from inside"): return
		f.done.record=true
		f.world.intrusion.inner_broken=true

func late_doors():
	var d=c.model.data; var f=d.five_day
	f.history.append("D4-01"); f.event="D4-03"; d.day=4
	bedroom_watch()
	if not failed.is_empty(): return
	f.world.intrusion={"shutter_broken":false,"inner_broken":false}
	guarded_handle("hall_door","intruder_0","inner",w.Space.point(c,"A02",Vector3(-13.6,.57,-25.6)))
	if not failed.is_empty(): return
	guarded_handle("garage_front","intruder_0","shutter",w.Space.point(c,"A02",Vector3(-17.2,.15,-18.25)))
	if not failed.is_empty(): return
	# Opening a bedroom after identification still risks an actual attack.
	f.event="D4-04"; f.world.lure={"source":"none"}; f.world.intrusion.rooms=[0]
	guarded_handle(w.intrusion.DOORS[0],"intruder_0","pounding",w.intrusion.POSTS[0])
	if not failed.is_empty(): return
	guarded_handle("bedroom_door","intruder_0","waiting",w.intrusion.POSTS[0])
	if not failed.is_empty(): return
	guarded_handle(w.intrusion.DOORS[0],"intruder_0","upstairs",w.intrusion.POSTS[0])
	if not failed.is_empty(): return
	f.event="D5-04"; d.day=5
	w.refuge.initialize()
	for key_name in w.refuge.ACTORS:
		var side=w.refuge.ACTORS[key_name]
		guarded_handle(w.refuge.DOORS[side],key_name,"siege_wait",w.refuge.OUTSIDE[side])
		if not failed.is_empty(): return

# A deterministic physics drill for the shared, narrow entrances. Use
# original collision bodies and door motion; no steering or damage doubles.
func simulate_party(door: String,keys: Array,people: Array):
	var d=c.model.data; var rows=d.five_day.world.actors
	var spacing=INF; var closest=INF
	var assigned=keys.map(func(k):return rows[k].target)
	var spares=keys.filter(func(k):return not rows[k].chasing)
	check(people.all(func(member): return member.health==75. and assigned.count(member.peer_id)==1),door+" assigns each resident exactly once")
	check(spares.size()==keys.size()-people.size() and spares.all(func(k):return rows[k].has("entry_slot") and not rows[k].has("tell")),door+" sends just the remaining visitors through")
	c.public=c.model.public_view()
	for frame in 252:
		d.total_time+=1./60.
		for member in people: member.impact.tick(member,1./60.)
		c.update_doors(1./60.)
		w.Hunt.tick(w,1./60.)
		w.move_actors(1./60.)
		for k in keys:
			var at=w.actors[k].global_position
			for member in people: closest=minf(closest,at.distance_to(member.global_position))
			for other in keys:
				if other!=k: spacing=minf(spacing,at.distance_to(w.actors[other].global_position))
		await step()
	print("DOOR_PARTY ",door," residents=",people.size()," spacing=",spacing," camera=",closest)
	check(spacing>.45 and closest>.5,door+" keeps visitors and cameras apart")
	check(keys.map(func(k):return rows[k].target)==assigned and people.all(func(member):return member.health==50.),door+" only each assigned pursuer can land a follow-up")
	var hinge=c.door_pivot(door).global_position
	for k in spares:
		var at=w.actors[k].global_position
		var inside=at.x>hinge.x+.3 if door=="hall_door" else at.z<hinge.z-.3
		check(inside and not rows[k].has("entry_slot") and not rows[k].chasing and not rows[k].has("tell"),k+" physically crossed "+door+" without attacking")

func reset_party(door: String):
	var f=c.model.data.five_day
	for row in f.world.actors.values(): row.phase="left"
	f.world.door_hunts={}; f.done.erase("escape")
	p.impact.release(); p.hurt_until=0.; p.health=100.
	w.set_door(door,false)
	c.public=c.model.public_view(); c.update_doors(2.)
	await step(2)

func front_party(mates: int):
	await reset_party("home_door")
	var f=c.model.data.five_day; f.done.open=true; f.branches.visitors="open"
	var keys=w.group_visit.members()
	for i in keys.size():
		var at=w.group_visit.waiting_point(i)
		w.spawn_actor(keys[i],i,at-c.ORIGIN,"waiting")
		var actor=w.actor_node(keys[i],f.world.actors[keys[i]])
		actor.global_position=at; actor.pursuit.reset()
	var inside=c.Layout.home_point(c,"EntryInside")
	stand(inside,PI)
	var people=[p]
	for i in mates:
		var guest=preload("res://scripts/player.gd").new()
		guest.game=game; guest.peer_id=600+i; guest.health=100.; guest.process_mode=Node.PROCESS_MODE_DISABLED
		game.add_child(guest); guest.global_position=inside+Vector3(1.45+i*1.2,0,-.15)
		game.players[guest.peer_id]=guest; people.append(guest)
	w.group_visit.effect("D4-01","open",{"id":p.peer_id})
	await simulate_party("home_door",keys,people)
	for guest in people.slice(1):
		guest.hidden=true; guest.hide_key="home_wardrobe"; guest.hide_cabinet={"phase":"inside"}
	w.Hunt.tick(w,9.99)
	check(f.world.door_hunts.home_door.tracks.size()==people.size(),"no early group escape")
	w.Hunt.tick(w,.02)
	check(not f.done.has("escape") and w.Hunt.valid(f.world) and f.world.door_hunts.home_door.tracks.keys()==["group_0"],"the guests are safe, but the opening resident is still pursued")
	for guest in people.slice(1):
		game.players.erase(guest.peer_id); guest.queue_free()
	break_sight()
	check(f.done.has("escape") and w.Hunt.valid(f.world) and keys.all(func(k):return f.world.actors[k].phase=="leaving"),"the last escape releases the entire group")

func guarded_party(door: String):
	await reset_party(door)
	var f=c.model.data.five_day; var shutter=door=="garage_front"
	f.world.intrusion={"shutter_broken":false,"inner_broken":false}
	var keys=["intruder_0","intruder_1","intruder_2"]
	for i in keys.size():
		var post=w.Space.point(c,"A02",Vector3(-17.2+i*.65,.15,-18.25) if shutter else Vector3(-13.6-i*.7,.57 if i==0 else .15,-25.6))
		var k=keys[i]; w.spawn_actor(k,i,post,"shutter" if shutter else "inner")
		var row=f.world.actors[k]; row.room=i; row.leg=0
		var actor=w.actor_node(k,row); actor.position=post; actor.max_step=.48; actor.precise_steps=true
		actor.pursuit.reset()
	stand(c.ORIGIN+w.Space.point(c,"A02",Vector3(-16.5,.15,-20.3) if shutter else Vector3(-12,.57,-25.6)),0.)
	w.set_door(door,true,p.peer_id)
	w.Hunt.opened(w,door)
	await simulate_party(door,keys,[p])
	var upper=c.wardrobe.cabinets.rig("cabinet_housea_upper")
	stand(upper.exit_position(),upper.view_yaw())
	w.Hunt.tick(w,10.)
	check(f.world.door_hunts.is_empty() and keys.all(func(k): return f.world.actors[k].has("hunt_post") and not f.world.actors[k].chasing),"all three guards resume their route")

func party_drill():
	await prepare("D4-01")
	if not await at_door(): return
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	game.set_process(false); c.set_process(false)
	for mates in [1,2]:
		await front_party(mates)
		if not failed.is_empty(): return
	var f=c.model.data.five_day
	f.history.append("D4-01"); f.event="D4-03"; c.model.data.day=4
	for door in ["garage_front","hall_door"]:
		await guarded_party(door)
		if not failed.is_empty(): return

func parking_drill():
	# Use a real overflow motorcycle, not a wall with a matching name. Keep
	# the street, vehicle and all three visitor capsules live for both legs.
	await prepare("D4-01")
	if not await at_door(): return
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	game.set_process(false); c.set_process(false)
	var rides=c.rides
	rides.road.setup(c)
	var at=c.ORIGIN+rides.Round.INFO.motorcycle.bay+Vector3.BACK*3.2
	var pose=rides.road.candidate(true,at,rides.Round.YAW,rides.road.except(null))
	if not check(pose.origin.is_finite(),"third bay has real ground and room for the bike"): return
	var bike=rides.create(rides.Round.next_key(rides.vehicles,"motorcycle"),pose)
	await step(2)
	var f=c.model.data.five_day
	var group=w.group_visit
	var keys=group.members()
	for key in keys: w.actor_node(key,f.world.actors[key])
	var max_step=0.
	var bypasses=0
	for phase in ["waiting","left"]:
		if phase=="left":
			f.done.reject=true; f.branches.visitors="reject"
			group.effect("D4-01","reject",{"id":p.peer_id})
		for tick in 1800:
			if group.all_phase(phase): break
			var previous=keys.map(func(k):return w.actors[k].global_position)
			c.model.data.total_time+=1./60.
			if phase=="left" and tick>=180: group.inputs(1./60.,{p.peer_id:{"task":"slit"}})
			w.move_actors(1./60.)
			if not group.street_detours.is_empty(): bypasses+=1
			for i in keys.size():
				var gap=w.actors[keys[i]].global_position-previous[i]
				max_step=maxf(max_step,Vector2(gap.x,gap.z).length())
			await step()
		print("DOOR_PARKING ",phase," detour_ticks=",bypasses," max_step=",max_step," positions=",keys.map(func(k):return f.world.actors[k].position))
		if not check(group.all_phase(phase),"three real visitors reach "+phase+" around the overflow bay"): return
	check(max_step<.15 and bike.body.global_transform.is_equal_approx(pose),"no teleport or moving the bike aside")
	check(f.world.group_visit.slit and group.street_detours.is_empty(),"slit is closed and all detours retired")
	# Restore the two straddling visitors from a closed-slit save. They
	# used to alternate two valid 25 mm moves at z=-14.25 indefinitely.
	var boundary={"group_1":Vector3(-13.3423,.128,-14.2660),"group_2":Vector3(-12.8328,.128,-14.2673)}
	for key in boundary:
		var body=w.actors[key]
		body.global_position=c.ORIGIN+group.Space.point(c,"A02",boundary[key])
		body.velocity=Vector3.ZERO
		body.navigator.route.clear()
		var row=f.world.actors[key]
		row.position=[body.position.x,body.position.y,body.position.z]
		row.phase="leaving"
	await step(2)
	max_step=0.
	var elapsed=0
	for tick in 1800:
		if group.all_phase("left"): break
		var previous=keys.map(func(k):return w.actors[k].global_position)
		c.model.data.total_time+=1./60.
		w.move_actors(1./60.)
		for i in keys.size():
			var gap=w.actors[keys[i]].global_position-previous[i]
			max_step=maxf(max_step,Vector2(gap.x,gap.z).length())
		elapsed=tick+1
		await step()
	print("DOOR_FOOTPATH ticks=",elapsed," max_step=",max_step," positions=",keys.map(func(k):return f.world.actors[k].position))
	if not check(group.all_phase("left") and group.street_detours.is_empty() and max_step<.15,"both visitors walk past the porch boundary without a jump or another slit input"): return
	# A separate resume fixture: a second board parked square across the
	# registrar's way back to the footpath. A diagonal may slide by itself;
	# this head-on contact must use the clearance route.
	var across=c.ORIGIN+rides.Round.Power.OLD_BOARD+Vector3(.54,0.,1.64)
	var parked=rides.road.candidate(false,across,0.,rides.road.except(null))
	if not check(parked.origin.is_finite(),"a second board can park across the driveway"): return
	var board=rides.create(rides.Round.next_key(rides.vehicles,"board"),parked)
	var walker=w.actors.group_1; var state=f.world.actors.group_1
	walker.global_position=parked.origin+Vector3.FORWARD*.95; walker.velocity=Vector3.ZERO
	state.position=[walker.position.x,walker.position.y,walker.position.z]; state.phase="leaving"
	await step(2)
	print("DOOR_BOARD origin=",parked.origin-c.ORIGIN," visitor=",walker.global_position-c.ORIGIN," layout=",c.map.get_meta("layout_revision","legacy"))
	var passed_board=false; max_step=0.
	for tick in 1800:
		if state.phase=="left": break
		var before=walker.global_position
		c.model.data.total_time+=1./60.
		w.move_actors(1./60.)
		var lane=group.street_detours.get("group_1",{})
		if not lane.is_empty() and lane.chassis.get_ref()==board.body: passed_board=true
		var gap=walker.global_position-before
		max_step=maxf(max_step,Vector2(gap.x,gap.z).length())
		await step()
	print("DOOR_DRIVEWAY detour=",passed_board," max_step=",max_step," position=",state.position)
	check(passed_board and group.all_phase("left") and group.street_detours.is_empty(),"resumed registrar rounds the second board and rejoins the footpath")
	check(max_step<.15 and board.body.global_transform.is_equal_approx(parked) and bike.body.global_transform.is_equal_approx(pose),"no forced displacement of either vehicle or walker")

# Use the deployed crowd, not an actor artificially placed at the handle.
func crowd_drill():
	await prepare("D5-01")
	if not await at_door(): return
	var d=c.model.data; var f=d.five_day; var rows=f.world.actors
	if not check(w.siege.state().deployed,"real street deployment"): return
	game.set_physics_process(false); p.set_physics_process(false); c.set_physics_process(false)
	game.set_process(false); c.set_process(false)
	var nearby=w.siege.responders("home_door")
	if not check(not nearby.is_empty() and w.siege.responders("bath_door").is_empty(),"street has a clear approach only to the exterior entrance"): return
	var lead=nearby.front(); var body=w.actors[lead]; var start=body.global_position
	c.door_action(p.peer_id,"home_door")
	var hunt=f.world.get("door_hunts",{}).get("home_door",{})
	if not check(hunt.get("keys",[])==[lead] and rows[lead].target==p.peer_id and w.Hunt.valid(f.world),"only the nearest caller pursues the solo opener"): return
	w.Hunt.opened(w,"home_door")
	check(p.health==100. and not rows[lead].has("tell") and body.global_position==start,"no remote hit, teleport or duplicate admission")
	var warned=false
	for frame in 360:
		d.total_time+=1./60.
		c.update_doors(1./60.)
		w.Hunt.tick(w,1./60.)
		w.move_actors(1./60.)
		if rows[lead].get("tell",{}).get("phase")=="windup": warned=true
		if p.health<100.: break
		await step()
	if not check(warned and p.health==75. and start.distance_to(body.global_position)>2. and body.global_position.distance_to(p.global_position)<=1.6,"waiting at the actual open door permits a telegraphed melee hit"): return
	break_sight()
	if not check(not rows[lead].has("hunt_post") and not rows[lead].chasing and f.event=="D5-01","cover releases the street actor without completing a story task"): return
	f.event="D5-03"
	w.set_door("home_door",false)
	c.public=c.model.public_view(); c.update_doors(2.)
	# The screenshot route: already outside with no handle event. There
	# must be a response well before the old four-metre proximity check.
	var lane=w.underground.aid.ROUTE[1]
	stand(c.ORIGIN+lane,0.)
	var street=w.siege.street
	f.world.well_aid.alarm_on=true
	d.total_time+=.2; street.scan(w)
	check(street.tracks.is_empty(),"the working alarm buys distance on the service lane")
	f.world.well_aid.alarm_on=false
	d.total_time+=.2; street.scan(w)
	if not check(not street.tracks.is_empty() and street.tracks.size()<=2,"bounded sight pursuit without another door activation or an inserted module"): return
	var observer=street.tracks.keys()[0]
	var watcher=w.actors[observer]; var before=watcher.global_position
	check(before.distance_to(p.global_position)>4. and rows[observer].target==p.peer_id and rows[observer].chasing,"the first turn belongs to a real distant listener")
	for frame in 60:
		d.total_time+=1./60.; w.move_actors(1./60.); await step()
	check(watcher.global_position.distance_to(p.global_position)<before.distance_to(p.global_position)-.25,"a visible runner draws physical pursuit")
	stand(c.Layout.home_point(c,"Bathroom"),0.)
	d.total_time+=.2; street.scan(w)
	check(street.tracks.is_empty() and not rows[observer].chasing,"losing sight inside returns the crowd to its posts")
	var at=c.targets.garage_front.global_position
	at.y=c.ORIGIN.y+.175
	stand(at+Vector3.FORWARD,PI)
	p.impact.release(); p.health=100.; p.hurt_until=0.
	f.world.well_aid.alarm_on=true
	c.door_action(p.peer_id,"garage_front")
	if not check(c.model.flag("garage_front_open") and f.world.door_hunts.is_empty(),"working service alarm diverts the crowd for the well route"): return
	c.door_action(p.peer_id,"garage_front")
	f.world.well_aid.alarm_on=false
	c.door_action(p.peer_id,"garage_front")
	check(f.world.door_hunts.has("garage_front") and w.Hunt.valid(f.world) and p.health==100.,"an unguarded shutter also attracts a real approach")

func receipt():
	if "--crowd" in OS.get_cmdline_user_args():
		await crowd_drill(); return
	if "--parking" in OS.get_cmdline_user_args():
		await parking_drill(); return
	if "--party" in OS.get_cmdline_user_args():
		await party_drill(); return
	await story("D1-03",["aunt"])
	if not failed.is_empty(): return
	await story("D4-01",["group_0","group_1","group_2"])
	if not failed.is_empty(): return
	await prepare("D2-02")
	for via in ["menu","handle","ajar","real"]:
		await appointment(via)
		if not failed.is_empty(): return
	late_doors()

extends "res://dev/qa_five_day_continuous.gd"
## Use the real shop, equipment modifier, physics, campaign and save. Skip
## only the intervening story hours, not any of the vehicle interactions.
const Desk=preload("res://scripts/campaign/watch_round.gd")
const Events=preload("res://scripts/campaign/five_day_rules.gd")
var rides
var guest
var baseline
var origin
var shots=false

func photo(label: String,angle=NAN,elevation=-.222):
	if not shots: return
	var rec=rides.riders.get(1)
	var saved=[]
	if rec!=null and is_finite(angle):
		saved=[rec.orbit,rec.pitch,rec.delay]
		rec.orbit=angle; rec.pitch=elevation; rec.delay=10.
	await step(3); await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("ride-"+label+".png"))
	if not saved.is_empty(): rec.orbit=saved[0]; rec.pitch=saved[1]; rec.delay=saved[2]

func approach(actor,v,side: float):
	# The board now faces out of the garage; approach from the open aisle.
	if not v.motor and Desk.Power.bay(v.frame.origin-c.ORIGIN)>=0: side=-1.
	actor.global_position=v.frame.origin+v.frame.basis.x*side*1.31+Vector3.UP*.04
	actor.velocity=Vector3.ZERO; actor.target_pos=actor.position; actor.last_safe=actor.position
	actor.yaw=wrapf(v.motion.yaw+side*PI*.5,-PI,PI); actor.target_yaw=actor.yaw; actor.face_yaw(actor.yaw); actor.pitch=-.52 if v.motor else -.83
	await step(6)

func tap_e():
	key(KEY_E); key(KEY_E,false)

func phone_on_ride(v):
	var feed=c.services.notifications
	feed.clear_toast(); feed.pending.clear()
	var held=p.inventory.equipped
	if v.motor:
		feed.show_toast("巡线回执","请查看通知中心","notifications","社区值守")
		await step(18)
	else:
		Input.action_press("forward"); await step(12)
		check(v.motion.speed>0.,"board moving before Tab")
	key(KEY_TAB); key(KEY_TAB,false); await step(6)
	if not v.motor: Input.action_release("forward")
	if not check(c.panel.visible and c.modal_key=="handbook" and game.ui_block,"rider can raise the handset"): return
	if not await ready_phone(): return
	await step(40)
	check(c.handbook.page==("notifications" if v.motor else "home"),"mounted Tab follows the current card or opens Home")
	check(absf(v.motion.speed)<.01 and v.seats[0]==1 and p.traversing and not v.parking,"phone brakes without parking or giving up the seat")
	check(p.inventory.equipped==held and not rides.gauge.visible,"hands and chase instruments stay out of the phone")
	await photo("phone-"+v.key)
	key(KEY_TAB); key(KEY_TAB,false); await step(16)
	check(not c.panel.visible and not game.ui_block and rides.riders.has(1) and rides.gauge.visible,"Tab returns to the same driver's controls")

func inspect_pose(actor,seat: int):
	var e=actor.equipment
	var mounted=rides.riders.get(actor.peer_id,{})
	if not check(not mounted.is_empty() and mounted.seat==seat and actor.avatar.visible,"active avatar at seat "+str(seat)): return
	print("POSE ",actor.skin," seat=",seat," hands=",e.hand_error," feet=",mounted.foot_error," bones=",mounted.bones)
	check(mounted.bones.has("hips") and mounted.bones.has("spine") and mounted.foot_error<.045,"planted boot error < 4.5 cm")
	if mounted.v.motor: check(e.hand_error<.045,"skinned hands on bars / pillion rails")

func exercise_shutters(v):
	var parked=v.frame
	var front=c.targets.garage_front
	var rear=c.targets.garage_rear
	check(not c.model.flag("garage_front_open") and not c.model.flag("garage_rear_open"),"walking up and mounting on the coil leave both shutters closed")
	Input.action_press("forward")
	await step(5)
	var gate=c.door_pivot("garage_front")
	check(c.model.flag("garage_front_open") and c.public.flags.get("garage_front_open",false) and not c.model.flag("garage_rear_open") and gate.get_meta("opening")>0.,"driving off the coil raises just the front shutter")
	var waited=false
	var covered=false
	for i in 210:
		await step()
		if v.shutter_brake and absf(v.motion.speed)<.02: waited=true
		if rides.Shutter.occupied(front,rides.vehicles): covered=true
		if front.to_local(v.frame.origin).z>.45 or v.bump>0.: break
	Input.action_release("forward")
	check(waited and covered and front.to_local(v.frame.origin).z>.45 and v.clean and v.bump==0. and not v.shutter_brake,"held throttle waits, then crosses the real slats without an impact")
	# Face the same way at the narrow rear exit. Only reverse approaches it.
	var at=rear.to_global(Vector3(0,0,2.5)); at.y=parked.origin.y
	var lane=rides.road.candidate(false,at,Desk.yaw("board"),rides.road.except(v))
	if check(lane.origin.is_finite(),"rear approach lane"):
		v.relocate(lane); await step(3)
		v.command(Vector2(0,1),false,false)
		check(not is_finite(rides.Shutter.approach_gap(rear,v)),"driving away does not lift the rear shutter")
		Input.action_press("back"); await step(6); Input.action_release("back")
		check(c.model.flag("garage_rear_open") and c.door_pivot("garage_rear").get_meta("opening")>0. and c.model.flag("garage_front_open"),"reverse opens rear without toggling front")
		c.five_day.set_door("garage_rear",false); c.sync_state()
	v.relocate(parked); await step(8)
	check(not c.model.flag("garage_rear_open") and c.model.flag("garage_front_open"),"a stationary rider does not undo manual closure")

func exercise_board():
	var v=rides.vehicles.board
	check(Desk.Power.bay(v.frame.origin-c.ORIGIN)==0,"physical board in the garage")
	await approach(p,v,1)
	for n in 12:
		if "平衡车" in c.prompt.text: break
		await process_frame
	await photo("depot")
	check("平衡车" in c.prompt.text,"board shows physical E prompt · "+c.prompt.text)
	tap_e(); await step(30)
	if not check(rides.riders.has(1),"E mounts board: "+c.notice.text): return
	check(p.traversing and p.camera.cull_mask==1048573 and p.collision_mask==0,"chase camera shows the real body and masks first-person arms")
	check(p.camera.fov<game.walking_fov,"separate chase lens")
	await photo("board")
	await photo("board-side",1.3,-.12)
	inspect_pose(p,0)
	await exercise_shutters(v)
	var start=v.frame.origin
	Input.action_press("forward"); await step(44)
	check(v.motion.speed>4. and start.distance_to(v.frame.origin)>1.1,"W propels the board from the home garage")
	Input.action_press("jump"); await step(36)
	Input.action_release("jump"); Input.action_release("forward")
	check(absf(v.motion.speed)<.01 and p.traversing and not c.fence_vault.sessions.has(1),"Space brakes instead of jumping")
	await phone_on_ride(v)
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); var at=v.frame.origin
	await step(8)
	check(c.paused and at==v.frame.origin,"pause freezes riders")
	c.remember_member(1)
	var saved=c.model.data.members[c.member_tokens[1]]
	check(Desk.decode(saved.position).distance_to(at)>.72,"save while riding projects player to an exit")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	await exercise_trail(v)
	await bank_camera(v)
	tap_e(); await step(6)
	check(not rides.riders.has(1) and not p.traversing and p.collision_mask==9 and p.camera.cull_mask==1048571 and c.residential_space.clear_position(c,p.position),"safe step off and first-person restore")
	check(is_equal_approx(p.camera.fov,game.walking_fov),"restore walking FOV")
	check(c.handbook.markers.trail.mode==c.handbook.markers.trail.Mode.WALK,"release the street overlay on dismount")

func settle_trail():
	# Several physics ticks can fit in a single slow frame. The camera
	# and world markers still need a complete process pass after the turn.
	await step(6)
	await process_frame; await process_frame

func exercise_trail(v):
	var parked=v.frame
	var lane=rides.road.candidate(false,c.ORIGIN+Vector3(-27.1,.159,-20.5),0.,rides.road.except(v))
	if not check(lane.origin.is_finite(),"clear approach to the north gate"): return
	var rec=rides.riders[1]
	var marks=c.handbook.markers
	var trail=marks.trail
	var original=[rec.orbit,rec.delay]
	v.relocate(lane)
	rec.orbit=0.; rec.delay=10.
	await settle_trail()
	check(trail.mode==trail.Mode.CHASE and trail.strokes.size()>=2 and trail.anchor.is_finite() and Desk.INFO.board.to in trail.caption,"road chevrons follow the northbound pavement")
	check(not trail.bounds.intersects(marks.reserved) and trail.bounds.end.y<marks.size.y-133. and c.instrument.mode!="walk","one AR route clear of the objective and gauges")
	await photo("street-ar")
	rec.orbit=PI
	await settle_trail()
	check(trail.strokes.is_empty() and trail.badge.is_finite() and "回头" in trail.instruction,"orbiting behind the board gives a single turn-back cue")
	await photo("street-behind")
	rec.orbit=original[0]; rec.delay=original[1]
	v.relocate(parked); await step(3)

func bank_camera(v):
	# Both board wheels reach the rim together. Measure the worst vertical
	# step of the actual chase target across both edges, not an average.
	var parked=v.frame
	var start=rides.road.candidate(false,c.ORIGIN+Vector3(-13.24,.159,12),-PI*.5,rides.road.except(v))
	if not check(start.origin.is_finite(),"board staging lane beside the garden"): return
	v.relocate(start); await step(3)
	var rec=rides.riders[1]
	var peak=0.; var kick=0.
	Input.action_press("forward")
	for i in 95:
		var y=rec.chase.origin.y
		await step()
		kick=maxf(kick,absf(rec.chase.origin.y-y))
		peak=maxf(peak,v.frame.origin.y)
		if v.frame.origin.x>=c.ORIGIN.x-7.44 or v.bump>0.: break
	Input.action_release("forward")
	check(v.frame.origin.x>=c.ORIGIN.x-7.44 and peak>.38 and v.clean,"ride over actual garden bed without braking")
	check(kick<.065 and not rec.eye,"chase absorbs curb, peak %.3f m per tick"%kick)
	v.relocate(parked); await step(3)

func exercise_motorcycle():
	var v=rides.vehicles.motorcycle
	await approach(p,v,1.)
	tap_e(); await step(32)
	if not check(v.seats==[1,0] and rides.riders.has(1),"front seat reserved for the driver: "+c.notice.text): return
	await phone_on_ride(v)
	await photo("solo",1.26,-.14)
	inspect_pose(p,0)
	game.roster[2]=game.roster[1].duplicate(true); game.roster[2].name="搭乘验收"; game.roster[2].role=1
	game.roster[2].skin=game.cast.uniform(1)
	game._spawn_player(2); guest=game.players[2]
	c.member_tokens[2]="watch-round-guest".sha256_text()
	await approach(guest,v,-1.)
	c.perform(2,"ride_mount",v.key,str(v.generation))
	await step(30)
	if not check(v.seats==[1,2],"second player occupies only the rear seat"): return
	inspect_pose(p,0); inspect_pose(guest,1)
	check(not c.campaign_inventory.slots.visible and not c.handbook.quickbar.visible and c.instrument.mode!="walk","pedestrian hints yield to the street route")
	check(Desk.INFO.motorcycle.to in c.handbook.markers.trail.caption,"two-up motorcycle shows the western route")
	check(p.camera.global_position.distance_to(v.frame.origin)>3.15,"chase view clears both riders at the garage")
	await photo("pair",1.46,-.1)
	await photo("front",2.51,-.086)
	await photo("chase")
	rides.accept(2,c.session_clock_epoch,v.generation,Vector2(1,1),true,false)
	check(v.stick==Vector2.ZERO,"passenger input cannot take over")
	var before=v.frame.origin
	c.perform(1,"ride_order","motorcycle","recall")
	check(v.frame.origin==before and v.seats==[1,2],"recall cannot move riders")
	Input.action_press("forward"); await step(42)
	check(v.motion.speed>3. and before.distance_to(v.frame.origin)>.82,"drive the loaded bike out of the garage")
	Input.action_press("right"); await step(11)
	await photo("turn",.96,-.12)
	inspect_pose(p,0); inspect_pose(guest,1)
	Input.action_release("right"); Input.action_release("forward")
	c.perform(2,"ride_park",v.key,str(v.generation))
	await step(68)
	check(v.seats==[1,0] and not guest.traversing and guest.collision_mask==9,"passenger calls for a stop and exits independently")
	await approach(guest,v,-1.)
	c.perform(2,"ride_mount",v.key,str(v.generation)); await step(12)
	check(v.seats==[1,2],"passenger can remount")
	if v.seats==[1,2]: await exercise_impact(v)
	# One pedestrian occupies the driver's usual side. Both seats would
	# choose the same clear point unless the first landing is reserved.
	var pedestrian=StaticBody3D.new()
	pedestrian.collision_layer=2; pedestrian.collision_mask=0
	var capsule=CollisionShape3D.new()
	capsule.shape=CapsuleShape3D.new(); capsule.shape.radius=.27; capsule.shape.height=1.72
	pedestrian.add_child(capsule); c.map.add_child(pedestrian)
	pedestrian.global_position=v.frame*Vector3(-.96,.88,0.)
	await step(3)
	var first=rides.road.exit_for(p,v,0)
	check(first.is_finite() and first.is_equal_approx(rides.road.exit_for(guest,v,1)),"pedestrian forces both seats to prefer the right exit")
	tap_e(); await step(10)
	pedestrian.free()
	check(not p.traversing and not guest.traversing and p.position.distance_to(guest.position)>.6 and v.seats==[0,0],"driver parks and both avatars return to distinct ground positions")

func exercise_impact(v):
	# Use the chapter's actual two-seat driving tick, not a direct call
	# to the health system. The passenger has only one spare hit point.
	var parked=v.frame
	var lane=rides.road.candidate(true,c.ORIGIN+Vector3(-27.1,.159,-20.5),0.,rides.road.except(v))
	if not check(lane.origin.is_finite(),"clear two-seat impact lane"): return
	v.relocate(lane)
	var wall=StaticBody3D.new()
	var box=CollisionShape3D.new()
	box.shape=BoxShape3D.new(); box.shape.size=Vector3(3.,2.,.1)
	wall.add_child(box); c.map.add_child(wall)
	wall.global_position=lane*Vector3(0,1.,-1.54)
	await step(20)
	var health=p.health
	p.hurt_until=0.; guest.hurt_until=0.; guest.health=2.
	v.motion.speed=v.motion.SPRINT[1]-.8
	Input.action_press("forward")
	for i in 18:
		await step()
		if v.bump>0.: break
	Input.action_release("forward")
	var hit=v.frame.origin
	var meters=v.meters
	await step(15)
	check(v.frame.origin.z>hit.z+.2 and not v.rolling() and v.meters==meters,"bike rolls back and settles without extra route credit")
	check(p.health==health-4. and guest.health==1. and not guest.downed and v.seats==[1,2],"single small impact charge per occupant, never lethal")
	check(p.impact.left==0. and guest.impact.left==0. and c.model.data.vitals_profiles[c.member_tokens[1]].health==p.health,"impact persists without a grab or input lock")
	wall.free()
	v.relocate(parked); await step(4)

func exercise_shop(key: String):
	var data=c.model.data
	c.rides.open_desk=true
	c.handbook.phone.apps.store_section="商城"
	c.handbook.phone.open("shop",false)
	await step(6)
	if not await ready_phone(): return
	if c.handbook.page!="shop": c.handbook.phone.open("shop",false)
	await step(8)
	var desk=c.panel_body.find_child("WatchCatalogue",true,false)
	if not check(is_instance_valid(desk),"community vehicles appear in the actual phone shop: "+str(c.handbook.page)): return
	var button=c.panel_body.find_child("RideOrder_"+key,true,false)
	if not is_instance_valid(button):
		desk.pressed.emit(); await step(5); button=c.panel_body.find_child("RideOrder_"+key,true,false)
	if not check(is_instance_valid(button) and not button.disabled,"available order · "+key): return
	if key=="motorcycle":
		# The catalogue has its own scroll area inside the phone page.
		var scroll=button.get_parent()
		while scroll!=null and not scroll is ScrollContainer: scroll=scroll.get_parent()
		if scroll: scroll.ensure_control_visible(button)
	await photo("order-"+key)
	button=c.panel_body.find_child("RideOrder_"+key,true,false)
	if not check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled,"open order survives live phone updates"): return
	var old=c.social.cents()
	var quoted=Desk.due(data,key,c.social.money())
	var invoice="buy:%d:%d"%[quoted,data.watch_round.size()]
	button.pressed.emit(); await step(22)
	var after=c.social.cents()
	check(old-after==quoted*100 and rides.vehicles.has(key) and Desk.valid(data),"server accepts the quoted price once · "+key)
	c.perform(1,"ride_order",key,invoice)
	check(c.social.cents()==after,"duplicate purchase cannot charge twice")
	c.notice.text=""; c.notice_time=0
	c.close_panel(); game.ui_block=false; c.paused=false; c.actions.finish(true); game.pointer.engaged=true
	await step(46)

func run_errand(key: String):
	if key=="board":
		c.five_day.set_door("garage_front",true); c.sync_state(); await step(90)
	var v=rides.vehicles[key]
	c.perform(1,"ride_order",key,"recall"); await step(5)
	await approach(p,v,1)
	tap_e(); await step(35)
	if not check(rides.riders.has(1),"remount after recall: "+key+" "+c.notice.text): return
	var balance=c.social.cents()
	var trip=Desk.ROUTES[key]
	# Index the actual vehicle once at pickup. Exercise the phone's 40 m
	# selection even on a headless host, without taking over a player's lens.
	var heat=preload("res://scripts/campaign/phone_thermal_scene.gd").new()
	heat.reset([v.body])
	while not heat.pending.is_empty(): heat.pump_registry()
	var lamp=v.steering.get_node("Head").get_instance_id()
	heat.center=v.frame.origin; heat.radius=40.; heat.select_nearby()
	check(heat.wanted.has(lamp),"thermal selects the lamp at pickup: "+key)
	if DisplayServer.get_name()!="headless":
		var shade=v.visuals.get_node_or_null("TyreContacts")
		check(is_instance_valid(shade) and shade.mesh!=null and not heat.entries.has(shade.get_instance_id()),"tyre contact shadow remains optical only: "+key)
	# Exercise the road model from the pickup pad, not a transfer to the
	# destination. Inputs are bounded by the same turning radius and brakes.
	for target in trip:
		var reached=false
		for i in 1150:
			var at=v.frame.origin-c.ORIGIN
			var diff=target-Vector2(at.x,at.z)
			if diff.length()<(1.4 if v.motor else .76):
				reached=true; break
			var delta=wrapf(atan2(-diff.x,-diff.y)-v.motion.yaw,-PI,PI)
			var turn=clampf(-delta*2.42,-1.,1.)
			var gas=clampf(diff.length()*.108,.32,.7) if v.motor else clampf(diff.length()*.25,.34,.94)
			if absf(delta)>.48: gas=.212 if v.motor else .095
			v.command(Vector2(turn,gas),false,false)
			v.advance(rides.road,1./60)
			if v.bump>0.: break
		print("DRIVE ",key," target=",target," actual=",v.frame.origin-c.ORIGIN," speed=",v.motion.speed," yaw=",v.motion.yaw," m=",v.meters)
		if not check(reached,"unobstructed road to "+str(target)): break
	for i in 55:
		v.command(Vector2.ZERO,false,true)
		v.advance(rides.road,1./60)
	v.display(false); await step(4)
	var item=Desk.INFO[key]
	heat.select_nearby()
	check(heat.center.distance_to(v.frame.origin)>heat.radius and not heat.wanted.has(lamp),"thermal leaves the old pickup cell: "+key)
	heat.center=v.frame.origin; heat.select_nearby()
	check(heat.wanted.has(lamp) and heat.counters.map_walks==1,"same vehicle selected at destination without re-indexing: "+key)
	heat.clear()
	var pay=Desk.payout(c.model.data,key)+(Desk.CLEAN_BONUS if v.clean else 0)
	check(v.meters>=item.distance and c.social.cents()==balance+100*pay and c.model.data.watch_round[key].paid,"one signed "+key+" receipt in driver's wallet")
	check(c.public.five_day.event=="D2-03" and not c.public.five_day.done.has("power"),"riding cannot skip the station")
	await step(14)
	check(c.social.cents()==balance+pay*100,"no duplicate while stopped")
	tap_e(); await step(8)
	check(not p.traversing and c.residential_space.clear_position(c,p.position),"safe exit at "+item.to)

func test_parking():
	c.remember_members()
	var file="user://watch-route.json"
	var state=preload("res://scripts/campaign/campaign_state.gd").new()
	if not check(c.model.save_game(file) and state.load_game(file),"save and read a route with both parked vehicles"): return
	check(Desk.valid(state.data) and state.data.watch_round.board.paid and state.data.watch_round.motorcycle.paid,"both paid flags persist")
	var last=rides.vehicles.motorcycle.frame.origin
	rides.reset(); rides.reconcile()
	check(rides.riders.is_empty() and rides.vehicles.motorcycle.frame.origin.distance_to(last)<.04,"recreate parked bike without stale occupants")
	await step(4)

func test_wall():
	var v=rides.vehicles.board
	var road=rides.road
	var start=road.candidate(false,c.ORIGIN+Vector3(9.95,.159,49.7),PI,road.except(v))
	if not check(start.origin.is_finite(),"test lane inside the south fence"): return
	v.relocate(start)
	v.motion.speed=v.motion.SPRINT[0]
	v.command(Vector2(0,1),true,false)
	v.advance(road,.32)
	var wall=v.frame.origin
	check(wall.z>start.origin.z and wall.z-c.ORIGIN.z<51.4 and v.motion.speed==0. and not v.clean and v.bump>0.,"boost cannot tunnel through the climbable fence")
	for i in 32:
		v.command(Vector2(0,-1),false,false); v.advance(road,1./60.)
	check(v.frame.origin.z<wall.z-.44,"back away normally after contact")

func route():
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	rides=c.rides; origin=p.position
	baseline=c.model.data.duplicate(true)
	shots=DisplayServer.get_name()!="headless" and "--photos" in OS.get_cmdline_user_args()
	var data=c.model.data; var story=data.five_day
	for leaf in ["garage_front","garage_rear"]:
		check(not rides.automatic_shutter(data,leaf),"vehicles respect the first visitor lock: "+leaf)
	c.perform(1,"ride_order","board","buy:2")
	check(data.watch_round.keys()==["board"],"free starter board; no forged purchase")
	story.branches.network_repaired=true
	story.order={"number":story.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	story.history=["D1-01","D1-02","D1-03","D1-04"]
	Events.enter(c.model,"D1-05")
	var power=c.phone_power.ensure(1)
	power.settings.airplane=true; c.sync_state()
	c.perform(1,"ride_order","board","buy:2")
	check(data.watch_round.size()==1,"airplane mode denies purchases")
	power.settings.airplane=false; power.settings.cellular=true; power.cellular_seconds=0.
	c.sync_state()
	c.perform(1,"ride_order","board","buy:0")
	check(data.watch_round.size()==1,"reject stale or forged quotes")
	check(c.social.cents()==380000,"free board costs nothing")
	if rides.vehicles.has("board"): await exercise_board()
	if not rides.riders.is_empty(): rides.reset()
	story.history.append_array(["D1-05","D2-01","D2-02"])
	Events.enter(c.model,"D2-03")
	power.cellular_seconds=600.
	c.social.account(1).cents=800000
	c.sync_state()
	await exercise_shop("motorcycle")
	if rides.vehicles.has("motorcycle"): await exercise_motorcycle()
	if game.players.has(2):
		game.players[2].queue_free(); game.players.erase(2); game.roster.erase(2); c.member_tokens.erase(2)
	if rides.vehicles.size()==2 and rides.riders.is_empty():
		# Clear the bike parked across the driveway by the brake test.
		c.perform(1,"ride_order","motorcycle","recall")
		await step(6)
		await run_errand("board")
		await run_errand("motorcycle")
		await test_parking()
		test_wall()
	rides.reset()
	c.model.data=baseline; c.sync_state()
	p.global_position=origin; p.last_safe=origin; p.target_pos=origin; p.velocity=Vector3.ZERO
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	await step(9)

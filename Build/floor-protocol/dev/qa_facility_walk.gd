extends "res://dev/qa_maintenance.gd"
## Start with a real rolling save. Drive the local controller through the
## facility: no teleports, modified stock, free gates or paused threats.
const Interlock=preload("res://scripts/campaign/safe07_airlock.gd")
const Grades=preload("res://scripts/campaign/safe07_levels.gd")
var guide
var meters=0.
var start=0.
var previous=Vector3.ZERO
var public_decks=[]

func face(pos: Vector3):
	var delta=pos-p.camera.global_position
	var yaw=atan2(-delta.x,-delta.z)
	var pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)

func here() -> Vector2: return Vector2(p.position.x,p.position.z)
func stopped() -> bool:
	# The dispatch now runs B1 → B3 → B1 → B3 before boarding.
	# Respect the live round clock and cap extensions at one hard shift.
	return p.captured or p.downed or p.death_until>game.state.elapsed or game.phase!="playing" or game.state.remaining<=0. or game.state.elapsed-start>720.

func advance():
	await physics_frame
	if not game.subway.active() and game.world.depth and not game.world.depth.caught(game.state,p):
		var level=Grades.number(p.position)
		if level not in public_decks and absf(p.position.y-Grades.datum(level))<.1: public_decks.append(level)
	# Do not count the station handoff or train motion as walking.
	if p.position.distance_to(previous)<.5 and not game.subway.frozen(): meters+=p.position.distance_to(previous)
	previous=p.position

func platform_step(mark: Vector2) -> bool:
	# Stay on our own side of the centre glass until the flat landing.
	var limit=game.state.elapsed+6.
	while here().distance_to(mark)>.13 and game.state.elapsed<limit and not stopped():
		face(Vector3(mark.x,p.camera.global_position.y,mark.y))
		Input.action_press("forward")
		await advance()
	Input.action_release("forward")
	for i in 9: await advance()
	return check(here().distance_to(mark)<.34 and not stopped(),"walk to the glass manifold "+str(mark))

func clear_return() -> bool:
	# Do not read the seed, valve indices or release the lock in code.
	# Follow the same dashboard, inspect the moving bubbles and the empty
	# tube at the centre of the landing, then use the real handwheel ray.
	var depth=game.world.depth
	# Brake on this very flight. Waiting for a position correction used to
	# carry a sprinting visitor past the new west turning apron.
	for action in ["forward","sprint","crouch"]: Input.action_release(action)
	for i in 9: await advance()
	var leg=Grades.flight(p.position).get("tag",-1)
	if not check(leg in [0,1] and depth.caught(game.state,p),"interlock holds on the approach flight"): return false
	var bank=depth.folds.manifold.banks[leg]
	var centre=bank.sheet.global_transform*Vector3(0.,0.,1.133)
	var aim=Vector2(centre.x,centre.z)
	if not await platform_step(Vector2(aim.x+1.46,aim.y)): return false
	if not await platform_step(aim): return false
	for stroke in 2:
		var display=depth.reading(game.state,p)
		if not check(display.size()>=2 and display[0].begins_with("中间平台"),"read manifold from the shared landing"): return false
		var rising=display[1].ends_with("水位未齐")
		var notice=bank.sheet.global_transform*Vector3(.0,1.789,.14)
		for i in 11: face(notice); await advance()
		var visible=[]
		for row in bank.valves:
			var clue=(row.gauge.visible and row.fish[0].visible) if rising else not row.gauge.visible
			if clue: visible.append(row.key)
		if not check(visible.size()==1,"one visible "+("bubbling" if rising else "dry")+" column"): return false
		var key=visible[0]
		var at=game.world.targets[key].position
		await floor_test.shot("landing-"+str(stroke))
		for i in 9: face(at); await advance()
		if not check(game._near(p,key) and p.aim_target()==key,"reach stopped handwheel "+key): return false
		await key_event(KEY_E,true)
		var limit=game.state.elapsed+1.84
		while not p.station_latched and not stopped() and game.state.elapsed<limit:
			face(at)
			await advance()
		var turned=p.station_latched
		await key_event(KEY_E,false)
		if not check(turned,"complete one handwheel stroke "+key): return false
		for i in 12: await advance()
		if not check(depth.reading(game.state,p)!=display,"water responds to "+key): return false
	return check(not depth.caught(game.state,p) and not stopped(),"water levels agree before leaving the landing")

func brake():
	for action in ["forward","sprint","crouch"]: Input.action_release(action)

func approach(key: String) -> bool:
	var point: Vector3=game.world.targets[key].position
	var next=0.; var stuck=game.state.elapsed; var marker=p.position
	var direction=point
	var door=""
	while not stopped():
		if game.world.depth and game.world.depth.enclosure(game.state,p)=="valve":
			if not await clear_return(): return false
			next=0.; stuck=game.state.elapsed; marker=p.position
		var now=game.state.elapsed
		if marker.distance_to(p.position)>.25: stuck=now; marker=p.position
		var interlocked=door in Interlock.RAIL and game.state.has(Interlock.RAIL[door])
		if now-stuck>(6. if interlocked else 3.5):
			print("STUCK ",key," ",p.position," nav ",direction," head ",guide.route_points.slice(0,6)," aim ",p.aim_target()," threshold ",door," blocked ",game.ui_block)
			break
		if guide.in_reach(p,key,3.):
			brake()
			for i in 10: face(point); await advance()
			var allowed=key!="reception" or game.reception.reachable(p)
			if key=="campaign_service": allowed=game.world.layout.at(p.position).id=="fallback"
			if allowed and p.aim_target()==key and game._near(p,key): return true
			next=0.
		if now>=next:
			guide.refresh()
			if guide.selected!=key:
				print("TRACK CHANGE ",key," -> ",guide.selected)
				break
			guide.update_route()
			var path=guide.route_points
			door=guide.turns.threshold
			direction=guide.waypoint
			# Follow a short tread-by-tread leg around the centre glass.
			# Never look past a live landing turn: even path[0] can be
			# beyond a rail tip the player has not walked around yet.
			if door.is_empty() and not guide.turns.turning and path.size()>1:
				var i=mini(2,path.size()-1)
				if i>1 and not guide.turns.walkable(p.get_world_3d().direct_space_state,p.position,path[i]): i=1
				direction=path[i]+Vector3.UP*1.3
			next=now+.13
		if not door.is_empty() and game._near(p,door):
			var leaf=game.world.doors[door]
			if not leaf.opened or leaf.amount<.78:
				brake()
				for tick in 5: face(game.world.targets[door].position); await advance()
				# The active pressure pair opens its far leaf automatically.
				# Pressing E again here can request a reversal.
				var waiting=door in Interlock.RAIL and game.state.has(Interlock.RAIL[door])
				if not waiting and not leaf.opened and p.aim_target()==door and game._near(p,door):
					await tap(KEY_E)
					print("DOOR ",door," ",leaf.opened)
				if waiting or leaf.opened or p.aim_target()==door:
					next=0.
					continue
		var part=fmod(now,48.)
		if game.state.rules.has("bell") and part>39.3 and part<44.1:
			brake(); stuck=now
		else:
			face(direction)
			var gap=p.position-game.world.layout.GATE
			var quiet=preload("res://scripts/facility_quiet.gd").active(game.state)
			if quiet or (absf(gap.y)<1.84 and absf(gap.x)<1.9 and absf(gap.z)<1.6): Input.action_press("crouch")
			else: Input.action_release("crouch")
			Input.action_press("forward")
			if not quiet and p.position.distance_to(point)>3.5 and Grades.flight(p.position).is_empty() and (door.is_empty() or p.position.distance_to(direction)>4.): Input.action_press("sprint")
			else: Input.action_release("sprint")
		await advance()
	brake()
	return false

func travel(key: String) -> bool:
	guide.refresh()
	if not check(guide.selected==key,"track "+key+" / "+guide.selected): return false
	# The nearer rack can change when crossing the west landing. Select
	# the original job explicitly, just as a traveller can on the compass.
	if key in ["supply_6","supply_9"] and game.storage.sealed_fuse("supply_6") and game.storage.sealed_fuse("supply_9"):
		await tap(KEY_BRACKETRIGHT); await tap(KEY_BRACKETLEFT)
		if not check(guide.manual_target==key and guide.selected==key,"pin first tube "+key): return false
	var ok=await approach(key)
	print("WALK ",key," ",p.position," at ",game.state.elapsed," m ",meters," health ",p.health," exposure ",p.exposure)
	if not ok: await floor_test.shot("failed-"+key)
	return check(ok,"walk to "+key)

func operate(key: String,seconds: float) -> bool:
	if not await travel(key): return false
	while p.inventory.busy(p) and not stopped(): await advance()
	await key_event(KEY_E,true)
	var until=game.state.elapsed+seconds+.45
	var shot=false
	var released=false
	while game.state.elapsed<until and not stopped() and not game.subway.active():
		face(game.world.targets[key].position)
		if key=="campaign_service" and not released and p.station_latched and game.state.get("section_file",{}).has("last_call"):
			released=true
			if not check(p.hold_progress==0 and not game.subway.active(),"last call returns the handle"): return false
			await key_event(KEY_E,false); await floor_test.wait(.2)
			await key_event(KEY_E,true)
			until=game.state.elapsed+seconds+.45
		if not shot and p.hold_progress>seconds*.42:
			shot=true
			await floor_test.shot("working-"+key)
		await advance()
	await key_event(KEY_E,false)
	return check(not stopped() and (game.subway.active() or game.state.searched.has(key) or game.state.facility_done.get(key,false) or game.state.wing_relays.get(key,false) or game.state.get(key+"_done" if key=="archive" else key,false)),"physical hold "+key+" aim "+p.aim_target())

func reach_power(maintenance: bool) -> bool:
	p=game.local_player; guide=game.guidance
	if not check(guide.campaign_facility() and p.is_physics_processing() and game.is_physics_processing() and game.director.automatic and game.monsters.automatic,"live facility and threats"): return false
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true; game.pointer.engaged=true
	previous=p.position; start=game.state.elapsed
	await floor_test.wait(.6)
	await tap(KEY_R); await floor_test.wait(.3)
	var chooser=c.panel_body.find_child("FacilityRouteSwitch",true,false)
	if not check(is_instance_valid(chooser) and chooser.is_visible_in_tree(),"R opens floor plan"): return false
	if guide.prefer_maintenance!=maintenance:
		await click(chooser); await floor_test.wait(.3)
	if not check(guide.prefer_maintenance==maintenance,"chose the requested route on the plan"): return false
	await tap(KEY_R)
	if game.state.rules.has("light") and p.effective_flashlight(): await tap(KEY_F)
	for slot in 2:
		guide.refresh()
		if not check(guide.selected==["supply_9","supply_6"][slot],"tube "+str(slot)): return false
		if not await operate(guide.selected,2.): return false
		if not check(public_decks==[1,2,3] and Grades.number(p.position)==3,"walk B1 to B3 via the B2 landing"): return false
		if not check(p.inventory.amount("fuse",p)==slot+1,"fuse in pack"): return false
	if not await travel("power"): return false
	for i in 3:
		while p.inventory.busy(p) and not stopped(): await advance()
		await tap(KEY_E)
		await floor_test.wait(.15)
	if not check(game.state.fuses_installed,"fit both fuses"): return false
	for digit in game.state.sequence:
		while game.state.elapsed<game.state.repair_next and not stopped(): await advance()
		await tap(KEY_1+int(digit)-1)
	if not check(game.state.power_done,"calibrate supply"): return false
	return true

func drill():
	if not await reach_power(true): return
	for pair in [["campaign_manifest",preload("res://scripts/campaign/transfer_print.gd").EXPOSURE],["facility_inlet",3.],["facility_outlet",4.],["relay_pump",game.world.wing.throw_duration("relay_pump")],["campaign_service",3.]]:
		if not await operate(pair[0],pair[1]): return
	check(game.subway.active() and game.state.campaign_route=="maintenance","arrived at station")
	await floor_test.wait(.4)
	await floor_test.shot("arrival")
	await train()

func move_to(mark: Vector2) -> bool:
	var limit=game.state.elapsed+10.
	while here().distance_to(mark)>.26 and game.state.elapsed<limit and not stopped():
		face(Vector3(mark.x,1.35,mark.y))
		Input.action_press("forward")
		await advance()
	Input.action_release("forward")
	for i in 12: await advance()
	if here().distance_to(mark)>.55:
		print("STATION STOP ",here()," -> ",mark)
		await floor_test.shot("platform-stop")
		return check(false,"station aisle")
	return true

func scan(key: String) -> bool:
	var t=game.state.elapsed
	while (game.state.elapsed<t+.35 or p.inventory.busy(p)) and not stopped():
		face(game.world.targets[key].position)
		await advance()
	if not check(p.aim_target()==key,"aim "+key+" got "+p.aim_target()):
		print("AIM ",key," from ",p.position," to ",game.world.targets[key].position)
		await floor_test.shot("failed-"+key)
		return false
	if key in game.subway.FACTS:
		var timeout=game.state.elapsed+1.5
		while not game.state.metro.inspected.has(key) and game.state.elapsed<timeout:
			face(game.world.targets[key].position)
			await advance()
		return check(game.state.metro.inspected.has(key),"observed without E "+key)
	await key_event(KEY_E,true)
	var until=game.state.elapsed+(2.32 if key in ["metro_skip","metro_depart"] else 1.65)
	while game.state.elapsed<until and not stopped() and game.state.metro.stage=="docked":
		if not game.world.targets.has(key): break
		face(game.world.targets[key].position)
		await advance()
	await key_event(KEY_E,false)
	return true

func train(route: String="maintenance"):
	# A rendered crossing still owns keyboard input when the authority
	# has already placed us at the station. Respect the same fence as R.
	var loader=game.campaign_loading
	var deadline_ms=Time.get_ticks_msec()+15000
	while (loader.busy or loader.foreground_claimed or game.ui_block or game.subway.frozen()) and not stopped() and Time.get_ticks_msec()<deadline_ms:
		await process_frame
	if not check(not stopped() and not loader.busy and not loader.foreground_claimed and not game.ui_block and not game.subway.frozen(),"station handed back ticket controls"): return
	var m=game.state.metro
	await tap(KEY_R)
	if not check(game.hud.rules_visible and not c.panel.visible,"R shows unpunched ticket without a phone"): return
	await floor_test.shot("unpunched")
	var stand=here()
	Input.action_press("forward")
	for i in 12: await advance()
	Input.action_release("forward")
	if not check(stand.distance_to(here())<.05,"reading the ticket blocks movement"): return
	await tap(KEY_ESCAPE)
	if not check(not game.hud.rules_visible,"put ticket away"): return
	if not await move_to(Vector2(-5.9,60.5)): return
	for attempt in 3:
		while m.stage=="arriving" and not stopped(): await advance()
		if not check(m.stage=="docked" and m.inspected.is_empty(),"new train clears the three stamps"): return
		game.guidance.refresh()
		if not check(game.guidance.selected==("metro_register" if attempt==0 else "metro_destination") and not game.subway.Pass.mismatch(m),"unseen service has no verdict"): return
		if attempt==0:
			if not await scan("metro_register"): return
			if not check(m.verified.get("p"+str(p.peer_id),false),"registered my signature"): return
		if not await move_to(Vector2(-.55,52)): return
		var good=true
		for target in [["metro_destination",52.],["metro_window",49.],["metro_lights",45.]]:
			if not await move_to(Vector2(-.55,target[1])) or not await scan(target[0]): return
			if not check(m.inspected.has(target[0]),"checked "+target[0]): return
			var expected=game.subway.Pass.VALID[game.subway.FACTS.find(target[0])]
			if game.subway.Pass.observed(m,target[0])!=expected:
				good=false
				game.guidance.refresh()
				if not check(game.guidance.selected=="metro_skip","first visible mismatch routes to dispatcher"): return
				break
		if attempt==0: await floor_test.shot("dispatcher")
		await tap(KEY_R)
		await floor_test.wait(.2); await floor_test.shot("punched-"+str(m.cycle))
		await tap(KEY_R)
		if good: break
		if not await move_to(Vector2(-.55,52.8)) or not await move_to(Vector2(-4.45,52.8)): return
		if not await scan("metro_skip"): return
		if not check(m.stage=="arriving","called the next train"): return
	if not check(not game.subway.unsafe_train() and m.inspected.size()==3 and m.rejected==m.cycle-1 and m.cycle<=3,"selected by punched observations, including a genuine first service"): return
	var nurse={}
	for actor in m.actors:
		var key="person_n"+str(actor.id)
		if not await move_to(Vector2(actor.pos.x+1.6,actor.pos.z)) or not await scan(key): return
		if not check(not actor.sample.is_empty() and m.escort<0,"sample only "+key): return
		await floor_test.shot("strip-"+str(actor.id))
		if actor.sample!=m.reference: nurse=actor
	if not check(not nurse.is_empty(),"one independent pulse"): return
	game.guidance.refresh()
	if not check(game.guidance.selected=="choose_nurse" and not game.world.targets.has(game.guidance.selected),"the compass does not choose an escort"): return
	await tap(KEY_R); await floor_test.wait(.21); await floor_test.shot("pulses"); await tap(KEY_ESCAPE)
	if not await move_to(Vector2(nurse.pos.x+1.6,nurse.pos.z)): return
	for i in 15:
		face(game.world.targets["person_n"+str(nurse.id)].position); await advance()
	await tap(MOUSE_BUTTON_LEFT); await floor_test.wait(.25)
	if not check(m.escort==nurse.id,"左键 gives the one stub to the independent pulse"): return
	await floor_test.shot("escort")
	game.guidance.refresh()
	if not check(game.guidance.selected=="metro_depart","matched ticket routes to departure after signatures"): return
	if not await move_to(Vector2(-.4,52)) or not await move_to(Vector2(3.15,52)): return
	if not check(game.subway.onboard(p.position),"walked across threshold"): return
	var deadline=game.state.elapsed+18.
	while m.actors[m.escort].mode!="boarded" and game.state.elapsed<deadline: await advance()
	if not await move_to(Vector2(3.,53.1)) or not await scan("metro_depart"): return
	if not check(m.stage=="departing","verified party departed"): return
	while game.phase=="playing" and game.state.elapsed<deadline+10: await advance()
	await floor_test.wait(.5); await floor_test.shot("closed")
	var saved=c.State.new()
	print("WALK END ",meters," elapsed ",game.state.elapsed-start," hp ",p.health)
	check(game.phase=="result" and game.state.result=="success" and saved.load_game(c.model.save_path) and saved.data.stage=="complete" and saved.data.route==route and saved.data.get("facility_closeout",{}).get("transfer_aboard",0)==1 and saved.data.facility_closeout.get("signature_refused",0)==m.actors.size()-1,"complete via physical travel, persisted to disk")

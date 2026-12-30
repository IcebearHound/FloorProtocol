extends "./qa_v6_door_network.gd"
## Two real peers. Start with a reported incident at the intercom.
## --section (host only) continues with paired landings return windows and the telephone ring.
## Add --counterfoil on the host for the west-main door and two-person desk.
## Only stage the pair at the approach to each area. After that, all moves,
## turns, stamps and interactions go through the two real controllers.
func run():
	var session=Transfer.new()
	session.name="TransferNetworkProbe"
	root.add_child(session)

class Transfer extends Probe:
	const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
	const Car=preload("res://scripts/campaign/dispatch_car.gd")
	const InputView=preload("res://dev/qa_five_day_continuous.gd").ReviewPointer
	const Guard=preload("res://scripts/player_motion_guard.gd")
	const Depth=preload("res://scripts/campaign/safe07_vertical.gd")
	const Line=preload("res://scripts/campaign/safe07_circuit.gd")
	const Windows=preload("res://scripts/campaign/safe07_refund.gd")
	const GUEST_START=Vector3(5.83,-2.1,-18.79)
	var port:int
	var folder:String

	func _ready():
		host="--transfer-host" in OS.get_cmdline_user_args()
		port=int(OS.get_environment("FLOOR_PROTOCOL_QA_PORT"))
		folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
		if folder.is_empty() or port<=1024 or port>65535: get_tree().quit(2); return
		game=preload("res://dev/qa_isolated_game.gd").new()
		game.name="FloorProtocol"
		get_tree().root.add_child(game)
		await get_tree().process_frame; await get_tree().process_frame
		c=game.campaign
		c.model.save_path="user://qa-linked-lift.json"
		game.reconnect_token=("qa-lift-host" if host else "qa-lift-guest").sha256_text()
		game.display_name="乘员甲" if host else "乘员乙"
		game.pointer=InputView.new(); game.pointer.game=game; game.pointer.focused=true
		if not host:
			game.join_game("127.0.0.1:"+str(port))
			if not await wait_for(started,245.): check(false,"guest enters hall"); await finish(); return
			ready_peer.rpc_id(1)
			if not await wait_for(func():return done,350.): check(false,"host completes route"); await finish()
			return
		game.listen_port=port
		game.boot_args.append("--host-test")
		game.host_game()
		game.boot_args.remove_at(game.boot_args.size()-1)
		if game.phase!="lobby": check(false,"loopback lobby available"); await finish(); return
		FileAccess.open(folder.path_join("listening"),FileAccess.WRITE).store_string("ready")
		if not await wait_for(func():return game.roster.size()==2,150.): check(false,"guest joins"); await finish(); return
		c.model.begin_five_day(26141001)
		c.model.transition("morning")
		for record in ["list","log","alarm"]: c.model.act("morning",record)
		c.model.save_game()
		await game.campaign_loading.begin(true)
		if not await wait_for(func():return started() and other>1 and c.ready_peers.has(other),260.):
			check(false,"both peers received the same call")
			await finish()
			return
		await exercise()
		finish_remote.rpc_id(other)
		await get_tree().create_timer(.6).timeout
		await finish()

	func started() -> bool:
		return c.active and not c.receiving_boot and not game.campaign_loading.busy and c.public.has("safe07_dispatch") and is_instance_valid(game.local_player) and is_instance_valid(c.safe07.transfer) and c.safe07.transfer.stop.collision_layer==0

	func walk(to: Vector3) -> bool:
		var p=game.local_player
		var end=Time.get_ticks_msec()+12000
		while Time.get_ticks_msec()<end:
			var diff=to-p.global_position; diff.y=0
			if diff.length()<.19: break
			p.yaw=atan2(-diff.x,-diff.z); p.pitch=0.
			Input.action_press("forward")
			await get_tree().physics_frame
		Input.action_release("forward")
		await get_tree().physics_frame
		print("CAR WALK ",p.peer_id," ",p.global_position," -> ",to)
		return p.global_position.distance_to(to)<.42

	func exercise():
		var a=c.ORIGIN+Hall.LIFT
		c.rehouse_player(1,a+Vector3(.54,0,1.4))
		c.rehouse_player(other,a+Vector3(-.54,0,1.4))
		await get_tree().create_timer(.58).timeout
		check(await walk(a+Vector3(.54,0,-1.67)),"host walks across the actual sill")
		await get_tree().create_timer(1.87).timeout
		var call=c.public.safe07_dispatch
		check(call.party==2 and call.aboard==1 and not call.has("full_at") and c.safe07.transfer.stop.collision_layer==0,"one body cannot shut the doors on the other player")
		board.rpc_id(other)
		if not await wait_for(func():return game.state.has("intake_arrival") and acknowledgments.get("arrived",false),85.):
			check(false,"both peers change floors"); return
		var s=game.state
		check(s.intake_arrival.count==2 and game.local_player.position.distance_to(Car.LANDING+Vector3(-.54,0,1.67))<.39,"both passenger offsets survive on host")
		check(await walk(Car.LANDING+Vector3(-.54,0,-2.43)),"host steps out on 07")
		await get_tree().create_timer(1.7).timeout
		check(not s.intake_arrival.has("trip_at") and c.facility_story.landing.stop.collision_layer==0,"a guest still in the cabin holds the light curtain")
		leave_car.rpc_id(other)
		if not await wait_for(func():return acknowledgments.has("trip"),55.): check(false,"the guest sees the trip"); return
		check(acknowledgments.trip and s.intake_arrival.has("trip_at") and c.facility_story.landing.stop.collision_layer!=0,"the lobby relocks after both peers have left")
		check(absf(acknowledgments.get("clock",0.)-s.intake_arrival.trip_at)<.01,"the trip has one authoritative clock")
		if "--section" in OS.get_cmdline_user_args() and failures.is_empty(): await section()

	@rpc("authority","call_remote","reliable")
	func board():
		var a=c.ORIGIN+Hall.LIFT
		check(c.public.safe07_dispatch.aboard==1 and not c.public.safe07_dispatch.has("full_at"),"guest can wait outside the open doors")
		check(await walk(a+Vector3(-.54,0,-1.67)),"guest walks into the car")
		var ready=await wait_for(func():return not c.active and game.state.has("intake_arrival") and c.facility_story.landing.stop.collision_layer==0,75.)
		check(ready and game.local_player.position.distance_to(Car.LANDING+Vector3(.54,0,1.67))<.39,"guest reaches the lower car at the same offset")
		ack.rpc_id(1,"arrived",ready)

	@rpc("authority","call_remote","reliable")
	func leave_car():
		check(not game.state.intake_arrival.has("trip_at"),"trip waits for the last peer")
		check(await walk(Car.LANDING+Vector3(.54,0,-2.54)),"guest walks out of the car")
		var tripped=await wait_for(func():return game.state.elapsed>game.state.intake_arrival.get("trip_at",INF)+.41,30.)
		check(tripped and c.facility_story.landing.stop.collision_layer==1 and c.facility_story.landing.fault.quiet(game.state),"guest receives the locked-door incident")
		report_clock.rpc_id(1,game.state.intake_arrival.get("trip_at",-10.))
		ack.rpc_id(1,"trip",failures.is_empty())

	@rpc("any_peer","call_remote","reliable")
	func report_clock(at: float):
		if multiplayer.get_remote_sender_id()==other: acknowledgments.clock=at

	func stage(id: int,at: Vector3,yaw: float):
		var p=game.players[id]
		Guard.place(p,at+Vector3.UP*.063,yaw)
		p.face_yaw(yaw)
		p.position_revision+=1

	func look(yaw: float,pitch:=.0):
		var p=game.local_player
		p.yaw=yaw; p.pitch=pitch; p.face_yaw(yaw)

	func marks(tag: String) -> Dictionary:
		# A guest gets a new state dictionary on every snapshot.
		return game.state.get("imprints",{}).get(tag,{})

	func reported(tag: String) -> bool:
		var received=await wait_for(func():return acknowledgments.has(tag),41.)
		var ok=received and acknowledgments[tag]
		check(ok,"paired observation: "+tag)
		return ok

	func section():
		var s=game.state
		var depth=game.world.depth
		# Isolate the spatial rules, not the players, clock or snapshot loop.
		game.director.automatic=false; game.monsters.automatic=false
		s.monsters=[]; s.rules=[]; s.night_phase="calm"; s.mimic_active=false
		if not await wait_for(func():return not c.facility_story.landing.fault.quiet(s),25.):
			check(false,"trip ends before examining the gauges"); return
		stage(1,Vector3(5.83,-2.1,-17.23),PI*.5)
		stage(other,GUEST_START,PI*.5)
		descend.rpc_id(other)
		if not await reported("reflected"): return
		check(marks("notices").has("valve") and Depth.File.transcript(s,1).has("measure:print:valve"),"host can reread the guest's sheet without facing it")
		check(depth.isolated(game) and marks("water").get("stage",-1)==0,"both peers held by the same unsolved riser")
		var budget=s.remaining
		var clock=s.elapsed
		if not await operate(true): return
		check(s.elapsed>clock+.5 and is_equal_approx(budget,s.remaining),"all caught: time passes, departure clock stays put")
		if not c.facility_story.checkpoint(): check(false,"rolling checkpoint at a half-open interlock"); return
		var copy=bytes_to_var(Marshalls.base64_to_raw(c.model.data.facility_snapshot))
		Depth.resume(copy)
		check(copy.imprints.water.stage==1 and copy.imprints.water.has("stilled") and copy.imprints.get("notices",{}).has("valve") and not copy.imprints.has("seams"),"checkpoint restores valve position without replaying remote movement")
		complete_stroke.rpc_id(other)
		if not await reported("equalised"): return
		check(marks("water").has("restored") and not depth.isolated(game),"guest frees both players on host")
		check(await wait_for(func():return marks("walks").is_empty(),4.),"both players regain the public stair before leaving")
		if not failures.is_empty(): return
		await returns()
		if failures.is_empty(): await exchange()
		if failures.is_empty() and "--counterfoil" in OS.get_cmdline_user_args(): await counterfoil()

	@rpc("authority","call_remote","reliable")
	func descend():
		var p=game.local_player
		if not await wait_for(func():return p.position.distance_to(GUEST_START)<.2):
			ack.rpc_id(1,"reflected",false); return
		var initial=p.position_revision
		look(PI*.5)
		Input.action_press("forward")
		var crossed=await wait_for(func():return p.position.x<1.34 and marks("water").has("leg"),8.)
		Input.action_release("forward")
		check(crossed and p.position_revision==initial and sin(p.yaw)>.87 and game.world.depth.caught(game.state,p),"guest descends without a camera turn or revision")
		if crossed:
			check(await walk(Vector3(.82,-4.2,-18.79)),"west apron is walkable")
			check(await walk(Vector3(.82,-4.2,-16.27)),"turn by walking around the glass")
			check(await walk(Vector3(5.83,-6.3,-16.27)),"the next flight really descends")
			check(p.position_revision==initial,"continued for twelve more steps without a correction")
			check(await walk(Vector3(.82,-4.2,-16.27)),"climb to the return apron")
			check(await walk(Vector3(.82,-4.2,-18.79)),"round the west landing")
			check(await walk(Vector3(5.83,-2.1,-18.79)),"back to the handwheel by walking")
			check(await walk(Vector3(5.83,-2.1,-17.83)),"guest stands to the other side of the valve plate")
			var sheet=game.world.depth.folds.manifold.banks[0].sheet
			var offset=sheet.transform*Vector3(0.,2.229,.064)-p.camera.global_position
			look(atan2(-offset.x,-offset.z),atan2(offset.y,Vector2(offset.x,offset.z).length()))
			check(await wait_for(func():return marks("notices").has("valve"),3.),"guest holds flyer in view; receipt comes back on ordinary snapshot")
		ack.rpc_id(1,"reflected",failures.is_empty())

	func operate(rising: bool) -> bool:
		var folds=game.world.depth.folds
		var stage_before=0 if rising else 1
		if not await wait_for(func():return marks("water").get("stage",-1)==stage_before and folds.flows[0].skin.get_shader_parameter("volume")>.9 and game.world.depth.spans.view==0):
			check(false,"water covers the stair before the valve stroke"); return false
		await get_tree().process_frame
		var seen=[]
		for row in folds.manifold.banks[0].valves:
			var chosen=(row.gauge.visible and row.fish[0].visible) if rising else not row.gauge.visible
			if chosen: seen.append(row.key)
		if seen.size()!=1:
			check(false,"one distinct column on each peer"); return false
		return await pull(seen[0],func():return marks("water").get("stage",-1)==stage_before+1)

	func pull(key: String,finished: Callable) -> bool:
		var p=game.local_player
		var aim=game.world.targets[key].position
		var delta=aim-p.camera.global_position
		look(atan2(-delta.x,-delta.z),atan2(delta.y,Vector2(delta.x,delta.z).length()))
		if not await wait_for(func():return p.aim_target()==key and game._near(p,key),3.):
			check(false,"physical target ray "+key); return false
		Input.action_press("interact")
		var moved=await wait_for(finished,5.)
		Input.action_release("interact")
		check(moved,"controller hold reaches host: "+key)
		return moved

	@rpc("authority","call_remote","reliable")
	func complete_stroke():
		var complete=await operate(false)
		check(complete and not game.world.depth.caught(game.state,game.local_player),"guest sees all gauges refill and route released")
		ack.rpc_id(1,"equalised",failures.is_empty())

	func returns():
		var entrance=Windows.place(2)+Vector3(.56,0,.48)
		var guest=entrance+Vector3.FORWARD
		stage(1,entrance,-PI*.5)
		stage(other,guest,-PI*.5)
		take_number.rpc_id(other,guest)
		if not await cross_to(4): return
		if not await reported("03"): return
		check(marks("refund").get("step",-1)==1 and game.world.depth.isolated(game),"guest alone cancels 03 while host faces away")
		look(.0)
		if not await wait_for(func():return marks("refund").get("step",0)==2,4.):
			check(false,"host cancels 02 without repeating 03"); return
		last_number.rpc_id(other)
		if not await reported("01"): return
		check(returned() and Windows.phase(game.players[other].position)<6.,"both players inside the restored corridor on host")
		if not failures.is_empty(): return
		collect_stub.rpc_id(other)
		if not await reported("04"): return
		var file=Depth.File
		check(marks("refund").has("claimed") and file.witness(game.state,file.SECOND) and file.transcript(game.state,1).has("measure:stub"),"host files the original pulled by guest")

	# Neither client is handed a code. The host reads the first three,
	# the guest approaches the last one backwards round the exchange.
	func exchange():
		var hall=Line.centre(0)+Vector3(0,0,7.14)
		stage(1,hall+Vector3.RIGHT*.51,.0)
		stage(other,hall+Vector3.LEFT*.51,.0)
		clockwise.rpc_id(other)
		if not await cross_wire(0.,1,0.): return
		var center=Line.centre(1)
		if not await listen(1,0): return
		if not await walk(center+Vector3(5.,0,5.)) or not await listen(1,1): return
		if not await walk(center+Vector3(5.,0,-5.)) or not await listen(1,2): return
		if not await reported("last extension"): return
		var logbook=marks("ring")
		check(logbook.lines==Line.code(game.state) and game.world.depth.isolated(game),"players at opposite sides of the glass share four letters")
		if not failures.is_empty(): return
		call_back.rpc_id(other)
		if not await reported("return call"): return
		var s=game.state
		check(marks("ring").has("closed") and not game.world.depth.isolated(game),"guest's fourth press returns the pair")
		check(Line.room_index(game.players[other].position)==0 and Line.room_index(game.local_player.position)==0,"both peers on the four-sided floor")
		check(Depth.File.signed(s) and Depth.File.transcript(s,1).has("measure:patchlog"),"two receipts, one time, no proxy repairs")

	func cross_wire(direction: float,section: int,expected: float) -> bool:
		var p=game.local_player
		var revision=p.position_revision
		look(direction)
		Input.action_press("forward")
		var entered=await wait_for(func():return Line.room_index(p.position)==section and p.position_revision>revision,5.)
		Input.action_release("forward")
		var intact=entered and cos(p.yaw-expected)>.96 and game.world.depth.caught(game.state,p)
		check(intact,"seam changes only floor and measured angle: "+str([direction,expected]))
		return intact

	func listen(section: int,edge: int) -> bool:
		var n=Line.SIDES[section][edge]
		var window=Line.face(section,edge)
		var position=window*Vector3(-.67,0,1.46)
		if not await walk(position):
			check(false,"approach "+str(n)); return false
		var delta=window*Vector3(-1.595,1.596,.242)-game.local_player.camera.global_position
		look(atan2(-delta.x,-delta.z),atan2(delta.y,Vector2(delta.x,delta.z).length()))
		var got=await wait_for(func():return marks("ring").get("lines","____")[n-1]!="_",5.)
		check(got,"listen 0"+str(n))
		return got

	@rpc("authority","call_remote","reliable")
	func clockwise():
		var p=game.local_player
		var center=Line.centre(2)
		var staged=await wait_for(func():return Line.room_index(p.position)==-1 and absf(p.position.z-Line.centre(0).z-7.14)<.22,5.)
		if not staged or not await cross_wire(.0,1,0.) or not await cross_wire(PI*.5,2,PI*.5):
			ack.rpc_id(1,"last extension",false); return
		if not await walk(center+Vector3(-5.,0,5.)) or not await walk(center+Vector3(-5.,0,-5.)):
			ack.rpc_id(1,"last extension",false); return
		if not await listen(2,2) or not await cross_wire(-PI*.5,1,0.) or not await cross_wire(PI,2,PI*.5):
			ack.rpc_id(1,"last extension",false); return
		var arrived=await walk(center+Vector3(-5.,0,-5.)) and await walk(center+Vector3(-5.12,0,0.))
		ack.rpc_id(1,"last extension",arrived and failures.is_empty())

	@rpc("authority","call_remote","reliable")
	func call_back():
		var p=game.local_player
		if not await wait_for(func():return not marks("ring").get("lines","____").contains("_"),5.):
			ack.rpc_id(1,"return call",false); return
		var pattern=marks("ring").lines
		for k in 4:
			var release=await wait_for(func():return not p.station_latched and game.state.elapsed>=marks("ring").get("next_at",.0),3.)
			var want=pattern.left(k+1)
			if not release or not await pull(Line.KEYS[int(pattern[k])],func():return marks("ring").get("sent","")==want):
				ack.rpc_id(1,"return call",false); return
		var arrived=await wait_for(func():return Line.room_index(p.position)==0 and game.world.depth.exchange.call_slip.visible,6.)
		check(arrived and marks("ring").has("closed") and not game.world.depth.caught(game.state,p),"first window returns on guest")
		ack.rpc_id(1,"return call",failures.is_empty())

	func cross_to(bay: int) -> bool:
		var p=game.local_player
		look(-PI*.5)
		Input.action_press("forward")
		var revision=p.position_revision
		var crossed=await wait_for(func():return Windows.phase(p.position)>3. and game.world.depth.caught(game.state,p),7.)
		Input.action_release("forward")
		check(crossed and p.position_revision==revision and Windows.phase(p.position)<4.5,"third window continues directly into fourth")
		if not crossed: return false
		var reached=await walk(Windows.place(bay)+Windows.MARK)
		look(PI)
		check(reached,"walk to footprint "+str(1+bay%3))
		return reached

	@rpc("authority","call_remote","reliable")
	func take_number(entrance: Vector3):
		if not await wait_for(func():return game.local_player.position.distance_to(entrance)<.2):
			ack.rpc_id(1,"03",false); return
		if await cross_to(5):
			look(.0)
			check(await wait_for(func():return marks("refund").get("step",-1)==1,5.),"guest sees their stamp on 03")
		ack.rpc_id(1,"03",failures.is_empty())

	func returned() -> bool:
		var u=Windows.phase(game.local_player.position)
		return marks("refund").has("released") and marks("walks").is_empty() and u>.0 and u<6. and not game.world.depth.refund.bulkhead.disabled

	@rpc("authority","call_remote","reliable")
	func last_number():
		check(await wait_for(func():return marks("refund").get("step",-1)==2,5.),"guest sees host stamp on 02")
		check(await walk(Windows.place(3)+Windows.MARK),"guest walks back past their partner")
		look(.0)
		check(await wait_for(returned,6.),"guest sees six bays and the closed end after 01")
		ack.rpc_id(1,"01",failures.is_empty())

	@rpc("authority","call_remote","reliable")
	func collect_stub():
		var chute=game.world.depth.refund.feed
		check(await walk(Windows.END+Vector3.LEFT*1.23),"guest approaches the fourth window on the restored floor")
		check(await wait_for(func():return chute.field.collision_layer==4 and chute.original.visible,5.),"04 has a real slip after the fourth press")
		if failures.is_empty():
			await pull(Depth.File.FOURTH,func():return marks("refund").has("claimed"))
			check(await wait_for(func():return not chute.original.visible and chute.duplicate.visible and chute.field.collision_layer==0,4.),"guest sees the inside carbon, cannot take another")
		ack.rpc_id(1,"04",failures.is_empty())

	# Use both receipts actually earned above, then stage at the approaches
	# to the two fixtures. The separate contact-printer walk is in Section.
	func counterfoil():
		var file=game.state.section_file
		var wall=Depth.Levels.ground(-19.81,-60.)
		var watch=wall+Vector3.BACK*.58
		stage(1,wall+Vector3.FORWARD*.48,PI*.5)
		stage(other,watch,PI*.5)
		watch_opening.rpc_id(other,watch)
		look(PI*.5)
		var ready=await wait_for(func():return file.get("readers",[]).has(1) and file.get("readers",[]).has(other) and game.state.elapsed-file.knock>.93,8.)
		if not ready: check(false,"both players examined the same seal"); return
		look(-PI*.5)
		if not await reported("watched opening"): return
		check(file.has("opened"),"the other witness could keep watching")
		var id=Depth.File.Admission.holder(game.state)
		if id not in [1,other]: check(false,"one playout wristband belongs to this pair"); return
		for peer in [1,other]:
			var key=Depth.File.KEYS[1] if peer==id else Depth.File.PALM
			var slot=game.world.targets[key].position
			stage(peer,Depth.Levels.ground(slot.x,slot.z-1.38),PI)
		desk_remote.rpc_id(other)
		var signed=await desk_stroke()
		if not await reported("countersign"): return
		check(signed and file.get("choice","")=="sign" and not file.has("offer"),"one countersigned receipt on host")

	@rpc("authority","call_remote","reliable")
	func watch_opening(at: Vector3):
		if not await wait_for(func():return game.local_player.position.distance_to(at)<.25,5.):
			ack.rpc_id(1,"watched opening",false)
			return
		look(PI*.5)
		var raised=await wait_for(func():return game.state.section_file.has("opened") and game.world.depth.records.panel.position.y> -5.7,11.)
		ack.rpc_id(1,"watched opening",raised and sin(game.local_player.yaw)>.9)

	@rpc("authority","call_remote","reliable")
	func desk_remote():
		var signed=await desk_stroke()
		ack.rpc_id(1,"countersign",signed and failures.is_empty())

	func desk_stroke() -> bool:
		var p=game.local_player
		if not await wait_for(func():return game.state.section_file.has("at_desk") and Depth.File.at_counter(p.position),7.):
			check(false,"both local bodies arrive at the glass"); return false
		var mine=Depth.File.Admission.holder(game.state)==p.peer_id
		var glass=game.world.depth.records.glass
		var visible=await wait_for(func():return glass.impression==int(mine) and glass.mist.visible and glass.names[0].text==Depth.File.October.resident(game.state),6.)
		check(visible,"viewer-specific pane, shared public name")
		var key=Depth.File.KEYS[1] if mine else Depth.File.PALM
		var offset=game.world.targets[key].position-p.camera.global_position
		look(atan2(-offset.x,-offset.z),atan2(offset.y,Vector2(offset.x,offset.z).length()))
		if not await wait_for(func():return not p.station_latched and p.aim_target()==key and game._near(p,key),4.):
			check(false,"control under the proper hand "+key); return false
		if not mine:
			var ready=await wait_for(func():return game.state.elapsed-game.state.section_file.get("offer",{}).get("at",INF)>Depth.File.SETTLE+.18,8.)
			if not ready: check(false,"witness sees a fresh offer"); return false
			check(game.state.section_file.offer.actor!=p.peer_id and not game.state.section_file.has("choice"),"preview reaches witness before commitment")
		Input.action_press("interact")
		var signed=await wait_for(func():return game.state.section_file.get("choice","")=="sign",10.)
		Input.action_release("interact")
		check(signed,"both controllers complete the same selection "+key)
		return signed

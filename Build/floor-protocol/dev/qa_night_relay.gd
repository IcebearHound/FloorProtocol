extends "res://dev/qa_kit_relay.gd"
## Skip the decoy together. The conductor takes the host; the guest must
## ride back, survive a different station and recover the body before release.
## Two real games, separate controls. The setup skips only the pre-existing
## desk and seated ride; platform_release and station_relay cover them.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Trip=preload("res://dev/qa_night_trip.gd")
var guest_id:int
var e
var journey

func wait_for(condition: Callable,label: String,seconds: float=120.) -> bool:
	# Two cold editor processes may each build the whole city. Only
	# extend the lobby timeout, never gameplay or the film barrier.
	if label in ["guest sees saved scene","both players in a new game"]: seconds=600.
	return await super.wait_for(condition,label,seconds)

func j() -> Dictionary:
	return c.public.five_day.world.get("evacuation",{}).get("junction",{})

func row(id: int) -> Dictionary:
	return j().get("people",{}).get(journey.identity(id),{})

func setup_trip():
	var setup=preload("res://dev/preview_metro.gd").new()
	setup.place_at_dawn(c)
	setup.free()
	var s=e.state()
	var f=c.model.data.five_day
	for id in ["batch","route","answer","terminal","train","medical","board"]: f.done[id]=true
	s.junction=Line.make(0)
	s.sources.callback.registry[c.member_tokens[guest_id]]=true
	e.effect("E-02","train",1)
	e.effect("E-02","medical",1)
	preload("res://scripts/campaign/physical_items.gd").effect(c.five_day,"E-02","medical",1)
	e.effect("E-02","board",1)
	# Both seeds 0 and 1 lead to the ward and kiln. Use the actual
	# manifest order, not an assumption about ENet player insertion.
	s.junction.seed=s.manifest.keys().find(c.member_tokens[1])
	Trip.after_consultation(s)
	s.ride_seconds=34.25
	e.initialize()
	for id in game.players: e.restore_passenger(id)
	c.five_day.commit()

func report(reason: String):
	print("TETHER ",side," ",reason," phase=",p.rail_phase," position=",p.position," ptr=",game.pointer.gameplay()," blocked=",game.ui_block,
		" interlock=",j().get("turnback",{})," passenger=",row(p.peer_id)," partner=",row(guest_id if host else 1)," hp=",p.health," spectator=",game.spectator.target_id," left=",p.rescue_left,
		" epoch=",c.session_clock_epoch," ready=",c.arrival_epoch," screen=",journey.lens.key if is_instance_valid(journey.lens) else "-")

func until(test: Callable,label: String,sec: float=20.) -> bool:
	if await wait_for(test,label,sec): return true
	report(label)
	return false

# Both screens show the same live carriage, but only the arrival spectates.
func aboard_view() -> bool:
	var seat=row(guest_id)
	var lens=journey.lens
	if seat.get("phase","")!="stop" or not is_instance_valid(lens) or not lens.visible: return false
	if lens.key!=journey.identity(guest_id)+"-"+str(int(seat.serial)) or lens.guide.watching!=host: return false
	if host:
		return p.rail_phase==Line.SAFE and game.spectator.active and game.spectator.target_id==guest_id and game.spectator.camera.current and not p.camera.current
	return p.rail_phase=="stop" and not game.spectator.active and p.camera.current and journey.serial==seat.serial and game.pointer.gameplay() and not game.ui_block

func stride(condition: Callable,label: String,action: String="forward") -> bool:
	var tick=func():
		Input.action_press(action)
		return condition.call()
	var ok=await until(tick,label,24.)
	Input.action_release(action)
	return ok

func retrieve() -> bool:
	if not await until(func():return p.rail_phase=="witness","watch a real passenger being dragged off"): return false
	if not await until(func():return row(guest_id).age>=1.73,"see the grip close"): return false
	await shot("witness")
	if not await until(func():return p.rail_phase=="call","return service is holding its doors"): return false
	check(j().turnback.victim==journey.identity(1) and j().film.is_empty(),"both screens agree on the prisoner")
	await shot("call")
	await take(KEY_R)
	if not await until(func():return p.rail_phase=="reverse","R boards rather than teleporting to the patient"): return false
	await shot("reverse")
	if not await until(func():return p.rail_phase=="escape","the car opens at the other station"): return false
	check(row(1).room!=row(guest_id).room and j().rooms[row(guest_id).room].kind=="kiln","different live rooms")
	var other=Trip.new()
	var kiln=func():
		if p.rail_phase=="lock": return true
		other.advance(c)
		return false
	var through=await until(kiln,"run through the kiln before looking for the body",58.)
	other.release()
	if not through: return false
	if not await until(func():return game.players[1].fully_dead(),"patient chooses to give up"): return false
	await shot("outside")
	await take(KEY_R)
	if not await until(func():return p.rail_phase=="escape" and row(guest_id).get("to_lock",false),"take the rescue passage to the correct branch"): return false
	check(row(1).room==row(guest_id).room and not c.vitals.can_reach(p,game.players[1]),"start at that station, not on the body")
	await take(KEY_E)
	check(not p.revive_target,"cannot revive from a distant seat")
	if not await stride(func():return c.vitals.can_reach(p,game.players[1]),"reach the patient by walking down the corridor"): return false
	await shot("body")
	await take()
	if not await until(func():return not p.recall_dials.is_empty(),"start actual revival task"): return false
	await shot("revival")
	for i in 3:
		var n=p.recall_dials[i]
		for k in mini(n,8-n): await take(KEY_A if n<=4 else KEY_D)
		if not await until(func():return not p.recall_dials.is_empty() and p.recall_dials[i]==0,"align ring "+str(i)): return false
		await take()
		if not await until(func():return p.recall_dials.is_empty() or p.recall_dials[3]==i+1,"lock "+str(i)): return false
	return true

# setup_trip deliberately keeps the bridge checkpoint from older saves.
func station_wipe():
	var epoch=c.session_clock_epoch
	await take(KEY_E)
	if not await until(func():return p.rail_phase=="escape","step off at the wrong station"): return
	if not await join_at("wrong-station"): return
	if host:
		c.vitals.down(p,{},true)
		await create_timer(1.5).timeout
		check(not c.failure and p.fully_dead() and not game.players[guest_id].downed,"one death still allows rescue")
		c.vitals.down(game.players[guest_id],{},true)
	if not await until(func():return c.failure and c.modal_key=="failure","team wipe on both screens"): return
	if not await join_at("wipe"): return
	if host: c.request("retry")
	var both_ready=func():
		if c.session_clock_epoch<=epoch or c.receiving_boot or game.campaign_loading.busy: return false
		return c.ready_peers.has(guest_id) if host else c.arrival_epoch==c.session_clock_epoch
	if not await until(both_ready,"both peers loaded the new round",180.): return
	await step(12)
	if not check(not c.failure and journey.choosing(c.public.five_day),"both clients see the waiting task"): return
	var s=c.public.five_day.world.evacuation
	check(not s.boarded and s.manifest.is_empty() and not s.has("seats") and not s.has("walkers") and s.ride_seconds==0.,"no stale ride")
	check(j().crew.size()==2 and j().people.is_empty() and j().rooms.is_empty() and j().turnback.is_empty(),"same two tickets, no encounter")
	check(p.rail_phase=="" and not p.traversing and p.collision_mask==9 and not p.downed and p.health>0 and not game.spectator.active,"alive and walking")
	check(p.global_position.distance_to(c.ORIGIN+e.entry)<3.,"both peers at door 07")
	if host:
		check(p.position.distance_to(game.players[guest_id].position)>.54,"separate landing slots")
		check(c.model.valid(c.model.data) and journey.choosing(c.model.data.checkpoint.five_day),"waiting checkpoint replaces old bridge checkpoint")
	await shot("waiting")
	await join_at("exit")

func play_scene():
	if not await wait_for(func():return game.players.size()==2 and (host or c.arrival_epoch==c.session_clock_epoch),"two local games ready",45.): return
	guest_id=game.players.keys().filter(func(id):return id!=1)[0]
	p=game.local_player; game.pointer.engaged=true
	e=c.five_day.evacuation; journey=e.journey
	if not await join_at("ready"): return
	if host: setup_trip()
	if not await until(func():return p.rail_phase=="stop" and row(p.peer_id).get("age",0.)>1.07,"both see the first station",120.): return
	if "--station-wipe" in OS.get_cmdline_user_args():
		await station_wipe()
		return
	await shot("first")
	write(side+"-first")
	if not await until(func():return marked(("guest-" if host else "host-")+"first"),"both displays drew the sign",120.): return
	if host:
		check(c.model.valid(c.model.data),"save valid at first stop")
		var before=row(1).duplicate()
		c.perform(1,"night_step",str(int(row(guest_id).serial)),"exit")
		journey.accept(1,row(1).serial,Vector2(INF,1),Vector2.ZERO,false)
		check(before==row(1) and not e.guard("E-02","arrive",1).is_empty(),"foreign serial, nonfinite movement and early finish blocked")
		await take(MOUSE_BUTTON_LEFT)
		if not await until(func():return p.rail_phase=="snatch" and row(1).age>1.53,"a correct refusal cannot bypass the abduction"): return
		await shot("abduction")
		if not await until(func():return p.rail_phase=="escape" and journey.lens.stage.kind=="ward","prisoner lands in the ward"): return
		if not await stride(func():return row(1).d>4.32,"leave the entry behind"): return
		if not await until(func():return p.downed,"unwatched entity downs the player",18.): return
		check(p.rescue_left>108. and p.rescue_left<=120. and not c.failure and j().film.is_empty(),"120-second window holds the transfer")
		await shot("down")
		key(KEY_X)
		if not await until(func():return p.fully_dead() and game.spectator.active,"consent enters spectator"): return
		key(KEY_X,false)
		if not await until(func():return game.spectator.target_id==guest_id and not game.players[guest_id].recall_dials.is_empty(),"dead passenger watches the real rescue",74.): return
		await shot("operator")
		check(c.model.valid(c.model.data) and not e.guard("E-02","arrive",1).is_empty(),"save remains valid, gate remains shut during recall")
	else:
		if not await retrieve(): return
	if not await until(func():return not game.players[1].downed and not game.spectator.active and p.camera.current,"resurrection restores both views",49.): return
	check(p.rail_phase=="escape" and j().film.is_empty(),"revival never counts as an arrival")
	if not await until(func():return journey.serial==row(p.peer_id).serial,"control is back on the correct patient"): return
	var ward=Trip.new()
	var retreat=func():
		if p.rail_phase=="lock": return true
		ward.advance(c)
		return false
	var clear=await until(retreat,"face the watcher, dodge both convoys together and return to the interlock",31.)
	ward.release()
	if not clear: return
	if not await join_at("cells"): return
	check(row(1).x<0. and row(guest_id).x>0. and j().turnback.state=="locked","different sides of the same shutter")
	if host:
		if not await stride(func():return Line.lever_near(row(1)),"walk up to the inside lever"): return
		await take()
		check(Line.shielded(j()) and j().turnback.state=="locked","the prisoner can signal but cannot release themselves")
		await shot("inside")
	if not await join_at("rescue"): return
	var leave=Trip.new()
	var crossing=func():
		if p.rail_phase=="stop": return true
		leave.advance(c)
		return false
	var out=await until(crossing,"one outside lever, two walks through the opening")
	leave.release()
	if not out: return
	check(j().turnback.opened_by==journey.identity(guest_id) and j().film.is_empty(),"the guest rescued the prisoner and both still need to find the right stop")
	if not await join_at("board-again"): return
	var trip=Trip.new()
	var first=func():
		if host: trip.advance(c)
		return row(1).phase==Line.SAFE
	var arrived=await until(first,"revived passenger also has to use the right stop")
	trip.release()
	if not arrived: return
	if not await until(aboard_view,"the arrival watches the member who is still aboard" if host else "the passenger aboard keeps their own camera and controls"): return
	await step(8)
	if not check(j().film.is_empty() and c.public.stage=="home","no countdown bypass"): return
	await shot("opposite" if host else "next-stop")
	if not await join_at("arrival-views"): return
	var last=func():
		if not host: trip.advance(c)
		return p.rail_phase=="film"
	var started=await until(last,"only the last walk through starts the film",41.)
	trip.release()
	if not started: return
	if not check(row(1).phase==Line.SAFE and row(guest_id).phase==Line.SAFE and not j().film.is_empty(),"both passengers crossed before projection"): return
	if not await until(func():return journey.frame>=1.23,"watch the actual gate pan"): return
	await shot("film")
	if not await until(func():return journey.frame>=6.36,"watch through the name stamp"): return
	await shot("stamp")
	if not host:
		key(KEY_SPACE)
		await create_timer(1.1,true,false,true).timeout
		key(KEY_SPACE,false)
		if not check(journey.skipped and journey.frame>=journey.OPEN_DOORS and not j().film.is_empty() and j().film.seen.is_empty(),"guest skips locally without advancing the host or issuing early receipts"): return
	if not await until(func():return journey.frame>=10.33,"see both leaves open"): return
	await shot("opening")
	if not await wait_for(func():return c.public.stage=="intake" and not p.traversing,"reception committed after both gate receipts",96.): return
	if not await wait_for(func():return not game.campaign_loading.busy,"controls back after the local intake film",65.): return
	var trip_state=c.public.five_day.world.evacuation
	check(trip_state.arrived and Line.projected(trip_state.junction,trip_state.manifest),"all original tickets and both film receipts")
	check(p.rail_phase=="" and not is_instance_valid(journey.lens) and p.collision_mask==9 and p.camera.current,"free walking camera, no film over reception")
	check(c.public.safe07.live.size()==2 and game.players[1].health>0 and not game.spectator.active,"two living residents, both beds present")
	if host: check(c.model.valid(c.model.data),"save valid after reception")
	await shot("safe07")
	await join_at("exit")

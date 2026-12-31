extends "res://dev/qa_bedside_relay.gd"
## Same two local games and normal ENet Continue as the bedside relay.
## The first pass starts in the bathroom. Later passes may load a real
## two-person checkpoint created on the dry bank.
var evac
var bridge
func expected_event(): return "E-01"

func route_data():
	return c.public.five_day.world.evacuation.route

func report(label):
	var s=route_data()
	print("CROSS ",label," pos=",p.global_position-c.ORIGIN," other=",other().global_position-c.ORIGIN," aim=",c.aim()," gear=",p.inventory.equipped," hint=",c.prompt.text.replace("\n"," / ")," step=",evac.lane.next_step()," cargo=",s.cargo.mode," role=",bridge.carrying(c.public,p.peer_id)," paired=",not s.support.is_empty()," crossings=",s.crossings.values()," notice=",c.notice.text)

func other():
	for mate in game.players.values():
		if mate!=p: return mate

func done(k: String) -> bool:
	return c.public.five_day.done.has(k)

func go(station: String) -> bool:
	if not await focus_on(station): return false
	await take(); return true

func bedroom() -> bool:
	if host:
		if not await walk_line("radio shelf",point("pipe")): return false
		if not await aim_receiver_surface(): return false
		await take()
		if not check(c.modal_key=="five_evac_record","receiver opened"):return false
		await step(50); await take()
		if c.panel.visible:await take(KEY_ESCAPE)
		if not await walk_line("case beside lid",point("five_evac_cargo")):return false
		if not await go("five_evac_cargo"):return false
	if not await wait_for(func():return done("radio") and route_data().cargo.mode=="held","broadcast and case",35.): return false
	if not check(evac.lane.next_step().key=="five_evac_view","either peer can observe after one partner has taken the only case"):return false
	if host:
		if not await walk_line("optics",point("hatch_observation")):return false
		if not await focus_on("five_evac_view"):return false
		await take(MOUSE_BUTTON_LEFT)
		if not await wait_for(func():return evac.observation.views.size()==2 and c.five_day.underground.port.travel==1.,"raised cap and two live optics",4.):return false
		for lens in evac.observation.views:
			if not check(lens.use_occlusion_culling==root.use_occlusion_culling,"gate camera tests its own view through the city"):return false
	else:
		if not await wait_for(func():return c.five_day.underground.port.travel==1.,"partner holds the same inspection cover open",12.):return false
		if not check(evac.observation.views.is_empty(),"watching the cover does not open a second feed"):return false
	if not await wait_for(func():return done("observe"),"real gates cleared",22.): return false
	if host:
		await take(KEY_ESCAPE)
		if route_data().cargo.mode=="ground":
			if not await go("five_evac_cargo"):return false
		if not await walk_line("step up to hatch",point("five_hatch")):return false
		if not await go("five_hatch"):return false
	if not await wait_for(func():return done("open") and c.public.five_day.world.underground.gates.metro>.99,"metro gate raised",18.):return false
	await step(18)
	if not host:
		if not await wait_for(func():return c.access.riders.has(other().peer_id),"partner enters first",15.):return false
		await point_at(c.targets.five_hatch)
		if not check(not c.five_day.hint("five_hatch").contains("[ E ]"),"no entry action while occupied"):return false
		var lip=c.access.riders[other().peer_id].lip
		var direction=lip.get_center()-p.global_position
		if not check(lip.has_surface(),"actual hatch rim"):return false
		p.yaw=atan2(-direction.x,-direction.z)
		Input.action_press("forward");await step(55);Input.action_release("forward");await step(5)
		report("busy");await shot("busy")
		if not check(not p.traversing and .35<p.global_position.y-c.ORIGIN.y and p.global_position.y-c.ORIGIN.y<.8 and not lip.grow(.03).has_point(Vector3(p.global_position.x,lip.get_center().y,p.global_position.z)),"walking toward an occupied shaft stops at the rim"):return false
		write("rim")
		if not await wait_for(func():return marked("lower") and other().global_position.y-c.ORIGIN.y< -9 and c.access.riders.is_empty(),"ladder is free on this client",50.):return false
		await point_at(c.targets.five_hatch)
		report("lip")
		await shot("lip")
	if not await go("five_hatch"):return false
	if not await wait_for(func():return p.traversing,"on ladder",14.):return false
	if host and not await wait_for(func():return marked("rim"),"guest stays on the floor",15.):return false
	Input.action_press("back")
	var landed=await wait_for(func():return not p.traversing and p.global_position.y-c.ORIGIN.y< -9,"stepped off ladder",26.)
	Input.action_release("back")
	if not landed:return false
	if host:write("lower")
	var stop=point("underground_window")-c.ORIGIN
	if not host: stop.z+=.84
	for at in [Vector3(-2.15,-10.07639,-27.93884),Vector3(-2.15,-9.305532,-30.5),stop]:
		if not await walk_line("through isolation gate",c.ORIGIN+at):return false
	if not await join_at("past"):return false
	await step(20)
	if host:
		for peer in game.players.values():
			print("GATE local=",peer.local," feet=",peer.global_position-c.ORIGIN," slide=",peer.has_floor_support()," supported=",peer.motion_guard.supported(peer,peer.global_position)," past=",bridge.whole_body_past_gate(peer,bridge.gate_geometry()))
		print("GATE roster=",route_data().gate_cohort.size()," passed=",route_data().gate_passed.size())
	if not await wait_for(func():return route_data().gate_secured,"last body clears gate",15.):return false
	await point_at(c.targets.five_evac_steps)
	if not await wait_for(func():return done("steps"),"saw extra footsteps",15.):return false
	if not await walk_line("junction",c.ORIGIN+Vector3(-2.15,-9.305532,-46. if host else -47.)):return false
	if host:
		var lane=evac.lane
		var code=c.public.five_day.codes.section
		await point_at(lane.pads[lane.plates(code).find(code)].root)
		await take()
	if not await wait_for(func():return done("sign"),"plate matches",14.): return false
	if not await walk_line("beside bridge",c.ORIGIN+Vector3(-2.15,-9.305532,-55.5)):return false
	var right=host!=("--mirror" in OS.get_cmdline_user_args())
	if not await walk_line("start of bridge",c.ORIGIN+bridge.start+Vector3(.05,0.,-.335 if right else .335),false,.055):return false
	await step(20)
	if not await join_at("save"):return false
	if host:
		await save_checkpoint("bank")
		write("saved")
	return await wait_for(func():return marked("saved"),"bank saved",18.)

func play_scene():
	if not host and not await wait_for(func():return c.arrival_epoch==c.session_clock_epoch,"client received lobby position",15.):return
	p=game.local_player;game.pointer.engaged=true
	evac=c.five_day.evacuation;bridge=evac.route
	await step(26)
	if not await join_at("spawn"):return
	if "--prepared" in OS.get_cmdline_user_args():
		check(not game.campaign_loading.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"prepared neighbourhood")
		var sensor=c.handbook.phone.camera_app
		check(sensor.thermal_scene.prepared and sensor.source_roots[0]==c.map,"prepared optics on live map")
	report("spawn")
	await shot("spawn")
	if not done("sign") and not await bedroom():return
	if not await join_at("bank"):return
	await bridge_walk()

func contacts(where: String):
	if not host:return
	var helper=other()
	var rig=bridge.hand_rigs.get(helper.peer_id)
	if not rig or not rig.fresh(): print("HANDS ",where," no rig"); return
	var targets=bridge.support_targets(helper)
	var distances={}
	for side in targets:
		var goal=targets[side].point
		distances[side]=[snappedf(rig.snapshot.hands[side].point.distance_to(goal),.001),snappedf(rig.snapshot.body[side].shoulder.distance_to(goal),.001)]
	print("HANDS ",where," paired=",not route_data().support.is_empty()," touching=",bridge.supported()," gap=",helper.position-p.position," errors=",distances)

func linked() -> bool:
	return not route_data().support.is_empty() and (not host or bridge.supported())

func on_bridge() -> bool:
	return c.public.five_day.event=="E-01" and not route_data().support.is_empty()

func grip() -> bool:
	if not host:
		if not await wait_for(func():return c.interaction_indicator.current.has("crossing"),"左键 available only at the shoulder",6.):return false
		await take(MOUSE_BUTTON_LEFT)
	if host:
		if not await wait_for(func():return on_bridge(),"helper requested grip",8.):return false
		for i in 6:
			await step(7)
			contacts("reach"+str(i))
			if linked():break
	if not await wait_for(linked,"helper takes the shoulder",5.):return false
	await step(28)
	var panel=c.interaction_indicator.current.get("crossing",{})
	return check(linked() and panel.get("linked",false) and panel.get("helper",false)!=host and not c.objective_hud.visible and c.prompt.text.is_empty(),"paired cue matches local role, no second objective")

func bridge_walk():
	if not await wait_for(func():return bridge.pair.near(other()) and route_data().crossings.values().min()>=1,"both at real bank",12.):return
	await point_at(c.targets.five_evac_support if not host else c.targets.five_evac_bridge)
	report("on-bank");await shot("on-bank")
	if host:
		if not check(bridge.hint("five_evac_support").is_empty() and not c.interaction_indicator.current.has("crossing"),"patient has no 左键 action"):return
		await take(MOUSE_BUTTON_LEFT)
		if not check(route_data().support.is_empty(),"patient cannot self-assist"):return
	if not await join_at("at-shoulder") or not await grip():return
	await shot("support")
	if not await join_at("first-grip"):return
	# Look away. Releasing and regripping must not require finding the same
	# small screen-space hitbox in the teammate's shoulder a second time.
	p.yaw=PI*.5+(.44 if host else -.39); p.pitch=-.3
	if not host:await take(KEY_ESCAPE)
	if not await wait_for(func():return route_data().support.is_empty(),"Esc releases while facing away",6.):return
	await step(15)
	if not await join_at("regrip") or not await grip():return
	var bank=p.position
	if not await join_at("one-walks"):return
	if host:Input.action_press("forward")
	await step(50)
	Input.action_release("forward")
	await step(12);report("wait")
	await shot("wait")
	if not check(linked() and absf(p.position.x-bank.x)<(.35 if host else .04),"one person stops, no dragging or forced motion"):return
	if not await join_at("go"):return
	Input.action_press("forward")
	var mid=await wait_for(func():return p.position.x-c.ORIGIN.x<bridge.start.x-1.62 or not on_bridge(),"walk while looking aside",14.)
	Input.action_release("forward")
	await step(15)
	report("mid");await shot("step")
	if not mid or not check(linked() and route_data().crossings.values().min()==2,"two supported crossings in progress"):return
	if not await join_at("reverse"):return
	var before=p.position
	Input.action_press("back")
	var back=await wait_for(func():return p.position.x-before.x>.42 or not on_bridge(),"reverse",8.)
	Input.action_release("back")
	await step(16)
	report("back")
	if not back or not check(linked() and p.position.x>before.x+.38,"S reverses without breaking contact"):return
	if not await join_at("cross"):return
	p.yaw=PI*.5;p.pitch=-.19
	Input.action_press("forward")
	var reached=await wait_for(func():return p.position.x-c.ORIGIN.x<=bridge.end.x-.06 or not on_bridge(),"step onto far bank",26.)
	Input.action_release("forward")
	if not reached:return
	await step(18); report("land")
	if not await wait_for(func():return c.public.five_day.event=="E-02","arrive at station",12.):return
	if not check(route_data().cargo.crossed and route_data().support.is_empty() and route_data().crossings.values().min()==3 and bridge.carrying(c.public,p.peer_id)==host,"far bank keeps the actual toolbox, both crossed and released"):return
	await shot("station")
	await join_at("end")
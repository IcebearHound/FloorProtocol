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
	if not check(evac.lane.next_step().get("phone","")=="gate_monitor","either peer can check both feeds while a partner has the case"):return false
	if host:
		await take(KEY_TAB)
		if not await ready_phone():return false
		if not await wait_for(func():return c.modal_key=="handbook" and c.handbook.page=="gate_monitor" and evac.observation.views.size()==2,"two live feeds on the handset",4.):return false
		for lens in evac.observation.views:
			if not check(lens.use_occlusion_culling==root.use_occlusion_culling,"gate camera tests its own view through the city"):return false
	if not await wait_for(func():return done("observe"),"real gates cleared",22.): return false
	if not host and not check(evac.observation.views.is_empty(),"shared clearance does not open the partner's phone"):return false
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
	if not check(evac.lane.next_step().key=="five_evac_turn","both players head directly for the bridge bend"):return false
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
	if not done("steps") and not await bedroom():return
	if not await join_at("bank"):return
	if "--bridge-bend" in OS.get_cmdline_user_args() and not await repeat_corner(): return
	await bridge_walk()

# Same E-01 checkpoint. The carrier waits three laps, then follows the
# guest to watch the join. No changes to the clock, positions or ledger.
func repeat_corner() -> bool:
	var bank=p.global_position
	var generation=p.trail_revision
	var token=evac.identity(c.public,p.peer_id)
	var first=c.ORIGIN+bridge.passage.bend
	var second=c.ORIGIN+bridge.passage.second
	var seam=c.ORIGIN.x+bridge.passage.seam
	if host:
		if not await wait_for(func():return marked("fourth-right"),"guest reaches the fourth repeat",180.): return false
		if not check(p.trail_revision==generation and p.global_position.distance_to(bank)<.2 and c.notice_kind!="bridge_turn","waiting carrier stays put and receives no private hint"): return false
		if not await walk_line("follow to first right",first): return false
		if not await walk_line("watch from second right",second): return false
		p.yaw=-PI*.5; p.pitch=-.12
		await step(5)
		await shot("leader-before")
		write("watching")
		if not await wait_for(func():return absf(other().global_position.z-first.z)<1. and absf(other().avatar.global_position.z-second.z)<1.,"leader is still in sight across the join",8.): return false
		await shot("leader-after")
		write("seen")
		if not await walk_line("retrace the north leg",first): return false
		if not await walk_line("carry the case back on foot",bank,false,.055): return false
		if not check(p.trail_revision==generation and not route_data().cargo.crossed,"retracing the bends never folds or credits the unsupported carrier"): return false
		write("carrier-back")
	else:
		var line=Vector3(0.,0.,bank.z-c.ORIGIN.z-bridge.at.z)
		if not await walk_line("keep moving across all ten planks",c.ORIGIN+bridge.end+line+Vector3.LEFT*.55): return false
		await step(18)
		if not check(route_data().crossings[token]!=3 and not route_data().cargo.crossed,"a straight walk earns no crossing"): return false
		if not await walk_line("retry from the original bank",bank,false,.07): return false
		if not await walk_line("hold the centre without a partner",c.ORIGIN+bridge.at+line,false,.09): return false
		if not await wait_for(func():return route_data().get("steady",{}).has(token),"guest earns a real stop",5.): return false
		if not await walk_line("guest alone clears the bridge",c.ORIGIN+bridge.end+line+Vector3.LEFT*.5): return false
		if not await wait_for(func():return route_data().crossings.get(token,0)==3,"only guest has crossed",5.): return false
		for lap in [1,2,3,4]:
			if not await walk_line("first right "+str(lap),first): return false
			var lane=.42 if lap%2==1 else -.42
			if not await walk_line("second right "+str(lap),second+Vector3.BACK*lane,false,.06): return false
			if not check(p.trail_revision==generation,"walk the entire north leg before any fold"): return false
			if not await walk_line("inside the eastbound corridor",Vector3(seam-1.,second.y,second.z+lane),false,.08): return false
			if not check(p.trail_revision==generation,"both turns are physical"): return false
			p.yaw=-PI*.5; p.pitch=-.12
			await step(2)
			if lap==1: await shot("facing-next-bend")
			if lap==4:
				write("fourth-right")
				if not await wait_for(func():return marked("watching"),"carrier follows on foot",75.): return false
			Input.action_press("forward")
			var folded=await wait_for(func():return p.trail_revision>generation,"continue facing the same bend",5.)
			Input.action_release("forward")
			if not folded: return false
			if not check(p.trail_revision==generation+1 and p.velocity.x<-.2 and absf(angle_difference(p.yaw,PI*.5))<.06 and absf(p.pitch+.12)<.03,"forward stride and gaze continue through the join"): return false
			if not check(absf(p.global_position.z-first.z+lane)<.2 and absf(p.global_position.x-seam)<1.2 and p.global_position.distance_to(c.ORIGIN+bridge.end)>seam-first.x-1.2,"same side of the corridor, not the end of the bridge"): return false
			if lap==1: await shot("still-facing-next-bend")
			generation=p.trail_revision
			await step(15)
			if not check(route_data().turns.get(token,0)==mini(3,lap) and route_data().crossings[token]==3,"loop outlasts the hints, earned crossing survives"): return false
			if lap==1 and not check(c.notice_kind!="bridge_turn","first bend has no explanation"): return false
			if lap>1 and not check(c.notice.is_visible_in_tree() and c.notice_kind=="bridge_turn" and c.notice.text.contains("转身往回走" if lap==2 else "搀扶"),"private hint matches lap and missing patient"): return false
			await shot("bend-"+str(lap))
		if not await wait_for(func():return marked("seen"),"carrier sees the fourth turn",8.): return false
		if not await walk_line("turn around and walk back to the bridge",c.ORIGIN+bridge.end+line+Vector3.LEFT*1.5): return false
		await shot("bridge-behind")
		if not await walk_line("return to the patient",bank,false,.055): return false
		if not check(p.trail_revision==generation,"walking back never starts a lap"): return false
		if not await wait_for(func():return marked("carrier-back"),"carrier returns with the case",75.): return false
	return await join_at("retry")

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
	var centre=await wait_for(func():return p.position.x-c.ORIGIN.x<=bridge.at.x+.18 or not on_bridge(),"reach the middle pair of boards",14.)
	Input.action_release("forward")
	if not centre or not linked():return
	if not await wait_for(func():return route_data().get("steady",{}).size()==2,"each real body earns the white lamp",6.):return
	if not check(route_data().crossings.values().min()==2 and not route_data().cargo.crossed,"stopping alone cannot finish the crossing"):return
	await shot("centre")
	if not await join_at("steady"):return
	Input.action_press("forward")
	var reached=await wait_for(func():return p.position.x-c.ORIGIN.x<=bridge.end.x-.06 or not on_bridge(),"step onto far bank",26.)
	Input.action_release("forward")
	if not reached:return
	await step(18); report("land")
	if not await wait_for(func():return c.public.five_day.event=="E-02","arrive at station",12.):return
	if not check(route_data().cargo.crossed and route_data().support.is_empty() and route_data().crossings.values().min()==3 and bridge.carrying(c.public,p.peer_id)==host,"far bank keeps the actual toolbox, both crossed and released"):return
	if "--bridge-bend" in OS.get_cmdline_user_args():
		var generation=p.trail_revision
		if not await walk_line("unsealed elbow",c.ORIGIN+bridge.passage.bend): return
		if not await walk_line("continue straight past the false second right",c.ORIGIN+bridge.passage.second+Vector3.FORWARD*3.): return
		if not check(not is_instance_valid(bridge.passage.gallery) and p.trail_revision==generation and c.notice_kind!="bridge_turn","whole team reaches the original stair approach"): return
	await shot("station")
	await join_at("end")

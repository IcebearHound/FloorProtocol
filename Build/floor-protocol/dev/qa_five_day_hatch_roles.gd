extends "res://dev/qa_five_day_hatch_care.gd"
func run():
	root.unfocusable=true; game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames(); c=game.campaign
	c.model.save_path="user://qa-five-day-hatch-roles.json"; await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false); c.set_process(false); game.local_player.set_physics_process(false)
	c.model.begin_five_day(301); c.public=c.model.public_view(); c.Layout.assign(c); c.update_stage()
	# The map is already built, but begin_five_day replaced its state.
	c.five_day.initialize_structure(); await frames()
	var w=c.five_day; var h=w.hatch_struggle; var f=c.model.data.five_day
	f.world.actors={}; w.preparation.reserve.state().goods={"parts":2,"water":3,"battery":3}; f.items.medical_kit=true
	for id in range(2,9):
		game.roster[id]=game.roster[1].duplicate(true); game._spawn_player(id); game.players[id].set_physics_process(false); c.member_tokens[id]=(str(id)+"-hatch-role").sha256_text()
		c.ready_peers[id]=true # Explicit simulated campaign readiness for these local role fixtures.
	c.State.FiveDay.enter(c.model,"D5-06"); w.initialize_event(); c.public=c.model.public_view(); w.update_visuals(0); await frames()
	for i in 3: game.players[i+1].position=w.approach("five_pressure_"+str(i))
	for id in range(4,9): game.players[id].position=c.Layout.bathroom_spawn(c,id)
	await frames()
	for i in 3:
		var key="five_pressure_"+str(i); var p=game.players[i+1]
		print("PRESS_ROLE ",i+1," at=",p.position-c.ORIGIN," usable=",h.usable(i+1,key))
		if not h.usable(i+1,key):
			var q=PhysicsRayQueryParameters3D.create(p.global_position+Vector3.UP*1.5,c.Reach.nearest(c.targets[key],p.global_position+Vector3.UP*1.5),9); q.exclude=[p.get_rid()]
			print("PRESS_ROLE_HIT ",p.get_world_3d().direct_space_state.intersect_ray(q))
		h.request(i+1,key)
	check(h.count()==3 and w.Rules.required_pressers(8,false)==3,"three distinct physical pressure edges satisfy eight online identities")
	h.request(2,"five_pressure_0"); check(h.pressers.get(2,{}).get("key","")=="five_pressure_1","another identity cannot claim occupied pressure edge")
	f.grace=0; f.pressure=50; await step(); check(f.pressure<50,"host tick lowers pressure from actual held count")
	for i in 25: await step()
	check(h.count()==0,"input expiry releases all unattended pressure edges")
	var before=float(f.pressure); await step(); check(f.pressure>before,"no fixture or completed press flag provides hidden pressure")
	for i in 3: h.request(i+1,"five_pressure_"+str(i))
	await step(); var ally=game.players[3]; game.players.erase(3); h.tick()
	check(f.grace>=5 and h.count()==2,"disconnect releases only lost edge and supplies five-second grace")
	var pressure=float(f.pressure); await step(); check(is_equal_approx(f.pressure,pressure),"disconnect cannot cause an immediate failure spike")
	game.players[3]=ally; game.players[3].position=w.approach("five_pressure_2"); c.member_tokens[3]="different-role-identity".sha256_text()
	check(not h.live(3),"same peer id with replaced token cannot inherit prior pressure input")
	for id in range(2,9):
		var p=game.players[id]; game.players.erase(id); game.roster.erase(id); c.member_tokens.erase(id); p.queue_free()
	await frames(); game.local_player.position=w.approach("five_pressure_0"); f.done.press=true
	h.request(1,"five_pressure_0"); check(h.state().stop,"sole remaining player can seat stop after earlier multiplayer press completion")
	for i in 25: await step()
	check(h.count()==1,"solo mechanical stop remains after the player's input expires")
	game.local_player.position=w.approach("hatch_tools"); h.state().stop=false; var local_guard=h.guard("bar",1)
	check(not local_guard.is_empty(),"finished press task alone does not authorize taking bar")
	h.state().stop=true; await held_task("bar","hatch_tools",205)
	var operator=c.member_tokens[1]; c.member_tokens[1]="temporary-other-token".sha256_text(); h.tick()
	check(h.state().bar=="stock" and not f.done.has("bar"),"operator identity replacement returns uninstalled bar without losing it")
	c.member_tokens[1]=operator; await held_task("bar","hatch_tools",205); await held_task("pin","hatch_pin",205)
	check(h.state().bar=="wedged" and h.state().grabbed,"pin seats real bar before operator's wound and disconnect handling")
	var bad=c.model.data.duplicate(true); bad.five_day.world.hatch_struggle.pin_spent=true; bad.five_day.injury={}
	check(not c.model.valid(bad),"production validator rejects spent-pin state with no bound wound")
	# One spare part remains. The authority must not let a foot double
	# as a helper or charge twice for an installed shim.
	game.roster[2]=game.roster[1].duplicate(true); game._spawn_player(2)
	game.players[2].set_physics_process(false)
	c.member_tokens[2]="b".repeat(64); c.ready_peers[2]=true
	game.players[2].position=w.approach("five_pressure_0")
	await frames()
	h.request(2,"five_pressure_0")
	h.escape.request(2,"tool")
	check(h.live(2) and not h.escape.fresh(2) and w.preparation.reserve.state().goods.parts==1,"a planted helper cannot spend the last spacer")
	h.request(2,"lift")
	game.players[2].position=w.approach("hatch_pin")
	await frames()
	# This player exists only in the local simulation. Keep the wallet
	# publisher from trying to address a nonexistent ENet connection.
	var social=c.social
	c.social=null
	for i in 3: h.escape.request(2,"tool")
	c.social=social
	h.tick(0.)
	check(h.escape.state().support=="tool" and h.escape.state().tool_spent and w.preparation.reserve.state().goods.parts==0,"repeated helper pulses consume a single spacer")
	var dial=preload("res://scripts/campaign/hatch_dial.gd")
	var widened=dial.window(h.escape.state())
	h.escape.request(2,"stop"); h.tick(0.)
	check(dial.window(h.escape.state())<widened,"stopping support narrows the timing arc")
	h.escape.request(2,h.escape.state().round)
	check(h.escape.state().misses==0 and h.escape.state().phase==0,"only the operator can submit a timing attempt")
	check(h.escape.state().support=="" and h.escape.state().assisted and h.escape.has_spacer(),"releasing the shim retires the timing bonus, not the seated part")
	game.players[2].queue_free(); game.players.erase(2); game.roster.erase(2)
	c.member_tokens.erase(2); c.ready_peers.erase(2); h.tick(0.)
	f.pressure=99.9; f.grace=0; h.state().stop=false; h.pressers={}
	for i in 4: await step()
	check(f.failed and f.failure=="hatch" and c.failure,"unattended hatch failure reaches native checkpoint UI")
	c.request("retry"); await frames(8); game.local_player.set_physics_process(false)
	check(not c.failure and not c.model.data.five_day.failed and c.model.data.five_day.injury.is_empty() and w.preparation.reserve.state().goods.parts==2,"native retry restores pre-bite role resources and clears wound")
	check(c.model.valid(c.model.data),"restored hatch checkpoint is production-save valid")
	print("FIVE_DAY_HATCH_ROLES ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames(); quit(0 if failures.is_empty() else 1)

extends "res://dev/qa_porters_guard.gd"
## Load at the real cut, before the pack is claimed. Approach with the
## original controller; leave the gate, three arms and clocks entirely live.
func watch_at(at: Vector3):
	var point=Marker3D.new()
	c.five_day.root.add_child(point)
	point.global_position=at
	await aim(point)
	point.queue_free()

func check_hands(chorus,tag: String):
	if not check(chorus.arms.size()==3,"three arrivals at "+tag): return
	for i in chorus.GROUP:
		var joint=chorus.arms[i]
		var reach=joint.error
		var offset=joint.actor.global_position-c.ORIGIN
		print("TRIPLE ",i," position=",offset," reach=",reach," strength=",joint.strength," local=",joint.surface," elapsed=",joint.elapsed)
		check(joint.touched and reach<.025 and offset.x>35.67,"hands on the outer rail, feet outside: "+tag+str(i))

func route():
	var d=c.five_day; var g=d.camp
	var choir=g.thrum
	await step(265)
	if not check(g.second_handle.available(c.public),"rescue with unclaimed stock"): return
	var hook=g.second_handle.hook
	if not await walk_line("deputy",d.approach(g.second_handle.KEY),false,.15): return
	await aim(hook); await step(12)
	await capture_endpoint("deputy")
	if not check(c.aim()==g.second_handle.KEY and choir.struck==0,"quiet before a real pickup"): return
	check_hands(choir,"waiting")
	await press(KEY_E)
	if not check(g.second_handle.collected(c.public) and c.public.five_day.world.camp.has("rap_at"),"one shared pickup sets one beat origin"): return
	var leaf=c.compound_gates.gates[g.KEY].leaves[0]
	await watch_at(leaf.node.to_global(Vector3(-2.11,1.44,0)))
	var events=[]
	var facing=1.
	var passed=false
	for k in 255:
		await step()
		for i in choir.arms:
			var visitor=choir.arms[i].actor
			var rail=choir.iron(c.compound_gates.gates[g.KEY],i)
			facing=minf(facing,-visitor.global_basis.z.normalized().dot(rail.basis.z))
		if choir.arms.has(2) and choir.arms[2].over>.96 and not passed:
			var palm=leaf.node.to_local(choir.arms[2].fingertips)
			print("OVER ",palm," reach=",choir.arms[2].error)
			passed=palm.z<-.08 and palm.y>1.554
			if passed: await capture_endpoint("over")
		if choir.struck>events.size():
			events.append(choir.elapsed)
			print("GATE_THUMP ",events)
			if events.size()==3: await capture_endpoint("blow")
	check(facing>.97,"only wrists follow the rebound: no whole-body spin ("+str(facing)+")")
	check(passed,"the last hand actually crosses the top of the gate")
	if not check(events.size()==3,"exactly three synchronous blows"): return
	for j in 3:
		var i=choir.GROUP[j]
		check(absf(choir.TRAINS[i][4]-events[j])<.14 and choir.players[i].stream.get_length()>.35,"metal follows the correct hand: "+str(i))
	check_hands(choir,"after")
	await capture_endpoint("three")
	if not await walk_line("inside of machine",c.ORIGIN+g.Space.point(c,"east_gate",Vector3(32.62,.13,.41)),false): return
	if not await walk_line("look back from the bars",c.ORIGIN+g.Space.point(c,"east_gate",Vector3(34.1,.13,-.43)),false): return
	await watch_at(leaf.node.to_global(Vector3(-.2,1.38,0))); await step(25)
	await capture_endpoint("crowd")
	await watch_at(leaf.node.to_global(Vector3(-2.134,1.595,0))); await step(40)
	await capture_endpoint("listen")
	check(choir.struck==3 and c.public.five_day.event=="D3-05" and c.public.five_day.world.camp.locked and not c.failure,"looking again does not open the gate or retrigger the voices")

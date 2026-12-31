extends "res://dev/qa_facility_walk.gd"
## Real controls from the F07 handoff. Drive directly from the displayed
## bearing, with no periodic call to update_route() and no peeking at
## the path array. It must lead through the whole supply run on its own.
var gates=[]
var frames=0
var reverse=0
var recorded=false
var paint_seen=false
var door_seen=false

func advance():
	await super.advance()
	var marks=game.hud.facility_markers
	if marks.is_visible_in_tree():
		if marks.trail.badge.is_finite() and not marks.trail.strokes.is_empty(): paint_seen=true
		for label in marks.marker_labels:
			if not guide.turns.threshold.is_empty() and label.text.begins_with(guide.turns.passage): door_seen=true
	if not guide.routed or game.ui_block or p.velocity.length()<1.85: return
	var h: Vector3=guide.waypoint-p.position
	var moving=Vector2(p.velocity.x,p.velocity.z).normalized()
	if moving.dot(Vector2(h.x,h.z).normalized())< -.35: reverse+=1
	frames+=1

func release():
	Input.action_release("forward")
	Input.action_release("sprint")

func approach(key: String) -> bool:
	var marker=here()
	var until=game.state.elapsed+3.5
	var subject=guide.destination(key)
	var target=subject.position
	await process_frame
	await process_frame
	while not stopped() and guide.selected==key:
		if game.world.depth and game.world.depth.enclosure(game.state,p)=="valve":
			release()
			if not await clear_return(): return false
			marker=here()
			until=game.state.elapsed+3.5
			continue
		var now=game.state.elapsed
		if guide.in_reach(p,key,3.):
			release()
			for i in 12: face(target); await advance()
			var found=game.ground.target(p)==subject.pickup if subject.has("pickup") else p.aim_target()==key and game._near(p,key,4.6)
			if found:
				await floor_test.shot("approach-"+key)
				return true
		if now>until:
			print("MISSED_LEG ",key," ",p.position," -> ",guide.waypoint," gate=",guide.turns.threshold," aim=",p.aim_target())
			break
		if marker.distance_to(here())>.35: until=now+3.5; marker=here()
		var leg=guide.waypoint
		face(leg)
		if not recorded:
			recorded=true
			await floor_test.wait(.25)
			await floor_test.shot("departure")
		var gate=guide.turns.threshold
		if not gate.is_empty() and p.position.distance_to(leg)<3.58 and not game.world.doors[gate].opened and p.aim_target()==gate:
			release()
			if gate in Interlock.RAIL and game.state.has(Interlock.RAIL[gate]):
				var cycle=game.state[Interlock.RAIL[gate]]
				if cycle.phase==Interlock.BALANCE: until=maxf(until,cycle.until+1.28)
				await advance() # pressure relay operates the second pair
				continue
			if gates.size()==1: await floor_test.shot("threshold")
			await tap(KEY_E)
			if not check(game.world.doors[gate].opened,"correct passage: "+gate): return false
			gates.append(gate)
			while not stopped() and game.world.doors[gate].amount<.8 and game.world.doors[gate].opened: await advance()
			until=game.state.elapsed+3.5
			continue
		var phase=fmod(game.state.elapsed,48.)
		if game.state.rules.has("bell") and phase>39.2 and phase<44.1:
			release(); until=now+3.5
		else:
			Input.action_press("forward")
			if p.position.distance_to(target)>3.7 and Grades.flight(p.position).is_empty() and (gate.is_empty() or p.position.distance_to(leg)>4.): Input.action_press("sprint")
			else: Input.action_release("sprint")
		await advance()
	release()
	return false

func drill():
	var done=await reach_power(false)
	print("NEEDLE_RUN ",done," reverse=",reverse," of ",frames," frames; ",gates,"; ",meters," m")
	check(done and gates.size()>=3 and frames>=200,"followed live needle to both tubes and calibrated power")
	check(paint_seen and door_seen,"07 painted a visible walking leg and marked a shutter before interaction")
	check(reverse<=frames*.01,"bearing remains forward while travelling its route")

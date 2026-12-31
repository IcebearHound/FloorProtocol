extends RefCounted
## Local recommendation for parallel work. Never completes a task or chooses
## a trust branch. A selected station stays selected through its work steps.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Workflow=preload("res://scripts/campaign/five_day_workflow.gd")
var event=""
var station=""
var sample_signature=[]
var selected={}

func reset():
	event=""; station=""; selected={}; sample_signature=[]

static func choose(view: Dictionary,tasks: Array,positions: Dictionary,at: Vector3,peer: int,previous: String) -> Dictionary:
	if tasks.is_empty(): return {}
	if view.five_day.event=="D5-05":
		var next=Rules.refuge_goal(view.five_day)
		for task in tasks:
			if task.id==next: return task
	if str(view.five_day.event) not in Workflow.WORK_EVENTS: return tasks[0]
	var candidates=tasks.filter(func(task): return task.required or task.has("group"))
	if candidates.is_empty(): candidates=tasks
	# The pilot is still watching the moving lens. The closer shutter
	# belongs to a free partner until the feed actually cuts out.
	if view.five_day.event=="D4-04":
		var pilot=int(view.five_day.get("world",{}).get("lure",{}).get("pilot",0))
		var driving=pilot in [0,peer] or view.get("spiderbot",{}).get("inputs",{}).has(str(peer))
		var priorities=["distance","signal"] if driving else ["close"]
		for id in priorities:
			for task in candidates:
				if task.id==id: return task
	# Reserve free community stock before leaving on the same shopping trip.
	for task in candidates:
		if view.five_day.event=="D4-02" and task.id=="order": return task
	# One stop is enough for the equipment and the optional joint order.
	# Explicitly tracking either original shop still takes precedence.
	if view.five_day.event=="D4-02" and view.five_day.done.has("order"):
		for task in candidates:
			if task.id=="pickup": return task
	var free=candidates.filter(func(task): return int(view.five_day.get("holds",{}).get(task.id,{}).get("actor",peer)) in [0,peer])
	if not free.is_empty(): candidates=free
	# Stay on the current work pass. Walking past the upstairs monitor
	# mustn't switch the objective to cameras halfway through a room.
	if view.five_day.event=="D4-02" and view.five_day.done.has("pickup"):
		var frames=candidates.filter(func(t): return t.id.begins_with("board_"))
		if not frames.is_empty() and not candidates.any(func(t): return t.id in ["food","water"]): candidates=frames
	var best=candidates[0]; var distance=INF
	for task in candidates:
		if not positions.has(task.station): continue
		var target: Vector3=positions[task.station]
		# Prefer finishing this floor. This is a stable work recommendation;
		# the existing navigation system still proves the actual walking route.
		var score=at.distance_to(target)+absf(at.y-target.y)*4.0
		if score<distance: distance=score; best=task
	for task in candidates:
		if task.station==previous and positions.has(previous):
			var target: Vector3=positions[previous]
			var score=at.distance_to(target)+absf(at.y-target.y)*4.0
			if score<=distance+4.0: return task
	return best

func current(c) -> Dictionary:
	if not Rules.active(c.public): reset(); return {}
	var id=str(c.public.five_day.event)
	var f=c.public.five_day
	var signature=[Engine.get_process_frames(),c.public.get("seed",0),id,f.done.hash(),f.branches.hash(),f.holds.hash(),c.handbook.tracked_place,c.handbook.tracked_event]
	if sample_signature==signature: return selected
	sample_signature=signature
	if event!=id: station=""; event=id
	var row=preferred_row(c,id)
	selected=Rules.resolve_task(c.public,row) if not row.is_empty() else {}
	station=str(selected.get("station",""))
	return selected

# Route choice only needs authored IDs and stations. Resolve the live title,
# action mode and hold duration once, after choosing the actual work item.
func preferred_row(c,id: String) -> Dictionary:
	var f=c.public.five_day
	var tasks=Rules.available_rows(c.public)
	if not tasks.is_empty() and tasks[0].id=="watch" and tasks[0].required: return tasks[0]
	if c.handbook.tracked_event==id:
		for task in tasks:
			if id=="D3-05" and task.id in Workflow.INSPECTIONS and Workflow.template_ready(f): continue
			if c.handbook.task_uses_route_key(task,c.handbook.tracked_place): return task
	var positions={}
	var p=c.game.local_player
	var peer=int(p.peer_id) if is_instance_valid(p) else 0
	# A work-sheet destination is a route through one chosen area, not a
	# request to reopen the phone after every pane. When the area is
	# finished or claimed, resume ordinary guidance.
	var zone=tracked_zone(c.handbook.tracked_event,c.handbook.tracked_place,id)
	var candidates=tasks
	if not zone.is_empty():
		var nearby=tasks.filter(func(t):return Workflow.zone(id,t.id)==zone and int(f.holds.get(t.id,{}).get("actor",0)) in [0,peer])
		if not nearby.is_empty(): candidates=nearby
	# A reserved hospital bag can cover the bakery leg. Do not mark it
	# paid or done from here: the handoff only happens at the real desk.
	if id=="D4-02" and f.done.has("order") and not f.done.has("pickup") and Rules.Run.covers_food(c.public,c.game.players.size()):
		candidates=candidates.filter(func(task):return task.id!="food")
	# Collecting equipment first opens the installation jobs. On the
	# street finish nearby errands before recommending a return indoors.
	if id=="D4-02" and f.done.has("pickup") and is_instance_valid(p):
		var stops=candidates.filter(func(t): return t.id in ["food","water"])
		if not stops.is_empty() and not c.Layout.contains_home(c,p.global_position): candidates=stops
	if id in Workflow.WORK_EVENTS and is_instance_valid(p):
		for task in candidates:
			if positions.has(task.station): continue
			var target=c.five_day.station_target(str(task.station))
			if is_instance_valid(target):
				positions[task.station]=target.get_parent().to_global(target.get_meta("approach",target.position)) if target.get_parent() is Node3D else target.global_position
	return choose(c.public,candidates,positions,p.global_position if is_instance_valid(p) else Vector3.ZERO,peer,station)

static func tracked_zone(tracked_event: String,place: String,id: String) -> String:
	return Workflow.zone(id,place.trim_prefix("five_")) if id=="D4-02" and tracked_event==id and place.begins_with("five_board_") else ""

func ordered(c) -> Array:
	var tasks=Rules.tasks(c.public); var first=current(c)
	if Workflow.template_ready(c.public.get("five_day",{})): tasks=tasks.filter(func(task):return task.id not in Workflow.INSPECTIONS)
	if first.is_empty(): return tasks
	# Keep the spare door switch usable for a teammate, not a second
	# destination in the middle of the handover.
	if c.public.five_day.event=="E-02" and first.id=="medical": return [first]
	# The notebook and phone list destinations, not every still playable
	# recording. Use the same live route as the map when a bulletin breaks.
	if c.public.five_day.event=="D5-05" and c.public.five_day.correction_published:
		var goal=Rules.refuge_goal(c.public.five_day)
		return tasks.filter(func(task): return task.id==goal)
	return [first]+tasks.filter(func(task): return task.id!=first.id)

extends RefCounted
## Shared test-only traversal. Every door uses its original E interaction,
## every displacement uses the normal player controller and original geometry.
static func prepare(h) -> bool:
	for spec in [["hall_door","garage_inner"],["garage_front","garage_shutter"]]:
		if not await h.walk_target("prepare actual alternate exit "+spec[0],spec[0],h.point(spec[1])): return false
		await h.aim(h.c.targets[spec[0]])
		# The original frame/lock area is an authored door proxy: normal E
		# follows the same host reach guard and opens this exact physical leaf.
		var selected=h.c.aim()
		if not h.check(h.c.five_day.operable_door(selected)==spec[0],"ordinary ray selects actual alternate exit "+spec[0]): return false
		if not h.c.model.flag(spec[0]+"_open"):
			h.key(KEY_E); h.key(KEY_E,false); await h.step(120)
		if not h.check(h.c.model.flag(spec[0]+"_open"),"ordinary E opens actual alternate exit "+spec[0]): return false
	return await h.walk_target("return inside actual front entrance", "visitor",h.point("visitor"))
static func escape(h,actor_key: String,label: String) -> bool:
	if not h.check(not h.game.ui_block and h.c.public.five_day.world.actors.get(actor_key,{}).get("chasing",false),label+" begins with actual free movement and physical pursuer"): return false
	if not await release_portrait(h,label): return false
	Input.action_press("sprint")
	if not await h.walk(label+" living room furniture detour",h.point("pantry")): return false
	var actor=h.c.five_day.actors.get(actor_key); var entered=false
	if not h.check(is_instance_valid(actor),label+" retains its actual pursuing body"): return false
	for i in 180:
		if h.c.residential_space.inside_home(h.c,actor.global_position): entered=true; break
		if h.c.failure or h.p.downed: break
		await h.step()
	if not h.check(entered and not h.p.downed,label+" actual pursuer crosses the original front threshold"): return false
	trace_escape(h,actor,label+" indoor capture")
	# Capture the live frame asynchronously; awaiting image compression here
	# would leave the actual player standing still while native pursuit runs.
	h.capture_endpoint(label+"-indoor-chase")
	if not await h.walk_target(label+" original house to garage connection","hall_door",h.point("garage_inner")): return false
	trace_escape(h,actor,label+" hall")
	if not await h.walk_target(label+" original garage alternate exit","garage_front",h.point("garage_shutter")): return false
	trace_escape(h,actor,label+" shutter")
	var link=preload("res://scripts/campaign/huaiyin_doors.gd").passage_link(h.c.door_pivot("garage_front"))
	if not h.check(is_instance_valid(link) and link.enabled,label+" original garage opening supplies its actual passage"): return false
	var a=link.to_global(link.start_position); var b=link.to_global(link.end_position)
	var near=a if h.p.global_position.distance_to(a)<h.p.global_position.distance_to(b) else b
	var outside=b if near==a else a
	if not await h.walk_line(label+" cross actual garage passage",outside+(outside-near).normalized()*.35,true): return false
	trace_escape(h,actor,label+" outside shutter")
	Input.action_press("sprint")
	var porch=h.c.Layout.home_point(h.c,"Visitor")+Vector3(0,0,2.0); porch.y=h.point("home_door").y
	if not await h.walk(label+" exterior loop to original porch",porch): return false
	trace_escape(h,actor,label+" porch")
	var outside_actor=false
	for i in 240:
		if not h.c.residential_space.inside_home(h.c,actor.global_position): outside_actor=true; break
		if h.c.failure or h.p.downed: break
		await h.step()
	if not h.check(outside_actor and not h.p.downed,label+" same original pursuer follows through the real alternate exit"): return false
	# Clear the original leaf with the whole capsule, then use its reachable
	# handle immediately. close_door() walks back to the surveyed entry point,
	# which is inside the swinging leaf and gives a pursuer time to enter.
	var inward=h.c.Layout.home_point(h.c,"EntryInside")-h.c.Layout.home_point(h.c,"Visitor"); inward.y=0
	if not h.check(inward.length()>.1,label+" uses original entry orientation for safe closure"): return false
	if not await h.walk_line(label+" reenter original front doorway",h.point("home_door")+inward.normalized()*.6,true): return false
	await h.aim(h.c.targets.home_door)
	trace_escape(h,actor,label+" closure")
	if not h.check(h.c.five_day.operable_door(h.c.aim())=="home_door",label+" ordinary ray reaches original handle from safe inside position"): return false
	h.key(KEY_E); h.key(KEY_E,false)
	for i in 360:
		if h.c.five_day.interaction.closed("home_door") or h.c.failure or h.p.downed: break
		await h.step()
	if not h.check(h.c.five_day.interaction.closed("home_door"),label+" normal E completes actual front leaf closure"): return false
	Input.action_release("sprint")
	var occluded=false
	for i in 180:
		var outside_leaf: bool=not h.c.residential_space.inside_home(h.c,actor.global_position) or h.c.five_day.outside_closed_front_entry(actor)
		occluded=not h.c.model.flag("home_door_open") and not h.p.downed and outside_leaf and h.c.five_day.sheltered_inside_home(h.p) and not h.game.clear_line(actor.global_position+Vector3.UP,h.p.global_position+Vector3.UP)
		if occluded or h.c.failure or h.p.downed: break
		await h.step()
	if not h.check(occluded,label+" actual front door separates sheltered living player and outside pursuer with physical occlusion"): return false
	await h.capture_endpoint(label+"-door-isolation")
	return await wait_for_cover(h,actor_key,label)
static func release_portrait(h,label: String) -> bool:
	for i in 90:
		if not h.p.restrained() or h.p.downed: break
		await h.step()
	return h.check(not h.p.restrained() and not h.p.downed,label+" portrait releases normal movement")
static func wait_for_cover(h,actor_key: String,label: String) -> bool:
	if not h.check(not h.c.five_day.isolated(),label+" the latch alone is not an escape"): return false
	for i in 710:
		if not h.c.model.data.five_day.world.actors[actor_key].chasing or h.p.downed: break
		await h.step()
	return h.check(not h.p.downed and not h.c.model.data.five_day.world.actors[actor_key].chasing,label+" ten uninterrupted seconds behind the original door end the pursuit")
static func trace_escape(h,actor,label: String):
	print("EARLY_ESCAPE_MOTION ",{"label":label,"time":h.c.public.total_time,"player":str(h.p.global_position-h.c.ORIGIN),"actor":str(actor.global_position-h.c.ORIGIN),"health":h.p.health,"stamina":h.p.stamina,"velocity":str(h.p.velocity),"aim":h.c.aim()})
static func correct_front(h,actor_key: String,label: String) -> bool:
	# Shut the real leaf after the initial contact, then stay out of sight.
	# Do not pre-open day-locked alternate exits for this route.
	if not await release_portrait(h,label): return false
	var actor=h.c.five_day.actors.get(actor_key)
	if not h.check(is_instance_valid(actor) and not h.game.ui_block and h.c.public.five_day.world.actors.get(actor_key,{}).get("chasing",false),label+" begins with actual door-open pursuit and ordinary free movement"): return false
	var inward=h.c.Layout.home_point(h.c,"EntryInside")-h.c.Layout.home_point(h.c,"Visitor"); inward.y=0
	if not h.check(inward.length()>.1,label+" uses the authored front entry orientation"): return false
	if not await h.walk_line(label+" normal inward retreat from original entrance",h.point("home_door")+inward.normalized()*.35): return false
	await h.aim(h.c.targets.home_door)
	if not h.check(h.c.aim()=="home_door",label+" actual ray still reaches original front handle after retreat"): return false
	h.key(KEY_E); h.key(KEY_E,false)
	for i in 360:
		if h.c.five_day.interaction.closed("home_door") or h.c.failure or h.p.downed: break
		await h.step()
	if not h.check(h.c.five_day.interaction.closed("home_door") and not h.p.downed and h.c.five_day.sheltered_inside_home(h.p) and (not h.c.residential_space.inside_home(h.c,actor.global_position) or h.c.five_day.outside_closed_front_entry(actor)) and not h.game.clear_line(actor.global_position+Vector3.UP,h.p.global_position+Vector3.UP),label+" normal E closes the original physical leaf before intrusion and blocks actual pursuit"): return false
	await h.capture_endpoint(label+"-front-correction")
	return await wait_for_cover(h,actor_key,label)
static func intact_glass(h,task_id: String) -> bool:
	var task={}
	for row in h.c.State.FiveDay.catalog()["D2-01"].tasks:
		if row.id==task_id: task=row; break
	return h.check(not task.is_empty() and h.c.public.five_day.event in ["D2-01","D2-02"] and not h.c.State.FiveDay.applicable(h.c.public,task) and not h.c.public.five_day.branches.get("broken_window",false) and not h.c.public.five_day.order.glass and not h.c.five_day.tasks_for("five_side_window").any(func(row):return row.id in ["shards","glass"]),"intact-window branch omits "+task_id+" under original catalog condition, with no damage, paid glass or available glass work")
static func metadata(h,branch: String,phase: String,extra: Dictionary={}):
	var output=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if output.is_empty(): return
	var sources={}
	for path in [h.get_script().resource_path,"res://dev/qa_early_indoor_escape.gd","res://dev/qa_five_day_continuous.gd","res://scripts/campaign/five_day_world.gd","res://scripts/campaign/five_day_rules.gd","res://scripts/campaign/five_day_visitors.gd","res://scripts/campaign/house_exit_gate.gd","res://data/five_day_events.json",OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")]:
		if not path.is_empty(): sources[path]=FileAccess.get_sha256(path)
	var data={"branch":branch,"phase":phase,"event":h.c.public.five_day.event,"checks":h.checks,"failures":h.failures,"source_pins":sources,"qa_scheduler":h.scheduler_diagnostic(),"scope":"Real paused-route source, original identity/pose/inventory and normal native input. Branch endpoint only; no fresh whole campaign, exported build or actual ENet certification."}
	data.merge(extra)
	FileAccess.open(output.get_basename()+"-branch-metadata.json",FileAccess.WRITE).store_string(JSON.stringify(data,"\t"))

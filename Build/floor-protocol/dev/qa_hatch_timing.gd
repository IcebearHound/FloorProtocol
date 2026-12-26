extends "res://dev/qa_threshold_pressure.gd"
## Native D5-06 breach -> D5-07. No injected poses, held physics or disabled
## cameras. --profile-loading adds the nested CPU scopes already in the game.
## --compare-support compares every attacker ground check against the previous
## sweep-first order. Do not use frame times from that run as a speed result.
## Set FLOOR_PROTOCOL_QA_DIR, FLOOR_PROTOCOL_QA_TIMING=realtime
## and the normal CONTINUOUS_FILE, _RESULT, _RESUME and _STOP settings.
const Trace=preload("res://scripts/campaign/loading_trace.gd")
var detail=false
var previous_us=0
var previous_task=""
var previous_fixed=0
var fixed_us=0
var previous_read=false
var results=[]
var costs={}
var peak_samples=0

func hatch_task() -> String:
	var f=c.public.five_day
	if f.event!="D5-06": return ""
	for id in ["press","bar","pin","release","latch"]:
		if not f.done.has(id): return id
	return ""

func fixed_start():
	if not fixed_us: fixed_us=Time.get_ticks_usec()

func next_frame():
	var now=Time.get_ticks_usec()
	var ticks=Engine.get_physics_frames()
	var readback=captures>0 or now<=last_read
	if previous_us>0 and not previous_task.is_empty() and not previous_read and not readback and previous_us>last_read:
		var gpu=RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		var cpu=RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		var draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var visible=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var a=c.five_day.actors.siege_0; var b=c.five_day.actors.well_watcher
		results.append([previous_task,now-previous_us,ticks-previous_fixed,now-fixed_us if fixed_us else 0,cpu,gpu,draws,visible,a.position,b.position])
		if detail: collect()
	if detail: Trace.samples.clear()
	previous_us=now; previous_fixed=ticks; previous_read=readback
	previous_task=hatch_task(); fixed_us=0

func collect():
	peak_samples=maxi(peak_samples,Trace.samples.size())
	for row in Trace.samples:
		var label=row.label
		if label.begins_with("actors/siege_") and not label.begins_with("actors/siege_0/"): label="crowd"
		var key=previous_task+" "+label
		var cost=costs.get(key,[0.,0,0.])
		cost[0]+=row.ms; cost[1]+=1; cost[2]=maxf(row.ms,cost[2])
		costs[key]=cost

func traces(enabled: bool):
	c.loading_trace_ticks=20000 if enabled else 0
	c.set_meta("profile_presentation",enabled)
	c.set_meta("profile_fixed_detail",enabled)
	for key in ["siege_0","well_watcher"]:
		c.five_day.actors[key].set_meta("profile_actor_motion",enabled)
	Trace.samples.clear()

func save_timings():
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var frames=FileAccess.open(folder.path_join("hatch.tsv"),FileAccess.WRITE)
	frames.store_line("stage\tspan_us\tticks\tfixed_us\troot_cpu_ms\troot_gpu_ms\tdraws\troot_draws\tentry_xyz\tgarage_xyz")
	for r in results:
		frames.store_line("%s\t%d\t%d\t%d\t%.4f\t%.4f\t%d\t%d\t%s\t%s"%r)
	frames.close()
	if not detail: return
	var scopes=FileAccess.open(folder.path_join("scopes.tsv"),FileAccess.WRITE)
	scopes.store_line("stage\tlabel\tsum_ms\tcount\tpeak_ms")
	for key in costs:
		var row=costs[key]
		scopes.store_line("%s\t%s\t%.3f\t%d\t%.3f"%[key.get_slice(" ",0),key.get_slice(" ",1),row[0],row[1],row[2]])
	scopes.close()

func route():
	if not check(native_route_scheduler and current_endpoint()=="D5-06" and OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D5-07","restore a D5-06 breach and play to D5-07 in real time"): return
	detail=OS.get_cmdline_user_args().has("--profile-loading")
	var guards={}
	if OS.get_cmdline_user_args().has("--compare-support"):
		for key in ["siege_0","well_watcher"]:
			var actor=c.five_day.actors[key]
			guards[key]=actor.step_guard
			actor.step_guard=preload("res://dev/qa_support_order.gd").Probe.new()
	if detail: traces(true)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	process_frame.connect(next_frame)
	physics_frame.connect(fixed_start)
	await super.route()
	physics_frame.disconnect(fixed_start)
	process_frame.disconnect(next_frame)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),false)
	if detail:
		traces(false)
		check(not costs.is_empty() and peak_samples<50000,"all nested timers fit between frame boundaries")
	for key in guards:
		var actor=c.five_day.actors[key]
		var probe=actor.step_guard
		print("HATCH_SUPPORT ",key," ",JSON.stringify(probe.report()))
		check(probe.count>0 and probe.changed==0,key+": matching support throughout approach, open leaf and garage crossing")
		actor.step_guard=guards[key]
	save_timings()
	for id in ["press","bar","pin","release","latch"]:
		var spans=[]; var fixed=0; var elapsed=0
		for row in results:
			if row[0]!=id: continue
			spans.append(row[1]); fixed+=row[3]; elapsed+=row[1]
		spans.sort()
		if spans.is_empty(): continue
		print("HATCH_TIMING ",id," n=",spans.size()," median_ms=",spans[spans.size()/2]*.001," p95_ms=",spans[floori(.95*spans.size())]*.001," fixed_window=",float(fixed)/elapsed)

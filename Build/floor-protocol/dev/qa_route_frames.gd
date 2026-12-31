extends "res://dev/qa_five_day_continuous.gd"
## Off-screen pacing diagnostics, not a GPU benchmark. Keep native time
## and simulated time separate. Mark screenshot readbacks and boot separately
## so a WebP encode cannot be misattributed to walking past a doorway.
var timing: FileAccess
var sink: FileAccess
var earlier=0
var captures=0
var last_tag=""
var last_read=0

func run():
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty() or OS.get_environment("FLOOR_PROTOCOL_QA_TIMING") not in ["realtime",NATIVE_5X]:
		push_error("Set a test output directory and use a native route scheduler")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	sink=FileAccess.open(folder.path_join("frames.tsv"),FileAccess.WRITE)
	if sink==null: quit(2); return
	sink.store_line("us\tspan_us\tphase\tmode\tdraws\tobjects\tvideo_kib\tframe\tquality\tmsaa\tp_mesh\tp_surface\tp_draw\tp_2d\tp_spec")
	# Let the standalone --profile-loading run attribute gameplay cost too.
	# Keep the original frame log comparable and measurement opt-in.
	if OS.get_environment("FLOOR_PROTOCOL_MEASURE_VIEWPORT")=="1" or "--profile-loading" in OS.get_cmdline_user_args():
		timing=FileAccess.open(folder.path_join("viewport.tsv"),FileAccess.WRITE)
		if not timing: sink.close(); quit(2); return
		timing.store_line("us\tcpu_ms\tgpu_ms\tphysics_ms\tprocess_ms\tsetup_ms\tprimitives\tframe\tphysics_frame\tvisible_draws\tshadow_draws\tvisible_primitives\tshadow_primitives")
		path_log=FileAccess.open(folder.path_join("motion.tsv"),FileAccess.WRITE)
		if not path_log: sink.close(); timing.close(); quit(2); return
		path_log.store_line("us\taction\tpanel\ttravel_m\tpan_deg")
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	scoped=OS.get_environment("FLOOR_PROTOCOL_ROUTE_SCOPES")=="1" and "--profile-loading" in OS.get_cmdline_user_args()
	if scoped:
		stalls=FileAccess.open(folder.path_join("stalls.tsv"),FileAccess.WRITE)
		if not stalls:
			push_error("Cannot write long-frame timestamps")
			quit(2)
			return
		stalls.store_line("us\tframe\tphase\tmode\tspan_us\tpre_draw_us\tpost_draw_us\tfirst_fixed_us\tphysics_ticks\tspans_over_4ms")
		RenderingServer.frame_pre_draw.connect(route_pre_draw)
		RenderingServer.frame_post_draw.connect(route_post_draw)
		physics_frame.connect(fixed_start)
	earlier=Time.get_ticks_usec()
	process_frame.connect(sample_frame)
	await super.run()
	process_frame.disconnect(sample_frame)
	sink.close()
	if scoped:
		physics_frame.disconnect(fixed_start)
		RenderingServer.frame_pre_draw.disconnect(route_pre_draw)
		RenderingServer.frame_post_draw.disconnect(route_post_draw)
		stalls.close()
		write_costs(folder.path_join("scopes.tsv"))
		if passage_log: passage_log.close()
	if timing:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),false)
		timing.close()
		path_log.close()

# Disambiguate a stationary scene from an actual pan. Keep the established
# frames.tsv schema: readback and menu frames must never count as walking.
var path_log:FileAccess
var eye_at=Vector3.ZERO
var eyes=Vector3.ZERO
var tracked_body=0
var last_input=""
var last_mode=""

func record_motion(now:int,mode:String):
	var step=0.
	var turn=0.
	var action=mode
	var opened=""
	if mode in ["field","pause","panel","speech"] and is_instance_valid(p.camera):
		var body=p.get_instance_id()
		var point=p.global_position
		var forward=-p.camera.global_basis.z.normalized()
		if tracked_body==body and last_mode=="field" and mode=="field":
			step=Vector2(point.x-eye_at.x,point.z-eye_at.z).length()
			turn=rad_to_deg(forward.angle_to(eyes))
			action="jump" if step>1. or turn>38. else "pan" if turn>.55 else "walk" if step>.005 else "still"
		elif mode=="field": action="return"
		eye_at=point
		eyes=forward
		tracked_body=body
		if mode=="panel":
			opened=c.handbook.page if c.modal_key=="handbook" else c.modal_key
			if last_mode!=mode or last_input!=opened: action="open"
	else:
		tracked_body=0
	path_log.store_line("%d\t%s\t%s\t%.5f\t%.3f"%[now,action,opened,step,turn])
	last_input=opened
	last_mode=mode

func sample_frame():
	var now=Time.get_ticks_usec()
	var tag="boot"
	var mode="startup"
	if is_instance_valid(c) and is_instance_valid(p) and c.active and c.public.has("five_day"):
		tag=current_endpoint()
		mode="field"
		if c.paused: mode="pause"
		elif game.ui_block or c.panel.visible: mode="panel"
		elif not c.actions.talking.is_empty(): mode="speech"
	if captures or earlier<=last_read: mode="capture"
	if scoped: sample_costs(now,tag,mode)
	if tag!=last_tag:
		sink.flush()
		last_tag=tag
	var draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var video=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1024
	# These are cumulative counts. A jump in draws that must compile on demand
	# (p_draw) is distinct from a busy frame that simply submits many meshes.
	var quality=game.graphics_quality if is_instance_valid(game) else -1
	var mesh=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH))
	var surface=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE))
	var draw=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
	var canvas=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS))
	var special=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
	sink.store_line("%d\t%d\t%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d"%[
		now,now-earlier,tag,mode,draws,objects,video,Engine.get_frames_drawn(),
		quality,root.msaa_3d,mesh,surface,draw,canvas,special])
	earlier=now
	if not timing: return
	record_motion(now,mode)
	var rid=root.get_viewport_rid()
	timing.store_line("%d\t%.3f\t%.3f\t%.3f\t%.3f\t%.3f\t%d\t%d\t%d\t%d\t%d\t%d\t%d"%[
		earlier,RenderingServer.viewport_get_measured_render_time_cpu(rid),
		RenderingServer.viewport_get_measured_render_time_gpu(rid),
		1000.*Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),
		1000.*Performance.get_monitor(Performance.TIME_PROCESS),
		RenderingServer.get_frame_setup_time_cpu(),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Engine.get_frames_drawn(),Engine.get_physics_frames(),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])

func capture_endpoint(tag: String="endpoint"):
	captures+=1
	await super.capture_endpoint(tag)
	captures-=1
	last_read=Time.get_ticks_usec()

# Optional cost attribution for short extracts. Enable with --profile-loading
# and FLOOR_PROTOCOL_ROUTE_SCOPES=1. Group by the mode at the BEGINNING of
# each interval. Parent and child clocks overlap; compare, don't sum them.
const CostLog=preload("res://scripts/campaign/loading_trace.gd")
var scoped=false
var cost_group=""
var cost_totals={}
var first_fixed=0
var fixed_at=0
var stalls: FileAccess
var pre_us=0
var post_us=0

func route_pre_draw():
	pre_us=Time.get_ticks_usec()

func route_post_draw():
	post_us=Time.get_ticks_usec()

# Same process-to-process interval as frames.tsv. Offsets from its beginning,
# not GPU durations; -1 means the signal did not occur in this interval.
# Nested trace spans overlap. Keep their offsets instead of summing them.
func trace_hitch(now: int,fixed: int):
	var events=[]
	for span in CostLog.samples:
		if span.ms>=4. and span.ended_us>=earlier:
			events.append([span.scope,span.label,span.started_us-earlier,span.ended_us-earlier])
	stalls.store_line("%d\t%d\t%s\t%d\t%d\t%d\t%d\t%d\t%s"%[
		now,Engine.get_frames_drawn(),cost_group,now-earlier,
		pre_us-earlier if pre_us>=earlier else -1,post_us-earlier if post_us>=earlier else -1,
		first_fixed-earlier if first_fixed else -1,fixed-fixed_at,JSON.stringify(events)])

func fixed_start():
	if first_fixed==0: first_fixed=Time.get_ticks_usec()

func tally(row: Dictionary,label: String,ms: float):
	var sample=row.get(label)
	if sample==null:
		sample=[0,0.,0.]
		row[label]=sample
	sample[0]+=1
	sample[1]+=ms
	sample[2]=maxf(sample[2],ms)

# The borrowed street has a second viewport. Keep its previous draw and
# current cover/return state keyed by frame, without changing frames.tsv.
var passage_log: FileAccess
var passage_live=false

func sample_passage(now: int,tag: String):
	var mine=c.five_day.air.lost.mine if is_instance_valid(c) and c.active and is_instance_valid(p) and p.lost else null
	if not mine and not passage_live: return
	passage_live=mine!=null
	if not passage_log:
		var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
		passage_log=FileAccess.open(folder.path_join("passage.tsv"),FileAccess.WRITE)
		if not passage_log:
			push_error("Could not save passage timing")
			return
		passage_log.store_line("frame\tus\tphase\tkind\tout_s\tstreet_off\tvisible_draws\tshadow_draws\tfixed_us\tsetup_ms")
	var room=mine.stage.room if mine and is_instance_valid(mine.stage) else null
	var calls=Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME
	var setup=0.
	for span in CostLog.samples:
		if span.scope.begins_with("lost/"): setup+=span.ms
	passage_log.store_line("%d\t%d\t%s\t%d\t%.4f\t%d\t%d\t%d\t%d\t%.3f"%[
		Engine.get_frames_drawn(),now,tag,mine.row.kind if mine else -1,mine.row.out if mine else -1.,
		int(root.disable_3d),room.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,calls) if room else 0,
		room.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,calls) if room else 0,now-first_fixed if first_fixed else 0,setup])

func sample_costs(now: int,tag: String,mode: String):
	sample_passage(now,tag)
	var fixed=Engine.get_physics_frames()
	if cost_group!="" and mode!="capture" and mode!="startup" and earlier>last_read:
		if now-earlier>50000: trace_hitch(now,fixed)
		if not cost_totals.has(cost_group): cost_totals[cost_group]={}
		var row=cost_totals[cost_group]
		tally(row,"interval",(now-earlier)*.001)
		tally(row,"fixed_window",(now-first_fixed)*.001 if first_fixed else 0.)
		tally(row,"outside_fixed",(first_fixed-earlier if first_fixed else now-earlier)*.001)
		for i in fixed-fixed_at: tally(row,"physics_tick",0.)
		for span in CostLog.samples:
			if span.scope in ["first_tick","game_fixed_tick"]: tally(row,span.label,span.ms)
	CostLog.samples.clear()
	first_fixed=0
	fixed_at=fixed
	cost_group=""
	if mode=="startup" or mode=="capture": return
	cost_group=tag+"\t"+mode
	if c.loading_trace_ticks<20:
		c.loading_trace_ticks=120
		c.set_meta("profile_fixed_detail",true)
		c.set_meta("profile_presentation",true)
		p.set_meta("profile_player_physics",true)
		for actor in c.five_day.actors.values():
			if is_instance_valid(actor): actor.set_meta("profile_actor_motion",true)

func write_costs(path: String):
	var table=FileAccess.open(path,FileAccess.WRITE)
	if table==null:
		push_error("Could not save timing breakdown")
		quit(2)
		return
	table.store_line("phase\tmode\tlabel\tcount\tsum_ms\tmax_ms")
	for group in cost_totals:
		for label in cost_totals[group]:
			var row=cost_totals[group][label]
			table.store_line("%s\t%s\t%d\t%.4f\t%.4f"%[group,label,row[0],row[1],row[2]])
	table.close()

extends "res://dev/qa_five_day_continuous.gd"
## Off-screen pacing diagnostics, not a GPU benchmark. Keep native time
## and simulated time separate. Mark screenshot readbacks and boot separately
## so a WebP encode cannot be misattributed to walking past a doorway.
var sink: FileAccess
var earlier=0
var captures=0
var last_tag=""
var last_read=0

func run():
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty() or OS.get_environment("FLOOR_PROTOCOL_QA_TIMING")!="realtime":
		push_error("Set a test output directory and use realtime playback")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	sink=FileAccess.open(folder.path_join("frames.tsv"),FileAccess.WRITE)
	if sink==null: quit(2); return
	sink.store_line("us\tspan_us\tphase\tmode\tdraws\tobjects\tvideo_kib\tframe")
	earlier=Time.get_ticks_usec()
	process_frame.connect(sample_frame)
	await super.run()
	process_frame.disconnect(sample_frame)
	sink.close()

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
	if tag!=last_tag:
		sink.flush()
		last_tag=tag
	var draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var video=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1024
	sink.store_line("%d\t%d\t%s\t%s\t%d\t%d\t%d\t%d"%[now,now-earlier,tag,mode,draws,objects,video,Engine.get_frames_drawn()])
	earlier=now

func capture_endpoint(tag: String="endpoint"):
	captures+=1
	await super.capture_endpoint(tag)
	captures-=1
	last_read=Time.get_ticks_usec()

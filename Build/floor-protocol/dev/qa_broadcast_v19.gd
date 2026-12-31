extends SceneTree
## Media regression only: no completed tasks, inventory or player placement.
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
const Approved=preload("res://scripts/campaign/five_day_broadcast_media.gd")
class Context extends RefCounted:
	const ORIGIN=Vector3.ZERO
	var model
	var game={"authority":false}
	var home_lighting={"memory":null}
	var public={}
	var modal_key=""
	var paused=false
	var failure=false
class ReceiverRoom extends RefCounted:
	var c
	var tv
	var root=Node3D.new()
	var media=preload("res://scripts/campaign/five_day_media.gd").new()
	var evacuation={"bridge":Vector3.ZERO}
	var underground={"well":{"CENTER":Vector3.ZERO},"repair":{"BENCH":Vector3.ZERO}}
	var refuge_radio:
		get: return self
	func powered(_view): return true
	func station_target(_key): return root
class NoCamera extends "res://scripts/campaign/five_day_tv_camera.gd":
	func visuals(): pass
var failures=[]
var checks=0
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks+=1; print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
func frames(count=4):
	for i in count: await process_frame
func check_receiver(context,tv):
	var room=ReceiverRoom.new(); room.c=context; room.tv=tv; tv.w=room
	root.add_child(room.root); context.game.local_player=room.root
	var f=context.public.five_day
	f.world.broadcast.finished=true
	f.event="D5-03"; f.world.well_repair={"call_sent":true,"cough_sent":true}
	var output=room.media; output.setup(room); output.visuals()
	check(output.cues.is_empty(),"a restored shaft does not repeat a completed call and cough")
	f.world.well_repair.cough_sent=false; output.visuals()
	f.world.well_repair.cough_sent=true; output.visuals(); output.visuals()
	check(output.cues.size()==1,"a new crank attempt sounds once, not on every snapshot")
	f.event="E-01"; f.event_seconds=11.; f.elapsed=91.
	output.visuals(); await frames()
	var speech=output.speech
	check(output.cues.is_empty() and speech.playing and absf(speech.get_playback_position()-11.)<.6,"a late arrival seeks the current dawn sentence without the previous scene's cues")
	var playback=speech.get_stream_playback()
	tv.hold_playback(); tv.hold_playback()
	var mark=speech.get_playback_position()
	await create_timer(.35).timeout
	check(speech.stream_paused and not output.voice_active() and absf(speech.get_playback_position()-mark)<.08,"no visual tick is needed to silence a paused room")
	tv.visuals(); output.visuals(); await frames()
	check(output.voice_active() and speech.get_stream_playback()==playback,"a stationary clock resumes the same clip")
	tv.suspend()
	f.elapsed+=8.; f.event_seconds+=8.
	tv.visuals(); output.visuals()
	check(not output.voice_active(),"a background guest stays silent while host time moves")
	tv.resume(); tv.visuals(); output.visuals(); await frames()
	check(output.voice_active() and absf(speech.get_playback_position()-19.)<.6,"returning joins the host instead of replaying the missed passage")
	context.modal_key="five_broadcast_master"; output.visuals()
	f.elapsed+=40.; f.event_seconds+=40.
	context.modal_key=""; output.visuals()
	check(not output.voice_active() and not speech.playing,"the end of a private screening cannot resurrect an expired bulletin")
	output.restore(); room.root.queue_free(); await frames()

func run():
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): folder="res://qa"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	root.unfocusable=true
	var model=preload("res://scripts/campaign/campaign_state.gd").new(); model.begin_five_day(26141001)
	check(Approved.matches(model.data.five_day.codes),"new campaign identifiers exactly match the approved v19 narration and cards")
	check(model.data.five_day.codes.section.begins_with("M-") and model.data.five_day.codes.repair.is_valid_int(),"unrelated task identifiers remain generated")
	# A clean checkout doesn't ship the October playtester's checkpoint.
	# Exercise the original per-session ID format through the real save path.
	var old=preload("res://scripts/campaign/campaign_state.gd").new()
	old.begin_five_day(26141002)
	old.data.five_day.codes.merge({"notice":"HY-427","update":"HY-816","batch":"14","answer":"青灯 231","frequency":"F-"+str(old.data.frequency)},true)
	var slot=folder.path_join("pre-v19.json")
	check(old.save_game(slot),"save a session using the pre-v19 identifier scheme")
	var legacy=preload("res://scripts/campaign/campaign_state.gd").new()
	if not legacy.load_game(slot): push_error(legacy.error); quit(1); return
	check(legacy.data.five_day.codes==old.data.five_day.codes and not Approved.matches(legacy.data.five_day.codes),"loading preserves every original verification identifier")
	var checkpoint="res://qa/accepted-checkpoint-D5-05-after-refuge-20261001.json"
	if FileAccess.file_exists(checkpoint):
		var original=JSON.parse_string(FileAccess.get_file_as_string(checkpoint))
		var october=preload("res://scripts/campaign/campaign_state.gd").new()
		check(october.load_game(checkpoint) and october.data.five_day.codes==original.five_day.codes and not Approved.matches(october.data.five_day.codes) and Film.correction_time(october.data.five_day.codes)=="23:50","October D5-05 checkpoint keeps legacy codes and schedule")
	check(Film.correction_time(model.data.five_day.codes)=="00:10" and Film.correction_time(legacy.data.five_day.codes)=="23:50","ready and legacy recordings keep their own broadcast time")
	var shots=Film.shots(model.data.five_day.codes)
	check(shots.size()==12 and is_equal_approx(float(shots.back().end),Approved.MAIN_DURATION) and is_equal_approx(float(shots[9].start),135.132),"TV receipts and subtitles use actual v19 shot boundaries")
	check(Film.text("correction",model.data.five_day.codes).contains("零时十分") and Film.text("dawn",model.data.five_day.codes).contains(model.data.five_day.codes.answer),"formal correction and morning records match supplied narration")
	var context=Context.new(); context.model=model
	model.data.five_day.event="D5-01"; model.data.five_day.world={"broadcast":{"elapsed":8.0,"receipts":{},"finished":false}}
	context.public=model.public_view()
	var tv=preload("res://scripts/campaign/five_day_tv.gd").new(); tv.c=context; tv.cinema=NoCamera.new()
	tv.viewport=SubViewport.new(); tv.viewport.size=Vector2i(960,720); tv.viewport.disable_3d=true; root.add_child(tv.viewport)
	tv.film=preload("res://scripts/campaign/five_day_broadcast_screen.gd").new(); tv.viewport.add_child(tv.film)
	tv.ready_video=VideoStreamPlayer.new(); tv.ready_video.stream=load(Approved.path("main")); tv.ready_video.expand=true; tv.ready_video.size=Vector2(960,720); tv.ready_video.volume_db=-80; tv.viewport.add_child(tv.ready_video)
	var screen=ShaderMaterial.new()
	screen.shader=Shader.new()
	screen.shader.code="shader_type spatial; uniform sampler2D programme; uniform bool powered;"
	tv.bindings.append({"material":screen})
	tv.visuals(); await create_timer(1.2).timeout
	var texture=tv.ready_video.get_video_texture()
	check(tv.ready_video.is_playing() and texture!=null and texture.get_width()>0,"live TV actually decodes the supplied Theora film")
	var voice=load(Approved.LIVE_VOICE)
	check(not tv.film.visible and absf(voice.get_length()-Approved.playback_duration("main"))<.06,"no opening still; the live voice runs for the same 1.3x print")
	tv.suspend()
	var held=tv.ready_video.stream_position
	context.public.five_day.world.broadcast.elapsed=tv.LEAD+held*Approved.MAIN_RATE
	await create_timer(.7).timeout
	check(tv.ready_video.paused and absf(tv.ready_video.stream_position-held)<.01,"losing focus holds the image even when the story tick is stopped")
	tv.resume(); tv.visuals(); await frames(5)
	check(not tv.ready_video.paused and tv.ready_video.stream_position>=held,"regaining focus continues forward")
	context.public.five_day.world.broadcast.elapsed=8+135.132; tv.visuals(); await frames(6)
	check(absf(tv.ready_video.stream_position-135.132/Approved.MAIN_RATE)<.5,"late join or load seeks the native decoder to the shared programme clock")
	await RenderingServer.frame_post_draw
	tv.viewport.get_texture().get_image().save_webp(folder.path_join("broadcast-v19-live-tv.webp"),true,.85)
	context.paused=true; tv.visuals(); var before=tv.ready_video.stream_position; await create_timer(.5).timeout
	check(absf(tv.ready_video.stream_position-before)<.01,"pause holds the decoded television frame")
	context.paused=false; context.public.five_day.world.broadcast.elapsed=8+40; tv.visuals(); await frames(5)
	check(absf(tv.ready_video.stream_position-40/Approved.MAIN_RATE)<.5,"checkpoint rewind seeks the decoder back without restarting the story")
	var aired=context.public.five_day.world.broadcast
	aired.finished=true; aired.elapsed=tv.LEAD+tv.duration()
	tv.visuals(); await frames()
	check(tv.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED and not tv.ready_video.is_playing(),"the broadcast releases its decoder and stops rendering at sign-off")
	check(screen.get_shader_parameter("programme")==tv.SIGNOFF and screen.get_shader_parameter("powered"),"finished programme leaves the same test card on the physical set")
	context.public.power=0; tv.visuals()
	check(not screen.get_shader_parameter("powered"),"no card without mains power")
	context.public.power=20; aired.finished=false; aired.elapsed=tv.LEAD+54
	tv.visuals(); await frames(7)
	check(screen.get_shader_parameter("programme")==tv.viewport.get_texture() and tv.ready_video.is_playing() and absf(tv.ready_video.stream_position-54/Approved.MAIN_RATE)<.6,"restoring a live checkpoint replaces the card and seeks the shared clock")
	await check_receiver(context,tv)
	tv.ready_video.stop(); tv.viewport.queue_free(); await frames()
	var speaker=AudioStreamPlayer3D.new(); speaker.bus="SFX"; root.add_child(speaker)
	var media=preload("res://scripts/campaign/five_day_media.gd").new(); media.speech=speaker
	for pair in [["wire","night"],["correction","correction"],["dawn","morning"]]:
		media.play_section(pair[0],Vector3(1,0,0),model.data.five_day.codes,1.0)
		check(speaker.playing and speaker.stream.resource_path==Approved.audio(pair[1]) and media.queued.is_empty(),"spatial "+pair[0]+" uses unchanged supplied PCM, with no duplicate synthesized voice")
		speaker.stop()
	# Use the actual plan and the reloaded IDs. HY-816 and 青灯 231 have
	# silent separators; the prefix is playing, so only its tail is queued.
	var plan=JSON.parse_string(FileAccess.get_file_as_string(media.DIR+"speech-plan.json"))
	check(plan is Dictionary and plan.has("sections"),"packaged legacy broadcast plan")
	if plan is Dictionary and plan.has("sections"):
		media.plan=plan
		var tails={
			"correction":["token-72.wav","token-89.wav","token-56.wav","token-49.wav","token-54.wav","correction-02.wav"],
			"dawn":["token-49.wav","token-52.wav","dawn-02.wav","token-38738.wav","token-28783.wav","token-50.wav","token-51.wav","token-49.wav","dawn-04.wav"]
		}
		for bulletin in tails:
			media.play_section(bulletin,Vector3(1,0,0),legacy.data.five_day.codes)
			check(speaker.playing and speaker.stream.resource_path==media.DIR+bulletin+"-00.wav" and media.queued==tails[bulletin],"legacy "+bulletin+" queues the saved identifiers in spoken order")
			speaker.stop()
			var playable=true
			for part in tails[bulletin]:
				media.next_clip()
				playable=playable and speaker.playing and speaker.stream.resource_path==media.DIR+part and speaker.stream.get_length()>0.
				speaker.stop()
			check(playable and media.queued.is_empty(),"legacy "+bulletin+" plays each imported clip through the final phrase")
	for kind in ["night","correction","morning"]:
		var video=VideoStreamPlayer.new(); video.stream=load(Approved.path(kind)); video.volume_db=-80; video.expand=true; video.size=Vector2(640,480); root.add_child(video); video.play()
		await create_timer(.6).timeout; texture=video.get_video_texture()
		check(video.stream_position>.1 and texture!=null and texture.get_width()>0,"record player decodes approved "+kind+" film")
		video.stop(); video.queue_free(); await frames()
	speaker.queue_free(); await frames()
	FileAccess.open(folder.path_join("broadcast-v19-media.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"scope":"Real native decoder, shared-time seek/pause/rewind, supplied PCM and legacy identifier preservation; no gameplay route"},"\t"))
	print("BROADCAST_V19_MEDIA ",checks," checks ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

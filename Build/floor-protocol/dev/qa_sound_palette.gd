extends SceneTree
## Run with --headless --audio-driver Dummy --script res://dev/qa_sound_palette.gd -- --audio-qa
## No scene, save game, renderer, or speaker output is required.
const Sound=preload("res://scripts/sound.gd")
const UI=preload("res://scripts/ui_sound.gd")
const World=preload("res://scripts/world_interaction_audio.gd")
const Steps=preload("res://scripts/shoe_contact.gd")
const Hearing=preload("res://scripts/nearby_sounds.gd")

class Room extends Node3D:
	var sound: Node
	var phase="playing"
	var noise_cues=false
	var campaign: Node
	var reception: Node
	var ui_block=false
	var local_player: Node3D

class Chapter extends Node:
	var game: Node
	var active=true
	var paused=false
	var failure=false
	var public={}
	var actions={"talking":{}}

var room=Room.new()
var sound=Sound.new()
var chapter=Chapter.new()
var failures=0
var checks=0

func _initialize(): run.call_deferred()

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func run():
	Engine.max_fps=60
	root.audio_listener_enable_3d=true
	root.add_child(room)
	room.sound=sound; sound.game=room
	room.local_player=Node3D.new(); room.add_child(room.local_player)
	var camera=Camera3D.new(); room.local_player.add_child(camera); camera.make_current()
	var listener=AudioListener3D.new(); room.local_player.add_child(listener); listener.make_current()
	chapter.game=room; room.add_child(chapter)
	room.add_child(sound); sound.set_process(false)
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--audio-qa"):
		sound.skill_check_sound("warning")
		sound.handset_ring()
		check(sound.samples.is_empty() and sound.effect_pool.is_empty() and sound.ui_audio.pool.is_empty(),"ordinary headless sessions must not open the audio bank")
	else:
		sound.drone.stop()
		catalogue()
		if failures==0:
			await mix()
			interactions()
			feedback()
			await score()
	room.free()
	await process_frame
	print("SOUND_PALETTE checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func catalogue():
	var warmed=Sound.startup_streams()
	var paths=Sound.effects(Sound.DEFAULT_SFX_IDS)
	var known={}
	for key in paths:
		var stream=sound.samples.get(key)
		check(stream is AudioStream and stream.get_length()>0. and stream.resource_path==paths[key] and paths[key] in warmed,"missing or misrouted effect: "+key)
		if key.begins_with("step_") or "/field/" in paths[key]:
			check(stream is AudioStreamWAV and not stream.stereo and not known.has(stream),"positional cue requires its own mono stream: "+key)
			known[stream]=true
	var ui_paths=UI.paths()
	for key in UI.LEVELS:
		var stream=sound.ui_audio.samples.get(key)
		check(stream is AudioStreamWAV and stream.resource_path==ui_paths[key] and stream.get_length()>0. and ui_paths[key] in warmed,"UI cue: "+key)
	for key in Steps.paths():
		check(sound.samples[key].get_length()>.38 and Sound.effect_priority(key)==0,"tread weight and priority: "+key)
	for key in ["step_wet","bed_drip","bed_ring","dry_cup"]:
		check(sound.samples[key] is AudioStreamWAV and not sound.samples[key].stereo,"landing/tea cue: "+key)
	for path in ["res://assets/steep/dry_cup.wav","res://assets/five-day/reversed_breath.wav","res://assets/audio/robot_break.wav"]:
		check(load(path).get_length()>0.,"story cue: "+path)
	for key in ["at_the_door","dead_circuit"]:
		var loop=sound.music_streams.get(key)
		check(loop is AudioStreamOggVorbis and loop.loop and loop.get_length()>40. and loop.resource_path in warmed,"prewarmed music loop: "+key)
	var accent=sound.music_sting.stream
	check(accent is AudioStreamOggVorbis and not accent.loop and accent.resource_path in warmed and sound.music_sting.bus=="Music","one-shot string accent on the music bus")
	var rain=load("res://assets/audio/registry_rain/eaves.ogg")
	check(rain.loop and rain.get_length()>15. and sound.drone.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"continuous rain and room tone")
	for key in ["latch","knuckle","door"]:
		var one=load("res://assets/audio/registry_rain/"+key+".ogg")
		check(not one.loop and one.get_length()>(.8 if key=="latch" else .23),"one shot and key-rack seek: "+key)
	check(Hearing.kind("lift_chime")==Hearing.BELL and Hearing.kind("door_knock")==Hearing.IMPACT and Hearing.kind("door_pound")==Hearing.IMPACT,"nearby sound categories")

func interactions():
	var at=Vector3(1,0,-2)
	chapter.paused=true
	check(not World.play(chapter,room,"drawer_open"),"paused chapter")
	chapter.paused=false
	for key in World.CUES:
		var source=Node3D.new(); room.add_child(source); source.position=at
		check(World.play(chapter,source,key,.0,.94),"motion starts: "+key)
		var audio=sound.get_node("WorldInteractionAudio")
		var voice=audio.pool[0]
		check(voice.playing and voice.bus=="SFX" and voice.stream==sound.samples[key] and is_equal_approx(voice.pitch_scale,.94) and is_equal_approx(voice.volume_db,World.CUES[key]),"wrong motion feedback: "+key)
		check(not World.play(chapter,source,key),"repeated motion: "+key)
		voice.stop(); source.free()
	var leaf=preload("res://scripts/campaign/indoor_leaf.gd")
	for release in [false,true]:
		leaf.latch(sound,at,release)
		var key="spindle_return" if release else "spindle_stop"
		check(sound.voices.back().stream==sound.samples[key] and sound.voices.back().global_position==at,"spindle side and motion: "+key)

func feedback():
	var ui=sound.ui_audio
	sound.ui("open",&"inventory")
	var first=ui.pool[ui.cursor-1]
	check(first.playing and first.bus=="UI" and first.stream==sound.samples.bag_open,"backpack opening")
	sound.ui("close",&"inventory")
	check(not first.playing and ui.pool[ui.cursor-1].stream==sound.samples.bag_close,"reversing does not double the zipper")
	sound.ui("tab",&"settings")
	check(ui.pool[ui.cursor-1].stream==UI.REGISTRY.tab,"settings leaf")
	sound.ui("cancel")
	check(ui.pool[ui.cursor-1].stream==ui.samples.cancel,"general UI returns to normal")
	sound.handset_ring()
	check(sound.voices.back().stream==sound.samples.handset,"phone ring")
	for kind in ["warning","good","great","miss"]:
		sound.skill_check_sound(kind)
		check(sound.voices.back().stream==sound.samples["skill_check_"+kind],"skill feedback: "+kind)
	var count=sound.voices.size()
	sound.skill_check_sound("other")
	check(sound.voices.size()==count,"unknown cue must stay silent")

func mixed(tap: AudioEffectCapture,seconds: float):
	# Dummy clocks audio independently of the SceneTree, especially at boot.
	var end=Time.get_ticks_msec()+5000
	while tap.get_frames_available()<AudioServer.get_mix_rate()*seconds and Time.get_ticks_msec()<end:
		await process_frame

func mix():
	# Capture the real post-bus mix under simultaneous UI and spatial traffic.
	var tap=AudioEffectCapture.new()
	tap.buffer_length=2.
	var index=AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,tap)
	await mixed(tap,.08)
	tap.clear_buffer()
	sound.effect("cheek_slap",-5.,.96)
	var palm=sound.voices.back()
	check(palm.playing and palm.stream==sound.samples.cheek_slap and palm.get_meta("sfx_priority")==2 and sound.music_duck_left>0.,"slap contact has a protected voice and ducks music")
	await mixed(tap,.32)
	var strike=tap.get_buffer(tap.get_frames_available())
	var hit_peak=0.
	for sample in strike: hit_peak=maxf(hit_peak,maxf(absf(sample.x),absf(sample.y)))
	check(hit_peak>.01 and hit_peak<.99,"victim hears a clear, unclipped impact")
	sound.music_duck_left=0.
	tap.clear_buffer()
	sound.skill_check_sound("warning")
	var warning=sound.voices.back()
	for key in Steps.paths(): sound.effect(key,-24.)
	sound.ui("notify")
	sound.spatial("door_pound",Vector3(-1,0,-2),-15.)
	check(warning.playing and warning.stream==sound.samples.skill_check_warning and warning.get_meta("sfx_priority")==2,"warning displaced by footsteps")
	check(sound.effect_pool.size()==12 and sound.spatial_pool.size()==16 and sound.ui_audio.pool.size()==8,"voice limits")
	check(sound.music_duck_left>0.,"nearby impact gives the cue space")
	await mixed(tap,.46)
	var frames=tap.get_buffer(tap.get_frames_available())
	AudioServer.remove_bus_effect(0,index)
	var peak=0.
	for frame in frames: peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
	print("SOUND_MIX frames=",frames.size()," peak_db=",linear_to_db(peak)," discarded=",tap.get_discarded_frames())
	check(frames.size()>1000 and tap.get_discarded_frames()==0 and peak>.002 and peak<.98,"mixed output silent, clipped or incomplete")

func score():
	room.campaign=chapter
	room.local_player=null
	sound.music_duck_left=0.
	var f={"event":"D1-03","done":{},"version":preload("res://scripts/campaign/five_day_rules.gd").VERSION}
	chapter.public={"stage":"home","five_day":f}
	var accent=sound.music_sting
	var bus=AudioServer.get_bus_index("Music")
	var tap=AudioEffectCapture.new()
	tap.buffer_length=1.
	var slot=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,tap)
	for pair in [["D1-03","at_the_door"],["D2-04","dead_circuit"]]:
		f.event=pair[0]
		sound.update_music(.01); sound.update_music(2.6)
		check(sound.music_a.stream==sound.music_streams[pair[1]] and sound.music_a.bus=="Music" and not accent.playing,"ambient deck: "+pair[1])
		# Cross the actual decoder seam without waiting a minute per loop.
		sound.music_a.seek(sound.music_a.stream.get_length()-.16)
		tap.clear_buffer()
		await mixed(tap,.40)
		var frames=tap.get_buffer(tap.get_frames_available())
		var peak=0.
		for frame in frames: peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
		check(frames.size()>1000 and peak>.0001 and peak<.12 and sound.music_a.get_stream_playback().get_loop_count()>0,"audible bounded wrap: "+pair[1])
	AudioServer.remove_bus_effect(bus,slot)
	var bed=sound.music_a.volume_db
	chapter.actions.talking={"actor":"caller"}; sound.update_music(.3)
	check(sound.music_a.volume_db<=bed-6.9,"dialogue ducks the power loop")
	chapter.actions.talking={}
	f.done.light=true; sound.update_music(.01)
	check(sound.music_mode=="tense" and sound.music_b.playing and accent.playing,"switch throws straight into the chase with one accent")
	var level=accent.volume_db
	sound.duck_for_cue("door_knock",.5); sound.update_music(.15)
	check(accent.volume_db<=level-8.9,"knocks cut through the accent")
	chapter.paused=true; sound.update_music(.1)
	chapter.paused=false; sound.update_music(.1)
	check(not accent.playing,"pause cancels the tail without replay")
	f.done.escape=true; sound.update_music(.01); sound.update_music(2.6)
	check(sound.music_mode=="exploration" and not accent.playing,"escape clears danger")
	f.event="D2-01"; f.done={"open":true}; sound.update_music(.1)
	check(sound.music_mode=="tense" and not accent.playing,"loading into danger is not a new scare")
	f.event="D4-01"; f.done={}; sound.update_music(.1)
	f.done.open=true; sound.update_music(.1)
	check(accent.playing,"the next incident can sound")
	chapter.failure=true; sound.update_music(.1)
	check(not accent.playing and sound.music_mode=="dark","failure cancels the accent")

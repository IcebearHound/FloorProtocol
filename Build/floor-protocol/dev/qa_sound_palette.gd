extends SceneTree
## Run with --headless --audio-driver Dummy --script res://dev/qa_sound_palette.gd -- --audio-qa
## Append --print-cue-only for just the phone achievement print and button cue routing.
## No scene, save game, renderer, or speaker output is required.
const Sound=preload("res://scripts/sound.gd")
const UI=preload("res://scripts/ui_sound.gd")
const World=preload("res://scripts/world_interaction_audio.gd")
const Steps=preload("res://scripts/shoe_contact.gd")
const Treads=preload("res://scripts/enemy_treads.gd")
const Hearing=preload("res://scripts/nearby_sounds.gd")

class Room extends Node3D:
	var sound: Node
	var hud: Node
	var campaign_loading={"busy":false}
	var phase="playing"
	var noise_cues=false
	var campaign: Node
	var reception: Node
	var ui_block=false
	var local_player: Node3D
	var blocked=false
	var state={}
	var monsters={"views":{}}
	var world={"layout":self}
	var material="tile"
	func clear_line(_from,_to) -> bool: return not blocked
	func at(_point) -> Dictionary: return {"floor":material}

class Chapter extends Node:
	const ORIGIN=Vector3.ZERO
	var map_kind="home"
	var map: Node3D
	var targets={}
	var life_view={"sleeping":false}
	var five_day={"local_hold":"","exchange":self}
	var c=self
	var game: Node
	var active=true
	var paused=false
	var failure=false
	var public={}
	var actions={"talking":{}}
	func line() -> Dictionary: return {}

class Listener extends Node3D:
	var peer_id=7
	var monitor=false
	var hidden=false
	var downed=false
	var captured=false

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
	if "--print-cue-only" in OS.get_cmdline_user_args():
		await print_cue()
		sound.free(); chapter.free(); room.free()
		await process_frame
		print("PRINT_CUE checks=",checks," failures=",failures)
		quit(1 if failures else 0)
		return
	room.sound=sound; sound.game=room
	room.local_player=Listener.new(); room.add_child(room.local_player)
	var camera=Camera3D.new(); room.local_player.add_child(camera); camera.make_current()
	var listener=AudioListener3D.new(); room.local_player.add_child(listener); listener.make_current()
	chapter.game=room; room.add_child(chapter)
	room.add_child(sound); sound.set_process(false)
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--audio-qa"):
		sound.skill_check_sound("warning")
		sound.handset_ring()
		check(sound.samples.is_empty() and sound.effect_pool.is_empty() and sound.ui_audio.pool.is_empty() and not sound.wall,"ordinary headless sessions must not open the audio bank")
	else:
		sound.drone.stop()
		catalogue()
		if failures==0:
			footfalls()
			await mix()
			interactions()
			relay_cues(camera,listener)
			feedback()
			await rooms()
			await incidents()
			await score()
	room.free()
	await process_frame
	print("SOUND_PALETTE checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func print_cue():
	var ui=UI.new()
	ui.game=room
	room.add_child(ui)
	var cues=[]
	ui.cue_accepted.connect(func(key,group):
		if key!="hover": cues.append([key,group]))
	var print_key=TextureButton.new()
	print_key.name="InspectPrint"
	print_key.texture_normal=load("res://assets/achievements/twice_due.webp")
	print_key.ignore_texture_size=true
	print_key.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	print_key.size=Vector2(108,108)
	room.add_child(print_key)
	await cue_click(print_key,cues,"confirm")
	print_key.tooltip_text="收起插画"
	await cue_click(print_key,cues,"cancel")
	print_key.set_meta("ui_cue","open")
	print_key.set_meta("ui_group",&"print")
	await cue_click(print_key,cues,"open",&"print")
	print_key.free()
	var back=Button.new()
	back.text="返回"; back.size=Vector2(108,48)
	room.add_child(back)
	await cue_click(back,cues,"cancel")

func cue_click(button: BaseButton,cues: Array,expected: String,group: StringName=&""):
	# Let automatic binding and the normal click cooldown finish.
	await create_timer(.12).timeout
	cues.clear()
	var at=button.get_global_transform_with_canvas()*(button.size*.5)
	var move=InputEventMouseMotion.new()
	move.position=at; move.global_position=at
	root.push_input(move,true)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT; event.pressed=pressed
		event.position=at; event.global_position=at
		root.push_input(event,true)
	await process_frame
	await process_frame
	check(cues==[[expected,group]],"%s: expected %s/%s, got %s"%[button.get_class(),expected,group,str(cues)])

static func stair_landing() -> Vector3:
	var grade=Sound.Echo.Section.L
	return grade.corner(grade.WELLS[Sound.Echo.Section.Walk.MAIN],1.,-grade.HALF,1.4)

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
	for key in ["b3_tap","b3_burr"]:
		check(Hearing.kind(key)==Hearing.BELL and Sound.effect_priority(key)==2,"B3 positional bells share the hearing category, not an effect slot: "+key)
	check(sound.samples.b3_tap.get_length()<.56 and sound.samples.b3_burr.get_length()>1.05,"B3 short strike and sustained armature")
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
	for key in Sound.Wall.LEVELS:
		var clip=sound.samples["wall_"+key]
		check(clip is AudioStreamOggVorbis and not clip.loop and clip.get_length()>2.,"isolated one shot: "+key)
	for key in ["at_the_door","dead_circuit"]+Sound.Wall.THEMES:
		var loop=sound.music_streams.get(key)
		check(loop is AudioStreamOggVorbis and loop.loop and loop.get_length()>40. and loop.resource_path in warmed,"prewarmed music loop: "+key)
	for key in Sound.Echo.THEMES:
		var stream=sound.music_streams.get(key)
		if key=="hollow_roost":
			# Three-second attack, followed by one five-second sustained phrase.
			check(stream is AudioStreamOggVorbis and stream.loop and is_equal_approx(stream.loop_offset,3.) and absf(stream.get_length()-8.)<.05 and stream.resource_path in warmed,"garage sting loops only after its attack")
		else:
			check(stream is AudioStreamOggVorbis and stream.loop and stream.get_length()>30. and stream.resource_path in warmed,"incident loop: "+key)
	for key in Sound.Echo.TEXTURES:
		var clip=sound.samples.get(key)
		if key.begins_with("talon_") or key=="plank_seat":
			var span=Vector2(.85,1.) if key=="plank_seat" else Vector2(.32,.56)
			check(clip is AudioStreamOggVorbis and not clip.loop and clip.get_length()>span.x and clip.get_length()<span.y and clip.resource_path in warmed,"individual garage contact: "+key)
		else:
			check(clip is AudioStreamOggVorbis and not clip.loop and clip.get_length()>1. and clip.resource_path in warmed,"incident cut: "+key)
	var rail=preload("res://scripts/campaign/night_score.gd")
	for key in rail.Trial.HIT:
		var take=Sound.Echo.CUES.get(key,[])
		check(take.size()==3 and take[0]=="rail_"+key and take[0] in Sound.Echo.RAIL_THEMES and take[2]=="","dedicated rail score without a false warning: "+key)
	for key in Sound.Echo.RAIL_TEXTURES:
		check(not Sound.Echo.FOLEY.has(key) and key not in Sound.Echo.RAIL_THEMES,"prop must not start an unrelated incident: "+key)
	check(sound.samples.rail_reel.get_length()<rail.Signals.SHUTTER,"the film motor stops before the shutter closes")
	check(sound.samples.rail_pawl.get_length()<rail.Signals.DROP-rail.Signals.WEIGH,"the spring locks before the press falls")
	var section=Sound.Echo.Section
	var shift={"terraced":true,"elapsed":74.,"section_file":{},"imprints":{}}
	# Use the current HY-07 survey and a real private return lane. The same
	# coordinates outside the public building must not change another ear.
	var walk=section.Walk
	var landing=stair_landing()
	var wall=preload("res://scripts/campaign/safe07_underprint.gd").END
	check(section.cue(shift,Vector3(23.,0.,-12.))=="queue" and section.cue(shift,landing)=="sounding","ordinary office into the extra flight")
	var refund=preload("res://scripts/campaign/safe07_refund.gd")
	var remote=refund.place(19)+refund.MARK
	var visitor={"peer_id":2}
	walk.enter(shift,visitor,walk.RETURN)
	check(section.cue(shift,remote,walk.lane(shift,visitor))=="duplicate" and section.cue(shift,remote)=="","off-map return has its own bed")
	check(section.cue(shift,walk.INLET+Vector3(3.,0.,2.))=="duplicate","B4 lower counter carries the duplicate cue")
	check(section.cue(shift,landing,walk.WEST)=="sounding","return flight keeps the private stair cue")
	shift.section_file["knock"]=shift.elapsed
	check(section.adjustment(shift,"queue",wall)<=-12. and section.adjustment(shift,"queue",Vector3.ZERO)==0.,"leave silence around the witness only")
	for key in Sound.Echo.CUES:
		var cue=Sound.Echo.CUES[key]
		check(sound.music_streams.has(cue[0]) and (cue[2]=="" or cue[2] in Sound.Echo.TEXTURES),"incident sources: "+key)
	var accent=sound.music_sting.stream
	check(accent is AudioStreamOggVorbis and not accent.loop and accent.resource_path in warmed and sound.music_sting.bus=="Music","one-shot string accent on the music bus")
	var rain=load("res://assets/audio/registry_rain/eaves.ogg")
	check(rain.loop and rain.get_length()>15. and sound.drone.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"continuous rain and room tone")
	for key in ["latch","knuckle","door"]:
		var one=load("res://assets/audio/registry_rain/"+key+".ogg")
		check(not one.loop and one.get_length()>(.8 if key=="latch" else .23),"one shot and key-rack seek: "+key)
	check(Hearing.kind("lift_chime")==Hearing.BELL and Hearing.kind("door_knock")==Hearing.IMPACT and Hearing.kind("door_pound")==Hearing.IMPACT,"nearby sound categories")

func footfalls():
	var fx=sound.treads
	for key in Treads.paths():
		var clip=sound.samples[key]
		check(Hearing.kind(key)==Hearing.TREAD and Sound.effect_priority(key)==0,"footstep cue routing: "+key)
		check(clip.mix_rate==48000 and clip.loop_mode==AudioStreamWAV.LOOP_DISABLED and clip.get_length()>.3,"positional one-shot: "+key)
	var travel=Treads.Travel.new()
	var left=Vector3(-1,0,-2)
	check(not travel.advance(left,.1,.75,1.59),"no sound on spawn")
	check(travel.advance(left+Vector3.RIGHT*.36,.35,.75,.02) and travel.side==0,"left heel phase wraps")
	check(not travel.advance(left+Vector3.RIGHT*.36,.39,.75,1.2),"moving clip at a blocked door is silent")
	check(travel.advance(left+Vector3.RIGHT,.68,.75,1.01) and travel.side==1,"right heel contact")
	check(not travel.advance(left,.71,0.) and not travel.advance(left,.75,.75),"no attack or skid step")
	check(not travel.advance(left+Vector3.DOWN*4.2,.82,.75),"floor change is not a stride")
	check(not travel.advance(left,.2,.75) and not travel.advance(left+Vector3.RIGHT,.2,.75),"rewind and held packet")
	check(not travel.advance(left+Vector3.RIGHT,.99,.75),"no catch-up after suspension")
	check(Treads.floor_at(room,stair_landing())=="vault","concrete stair landing")
	for level in range(1,4):
		var car=Treads.Levels.FREIGHT+Vector3.UP*Treads.Levels.datum(level)
		check(Treads.floor_at(room,car)=="metal","metal lift car on B%d"%level)
	var below=Treads.Levels.FREIGHT+Vector3.UP*Treads.Levels.datum(4)
	check(Treads.floor_at(room,below)=="tile","no metal bleed onto the level below the lift")

	var m={"kind":"watcher","serial":16,"home":0,"mode":"walk","pos":left,"yaw":0.}
	room.state={"elapsed":1.,"monsters":[m],"rules":[]}
	var before=sound.voice_serial
	fx.facility(sound)
	m.pos.x+=.48; room.state.elapsed+=.3
	room.blocked=true
	fx.facility(sound); fx.facility(sound)
	check(sound.voice_serial==before+1,"exactly one spatial voice for a shoe, its floor, and a repeated snapshot")
	if sound.voices.is_empty(): return
	var shoe=sound.voices.back()
	var bus=AudioServer.get_bus_index(Treads.SCREEN)
	check(bus>=0 and AudioServer.get_bus_send(bus)=="SFX" and AudioServer.get_bus_effect(bus,0) is AudioEffectLowPassFilter,"partition obeys SFX volume")
	check(shoe.bus==Treads.SCREEN and shoe.volume_db<Treads.LEVEL.watcher-4.,"door masks the footfall")
	var pair=shoe.stream
	check(pair is AudioStreamSynchronized and pair.get_sync_stream(0)==sound.samples.step_hunt_watcher_0 and pair.get_sync_stream(1)==sound.samples.step_tile_0,"first shoe plus actual floor")
	var planted=shoe.global_position
	m.pos.z-=.2; room.state.elapsed+=.12
	fx.facility(sound)
	check(shoe.global_position==planted,"a step stays where it landed")
	shoe.stop(); sound.finish_effect_voice(shoe)
	room.blocked=false
	sound.spatial("handset",left)
	check(sound.voices.back()==shoe and shoe.bus=="SFX" and is_equal_approx(shoe.pitch_scale,1.),"reused voice loses obstruction and pitch")
	shoe.stop(); sound.finish_effect_voice(shoe)
	before=sound.voice_serial
	room.state.rules=["bell"]; room.state.elapsed=40.1
	m.pos.x+=.81; fx.facility(sound)
	room.state.elapsed=44.2; fx.facility(sound)
	m.serial+=1; m.pos.x+=.8; room.state.elapsed+=.2; fx.facility(sound)
	room.state.campaign_mode=true
	m.pos.x+=.8; room.state.elapsed+=.2; fx.facility(sound)
	check(sound.voice_serial==before and fx.patrol.is_empty(),"bell, recycled patrol and uniform ownership are silent in the fallback")
	room.state.monsters=[]; room.state.mimic_active=true
	room.state.mimic=left
	fx.facility(sound)
	room.state.mimic.x+=.61; room.state.elapsed+=.15; fx.facility(sound)
	room.state.mimic_watched=true
	room.state.mimic.x+=1.1; room.state.elapsed+=.24; fx.facility(sound)
	check(sound.voice_serial==before+1 and fx.patrol.is_empty(),"one wet contact, then a held stare")
	for voice in sound.voices.duplicate():
		voice.stop(); sound.finish_effect_voice(voice)
	room.state={}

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

func relay_cues(camera: Camera3D,listener: AudioListener3D):
	var relay=Camera3D.new(); room.add_child(relay)
	relay.position=Vector3(32.,1.64,0.)
	listener.clear_current(); relay.make_current()
	var step=Vector3(32.,.08,-2.)
	var latch=Node3D.new(); room.add_child(latch); latch.position=step
	var serial=sound.voice_serial
	sound.spatial("door",room.local_player.global_position)
	check(sound.voice_serial==serial and not World.play(chapter,room,"lock_cam"),"no slots for the unattended room")
	sound.treads.land(sound,"watcher","walk",step,0,1)
	check(sound.voice_serial==serial+1 and sound.voices.back().global_position==step,"both tread and pooled distance gates use the relay")
	check(World.play(chapter,latch,"lock_cam"),"mechanism pool follows the same listening point")
	var enemy=Sound.EnemyVoices.new()
	enemy.observe(sound,latch,"watcher","strike",1.,0)
	check(enemy.best.get("actor")==latch,"the nearby attack reaches the relay's cue selection")
	camera.make_current(); listener.make_current()
	sound.spatial("door",step)
	check(sound.voice_serial==serial+1,"the remote room loses its voice when observation ends")
	latch.free(); relay.free()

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

func rooms():
	var wall=sound.wall
	wall.rng.seed=1229
	room.campaign=chapter
	var p=room.local_player
	chapter.map=Node3D.new(); chapter.add_child(chapter.map)
	chapter.map.set_meta("layout_revision","huaiyin-v6")
	var buildings=Node3D.new(); buildings.name="Buildings"; chapter.map.add_child(buildings)
	var house=Node3D.new(); house.name="HouseA"; buildings.add_child(house)
	var desk=Node3D.new(); chapter.map.add_child(desk); desk.position=Vector3(38,1,0)
	chapter.targets.five_medical_table=desk
	check(wall.palette(chapter,Vector3.ZERO)==Sound.Wall.HOME and wall.palette(chapter,Vector3(20,0,0))==Sound.Wall.STREET,"home bounds separate the street")
	check(wall.palette(chapter,desk.position)==Sound.Wall.WARD and wall.palette(chapter,Vector3.DOWN*4)==Sound.Wall.BELOW,"use the actual ward and underground positions")
	var f={"event":"D1-01","done":{},"version":preload("res://scripts/campaign/five_day_rules.gd").VERSION}
	chapter.public={"stage":"home","five_day":f}
	room.phase="menu"
	sound.update_music(.1)
	check(sound.music_mode=="menu" and sound.music_a.stream==sound.music_streams.register,"menu uses the register theme")
	room.phase="playing"
	sound.music_duck_left=0.
	sound.update_music(.1)
	check(not wall.playing and wall.delay>=7. and sound.music_a.stream==sound.music_streams.plaster,"no load-time scare")
	wall.delay=0.
	room.ui_block=true; sound.update_music(.1)
	room.ui_block=false; sound.update_music(.1)
	check(not wall.playing and wall.delay>2.,"no catch-up after a popup")
	var bus=AudioServer.get_bus_index("SFX")
	var tap=AudioEffectCapture.new()
	var slot=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,tap)
	for voice in sound.voices.duplicate(): voice.stop(); sound.finish_effect_voice(voice)
	var last=""
	for i in 3:
		wall.delay=0.
		sound.update_music(.12)
		check(wall.playing and wall.previous in Sound.Wall.HOME and wall.previous!=last and wall.bus=="SFX" and wall.delay>=24.,"independent, spaced positional sounds without a repeat")
		last=wall.previous
		var start=wall.global_position
		p.position.x+=.4; sound.update_music(.1)
		check(wall.global_position==start,"the room, not the listener, holds the sound")
		if i==0:
			tap.clear_buffer()
			await mixed(tap,.70)
			var peak=0.
			for frame in tap.get_buffer(tap.get_frames_available()): peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
			print("THROUGH_WALL ",last," peak_db=",linear_to_db(peak))
			check(peak>.0001 and peak<.5,"spatial channel audible without clipping")
		sound.duck_for_cue("door_knock",.5); sound.update_music(.22)
		check(not wall.playing,"give a real knock the floor")
		sound.music_duck_left=0.
	AudioServer.remove_bus_effect(bus,slot)
	f.done.repair_sms=true; wall.delay=0.; sound.update_music(.1)
	check(not wall.playing,"a caller owns the listening window")
	f.event="D1-02"; f.done={}; sound.update_music(.1); wall.delay=0.; sound.update_music(.1)
	room.phase="menu"; sound.update_music(.1)
	check(not wall.playing and wall.episode.is_empty(),"return to menu clears the room")
	room.phase="playing"

func incidents():
	var listener=room.local_player
	var f={"version":preload("res://scripts/campaign/five_day_rules.gd").VERSION,"event":"D1-02","done":{},"world":{}}
	chapter.public={"stage":"home","five_day":f}
	sound.music_duck_left=0.
	sound.update_music(.1)
	var cut=sound.echo.cut
	sound.spatial("other_inside",listener.global_position+Vector3.RIGHT*17.)
	sound.update_music(.1)
	check(sound.echo.cue=="" and not cut.playing,"remote parcel does not change the local score")
	sound.spatial("other_inside",listener.global_position+Vector3.RIGHT)
	sound.update_music(.35)
	check(sound.music_a.stream==sound.music_streams.negative and sound.music_a.bus=="Music" and not sound.wall.playing,"the parcel changes the score within one beat")
	check(cut.playing and cut.stream==sound.samples.crease and cut.bus=="SFX","one cut on the effects bus")
	var take=cut.get_stream_playback()
	sound.effect("other_peel")
	sound.update_music(.01)
	check(take==cut.get_stream_playback(),"successive parcel sounds do not restart the cut")
	chapter.paused=true; sound.update_music(.4)
	chapter.paused=false; sound.update_music(.4)
	check(not cut.playing and sound.music_a.stream==sound.music_streams.negative,"pause does not replay the cut")
	sound.update_music(7.)
	check(sound.echo.cue=="" and sound.music_a.stream==sound.music_streams.plaster,"release to the underlying chapter")
	f.event="D2-02"; f.done={"load":true}
	sound.update_music(.42)
	check(sound.echo.cue=="listen" and sound.music_a.stream==sound.music_streams.carrier and not cut.playing,"no cut on entering a loaded scene")
	var level=sound.music_a.volume_db
	sound.duck_for_cue("door_knock",.5); sound.update_music(.1)
	check(sound.music_a.volume_db<=level-8.9,"the real door remains audible")
	sound.music_duck_left=0.
	f.event="D3-02"; f.done={}; f.world={"clinic":{"bed_crossing":false}}
	sound.update_music(.1)
	f.world.clinic.bed_crossing=true; sound.update_music(.4)
	check(sound.music_a.stream==sound.music_streams.suture and cut.playing and cut.stream==sound.samples.rend,"empty bed crosses the line")
	room.campaign_loading.busy=true; sound.update_music(.12)
	room.campaign_loading.busy=false; sound.update_music(.12)
	check(not cut.playing and sound.echo.cue=="silk","resuming mid-crossing is silent at the cut")
	f.world.clinic.bed_clear=true; sound.update_music(.12)
	check(sound.music_a.stream==sound.music_streams.triage,"ward bed resumes after the gurney")
	f.event="D3-06"; f.done={"breach":true}; f.world={"night":{"started":false,"fallen":false}}
	sound.update_music(.4)
	check(sound.echo.cue=="iron","release rattles before the bird appears")
	f.world.night.started=true; sound.update_music(.4)
	check(sound.echo.cue=="roost" and sound.music_a.stream==sound.music_streams.hollow_roost,"garage cue starts with the actual entrance")
	f.world.night.fallen=true; sound.update_music(.4)
	check(sound.echo.cue=="" and sound.music_a.stream==sound.music_streams.hollow,"footsteps leave a quiet room after the fall")
	f.event="D5-06"; f.done={}; f.world={"hatch_struggle":{"grabbed":false}}
	sound.update_music(.4)
	check(sound.music_a.stream==sound.music_streams.rail,"hatch under pressure")
	f.world.hatch_struggle.grabbed=true; sound.update_music(.4)
	check(sound.music_a.stream==sound.music_streams.peristalsis,"a real grip raises the pulse")
	var tap=AudioEffectCapture.new()
	tap.buffer_length=1.
	var bus=AudioServer.get_bus_index("Music")
	var slot=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,tap)
	for key in Sound.Echo.THEMES:
		var stream=sound.music_streams[key]
		sound.music_a.stop(); sound.music_b.stop()
		sound.music_a.stream=stream; sound.music_a.volume_db=-16.
		sound.music_a.play(stream.get_length()-.14)
		tap.clear_buffer()
		await mixed(tap,.37)
		var frames=tap.get_buffer(tap.get_frames_available())
		var peak=0.
		for sample in frames: peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
		check(frames.size()>1000 and peak>.0001 and peak<.34 and sound.music_a.get_stream_playback().get_loop_count()>0,"incident wrap: "+key)
	AudioServer.remove_bus_effect(bus,slot)
	room.phase="menu"; sound.update_music(.1)
	check(sound.echo.cue=="" and not cut.playing and sound.music_a.stream==sound.music_streams.register,"clear the scene on exit")
	room.phase="playing"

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
	for pair in [["D1-01","plaster"],["D3-02","triage"],["D3-06","hollow"],["D3-04","tendon"],["E-02","downline"],["D1-03","at_the_door"],["D2-04","dead_circuit"]]:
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

extends RefCounted
## Synthesized script playback with current identifiers and independent 3D foley.
const DIR="res://assets/five-day/authored/"
const Approved=preload("res://scripts/campaign/five_day_broadcast_media.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var speech: AudioStreamPlayer3D
var receiver: AudioStreamPlayer
var queued=[]
var seen={}
var cues={}
var held_at=-1.
var previous_event=""
var section=""
var drip: AudioStreamPlayer3D
var motor: AudioStreamPlayer3D
var plan={}
func player(file: String,volume: float,distance: float) -> AudioStreamPlayer3D:
	var p=AudioStreamPlayer3D.new(); w.root.add_child(p); p.bus="SFX"; p.unit_size=4; p.max_distance=distance; p.volume_db=volume
	if not file.is_empty(): p.stream=load(DIR+file)
	return p
func setup(world):
	_world=weakref(world); c=w.c; seen={}; previous_event=""; section=""
	plan=JSON.parse_string(FileAccess.get_file_as_string(DIR+"speech-plan.json"))
	speech=player("",-15,26); speech.bus="Voice"; speech.finished.connect(next_clip)
	speech.panning_strength=preload("res://scripts/player_hearing.gd").steady_pan()
	receiver=AudioStreamPlayer.new(); receiver.name="BroadcastMonitor"; receiver.bus="Voice"; receiver.volume_db=-3
	w.root.add_child(receiver)
	drip=player("evac-drips.wav",-27,15); drip.finished.connect(func():
		if drip.get_meta("loop_active",false): drip.play())
	motor=player("motor-fault.wav",-27,9); motor.finished.connect(func():
		if motor.get_meta("loop_active",false): motor.play())
func next_clip():
	if queued.is_empty() or not is_instance_valid(speech): return
	speech.stream=load(DIR+str(queued.pop_front())); speech.play()
func play_section(kind: String,at: Vector3,codes: Dictionary,offset=0.0):
	section=kind
	speech.stop(); queued=[]; speech.global_position=at
	if Approved.matches(codes):
		var clip={"wire":"night","correction":"correction","dawn":"morning","main":"main"}.get(kind,"")
		if not clip.is_empty() and offset<Approved.duration(clip):
			speech.stream=load(Approved.audio(clip)); speech.play(maxf(0,offset))
		return
	queued=legacy_section(plan,kind,codes)
	while not queued.is_empty():
		var stream=load(DIR+str(queued.pop_front()))
		if offset>=stream.get_length(): offset-=stream.get_length(); continue
		speech.stream=stream; speech.play(maxf(0,offset)); break

static func legacy_section(script: Dictionary,kind: String,codes: Dictionary) -> Array:
	var files=[]
	for fragment in script.sections.get(kind,[]):
		if fragment.has("file"): files.append(fragment.file)
		else:
			for character in str(codes.get(fragment.code,"")):
				var path="token-"+str(character.unicode_at(0))+".wav"
				if ResourceLoader.exists(DIR+path): files.append(path)
	return files

func one_shot(key: String,file: String,at: Vector3,volume=-18.0):
	if seen.has(key): return
	seen[key]=true
	if w.tv.suspended: return
	var p=player(file,volume,20); p.global_position=at
	cues[p]=str(c.public.five_day.event)
	p.finished.connect(retire_cue.bind(p)); p.play()

func retire_cue(p: AudioStreamPlayer3D):
	cues.erase(p)
	p.stop(); p.queue_free()

func clear_cues(keep_event: String=""):
	# The breach scene may already have emitted a cue for this frame's
	# new event before the rest of the room is presented.
	for p in cues.keys():
		if not keep_event.is_empty() and cues[p]==keep_event: continue
		if is_instance_valid(p): p.stop(); p.queue_free()
		cues.erase(p)

func hold_playback():
	if not is_instance_valid(speech) or held_at>=0.: return
	held_at=float(c.public.get("five_day",{}).get("elapsed",0.))
	for p in [speech,receiver,drip,motor]+cues.keys():
		if is_instance_valid(p): p.stream_paused=true

func voice_active() -> bool:
	for source in [speech,receiver]:
		if is_instance_valid(source) and source.playing and not source.stream_paused: return true
	return false

# One soundtrack per listener. Changing lenses never hands the programme to
# a remote 3D listener, nor does it restart the sentence at a new camera.
func broadcast_sound(state: Dictionary,codes: Dictionary,p):
	var time=float(state.elapsed)-w.tv.LEAD
	var approved=Approved.matches(codes)
	if time<0 or state.finished or time>=w.tv.Film.duration(codes):
		if receiver.playing: receiver.stop()
		if speech.playing: speech.stop()
		if time<0 and not approved: one_shot("test-tone","broadcast-test-tone.wav",c.targets.television.global_position,-26)
		return
	var path: String
	if approved:
		path=Approved.LIVE_VOICE
		time/=Approved.MAIN_RATE
	else:
		var shot=w.tv.Film.frame(time,codes)
		path=DIR+"day-%02d.wav"%int(shot.id)
		time-=float(shot.start)
	var source=receiver if w.tv.cinema.active else speech
	if source==receiver:
		if speech.playing: speech.stop()
	else:
		if receiver.playing: receiver.stop()
		if not is_instance_valid(p): return
		speech.global_position=w.tv.nearest_set(p.global_position+Vector3.UP*1.55)
	if not source.stream or source.stream.resource_path!=path:
		source.stream=load(path)
	# Some old utterances end before their title cards do.
	if time>=source.stream.get_length():
		if source.playing: source.stop()
	elif not source.playing or absf(source.get_playback_position()-time)>.6:
		source.play(time)

func visuals():
	if not is_instance_valid(speech): return
	var f=c.public.get("five_day",{}); var event=str(f.get("event","")); var now=float(c.public.get("total_time",0))
	if c.paused or c.failure or w.tv.suspended or c.modal_key=="five_broadcast_master":
		hold_playback()
		return
	# A solo pause keeps the exact syllable. A host can advance while a
	# guest is away or watching a replay: drop the old tail before unmuting
	# and let the current programme seek using the public clock below.
	var skipped=held_at>=0. and absf(float(f.get("elapsed",0.))-held_at)>.6
	var entering=event!=previous_event
	if entering or skipped:
		clear_cues("" if skipped else event)
		if skipped: seen.erase(section)
		if skipped or not (section=="correction" and event in ["D5-05","D5-06","D5-07"]):
			speech.stop(); queued=[]; section=""
		receiver.stop()
		previous_event=event
	if held_at>=0.:
		held_at=-1.
		for source in [speech,receiver,drip,motor]+cues.keys():
			if is_instance_valid(source): source.stream_paused=false
	var world=f.get("world",{}); var broadcast=world.get("broadcast",{}); var p=c.game.local_player
	if event=="D5-01" and not broadcast.is_empty():
		broadcast_sound(broadcast,f.codes,p)
	if event=="D5-05":
		if float(f.get("event_seconds",0))<3 and not seen.has("glass-steps") and not world.get("refuge_pressure",{}).has("breach"):
			one_shot("glass-steps","glass-footsteps.wav",c.targets.hall_door.global_position,-20)
			c.message("隔门传来脚步，鞋底踩过碎玻璃。声音来自屋内走廊。")
		var radio=world.get("refuge_radio",{})
		if not radio.is_empty() and not seen.has("wire"):
			seen.wire=true; var elapsed=float(f.elapsed)-float(radio.started)
			if elapsed<25: play_section("wire",w.station_target("wired_speaker").global_position,f.codes,maxf(0,elapsed))
	if event in ["D5-05","D5-06","D5-07"] and f.get("correction_published",false) and not seen.has("correction") and w.refuge_radio.powered(c.public):
		var offset=maxf(0,preload("res://scripts/campaign/five_day_broadcast.gd").correction_offset(f))
		seen.correction=true
		if offset<(Approved.duration("correction") if Approved.matches(f.codes) else 30.0): play_section("correction",w.station_target("pipe").global_position,f.codes,offset)
	if event=="E-01":
		if not w.refuge_radio.powered(c.public):
			if section=="dawn": speech.stop(); queued=[]; section=""
		elif not seen.has("dawn"):
			seen.dawn=true
			play_section("dawn",w.station_target("pipe").global_position,f.codes,maxf(0.,float(f.event_seconds)))
	var repair=world.get("well_repair",{})
	if event=="D5-03":
		# These flags persist in a checkpoint. Only a witnessed rising
		# edge is a new sound; cancelling the crank rearms its cough.
		if not repair.get("call_sent",false): seen.erase("well-call")
		elif entering or skipped: seen["well-call"]=true
		else: one_shot("well-call","well-call.wav",c.ORIGIN+w.underground.well.CENTER)
		if not repair.get("cough_sent",false): seen.erase("well-cough")
		elif entering or skipped: seen["well-cough"]=true
		else: one_shot("well-cough","well-cough.wav",c.ORIGIN+w.underground.repair.BENCH+Vector3(-1,1,0),-25)
	var evacuation=event in ["E-01","E-02"] and p.position.y-c.ORIGIN.y< -8
	var night=event=="D5-07" and f.world.get("medical_care",{}).get("rotation",{}).get("active",false)
	drip.global_position=c.ORIGIN+(w.medical_care.surface if night else w.evacuation.bridge+Vector3(0,1,0))
	if night:
		var time=float(world.medical_care.rotation.elapsed)
		drip.volume_db=lerpf(-40.,-23.,smoothstep(4.1,5.7,time))
	else: drip.volume_db=-27.
	drip.set_meta("loop_active",evacuation or night)
	if evacuation or night:
		if not drip.playing: drip.play()
	else: drip.stop()
	if event=="E-01" and p.global_position.distance_to(c.ORIGIN+Vector3(-2.15,-9.3,-46))<9: one_shot("wrong-branch","wrong-branch.wav",c.ORIGIN+Vector3(1.5,-8,-46),-17)
	var robot=c.public.get("spiderbot",{}); var spinning=robot.get("destroyed",false) and now-float(robot.get("destroyed_at",0))<8
	motor.set_meta("loop_active",spinning)
	if spinning:
		var at=robot.get("position",[0,0,0]); motor.global_position=c.ORIGIN+Vector3(at[0],at[1],at[2])
		if not motor.playing: motor.play()
	else: motor.stop()
func restore():
	clear_cues(); held_at=-1.
	for p in [speech,receiver,drip,motor]:
		if is_instance_valid(p): p.stop()
	speech=null; receiver=null; drip=null; motor=null; queued=[]; seen={}; previous_event=""; section=""

extends RefCounted
## Synthesized script playback with current identifiers and independent 3D foley.
const DIR="res://assets/five-day/authored/"
const Approved=preload("res://scripts/campaign/five_day_broadcast_media.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var speech: AudioStreamPlayer3D
var queued=[]
var seen={}
var shot_id=0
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
	_world=weakref(world); c=w.c; seen={}; shot_id=0; previous_event=""; section=""
	plan=JSON.parse_string(FileAccess.get_file_as_string(DIR+"speech-plan.json"))
	speech=player("",-15,26); speech.bus="Voice"; speech.finished.connect(next_clip)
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
	for fragment in plan.sections.get(kind,[]):
		if fragment.has("file"): queued.append(fragment.file)
		else:
			for character in str(codes.get(fragment.code,"")):
				var path="token-"+str(character.unicode_at(0))+".wav"
				if FileAccess.file_exists(DIR+path): queued.append(path)
	while not queued.is_empty():
		var stream=load(DIR+str(queued.pop_front()))
		if offset>=stream.get_length(): offset-=stream.get_length(); continue
		speech.stream=stream; speech.play(maxf(0,offset)); break
func one_shot(key: String,file: String,at: Vector3,volume=-18.0):
	if seen.has(key): return
	seen[key]=true; var p=player(file,volume,20); p.global_position=at; p.finished.connect(p.queue_free); p.play()
func visuals():
	if not is_instance_valid(speech): return
	var f=c.public.get("five_day",{}); var event=str(f.get("event","")); var now=float(c.public.get("total_time",0))
	if event!=previous_event:
		if not (section=="correction" and event in ["D5-05","D5-06","D5-07"]): speech.stop(); queued=[]; section=""
		previous_event=event; shot_id=0
	speech.stream_paused=c.paused or c.failure or c.modal_key=="five_broadcast_master"; drip.stream_paused=c.paused or c.failure; motor.stream_paused=drip.stream_paused
	if speech.stream_paused: return
	var world=f.get("world",{}); var broadcast=world.get("broadcast",{}); var p=c.game.local_player
	if event=="D5-01" and not broadcast.is_empty():
		var elapsed=float(broadcast.elapsed)-8.0
		if Approved.matches(f.codes):
			if elapsed>=0 and elapsed<Approved.MAIN_DURATION:
				if section!="main": play_section("main",c.targets.television.global_position,f.codes,elapsed)
				elif absf(speech.get_playback_position()-elapsed)>.6: speech.play(elapsed)
			elif elapsed>=Approved.MAIN_DURATION and section=="main": speech.stop()
		elif elapsed<0: one_shot("test-tone","broadcast-test-tone.wav",c.targets.television.global_position,-26)
		elif elapsed<191:
			var shot=w.tv.Film.frame(elapsed,f.codes)
			if int(shot.id)!=shot_id:
				shot_id=int(shot.id); speech.stop(); queued=[]; speech.stream=load(DIR+"day-%02d.wav"%shot_id)
				speech.global_position=c.targets.television.global_position; speech.play(maxf(0,elapsed-float(shot.start)))
	if event=="D5-05":
		if float(f.get("event_seconds",0))<3 and not seen.has("glass-steps"):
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
	if event=="E-01" and not seen.has("dawn"): seen.dawn=true; play_section("dawn",w.station_target("pipe").global_position,f.codes)
	var repair=world.get("well_repair",{})
	if event=="D5-03":
		if repair.get("call_sent",false): one_shot("well-call","well-call.wav",c.ORIGIN+w.underground.well.CENTER)
		if repair.get("cough_sent",false): one_shot("well-cough","well-cough.wav",c.ORIGIN+w.underground.repair.BENCH+Vector3(-1,1,0),-25)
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
	for p in [speech,drip,motor]:
		if is_instance_valid(p): p.stop()
	speech=null; drip=null; motor=null; queued=[]; seen={}; previous_event=""; section=""

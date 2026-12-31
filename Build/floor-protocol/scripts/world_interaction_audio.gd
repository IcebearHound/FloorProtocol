extends Node
## Presentation only. A small runtime pool lives on Sound, never in baked maps.
signal cue_played(key: String,source_id: int)
const POOL_SIZE=4
const MAX_DISTANCE=12.0
const Listener=preload("res://scripts/player_hearing.gd")
# Each transition has its own recording. Use the same key in the mixer
# and in the motion callback; only the moving prop changes playback speed.
const CUES={
	"lock_slide":-18.0, "lock_cam":-16.0, "ratchet":-23.0,
	"slat_unroll":-24.0, "slat_catch":-21.0, "slat_reply":-19.0,
	"cabinet_open":-21.0, "cabinet_close":-20.0,
	"drawer_open":-21.0, "drawer_close":-21.0,
	"cargo_pickup":-21.0, "cargo_place":-21.0, "cargo_store":-22.0
}
var pool: Array[AudioStreamPlayer3D]=[]
var active_sources: Array[int]=[]
var active_cues: Array[String]=[]
var last_times={}

static func play(chapter,source: Node3D,key: String,height:=.55,pitch:=1.) -> bool:
	if not chapter is Node or not is_instance_valid(chapter) or not is_instance_valid(source) or not source.is_inside_tree(): return false
	var game=chapter.get("game")
	if not game is Node or game.get("phase")!="playing" or chapter.get("active")!=true or chapter.get("paused")==true or chapter.get("failure")==true: return false
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--audio-qa"): return false
	var listener=game.get("local_player")
	if not listener is Node3D or not is_instance_valid(listener) or not listener.is_inside_tree(): return false
	var at=source.global_position+Vector3.UP*height
	var origin=Listener.spatial_origin(listener)
	if origin.distance_squared_to(at)>MAX_DISTANCE*MAX_DISTANCE or not CUES.has(key): return false
	var sound=game.get("sound")
	if not sound is Node or not sound.is_inside_tree() or not sound.get("samples") is Dictionary or not sound.samples.has(key): return false
	var audio=sound.get_node_or_null("WorldInteractionAudio")
	if not is_instance_valid(audio):
		audio=load("res://scripts/world_interaction_audio.gd").new(); audio.name="WorldInteractionAudio"; sound.add_child(audio)
	return audio.emit_cue(sound.samples[key],key,source.get_instance_id(),at,origin,pitch)

func _ready():
	for i in POOL_SIZE:
		var voice=AudioStreamPlayer3D.new(); voice.name="WorldActionVoice%d"%i; voice.bus="SFX"
		voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.unit_size=2.0; voice.max_distance=MAX_DISTANCE; voice.max_polyphony=1
		add_child(voice); pool.append(voice); active_sources.append(0); active_cues.append("")
		voice.finished.connect(_finished.bind(i))
	set_process(false)

func emit_cue(stream: AudioStream,key: String,source_id: int,at: Vector3,listener: Vector3,pitch:=1.) -> bool:
	if stream==null or not CUES.has(key) or at.distance_squared_to(listener)>MAX_DISTANCE*MAX_DISTANCE: return false
	var now=Time.get_ticks_msec()
	if now-int(last_times.get(source_id,-1000))<180: return false
	var slot=-1; var matching=0; var own_slot=-1
	for i in pool.size():
		if not pool[i].playing:
			_finished(i)
			if slot<0: slot=i
		elif active_sources[i]==source_id:
			if active_cues[i]==key: return false
			own_slot=i
		elif pool[i].stream==stream: matching+=1
	# A real reversal replaces its own tail after the cooldown, without adding
	# an overlapping voice or cutting another object's feedback.
	if own_slot>=0: slot=own_slot
	if slot<0 or matching>=2: return false
	# Avoid panning instability for an actor standing at the sound's origin.
	if at.distance_squared_to(listener)<.04: at+=Vector3(.15,.1,0)
	var voice=pool[slot]; voice.stop(); voice.global_position=at; voice.stream=stream
	voice.volume_db=CUES[key]; voice.pitch_scale=pitch
	active_sources[slot]=source_id; active_cues[slot]=key; last_times[source_id]=now
	if last_times.size()>128: last_times.erase(last_times.keys()[0])
	voice.play(); cue_played.emit(key,source_id); return true

func _finished(index: int):
	active_sources[index]=0; active_cues[index]=""
	pool[index].stream=null

func _exit_tree():
	for voice in pool:
		voice.stop(); voice.stream=null
	last_times.clear()

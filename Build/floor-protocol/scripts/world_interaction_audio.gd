extends Node
## Presentation only. A small runtime pool lives on Sound, never in baked maps.
signal cue_played(key: String,source_id: int)
const POOL_SIZE=4
const MAX_DISTANCE=12.0
const CUES={
	"lock_slide":{"sample":"battery_insert","db":-19.0,"pitch":.72},
	"lock_cam":{"sample":"switch","db":-16.0,"pitch":.84},
	"ratchet":{"sample":"battery_insert","db":-25.,"pitch":1.28},
	"slat_unroll":{"sample":"step_scrape","db":-26.0,"pitch":.84},
	"slat_catch":{"sample":"work","db":-21.0,"pitch":1.12},
	"slat_reply":{"sample":"step_heavy","db":-19.0,"pitch":.73},
	"cabinet_open":{"sample":"door","db":-26.0,"pitch":1.22},
	"cabinet_close":{"sample":"door","db":-27.0,"pitch":1.34},
	"drawer_open":{"sample":"work","db":-28.0,"pitch":.84},
	"drawer_close":{"sample":"work","db":-27.0,"pitch":.94},
	"cargo_pickup":{"sample":"pickup","db":-25.0,"pitch":.92},
	"cargo_place":{"sample":"work","db":-25.0,"pitch":.8},
	"cargo_store":{"sample":"cloth","db":-26.0,"pitch":.88}
}
var pool: Array[AudioStreamPlayer3D]=[]
var active_sources: Array[int]=[]
var active_samples: Array[String]=[]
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
	if listener.global_position.distance_squared_to(at)>MAX_DISTANCE*MAX_DISTANCE or not CUES.has(key): return false
	var sound=game.get("sound")
	if not sound is Node or not sound.is_inside_tree() or not sound.get("samples") is Dictionary or not sound.samples.has(CUES[key].sample): return false
	var audio=sound.get_node_or_null("WorldInteractionAudio")
	if not is_instance_valid(audio):
		audio=load("res://scripts/world_interaction_audio.gd").new(); audio.name="WorldInteractionAudio"; sound.add_child(audio)
	return audio.emit_cue(sound.samples[CUES[key].sample],key,source.get_instance_id(),at,listener.global_position,pitch)

func _ready():
	for i in POOL_SIZE:
		var voice=AudioStreamPlayer3D.new(); voice.name="WorldActionVoice%d"%i; voice.bus="SFX"
		voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.unit_size=2.0; voice.max_distance=MAX_DISTANCE; voice.max_polyphony=1
		add_child(voice); pool.append(voice); active_sources.append(0); active_samples.append(""); active_cues.append("")
		voice.finished.connect(_finished.bind(i))
	set_process(false)

func emit_cue(stream: AudioStream,key: String,source_id: int,at: Vector3,listener: Vector3,pitch:=1.) -> bool:
	if stream==null or not CUES.has(key) or at.distance_squared_to(listener)>MAX_DISTANCE*MAX_DISTANCE: return false
	var now=Time.get_ticks_msec(); var sample=str(CUES[key].sample)
	if now-int(last_times.get(source_id,-1000))<180: return false
	var slot=-1; var matching=0; var own_slot=-1
	for i in pool.size():
		if not pool[i].playing:
			_finished(i)
			if slot<0: slot=i
		elif active_sources[i]==source_id:
			if active_cues[i]==key: return false
			own_slot=i
		elif active_samples[i]==sample: matching+=1
	# A real reversal replaces its own tail after the cooldown, without adding
	# an overlapping voice or cutting another object's feedback.
	if own_slot>=0: slot=own_slot
	if slot<0 or matching>=2: return false
	# Avoid panning instability for an actor standing at the sound's origin.
	if at.distance_squared_to(listener)<.04: at+=Vector3(.15,.1,0)
	var voice=pool[slot]; voice.stop(); voice.global_position=at; voice.stream=stream
	voice.volume_db=float(CUES[key].db); voice.pitch_scale=float(CUES[key].pitch)*pitch
	active_sources[slot]=source_id; active_samples[slot]=sample; active_cues[slot]=key; last_times[source_id]=now
	if last_times.size()>128: last_times.erase(last_times.keys()[0])
	voice.play(); cue_played.emit(key,source_id); return true

func _finished(index: int):
	active_sources[index]=0; active_samples[index]=""; active_cues[index]=""
	pool[index].stream=null

func _exit_tree():
	for voice in pool:
		voice.stop(); voice.stream=null
	last_times.clear()

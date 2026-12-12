extends Node3D
## Menu-only library audio. Four spatial voices and one quiet ambience are reused.
signal cue_played(key: String,at: float,event_id: String)
const LEVELS={"red_fault":-17.0,"blackout":-27.0,"footstep":-18.0,"glass_glimpse":-26.0}
const PRIORITIES={"red_fault":3,"glass_glimpse":2,"footstep":1,"blackout":0}
const POOL_SIZE=4
const DRONE_DB=-38.0
var pool: Array[AudioStreamPlayer3D]=[]
var priorities: Array[int]=[]
var started: Array[int]=[]
var samples={}
var drone: AudioStreamPlayer
var active=false
var last_at=-1.0
var last_anomaly=-1
var last_red=-1
var last_step=-1
var last_window=""
var seen_window={"auto":"","click":""}

func build():
	name="MenuHorrorAudio"
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--audio-qa"):
		set_process(false)
		return
	for key in LEVELS: samples[key]=load("res://assets/audio/menu_horror/%s.ogg"%key)
	for i in POOL_SIZE:
		var voice=AudioStreamPlayer3D.new(); voice.name="HorrorVoice_%d"%i; voice.bus="SFX"
		voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.unit_size=4.0; voice.max_distance=18.0; voice.max_db=0.0
		add_child(voice); pool.append(voice); priorities.append(-1); started.append(0)
	drone=AudioStreamPlayer.new(); drone.name="QuietHorrorDrone"; drone.bus="SFX"
	drone.stream=load("res://assets/audio/menu_horror/drone.ogg").duplicate()
	drone.stream.loop=true; drone.volume_db=-70.0; add_child(drone)

func set_active(value: bool):
	if active==value: return
	active=value
	if not active:
		for voice in pool: voice.stop()
		last_at=-1.0

func _process(delta: float):
	if not is_instance_valid(drone): return
	if active and not drone.playing: drone.play()
	drone.volume_db=move_toward(drone.volume_db,DRONE_DB if active else -70.0,delta*40.0)
	if not active and drone.volume_db<=-69.0: drone.stop()

func _snapshot(at: float,state: Dictionary,window: String):
	last_at=at; last_anomaly=int(state.anomaly_id); last_red=int(state.red_id)
	last_step=_step_index(float(state.foot_age)); last_window=window
	if not window.is_empty(): seen_window[window.get_slice("_",0)]=window

func _step_index(age: float) -> int:
	return clampi(floori((age-.09)/.58),-1,2) if age>=0 else -1

func advance(at: float,state: Dictionary,window: String):
	if not active or pool.is_empty(): return
	# A time seek/re-entry establishes the current state without replaying missed cues.
	if last_at<0 or at<last_at or at-last_at>.50:
		_snapshot(at,state,window)
		return
	var anomaly=int(state.anomaly_id)
	if anomaly>=0 and anomaly!=last_anomaly:
		last_step=-1
		_play("blackout",at,"outage_%d"%anomaly,Vector3(2.55,2.57,-6.70))
	if state.alarm>0 and int(state.red_id)!=last_red:
		last_red=int(state.red_id)
		_play("red_fault",at,"red_%d"%last_red,Vector3(2.55,2.57,-6.70))
	var step=_step_index(float(state.foot_age))
	if anomaly>=0 and step>last_step:
		_play("footstep",at,"step_%d_%d"%[anomaly,step],Vector3(2.18,.10,[-2.35,-1.64,-1.12][step]))
		last_step=step
	if not window.is_empty() and window!=seen_window[window.get_slice("_",0)]:
		_play("glass_glimpse",at,window,Vector3(3.27,1.72,-2.0))
		seen_window[window.get_slice("_",0)]=window
		last_window=window
	last_anomaly=anomaly; last_at=at

func _play(key: String,at: float,event_id: String,point: Vector3):
	var slot=-1
	for i in pool.size():
		if not pool[i].playing: slot=i; break
	if slot<0:
		# Prefer the oldest voice of lowest priority; protect a stronger active cue.
		for i in pool.size():
			if priorities[i]>int(PRIORITIES[key]): continue
			if slot<0 or priorities[i]<priorities[slot] or (priorities[i]==priorities[slot] and started[i]<started[slot]): slot=i
	if slot<0: return
	var voice=pool[slot]; voice.stop(); voice.stream=samples[key]
	voice.position=point; voice.volume_db=LEVELS[key]
	voice.pitch_scale=[.88,1.0,.92][last_step+1 if last_step<2 else 2] if key=="footstep" else 1.0
	priorities[slot]=PRIORITIES[key]; started[slot]=Time.get_ticks_msec()
	voice.play(); cue_played.emit(key,at,event_id)

func _exit_tree():
	for voice in pool: voice.stop(); voice.stream=null
	if is_instance_valid(drone): drone.stop(); drone.stream=null
	samples.clear()

extends Node3D
## The motor has a flywheel. The clock runs on a cell. Neither follows the
## camera or takes voices from the pool used by approaching enemies.
const PAWL=preload("res://assets/audio/field/clock_pawl.wav")
const TOOTH=preload("res://assets/audio/field/clock_tooth.wav")
const MOTOR=preload("res://assets/audio/field/clock_fan.wav")
const JOIST=preload("res://assets/audio/field/clock_joist.wav")
const AIR=preload("res://scripts/campaign/tea_room.gd").AIR
var ticks: Array[AudioStreamPlayer3D]=[]
var weight: AudioStreamPlayer3D
var fan: AudioStreamPlayer3D
var rotor: Node3D
var probe=0.
var clear=false
var open_air=false
var draft=0.
var muted=false

func source(label: String,clip: AudioStream,reach: float) -> AudioStreamPlayer3D:
	var voice=AudioStreamPlayer3D.new()
	voice.name=label; voice.bus=&"SFX"; voice.stream=clip
	voice.unit_size=reach; voice.max_distance=8.; voice.max_db=0.
	voice.volume_db=-80.
	add_child(voice)
	return voice

func fit(home: Node3D,dial: Vector3):
	name="DiningRoomAir"
	ticks=[source("Pawl",PAWL,1.66),source("Tooth",TOOTH,1.66)]
	for tick in ticks: tick.global_position=dial
	weight=source("Joist",JOIST,2.26)
	fan=source("Flywheel",MOTOR,2.58)
	rotor=home.get_node_or_null("DiningRoom/Rotor")
	if rotor: fan.global_position=rotor.global_position

func silence():
	if muted: return
	muted=true
	# A queued 3D play can be awaiting its first physics frame.
	for voice in [ticks[0],ticks[1],weight,fan]:
		voice.volume_db=-80.
		voice.stop()
	probe=0.; draft=0.; clear=false

func breathe(game,eye: Vector3,dial: Vector3,dt: float,absence: float):
	muted=false
	probe-=dt
	if probe<=0.:
		probe=.22
		clear=game.clear_line(eye,dial)
		# The survey collision includes the spindle. Listen just under it.
		open_air=is_instance_valid(rotor) and game.clear_line(eye,fan.global_position-Vector3.UP*.29)
	var speed=float(rotor.get_meta("omega",0.))/AIR if is_instance_valid(rotor) else 0.
	var gain=smoothstep(.04,.94,speed)*(1.-.998*absence)*(.17 if not open_air else 1.)
	draft=move_toward(draft,gain,dt*1.8)
	if draft<.002:
		if fan.playing: fan.stop()
		return
	fan.pitch_scale=clampf(1.12*speed,.44,1.12)
	fan.volume_db=-23.5+linear_to_db(draft)
	if not fan.playing: fan.play()

func click(mark: int,at: Vector3,db: float,pitch: float):
	var voice=ticks[posmod(mark,2)]
	voice.global_position=at
	voice.pitch_scale=pitch
	voice.volume_db=db-(1.4 if voice==ticks[1] else 0.)
	voice.play()

func wood(at: Vector3):
	weight.global_position=at
	weight.volume_db=-14.
	weight.pitch_scale=.95
	weight.play()

extends Node3D
## Direct sound for the centre and the first ring. The eight far fields are
## spatial stems, not looped crowd noise. Each contains the separate takes
## on that bearing, printed at the same instants as the headlights.
const Course=preload("res://scripts/campaign/forecourt_procession.gd")
const Shift=preload("res://scripts/campaign/forecourt_shift.gd")
var chapter
var frozen=false
const MOUTH=preload("res://assets/forecourt/bay_mouth.wav")
const GLASS=preload("res://assets/forecourt/bay_glass.wav")
const FIELDS=[
	preload("res://assets/forecourt/bay_horizon_0.wav"),preload("res://assets/forecourt/bay_horizon_1.wav"),
	preload("res://assets/forecourt/bay_horizon_2.wav"),preload("res://assets/forecourt/bay_horizon_3.wav"),
	preload("res://assets/forecourt/bay_horizon_4.wav"),preload("res://assets/forecourt/bay_horizon_5.wav"),
	preload("res://assets/forecourt/bay_horizon_6.wav"),preload("res://assets/forecourt/bay_horizon_7.wav")
]
const PITCH=[.64,.83,1.02,.72,.94,.67,.89,.78]
var voices=[]
var fields=[]
var pane: AudioStreamPlayer3D
var throat: AudioStreamPlayer3D
var plea: AudioStreamPlayer3D
var beckon=3.8
var previous=-1.

func cue(stream: AudioStream,at: Vector3,when: float,speed: float,gain: float,metres: float) -> AudioStreamPlayer3D:
	var mouth=AudioStreamPlayer3D.new()
	mouth.bus="SFX" if stream==GLASS else "Voice"
	if stream!=GLASS: mouth.panning_strength=preload("res://scripts/player_hearing.gd").steady_pan()
	mouth.stream=stream
	mouth.position=at
	mouth.volume_db=gain
	mouth.max_db=gain
	mouth.unit_size=metres
	mouth.pitch_scale=speed
	mouth.attenuation_filter_cutoff_hz=7500.
	mouth.attenuation_filter_db=-6.
	add_child(mouth)
	voices.append({"player":mouth,"start":when,"end":when+stream.get_length()/speed})
	return mouth

func prepare(c):
	chapter=c
	# Give a turned-away listener a bearing without a floating arrow.
	plea=AudioStreamPlayer3D.new()
	plea.bus="Voice"; plea.stream=MOUTH
	plea.panning_strength=preload("res://scripts/player_hearing.gd").steady_pan()
	plea.unit_size=7.; plea.volume_db=-9.; plea.max_db=-9.
	plea.position=Vector3.UP*2.47
	add_child(plea)
	cue(MOUTH,Vector3.UP*2.47,0.,.715,-3.1,4.)
	for i in Course.SECTORS:
		var arm=Course.bearing(1,i)
		cue(MOUTH,arm*Course.WIDTH+Vector3.UP*2.47,Course.arrival(1,i),PITCH[i],-10.5,5.4)
		fields.append(cue(FIELDS[i],arm*10.,0.,1.,-5.2,9.))
	# A word leaves the crowd in three different directions. On the
	# final beat it comes from the player's own throat, not the horizon.
	for part in [[5,11,.91],[11,74,.65]]:
		var n=part[0]; var i=part[1]; var r=Course.radius(n)
		var at=Course.bearing(n,i)*r+Vector3.UP*(Course.altitude(r)-1.)
		cue(MOUTH,at,Course.arrival(n,i),part[2],-6.4,r)
	throat=cue(MOUTH,Vector3.ZERO,8.06,.81,-4.2,1.5)
	pane=cue(GLASS,Vector3.ZERO,8.84,1.,-4.4,2.5)

# Practice suspends the campaign clock, not the SceneTree. A pause can
# outlast the entire wave; preserve the individual sample cursors.
func _process(_dt: float):
	if not is_instance_valid(chapter) or frozen==chapter.paused: return
	frozen=chapter.paused
	plea.stream_paused=frozen
	for v in voices: v.player.stream_paused=frozen

func play_wave(t: float,p,elapsed: float):
	if t<previous-.4: silence()
	if t<0.:
		if elapsed>=beckon and not chapter.paused:
			plea.pitch_scale=.84+.086*sin(beckon)
			plea.play()
			beckon=elapsed+6.3
		return
	if plea.playing: plea.stop()
	var r=clampf(Course.front(t),10.,340.)
	for i in fields.size():
		var distant=fields[i]
		distant.position=Course.bearing(1,i)*r+Vector3.UP*Course.altitude(r)
		distant.unit_size=.88*r
		distant.volume_db=-6.1-6.8*smoothstep(7.89,8.31,t)
	var head=to_local(p.global_position)+Vector3.UP*(1.04 if p.crouching else 1.61)
	throat.position=head+Vector3.DOWN*.23
	var glass=Shift.REGISTER-Shift.CAB
	glass.y=head.y
	pane.position=head+head.direction_to(glass)*1.6
	for v in voices:
		var source=v.player
		if previous<v.start and t>=v.start and t<v.end:
			# A joining peer hears the present syllable, not a delayed canon.
			source.play((t-v.start)*source.pitch_scale)
	previous=t

func silence():
	plea.stop()
	for row in voices: row.player.stop()
	previous=-1.

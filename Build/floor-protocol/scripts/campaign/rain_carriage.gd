extends Node
## One original carriage, viewed from either platform or from any real
## cushion. The host's journey clock, not shader TIME, moves every pane.
const Passenger=preload("res://scripts/campaign/last_passenger.gd")
const Trip=preload("res://scripts/campaign/five_day_train_departure.gd")
const Bore=preload("res://scripts/campaign/station_masonry.gd")
const Loops=preload("res://scripts/campaign/grab_loop.gd")
var loops:Loops
const Posters=preload("res://scripts/campaign/river_bands.gd")
var crossing:Posters
var glass: ShaderMaterial
var cloth: ShaderMaterial
var running: AudioStreamPlayer
var pane_count=0
var benches=0
var _owner: WeakRef
var last_time=-1.
var trace=0.

func install(e,centre: Vector3):
	name="ThroughTheGlass"
	_owner=weakref(e)
	e.train_frame.add_child(self)
	loops=e.train_frame.get_node("GrabLoops")
	crossing=e.train_frame.get_node("FourCrossings")
	glass=ShaderMaterial.new()
	glass.shader=preload("res://shaders/rolling_glass.gdshader")
	# From the platform its screen is in front of the carriage. From a
	# seat the order reverses, regardless of the long screen's AABB centre.
	glass.render_priority=-1
	glass.set_shader_parameter("origin",e.c.ORIGIN+centre)
	if not e.Space.active(e.c):
		glass.set_shader_parameter("open_track",true)
		glass.set_shader_parameter("portal",Bore.MOUTH_X-centre.x)
		glass.set_shader_parameter("outer_lamp",Bore.FIRST_LAMP-centre)
		glass.set_shader_parameter("ledge_lamp",Bore.LEDGE_LAMP-centre)
		glass.set_shader_parameter("lamp_pitch",Bore.RIB_PITCH)
		glass.set_shader_parameter("lamp_count",Bore.LAMP_COUNT)
	glass.set_shader_parameter("droplets",preload("res://assets/fieldwork/carriage_condensation.png"))
	glass.set_shader_parameter("hall",preload("res://assets/fieldwork/opposite_track.png"))
	glass.set_shader_parameter("chase",preload("res://assets/fieldwork/cross_tunnel.png"))
	glass.set_shader_parameter("print_tex",preload("res://assets/fieldwork/behind_glass.png"))
	cloth=ShaderMaterial.new()
	cloth.shader=preload("res://shaders/swallow_seats.gdshader")
	cloth.set_shader_parameter("moquette",preload("res://assets/fieldwork/night_seats.png"))
	# Only the duplicated car's material slots. Do not touch the map source,
	# door solids, window frames, seat triangles, or objects attached later.
	for part in e.train_frame.get_children():
		if not part is MeshInstance3D or not part.mesh: continue
		var key=str(part.get_meta("source_node",part.name))
		if not key.begins_with("Glass_") and not key.begins_with("Door") and not key.begins_with("seats"): continue
		for i in part.mesh.get_surface_count():
			var mat=part.get_active_material(i)
			if not mat is StandardMaterial3D: continue
			if mat.resource_name=="Glass":
				part.set_surface_override_material(i,glass)
				pane_count+=1
			elif key.begins_with("seats") and mat.resource_name=="seats" and mat.albedo_texture:
				cloth.set_shader_parameter("stock",mat.albedo_texture)
				part.set_surface_override_material(i,cloth)
				benches+=1
	running=AudioStreamPlayer.new()
	running.stream=preload("res://assets/fieldwork/axles.wav")
	running.bus="SFX"
	running.volume_db=-3.
	add_child(running)
	set_process(false)

func begin():
	glass.render_priority=1
	set_process(true)
	sync()

func stop():
	if not is_processing(): return
	set_process(false)
	last_time=-1.
	trace=0.
	loops.swing(Vector3.ZERO)
	crossing.set_roll(Vector3.ZERO)
	running.stop()
	running.stream_paused=false
	glass.render_priority=-1
	glass.set_shader_parameter("trace",0.)
	glass.set_shader_parameter("seconds",0.)
	glass.set_shader_parameter("cabin_light",1.)

func _process(_delta):
	sync()

func sync():
	var e=_owner.get_ref()
	if e==null or not e.c.active or not e.ride.active(e.c.public):
		stop()
		return
	var s=e.c.public.five_day.world.evacuation
	var time=float(s.ride_seconds)
	var frozen=e.c.paused or e.c.failure or not s.get("waiting",[]).is_empty()
	# A checkpoint or a late join can start in mid-tunnel. Do not replay
	# the knock on resume, or leave the wheels turning through a team wait.
	if last_time<0. or time<last_time or absf(time-last_time)>.72:
		if time<Trip.DURATION: running.play(time)
	if running.stream_paused!=frozen: running.stream_paused=frozen
	# Even a frozen first frame needs the saved handprint and light state.
	if last_time==time: return
	last_time=time
	glass.set_shader_parameter("seconds",time)
	var gone=float(s.get("watch",{}).get("gone",-1.))
	var end=Passenger.LAST if gone<0. else gone
	var low=smoothstep(10.,11.4,time)*(1.-smoothstep(end,end+.9,time))
	glass.set_shader_parameter("cabin_light",1.-.89*low)
	# The same invitation that seats him nearer moves the mark from the
	# far bay to the glass beside the card. Two impacts, then a slow slip.
	var near=s.get("line",{}).get("invited",false)
	trace=(.34*smoothstep(7.36,7.59,time)+.66*smoothstep(8.06,8.29,time))
	if gone>=0.: trace*=1.-smoothstep(gone,gone+.28,time)
	glass.set_shader_parameter("trace",trace)
	glass.set_shader_parameter("side",-1.)
	loops.passage(time,near,trace,end)
	crossing.journey(time,near,gone,low)
	glass.set_shader_parameter("hand_x",Loops.NEAR_SIDE if near else Loops.FAR)
	glass.set_shader_parameter("hand_y",1.47-.144*smoothstep(8.26,9.21,time))

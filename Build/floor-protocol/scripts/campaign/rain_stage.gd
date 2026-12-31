extends Node3D
## All cues are diegetic: footfalls on the stride, a brass clapper in
## the left hand, a wet shadow cast the wrong way along the runner's path.
const Keeper=preload("res://scripts/campaign/rain_keeper.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Rules=preload("res://scripts/campaign/rain_rules.gd")
const Ink=preload("res://scripts/campaign/rain_backwash.gd")
const BELL=preload("res://assets/five-day/authored/supper-bell.wav")
const CUE_WINDOW=.3
const SECOND_TOLL=.65
var c
var coat: Keeper
var shadow: Ink
var lamp: OmniLight3D
var bronze: AudioStreamPlayer3D
var mode=""
var wet=0.
var last_foot=-10.
var elapsed=0.
var step_count=0
var white=false
var double_toll=false
var next_beat=0.
var turned=false
var tilt=0.
var last_hold=-10.
var anchor=Vector3.ZERO
var across=Vector3.ZERO
var wave=0.
var bearing=Vector3.ZERO
var following=0.

func start(world,s: Dictionary):
	name="RainAtTheGate"
	c=world.c
	world.root.add_child(self)
	white=s.event==Rules.ASH
	# A saved or late first pose is not a new attack. Start in the current
	# mode; only a second toll still ahead of us belongs to this listener.
	if s.time>=CUE_WINDOW:
		mode=s.mode
		if mode=="call":
			wave=s.time
			double_toll=s.get("quiet",0)==0 and s.time<=SECOND_TOLL
	coat=Keeper.new()
	add_child(coat)
	coat.dress(white)
	coat.position=Ground.read(s.at)
	coat.rotation.y=s.yaw
	shadow=Ink.new()
	add_child(shadow)
	lamp=OmniLight3D.new()
	lamp.light_color=Color("ffcc95") if white else Color("ff582e")
	lamp.omni_range=3.3
	lamp.omni_attenuation=1.38
	lamp.light_energy=0.
	lamp.light_specular=.64
	lamp.shadow_enabled=false
	lamp.light_bake_mode=Light3D.BAKE_DISABLED
	add_child(lamp)
	bronze=AudioStreamPlayer3D.new()
	bronze.bus="SFX"; bronze.stream=BELL
	bronze.unit_size=5.; bronze.max_distance=27.
	if white: bronze.max_db=-6.
	add_child(bronze)

func ring(pitch: float,level: float):
	bronze.global_position=coat.chime.global_position
	bronze.pitch_scale=pitch
	bronze.volume_db=level
	bronze.play()
	if bronze.playing:
		c.game.sound.mark_spatial_cue("bell",bronze.global_position,level)
		var p=c.game.local_player
		if is_instance_valid(p) and p.global_position.distance_to(bronze.global_position)<18.:
			c.game.sound.duck_for_cue("bell",BELL.get_length()/pitch)

func signal_mode(s: Dictionary):
	var at=coat.global_position+Vector3.UP
	var fx=c.game.sound
	match mode:
		"wake":
			fx.spatial("step_scrape",at,-10.)
			if not white: ring(.426,-10.)
		"held":
			fx.spatial("cloth",at+Vector3.UP*.88,-9.)
			if elapsed-last_hold>3.:
				last_hold=elapsed
				fx.spatial("enemy_umbrella_hold",coat.head.global_position,-13.,coat.head)
		"call":
			double_toll=s.get("quiet",0)==0
			wave=.001
			ring(.655 if double_toll else .47,-6.)
		"listen": fx.spatial("enemy_keeper_listen",coat.head.global_position,-8.,coat.head)
		"lost":
			wave=0.
			fx.spatial(Ground.splash(step_count+1),at-Vector3.UP*.91,-15.)
		"snatch":
			if white:
				ring(.413,-7.)
				fx.spatial("porter_stalker",at,-12.)
			else: fx.spatial("enemy_umbrella_draw",coat.head.global_position,-10.,coat.head)
		"rush":
			fx.spatial("step_scrape",at,-9.)
			fx.spatial("enemy_keeper_rush" if white else "enemy_umbrella_rush",coat.head.global_position,-9.,coat.head)
		"miss": fx.spatial("attack_fall",at,-12.)
		"hit": fx.spatial("attack_grab",at,-15.)
		"retreat":
			if s.has("veer"):
				if s.time<CUE_WINDOW: fx.spatial("sleeve_swish",at,-11.)
			else:
				fx.spatial("cloth",at,-12.)
				if s.outcome in ["silence","gate"]: fx.spatial("rain_tap",at+Vector3.UP*.37,-9.)

# Only the collector hears their own heart. Let the rain and the
# keeper's intake of breath stand alone once the player has stopped.
func pulse(runner,gap: float):
	if not is_instance_valid(runner) or runner!=c.game.local_player or not runner.camera.current or c.game.ui_block: return
	if gap>16.: return
	var near=1.-smoothstep(1.6,13.,gap)
	var fx=c.game.sound
	if mode in ["call","listen"]: fx.hold_breath(1.)
	if mode not in ["closing","call","snatch","rush"] or elapsed<next_beat: return
	next_beat=elapsed+lerpf(.82,.43,near)
	fx.effect("heart",lerpf(-25.,-15.,near),lerpf(.89,1.13,near))

func listen_back(s: Dictionary,dt: float):
	var lean=0.
	if mode=="listen":
		lean=smoothstep(.23,.43,s.time)*(.99 if s.quiet>0 else .36)
		# Clamp the clapper in the palm instead of letting the long
		# pitched tail mask the last breath.
		if bronze.playing: bronze.volume_db=move_toward(bronze.volume_db,-70.,dt*237.)
	tilt=lerpf(tilt,lean,1.-exp(-18.*dt))
	coat.head.rotation.z-=tilt
	shadow.slick.set_shader_parameter("tilt",tilt)
	if mode!="retreat" or not s.has("veer"): return
	# The feet and chest still face down the road.
	coat.head.rotation.y+=s.veer*PI*smoothstep(.96,1.13,s.time)
	if not turned and s.time>=1.06:
		turned=true
		if s.time<1.36: c.game.sound.spatial("rain_tap",coat.head.global_position,-9.)

func shadow_path(s,p,gap: float,press: float,delta: float):
	if not is_instance_valid(p) or p!=c.game.local_player or not p.camera.current:
		shadow.hide()
		return
	var runner=p.global_position
	var threat=Ground.flat(runner-coat.global_position).normalized()
	var captured=mode in ["snatch","rush"]
	var seen=mode not in ["retreat","gone","held","lost","miss","hit"] and gap<21. and c.game.clear_line(runner+Vector3.UP,coat.global_position+Vector3.UP)
	wet=move_toward(wet,1. if seen else 0.,delta*(1.92 if seen else 2.46))
	if wet<=.001:
		shadow.hide(); return
	if mode in ["call","listen"]: wave+=delta
	else: wave=0.
	if white and captured:
		var echo=to_global(Ground.read(s.echo))
		across=Ground.flat(to_global(Ground.read(s.lock))-echo).normalized()
		anchor=echo-across*.69
	elif not captured or across==Vector3.ZERO:
		if threat!=Vector3.ZERO:
			bearing=threat if bearing==Vector3.ZERO else bearing.lerp(threat,clampf(delta*8.,0.,1.)).normalized()
		across=bearing
		anchor=runner-across*.69
	# The ink stays on the last sounding position through the entire
	# windup. Stepping sideways leaves a strip of water where you were.
	var span=lerpf(4.79,7.8,press)
	if captured: span=7.81
	shadow.project(c,anchor,across,white,elapsed,span,press,wet,wave)

func present(s: Dictionary,delta: float):
	var dt=minf(delta,.1)
	elapsed+=dt
	var goal=Ground.read(s.at)
	# A held snapshot is a foot plant, not the next point on the route.
	# Even if a turn skipped a few frames, never slide a frozen stride.
	if s.mode=="held":
		coat.position=goal
		coat.rotation.y=s.yaw
	else:
		var k=1. if c.game.authority or coat.position.distance_squared_to(goal)>6.25 else 1.-exp(-18.*dt)
		coat.position=coat.position.lerp(goal,k)
		coat.rotation.y=lerp_angle(coat.rotation.y,s.yaw,1.-exp(-15.*dt))
	var runner=c.game.players.get(int(s.peer))
	var gap=coat.global_position.distance_to(runner.global_position) if is_instance_valid(runner) else 64.
	var moved=mode!=s.mode
	mode=s.mode
	var press=1.-smoothstep(2.,16.,gap)
	if mode in ["call","listen","rush","snatch"]: press=1.
	if mode in ["miss","held","hit","lost","retreat"]: press=0.
	var passing=mode=="retreat" and s.has("veer")
	var pose="strike" if mode=="rush" else mode
	if passing: pose="closing" if s.time<.9 else "waiting"
	if coat.animate(elapsed,pose,press) and elapsed-last_foot>.124 and (passing or mode in ["closing","rush","call"]):
		step_count+=1
		last_foot=elapsed
		var foot=coat.limbs[step_count%2].boot
		c.game.sound.spatial("step_heavy" if step_count%3==0 else Ground.splash(step_count),foot.global_position,-9.-2.*float(white))
	# When the red umbrella freezes, only the wrapped head follows you.
	# Do not pivot the planted feet or telegraph a silent runner's position.
	var turn=0.
	if mode=="held" and is_instance_valid(runner):
		var toward=coat.to_local(runner.global_position)
		turn=clampf(atan2(toward.x,toward.z),-1.05,1.05)
	following=lerpf(following,turn,1.-exp(-4.2*dt))
	coat.head.rotation.y+=following
	if moved: signal_mode(s)
	if white:
		listen_back(s,dt)
		pulse(runner,gap)
	if mode=="call" and double_toll and s.time>SECOND_TOLL:
		double_toll=false
		ring(.523,-8.)
	if bronze.playing: bronze.global_position=coat.chime.global_position
	lamp.global_position=coat.chime.to_global(Vector3(0,.16,.217)) if white else coat.cane.to_global(Vector3(0,.66,.12))
	var goal_light=(.41+.83*press)*(1.+.103*sin(elapsed*6.))
	if white: goal_light*=.58 if mode=="call" else .17+.32*tilt
	var gone=mode in ["retreat","hit"]
	var fade_start=1.39 if passing else .63
	var fade_end=2.36 if passing else 1.83
	if gone:
		if passing: goal_light=.78*(1.-smoothstep(fade_start,fade_end,s.time))
		else: goal_light*=1.-smoothstep(.11,.87,s.time)
		if s.time>fade_start: coat.dissolve(smoothstep(fade_start,fade_end,s.time))
	lamp.light_energy=lerpf(lamp.light_energy,goal_light,1.-exp(-8.*dt))
	coat.visible=not gone or s.time<fade_end+.05
	if is_instance_valid(c.game.local_player) and coat.global_position.distance_squared_to(c.game.local_player.global_position)<.57:
		coat.hide()
	shadow_path(s,runner,gap,press,dt)

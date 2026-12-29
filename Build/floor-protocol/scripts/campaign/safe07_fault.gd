extends Node3D
## Local presentation only. A feeder is opened by the replicated lift
## incident, never by looking at an object, entering a room or loading a save.
const Sound=preload("res://scripts/campaign/safe07_fault_sound.gd")
const Meshwork=preload("res://scripts/campaign/residential_mesh.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Lines=preload("res://scripts/campaign/narrative_voice.gd")
# Back of the grille is 46.5 mm behind the datum, flush on the jamb.
const LIFT=Vector3(-2.49,2.65,19.1185)
const DOOR=Vector3(3.,2.88,11.12)
const PLANT=Vector3(22.5,2.4,-8.11)
const RED=Color("ff4726")
const GUIDE_DELAY=10.
const ALARM=1.08
const REPEAT=3.53
const CALL=5.65
var game
var beacons=[]
var circuits=[]
var downlights=[]
var strips={}
var last_age=-INF
var last_time=-INF
var was_on=false
var made_at=-INF
var settled=""
var intercom
var recording: AudioStream
var heard_until=-INF
var transmission=""

static func since_trip(s: Dictionary) -> float:
	var arrival=s.get("intake_arrival",{})
	if not arrival.has("trip_at"): return -100.
	return float(s.elapsed)-float(arrival.trip_at)

static func on_grid(s: Dictionary) -> bool:
	# The car may be occupied indefinitely. Only a real arrival has a
	# pre-fault utility feed; a working reserve is not the utility feed.
	return s.has("intake_arrival") and not s.get("power_done",false) and since_trip(s)<0.

static func quiet(s: Dictionary) -> bool:
	return s.has("intake_arrival") and not s.get("power_done",false) and since_trip(s)<GUIDE_DELAY

func install(chapter):
	name="TripRelay07"
	game=chapter.game
	# Wall anchors are floor coordinates, not dispatch-car coordinates.
	global_transform=Transform3D.IDENTITY
	var body=casting()
	for station in [LIFT,DOOR,PLANT]:
		var beacon=MeshInstance3D.new()
		beacon.name="Alarm"; beacon.mesh=body
		beacon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beacon)
		beacon.position=station; beacon.rotation.y=0. if station==DOOR else PI
		var lens=StandardMaterial3D.new()
		lens.albedo_color=Color("84201b"); lens.emission_enabled=true
		lens.emission=RED; lens.emission_energy_multiplier=0.; lens.roughness=.2
		beacon.set_surface_override_material(2,lens)
		var spill=OmniLight3D.new(); beacon.add_child(spill)
		spill.position=Vector3(0,-.21,.54); spill.light_color=RED
		spill.light_energy=0.; spill.light_specular=.21; spill.omni_range=4.9
		spill.distance_fade_enabled=true; spill.distance_fade_begin=13.; spill.distance_fade_length=6.
		beacons.append({"lens":lens,"spill":spill})
	for item in game.world.fixtures:
		var lobby=game.world.layout.at(item.pos).id=="elevator"
		circuits.append({"item":item,"lobby":lobby,"from_lift":item.pos.distance_to(LIFT)*.005,
			"from_board":item.pos.distance_to(game.world.targets.power.position)*.032})
	var bays=game.world.find_child("FacilityJoinery",true,false)
	if bays:
		for bulb in bays.find_children("*","SpotLight3D",true,false):
			downlights.append([bulb,bulb.light_energy])
		# All bays share their translucent sign/strip finish.
		for part in bays.find_children("Millwork","MeshInstance3D",true,false):
			for i in part.mesh.get_surface_count():
				var mat=part.get_active_material(i)
				if mat is StandardMaterial3D and mat.emission_enabled: strips[mat]=mat.emission_energy_multiplier
	# The fitted signs have independent lamp finishes, including the ones
	# on the original rails outside FacilityJoinery. Don't cut the power
	# to the public concourse or the battery-operated indicators.
	var floor_root=bays.get_parent() if bays else game.world
	for insert in get_tree().get_nodes_in_group(&"safe07_enamel"):
		if not floor_root.is_ancestor_of(insert): continue
		var lamp=insert.material_override
		if lamp is ShaderMaterial: strips[lamp]=lamp.get_shader_parameter("backlight")
		elif lamp.emission_enabled: strips[lamp]=lamp.emission_energy_multiplier
	var audio=game.sound
	if not audio.spatial_pool.is_empty() and not audio.samples.has("safe07_trip"):
		audio.samples.safe07_trip=Sound.contact(true)
		audio.samples.safe07_horn=Sound.horn()
		audio.samples.safe07_close=Sound.contact(false)
	# The public-address grille above the door shares the existing voice
	# channel, pitch compensation and dialogue ducking, not the SFX mix.
	if not audio.spatial_pool.is_empty():
		intercom=Voice.new(); intercom.positional=true; intercom.voice_position=DOOR
		add_child(intercom)
		intercom.player.unit_size=7.; intercom.player.max_distance=26.
		intercom.player.max_db=-2.
		transmission=Lines.greeting("alarm",{})
		var entry=Voice.lookup(Lines.speaker("alarm"),transmission)
		if Voice.playable(entry): recording=load(Voice.recording(entry))

func _exit_tree():
	# World is reused by the independent shift and the next campaign.
	for branch in circuits:
		branch.item.erase("feeder")
		branch.item.erase("backup_tint")
	for light in downlights:
		if is_instance_valid(light[0]): light[0].light_energy=light[1]
	dim_rails(1.)

func dim_rails(factor: float):
	for mat in strips:
		if mat is ShaderMaterial: mat.set_shader_parameter("backlight",strips[mat]*factor)
		else: mat.emission_energy_multiplier=strips[mat]*factor

func crossed(age: float,at: float) -> bool:
	# Don't drain a queue of historic cues after a late packet or load.
	return is_finite(last_age) and last_age<at and age>=at and age-at<.52

func incident(age: float):
	if crossed(age,0.): game.sound.spatial("safe07_trip",Vector3(-.35,2.57,18.75),-6.)
	var clerk=game.world.reception_npc
	if clerk.visible and not clerk.dialogue_active:
		if crossed(age,.17): clerk.play_action("hurt",.67)
		if crossed(age,.86):
			clerk.play_action("crouch_idle",3.85)
			game.sound.spatial("desk_chair",clerk.global_position,-11.)
		if crossed(age,4.98): clerk.play_action("interact",1.53)
	if crossed(age,ALARM):
		game.sound.spatial("safe07_horn",LIFT,-10.)
		game.sound.spatial("safe07_horn",PLANT,-13.)
	if crossed(age,REPEAT):
		game.sound.spatial("safe07_horn",DOOR,-13.)
	if crossed(age,CALL) and recording and Voice.active_players==0 and not clerk.dialogue_active and game.local_player.position.distance_to(DOOR)<20.:
		intercom.play_recording(recording)
		heard_until=age+Voice.Pace.caption_ms(transmission.length(),recording.get_length())*.001
		game.sound.mark_spatial_cue("safe07_radio",DOOR,-5.)

func restored(now: float):
	made_at=now
	game.sound.spatial("safe07_close",game.world.targets.power.position,-10.)
	# If a teammate fixed the fault, the contactor heard here belongs to
	# the local branch, not a sound pinned to their remote cabinet.
	var nearest: Dictionary={}
	var distance=INF
	for branch in circuits:
		var d=branch.item.pos.distance_squared_to(game.local_player.position)
		if d<distance: nearest=branch; distance=d
	if not nearest.is_empty() and nearest.from_board>.52:
		game.sound.spatial("safe07_close",nearest.item.pos,-18.)

func follow(s: Dictionary,age: float):
	var now=float(s.elapsed)
	var live=s.has("intake_arrival")
	var powered=bool(s.power_done)
	if powered:
		if not was_on and is_finite(last_time) and now>=last_time and now-last_time<.65:
			restored(now)
	elif live:
		if age<CALL+.52: incident(age)
		last_age=maxf(last_age,age)
	last_time=now; was_on=powered
	# A restored world starts at its settled load, without a new inrush.
	var recovery=maxf(0.,now-made_at) if powered else 0.
	var t=age if live else GUIDE_DELAY
	var mode="on" if (powered and recovery>3.) or (not powered and t<0.) else "backup" if not powered and t>8. else ""
	if mode!="" and settled==mode: return
	settled=mode
	var ramp=smoothstep(.35,1.3,recovery)
	for i in beacons.size():
		var unit=beacons[i]
		var start=REPEAT if i==1 else ALARM
		var u=t-start
		var swell=smoothstep(-.28,.04,u)*(1.-smoothstep(1.05,2.44,u))
		var warning=(.16*smoothstep(.36,.84,t)+.84*swell)*(1.-ramp)
		unit.lens.emission_energy_multiplier=warning*4.1
		unit.spill.light_energy=warning*2.47
	# A short, single brownout followed by low emergency tubes. Keep all
	# gameplay warnings, remote lamp tests and player exposure independent.
	for branch in circuits:
		var item=branch.item
		var u=t-branch.from_lift
		var reset=smoothstep(branch.from_board,branch.from_board+.53,recovery)
		var loss=smoothstep(0.,.135,u)*(1.-reset)
		var backup=smoothstep(.44,1.07,u)
		var level=lerpf(.18 if branch.lobby else .39,.53 if branch.lobby else .68,smoothstep(3.8,7.5,u))
		var dye=Color("ff9956") if branch.lobby else Color("c4d3f5")
		item.feeder=lerpf(1.,.025+backup*level,loss)
		item.backup_tint=item.color.lerp(dye,loss*(.81 if branch.lobby else .39))
	var dim=smoothstep(.04,.19,t)*(1.-ramp)
	var standby=smoothstep(1.,1.62,t)
	for light in downlights: light[0].light_energy=light[1]*lerpf(1.,.58*standby,dim)
	dim_rails(lerpf(1.,.29*standby,dim))

static func casting() -> ArrayMesh:
	# Enamel sounder, slatted grille and a ribbed glass beacon under a
	# wire guard. One mesh for the three units; only the lens is local.
	var b=Meshwork.new()
	var enamel=Color("912e21")
	var coal=Color("22231f")
	b.soft(Vector3(0,0,.024),Vector3(.439,.365,.141),.035,coal)
	b.soft(Vector3(0,0,.086),Vector3(.418,.344,.098),.027,enamel)
	for i in 7:
		b.box(Vector3(-.091,(i-3)*.031,.137),Vector3(.141,.016,.013),coal)
	for x in [-.18,.18]:
		for y in [-.14,.14]: b.rod(Vector3(x,y,.133),Vector3(x,y,.145),.012,b.BRASS,b.METAL)
	var axis=Vector3(.091,0,.185)
	for side in [-1,1]:
		b.rod(axis+Vector3.UP*side*.099,axis+Vector3.UP*side*.137,.098,coal,b.METAL,20)
	for i in 5:
		var p=axis+Vector3.RIGHT.rotated(Vector3.DOWN,i*PI*.25)*.092
		b.rod(p-Vector3.UP*.108,p+Vector3.UP*.108,.004,b.IVORY,b.METAL)
	for i in 9:
		var y=(i-4.5)*.022
		b.turn(axis,[Vector2(.079,y),Vector2(.088,y+.01),Vector2(.079,y+.022)],Color.WHITE,b.GLAZE,20)
	return b.bake()

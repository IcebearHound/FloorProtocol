extends "res://scripts/campaign/field_hardware.gd"
## Three treadles on the actual leaf. The lamp and shoe travel with the
## hinge, the rack stays on the floor, and the bar keeps its imported mesh.
const Enamel=preload("res://scripts/campaign/refuge_enamel.gd")
const TREAD=preload("res://assets/fieldwork/refuge/treadle.png")
const RED=Color("bd3b23")
const BOLT=preload("res://assets/five-day/authored/east-bolt.wav")
const CLACK=preload("res://assets/five-day/authored/forecourt-contact.wav")
const PULL=preload("res://assets/five-day/authored/linen-fold.wav")
const THUD=preload("res://assets/five-day/authored/laundry-knuckle.wav")
const Foley=preload("res://scripts/campaign/strike_foley.gd")
var pads=[]
var plate_mount: Node3D
var lip=preload("res://scripts/campaign/hatch_lip.gd").new()
var split: Node3D
var fracture: Node3D
var latch: Node3D
var catch_handle: Node3D
var pin_light: StandardMaterial3D
var stem: Node3D
var rack: OmniLight3D
var glow: OmniLight3D
var strike: AudioStreamPlayer3D
var click: AudioStreamPlayer3D
var tug: AudioStreamPlayer3D
var last_effort=-1
var previous=-1
const MOUTH=Vector3(-.30,.067,.512)
var last_drag=-1.
var next_hit=-1.
var last_hit=-1
var last_reach=-1.
var breach: Tween

func speaker(at: Vector3,db: float) -> AudioStreamPlayer3D:
	var voice=AudioStreamPlayer3D.new(); add_child(voice)
	voice.position=at; voice.bus="SFX"; voice.volume_db=db
	voice.unit_size=2.; voice.max_distance=10
	return voice

func build(h):
	h.w.root.add_child(self); position=h.at; hide()
	# Physical hardware is independent of the struggle's FX node. Derive
	# its rest frame once on the fitted pin, so the authored ladder clips,
	# breach, and settling knocks also move the pedals and the catch.
	plate_mount=mount(h.pin_visual,Vector3(.10,-.17,.004))
	plate_mount.rotation.x=PI/2
	plate_mount.add_child(lip)
	lip.fit(h.w.underground.cover)
	for i in h.edges.size():
		var spot=h.c.targets[h.edges[i]].position-h.at
		var bracket=mount(lip if spot.z>lip.CUT else plate_mount,Vector3(spot.x,0,spot.z),[0.,PI/2,PI][i])
		var base=Castings.new()
		base.soft(Vector3(0,.01,0),Vector3(.225,.02,.143),.016,Color.WHITE,Castings.RUBBER)
		base.rod(Vector3(-.11,.021,-.055),Vector3(.11,.021,-.055),.009,Color.WHITE,Castings.ZINC,12)
		base.attach(bracket,"TreadleHinge")
		var shoe=mount(bracket,Vector3(0,.021,-.055))
		var shell=Castings.new()
		shell.soft(Vector3(0,0,.058),Vector3(.19,.022,.123),.013,Color.WHITE,Castings.IRON)
		shell.attach(shoe,"Shoe")
		Enamel.fit(shoe,"StepHere",TREAD,Vector3(0,.012,.058),Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP),Vector2(.187,.123))
		var light_strip=lit(plate(shoe,Vector3(0,.004,.12),Vector3(.156,.011,.006),GOLD),GOLD)
		pads.append({"shoe":shoe,"lamp":light_strip})
	# The sleeve comes from below the loose edge, not a mark on top of it.
	split=mount(plate_mount,MOUTH)
	fracture=mount(lip,Vector3(-.30,-.029,.544))
	for i in 7:
		var offset=.15-.05*i
		var chip=plate(fracture,Vector3(offset,-.016,0),Vector3(.043,.016,.042 if i%2==0 else .022),Color("351c14"))
		chip.rotation=Vector3(-.12*(i%3),.08*i,0)
		var rim=plate(fracture,Vector3(offset,.008,.004),Vector3(.047,.014,.008),Color("825032"))
		rim.rotation.z=.13*(i%3)
	# The captive crosspiece springs up when the pin takes load. Leave
	# clearance to lock 02 at the left end, even with the lever down.
	var seat=mount(lip,Vector3(-.203,.009,.31))
	plate(seat,Vector3.ZERO,Vector3(.108,.018,.138),INK)
	for side in [-1,1]:
		plate(seat,Vector3(.04*side,.022,0),Vector3(.018,.039,.067),TRIM)
	latch=mount(lip,Vector3(-.203,.042,.31))
	plate(latch,Vector3.ZERO,Vector3(.109,.032,.032),CAST)
	plate(latch,Vector3(0,0,.052),Vector3(.044,.035,.107),TRIM)
	var crosspiece=plate(latch,Vector3(0,0,.102),Vector3(.226,.045,.048),RED)
	catch_handle=mount(crosspiece,Vector3(-.063,0,0))
	for side in [-1,1]:
		plate(crosspiece,Vector3(.089*side,0,0),Vector3(.016,.047,.05),PAPER)
		plate(crosspiece,Vector3(.114*side,0,0),Vector3(.009,.052,.054),CAST)
	pin_light=lit(plate(plate_mount,Vector3(-.1,.012,-.236),Vector3(.206,.012,.021),GOLD),GOLD)
	for x in [-.192,-.008]:
		plate(plate_mount,Vector3(x,.016,-.164),Vector3(.022,.03,.13),PAINT)
	stem=preload("res://scripts/campaign/hatch_sleeve.gd").new()
	stem.fit(h.w.root,false); stem.hide()
	rack=light(self,Vector3(.03,1.02,-.88),Color("ffd4ab"),.37,1.65)
	glow=light(self,Vector3(-.18,.89,.23),Color("ffd5aa"),.51,1.95)
	strike=speaker(Vector3.DOWN*.13,-4.)
	strike.stream=THUD
	click=speaker(Vector3.UP*.1,-7.)
	tug=speaker(Vector3.UP*.42,-6.); tug.stream=PULL
	rest()

func rest():
	cancel_breach()
	hide() # Rack and struggle lighting only; the fittings stay on the wood.
	split.hide(); fracture.hide()
	latch.rotation.x=0.
	pin_light.emission_energy_multiplier=0.
	for row in pads:
		row.shoe.rotation.x=-.4
		row.lamp.emission_energy_multiplier=0.

# The last gameplay tick freezes before the lid can break free. Play its
# kick and rebound locally once, even when the failure panel is refreshed.
func break_free(h):
	if breach!=null: return
	var lid: Node3D=h.w.underground.cover
	click.stream=BOLT; click.pitch_scale=.65; click.play()
	strike.pitch_scale=.57; strike.play()
	var swing=func(angle: float):
		lid.rotation.z=angle
	breach=create_tween()
	breach.tween_method(swing,lid.rotation.z,-1.24,.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	breach.tween_method(swing,-1.24,-.97,.23).set_trans(Tween.TRANS_SINE)
	breach.tween_method(swing,-.97,-1.08,.16).set_trans(Tween.TRANS_SINE)

func cancel_breach():
	if breach!=null: breach.kill(); breach=null
	lip.lift(0.)

func fit_grip(h,bent: bool):
	stem.visible=h.rod.visible
	stem.position=h.rod.position+h.rod.basis.x.normalized()*(h.bar_mesh.last_bend if bent else 0.)
	stem.rotation.z=h.rod.rotation.z

func sound_load(seconds: float,settling: bool):
	var hit=(2 if seconds>=5. else 1 if seconds>=2. else 0) if settling else floori(seconds/1.25)
	if hit==last_hit: return
	last_hit=hit
	# Do not replay old knocks on a late join.
	var onset=(5. if hit==2 else 2.) if settling else hit*1.25
	if hit==0 or seconds-onset>.24: return
	strike.volume_db=(-9. if hit==1 else -16.) if settling else -4.
	strike.pitch_scale=(.73 if hit==1 else .63) if settling else .76+.12*sin(hit*2.1)
	strike.play()

# The back stays wedged. Tear the loose front half upright, pull the arm's
# root below the shaft, then slam the wood shut above the victim.
func drag_under(e: Dictionary,angle: float) -> float:
	if e.get("beat","")!="drag":
		last_drag=-1.; split.position=MOUTH
		return angle
	var t=preload("res://scripts/campaign/hatch_dial.gd").descent(e)
	if last_drag<0.:
		tug.pitch_scale=.54; tug.play()
		click.stream=BOLT; click.pitch_scale=.61; click.play()
	if last_drag<.89 and t>=.89:
		strike.volume_db=-2.; strike.pitch_scale=.56; strike.play()
	last_drag=t
	split.position=MOUTH.lerp(Vector3(-.17,-.44,.32),smoothstep(0.,.32,t))+Vector3.DOWN*2.63*smoothstep(.18,.94,t)
	return lerpf(angle,1.88,smoothstep(0.,.23,t))*(1.-smoothstep(.81,.96,t))

func sync(h,f: Dictionary,s: Dictionary):
	if not visible:
		previous=-1; last_hit=-1; next_hit=f.event_seconds+1.4; show()
	var now: float=f.event_seconds
	var stage=4 if s.get("released",false) else 3 if s.get("pin_spent",false) else 2 if s.get("bar","")=="carried" else 1 if f.done.has("press") else 0
	if stage!=previous:
		if previous>=0 and stage>previous:
			click.stream=BOLT if stage in [1,3] else CLACK
			click.pitch_scale=[1.,.89,1.18,.69,.91][stage]; click.play()
		previous=stage
	split.visible=stage==3
	if stage==3:
		var escape=s.get("escape",{})
		var phase=clampi(int(escape.get("phase",0)),0,2)
		if last_effort!=phase and float(escape.get("progress",0))>.08:
			tug.pitch_scale=.73+.16*phase; tug.play()
			last_effort=phase
	else: last_effort=-1
	var pressure=float(f.pressure)*.01
	if stage>=3:
		# The strike is the force bending the rod, not a second metronome.
		if s.get("escape",{}).get("beat","")!="drag": sound_load(float(s.get("load_seconds",0.)),false)
	elif now>=next_hit:
		strike.volume_db=-4.; strike.pitch_scale=.75+.16*cos(now); strike.play()
		next_hit=now+lerpf(2.25,.73,pressure)+.22*sin(now)
	var contact=1. if f.done.has("press") else h.fraction("press")
	var knock=sin(now*42.)*.009 if strike.playing else 0.
	# The original bathroom hinge is on +X. A positive angle would bury
	# the opposite edge in the floor. The seated bar stops the full swing.
	var swing=(.048+.048*pressure+knock)*(1.-contact) if stage<3 else 0.
	h.w.underground.cover.rotation.z-=swing
	var latch_work=h.fraction("latch") if stage==4 else 0.
	var angle=(.16+.10*pressure)*(1.-contact)+.09*pressure
	if stage==3:
		var seconds=float(s.get("load_seconds",2.))
		var t=seconds/lip.GRASP_TIME
		if seconds<=lip.GRASP_TIME+.25 and multiplayer.get_unique_id()==int(f.injury.get("actor",0)):
			Foley.advance(h.c.game.sound,"hatch",last_reach,t)
		last_reach=t
		var heave=smoothstep(.16,.53,seconds)
		var recoil=smoothstep(.53,.75,seconds)
		angle=lerpf(angle,.58,heave)-.085*recoil+knock
		angle=lerpf(angle,.26,smoothstep(.86,1.,lip.retreat(s.get("escape",{}))))
	else:
		last_reach=-1.
		if stage==4: angle=.26*(1.-smoothstep(0.,.91,latch_work))
	lip.lift(maxf(0.,drag_under(s.get("escape",{}),angle)))
	fracture.visible=lip.bent
	var pulse=.72+.28*sin(now*5.6)
	glow.position=Vector3(-.23,.46,.74) if stage==3 else Vector3(-.18,.89,.23)
	glow.light_color=Color("b2ceff") if stage==3 else Color("ffd5aa")
	glow.light_energy=.26+.05*pulse if stage==3 else .18+pressure*.17+knock*5.
	rack.light_energy=.42 if stage==1 else .08
	var pulling=h.fraction("bar") if stage==1 else 0.
	if stage==1:
		h.rod.position.y+=.18*pulling
		stem.position=h.rod.position
	var team=s.get("active_peers",[]).size()>1
	var short=team and h.needed(s,h.required())>0
	for i in pads.size():
		var row=pads[i]
		var down=(int(s.get("pressed_pads",0)) & (1<<i))!=0
		var travel=(1. if down else 0.) if team else contact
		var waiting=not down and (stage==0 or short or not team and stage in [1,2] and f.pressure>=12)
		row.shoe.rotation.x=-.4*(1.-travel)
		row.lamp.emission=GOLD if waiting else Color("80ccff")
		row.lamp.emission_energy_multiplier=2.4*pulse if waiting else 1.2 if down else .22
	pin_light.emission=GREEN if stage>=3 else GOLD
	pin_light.emission_energy_multiplier=3.*pulse if stage==2 else .12
	var lift=smoothstep(.0,.32,float(s.get("load_seconds",2.))) if stage==3 else 1. if stage==4 else 0.
	latch.rotation.x=-1.12*lift*(1.-latch_work)

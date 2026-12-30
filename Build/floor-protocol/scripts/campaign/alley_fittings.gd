extends "res://scripts/campaign/field_hardware.gd"
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
## Three enamel numbers echo the lamps outside. The pull line is independent
## of the moving leaves, on the safe side of their sweep.
var windows=[]
var test: StandardMaterial3D
var breaker: Node3D
var lamp: OmniLight3D
var chain: Node3D
var rope: MeshInstance3D
var beacon: StandardMaterial3D
var backlight: OmniLight3D
var fill: OmniLight3D
var clatter: AudioStreamPlayer3D
var strike: AudioStreamPlayer3D
var previous=-1
var lit_gate=false
var contact: AudioStreamPlayer3D
var impact: AudioStreamPlayer3D
var last_hit=-1.
var wail: AudioStreamPlayer3D
var last_blow=-1.
var last_swing=-1.
var slammed=false
var lights_out=0
var outline: OmniLight3D
var twist
var gates=[]
const Feed=preload("res://scripts/campaign/alley_switchgear.gd")
const Tackle=preload("res://scripts/campaign/line_retract.gd")
var lever: Node3D
var scanner: Node3D
var black_tab: Node3D
var yellow_tab: Node3D
var grip: Node3D
var click: AudioStreamPlayer3D
var loose: AudioStreamPlayer3D
var detent=-1
var indicator: Label3D
var volts: Label3D
var work=0.

func handle(id: String) -> Node3D:
	match id:
		"isolate": return grip if work>.83 else scanner
		"module": return black_tab if work<.49 else yellow_tab
		"cover": return grip
	return null

# Track the real rig. The face turns before the feet; a held door knocks
# the shoulders back without shifting the collision capsule.
class Pivot extends SkeletonModifier3D:
	var body: Node3D
	var spine=-1
	var head=-1
	var early=0.
	var bend=0.
	var recoil=0.
	func adjust(joint: int,axis: Vector3,angle: float):
		if joint<0 or absf(angle)<.001: return
		var rig=get_skeleton()
		var frame=rig.get_bone_global_pose(joint)
		var local_axis=(rig.global_basis.inverse()*body.global_basis*axis).normalized()
		frame.basis=Basis(local_axis,angle)*frame.basis
		rig.set_bone_global_pose(joint,frame)
	func _process_modification_with_delta(_delta: float):
		adjust(spine,Vector3.RIGHT,recoil)
		adjust(spine,Vector3.BACK,bend*.28)
		adjust(head,Vector3.UP,early)
		adjust(head,Vector3.BACK,bend)

func setup(alley,mounting: Node3D):
	name="AlleyFittings"
	# Place the work light in front of the lid, not behind the module.
	var panel=mount(self,mounting.position,mounting.rotation.y)
	light(panel,Vector3(.27,.48,.65),Color("ffe8c6"),.52,1.56)
	var box=Feed.new()
	box.station(); box.attach(panel,"EnamelBoard")
	print_on(panel,Vector3(-.25,.353,.099),"后 巷 照 明",.038)
	for i in 3:
		var x=.296-.124*i
		var window=Feed.round_light(panel,Vector3(x,.353,.11),Vector3(.095,.066,.011))
		windows.append(lit(window,GOLD))
		print_on(panel,Vector3(x,.353,.117),"0"+str(i+1),.038,INK)
	test=lit(Feed.round_light(panel,Feed.TEST+Vector3.BACK*.011,Vector3(.123,.04,.011)),GOLD)
	volts=print_on(panel,Feed.TEST+Vector3.BACK*.018,"—",.033,INK)
	print_on(panel,Vector3(-.265,.174,.078),"电 压",.033)
	print_on(panel,Feed.HOME+Vector3(0,.054,.009),"开",.024)
	print_on(panel,Feed.HOME+Vector3(0,-.054,.009),"关",.024)
	breaker=mount(panel,Feed.HOME)
	var drive=Feed.new()
	drive.lever(); drive.attach(breaker,"Throw")
	lever=mount(breaker,Feed.MOTOR)
	var door=alley.cover_hinge.get_child(0)
	for node in door.get_children():
		if node is MeshInstance3D: node.hide()
	var cover=Feed.new()
	cover.lid(); cover.attach(door,"VentedDoor")
	grip=mount(door,Feed.COVER_GRIP)
	var tester=alley.tester_visual
	var runner=Feed.new()
	runner.tester_meter(tester)
	scanner=mount(tester,Feed.SLED)
	click=voice(tester,Vector3.ZERO,preload("res://assets/five-day/authored/forecourt-contact.wav"))
	click.pitch_scale=1.63; click.volume_db=-18.
	loose=voice(alley.spent_module,Vector3.ZERO,preload("res://assets/five-day/authored/ward-snap.wav"))
	loose.pitch_scale=.86; loose.volume_db=-17.
	var lcd=plate(tester,Vector3(0,.0858,-.038),Vector3(.077,.0015,.053),Color("647366"))
	var inset_glow=lit(lcd,Color("afdbba")); inset_glow.emission_energy_multiplier=.57
	indicator=print_on(tester,Vector3(0,.0875,-.038),"—",.032,INK)
	indicator.rotation.x=-PI*.5
	Feed.new().cartridge(alley.spent_module,true)
	Feed.new().cartridge(alley.module_visual,false)
	black_tab=mount(alley.spent_module,Feed.TAB)
	yellow_tab=mount(alley.module_visual,Feed.TAB)
	var bar=mount(self,alley.GATE)
	for x in [-3.37,3.37]:
		plate(bar,Vector3(x,1.16,0),Vector3(.143,2.91,.22),CAST)
	plate(bar,Vector3(0,2.54,0),Vector3(6.88,.18,.24),CAST)
	var sign=mount(bar,Vector3(0,2.533,-.128),PI)
	Wayfinding.enamel(sign,Vector3.ZERO,Vector3(2.39,.48,.09),Color("27334a"))
	Wayfinding.letter(print_on(sign,Vector3(0,0,.051),"↑   便利店    20 m",.248))
	lit(plate(sign,Vector3(0,-.218,.059),Vector3(2.39,.019,.019),TRIM),GOLD)
	lamp=light(bar,Vector3(0,2.9,-1.32),Color("ffe5c0"),1.2,4.8)
	plate(bar,Vector3(0,2.534,.526),Vector3(.098,.11,1.061),CAST)
	var motor=Tackle.new()
	motor.winch(); motor.attach(bar,"Ratchet")
	beacon=lit(Feed.round_light(bar,Vector3(0,2.47,1.125),Vector3(.159,.076,.012)),GOLD)
	chain=mount(bar,Vector3(0,1,1))
	var cable=Tackle.new()
	cable.cable(); rope=cable.attach(bar,"ThreeStrand")
	var pull=Tackle.new()
	pull.grip(); pull.attach(chain,"Bail")
	print_on(chain,Vector3(0,.149,.033),"关门",.039)
	backlight=light(bar,Vector3(.18,1.65,1.61),Color("ffce7c"),.63,2.7)
	# The actor stands against the far wall. The third lamp brings up the
	# face; an amber spill on the other side draws the player to the gate.
	fill=light(self,alley.START+Vector3(.48,2.06,1.52),Color("c4f5f0"),1.38,4.)
	fill.hide()
	outline=light(self,alley.START,Color("91c7d9"),0.,2.55)
	impact=voice(bar,Vector3(0,1.43,0),preload("res://assets/five-day/authored/east-impact.wav"))
	impact.volume_db=-8.; impact.pitch_scale=.78
	contact=voice(bar,Vector3(0,2.53,0),preload("res://assets/five-day/authored/forecourt-contact.wav"))
	clatter=voice(bar,Vector3(0,1.45,0),preload("res://assets/five-day/authored/alley-chain.wav"))
	strike=voice(self,alley.START+Vector3.UP*1.52,preload("res://assets/five-day/authored/alley-strike.wav"))

	wail=voice(self,alley.START,preload("res://assets/audio/enemy/alley_wail.wav"))
	wail.max_distance=0.
	wail.max_db=-10.
	wail.panning_strength=.83

func voice(parent: Node3D,at: Vector3,clip: AudioStream):
	var out=AudioStreamPlayer3D.new()
	parent.add_child(out); out.bus="SFX"; out.position=at
	out.stream=clip; out.max_distance=24.; out.unit_size=4.3; out.volume_db=-16
	return out

func tension():
	var start=Tackle.CROWN
	var end=chain.transform*Tackle.ANCHOR
	var diff=start-end
	rope.position=(start+end)*.5
	rope.rotation.z=atan2(-diff.x,diff.y)
	rope.scale.y=maxf(.01,diff.length())
	rope.visible=end.y<start.y

func refresh(s: Dictionary,now: float,progress: float):
	indicator.text="—" if s.step>=2 else "0.0" if s.step>0 or progress>.8 else "—" if progress<.12 else "···"
	# Thresholds advance only on the existing live hold, not when restoring
	# a saved checkpoint or releasing E partway through a change.
	var tooth=0 if s.step==0 and progress<=.8 else 1 if s.step==0 or s.step==1 and work<.48 else 2
	if detent==0 and tooth==1 and s.step==0: click.play()
	if detent==1 and tooth==2 and s.step==1: loose.play()
	detent=tooth
	var count=int(s.lamps)
	volts.text="24 V" if count>0 else "0.0 V" if s.step>=1 or progress>.8 else indicator.text
	for i in windows.size():
		windows[i].emission_energy_multiplier=1.45 if i<count else .0
		windows[i].albedo_color=GOLD if i<count else TRIM
	test.emission=GREEN if s.step>0 else GOLD
	test.albedo_color=test.emission
	test.emission_energy_multiplier=.82 if s.step>0 else .48+progress*1.25
	var powered=smoothstep(.075,.192,now-float(s.get("light_at",now-.22))) if s.step>=4 else 0.
	breaker.rotation.x=lerpf(.55,-.52,powered)
	fill.visible=count==3
	chain.position.y=1.-.19*smoothstep(0.,.42,float(s.gate))
	chain.rotation.z=sin(now*5.4)*(.04 if s.closing else .008)
	var age=now-float(s.get("pulled_at",-10.))
	# Retract the grip after the pull, clearing the sightline through
	# the wire. The rope stays pinned to the motor, not to empty space.
	if age>=0. and s.has("pulled_at"):
		chain.position.y=lerpf(chain.position.y,2.,smoothstep(.27,.76,age))
	if age>=0. and age<1.5:
		chain.rotation.z+=.21*sin(age*11.2)*exp(-age*2.45)
	tension()
	beacon.emission_energy_multiplier=.24 if count<2 or s.wedged_until>0 else 1.25+.73*sin(now*7.)
	var elapsed=now-float(s.get("glare_at",-10.))
	var bloom=sin(PI*clampf(elapsed/1.35,0.,1.))
	lamp.light_energy=1.76+3.2*bloom if count>=2 else .46
	if not lit_gate and s.has("glare_at"):
		lit_gate=true
		if elapsed<.2: contact.play()
	backlight.light_energy=.77 if count>0 else .19
	if previous>=0 and count==3 and previous<3: strike.play()
	if s.closing and previous>=0 and s.gate<.92 and not clatter.playing: clatter.play()
	previous=count

func bind(alley,body):
	gates.clear()
	# Keep the small flex cosmetic. Do not move the AnimatableBody or
	# reopen collision when the player is still leaning on the wire.
	for hinge in alley.hinges:
		for panel in hinge.get_child(0).get_children():
			if panel is Node3D and not panel is CollisionShape3D:
				gates.append([panel,panel.position.z])
	var skin=body.avatar.skeleton
	if not is_instance_valid(skin): return
	twist=Pivot.new(); twist.body=body
	for i in skin.get_bone_count():
		match body.avatar.Motion.tag(skin.get_bone_name(i)):
			"head": twist.head=i
			"spine": twist.spine=i
	skin.add_child(twist)

# One continuous source per scene, outside the one-shot enemy voice pool.
# Keep distance and bearing audible even while a wedge buys a long lead.
func pursuit_sound(alley,body,actor: Dictionary,s: Dictionary,now: float):
	var c=alley.c
	var p=c.game.local_player
	if actor.phase not in ["turn","rush","pursuit","pounding"] or c.paused or c.failure or c.public.five_day.failed or not is_instance_valid(p):
		alley.silence()
		return
	var door=c.targets.home_door.global_position
	if not slammed and s.get("slammed",false):
		if not s.has("pound_at"): c.game.sound.spatial("door",door,-10)
	slammed=s.get("slammed",false)
	var shut=not c.public.flags.get("home_door_open",false) and alley.inside(p)
	var pounding=actor.phase=="pounding"
	var gap=p.global_position.distance_to(body.global_position)
	wail.global_position=body.global_position+Vector3.UP*1.43
	wail.unit_size=maxf(3.4,gap*.36)
	wail.volume_db=-20. if shut else -14. if actor.phase=="turn" else -11.
	wail.pitch_scale=.79 if shut else .88+.16*(1.-smoothstep(2.,13.,gap))+.035*sin(now*2.3)
	wail.attenuation_filter_cutoff_hz=950. if shut else 7800.
	if not wail.playing:
		wail.play(fposmod(now-float(actor.get("turned_at",s.light_at)),wail.stream.get_length()))
	if not pounding: return
	# Start each arm stroke ahead of the contact. Read host time, not a
	# replayable queue, so a late join never dumps four bangs in one frame.
	for beat in alley.BLOWS:
		var at=float(s.pound_at)+beat
		var age=now-at
		if age>=-.25 and age<0. and at!=last_swing:
			last_swing=at
			body.play_action("attack",.5)
		if age>=0. and age<.2 and at!=last_blow:
			last_blow=at
			c.game.sound.spatial("door_pound",door,-4 if beat==alley.BLOWS.back() else -8)
			if p.global_position.distance_squared_to(door)<49.:
				p.set_meta("community_impact",Time.get_ticks_msec())

func passage(alley,body,actor: Dictionary,s: Dictionary,now: float):
	pursuit_sound(alley,body,actor,s,now)
	if actor.phase=="left":
		outline.light_energy=0.
		return
	if body.visible and not is_instance_valid(twist): bind(alley,body)
	var chasing=actor.phase in ["rush","pursuit","pounding"] and not s.escaped
	# The bulbs still have power. Their pools of light recede behind
	# her actual position, never on an unrelated chase timer.
	var dark=0
	for i in alley.lamps.size():
		var bulb=alley.lamps[i]
		var depth=body.position.z-bulb.position.z
		var shadow=smoothstep(1.05,2.42,depth) if chasing else 0.
		bulb.light_energy=lerpf(2.,.04,shadow)
		if shadow>.68: dark+=1
	if dark>lights_out and lights_out>=0 and body.moving:
		alley.c.game.sound.spatial("switch",alley.lamps[alley.lamps.size()-dark].global_position,-12)
	lights_out=dark
	fill.light_energy=1.38*(1.-smoothstep(0.,1.5,body.position.z-alley.START.z)) if chasing else 1.38
	outline.position=body.position+Vector3(-.52,2.24,.64)
	outline.light_energy=.66 if chasing else 0.
	var hit=float(s.get("impact_at",-1.))
	var age=now-hit
	if hit>=0. and last_hit!=hit:
		last_hit=hit
		if age<.27:
			impact.position.x=float(s.impact_x); impact.play()
			body.play_action("attack",.54)
	var kick=sin(36.*age)*exp(-5.7*age) if hit>=0. and age>=0. and age<1.15 else 0.
	if hit>=0. and age>=0. and age<1.25:
		for leaf in gates: leaf[0].position.z=leaf[1]+.107*kick
		chain.rotation.z+=.18*kick
		tension()
		backlight.light_energy*=1.-.95*absf(kick)
	if is_instance_valid(twist):
		var turn=now-float(actor.get("turned_at",now))
		twist.early=1.34*smoothstep(0.,.36,turn)*(1.-smoothstep(.36,1.19,turn)) if actor.phase=="turn" else 0.
		twist.bend=.51*smoothstep(.16,.98,turn)*(1.-smoothstep(1.53,2.14,turn)) if actor.phase in ["turn","rush","pursuit"] else 0.
		twist.recoil=-.35*sin(PI*clampf(age/.58,0.,1.)) if hit>=0. else 0.

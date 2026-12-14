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
var lights_out=0
var outline: OmniLight3D
var twist
var gates=[]

# Track the real rig. The face turns before the feet; a held door knocks
# the shoulders back. The hitbox and the player's camera never shake.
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
	plate(panel,Vector3(0,.16,-.032),Vector3(.82,.49,.059),CAST)
	plate(panel,Vector3(0,.19,.002),Vector3(.79,.356,.022),TEAL)
	plate(panel,Vector3(0,.195,.017),Vector3(.302,.3,.02),INK)
	plate(panel,Vector3(0,.359,.055),Vector3(.785,.085,.085),INK)
	print_on(panel,Vector3(-.243,.36,.102),"后 巷 照 明",.038)
	for i in 3:
		var x=.297-.122*i
		var window=plate(panel,Vector3(x,.361,.104),Vector3(.094,.061,.013),CAST)
		windows.append(lit(window,GOLD))
		print_on(panel,Vector3(x,.361,.114),"0"+str(i+1),.038,INK)
	plate(panel,Vector3(0,.406,.099),Vector3(.87,.029,.275),CAST)
	plate(panel,Vector3(0,.387,.22),Vector3(.674,.008,.015),PAPER)
	var door=alley.cover_hinge.get_child(0)
	plate(door,Vector3(0,.195,.01),Vector3(.255,.19,.012),TEAL)
	for i in 4:
		plate(door,Vector3(-.039,.137+i*.031,.022),Vector3(.139,.012,.011),INK)
	plate(door,Vector3(.094,.169,.03),Vector3(.032,.118,.034),GOLD)
	# Test port on the left, master switch on the right.
	plate(panel,Vector3(-.263,.212,.042),Vector3(.169,.17,.052),INK)
	test=lit(plate(panel,Vector3(-.263,.237,.072),Vector3(.12,.042,.012),GOLD),GOLD)
	print_on(panel,Vector3(-.263,.173,.075),"检 测",.033)
	plate(panel,Vector3(.283,.213,.044),Vector3(.131,.165,.06),CAST)
	plate(panel,Vector3(.283,.222,.079),Vector3(.079,.132,.013),INK)
	breaker=mount(panel,Vector3(.283,.22,.091))
	plate(breaker,Vector3(0,0,.046),Vector3(.032,.033,.096),TRIM)
	plate(breaker,Vector3(0,0,.092),Vector3(.117,.041,.039),GOLD)
	print_on(panel,Vector3(.283,.292,.083),"开",.025)
	plate(panel,Vector3(0,.019,.343),Vector3(.804,.043,.013),CAST)
	for x in [-.319,.319]:
		plate(panel,Vector3(x,-.026,.127),Vector3(.028,.119,.267),CAST).rotation.x=-.25
	# The tester slides on a captive carriage under the shelf. It remains
	# supported both while being checked and after a mid-stroke release.
	plate(panel,Vector3(.198,-.036,.217),Vector3(.342,.062,.05),CAST)
	plate(panel,Vector3(.198,-.041,.245),Vector3(.314,.02,.012),TRIM)
	plate(alley.tester_visual,Vector3(0,0,-.115),Vector3(.049,.028,.069),INK)
	plate(alley.tester_visual,Vector3(0,.025,-.102),Vector3(.073,.06,.019),CAST)
	plate(alley.spent_module,Vector3(0,.093,.013),Vector3(.071,.01,.116),WIRE)
	plate(alley.module_visual,Vector3(0,.093,.013),Vector3(.071,.01,.116),GOLD)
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
	plate(bar,Vector3(0,2.43,1),Vector3(.229,.164,.174),INK)
	beacon=lit(plate(bar,Vector3(0,2.429,1.091),Vector3(.159,.098,.012),WIRE),GOLD)
	chain=mount(bar,Vector3(0,1,1))
	rope=plate(bar,Vector3(0,1.74,1.),Vector3(.024,1.,.024),GOLD)
	plate(chain,Vector3(0,.188,0),Vector3(.232,.229,.048),INK)
	print_on(chain,Vector3(0,.19,.026),"关门",.075)
	for x in [-.109,.109]: plate(chain,Vector3(x,.036,0),Vector3(.022,.109,.049),CAST)
	plate(chain,Vector3(0,0,0),Vector3(.274,.051,.055),GOLD)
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

func voice(parent: Node3D,at: Vector3,clip: AudioStream):
	var out=AudioStreamPlayer3D.new()
	parent.add_child(out); out.bus="SFX"; out.position=at
	out.stream=clip; out.max_distance=24.; out.unit_size=4.3; out.volume_db=-16
	return out

func refresh(s: Dictionary,now: float,progress: float):
	var count=int(s.lamps)
	for i in windows.size():
		windows[i].emission_energy_multiplier=1.45 if i<count else .0
		windows[i].albedo_color=GOLD if i<count else TRIM
	test.emission=GREEN if s.step>0 else GOLD
	test.albedo_color=test.emission
	test.emission_energy_multiplier=.82 if s.step>0 else .48+progress*1.25
	breaker.rotation.x=-.52 if s.step>=4 else .55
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
	var start=Vector3(0,2.4,1.)
	var end=chain.position+chain.basis.y*.255
	var diff=start-end
	rope.position=(start+end)*.5
	rope.rotation.z=atan2(-diff.x,diff.y)
	rope.scale.y=maxf(.01,diff.length())
	rope.visible=end.y<start.y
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

func passage(alley,body,actor: Dictionary,s: Dictionary,now: float):
	if actor.phase=="left": return
	if body.visible and not is_instance_valid(twist): bind(alley,body)
	var chasing=actor.phase=="pursuit" and not s.escaped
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
		backlight.light_energy*=1.-.95*absf(kick)
	if is_instance_valid(twist):
		var turn=now-float(actor.get("turned_at",now))
		twist.early=1.34*smoothstep(0.,.36,turn)*(1.-smoothstep(.36,1.19,turn)) if actor.phase=="turn" else 0.
		twist.bend=.51*smoothstep(.16,.98,turn)*(1.-smoothstep(1.53,2.14,turn)) if actor.phase in ["turn","pursuit"] else 0.
		twist.recoil=-.35*sin(PI*clampf(age/.58,0.,1.)) if hit>=0. else 0.

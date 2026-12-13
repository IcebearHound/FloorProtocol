extends "res://scripts/campaign/field_hardware.gd"
## Three enamel numbers echo the lamps outside. The pull line is independent
## of the moving leaves, on the safe side of their sweep.
var windows=[]
var test: StandardMaterial3D
var breaker: Node3D
var lamp: OmniLight3D
var chain: Node3D
var beacon: StandardMaterial3D
var backlight: OmniLight3D
var fill: OmniLight3D
var clatter: AudioStreamPlayer3D
var strike: AudioStreamPlayer3D
var previous=-1
var lit_gate=false
var contact: AudioStreamPlayer3D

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
	plate(sign,Vector3.ZERO,Vector3(2.39,.48,.09),TEAL)
	print_on(sign,Vector3(0,0,.051),"↑   便利店    20 m",.248)
	lit(plate(sign,Vector3(0,-.218,.059),Vector3(2.39,.019,.019),TRIM),GREEN)
	lamp=light(bar,Vector3(0,2.9,-1.32),GREEN,1.2,4.8)
	plate(bar,Vector3(0,2.534,.526),Vector3(.098,.11,1.061),CAST)
	plate(bar,Vector3(0,2.43,1),Vector3(.229,.164,.174),INK)
	beacon=lit(plate(bar,Vector3(0,2.429,1.091),Vector3(.159,.098,.012),WIRE),GOLD)
	chain=mount(bar,Vector3(0,1,1))
	plate(chain,Vector3(0,.822,0),Vector3(.024,1.471,.024),GOLD)
	plate(chain,Vector3(0,.188,0),Vector3(.232,.229,.048),INK)
	print_on(chain,Vector3(0,.19,.026),"关门",.075)
	for x in [-.109,.109]: plate(chain,Vector3(x,.036,0),Vector3(.022,.109,.049),CAST)
	plate(chain,Vector3(0,0,0),Vector3(.274,.051,.055),GOLD)
	backlight=light(bar,Vector3(.18,1.65,1.61),Color("ffce7c"),.63,2.7)
	# The actor stands against the far wall. The third lamp brings up the
	# face; an amber spill on the other side draws the player to the gate.
	fill=light(self,alley.START+Vector3(.48,2.06,1.52),Color("c4f5f0"),1.38,4.)
	fill.hide()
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
	chain.position.y=1.-.19*float(s.gate)
	chain.rotation.z=sin(now*5.4)*(.04 if s.closing else .008)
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

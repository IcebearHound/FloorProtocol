extends "res://scripts/campaign/field_hardware.gd"
## Indoor faces. Front bolt drops into a shoe, garage bar swings into a cradle.
## The host owns travel, slip and damage; this assembly only follows the snapshot.
const CLICK=preload("res://assets/five-day/authored/forecourt-contact.wav")
const RATTLE=preload("res://assets/five-day/authored/alley-chain.wav")
const Echo=preload("res://scripts/campaign/refuge_echo.gd")
var grip: Node3D
var pressure: Array[StandardMaterial3D]=[]
var knock: AudioStreamPlayer3D
var strike: AudioStreamPlayer3D
var last_time=-1.
var last_blow=-100.
var taps=0
var blows=0
var garage=false
var handle: Node3D
var carriage: Node3D
var lamp: StandardMaterial3D
var flag: Label3D
var catch_sound: AudioStreamPlayer3D
var state=-1
var was_down=false

func fasten(parent: Node3D,at: Vector3):
	plate(parent,at,Vector3(.024,.024,.012),TRIM).rotation.z=.34
	plate(parent,at+Vector3.BACK*.007,Vector3(.014,.003,.003),INK).rotation.z=.34

func build(parent: Node3D,at: Vector3,is_shutter: bool):
	parent.add_child(self); position=at; rotation.y=PI; visible=false
	garage=is_shutter
	carriage=mount(self,Vector3.ZERO)
	var casing=mount(carriage,Vector3(-.24,.215,-.008) if garage else Vector3(0,.258,-.008))
	plate(casing,Vector3(0,-.09,-.126),Vector3(.36,.47,.22),CAST)
	plate(casing,Vector3.ZERO,Vector3(.352,.158,.04),INK)
	plate(casing,Vector3(.024,.001,.024),Vector3(.275,.12,.012),TEAL if not garage else Color("87411e"))
	print_on(casing,Vector3(.024,.028,.032),"02   /   卷 帘" if garage else "01   /   前 门",.032)
	flag=print_on(casing,Vector3(.024,-.024,.032),"",.042)
	lamp=lit(plate(casing,Vector3(-.132,0,.024),Vector3(.026,.102,.015),GOLD),GOLD)
	plate(casing,Vector3(0,-.11,.013),Vector3(.343,.054,.026),INK)
	for i in 5:
		var pin=plate(casing,Vector3(.065*(i-2),-.11,.032),Vector3(.052,.028,.014),CAST)
		var led=lit(pin,INK)
		led.emission_energy_multiplier=.4
		pressure.append(led)
	for x in [-.16,.16]:
		fasten(casing,Vector3(x,.063,.023))
	if garage: rail()
	else: bolt()
	grip=mount(handle,Vector3(.58,0,.183) if garage else Vector3(.065,0,.195))
	strike=impact_sound(false)
	if not garage: knock=impact_sound(true)
	light(self,Vector3(-.24,.49,.36),Color("ffdbac"),.62,1.9)
	catch_sound=AudioStreamPlayer3D.new(); add_child(catch_sound)
	catch_sound.bus="SFX"; catch_sound.unit_size=2.5; catch_sound.max_distance=12; catch_sound.volume_db=-7

func bolt():
	plate(carriage,Vector3(0,-.26,-.07),Vector3(.29,.755,.14),CAST)
	plate(carriage,Vector3(0,-.26,.013),Vector3(.141,.7,.026),INK)
	for y in [.059,-.334]:
		plate(carriage,Vector3(0,y,.057),Vector3(.256,.088,.11),TEAL)
		for x in [-.103,.103]: fasten(carriage,Vector3(x,y,.117))
	for i in 3:
		for side in [-1,1]:
			plate(carriage,Vector3(.098*side,-.135-.046*i,.008),Vector3(.045,.018,.013),GOLD).rotation.z=side*.5
	handle=mount(carriage,Vector3.ZERO)
	plate(handle,Vector3(0,-.186,.055),Vector3(.072,.584,.07),TRIM)
	plate(handle,Vector3(0,0,.13),Vector3(.06,.06,.12),INK)
	plate(handle,Vector3(0,0,.195),Vector3(.35,.064,.063),PAINT)
	for side in [-1,1]:
		plate(handle,Vector3(.16*side,0,.195),Vector3(.036,.074,.073),INK)
		plate(handle,Vector3(.122*side,0,.196),Vector3(.015,.066,.065),GOLD)
	plate(carriage,Vector3(0,-.826,-.051),Vector3(.236,.214,.19),CAST)
	plate(carriage,Vector3(0,-.915,-.015),Vector3(.35,.035,.35),INK)
	for x in [-.134,.134]:
		fasten(carriage,Vector3(x,-.89,.112))
	plate(carriage,Vector3(0,-.701,.043),Vector3(.214,.153,.166),INK)
	plate(carriage,Vector3(0,-.685,.137),Vector3(.204,.051,.028),TEAL)

func rail():
	plate(carriage,Vector3(0,-.127,-.122),Vector3(1.38,.1,.12),CAST)
	for side in [-1,1]:
		var shoe=mount(carriage,Vector3(.52*side,-.12,0))
		plate(shoe,Vector3(0,0,-.055),Vector3(.18,.33,.122),INK)
		plate(shoe,Vector3(0,-.104,.07),Vector3(.173,.067,.2),CAST)
		plate(shoe,Vector3(0,-.046,.162),Vector3(.152,.19,.044),TEAL)
		fasten(shoe,Vector3(0,-.01,.191))
	handle=mount(carriage,Vector3(-.52,-.12,.074))
	plate(handle,Vector3(.567,0,0),Vector3(1.25,.122,.08),PAINT)
	for i in 9:
		plate(handle,Vector3(.138+.1*i,0,.043),Vector3(.044,.118,.009),INK).rotation.z=-.48
	plate(handle,Vector3(.56,0,.1),Vector3(.28,.064,.113),TRIM)
	plate(handle,Vector3(.56,0,.15),Vector3(.218,.069,.065),INK)

func sound(stream: AudioStream,pitch: float):
	catch_sound.stream=stream; catch_sound.pitch_scale=pitch; catch_sound.play()

func impact_sound(tap: bool) -> AudioStreamPlayer3D:
	var player=AudioStreamPlayer3D.new(); add_child(player)
	player.position.z=-.24
	player.stream=Echo.impact(tap,garage); player.bus="SFX"
	player.unit_size=2.; player.volume_db=-8. if tap else -6.
	player.max_distance=12. if tap else 23.
	return player

func present(s: Dictionary,now: float,closed: bool,beats: Array=[]):
	visible=closed and not s.is_empty() and not s.breached
	var since=last_time
	last_time=now
	# The final blow is still audible after the assembly comes off.
	# A hit can be stamped with the time already shown by the previous
	# snapshot. Use the impact itself, not the last frame, as the edge.
	if not s.is_empty() and s.hit_at!=last_blow:
		last_blow=s.hit_at
		if since>=0. and now>=since and now>=last_blow and now-last_blow<.5:
			strike.pitch_scale=1.04 if blows%2 else .94
			strike.play(); blows+=1
	if not visible:
		state=-1; return
	var travel=smoothstep(0.,1.,float(s.fraction))
	var next=4 if s.charge>0 and s.fraction<.98 else 3 if s.charge>0 and s.charge<=8 else 2 if s.charge>0 else 1 if s.uses>0 else 0
	var down=s.fraction>=.98
	if state>=0:
		if next==1 and state>1: sound(RATTLE,.74)
		elif down and not was_down: sound(CLICK,.71 if garage else .93)
		elif state<2 and next>=2: sound(RATTLE,1.35 if garage else 1.63)
	was_down=down
	if next!=state:
		state=next
		flag.text=["待 落","脱 开","锁 定","松 动","下 压"][state]
		var tint=[GOLD,Color("ff7854"),GREEN,Color("ff9459"),GOLD][state]
		lamp.emission=tint; lamp.albedo_color=tint; flag.modulate=tint
	var tap=0.
	for i in beats.size():
		var at=float(s.reply_at)+beats[i]
		if since>=0 and since<at and now>=at and now-since<.5:
			knock.pitch_scale=[1.,1.12,.85][i]; knock.play(); taps+=1
		if now>=at: tap=maxf(tap,1.-smoothstep(at,at+.21,now))
	var t=clampf((now-float(s.hit_at))/.45,0.,1.)
	var force=1.-t
	var glow=maxf(tap,force)
	carriage.position.z=.037*sin(t*17.)*force*force+.01*tap
	carriage.rotation.z=.013*sin(t*26.)*force+.006*tap
	lamp.emission_energy_multiplier=.46+glow*2.1
	var pressure_count=ceili(s.charge/6.) if down else 0
	for i in pressure.size():
		var color=Color("273536")
		if i<pressure_count:
			color=GREEN if pressure_count>=4 else GOLD if pressure_count>=2 else Color("ff5934")
		if pressure[i].albedo_color!=color:
			pressure[i].albedo_color=color
			pressure[i].emission=color if i<pressure_count else Color.BLACK
	if garage: handle.rotation.z=.48*(1.-travel)+.028*sin(t*14.)*force
	else: handle.position.y=-.255*travel+.019*sin(t*14.)*force-.035*tap

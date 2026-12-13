extends "res://scripts/campaign/field_hardware.gd"
## Indoor faces. Front bolt drops into a shoe, garage bar swings into a cradle.
## The host owns travel, slip and damage; this assembly only follows the snapshot.
const CLICK=preload("res://assets/five-day/authored/forecourt-contact.wav")
const RATTLE=preload("res://assets/five-day/authored/alley-chain.wav")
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
	var casing=mount(carriage,Vector3(-.24,.215,-.008) if garage else Vector3(0,.21,-.008))
	plate(casing,Vector3(0,-.09,-.126),Vector3(.36,.47,.22),CAST)
	plate(casing,Vector3.ZERO,Vector3(.352,.158,.04),INK)
	plate(casing,Vector3(.024,.001,.024),Vector3(.275,.12,.012),TEAL if not garage else Color("87411e"))
	print_on(casing,Vector3(.024,.028,.032),"02   /   卷 帘" if garage else "01   /   前 门",.032)
	flag=print_on(casing,Vector3(.024,-.024,.032),"",.042)
	lamp=lit(plate(casing,Vector3(-.132,0,.024),Vector3(.026,.102,.015),GOLD),GOLD)
	if garage: rail()
	else: bolt()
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

func present(s: Dictionary,now: float,closed: bool):
	visible=closed and not s.is_empty() and not s.breached
	if not visible:
		state=-1; return
	var travel=smoothstep(0.,1.,float(s.fraction))
	var next=3 if s.charge>0 and s.charge<=8 else 2 if s.charge>0 else 1 if s.uses>0 else 0
	var down=travel>=.99
	if state>=0:
		if next==1 and state>1: sound(RATTLE,.74)
		elif down and not was_down: sound(CLICK,.71 if garage else .93)
		elif state<2 and next>=2: sound(RATTLE,1.35 if garage else 1.63)
	was_down=down
	if next!=state:
		state=next
		flag.text=["待 落","脱 开","锁 定","松 动"][state]
		var tint=[GOLD,Color("ff7854"),GREEN,Color("ff9459")][state]
		lamp.emission=tint; lamp.albedo_color=tint; flag.modulate=tint
	var t=clampf((now-float(s.hit_at))/.35,0.,1.)
	carriage.position.z=.026*sin(t*14.)*(1.-t)
	if garage: handle.rotation.z=.48*(1.-travel)
	else: handle.position.y=-.255*travel

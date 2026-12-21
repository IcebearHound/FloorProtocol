extends "res://scripts/campaign/field_hardware.gd"
## The cabin moves with the eye. This gauge gives the operator a stationary
## reference for travel, reverse and a stop between the two landings.
var grip: Marker3D
var digits: Label3D
var sweep: OmniLight3D
var needle: Node3D
var floor_mark: Label3D
var bed_mark: Label3D
var ratchet: AudioStreamPlayer3D
var brake: AudioStreamPlayer3D
var previous_drop=-1.
var last_tick=-1
var range_m=0.

func build(geo):
	range_m=geo.CENTER.y-geo.BOTTOM
	light(self,Vector3(-.05,1.67,.045),Color("ffe4b6"),.44,1.35)
	sweep=light(self,Vector3(-.29,1.5,-.11),Color("90c8ff"),.0,.94)
	const Car=preload("res://scripts/campaign/brake_car.gd")
	var room=Car.new()
	room.surround()
	room.attach(self,"SlottedCabin")
	var post=mount(self,Vector3(.362,1.16,-.362),-PI*.25)
	lit(plate(post,Vector3(0,.389,.054),Vector3(.045,.294,.012),PAPER),Color("ffe7a4"))
	var deck=mount(self,Vector3(.172,1.078,-.179),-PI*.25)
	deck.rotation.x=-.59
	var housing=Car.new()
	housing.depth()
	housing.attach(deck,"DepthCasting")
	var axle=mount(deck,Vector3(.089,0,.088))
	geo.handwheel=mount(axle,Vector3.ZERO)
	geo.handwheel.name="ManualDriveHandwheel"
	grip=preload("res://scripts/campaign/well_drive.gd").build(axle,geo.handwheel,98.,Color("277cb3"))
	digits=print_on(deck,Vector3(.089,.15,.023),"",.041,GOLD)
	print_on(deck,Vector3(.089,-.151,.016),"手  摇   /   0 7",.021)
	var scale_face=mount(deck,Vector3(-.122,0,.015))
	floor_mark=print_on(scale_face,Vector3(-.033,.15,.02),"地面",.029)
	bed_mark=print_on(scale_face,Vector3(-.033,-.15,.02),"井底",.029)
	needle=mount(scale_face,Vector3(.039,.163,.029))
	plate(needle,Vector3(0,-.002,0),Vector3(.079,.025,.013),INK)
	lit(plate(needle,Vector3(0,0,.009),Vector3(.074,.011,.008),PAINT),GOLD)
	ratchet=AudioStreamPlayer3D.new(); geo.handwheel.add_child(ratchet)
	ratchet.stream=preload("res://assets/five-day/authored/alley-chain.wav")
	ratchet.bus="SFX"; ratchet.volume_db=-22.; ratchet.unit_size=.7; ratchet.max_distance=6.
	brake=AudioStreamPlayer3D.new(); axle.add_child(brake)
	brake.stream=brake_impact()
	brake.bus="SFX"; brake.unit_size=.86; brake.max_distance=6.

# A latch snaps into the rack, then the weight lands on the pawl.
static func brake_impact() -> AudioStreamWAV:
	var clip=AudioStreamWAV.new()
	clip.mix_rate=24000; clip.format=AudioStreamWAV.FORMAT_16_BITS
	var bytes=PackedByteArray(); bytes.resize(24000)
	var rng=RandomNumberGenerator.new(); rng.seed=707
	for i in 12000:
		var t=float(i)/clip.mix_rate
		var hit=.29*sin(TAU*1267.*t)*exp(-t*48.)+.16*sin(TAU*2831.*t)*exp(-t*56.)
		hit+=rng.randf_range(-.26,.26)*exp(-t*126.)
		if t>=.048:
			var k=t-.048
			var thunk=.52*sin(TAU*93.*k)+.21*sin(TAU*221.*k)+.12*sin(TAU*417.*k)
			hit+=thunk*exp(-k*14.)+rng.randf_range(-.18,.18)*exp(-k*96.)
		bytes.encode_s16(i*2,roundi(clampf(hit,-1.,1.)*31000.))
	clip.data=bytes
	return clip

func engage_brake(landed: bool):
	brake.pitch_scale=.87 if landed else 1.16
	brake.volume_db=-11 if landed else -16
	brake.play()

func sync(drop: float):
	var level=clampf(drop/range_m,0.,1.)
	needle.position.y=lerpf(.163,-.163,level)
	floor_mark.modulate=GREEN if drop<.015 else PAPER
	bed_mark.modulate=GREEN if drop>range_m-.015 else PAPER
	var value="%.1f m"%drop
	if digits.text!=value: digits.text=value
	digits.modulate=GREEN if drop<.015 or drop>range_m-.015 else GOLD
	# A fixed interval of shaft lamps rakes the metal in either direction.
	var phase=fposmod(drop,2.25)
	sweep.position.y=.25+phase
	sweep.light_energy=.56*smoothstep(0.,.6,phase)*(1.-smoothstep(1.6,2.25,phase))
	var landed=drop<=.001 or drop>=range_m-.001
	if landed and previous_drop>.001 and previous_drop<range_m-.001: engage_brake(true)
	previous_drop=drop
	var notch=floori(drop/.9)
	if not landed and last_tick>=0 and last_tick!=notch and not ratchet.playing:
		ratchet.pitch_scale=1.15 if last_tick<notch else 1.31
		ratchet.play()
	last_tick=notch

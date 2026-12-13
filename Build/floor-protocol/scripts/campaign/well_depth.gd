extends "res://scripts/campaign/field_hardware.gd"
## The cabin moves with the eye. This gauge gives the operator a stationary
## reference for travel, reverse and a stop between the two landings.
var needle: Node3D
var floor_mark: Label3D
var bed_mark: Label3D
var ratchet: AudioStreamPlayer3D
var last_tick=-1
var range_m=0.

func build(geo):
	range_m=geo.CENTER.y-geo.BOTTOM
	light(self,Vector3(.03,1.64,-.04),Color("ffdea3"),.31,1.16)
	var scale_face=mount(self,Vector3(.092,1.18,-.392))
	plate(scale_face,Vector3.ZERO,Vector3(.206,.495,.056),CAST)
	plate(scale_face,Vector3(0,0,.032),Vector3(.187,.47,.013),INK)
	plate(scale_face,Vector3(.049,0,.043),Vector3(.048,.351,.009),PAPER)
	for k in 21:
		plate(scale_face,Vector3(.037 if k%5 else .047,.163-k*.0163,.049),Vector3(.015 if k%5 else .037,.003,.003),INK)
	for y in [-.163,0.,.163]:
		plate(scale_face,Vector3(-.03,y,.042),Vector3(.08,.003,.005),TRIM)
	floor_mark=print_on(scale_face,Vector3(-.028,.196,.044),"地 面",.029)
	bed_mark=print_on(scale_face,Vector3(-.028,-.196,.044),"井 底",.029)
	print_on(scale_face,Vector3(-.03,.063,.044),"单\n人",.023)
	needle=mount(scale_face,Vector3(.022,.163,.055))
	plate(needle,Vector3(0,-.002,0),Vector3(.121,.026,.013),INK)
	lit(plate(needle,Vector3(0,0,.009),Vector3(.113,.015,.01),PAINT),GOLD)
	plate(geo.handwheel,Vector3(.044,0,0),Vector3(.103,.042,.042),TRIM)
	plate(geo.handwheel,Vector3(-.055,.09,0),Vector3(.07,.023,.024),GOLD)
	plate(geo.handwheel,Vector3(-.09,.09,0),Vector3(.012,.028,.029),INK)
	ratchet=AudioStreamPlayer3D.new(); geo.handwheel.add_child(ratchet)
	ratchet.stream=preload("res://assets/five-day/authored/alley-chain.wav")
	ratchet.bus="SFX"; ratchet.volume_db=-22.; ratchet.unit_size=.7; ratchet.max_distance=6.

func sync(drop: float):
	var level=clampf(drop/range_m,0.,1.)
	needle.position.y=lerpf(.163,-.163,level)
	floor_mark.modulate=GREEN if drop<.015 else PAPER
	bed_mark.modulate=GREEN if drop>range_m-.015 else PAPER
	var notch=floori(drop/.9)
	if last_tick>=0 and last_tick!=notch and not ratchet.playing:
		ratchet.pitch_scale=1.15 if last_tick<notch else 1.31
		ratchet.play()
	last_tick=notch
